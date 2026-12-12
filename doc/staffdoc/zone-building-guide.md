# Building Your First Zone: A Beginner's Guide

This guide walks you through building a zone in AwakeMUD with the in-game OLC (online creation) tools, from an empty number range to a finished area that's ready for review. It assumes you can log in as a builder and have never built anything before.

For full details on each editor's menu options, see the reference pages next to this one:

- [redit.md](redit.md): rooms, exits, room flags, jackpoints
- [medit.md](medit.md): mobs (NPCs)
- [iedit.md](iedit.md): items

---

## 1. Key ideas

**Zone.** A zone is a numbered block of content. Zone `N` owns every vnum from `N*100` up to its **top** (by default `N*100 + 99`). For example, zone 100 owns vnums 10000–10099.

**Vnum (virtual number).** This is the ID of a room, mob, item, vehicle, shop, quest, or Matrix host. Each type has its own numbering, so room 10005, mob 10005, and item 10005 can all exist together. Builders usually use that on purpose: mob 10005 is the bartender who stands in room 10005.

**Prototype vs. instance.** When you edit a mob or item, you're editing its *prototype*, which works like a template. Nothing appears in the world until something *loads* an instance of it. That's what zone commands do.

**Zone commands (resets).** Each zone has an ordered list of commands like "load mob 10002 into room 10002" or "give item 10001 to that mob." The list runs when the game boots and again every time the zone **resets**. Rooms and exits are permanent, but mobs and items in your zone only show up because a zone command put them there.

**Where it's stored.** OLC writes plain-text files under `lib/world/`:

| Content              | File                  | Editor             |
| -------------------- | --------------------- | ------------------ |
| Zone data & commands | `lib/world/zon/N.zon` | `zedit`            |
| Rooms                | `lib/world/wld/N.wld` | `redit`            |
| Mobs                 | `lib/world/mob/N.mob` | `medit`            |
| Items                | `lib/world/obj/N.obj` | `iedit`            |
| Shops                | `lib/world/shp/N.shp` | `sedit`            |
| Quests               | `lib/world/qst/N.qst` | `qedit`            |
| Vehicles             | `lib/world/veh/N.veh` | `vedit`            |
| Matrix hosts / IC    | `lib/world/mtx/N.mtx` | `hedit` / `icedit` |

Each folder also has an `index` file listing which zone files to load. OLC keeps both the data files and the index files up to date, so you shouldn't hand-edit any of them on a running game.

---

## 2. Before you start: access

You need three things:

1. **Builder level (2) or higher.** All the OLC commands (`redit`, `medit`, `iedit`, `zedit`, `dig`, `zreset`, and so on) require it.
2. **The OLC flag on your character.** Without it you'll see a "you need OLC" message. Staff set it for you (see section 3).
3. **Editor rights on your zone.** Each zone has up to five editor ID slots. Only someone at level 8 (VP) or higher can add you, and admins can edit any zone.

Also, a **new zone** can only be *created* by level 6 (Executive) or higher. As a beginner, you'll normally ask staff to create your zone and add you as an editor. Then you build inside it.

> **Tip:** Build on the **build port**, not the live game. The build port is the binary compiled with `-DIS_BUILDPORT`; see `src/Makefile`. Zones that aren't approved can't be reached by players anyway, but the build port is where builders are expected to work.

---

## 3. Using OLC

OLC (online creation) is the set of building tools inside the game. There's no separate program: you log in to the game and type editor commands, and each one opens a menu.

### Getting OLC working

If a building command refuses to run, check these in order.

1. **Is OLC switched on for the whole game?** It's on when the game starts. It's off for a moment during a copyover, and the game turns it off by itself if it runs out of memory. If you see "OLC has been disabled," someone at level 7 or above types `olc` to turn it back on.

   > **Careful:** `olc` switches OLC to the opposite state each time. If you type it while OLC is already on, you turn it *off* for everyone. Only use it after you've seen the "disabled" message.

2. **Does your character have the OLC flag?** Without it, building commands say you need OLC. An admin (level 9 or above) sets it with:
   ```
   set <character> olc on
   ```
   This works on your own character too. Promoting someone with `advance` does **not** set the flag, so new staff usually need this step. Level-10 characters don't need the flag.

