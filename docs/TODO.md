# TODO

## Setup
### President User
- You can do so in game (max 9)
	- `advance <name> 10`
- shell into the db container
	- `docker-compose exec db mysql -u root -p AwakeMUD`
- find the pfile record
	- `SELECT idnum, Name, Rank FROM pfiles WHERE Name = 'root';`
- mysql set
	- `UPDATE pfiles SET Rank = 10 WHERE idnum = 1;`
- verify & exit
	- `SELECT idnum, Name, Rank FROM pfiles WHERE idnum = 1;`
- log into MUD & check
	- `wizhelp`

### Password Reset
- grep "awake_root_password" .
	- docker-compose.yaml
		- ENV_VAR
		- healthcheck
- grep "awake_dev_password" .
	- entrypoint.sh
		- const char \*mysql_password
	-  docker-compose.yaml
		- ENV_VAR
- NOTE: if src/mysql_config.cpp exists from previous deployment, it will need to be deleted as it contains the password & is generated when first run.

## Items
- DONE: gridguide drive X, Y
  - last blow gets XP
  - follower/group doesn't help
  - Notes
    - the controller is stored as GET_ACTIVE(spirit), holding the summoner's player idnum
    - Players: track targeted at a spirit or elemental that has a controller (newmagic.cpp:5747) switches the target to its online summoner and tracks them.
    - Staff: stat on a mob shows "Master is:" (act.wizard.cpp:1744), which is the follow master. It doesn't print GET_ACTIVE at all. A small contribution would be to add a "Controller:" line to mob stat for spirits and elementals, and a find_spirit_controller() helper so the three copies of that loop can share one function.
    - does it track karma gained? NO ~~award on disband?~~
  - When the spirit is the killer, the kill code at fight.cpp:3710-3742 runs like this:
    - calc_karma(spirit, victim) returns 0, because the killer is an NPC (fight.cpp:1207).
    - gain_karma(spirit, 0, ...) then runs. NPCs do have a karma field, and there's an NPC branch that adds gain / 10 to it (limits.cpp:373-376), but 0 / 10 adds nothing.
    - mob_proto[...].value_death_karma += 0 adds nothing to the per-mob karma statistic either.
    - The death log line only fires for exp >= 100, so nothing is written to the death log.
    - The "You receive 0.00 karma." message goes to the spirit. A spirit has no player connected, so nobody sees it.
    - *Any damage the controller dealt earlier in the fight doesn't count. Only the character who lands the killing blow can earn karma.*
    - *This looks deliberate. Explicitly excluding spirits from the group check suggests the developers wanted to stop players farming karma with summoned pets.*
    - *If you wanted spirit kills to count for the summoner (in full, partly, or just logged), you'd change ch to the controller before the karma block, the same way GET_LASTHIT swaps it for self-kills at fight.cpp:3691. That would have to deal with the anti-farming worry mentioned earlier, probably with a reduced share or a cap.*
- ranged combat (SINGLE/AREA) spells
    - combat spells should trigger ranged_response()
- update docker & entrypoint.sh to leverage .env
- maybes
  - buff/debuff spirits
  - fix wizhelp?
  - ~~karma award for spirit kills~~


- `advance root 9` to make admin
  - docker-compose exec db mysql -uAwakeMUD -pawake_dev_password AwakeMUD -e "UPDATE pfiles SET \`Rank\`=10 WHERE idnum=1;"
- connect `telnet mud.atebyagrue.com 4000`
- NOTE: Before you put this server on the internet: with SELFADVANCE on, anyone who connects can type advance and make themselves level 9. Build with make DEPLOYMENT_MODE=0 for anything other people can reach. That will also need a change to docker/mud/entrypoint.sh, which currently uses the default mode.

The game has 10 levels, set in [awake.hpp:251](src/awake.hpp#L251). **Each level also gets everything the levels below it have.** Level 1 is a normal player; levels 2–10 are staff ranks.

| Lvl | Rank               | What it adds                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| --- | ------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | **Mortal**         | A normal player character.                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| 2   | **Builder**        | **All the building tools:** `redit`, `medit`, `iedit`, `vedit`, `zedit`, `hedit`, `icedit`, `houseedit`, `dig`, `oneway`, `undig`, the `*clone` and `*list` commands, `zswitch`, `zreset`, `audit`. **Moving around and looking things up:** `goto`, `stat`, `vnum`, `vfind`, `vstat`. **Staff basics:** `wizhelp`, `invis`, `incognito`, `poofin`/`poofout`, staff chat (`wtell`, `wwho`), `last`, `logwatch`. **On build ports only:** `wizload` and `purge`. |
| 3   | **Architect**      | `purge` on the live game, `page`, `subpoint`.                                                                                                                                                                                                                                                                                                                                                                                                                   |
| 4   | **Fixer**          | **Quests and story:** `qedit`, `qlist`, `rpe`, `zecho`, `send`. **Rewards and nuyen:** `award`, `payout`, `charge`, `deduct`, `makenerps`. **Other:** `possess`, `redesc`. **In zedit:** can mark a zone as approved for players.                                                                                                                                                                                                                               |
| 5   | **Conspirator**    | **Editing characters:** `set`. **Moving players:** `teleport`, `vteleport`. **Watching players:** `snoop`. **Game-wide messages:** `gecho`, `gaecho`. **Discipline:** `freeze`, `thaw`, and `mute` for chat, OOC, questions and tells.                                                                                                                                                                                                                          |
| 6   | **Executive**      | **Player control:** `force`, `dc` (disconnect). **Bans:** `ban`, `unban`, `banvpn`. **Other:** `hcontrol`, `unaffect`. **Zones:** can create *new* zones.                                                                                                                                                                                                                                                                                                       |
| 7   | **Developer**      | **Server control:** `reboot`, `wizlock`, `oocdisable`, turning OLC on or off with `olc`. **Changing game values:** `skillset`, `spellset`, `vset`, `settime`.                                                                                                                                                                                                                                                                                                   |
| 8   | **Vice-President** | **Promoting:** `advance` (promote or demote players). **Zones:** can assign zone editors in `zedit`. **Other:** `cheatmark`, `setfind`, `shopfind`.                                                                                                                                                                                                                                                                                                             |
| 9   | **Admin**          | **Server and helpfiles:** `copyover`, `authorize`, `helpedit`, `users`, `at`, `perfmon`. **Playergroups:** `pgset`. **Zones:** can edit or reset *any* zone without being listed as an editor. **Other:** `wizload` on the live game, `snoop` without the victim being told.                                                                                                                                                                                    |
| 10  | **President**      | **Dangerous or permanent actions:** `rdelete`, `mdelete`, `zdelete`, `rewrite_world`, `crashmud`, `coredump`, `forceget`/`forceput`, `factions`, `metrics`. **Building:** doesn't need the OLC flag to build.                                                                                                                                                                                                                                                   |

**Other things that affect what staff can do:**
- **OLC flag:** building also needs the OLC flag on the character, at every level below 10. Zone edits also need the person's ID in that zone's editor list, unless they're level 9 or 10.
- **Checks inside commands:** some commands check levels on their own, on top of the level needed to run them. For example, `set` allows different fields at different levels, and `zreset` on someone else's zone needs Admin.
- **Promoting someone:** you can only promote someone to a level below your own, and only from Vice-President (8) upward. The exception is local or build-port builds, which let anyone promote themselves up to level 9.
- **How I made this table:** I took it from the command list in [interpreter.cpp](src/interpreter.cpp) and the level settings in [config.hpp:345](src/config.hpp#L345). Type `wizhelp` in the game to see exactly which commands your own level allows.