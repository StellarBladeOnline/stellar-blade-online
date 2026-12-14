# Escalation

Module `story.escalation`. A player who finished the story can open Escalation on a coop save. It opens at tier 1 and
goes to tier 6. The next tier opens once all 14 story missions were done at the current one. Raid zone bosses count as
above, at or below that tier. The save's enemies and bosses fight at that tier. Nothing changes on a save where it was
not opened. The page, the opening and the gap rule passed a game test alone on 14 December 2026 (8dcb960df). The
enemies' tier and the page's list of missions passed another one that day (2bfe3b863), with a save whose first 8 missions
were done before: none counted. The rise by story missions is not tested in the game yet. No Coop session was tried.

## What players see

The page Escalation on the SBO menu's Modes tab:

| State | Row |
|---|---|
| No coop save loaded | Load a coop save first |
| The save is not read yet (3 s after a load) | This save is being read |
| The story is not finished | Finish the story first |
| The story is finished | Open Escalation. The first Select says what changes, a second one within 3 s opens it |
| Open | The tier, how many of the 14 missions are done there, then a row for each mission |

The page shows only while the module `world.raids` is on and Survival Protocol with its SBO mode is installed. It needs
no raid line of Survival Protocol, so it also shows while the Raid bosses page has no title. Online has no Escalation
page. There is no way back once it is open.

A mission's row has its number, its name and Done or Open. Select on an open mission says how to do it now: New Game+ on
the coop slot the tier belongs to. For mission 2 it also names the [replay](replay.md) and its command, unless the save is
in coop slot 5, which the replay save replaces. For mission 14 it says to load the save once after the ending. In a replay
save the slot named is that of the save it was made from.

The name is the game's own title of the main quest in the game's language, read at run time from its `QuestStringTable`
(the keys `Quest_Epic_01_Title` to `Quest_Epic_13_Title`). Mission 14 has the title of the last chapter
(`Quest_Epic_14_1_Title`). With `ui_language=english`, or while that table is not loaded, the row shows the area the
mission plays in. The repository holds no quest title.

The first Select on Open Escalation says that the enemies of this save fight at tier 1 from then on, that raid bosses
above the tier hit harder and that there is no way back.

