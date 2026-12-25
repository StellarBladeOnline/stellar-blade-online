# Story replay

Module `story.replay`. `sbo replay eidos7 <0-3>` makes a save in which Eidos 7 plays as on a first run, with the
player's own EVE. The tests pass. Nothing of it has run in the game yet.

## How to use it

1. At the title, use the coop saves (Convert and play coop, or `sbo saves coop`). No session may be open.
2. Type `sbo replay eidos7 2` for the coop save in slot 3. The numbers count from 0, as in `sbo saves refresh`. The first
   time it only says that coop slot 5 is replaced. Type it again within 10 s.
3. `sbo replay eidos7` without a number shows `replay=ready` once the save is written.
4. Choose Load Game, then slot 5. Play it alone.

Load Game lists the slots as they were when the title screen appeared, so slot 5 may still show the old save's details.
The game reads the file when you pick it. If slot 5 was empty then, it may not be offered. Load another save and quit to
the title. The list shows it after that.

The save the replay starts from is only read. What was in coop slot 5 (`StellarBladeCoop04.sav`) goes to a new folder of
`SBOBackups` first. Only a copy by hand from there brings that coop save back, with the game closed.
`sbo saves refresh 4` does something else: it puts a copy of your own fifth save (`StellarBladeSave04.sav`) in slot 5,
after a backup of the replay save ([Coop saves](../players/saves.md#coop-saves)). It is refused while the game uses the
coop saves. Once a coop save was loaded, that means a restart first. Without a fifth save of your own it is refused too.

Nothing played in the replay save goes back to another save file of the game.
[Difficulty](escalation.md#in-a-replay-save) counts its three missions (Abaddon, the Corrupter, Gigas) for the save it
came from. The [class](../fight/classes.md), its XP and its steps are also those of that save. `sbo saves export` refuses slot 5 while
the mark below is there. It also refuses any save whose quests do not name `Quest_Epic_01`, the story's first quest. A
replay save starts with no quest and the mod asks for `Quest_Epic_02` only, so it does not name that one.

Steam Cloud copies `StellarBladeCoop04.sav` to your other PCs. It does not copy the mark. On such a PC, or with the mark
deleted, the export still refuses the replay save. The quest below is not asked for there and a session is not refused,
so do not host or join with it. Its missions do not count there either. Make the replay save again on that PC.

The command is refused:

| When | Why |
|---|---|
| The number is 4 | Coop slot 5 is the one that is written |
| A session is open or a friend is linked | Version 1 is for one player |
| Online | The server decides there |
| The game uses the player's own saves | The replay save is a coop save |
| A save is loaded, or a copy pass runs | The same rule as for every other coop save write |
| The source does not read as a save of the game | Nothing is written |

While the replay save is loaded, no session opens: Host, Join, a match search and an accepted invite are refused with
one notice. A session that is open when the replay save loads ends, as `sbo leave` ends it. Load another save to play
together again.

## What the replay save holds

`native/src/story/replay/replay.h` builds it from the bytes of the coop save. The map, the camp, EVE's place and the
quest come from the mission's row in `native/src/story/replay/starts.h`. All 15 missions have a row. A mission without
one would have no start: nothing is built for it.

| Part | In the replay save |
|---|---|
| Outfits, weapons, skills, gears, items, difficulty, New Game+ count | As in the source |
| Zones, quests, play records, achievements and story flags | Left out. Missions 4, 6, 7 and 13 to 15 hold their own quest ([The quest](#the-quest)). The finales also hold what [their part](#the-finales) lists |
| The skill menu's three tutorials (`Ach_UT_SkillUnlock_JustEvade_Complete`, `_Blink_Complete`, `_Repulse_Complete`) and the first camp's guide (`Ach_Guide_AcqSkill_JustEvade1`) | Done |
| The hair salon's button in the equipment menu (`Ach_LV_Quest_Sub_031_Complete_Maintain`, `Ach_Equip_OpenFinishHair`), on the Online save only | Done |
| `EQ_DED_Item_CraneAccessKey`, `EQ_Item_IED` | Left out, since conditions of the area test them |
| What the story has given EVE by then (a row's `modes`) | Added when she lacks it, for the mission only. Missions 4 and 5: the rifle. Missions 6 and 7: rifle and burst. Missions 8 and 13 to 15: rifle, burst, tachy and double jump |
| `Complete_Quest_Quest_Epic_11`, for mission 12 only | Done. 211 ordinary enemies of the Wasteland stay away then, as in the story |
| Map and camp | Mission 1: `F02`, `DED10_EnvS_158`. Missions 2 and 3: `F02`, `DED20_EnvS_166`. Mission 4: `E03_WasteLand_P`, `WLA_10_EnvS_179`. Mission 5: `E05_GreatDesert_P`, `WLB_40_EnvS_002`. Mission 6: `Matrix_XI`, `ME_05_EnvS_057`. Mission 7: `Matrix_XI`, `ME_06_EnvS_021`. Mission 8: `E05_GreatDesert_P`, `WLB_10_EnvS_050`. Mission 9: `F01`, `DED40_EnvS_124`. Mission 10: `B07`, `SE_01_EnvS_049`. Mission 11: `B07`, `SE_07_EnvS_076`. Mission 12: `E03_WasteLand_P`, `WLA_10_EnvS_179`. Missions 13 to 15: `C05`, `Nest_10_EnvS_001` |
| EVE's place | Mission 1: the landing spot of Eidos 7. Missions 2 and 3: where she leaves the monorail in Eidos 7. Mission 4: the Wasteland, in the gate where the story brings her in from Xion. Mission 5: the Great Desert, before the tunnel into Matrix 11. Mission 6: before the lift of Matrix 11. Mission 7: behind the sewer of Matrix 11. Mission 8: the Tetrapod in the Great Desert. Mission 9: where the story brings her into Eidos 9. Mission 10: the way into Spire 4, where the story brings her. Mission 11: the cargo lift of Spire 4. Mission 12: the Wasteland, where the story lands her after Xion. Missions 13 to 15: the Nest, 96 m before its last door |

| Mode | Mark written as done | Skills and items added |
|---|---|---|
| Rifle | `OpenMode_TPS` | `P_Eve_ModeOpen_TPS`, 30 `Bullet_Normal` with a charge of 30 |
| Burst | `OpenMode_Burst` | `P_Eve_ModeOpen_Burst` |
| Tachy | `OpenMode_Tachy` | `P_Eve_ModeOpen_Tachy` and the ten `TachyMode` skills |
| Double jump | None: its mark has a guide window | `DoubleJump1` |

A skill she has is not written twice. Bullets she holds stay when the rifle can shoot 30 or more of them. Fewer give way
to the 30. The hub is written from the character's own record, so the modes do not stay with her.

Mission 3 begins where mission 2 begins. She fights the Corrupter again on the way to Gigas. A start past the Corrupter
needs the game's play records, which every start leaves out.

The album and the boss challenges read the achievements, so they are locked in the replay save. Bosses count as not
beaten, so a kill can complete an achievement as on a first run.

The skills stay learned, so the skill menu's tutorials are marked done. Each of the three waits for a skill to be
learned (Perfect Dodge first). With that skill already learned, the tutorial would never end. The first camp's guide
waits for Perfect Dodge too: until then it turns EVE back to the camp and asks for upgrades. With its entry done, the
camp asks only for the first rest on its chair, which plays the story's scene. The Online save gets the same entries
when it is written (`native/src/online/saves/shell.h`). Eidos 7's start on the Online save also shows the hair salon's
button in the equipment menu from the start. The salon's quest in Xion stays open. No reward comes with these entries.

### The finales

Missions 13, 14 and 15 begin at one place in the Nest. The last two rows tell them apart:

| In the start | Mission 13 | Mission 14 | Mission 15 |
|---|---|---|---|
| `Quest_Epic_13`, held at its one step | Yes | Yes | Yes |
| `Ach_LV_NestBossBattleRoom_FirstEntering` and `Ach_Ending_VolatilityAchievement`, done | Yes | Yes | Yes |
| The object of `Zone_Nest_10` that is On (`zone_state()` in `replay.h`) | `Nest_10_EnvS_013` | `Nest_10_EnvS_013` | `Nest_10_EnvS_012` |
| `Quest_Epic_Hidden` complete, with `Ach_LV_Quest_Epic_Hidden_Clear` done | Yes | No | No |

- The first mark and the object say that this fight was begun before. The last door then leads straight into it, as in the
  game's own retry. So the fight is always the picked mission's.
- The second mark is the one that starts the game's ending write. It is done already, so the game never starts that
  write. No start holds a mark that names an ending or its boss. The kill completes those as in the story.
- The ending screen, the save files and the settings are guarded by the DLL
  ([Safety design](../dev/safety.md#safety-design)). A finale is written into the Online save only while every part of
  that guard is in (`ending_guard_on()`). Else `mission_starts=` reads `0` for the three missions. A start or a Resume
  of one of them then writes nothing. `sbo-link.log` says `the guard on SB's ending data is not in`.

Not known before a test in the game: whether the map loads from such a save, whether the door leads to the right fight,
where a death brings her back.

## A mission's start in Online

Adam's Start, his Resume and a member's join write a mission's start over the Online save (`StellarBladeOnln00.sav`).
The start is made from `sbo-online.txt`, which holds the character's state of the last load. She may have changed her
outfit in SBO Xion since. So `online(mission, on)` asks `online.entry` first to read her state again from the SBO server
(`GET /v1/me/online`) and to write the file from it. Without that answer nothing starts. Adam then says that the mission
did not load. Resume tries again. The mission save of an open run is not made from that file: it holds what she wore
when the game saved it.

Each request names the mission by its number, 1 to 15:

| Request | What it writes |
|---|---|
| `replay eidos7 online <index> <number> <mission> <run>` | The character's shell made into that mission's start. `run` is her run or, after a join, the host's |
| `replay eidos7 resume <index> <number> <mission>` | The mission save of her open run (below) |
| `replay eidos7 keep <character> <run> <step> <mission>` | Nothing yet: it arms the copies of that run (below) |

`index` and `number` are the FName of the zone EVE stands in. Most of the game's zone names end in a number
(`Zone_SE_10`). The game keeps it apart from the name's index, 1 higher. `number` is 0 for a name without one. The game
reloads the save only from that zone. The DLL checks this before it writes the save: a start or a Resume that the game
would refuse now leaves the Online save as it is. `sbo-link.log` then says `online play refused: SB's reload would be
refused <reason>, nothing was written`. A mission without a row in `starts.h` is refused and nothing is written.

The status line `mission_starts=<15 digits>` tells Lua which missions can start: `1` with a row, `0` without. A
[finale](#the-finales) reads `0` too while its guard is not in. The export's `has_start(mission)` reads it. Adam refuses a mission without a start before the SBO server opens a run.

The Lua part and the DLL of two different versions do not start a mission together. A DLL without the status line has no
start for Lua. A request without the mission, the zone's number or the run, as an older Lua sends it, is no request for
the DLL. Nothing is written in these cases.

## The quest

Most starts hold no quest, so the game begins with none. On coop slot 5, with the mark of a replay save, the game thread
looks every 250 ms. It does the same on the Online save while a mission's start is the save in play. It acquires the
quest of that mission's row through the function the game's own zone events use. It does so once these held for a second:
EVE plays in a zone of the table below, no scene plays, no menu or photo mode pauses the world, the quest is not held.
On a replay save in slot 5 no session may be open either. On the Online save a Coop session does not stop it: the host
and each member who joined load the mission's start in their own game. Each of them needs the quest there. A replay
save's quest is always mission 1's.

| Mission | Quest | Asked for in |
|---|---|---|
| 1 | `Quest_Epic_02` (ID 15) | Any zone whose name starts with `Zone_DED` |
| 2, 3 | `Quest_Epic_02` (ID 15) | `Zone_DED20` |
| 4 | `Quest_Epic_04` (ID 17) | Never: the start holds it at step 1 of 3. She starts inside the trigger that ends this step |
| 5 | `Quest_Epic_06` (ID 19) | `Zone_WLB_40` |
| 6, 7 | `Quest_Epic_06` (ID 19) | Never: the start holds it at step 2 of 3 |
| 8 | `Quest_Epic_08` (ID 21) | Never: the first scene at the Tetrapod gives it. She starts inside its trigger |
| 9 | `Quest_Epic_Hidden` (ID 30) | Never: entering `Zone_DED40` gives it |
| 10 | `Quest_Epic_10` (ID 23) | Never: a trigger of `Zone_SE_01` gives it |
| 11 | `Quest_Epic_10` (ID 23) | `Zone_SE_07`. She starts past mission 10's trigger |
| 12 | `Quest_Epic_12` (ID 25) | `Zone_WLA_10` |
| 13 to 15 | `Quest_Epic_13` (ID 26) | Never: the start holds it at its one step. The game gives the finale's own quest in the fight |

A row without a zone is never asked for: the mission's own zone gives the quest or the start holds it. The game thread
asks once for each stay in the world. A load or the title ends a stay. `sbo off` and a fault in this part end it until
the game restarts.

The game starts a quest at its first step only. A mission that begins later gets its quest written into the save. So does
mission 4, whose first step ends sooner than SBO could ask. So do the finales, since nothing in the Nest gives theirs.
The save then holds the quest as the game saves a running one
(`running()` in `replay.h`). Every step is listed in its order: those before hers done, hers running, the later ones
without tasks. The game makes only what is listed and does not complain about a missing step. The quest's
marker begins at the start of its path, so it can point behind her at first.

A save that holds `Quest_Epic_01` (ID 14), finished or not, is not a replay save, whatever the mark says. A new game
started in slot 5 is the usual case, since the mark stays beside it. The quest is not asked for there (`quest=other`)
and sessions work. Before such a game has its first quest, it still counts as the replay save.

Not known before a test in the game: whether the opening scene plays, whether the quest counts its steps when the scene
ran first, whether a boss stays beaten after a reload.

Two starts stand near a warp that leads out of the mission:

- Mission 4: the way back to Xion (`WLA_10_ZTrigger_001`) is 22 m behind her. It has no condition. She starts where SB's
  own warp from Xion puts her and looks away from it. The way home does not catch this warp, since it waits for the
  mission's end. Not known before a test in the game: whether the first scene plays by itself after the load, which way
  she looks after it, what happens when she walks back to Xion.
- Mission 12: she starts inside the trigger of a landing scene (`WLA_10_ZTrigger_013`). Entering it completes
  `Ach_LV_Quest_Epic_011_Clear`, which opens the warp to the next mission. The game counts the enter only when the
  trigger's condition holds. That condition asks for `Quest_Epic_11`, which the start does not hold. This is read in
  the game's code. A test in the game checks the save after the load: that achievement must not be complete.

## Files and lines

`StellarCoopShortcut04.txt` beside the saves is the mark of coop slot 5. It holds `replay eidos7 from=<0-3>` for a
replay save and `shortcut <map> <n>` for a save of `sbo shortcut load`. `from` is the coop save it was made from. A mark
that says only `replay eidos7` is from an older version of the mod. Its save still plays as a replay save. It counts for
no save's difficulty tier. While the new save is being written, ` (not written yet)` follows that text. A crash or a full
disk then never turns the old save into a replay save. A write that fails puts the old text back.

The status line in `sbo-status.txt`: `replay=<none|busy|ready|refused> quest=<off|wait|asked|held|refused|other|fault>
asks=<n> from=<0-3|?|->`. `replay` is the last request's end. `quest` is the quest's state on the replay save in play.
`asks` counts the asks of this run of the game. `from` is the coop save the replay save in play came from. `?` means
that this is not known: its quests are not read yet, the mark is an old one or this part had a fault. `-` means that no
replay save is in play. `sbo-link.log` has each step and the reason of a refusal. Its lines on the quest name the
mission and the quest's ID: `replay save: mission 1, quest 15 held, asks 1`. With no such save in play it is
`replay save: quest off, asks 1`.

| File | Job |
|---|---|
| `story/replay/commands.lua` | `sbo replay eidos7`, asked twice, its refusals |
| `story/replay/wiring.lua` | The export `M.story_replay`. Its `source()` gives `from`: 0 to 3, `false` for `?`, nil for `-`. `has_start()` and `online()` are a mission's start in Online. `keep()`, `keep_off()`, `resume()` and `saved()` are the mission save's. `held()` says that an ending is held. `credits()` is the next file's tick |
| `story/replay/credits.lua` | SB's credits after an ending can be closed (below) |
| `native/src/story/replay/starts.h` | Where each mission starts: map, camp, place, zones, quest, marks and the finales' object, one row each. The `mission_starts=` line |
| `native/src/story/replay/replay.h` | The replay save made from a coop save's bytes and a row of that table |
| `native/src/story/replay/ask.h` | The checks, the read, the write through the coop saves' plant, the mark |
| `native/src/story/replay/quest.h` | When the quest is asked for |
| `native/src/story/replay/replay_game.inc` | The reads and the one call on the game thread |
| `native/src/story/replay/replay_worker.inc` | The log lines and the status fields |
| `native/src/story/replay/keep.h` | The mission save of an Online run: its copies, its mark, the resume's copy |
| `native/src/story/replay/ending_guard.h`, `ending_guard_game.inc` | The guard that keeps the game's ending data of the Online save out of every other file ([Safety design](../dev/safety.md#safety-design)) and the hold after an ending (below) |

## The hold after an ending

SB's credits run for minutes. Its credit widget (`USBCommonCreditWidget`) closes when a button is held for one second. An
ending turns that off (`bAllowClose`). Once an ending reads done in `missions=`, `credits.lua` allows it again and shows
SB's hint for it. SB reads the button on the keyboard and the gamepad and goes on as after the last line.

When its ending screen closes, the game calls one function that gives input and HUD back and returns to the title
(`FUN_141d8a5d0`). On the Online save the DLL runs only the first half of it (`FUN_141d89cb0`). The game then stays on its
last picture. The status line reads `mission_end=held`, else `mission_end=none`. Lua's way home reloads the Online save
from there ([Difficulty](escalation.md#mid-mission-play-in-online)). The paused film does not stop that reload.

- The hold ends when the reload starts or the title shows.
- After 75 s, after `sbo off` and after a fault the DLL makes the game's own return to the title (`FUN_141cdaa70`).
- On your own saves, on the coop saves and after `sbo off` the game's function runs unchanged.

## The mission save of an Online run

Story.escalation arms it for her open run in Online (`replay eidos7 keep <character> <run> <step> <mission>`, both ids
16 hex digits). While the start written for that run plays on the Online save, each finished write of
`StellarBladeOnln00.sav` is copied into the mod folder as `sbo-mission-<character>.sav`. The save of another mission is
never copied for that run. Neither is the save of another run of the same mission. That can be the run of a host she
left or the one before a new Start. A write is finished once its size and time held for one pass of 5 s.
`sbo-mission-<character>.txt` beside it is the mark: `sbo-mission 1 <character> <run> <step> <size>`. The step goes on
from the server's. The copy is written beside itself and renamed. The mod folder keeps it out of SB's slot list.

`replay eidos7 resume <index> <number> <mission>` writes that copy over the Online save in place of the shell, then SB
reloads from the zone. It refuses when the armed run is of another mission. It also refuses when the mark names another
run, an older step than the server's or another size. `replay eidos7 keep off` ends the copies (a new run, a join of a
host's run).

The status line: `mission_save=<run|-> <step> <0|1> <0|1>`. The first digit is 1 when the copy resumes. The second is 1
while that run's own mission played at the last pass. The host invites members only then. The export's `saved()`
reads it. No game address is used: the copy reads and writes files only. Nothing of this is tested in the game yet.

`sbo replay` and `sbo replay off` belong to the [ghost](../online/partner.md), which hands `eidos7` to this module.

`tests/lua/story/replay/`: `commands_test`, `wiring_test` and `off_test`. `tests/native/story/replay/`: `replay_test`,
`ask_test`, `quest_test`, `keep_test` and `ending_guard_test`.
