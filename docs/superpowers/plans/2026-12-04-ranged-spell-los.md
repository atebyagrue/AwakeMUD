# Ranged Spell Line-of-Sight Targeting Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let `SINGLE` and `AREA` spells target a character the caster can see in another room (within `find_sight`), and make cross-room COMBAT spell hits trigger `ranged_response()` like a ranged weapon.

**Architecture:** Add a file-local LOS name resolver in `src/newmagic.cpp` that mirrors the ranged-weapon directional scan (`newfight.cpp:320-374`) but is read-only (no door breaking). A thin wrapper tries same-room `get_char_room_vis` first, then falls back to LOS only for `spells[spell].target == SINGLE || AREA`. The five cast entry points switch their six same-room lookups to the wrapper; `cast_combat_spell` additionally calls `ranged_response()` after a successful cross-room, non-reflected hit that leaves the target alive.

**Tech Stack:** C++ (AwakeMUD), existing room/exit helpers (`EXIT2`, `CAN_SEE`, `isname`, `recog`, `get_number`, `find_sight`), Docker Compose build (`docker compose build mud` / `docker compose up -d`).

**Spec:** `docs/superpowers/specs/2026-12-01-ranged-spell-los-design.md` (read it before touching code; this plan argues from it).

## Global Constraints

- Cross-room targeting applies only when `spells[spell].target == SINGLE` or `spells[spell].target == AREA`. `TOUCH` (e.g. `SPELL_DEATHTOUCH`, `spells[2445]`) and `CASTER` remain same-room-only.
- Flat TN: no distance penalty added by this change. `find_sight(ch)` is only the visibility range cap (1–4 rooms).
- Spells do **not** break or damage doors. A closed exit or an exit with `EX_CANT_SHOOT_THROUGH` blocks LOS. Do **not** reuse `_return_true_if_exit_can_be_shot_through_also_attempt_to_break_door_if_not` (it requires `combat_data` and breaks doors).
- Do **not** change `get_char_room_vis` (used by give/tell/other commands). Do **not** change `check_spell_victim` semantics.
- No DB schema change, no help-text change.
- Mirror standard combat messaging: no new message plumbing. Existing per-room `act(..., TO_ROOM)` / `TO_VICT` stanzas already reach the correct room.
- `ranged_response()` trigger is COMBAT-bolt only (`cast_combat_spell`: Manabolt/Powerbolt/Stunbolt). Non-COMBAT categories do not trigger it. Nerped AREA combat balls are out of scope (no hit code).
- Build/test through the repo's Docker workflow; do not install host packages.

## Review Focus

- `TOUCH` must not resolve cross-room: `Death Touch` (and any future `TOUCH` spell) still fails to find a target in an adjacent room (gate is on `target`, not category).
- Closed / `EX_CANT_SHOOT_THROUGH` exits block LOS: a name-match behind a closed or cant-shoot-through exit is not returned (spells never break doors).
- Same-room resolution is unchanged: wrapper tries `get_char_room_vis` first, so same-room numbered targets / `self` / `me` / vehicle occupants keep existing behavior.
- Cross-room COMBAT hit triggers `ranged_response(ch, vict)` only when `!reflected && ch->in_room != vict->in_room` and only after the `damage(...) && (reflected || cast_by_npc)` early-return death check (so a killed target is not chased; `ranged_response` also bails on stunned/dead/same-room).
- Reflected COMBAT spell must NOT trigger `ranged_response` against the reflected victim path (guard on `!reflected`; after reflection `ch`/`vict` are swapped in-place).

---

## File Structure

- Modify: `src/newmagic.cpp`
  - Add externs for `find_sight` and `ranged_response` near the existing extern block (top of file).
  - Add file-local `get_char_los_vis(ch, name)` and `get_spell_target_vis(ch, spell, name)` near the cast helpers (above `cast_combat_spell` / near `check_spell_victim`).
  - Replace six `get_char_room_vis(ch, ...)` calls in `cast_combat_spell`, `cast_detection_spell`, `cast_health_spell`, `cast_illusion_spell`, `cast_manipulation_spell`.
  - Add `ranged_response(ch, vict)` call in each of the three `cast_combat_spell` hit branches (Manabolt/Powerbolt/Stunbolt) under the guard.