3. **Are you an editor of the zone?** Levels 9 and 10 can edit any zone. Everyone else must be listed in the zone's editors. A level-8+ staff member adds you in `zedit` (option 7, "Editors"), using your character's ID number. `stat <character>` shows the ID number as "IDNum".

### The editors

| Command                         | Edits                              | Notes                                                                |
| ------------------------------- | ---------------------------------- | -------------------------------------------------------------------- |
| `redit [vnum]`                  | Rooms                              | No vnum means the room you're standing in. See [redit.md](redit.md). |
| `medit <vnum>`                  | Mobs (NPCs)                        | See [medit.md](medit.md).                                            |
| `iedit <vnum>`                  | Items                              | See [iedit.md](iedit.md).                                            |
| `zedit`                         | Zone settings and zone commands    | See sections 6 and 10.                                               |
| `sedit <vnum>`                  | Shops                              |                                                                      |
| `vedit <vnum>`                  | Vehicles                           |                                                                      |
| `qedit <vnum>`                  | Quests                             | Level 4 (Fixer) and above.                                           |
| `hedit <vnum>`, `icedit <vnum>` | Matrix hosts and IC                |                                                                      |
| `houseedit`                     | Apartments and apartment complexes |                                                                      |
| `helpedit <topic>`              | Help topics shown by `help`        | Level 9 (Admin) and above.                                           |

If you give a vnum that doesn't exist yet, the editor asks whether to create it. The vnum must fall inside a zone you can edit.

### How the menus work

- **Choosing options:** each menu lists numbered or lettered options. Type the number or letter and press Enter, then answer the prompt that follows.
- **Leaving:** type `q` to quit. The editor asks "Do you wish to save any changes?" Answer `y` to save or `n` to throw your changes away.
- **Saving:** saving writes straight to the files in `lib/world/` and takes effect in the game at once. There's no undo, so if you're experimenting, `rclone`, `mclone` or `iclone` the original first and work on the copy.

### Writing long text

Descriptions open a text editor instead of a one-line prompt.

- Type your text over as many lines as you like.
- Put `@` on a line by itself to finish and keep the text.
- Type `$abort` on a line by itself to cancel and keep the old text.
- Colour codes such as `^W` (white) and `^n` (back to normal) work in names and descriptions. Close every colour with `^n`.

### While you're in an editor

- **You leave the room.** The game takes you out of the world while you edit and puts you back when you quit.
- **You miss messages.** You won't see room messages or channels, and players who try to send you a tell are told you're editing. Look at your tells and channel history afterwards.
- **Finish before a copyover.** The game turns OLC off during a copyover, so save and quit before one starts.

---

## 4. Flags (bitvectors)

Many settings are simple on/off switches called **flags**. A room is either `INDOORS` or it isn't; a mob is either `SENTINEL` or it isn't. Each group of flags is stored as a **bitvector**: one long number where every bit (binary digit) is one flag, 1 for on and 0 for off. Each group can hold up to 127 flags.

### Where you'll meet them

| Editor                     | Flag groups                              |
| -------------------------- | ---------------------------------------- |
| `redit`                    | Room flags (option 4)                    |
| `medit`                    | Mob flags and affect flags               |
| `iedit`                    | Extra flags, wear flags and affect flags |
| `vedit`, `sedit`, `icedit` | Vehicle flags, shop flags and IC options |