No raid boss raises the tier. What the tier changes in a raid zone's fight and in its pay is in
[Raid bosses](../world/raids.md#escalation).

`sbo escalation` logs the state, the tier, the 14 missions with their state and the raw reads below. `sbo escalation open`
opens it without the confirm. No command sets a tier.

## The enemies' tier

At tier 1 the enemies keep the game's own stats. From tier 2 on each one has at least Survival Protocol's world tier
line of that tier, also with `sbo tiers off`. A boss has the boss line of that tier. These raises have no colour and pay
nothing. The chance that an enemy comes as a tier enemy and the odds rise with the tier. Which enemies get what and what
stops it is in [World tiers](../fight/tiers.md#the-difficulty-tier).

## How the tier rises

A mission counts at a tier once it was seen not done there first and then done, on the same save. So a mission that was
done already when the tier opened counts only after New Game+ started it again. The order does not matter and one New Game+
run does not have to hold them all. Each mission has one of three states:

| State | Meaning |
|---|---|
| `open` | Not seen not done yet at this tier |
| `fresh` | Seen not done at this tier and on this New Game+ count: it counts once it is done |
| `done` | Done at this tier |

A notice says each mission done and the count. With all 14 done the next tier opens by itself and every mission is `open`
again. At tier 6 the list stays full.

A read counts once the same 14 digits stood for 3 s and place 1 (`Quest_Epic_01`) is not `0`. The game clears the quests
while a save loads, so a read without the first quest proves nothing. Another save starts the 3 s anew. The missions done
are written before the tier rises, so a game closed in between raises it after the next load.

The `fresh` marks belong to one New Game+ count. The slot may get another story: a New Game+, a new game, a copy made by
`sbo saves refresh` or a backup. When its count is another one, every mark of a mission not done is dropped first. A New
Game+ sets them again from its own reads. A finished save put in the slot sets none, so nothing is ticked that was not
played. The missions done at the tier stay. While the count is not read nothing is ticked. A save with the same count as
the one before it cannot be told apart.

A mission counts only against enemies of the tier. While they fight below it, nothing is ticked and the `fresh` marks of
the missions not done are dropped. That is so for a guest of a Coop session whose host has a lower tier or no Escalation.
It is also so while world tiers run no group, for example without Survival Protocol or after a fault in them. A mission
done then does not count later either. A mission not done yet gets its mark again once the enemies are at the tier. A stop
under 3 s changes nothing. `UE4SS.log` says once when it starts. A host at the guest's tier or above gives her the tick.

Place 14, the story's end, is read in the world like the others. New Game+ clears it. So when no notice came after the
ending, load that save once before you start New Game+ on it. The start of a New Game+ is no proof of the ending: the game
also offers it on a save whose count is above 0 and whose story is not finished (`FUN_141cd7310`).

### In a replay save

A [replay save](replay.md) is loaded from coop slot 5. It counts for the coop save it was made from. While it is in
play:

- Escalation has that save's tier. The enemies fight at it.
- Only mission 2 (`Quest_Epic_02`) can be ticked, in that save's file. A read counts once this quest is held and the
  same digits stood for 3 s. Quests that start later in the replay save change nothing.
- That this quest was seen not done there counts in the replay save alone. It is not kept over a load of another save. A
  replay left undone gives the save it was made from no tick. Neither does a replay save that was finished before.
- When it was the last of the 14 missions at that tier, the next tier opens for that save.
- If Escalation is closed on that save, nothing is ticked. It cannot be opened from the replay save: the page then shows
  "Load a coop save first".
- Slot 5's own file is not read and not written.

A replay save whose mark does not name a save has no Escalation. Nothing it holds is counted.

The replay save does not show whether the story of its source is finished. So the file alone says whether Escalation is
open. A new game in a slot with an old file keeps Escalation closed. A replay save made from that game still counts for
the old file. `sbo escalation` adds the save to its line, for example `a replay of coop save 2`.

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
started. After a load the line may still show the last save's answer for a second.

## The file

`sbo-escalation-<SteamID>-<coop index>.txt` beside the mod's other files, one line:

```
v2 tier=2 cycle=1 fresh=11111111111111 done=11000000000000
```

`cycle` is the New Game+ count the `fresh` marks are of. `fresh` and `done` have one digit for each mission, the first
mission first. The file is written beside itself and renamed. A write that failed is tried again every 250 ms and the log
says so once. No file means closed. A file that does not parse or cannot be read also means closed. It is then never
written over and the log says so once. A file that another program holds is read again every second.

A file that starts with `v1` is from the time when raid bosses raised the tier. Escalation is open there at tier 1. The old
file is kept beside the new one as `sbo-escalation-<SteamID>-<coop index>.old.txt` and the log says so once.

The key is the slot, not the save in it. In a replay save it is the slot of the save it was made from. A new game in a
slot that had an open Escalation finds the old file. While its story reads unfinished for 3 s, Escalation is closed
there and the file stays. Once that save's story is finished, it is open at the file's tier. The missions played in it
are not ticked, since they were played at no tier. Delete the file to close
it.

## For other modules

| Export | Gives |
|---|---|
| `M.escalation.tier()` | 1 to 6. nil while closed, off a coop save, in Online and after `sbo off` |
| `M.escalation.state()` | `nosave`, `open`, `broken`, `ready`, `unfinished` or `wait` |
| `M.escalation.missions()` | The 14 missions at this tier, each `open`, `fresh` or `done`. nil while closed |
| `M.escalation.tick()` | The runtime's 250 ms tick |
| `M.escalation_page` | The page |

## Files and tests

| File | Job |
|---|---|
| `story/escalation/tier.lua` | The tier of one save, its file, the raise |
| `story/escalation/missions.lua` | What a read of the missions changes at a tier |
| `story/escalation/ui/page.lua` | The page |
| `story/escalation/commands.lua` | `sbo escalation` |
| `story/escalation/wiring.lua` | The save's key, the reads, the file |
| `native/src/story/escalation/ending.h` | The achievement's lookup |
| `native/src/story/escalation/ending_game.inc` | The way to EVE's set once a second on the game thread, the status line `ending=` |
| `native/src/story/escalation/missions.h` | The main quests' states in the quest unit, the line's text |
| `native/src/story/escalation/missions_game.inc` | That read once a second on the game thread, the status line `missions=` |

`tests/lua/story/escalation/`: `tier_test`, `missions_test`, `ui/page_test`, `commands_test`, `wiring_test` and `off_test`.
`tests/native/story/escalation/ending_test.cpp` and `missions_test.cpp` run the two reads over a fake memory image.
