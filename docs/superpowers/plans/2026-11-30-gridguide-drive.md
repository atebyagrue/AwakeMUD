# GridGuide DRIVE Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add `GRIDGUIDE DRIVE <x> <y>` so a driver can engage autonav to raw GridGuide coordinates without saving a named favorite.

**Architecture:** Add the subcommand to `ACMD(do_gridguide)` in `src/act.drive.cpp`. Extract the existing ~20-line engage tail into a file-local helper, then call it from both the named-destination path and the new coordinate path. No DB schema change; help text lives in `help_topic` and is updated for fresh installs, existing installs, and the repo mirror.

**Tech Stack:** C++23, MySQL 5.7/8, Catch2 (existing tests), Docker Compose build/run workflow.

**Spec:** `docs/superpowers/specs/2026-11-30-gridguide-drive-design.md`

## Global Constraints

- Command form is literal `GRIDGUIDE DRIVE <coordinate> <coordinate>`; do not add a bare `GRIDGUIDE <x> <y>` form.
- `DRIVE` creates, modifies, and consumes no saved favorite and uses no autonav slot.
- Named `GRIDGUIDE <location>` behaviour and message text must not change.
- Keep the existing failure cases: no vehicle, astral, aircraft, no autonav, hood up, no control, no room.
- Apply the named path's moving-vehicle control guard to `DRIVE`: `veh->cspeed > SPEED_IDLE` and not piloting/remote → "You don't have control over the vehicle."
- Resolve coordinates with `vnum_from_gridguide_coordinates(x, y, ch, veh)` (vehicle-aware; unlike `ADD`, which passes only `ch`).
- No jurisdiction check beyond room legality and path availability.
- No DB schema changes.
- Build and test through the repo's Docker workflow. Do not install host packages.
- Commit after each task. Do not push or open a PR without human approval.
- Match the keyword exactly with `!str_cmp(arg, "drive")`; do not accept abbreviations. (Superseded the earlier `is_abbrev` choice after review.) `GRIDGUIDE d <favorite>` must continue to abbreviate `DELETE`, and favorites beginning with `d`/`dr`/`dri`/`driv` must remain reachable. The only reserved word is a favorite literally named `drive`.

## Review Focus

- `GRIDGUIDE DRIVE` with missing or non-numeric coordinates must produce a usage/invalid message, not a favorites lookup or crash.
- Coordinates that resolve to a non-existent, non-grid, or vehicle-incompatible room must be rejected before the vehicle moves.
- The named path must remain byte-for-byte equivalent after the helper extraction (messages, speed, flags, rigging).
- Piloting/remote-rigging state transitions must stay correct: pilot flags cleared, remote rigger kicked out, `veh->rigger` nulled.
- Help must show the new usage on both fresh installs (`helpfile_expansion.sql`) and migrated installs (`SQL/Migrations/gridguide_drive.sql`).

---

### Task 1: Extract the shared engage helper

**Files:**
- Modify: `src/act.drive.cpp` (helper before `ACMD(do_gridguide)` at line 1743; named-path tail at lines 1855-1878)
- Test: build + diff inspection (no unit-test seam for this ACMD)

**Interfaces:**
- Consumes: existing `find_first_step`, `load_vehicle_brain`, `send_to_char`, `send_to_veh`, `stop_rigging`.
- Produces: `static bool engage_gridguide(struct char_data *ch, struct veh_data *veh, vnum_t target_room)` — file-local; returns `false` when no path, otherwise `true`.

- [ ] **Step 1: Create the feature branch and establish a baseline build**

```bash
git switch -c gridguide-drive
docker compose build mud
docker compose up -d db
docker compose up -d mud
docker compose logs --tail=30 mud
```

Expected: image builds; logs show `=== Build succeeded in ... ===` and the MUD boots on port 4000. If the image cannot be built because packages cannot be fetched, stop and ask the human partner rather than installing host packages.

- [ ] **Step 2: Add the helper**

Insert immediately before `ACMD(do_gridguide)`. Move the engage block from lines 1855-1876 verbatim:

```cpp
static bool engage_gridguide(struct char_data *ch, struct veh_data *veh, vnum_t target_room)
{
  // moved body
}
```

The moved body is the existing `find_first_step` availability check, `load_vehicle_brain`, `veh->dest = &world[real_room(target_room)]`, `veh->cspeed = SPEED_CRUISING`, `AFF_PILOT`/`AFF_RIG` clearing, and the remote/normal messages. Change the `find_first_step` call origin from `"do_gridguide pt 2"` to `"engage_gridguide"`. Replace the bare `return;` after the unavailable message with `return false;`, and add `return true;` after the final message block. Change no message text or flag operations.

- [ ] **Step 3: Replace the named path's tail with the helper call**

In the `if (!*buf2)` block, replace lines 1855-1876 (the moved block) with:

```cpp
    engage_gridguide(ch, veh, target_room);
```

Keep the existing `return;` on line 1878.

- [ ] **Step 4: Verify the move mechanically**