What each room flag does is listed in [redit.md](redit.md#room-flags), and mob flags are in [medit.md](medit.md#mob-flags).

### Turning flags on and off

When you pick a flag option, the editor lists every flag with a number and shows what's **Currently set**.

1. Type a flag's number to **switch it**: on if it was off, off if it was on.
2. The list appears again with the change. Keep typing numbers to set more flags.
3. Type `0` to go back to the main menu.

Some flags are marked **[don't set]**, because the game sets or uses them itself. Leave those alone. A few need a higher staff level; for example, helipad and runway room flags.

> **Room flags are listed alphabetically.** In `redit`, the numbers in the flag menu are positions in an alphabetical list, not the flag's position in the bitvector. Old and internal-only room flags (such as `DARK`, `LOW_LIGHT`, `DEATH` and `TUNNEL`) are hidden from the menu. For darkness, use the room's **Light Level** option instead. In `medit` and `iedit`, flags are listed in bitvector order, so menu number 1 is bit 0, number 2 is bit 1, and so on.

### How flags look in the files

OLC saves each bitvector as a string of 1s and 0s:

- **Read it right to left.** The rightmost digit is flag 0, the next one to the left is flag 1, and so on.
- **Leading zeros are dropped,** so the string is only as long as the highest flag that's on.
- **`0` on its own** means no flags are set.

The flag names, in bitvector order, are in [src/constants.cpp](../../src/constants.cpp): `room_bits` (rooms), `action_bits` (mob flags), `affected_bits` (affect flags), `extra_bits` (item extra flags) and `wear_bits` (wear flags).

**Examples from the world files:**

| In the file                            | Bits that are on | Meaning                                                                               |
| -------------------------------------- | ---------------- | ------------------------------------------------------------------------------------- |
| Room: `Flags: 1000`                    | 3                | `INDOORS`                                                                             |
| Mob: `MobFlags: 1010`                  | 1 and 3          | `SENTINEL` and `ISNPC`                                                                |
| Item: `WearFlags: 1000000000000000001` | 0 and 18         | `TAKE` and `BACK`: it can be picked up and worn on the back, like the rucksack #25586 |

To decode one yourself, number the digits from the right starting at 0, note which positions hold a 1, and look those positions up in the matching list.

> **Use OLC to change flags.** Editing the files by hand only works while the game is stopped, because the game overwrites them the next time anyone saves that zone in OLC. A typo in a flag string silently turns on the wrong flag.

### For coders: adding a new flag

Files store flag *positions*, not names, so a new flag must always go at the **end** of its group:

1. In [src/awake.hpp](../../src/awake.hpp), give the new flag the next unused number and raise the group's count by one (for example `ROOM_MAX` or `MOB_MAX`).
2. In [src/constants.cpp](../../src/constants.cpp), add its name at the end of the matching list, just before `MAX_FLAG_MARKER`. Room flags also need a line added to `room_flag_explanations`.

If you insert a flag in the middle or reorder a list, every flag after it shifts by one, and every room, mob or item already saved with those flags silently changes meaning.

---

## 5. Pick your zone and switch to it

Most OLC commands act on your **current zone**:

```
zone            -> shows your current zone number
zswitch 250     -> makes zone 250 your current zone (you must be one of its editors)
```

Running `redit <vnum>` also switches your current zone to the zone that vnum belongs to.

To see which zone numbers exist, use `show zones`. When you pick a number for a new zone, remember that the space between two zones limits how big the lower one can grow. If you're the last zone, `top` can go up to `N*100 + 499`. Otherwise it must stay below the next zone's first vnum.

---

## 6. Create (or review) the zone record

With your current zone set, type:

```
zedit
```

If the zone doesn't exist yet and you're allowed to create it, the game asks "Create it?" Otherwise it asks "Edit it?" Answer `y` to get the zone data menu:

| Option     | Field                                    | What it means                                                                                                                                                                               |
| ---------- | ---------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1          | **Name**                                 | The zone's display name. Keep it descriptive: `Redmond: The Barrens Stuffer Shack`.                                                                                                         |
| 2          | **Top of zone**                          | The highest vnum this zone owns. Defaults to `N*100+99`.                                                                                                                                    |
| 3          | **Lifespan**                             | Minutes between resets (0–1440). 15–30 is typical for a populated area.                                                                                                                     |
| 4          | **Reset mode**                           | *Don't reset*, *Reset only if no PCs are in the zone*, or *Always reset*. "No PCs" is the safe default, because it avoids mobs appearing in front of players.                               |
| 5          | **Security**                             | Matrix security rating used for the area.                                                                                                                                                   |
| 6          | **Jurisdiction**                         | Seattle, Portland, Caribbean, Ocean, or CAS. Never pick "Secret".                                                                                                                           |
| 9          | **Is PGHQ**                              | Only for player-group headquarters zones. Leave it at *no*.                                                                                                                                 |
| D          | **Default Background Count**             | The magical background (aura type and force) that **new rooms** in this zone start with. Set it *before* you dig if the whole area is, say, a toxic wasteland. Existing rooms don't change. |
| 7, 8, A, L | Editors / Restricted / Approved / Locked | Staff-only fields. You won't see them, or you can't change them.                                                                                                                            |

Press `q`, then `y` to save. The zone is written to `lib/world/zon/N.zon` right away.

---

## 7. Plan your map first

Before typing anything, sketch your area on paper or in a text file:

```
        [10003 Back Office]
              |
[10001 Alley]-[10002 Bar Floor]-[10004 Kitchen]
              |
        [10000 Street Entrance]  <-- connects to existing zone
```

Write down:

- **Room vnums.** Number them in a sensible order; your first room is `N*100`.
- **Which existing room your zone connects to.** You'll need its vnum and editor access to *that* zone too, or a staff member to make the link. Leave this until the end (see section 13).
- **Mobs and items** you'll need, with planned vnums.

---

## 8. Build rooms

### Fast way: `dig`

Stand in a room you can edit and type:

```
dig <direction> <new vnum> [optional room name]
```

For example, `dig north 10001 A Grimy Alley` does two things at once:

- creates room 10001 (if it doesn't exist yet) and saves it, and
- makes a **two-way** exit: north from where you stand, and south from 10001 back to you.

Related commands:

- `oneway <direction> <vnum>`: makes an exit only in one direction.
- `undig <direction>`: removes the exit in that direction.
- `rclone <old vnum> <new vnum>`: copies an existing room into a new vnum. Handy for stretches of similar corridor.

Then `goto 10001` to walk in and keep digging.

### Writing the room: `redit`

`redit` alone edits the room you're standing in; `redit <vnum>` edits (or creates) that vnum. The important fields are:

- **1) Room Name**: a short title, e.g. `A Grimy Alley`.
- **2) Room Desc**: what `look` shows. Type it into the text editor that opens, then end with `@` on a blank line.
- **3) Night Desc**: optional; replaces the description at night.
- **4) Room Flags**: `INDOORS` for interiors, `ROAD` where cars can drive, `GARAGE`, `STORAGE`, `PEACEFUL` (use sparingly), and so on. The full list is in [redit.md](redit.md#room-flags), and some flags are marked "do not set."
- **6–f) Exits**: edit an exit's description, add a door (with a key vnum, a lock rating, and a hidden rating), and so on.
- **h) Light Level**, **i) Smoke**, **k) Background Count**: set these to match the setting.
- **l) Extra Descriptions**: hidden details players can `look` at. Hint at the keywords in the main description.

