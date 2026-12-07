# Ranged spell line-of-sight targeting — design

## Intent

Ranged combat spells can currently only hit a target in the caster's own room,
because every cast path resolves its victim with `get_char_room_vis(ch, name)`,
which walks only `ch->in_room->people` (plus the caster's vehicle occupants).
The rulebook principle is: **if a target is in the caster's line of sight, it can
be targeted.** This change makes that true for ranged spells by reusing the same
line-of-sight (LOS) machinery the ranged-weapon system already uses.

Scope, as decided with the user:

- **All spells whose `target` field is `SINGLE` or `AREA`** gain cross-room
  LOS targeting. `TOUCH` (only *Death Touch*) and `CASTER` do not.
- **Flat, no distance penalty.** Visible ⇒ targetable; casting at a target two
  rooms out costs the same TN as same-room. (Distance penalty is a later
  iteration if wanted.)
- **Mirror standard combat.** Cross-room casts announce to both the caster's
  room and the target's room, exactly as a ranged weapon hit already does.

## Current state

- Cast entry points (all in `src/newmagic.cpp`):
  `cast_combat_spell` (1154), `cast_detection_spell` (1492),
  `cast_health_spell` (1948), `cast_illusion_spell` (2099),
  `cast_manipulation_spell` (2888). Each resolves `vict` with
  `get_char_room_vis(ch, name)` — same room only.
- `check_spell_victim()` (986) validates a *resolved* victim (ignore lists,
  astral reach, physical-vs-astral, elemental). It is not where the room
  restriction lives and is unchanged.
- `spell_types::target` (`src/awake.hpp:882`, `SINGLE=0 AREA=1 TOUCH=2 CASTER=3`)
  is descriptive metadata that nothing consumes today. Only *Death Touch* is
  `TOUCH`; every ranged spell (Manabolt/Powerbolt/Stunbolt + the “ball” variants,
  Flamethrower/Fireball/Laser/etc.) is `SINGLE` or `AREA`.
- Ranged-weapon LOS scan: `src/newfight.cpp:320-374`. For a defender in another
  room it loops `NUM_OF_DIRS`, walks up to
  `weapon_range = MIN(find_sight(ch), find_weapon_range(ch, weapon))` rooms in
  each direction using the door helper, and stops a direction at a
  closed/`EX_CANT_SHOOT_THROUGH` exit.
- `find_sight(ch)` (`src/fight.cpp:4997`) returns 1–4 (4 for high-level staff),
  reduced by rain/lightning outdoors. No weapon is needed.
- `EX_CANT_SHOOT_THROUGH` (`src/awake.hpp:710`) blocks shooting through an exit;
  `CAN_GO2(room, dir)` (`src/utils.hpp:398`) is true iff the exit exists, is a
  valid to-room, and is not `EX_CLOSED`.
- `raw_damage(ch, victim, …)` (`src/fight.cpp:3063`) takes both chars directly
  and has no same-room assumption — cross-room damage already works (the weapon
  scan relies on it).
- `ritualcast.cpp` resolves its victim with `get_char_room_vis` but is
  explicitly self-only (`ch != vict`), so it is out of scope.
- The six `get_char_room_vis` calls inside the five cast functions are at
  lines 1178, 1497, 1953, 2104, 2927, 2937 — that is the complete in-scope
  set. Other `get_char_room_vis`/`get_char_vis` call sites in `newmagic.cpp`
  are separate mechanics and are **intentionally out of scope**: `do_contest`
  (3335), `do_banish` (4486), `do_dispell` (5888), `do_heal` (5956),
  `do_subpoint` (6185), and the `POWER()` elemental-spirit functions
  (4759–5212). If a future iteration wants cross-room dispel/heal, that is a
  new change.

## Goals

- A `SINGLE`/`AREA` spell may resolve a victim that the caster can see in an
  adjacent room, within `find_sight(ch)` rooms, reachable in a straight line
  through shootable exits.
- Same-room targeting behaves exactly as today (no regression).
- `TOUCH`/`CASTER` spells keep same-room-only resolution.
- Cross-room hits read like a weapon hit: caster's room sees the cast, target's
  room sees the impact, target gets the standard victim text.
- A cross-room **COMBAT** spell hit makes the target fight back, exactly as a
  ranged weapon would: the target runs `ranged_response()` (opens fire if it
  wields a ranged weapon, charges if it's a mobile melee NPC).
- No new DB schema, no help-text change required (behavior is a relaxation, not a
  new command).

## Non-goals / anti-goals

- No distance penalty on the TN (flat). Adding one is a separate, later change.
- Spells do **not** break doors. A closed or `EX_CANT_SHOOT_THROUGH` exit blocks
  the LOS scan (the weapon scan lets NPCs break recently-closed doors; spells
  must not).
- No change to `get_char_room_vis` (used widely by give/tell/etc.).
- No change to `check_spell_victim` semantics.
- No numbered-target (`N.name`) resolution across rooms in this iteration
  (documented limitation; plain names and `self`/`me`/`myself` work).
- The `ranged_response` trigger applies only to the implemented COMBAT bolts
  (`Manabolt`/`Powerbolt`/`Stunbolt`) in `cast_combat_spell`. The nerped AREA
  combat spells are not cast to a hit, so they get no trigger now (revisit when
  implemented). Non-COMBAT categories never trigger it.

## Approaches considered (and the decision)

**Where to hook the new behavior.**

- **A. New wrapper + LOS helper (chosen).** Add a file-local
  `get_char_los_vis(ch, name)` that mirrors the `newfight` directional scan
  (read-only, no door-breaking, range = `find_sight(ch)`), and a thin
  `get_spell_target_vis(ch, spell, name)` that tries `get_char_room_vis` first,
  then — only if `spells[spell].target` is `SINGLE` or `AREA` — falls back to
  the LOS scan. Replace the six `get_char_room_vis` calls in the five cast
  functions with the wrapper. Centralizes the gate, leaves the widely-used
  `get_char_room_vis` untouched, and keeps each call site a one-line change.
- **B. Mutate `get_char_room_vis` to scan adjacent rooms.** Rejected: it is used
  by dozens of non-combat commands (give, tell, ask, etc.) that must stay
  same-room; the blast radius is far too large.
- **C. Put the fallback inside `check_spell_victim`.** Rejected: it receives an
  already-resolved victim, not a name, so it cannot perform name resolution.

**Scope / penalty / messages** were decided in conversation: all `SINGLE`/`AREA`
spells; flat TN; mirror standard combat (no new message plumbing — the existing
per-room `act(..., TO_ROOM)` stanzas already announce to both rooms).

## Behaviour (the chosen approach)

1. `get_char_los_vis(struct char_data *ch, const char *name)`:
   - For `dir` in `0..NUM_OF_DIRS`: start at `room = ch->in_room`,
     `nextroom = NULL`.
   - If the exit `dir` from `room` is not passable for LOS (no exit, invalid
     to-room, `EX_CANT_SHOOT_THROUGH`, or `EX_CLOSED`), skip that direction.
   - Otherwise walk `nextroom = EXIT2(room, dir)->to_room` for
     `distance = 1 .. find_sight(ch)`; at each room, scan `people` for a char
     `i` where `CAN_SEE(ch, i)` and the name matches
     (`isname` on keywords/name or `recog`), returning the first such `i`.
   - Advances a direction only while its exit stays shootable (mirrors
     `newfight`); stops the direction at a blocking exit. Returns `NULL` if no
     direction yields a match.
   - Read-only: it never breaks or damages a door (unlike the weapon helper).
2. `get_spell_target_vis(struct char_data *ch, int spell, const char *name)`:
   `vict = get_char_room_vis(ch, name); if (!vict &&
   (spells[spell].target == SINGLE || spells[spell].target == AREA))
   vict = get_char_los_vis(ch, name); return vict;`
3. Replace the six `get_char_room_vis(ch, …)` calls in the five cast functions
   with `get_spell_target_vis(ch, spell, …)`. Preserve each call's surrounding
   condition (e.g. `if (*buf1) …`, the `mob` short-circuit in the manipulation
   default branch).
4. `check_spell_victim` and all message code run unchanged. If the LOS scan
   returns `NULL`, the existing “You don't see anyone named '%s' here.” message
   is shown, identical to a same-room miss.
5. **COMBAT spell hits trigger `ranged_response()` (the target fights back).**
   In `cast_combat_spell`, after a successful, non-reflected hit that leaves the
   target alive, if the target is in a different room from the caster (a ranged
   target), call `ranged_response(ch, vict)` — the same function the weapon
   system calls (`src/fight.cpp:5718`: “Only do ranged_response if the victim
   survived the hit”). This makes the target open fire or charge, just as if
   shot by a weapon.
   - Guard: `!reflected && ch->in_room != vict->in_room`. `ranged_response`
     itself re-checks survival (`GET_POS(vict) > POS_STUNNED`) and same-room
     (it returns `FALSE` when they share a room), so the guard is explicit but
     partially redundant. Place the call after each case's
     `if (damage(ch, vict, …) && (reflected || cast_by_npc)) return;` death
     check, so a target the spell killed (the PC-caster path does not
     early-return) is skipped by the survival re-check.
   - Add `extern bool ranged_response(struct char_data *ch, struct char_data
     *vict);` to `newmagic.cpp` (it is currently undeclared there).
   - Scope: the `ranged_response` trigger lives only in `cast_combat_spell`.
     The AREA combat spells (`Manaball`/`Powerball`/`Stunball`/`Fireball`/…)
     are currently nerped (`spell_is_nerp`, `src/utils.cpp:5083`) — they deal no
     damage and reach no hit code, so there is nothing to trigger. When those
     spells are implemented they will need the same trigger; that is out of
     scope here. Non-COMBAT categories (manipulation, healing, detection,
     illusion) do **not** trigger `ranged_response`.

## Constraints

- Match the existing codebase style (brace style, `act`/`send_to_char`,
  `EXIT2`/`CAN_GO2`/`CAN_SEE` helpers).
- Keep the diff reviewable: the LOS scan is a near-verbatim adaptation of
  `newfight.cpp:320-374` with the door-breaking side effect removed.
- No DB schema change; no help-text change.
- Build and test through the repo's Docker workflow; do not install host packages.

## Verification

- Compile clean (no new warnings) via `make -C src` in the dev container.
- Manual checks with two PCs in adjacent, shootable rooms:
  1. Same-room cast still works (Manabolt on someone in your room).
  2. Cross-room `SINGLE` cast lands: e.g. `Manabolt <name>` on a target one
     room away through an open, shootable exit.
  3. Cross-room `AREA` **target resolution** works: the target in another room
     is found (the LOS scan fires for `AREA` too). A nerped AREA combat spell
     like `Manaball`/`Fireball` resolves the cross-room target but deals no
     damage until implemented; an implemented AREA effect (if any) applies
     cross-room.
  4. A target in a room reachable only through a closed or
     `EX_CANT_SHOOT_THROUGH` exit is **not** found.
  5. `Death Touch` (`TOUCH`) still refuses to target across rooms.
  6. Target beyond `find_sight(ch)` rooms is not found.
  7. Both rooms see the impact; target gets the victim text (mirror standard
     combat).
  8. A cross-room **COMBAT** hit makes the target fight back: e.g. `Manabolt
     <name>` at a target in an adjacent room causes that target to
     `ranged_response` — open fire if it wields a ranged weapon, or charge if
     it's a mobile melee NPC (same as being shot). A `Death Touch` or a
     non-COMBAT spell does **not** trigger it.
  9. A same-room COMBAT cast does not double-trigger `ranged_response`
     (the precondition bails when they share a room).
- No new unit test seam: the cast path depends on loaded world/room data and
  has no existing unit-test harness (the repo's unit suite is pre-broken). The
  manual checklist above is the gate.

## Left to the builder

- Exact wording of any new diagnostics (only if the LOS scan needs one beyond
  the existing “You don't see anyone named '%s' here.”).
- Whether to support numbered targets across rooms (deferred; document it).
- Placement of the two helpers (file-local in `newmagic.cpp`, near the cast
  functions) vs. a handler location; expected file-local in `newmagic.cpp`.
- Whether a later iteration adds the `+2 × distance` TN penalty to mirror
  weapons (explicitly out of scope here).