Run: `git diff -U5 src/act.drive.cpp`
Expected: one new helper, one removed block, one call site. Diff the helper body against the removed block: only the call-origin string and the two `return` statements differ.

- [ ] **Step 5: Rebuild**

Run: `docker compose restart mud && docker compose logs --tail=30 mud`
Expected: `Build succeeded` and a clean boot (no new compiler warnings attributable to the change).

- [ ] **Step 6: Commit**

```bash
git add src/act.drive.cpp docs/superpowers/specs/2026-11-30-gridguide-drive-design.md docs/superpowers/plans/2026-11-30-gridguide-drive.md
git commit -m "refactor: extract gridguide autonav engagement"
```

---

### Task 2: Add the DRIVE subcommand

**Files:**
- Modify: `src/act.drive.cpp` (insert after the `STOP` branch ending at line 1795, before `if (!*buf2)` at line 1797)
- Test: build + focused manual smoke checks

**Interfaces:**
- Consumes: `static bool engage_gridguide(struct char_data *ch, struct veh_data *veh, vnum_t target_room)` from Task 1.
- Produces: `GRIDGUIDE DRIVE <x> <y>` behaviour; no new callable symbols.

- [ ] **Step 1: Insert the DRIVE branch**

Use the already-declared `x`, `y`, and `grid_vnum` locals from the top of `do_gridguide`:

```cpp
  if (is_abbrev(arg, "drive")) {
    if (veh->cspeed > SPEED_IDLE && !(AFF_FLAGGED(ch, AFF_PILOT) || PLR_FLAGGED(ch, PLR_REMOTE))) {
      send_to_char("You don't have control over the vehicle.\r\n", ch);
      return;
    }

    if (!*buf2 || !*argument) {
      send_to_char("Syntax: GRIDGUIDE DRIVE <coordinate> <coordinate>\r\n", ch);
      return;
    }

    x = atol(buf2);
    y = atol(argument);
    grid_vnum = vnum_from_gridguide_coordinates(x, y, ch, veh);
    if (grid_vnum <= 0) {
      send_to_char("Those co-ordinates seem invalid.\r\n", ch);
      return;
    }

    engage_gridguide(ch, veh, grid_vnum);
    return;
  }
```

- [ ] **Step 2: Confirm branch order**

Run: `grep -n 'is_abbrev(arg, "drive")\|if (!\*buf2)\|is_abbrev(arg, "delete")' src/act.drive.cpp`
Expected: `drive` line before `if (!*buf2)`, which is before `delete`.

- [ ] **Step 3: Rebuild**

Run: `docker compose restart mud && docker compose logs --tail=30 mud`
Expected: `Build succeeded`; no new warnings.

- [ ] **Step 4: Focused manual smoke checks**