Quit with `q` and save. Rooms are written to `lib/world/wld/N.wld` right away.

> **Common mistake:** In the exit editor, if you decide you *don't* want the exit, leave with **"Purge exit"**. Otherwise you end up with an exit leading to "A Bright Light."

Use `rlist <first> <last>` to see every room you've made, e.g. `rlist 10000 10099`.

---

## 9. Create mobs and items

### Mobs: `medit <vnum>`

`medit 10002` asks whether to create mob 10002. Fill in the keywords, the short description ("a tired bartender"), the long description (the line shown in the room), the full description, its attributes and skills, and its flags (e.g. `SENTINEL` so it stays put, `AGGRESSIVE` for hostile NPCs). See [medit.md](medit.md) for every field.

Other mob commands:

- `mclone <old> <new>`: copies an existing mob.
- `mlist <first> <last>`: lists your mobs.

### Items: `iedit <vnum>`

`iedit 10001` creates an item. Choose its **type** first (weapon, armor, container, drink, key...), because the type decides which value fields appear. See [iedit.md](iedit.md).

Other item commands:

- `iclone <old> <new>`: copies an existing item.
- `ilist <first> <last>`: lists your items.

To test a prototype on the spot, use `wizload mob <vnum>` or `wizload obj <vnum>`. Clean up with `purge`.

Shops (`sedit`), quests (`qedit`, Fixer level and up), vehicles (`vedit`), and Matrix hosts (`hedit`/`icedit`) are built the same way: create the prototype first, then hook it up.

