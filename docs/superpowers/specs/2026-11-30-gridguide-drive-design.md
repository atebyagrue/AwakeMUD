# GridGuide `DRIVE` subcommand — design

## Intent

Let a driver engage autonav to a raw GridGuide coordinate pair without first
saving it as a named favorite. Useful when someone gives you coordinates in
character, when borrowing a vehicle whose favorites you don't control, and to
avoid burning autonav slots on one-off trips.

Command: `GRIDGUIDE DRIVE <x> <y>`.

## Goals

- Add `DRIVE` to `ACMD(do_gridguide)` in `src/act.drive.cpp`.
- Resolve the coordinate pair to a room and engage autonav exactly like
  `GRIDGUIDE <location>` does.
- Share the engage path with the existing named-destination flow so the two
  cannot drift.
- Keep the existing failure cases (not in a vehicle, astral, aircraft, no
  autonav, hood up, no control, no room) unchanged.
- Update player-facing help.

## Non-goals

- No bare `GRIDGUIDE <x> <y>` form; the subcommand is literal.
- No new jurisdiction restriction beyond room legality and path availability.
  (Same practical reach as `GRIDGUIDE ADD <name> <x> <y>` followed by
  `GRIDGUIDE <name>`.)
- No changes to the taxi coordinate parser or to the autonav movement loop.
- No favorites are created, modified, or deleted; no slot is consumed.
- No DB schema changes.

## Approaches considered

**A. Extract a shared engage helper (chosen).** Move the existing tail of the
named-destination path into a file-local helper. The named path and the new
`DRIVE` path both resolve a `target_room` and call it.
Trade-off: touches the working named path, so that path needs a regression
check; in exchange both entry points share one implementation.

**B. Duplicate the engage tail in a new branch.** Lower immediate risk, but
~20 duplicated lines that will drift. Rejected.

**C. Synthesize a temporary `grid_data` entry and reuse the named path.**
Heap churn and cleanup/failure edge cases for no benefit. Rejected.

## Behaviour

Parsing stays as-is: `two_arguments(argument, arg, buf2)`, with `argument`
holding the remainder.

1. The existing `STOP` branch runs first, unchanged.
2. New `DRIVE` branch immediately after `STOP`, before the `!*buf2`
   named-destination branch:
   - Match the keyword exactly with `!str_cmp(arg, "drive")`. Do not accept
     abbreviations: `GRIDGUIDE d <favorite>` must remain `DELETE`, and favorite
     names beginning with `d`/`dr`/`dri`/`driv` must remain reachable.
   - Apply the same moving-vehicle control guard as the named path: if
     `veh->cspeed > SPEED_IDLE` and the character is not piloting or remote
     rigging, print "You don't have control over the vehicle." and return.
   - If `buf2` or the remainder is empty: print a usage line
     (`Syntax: GRIDGUIDE DRIVE <coordinate> <coordinate>`), return.
   - Parse `x = atol(buf2)`, `y = atol(argument)`.
   - Resolve with `vnum_from_gridguide_coordinates(x, y, ch, veh)` (vehicle-aware,
     unlike `ADD`, so an inaccessible destination is rejected up front with the
     validator's message).
   - On `<= 0`: print "Those co-ordinates seem invalid." and return.
   - Call the shared engage helper with the resolved room.
3. Named-destination branch: resolve `target_room` as today, then call the same
   helper.
4. `ADD` / `DEL` / unrecognized branches unchanged.

Engage helper (file-local):

```cpp
static bool engage_gridguide(struct char_data *ch, struct veh_data *veh, vnum_t target_room)
```

Contents are the existing block moved verbatim: `find_first_step` availability
check with "That destination is currently unavailable.", `load_vehicle_brain`
when empty, set `veh->dest` and `SPEED_CRUISING`, clear `AFF_PILOT`/`AFF_RIG`
when piloting, and the remote-rigging kick-out / normal "autonav beeps" messages.
Returns `false` only for the unavailable case.

## Constraints

- Do not alter behaviour or message text of the existing named-destination path.
- Use the codebase's existing helpers (`vnum_from_gridguide_coordinates`,
  `find_first_step`, `load_vehicle_brain`, `send_to_char`/`send_to_veh`) rather
  than introducing parallel logic.
- Keep the diff reviewable: the helper body should be a move, not a rewrite.

## Help updates

Help content is loaded from the `help_topic` table, not from `lib/text/help/`.

- `SQL/helpfile_expansion.sql`: add `GRIDGUIDE DRIVE <coordinate> <coordinate>` to
  the usage block and a sentence explaining one-shot coordinate navigation; keep
  the existing `ON DUPLICATE KEY UPDATE` pattern.
- `SQL/Migrations/gridguide_drive.sql`: new migration with the same
  insert/update for already-installed databases.
- `lib/text/help/gridguide`: update the repo mirror for consistency (not read at
  runtime).

## Verification

- Compile: `make -C src` in the normal dev configuration; no new warnings.
- In-game manual checks:
  1. `GRIDGUIDE` list still renders, including current coordinates.
  2. `GRIDGUIDE <favorite>` still engages, moves, and shuts off on arrival.
  3. `GRIDGUIDE DRIVE <x> <y>` engages and best-effort reaches a legal road
     destination.
  4. `GRIDGUIDE DRIVE` and `GRIDGUIDE DRIVE <x>` print the usage line.
  5. Invalid/mismatched pair prints the invalid-coordinates message; vehicle
     stays put.
  6. Unreachable but legal pair prints "That destination is currently
     unavailable."
  7. Vehicle-incompatible destination is rejected with the validator's message.
  8. `GRIDGUIDE STOP` still halts; `ADD`/`DEL` still work and the favorite list
     is unchanged after a `DRIVE`.
  9. Remote-rigged `DRIVE` kicks the rigger out as named gridguide does.
- No new unit test: `vnum_from_gridguide_coordinates` depends on loaded world
  data, and the ACMD path has no existing test seam. Manual checks above are the
  gate.

## Risks

- Moving the engage block could subtly change the named path. Mitigation: move
  the code verbatim, diff the helper body against the removed block, and run
  check 2 above.
- `atol` accepts trailing junk; acceptable, matching `ADD` and taxi behaviour.
  `GRIDGUIDE DRIVE <x> <y> extra` ignores `extra`.

## Left to the builder

- Exact wording of the usage line and any extra validator-specific error
  messages.
- Whether to keep the helper `static` in `act.drive.cpp` (expected) or expose it
  elsewhere if a second caller appears later.
- Migration file naming and whether the mirror help file is updated in the same
  commit.
