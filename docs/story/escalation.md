# Escalation

Module `story.escalation`. A player who finished the story can open Escalation on a coop save. Raid zone bosses then
count as above, at or below the player's own tier. The tier goes from 0 to 6. Nothing changes on a save where it was not
opened. A game test alone on 14 December 2026 (8dcb960df) passed. No Coop session was tried.

## What players see

The page Escalation on the SBO menu's Modes tab:

| State | Row |
|---|---|
| No coop save loaded | Load a coop save first |
| The save is not read yet (3 s after a load) | This save is being read |
| The story is not finished | Finish the story first |
| The story is finished | Open Escalation. The first Select says what changes, a second one within 3 s opens it |
| Open | The tier, then the next step |

The page shows only while the module `world.raids` is on and Survival Protocol with its SBO mode is installed. It needs
no raid line of Survival Protocol, so it also shows while the Raid bosses page has no title. Online has no Escalation
page. There is no way back once it is open.

A kill of a raid zone boss above the player's tier raises the tier by one. The boss's tier does not matter: at tier 1 a
tier 5 boss gives tier 2. Tier 6 needs the boss of a god spot. Survival Protocol's arena raids do not count. What the tier
changes in a fight and in the pay is in [Raid bosses](../world/raids.md#escalation).

`sbo escalation` logs the state, the tier and the two reads below. `sbo escalation open` opens it without the confirm. No
command sets a tier.

## When the story counts as finished

One of two reads is enough:

- The New Game+ count is above 0 (the status line `mycycle=`, through `link.cycles()`).
- The achievement `Nest_Ending` (AchievementTable ID 10144) is completed. Every ending completes it. The game tests the
  same two facts before it offers New Game+.

`native/src/story/escalation/ending.h` looks the achievement up in the set at EVE's FSBActor +0x2670, as the game's
`FUN_141a340c0` does. It only reads memory. The status line is `ending=0` or `ending=1`. No line means not read.
`ending_game.inc` walks from the game's client to EVE's logic actor and her FSBActor at each read, once a second and in
game only. A fault there ends the read for the run and gives no line. The log then says `ending fault` once.

A kill of a raid boss cannot complete `Nest_Ending`. Only `Nest_Elder_KillCharacter` and `Nest_Providence_KillCharacter`
complete it. They need a kill of `NST_M_ElderPhase2_01` or `NST_M_ExoSuit_01`. The game's death function
(`FUN_141baf820`) compares that text with the dead character's CharacterTable row name. Survival Protocol's rows
`RL_B_Elder_001` and `RL_B_ExoSuit_001` share only the Type text, which it does not read.

Both reads keep the last save's answer for a moment after a load. An answer counts once it stood for 3 s in the world on
the same save.

## The story missions

The status line `missions=<14 digits>` says how far each story mission is on the loaded coop save. Places 1 to 13 are the
main quests `Quest_Epic_01` to `Quest_Epic_13` (QuestTable IDs 14 to 26). Place 14 is the story's end, the same read as
`ending=`.

| Digit | Meaning |
|---|---|
| `0` | Not held |
| `1` | Held and not done |
| `2` | Done: the quest is complete or its reward is taken (ESBQuestState 3 or 4). For place 14: the story is finished |

`missions=-` means not read: no coop save is loaded, EVE is not in the world, `ending=` has no answer or the quests cannot
be read. There is no line after `sbo off`, on another build of the game and after a fault in this read. The fault is
logged once.

The game clears the quests while a save loads and then puts them back. So fourteen zeros do not prove that no mission was
started. After a load the line may still show the last save's answer for a second. No Lua part reads the line yet.

## The file

`sbo-escalation-<SteamID>-<coop index>.txt` beside the mod's other files, one line:

```
v1 tier=2 last=raidzW1t3@2026-12-13#1765650000
```

`last` is the ledger key of the kill that raised the tier last, or `-`. The same key never raises it twice, so a kill whose
pay is tried again raises it once. The file is written beside itself and renamed. No file means closed. A file that does
not parse or cannot be read also means closed. It is then never written over and the log says so once. A file that another
program holds is read again every second. A kill waits until it can be read.

The key is the slot, not the save in it. A new game in a slot that had an open Escalation finds the old file. While its
story reads unfinished for 3 s, Escalation is closed there and the file stays. Once that save's story is finished, it
is open at the file's tier. Delete the file to start at 0.

## For other modules

| Export | Gives |
|---|---|
| `M.escalation.tier()` | 0 to 6. nil while closed, off a coop save, in Online and after `sbo off` |
| `M.escalation.state()` | `nosave`, `open`, `broken`, `ready`, `unfinished` or `wait` |
| `M.escalation.beaten(tier, key)` | The tier after a kill of a boss of that tier. nil while closed, nil and true on a save whose story is not finished, false when the file cannot be read now or the raise was not written: call it again |
| `M.escalation.tick()` | The runtime's 250 ms tick |
| `M.escalation_page` | The page |

## Files and tests

| File | Job |
|---|---|
| `story/escalation/tier.lua` | The tier of one save, its file, the raise |
| `story/escalation/ui/page.lua` | The page |
| `story/escalation/commands.lua` | `sbo escalation` |
| `story/escalation/wiring.lua` | The save's key, the two reads, the file |
| `native/src/story/escalation/ending.h` | The achievement's lookup |
| `native/src/story/escalation/ending_game.inc` | The way to EVE's set once a second on the game thread, the status line `ending=` |
| `native/src/story/escalation/missions.h` | The main quests' states in the quest unit, the line's text |
| `native/src/story/escalation/missions_game.inc` | That read once a second on the game thread, the status line `missions=` |

`tests/lua/story/escalation/`: `tier_test`, `ui/page_test`, `commands_test`, `wiring_test` and `off_test`.
`tests/native/story/escalation/ending_test.cpp` and `missions_test.cpp` run the two reads over a fake memory image.