---

## 10. Populate the zone with zone commands

This step makes your mobs and items actually appear. Making the mob prototype is not enough; you also need a zone command to load it.

```
zlist           -> show your zone's command list, numbered from 0
zedit add       -> add a new command at the end
zedit <n>       -> edit command n
zedit insert <n>-> insert a new command before command n
```

Each command has a **Type**, a **Conditional**, and type-specific arguments.

### Command types

| Menu key | Type                                   | What it does                                                                       |
| -------- | -------------------------------------- | ---------------------------------------------------------------------------------- |
| 1        | **MOB** (`M`)                          | Loads a mob into a room. Option 6 can load several at once.                        |
| 2        | **OBJECT** (`O`)                       | Loads an item on the floor of a room.                                              |
| 3        | **PUT** (`P`)                          | Puts an item inside a container item that's already loaded.                        |
| 4        | **EQUIP** (`E`)                        | Equips an item on the **last mob loaded**, in a chosen wear slot.                  |
| 5        | **GIVE** (`G`)                         | Puts an item in the **last mob loaded**'s inventory.                               |
| 6        | **REMOVE** (`R`)                       | Removes an item from a room.                                                       |
| 7        | **DOOR** (`D`)                         | Sets a door to open, closed, or closed-and-locked.                                 |
| 8        | **GIVE NUMBER** (`N`)                  | Gives the last mob several copies of an item.                                      |
| 9        | **CYBER/BIOWARE** (`C`)                | Installs 'ware into the last mob loaded.                                           |
| 0        | **VEHICLE** (`V`)                      | Loads a vehicle into a room.                                                       |
| A        | **DRIVER/PASSENGER** (`S`)             | Loads a mob into the **last vehicle loaded**.                                      |
| B        | **UPGRADE** (`U`)                      | Mounts an item on the last vehicle.                                                |
| C        | **CARRIED** (`C` in menu, `I` in file) | Puts cargo into the last vehicle.                                                  |
| D        | **HOST** (`H`)                         | Loads an item into a Matrix host.                                                  |
| n        | **NOTHING**                            | Turns the command into a no-op. Use this to "delete" a command you no longer want. |

### The conditional ("Always" vs. "If Last")

- **Always:** the command runs every reset.
- **If Last:** the command runs only if the command right before it ran.

Set the gear commands that follow a mob to **If Last**. Then, if the mob doesn't load (because it's already at its limit), its gear doesn't load either and pile up somewhere.

### The "Maximum number" field

This field decides whether a reset loads another copy:

| Value         | Meaning                                                                                                                 |
| ------------- | ----------------------------------------------------------------------------------------------------------------------- |
| `-1`          | No limit: loads every reset. **Avoid this for items**, because they pile up.                                            |
| `0`           | "Once at boot." On this codebase it's treated as **max 1 in that room**.                                                |
| positive `X`  | Loads until there are `X` in the **whole game**.                                                                        |
| negative `-X` | Room limit: no more than `X-1` in that room (or container/inventory). `-2` means "max 1 here," `-3` means "max 2 here." |

For a typical NPC that should always be there, use `-2` (one in that room).

### Worked example

A bartender in room 10002 holding a shotgun and wearing a vest, plus a locked back-office door:

```
 0) MOB    Always    mob 10002 (a tired bartender)   max -2  in room 10002
 1) EQUIP  If Last   obj 10010 (an armored vest)     max -2  at BODY
 2) GIVE   If Last   obj 10011 (a sawn-off shotgun)  max -2
 3) DOOR   Always    room 10002, north, closed and locked
```

To build it:

1. `zedit add`, press `1` for Type, choose `1` (MOB). Set `3` to mob 10002, `4` to max `-2`, and `5` to room 10002. Then `q` and `y`.
2. `zedit add`, Type `4` (EQUIP), Conditional `2` (If Last). Set the object, max, and wear position. Save.
3. `zedit add`, Type `5` (GIVE), If Last. Set the object and max. Save.
4. `zedit add`, Type `7` (DOOR). Set the direction, room, and state. Save.

Each saved command is written to `N.zon` right away.

