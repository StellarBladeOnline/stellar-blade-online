# Story replay

Module `story.replay`. `sbo replay eidos7 <0-3>` makes a save in which Eidos 7 plays as on a first run, with the
player's own EVE. The tests pass. Nothing of it has run in the game yet.

## How to use it

1. At the title, use the coop saves (Convert and play coop, or `sbo saves coop`). No session may be open.
2. Type `sbo replay eidos7 2` for the coop save in slot 3. The numbers count from 0, as in `sbo saves refresh`. The first
   time it only says that coop slot 5 is replaced. Type it again within 10 s.
3. `sbo replay eidos7` without a number shows `replay=ready` once the save is written.
4. Choose Load Game, then slot 5. Play it alone.

The save the replay starts from is only read. What was in coop slot 5 (`StellarBladeCoop04.sav`) goes to a new folder of
`SBOBackups` first. To put a copy of your own save back in slot 5, use `sbo saves refresh 4`
([Coop saves](../players/saves.md#coop-saves)). Nothing played in the replay save goes back to another save:
`sbo saves export` refuses slot 5 while the mark below is there.

It is refused:

| When | Why |
|---|---|
| The number is 4 | Coop slot 5 is the one that is written |
| A session is open or a friend is linked | Version 1 is for one player |
| Online | The server decides there |
| The game uses the player's own saves | The replay save is a coop save |
| A save is loaded, or a copy pass runs | The same rule as for every other coop save write |
| The source does not read as a save of the game | Nothing is written |

**Do not host or join with the replay save loaded.** Nothing refuses that yet. The quest below is not asked for while a
session is open.

## What the replay save holds

`native/src/story/replay/replay.h` builds it from the bytes of the coop save.

| Part | In the replay save |
|---|---|
| Outfits, weapons, skills, gears, items, difficulty, New Game+ count | As in the source |
| Zones, quests, play records, achievements and story flags | Left out |
| `EQ_DED_Item_CraneAccessKey`, `EQ_Item_IED` | Left out, since conditions of the area test them |
| Map and camp | `F02`, `DED10_EnvS_158` |
| EVE's place | The landing spot of Eidos 7 |

The album and the boss challenges read the achievements, so they are locked in the replay save. Bosses count as not
beaten, so a kill can complete an achievement as on a first run.

## The quest

The save holds no quest, so the game starts with none. On coop slot 5, with the mark's text `replay eidos7`, the game
thread looks every 250 ms. It acquires `Quest_Epic_02` (ID 15) through the function the game's own zone events use. It
does so once these held for a second: EVE plays in a zone of Eidos 7, no scene plays, no menu or photo mode pauses the
world, the quest is not held. It asks once for each stay in the world. A load or the title ends a stay. `sbo off` and a
fault in this part end it until the game restarts.

Not known before a test in the game: whether the opening scene plays, whether the quest counts its steps when the scene
ran first, whether a boss stays beaten after a reload.

## Files and lines

`StellarCoopShortcut04.txt` beside the saves is the mark of coop slot 5. It holds `replay eidos7` for a replay save and
`shortcut <map> <n>` for a save of `sbo shortcut load`.

The status line in `sbo-status.txt`: `replay=<none|busy|ready|refused> quest=<off|wait|asked|held|refused|fault>
asks=<n>`. `replay` is the last request's end. `quest` is the quest's state on the replay save in play. `asks` counts the
asks of this run of the game. `sbo-link.log` has each step and the reason of a refusal.

| File | Job |
|---|---|
| `story/replay/commands.lua` | `sbo replay eidos7`, asked twice, its refusals |
| `story/replay/wiring.lua` | The export `M.story_replay` |
| `native/src/story/replay/replay.h` | The replay save made from a coop save's bytes |
| `native/src/story/replay/ask.h` | The checks, the read, the write through the coop saves' plant, the mark |
| `native/src/story/replay/quest.h` | When the quest is asked for |
| `native/src/story/replay/replay_game.inc` | The reads and the one call on the game thread |
| `native/src/story/replay/replay_worker.inc` | The log lines and the status fields |

`sbo replay` and `sbo replay off` belong to the [ghost](../online/partner.md), which hands `eidos7` to this module.

`tests/lua/story/replay/`: `commands_test`, `wiring_test` and `off_test`. `tests/native/story/replay/`: `replay_test`,
`ask_test` and `quest_test`.