No other files change. No new files except this plan/spec.

## Reference: in-scope call sites (must be the complete set)

`get_char_room_vis` calls to replace with `get_spell_target_vis(ch, spell, ...)`:
- `src/newmagic.cpp:1178` — `cast_combat_spell`: `if (*buf1) vict = get_char_room_vis(ch, buf1);`
- `src/newmagic.cpp:1497` — `cast_detection_spell`: `else if (*arg) vict = get_char_room_vis(ch, arg);` (keep `mob` short-circuit)
- `src/newmagic.cpp:1953` — `cast_health_spell`: `else if (*arg) vict = get_char_room_vis(ch, arg);`
- `src/newmagic.cpp:2104` — `cast_illusion_spell`: `else if (*arg) vict = get_char_room_vis(ch, arg);`
- `src/newmagic.cpp:2927` — `cast_manipulation_spell` (damaging branch): `if (*buf1) vict = get_char_room_vis(ch, buf1);`
- `src/newmagic.cpp:2937` — `cast_manipulation_spell` (default branch): `else if (*arg) vict = get_char_room_vis(ch, arg);` (keep `mob` short-circuit)

Out of scope (do NOT touch): `do_contest` 3335, `do_banish` 4486, `do_dispell` 5888, `do_heal` 5956, `do_relieve` 6007, `do_subpoint` 6185, and the `POWER()` spirit functions 4759–5212, ritualcast.

---

### Task 1: Add LOS target-resolution helpers

**Files:**
- Modify: `src/newmagic.cpp` (externs near top; helpers near `check_spell_victim`/before `cast_combat_spell`)

**Interfaces:**
- Consumes: `find_sight(struct char_data *ch)` (`src/fight.cpp:4997`, returns 1–4); `EXIT2`/`CAN_SEE`/`isname`/`recog`/`get_number`/`get_string_after_color_code_removal`/`GET_KEYWORDS`/`GET_NAME`; `spells[spell].target` (`SINGLE==0`, `AREA==1`, `TOUCH==2`, `CASTER==3`, `src/awake.hpp:882-885`); `NUM_OF_DIRS`; `EX_CANT_SHOOT_THROUGH`.
- Produces: `static struct char_data *get_char_los_vis(struct char_data *ch, const char *name);` and `static struct char_data *get_spell_target_vis(struct char_data *ch, int spell, const char *name);` (file-local).

- [ ] **Step 1: Add externs**

In `src/newmagic.cpp`, add near the existing extern block (around lines 34-48, keep style consistent):

```cpp
extern int find_sight(struct char_data *ch);
extern bool ranged_response(struct char_data *ch, struct char_data *vict);
```

- [ ] **Step 2: Add `get_char_los_vis`**

Insert before `cast_combat_spell` (above line ~1154), file-local/static. Mirrors `newfight.cpp:320-374` scan shape but read-only (no door breaking):

```cpp
static struct char_data *get_char_los_vis(struct char_data *ch, const char *name)
{
  char tmpname[MAX_INPUT_LENGTH];
  char *tmp = tmpname;
  int number;

  if (!ch || !ch->in_room || !name || !*name)
    return NULL;

  strlcpy(tmp, name, sizeof(tmpname));
  if (!(number = get_number(&tmp, sizeof(tmpname))))
    return NULL; // "0.<name>" (PC lookup) stays same-room-only via get_char_room_vis

  int sight = find_sight(ch);

  for (int dir = 0; dir < NUM_OF_DIRS; dir++) {
    struct room_data *room = ch->in_room;
    struct room_data *nextroom = NULL;

    if (!CAN_GO2(room, dir) || IS_SET(EXIT2(room, dir)->exit_info, EX_CANT_SHOOT_THROUGH))
      continue;

    nextroom = EXIT2(room, dir)->to_room;

    for (int distance = 1; nextroom && distance <= sight; distance++) {
      int j = 0;
      for (struct char_data *i = nextroom->people; i; i = i->next_in_room) {
        if (CAN_SEE(ch, i)
            && (isname(tmp, get_string_after_color_code_removal(GET_KEYWORDS(i), NULL))
                || isname(tmp, get_string_after_color_code_removal(GET_NAME(i), NULL))
                || recog(ch, i, name))) {
          if (++j == number)
            return i;
        }
      }

      room = nextroom;
      if (!CAN_GO2(room, dir) || IS_SET(EXIT2(room, dir)->exit_info, EX_CANT_SHOOT_THROUGH))
        break;
      nextroom = EXIT2(room, dir)->to_room;
    }
  }

  return NULL;
}
```