Using a staff character and a vehicle with autonav (or defer to Task 4's full checklist):

- `GRIDGUIDE DRIVE` → `Syntax: GRIDGUIDE DRIVE <coordinate> <coordinate>`
- `GRIDGUIDE DRIVE 123` → same usage line
- `GRIDGUIDE DRIVE 1 1` → `Those co-ordinates seem invalid.`
- `GRIDGUIDE DRIVE <valid x> <valid y>` on a connected road → autonav beep and movement

Record the observed output for the PR description.

- [ ] **Step 5: Commit**

```bash
git add src/act.drive.cpp
git commit -m "feat: add gridguide drive subcommand"
```

---

### Task 3: Update help text and migration

**Files:**
- Modify: `SQL/helpfile_expansion.sql` (the `GRIDGUIDE AUTONAV` INSERT near line 256)
- Create: `SQL/Migrations/gridguide_drive.sql`
- Modify: `lib/text/help/gridguide`
- Test: SQL apply + query

**Interfaces:**
- Consumes: none.
- Produces: `help_topic` row body containing the new usage line; migration script for existing databases.

- [ ] **Step 1: Update the authoritative help body**

In the `GRIDGUIDE AUTONAV` INSERT body, add this usage line after `GRIDGUIDE <location>`:

```text
       GRIDGUIDE DRIVE <coordinate> <coordinate>
```

and add this paragraph after the paragraph ending `can be entered in any\ngridguide system to copy it.`:

```text
GRIDGUIDE DRIVE takes a pair of coordinates and drives there directly without
saving them as a named destination.
```

Keep the existing `ON DUPLICATE KEY UPDATE` clause and all existing text/typos unchanged.

- [ ] **Step 2: Create the migration**

Create `SQL/Migrations/gridguide_drive.sql` containing the full updated `GRIDGUIDE AUTONAV` `INSERT INTO help_topic ... ON DUPLICATE KEY UPDATE` statement copied from `SQL/helpfile_expansion.sql`. This overwrites the row body for existing databases.

- [ ] **Step 3: Update the mirror**

Apply the same usage line and paragraph to `lib/text/help/gridguide` (real newlines, not `\n` escapes). This file is not read at runtime but should stay in sync.

- [ ] **Step 4: Verify the SQL reaches the database**

```bash
docker compose up -d db
docker compose exec -T db mysql -uAwakeMUD -pawake_dev_password AwakeMUD < SQL/Migrations/gridguide_drive.sql
docker compose exec -T db mysql -N -uAwakeMUD -pawake_dev_password AwakeMUD \
  -e "SELECT body FROM help_topic WHERE name='GRIDGUIDE AUTONAV';" \
  | grep -F 'GRIDGUIDE DRIVE <coordinate> <coordinate>'
```

Expected: the `grep` matches (exit 0). If the database already has the row, `ON DUPLICATE KEY UPDATE` refreshes it.

- [ ] **Step 5: Verify all three copies**

Run: `grep -n 'GRIDGUIDE DRIVE' lib/text/help/gridguide SQL/helpfile_expansion.sql SQL/Migrations/gridguide_drive.sql`
Expected: three matches, one per file.

- [ ] **Step 6: Commit**

```bash
git add SQL/helpfile_expansion.sql SQL/Migrations/gridguide_drive.sql lib/text/help/gridguide
git commit -m "docs: document gridguide drive"
```

---

### Task 4: Full verification and contribution prep

**Files:**
- Modify: none expected (fixes may touch Task 1-3 files)
- Test: unit tests + full manual checklist

**Interfaces:**
- Consumes: all prior tasks.
- Produces: a verified branch and a PR description; no push without approval.

- [ ] **Step 1: Rebuild and boot the full stack**

```bash
docker compose up -d db
docker compose restart mud
docker compose logs --tail=50 mud
```

Expected: `Build succeeded`, clean boot, no new errors.

- [ ] **Step 2: Run the unit suite**

```bash
docker compose exec mud make -C src unittest \
  CXX="ccache clang++" \
  OS_CPPFLAGS="-Dlinux -DDEBUG_CRYPTO -DNO_CLS -DUSE_MYSQL_8"
```

Expected: Catch2 reports all tests passed. This suite does not cover the ACMD; it guards against collateral build/behaviour breakage. If it fails for a pre-existing reason, record the failure and do not claim it passed.

- [ ] **Step 3: Run the full in-game checklist**

Connect to `127.0.0.1:4000` with a rank-10 staff character. Load a car with autonav with `wizload veh 1000` while standing on a grid road, then enter it.

- [ ] `GRIDGUIDE` lists favorites and current coordinates; behaviour unchanged.
- [ ] `GRIDGUIDE ADD backhere` adds a favorite at the current room.
- [ ] Drive one room away and halt.
- [ ] `GRIDGUIDE DRIVE <saved x> <saved y>` beeps, engages, returns to the saved room, and prints the arrival message.
- [ ] `GRIDGUIDE` afterwards still lists only `backhere`; no new slot was consumed.
- [ ] `GRIDGUIDE backhere` still works exactly as before (named-path regression).
- [ ] `GRIDGUIDE DRIVE` and `GRIDGUIDE DRIVE 123` print the usage line.
- [ ] `GRIDGUIDE DRIVE 1 1` prints `Those co-ordinates seem invalid.` and the vehicle stays put.
- [ ] A legal but disconnected coordinate pair prints `That destination is currently unavailable.`
- [ ] An inaccessible destination (vehicle-incompatible) is rejected with the validator's message.
- [ ] While already moving under autonav as a non-pilot passenger, `GRIDGUIDE DRIVE ...` prints `You don't have control over the vehicle.`
- [ ] `GRIDGUIDE STOP` halts an engaged DRIVE.
- [ ] `GRIDGUIDE ADD` / `GRIDGUIDE DEL` still work.
- [ ] Remote-rigged `GRIDGUIDE DRIVE ...` kicks the rigger out and clears `veh->rigger`, same as named gridguide.
- [ ] `HELP GRIDGUIDE` shows the new `GRIDGUIDE DRIVE <coordinate> <coordinate>` line.

- [ ] **Step 4: Review the diff**

```bash
git status --short
git diff --stat master...HEAD
git diff master...HEAD -- src/act.drive.cpp
```

Expected files only: `src/act.drive.cpp`, `SQL/helpfile_expansion.sql`, `SQL/Migrations/gridguide_drive.sql`, `lib/text/help/gridguide`, and the two superpowers docs. No unrelated changes.

- [ ] **Step 5: Write the PR description**

Summarise: new `GRIDGUIDE DRIVE <x> <y>` one-shot coordinate navigation; shared engage helper so named/coordinate paths cannot drift; help updated for fresh and migrated DBs; testing performed. Mention the Discord discussion with Lucien, per `pull_request_template.md`. Decide with the human partner whether to include the `docs/superpowers/` files in the upstream PR; exclude them if the project does not want process docs.

- [ ] **Step 6: Final commit if needed**

```bash
git add src/act.drive.cpp SQL/helpfile_expansion.sql SQL/Migrations/gridguide_drive.sql lib/text/help/gridguide
git commit -m "test: verify gridguide drive"
```

(Only if Step 4 shows intended uncommitted changes; otherwise skip.)