> **Order matters.** EQUIP, GIVE, GIVE NUMBER, and CYBER always apply to the most recently loaded mob, and PUT looks for an already-loaded copy of the container. So always list the "parent" (mob, container, or vehicle) *directly before* its children.

---

## 11. Test it

```
zreset <zone number>    -> run your zone's command list right now
zreset .                -> reset the zone you're standing in
```

You can only `zreset` the zone you've `zswitch`ed to (admins can reset any zone).

Then walk the whole area and check:

- [ ] Every room has a real name and description, not "An unfinished room."
- [ ] Every exit leads where it should, and the return exit exists. `dig` does this for you; `oneway` doesn't.
- [ ] No exits lead to "A Bright Light."
- [ ] Mobs appear where they should, with their gear.
- [ ] Running `zreset` several times doesn't stack duplicate mobs or items. If it does, fix the "Maximum number" values.
- [ ] Doors open, close, and lock as intended, and keys work.
- [ ] Flags make sense: `INDOORS` inside, `ROAD` only where cars belong.

Then run the built-in checker:

```
audit <zone number>
```

`audit` scans your rooms, mobs, items, quests, shops, vehicles, hosts, IC, and zone commands for common problems. Anything it flags needs a second look, though not every flag is a real problem. A clean audit doesn't prove the zone is perfect, either.

---

## 12. Submit it for review

When you're done, stand **anywhere inside your zone** and type:

```
audit submit confirm
```

This **removes every editor ID from the zone**, including yours, and notifies staff that it's ready for review. You won't be able to edit it until staff give you access again, so finish everything first.

---

## 13. Connecting and approval (staff side)

These steps are done by staff, but it helps to know about them:

- **Approved for Player Use** (zone field `A`, level 4+): until a zone is approved, the game treats it as unconnected. Mortals can't use some travel shortcuts into it, and money and items from unapproved zones are restricted.
- **Linking the zone into the world.** Someone with edit access to the *neighbouring* zone adds the exit from the existing world into your entrance room.
- **Editing Restricted to 9+** (zone field `8`): locks a finished zone so only admins can change it.

---

## Quick reference

| Task                                     | Command                                               |
| ---------------------------------------- | ----------------------------------------------------- |
| Let a character build (admin)            | `set <character> olc on`                              |
| Turn OLC back on for everyone (level 7+) | `olc`, only after seeing "OLC has been disabled"      |
| Show / change current zone               | `zone`, `zswitch <zone>`                              |
| Zone settings                            | `zedit`                                               |
| Zone commands                            | `zlist`, `zedit add`, `zedit <n>`, `zedit insert <n>` |
| Make a room + two-way exit               | `dig <dir> <vnum> [name]`                             |
| One-way exit / remove exit               | `oneway <dir> <vnum>`, `undig <dir>`                  |
| Edit a room                              | `redit [vnum]`                                        |
| Copy a room / mob / item                 | `rclone`, `mclone`, `iclone <old> <new>`              |
| Edit a mob / item / vehicle              | `medit`, `iedit`, `vedit <vnum>`                      |
| List rooms / mobs / items                | `rlist`, `mlist`, `ilist <first> <last>`              |
| Spawn a prototype to test                | `wizload mob\|obj <vnum>`                             |
| Go somewhere                             | `goto <room vnum>`                                    |
| Re-run zone commands                     | `zreset <zone>` or `zreset .`                         |
| Check for problems                       | `audit <zone>`                                        |
| Hand in for review                       | `audit submit confirm` (stand in the zone)            |

## Beginner tips

- **Save often.** Each editor saves when you quit it and answer `y`. If you answer `n`, your changes are thrown away.
- **Use your vnums in order.** Keep rooms, mobs, and items in sensible ranges so `rlist`, `mlist`, and `ilist` stay readable.
- **Clone instead of starting from scratch.** Find a similar mob or item in an existing zone and `mclone` or `iclone` it into your range, then change it.
- **Write for every reader.** Many players use screen readers, so put the important information in the text itself, not only in ASCII art or colour.
- **Use colour codes with restraint.** Codes like `^W`, `^c`, and `^n` (reset) work in descriptions. Always close a colour with `^n`.