Notes:
- `CAN_GO2` rejects closed/missing/world[0] exits; `EX_CANT_SHOOT_THROUGH` is also rejected. No door damage.
- Uses original `name` for `recog(ch, i, name)` (matches `get_char_room_vis`) and parsed `tmp`/`number` for `isname`, so numbered targets work cross-room.
- Same-room is not scanned (wrapper tries it first).

- [ ] **Step 3: Add `get_spell_target_vis` wrapper**

Immediately below `get_char_los_vis`:

```cpp
static struct char_data *get_spell_target_vis(struct char_data *ch, int spell, const char *name)
{
  struct char_data *vict = get_char_room_vis(ch, name);

  if (!vict && (spells[spell].target == SINGLE || spells[spell].target == AREA))
    vict = get_char_los_vis(ch, name);

  return vict;
}
```

- [ ] **Step 4: Build**

Run: `docker compose build mud` (repo root). Expected: build succeeds with no new warnings/errors attributable to `newmagic.cpp`.

- [ ] **Step 5: Commit**

```bash
git add src/newmagic.cpp
git commit -m "feat: add LOS spell target resolver"
```

---

### Task 2: Wire cast functions to LOS resolver

**Files:**
- Modify: `src/newmagic.cpp:1178,1497,1953,2104,2927,2937`

**Interfaces:**
- Consumes: `get_spell_target_vis(ch, spell, name)` from Task 1.
- Produces: all five cast entry points resolve `SINGLE`/`AREA` targets across rooms; `TOUCH`/`CASTER` stay same-room.

- [ ] **Step 1: Replace the six call sites**

Apply these exact substitutions (preserve surrounding logic/indentation):

`cast_combat_spell` (~1178):
```cpp
  if (*buf1)
    vict = get_spell_target_vis(ch, spell, buf1);
```

`cast_detection_spell` (~1497):
```cpp
  else if (*arg)
    vict = get_spell_target_vis(ch, spell, arg);
```

`cast_health_spell` (~1953):
```cpp
  else if (*arg)
    vict = get_spell_target_vis(ch, spell, arg);
```

`cast_illusion_spell` (~2104):
```cpp
  else if (*arg)
    vict = get_spell_target_vis(ch, spell, arg);
```

`cast_manipulation_spell` damaging branch (~2927):
```cpp
      if (*buf1)
        vict = get_spell_target_vis(ch, spell, buf1);
```

`cast_manipulation_spell` default branch (~2937):
```cpp
      else if (*arg)
        vict = get_spell_target_vis(ch, spell, arg);
```

Do not touch any other `get_char_room_vis` / `get_char_vis` call in the file.

- [ ] **Step 2: Confirm the call-site set is complete**

Run: `grep -n "get_char_room_vis\|get_char_vis\|get_spell_target_vis" src/newmagic.cpp`
Expected: the six in-scope lines now use `get_spell_target_vis`; remaining `get_char_room_vis`/`get_char_vis` matches are only the out-of-scope sites (3335, 4486, 4759, 4801, 4831, 4861, 4907, 4969, 5026, 5143, 5173, 5212, 5888, 5956, 6007, 6185) plus the definition's internal `get_char_room_vis` call.

- [ ] **Step 3: Build**

Run: `docker compose build mud`
Expected: clean build.

- [ ] **Step 4: Commit**

```bash
git add src/newmagic.cpp
git commit -m "feat: resolve SINGLE/AREA spell targets across line of sight"
```

---

### Task 3: Trigger `ranged_response()` for cross-room COMBAT hits

**Files:**
- Modify: `src/newmagic.cpp` (`cast_combat_spell`, cases SPELL_MANABOLT ~1218, SPELL_STUNBOLT ~1265, SPELL_POWERBOLT ~1309)

**Interfaces:**
- Consumes: `ranged_response(struct char_data *ch, struct char_data *vict)` (`src/fight.cpp:5068`, extern declared in Task 1). Weapon reference: `src/fight.cpp:5716-5719`.
- Produces: a living, non-reflected cross-room COMBAT bolt victim fights back as if shot.

- [ ] **Step 1: Add ranged_response trigger to each bolt case**

In each of the three cases (`SPELL_MANABOLT`, `SPELL_STUNBOLT`, `SPELL_POWERBOLT`), inside the `if (success > 0) { ... }` block, immediately after the existing damage/early-return guard:

```cpp
      if (damage(ch, vict, dam, <TYPE>, <PHYS_OR_MENTAL>) && (reflected || cast_by_npc)) {
        // ... existing comment ...
        return;
      }

      if (!reflected && ch->in_room != vict->in_room)
        ranged_response(ch, vict);
```

Keep each case's existing `damage(...)` arguments unchanged (Manabolt: `TYPE_MANABOLT_OR_STUNBOLT, PHYSICAL`; Stunbolt: `TYPE_MANABOLT_OR_STUNBOLT, MENTAL`; Powerbolt: `TYPE_POWERBOLT, PHYSICAL`). Do **not** add the trigger on the miss/`FAILED_CAST` branch. Do **not** add for non-COMBAT cast functions.

Guard rationale: `!reflected` avoids the swapped-self path; `ch->in_room != vict->in_room` limits to the new cross-room case; placed after the kill+early-return so reflected/NPC-kill exits are gone and a PC-kill that fell through leaves a dead/stunned victim that `ranged_response` itself ignores.

- [ ] **Step 2: Build**

Run: `docker compose build mud`
Expected: clean build.

- [ ] **Step 3: Manual verification (Docker runtime)**

Bring the stack up (`docker compose up -d db && docker compose up -d mud` or repo-normal flow). Manual checklist (two chars in adjacent, shootable rooms):

1. Same-room `Manabolt <name> light` still works.
2. Cross-room `Manabolt <name> light` through an open shootable exit resolves and hits.
3. Cross-room `AREA` target resolution works (nerped AREA combat ball resolves cross-room but deals no damage — expected).
4. Closed door / `EX_CANT_SHOOT_THROUGH` between rooms -> "You don't see anyone named...".
5. `Death Touch` (`TOUCH`) does NOT resolve across rooms.
6. Target beyond `find_sight(ch)` rooms NOT found.
7. Cross-room COMBAT hit triggers target `ranged_response` (ranged-armed NPC fires back / mobile melee NPC charges).
8. Same-room COMBAT cast does not spuriously trigger cross-room response.
9. Non-COMBAT cross-room-eligible SINGLE spell resolves cross-room but does NOT trigger `ranged_response`.

Record any blocker preventing runtime verification and the build result.

- [ ] **Step 4: Commit**

```bash
git add src/newmagic.cpp
git commit -m "feat: make cross-room combat spells trigger ranged response"
```

(If Tasks 1-3 were implemented as one clean increment, a single commit is acceptable; prefer one commit per task when each builds.)

---

## Self-Review

- Spec coverage: LOS resolution gated by SINGLE/AREA (Tasks 1-2) ✓; TOUCH/CASTER unchanged ✓; flat TN/no distance penalty ✓; mirror-standard-combat messages (no plumbing) ✓; COMBAT cross-room hit triggers `ranged_response` (Task 3) ✓; no door breaking / EX_CANT_SHOOT_THROUGH respected ✓; out-of-scope call sites untouched ✓.
- Type consistency: `get_spell_target_vis(ch, spell, name)` uses `int spell` matching all five cast function signatures; `find_sight` returns int; `ranged_response` returns bool.
- Known limits (per spec): nerped AREA combat balls resolve but don't damage/trigger; numbered cross-room targeting works via same `get_number` logic (kept) but was noted as a doc "left to builder" — implementation supports it naturally.
- No unit test seam (cast path needs loaded world; repo unit suite is pre-broken) — manual checklist is the gate.
