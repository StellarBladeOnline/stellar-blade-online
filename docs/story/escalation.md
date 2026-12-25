# Difficulty

Module `story.escalation` (the code keeps that name, so files and other modules keep working). Every coop save has a
difficulty tier from its first moment, story finished or not: Dawn (1), Dusk (2), Eclipse (3), Abyss (4), Void (5) and
Extinction (6). A save starts on Dawn. The next tier opens once the current one is cleared: missions 1 to 12 and one of
the three finales done at it, 13 clears. One ending is enough. Raid
zone bosses count as above, at or below that tier. The save's enemies and bosses fight at that tier. Nothing has to be
opened and there is no way back.

The page as it was then and the gap rule passed a game test alone on 14 December 2026 (8dcb960df). The
enemies' tier and the page's list of missions passed another one that day (2bfe3b863), with a save whose first 8
missions were done before: none counted. Dawn on a save with no file, the count of a first story run, the new game rule
and the rise by story missions are not tested in the game yet. No Coop session was tried. The missions that
end at a boss kill and an old file moved to the 15 missions are not tested in the game yet.

## What players see

The page Difficulty on the SBO menu's Modes tab:

| State | Row |
|---|---|
| No coop save loaded | Load a coop save first |
| The save's file cannot be read | The difficulty file is damaged |
| Otherwise | The tier by its name and its place (`Dusk, tier 2 of 6`), its clears of 13 there, then a row for each mission |

A save with no file shows `Dawn, tier 1 of 6` at once. The page shows only while the module `world.raids` is on and
Survival Protocol with its SBO mode is installed. It needs no raid line of Survival Protocol, so it also shows while the
Raid bosses page has no title. Online has no Difficulty page.

A mission's row has its number, its name and Done or Open. Select on a mission that is not done says how to do it now. A
mission seen not done at this tier (`fresh`) is finished on the coop slot the tier belongs to. A mission done before it
was counted (`open`) needs New Game+ on that slot. For missions 1 to 3 it also names the [replay](replay.md) and its
command, unless the save is in coop slot 5, which the replay save replaces. For the finales (13 to 15) it says to load the
save once after the ending. In a replay save the slot named is that of the save it was made from.

Missions 4, 8, 9 and 12 are one whole quest each. Their name is the game's own title of that quest in the game's
language, read at run time from its `QuestStringTable` (the keys `Quest_Epic_04_Title`, `Quest_Epic_08_Title`,
`Quest_Epic_Hidden` and `Quest_Epic_12_Title`). With `ui_language=english`, or while that table is not loaded, the row
shows the area the mission plays in. The repository holds no quest title. The parts of a quest (1, 2, 3, 5, 6, 7, 10 and
11) and the finales have SBO's names, for example `Eidos 7: Abaddon` and `Ending: save Lily`, in every language table of
`ui/text/` (`escalation.names`).

The six names are one list in every language table of `ui/text/` (`difficulty`). The page, its notices and the class
tree page read them there. A notice says each mission done with the tier's name and the count, another one each tier
reached.

No raid boss raises the tier. What the tier changes in a raid zone's fight and in its pay is in
[Raid bosses](../world/raids.md#difficulty).

`sbo difficulty` (or `sbo difficulty status`) logs the tier by its name, the 15 missions with their state and the raw
reads below. No command sets a tier.

## The enemies' tier

On Dawn the enemies keep the game's own stats. From tier 2 on each one has at least Survival Protocol's world tier
line of that tier, also with `sbo tiers off`. A boss has the boss line of that tier, its HP among it (see
[Story bosses](../fight/tiers.md#story-bosses)). These raises have no colour and pay nothing. The chance that an enemy comes as a tier enemy and the odds rise with the tier. Which enemies get what and what
stops it is in [World tiers](../fight/tiers.md#the-difficulty-tier).

## How the tier rises

A mission counts at a tier once it was seen not done there first and then done, on the same save. A first story run
counts on Dawn this way: every mission not done yet is seen not done once the first quest is held. A mission that was
done already when the save was first counted (a save from before this version, a finished story) counts only after New
Game+ started it again. The order does not matter and one New Game+
run does not have to hold them all. Each mission has one of three states:

| State | Meaning |
|---|---|
| `open` | Not seen not done yet at this tier |
| `fresh` | Seen not done at this tier and on this New Game+ count: it counts once it is done |
| `done` | Done at this tier |

A notice says each mission done and the clears of 13. With missions 1 to 12 and one finale done the next tier opens by
itself and every mission is `open` again. At tier 6 the list stays full.

A read counts once the same 15 digits stood for 3 s and place 1 is not `0` (`Quest_Epic_01` or `Quest_Epic_02` is
held). The game clears the quests while a save loads, so a read without the first quest proves nothing. Another save starts the 3 s anew. The missions done
are written before the tier rises, so a game closed in between raises it after the next load.

The `fresh` marks belong to one New Game+ count. The slot may get another story: a New Game+, a copy made by
`sbo saves refresh` or a backup. When its count is another one, every mark of a mission not done is dropped first. A New
Game+ sets them again from its own reads. A finished save put in the slot sets none, so nothing is ticked that was not
played. The missions done at the tier stay. While the count is not read nothing is ticked. A save with the same count as
the one before it cannot be told apart.

From Dusk on a mission counts only against enemies of the tier. While they fight below it, nothing is ticked and the
`fresh` marks of the missions not done are dropped. That is so for a guest of a Coop session whose host has a lower tier
or none. It is also so while world tiers run no group, for example without Survival Protocol or after a fault in them.
Dawn is the game's own enemies, so nothing fights below it: its missions count with world tiers off too. A mission
done then does not count later either. A mission not done yet gets its mark again once the enemies are at the tier. A stop
under 3 s changes nothing. `UE4SS.log` says once when it starts. A host at the guest's tier or above gives her the tick.

The finales (places 13 to 15), the story's end, are read in the world like the others. New Game+ clears them. So when no
notice came after the ending, load that save once before you start New Game+ on it. The start of a New Game+ is no proof of the ending: the game
also offers it on a save whose count is above 0 and whose story is not finished (`FUN_141cd7310`).

### In a replay save

A [replay save](replay.md) is loaded from coop slot 5. It counts for the coop save it was made from. While it is in
play:

- The replay save has that save's tier, Dawn when it has no file. The enemies fight at it.
- Only missions 1 to 3 (Eidos 7: Abaddon, the Corrupter, Gigas) can be ticked, in that save's file. A read counts once
  `Quest_Epic_02` is held and the same digits stood for 3 s. Quests that start later in the replay save change nothing.
  Whether Abaddon comes back in the replay save is not tested yet.
- That these missions were seen not done there counts in the replay save alone. It is not written to the file and not
  kept over a load of another save. A replay left undone gives the save it was made from no tick. Neither does a replay
  save that was finished before.
- When it was the last clear of that tier, the next tier opens for that save.
- A save with no file gets its first file once one of the three is done in the replay.
- Slot 5's own file is not read and not written.

A replay save whose mark does not name a save has no tier. Nothing it holds is counted. The new game rule below never
applies in a replay save. `sbo difficulty` adds the save to its line, for example `a replay of coop save 2`.

## The story's end

On a coop save the three finales (places 13 to 15) are each the story's end: the achievement `Nest_Ending`
(AchievementTable ID 10144) is completed. Every ending completes it. So any ending ticks all three there: save Lily
(`Quest_Epic_14_1`, 900119), kill Lily (`Quest_Epic_14_2`, 900120) and kill the Elder (`Quest_Epic_14_3`, 900121) are not
told apart. On the Online save each finale reads its own quest instead ([The story missions](#the-story-missions)).
`native/src/story/escalation/ending.h` looks the achievement up in the set at EVE's FSBActor +0x2670, as the game's `FUN_141a340c0` does. It only reads memory. The status line is `ending=0` or `ending=1`. No line means not read.
`ending_game.inc` walks from the game's client to EVE's logic actor and her FSBActor at each read, once a second and in
game only. A fault there ends the read for the run and gives no line. The log then says `ending fault` once.

A kill of a raid boss cannot complete `Nest_Ending`. Only `Nest_Elder_KillCharacter` and `Nest_Providence_KillCharacter`
complete it. They need a kill of `NST_M_ElderPhase2_01` or `NST_M_ExoSuit_01`. The game's death function
(`FUN_141baf820`) compares that text with the dead character's CharacterTable row name. Survival Protocol's rows
`RL_B_Elder_001` and `RL_B_ExoSuit_001` share only the Type text, which it does not read.

The same read looks up the kill achievements of five missions in that set (`ending.h`'s `kKills`): 900124
(`Kill_Character_DED_M_Opener_01`, Abaddon), 900125 (`Kill_Character_DED_M_GrubShooterElite_01`, the Corrupter), 900130
(`Kill_Character_UME_M_Sawshark_01`, the Stalker), 900131 (`Kill_Character_UME_M_SkullJuggernaut_01`, the Juggernaut) and
900138 (`Kill_Character_SE_M_WeaponMasterA_01`, the second Belial fight at the Raphael Space Center). Each has
`bMaintainNewGamePlus` false in the AchievementTable. The game's New Game+ carry (`FUN_141cfa010`) keeps only rows with
that flag set. Whether a New Game+ save also gets them back from its own achievement list is not read yet: a game test
must show that missions 1, 2, 5, 6 and 10 read not done at a New Game+ start.

The read keeps the last save's answer for a moment after a load, as the New Game+ count does (the status line
`mycycle=`, through `link.cycles()`). Each counts once it stood for 3 s on the same save. The count is read only while EVE
is in the world. `sbo difficulty` shows both reads.

## The story missions

The status line `missions=<15 digits>` says how far each story mission is on the loaded coop save or Online save
(`native/src/story/escalation/missions.h`):

| Place | Mission | Held while | Done when |
|---|---|---|---|
| 1 | Eidos 7 to Abaddon | `Quest_Epic_01` (QuestTable ID 14) or `Quest_Epic_02` (15) is held | 900124 is completed |
| 2 | Eidos 7 to the Corrupter | `Quest_Epic_02` is held | 900125 is completed |
| 3 | Eidos 7 to Gigas | `Quest_Epic_02` is held | `Quest_Epic_02` is complete |
| 4 | Altess Levoire | `Quest_Epic_04` (17) | it is complete |
| 5 | Matrix 11 to the Stalker | `Quest_Epic_06` (19) is held | 900130 is completed |
| 6 | Matrix 11 to the Juggernaut | `Quest_Epic_06` is held | 900131 is completed |
| 7 | Matrix 11 to Tachy | `Quest_Epic_06` is held | `Quest_Epic_06` is complete |
| 8 | Abyss Levoire | `Quest_Epic_08` (21) | it is complete |
| 9 | Secret Garden | `Quest_Epic_Hidden` (30) | it is complete |
| 10 | Spire 4 to the second Belial fight | `Quest_Epic_10` (23) | 900138 is completed |
| 11 | Spire 4 to the end | `Quest_Epic_10` | `Quest_Epic_10` is complete |
| 12 | Last Fragment | `Quest_Epic_12` (25) | it is complete |
| 13 to 15, coop save | The finales: save Lily, kill Lily, kill the Elder | - | the story's end (`ending=1`) |
| 13 to 15, Online save | The same three | `Quest_Epic_13` (26) or the finale's own quest is held: `Quest_Epic_14_1` (27), `14_2` (28), `14_3` (29) | its own quest is complete |

`Quest_Epic_01`, `03`, `05`, `07` and `09` are talks. Burning Xion (`Quest_Epic_11`) and `Quest_Epic_13` are no mission
either. On the Online save `Quest_Epic_13` holds the three finales. A coop save's quests 26 to 29 are not read.
A replay save starts at `Quest_Epic_02`, so that quest holds mission 1 too.

| Digit | Meaning |
|---|---|
| `0` | Not held |
| `1` | Held and not done |
| `2` | Done: the quest is complete or its reward is taken (ESBQuestState 3 or 4), or the kill achievement is completed while its quest is held. For the finales on a coop save: the story is finished |

A kill achievement counts only while its quest is held: the set of the last save may still stand while a load cleared the
quests.

`missions=-` means not read: no coop save or Online save is loaded, EVE is not in the world, `ending=` (coop save only)
or the kill achievements have no answer or the quests cannot be read. There is no line after `sbo off`, on another build of the game and after a fault in this read. The fault is
logged once.

The game clears the quests while a save loads and then puts them back. So fifteen zeros do not prove that no mission was
started. After a load the line may still show the last save's answer for a second.

## The way out of Xion

SB's quest marker looks for the way between zones with a depth-first search over WorldTransitionTable (`FUN_141c64ce0`).
A camp zone that pushes nothing new is never marked as seen. After mission 8 the game takes EVE to Xion. The mission
saves have no open gate out of it: `WT_E_Xion_to_WLA` waits for `Quest_Epic_03`. The search then goes from Xion to the
Wasteland camp and back for ever. The game hangs in a black load.

`native/src/story/escalation/route.h` ends such a search. A hook on one call of its loop (`0x141c65232`) gives an entry
past 64 steps a place where no gate or camp starts. It does the same to every entry after 4096 rounds. The table has 22
gates and camps, so a search that ends by itself stays far below both. A route to the goal that SB still has on its
stack is found as before. The hook goes in at the first frame of the game and out after a fault. It stays after `sbo off`:
the mission save stays loaded then and its end still takes her to Xion. The log
says `quest marker: SB's route search had no end; cut at 64 steps` once a run. Seen in the game after mission 8 on 23 December.

## The file

`sbo-escalation-<SteamID>-<coop index>.txt` beside the mod's other files, one line:

```
v4 tier=2 cycle=1 fresh=111111111111111 done=110000000000000
```

`cycle` is the New Game+ count the `fresh` marks are of. `fresh` and `done` have one digit for each mission, the first
mission first. The file is written beside itself and renamed. A write that failed is tried again every 250 ms and the log
says so once. No file means Dawn with nothing seen and nothing done. The file is written once there is something to
keep: a mission seen not done or done, or a higher tier. A file that does not parse or cannot be read means no tier. It is
then never written over and the log says so once. A file that another program holds is read again every second.

A file that starts with `v1` is from the time when raid bosses raised the tier. The save is on Dawn there. A file that
starts with `v2` is from the time of 14 missions (`Quest_Epic_01` to `13`, then the story's end). Its marks move to the
15 and nothing done is lost: `Quest_Epic_02` gives missions 1 to 3, 04 gives 4, 06 gives 5 to 7, 08 gives 8,
`Quest_Epic_10` gives 10 and 11, 12 gives 12 and the story's end gives the three finales. Secret Garden starts `open`.
The marks of the talks, of Burning Xion and of `Quest_Epic_13` go. A file that starts with `v3` is from the time of 13
missions, when Matrix 11 was one of them. Matrix 11 done gives its three parts. Every other mission keeps its marks.

A `fresh` mark of a quest says nothing of a kill inside it, which may be behind already. So Abaddon (mission 1) takes
the `fresh` mark of `Quest_Epic_01`. The Corrupter (2), the Stalker (5), the Juggernaut (6) and the second Belial fight
(10) take none: they are `open` unless done. An old file is kept beside the new one and the log says so once.

The key is the slot, not the save in it. In a replay save it is the slot of the save it was made from. A new game in a
slot with a file starts on Dawn again. Its sign has three parts, each read stood for 3 s. The New Game+ count is 0.
Mission 1 reads held and not done while mission 3 reads not held: `Quest_Epic_01` is held without `Quest_Epic_02`. The
file has tier 2 or more, a New Game+ count above 0 or a mission after 1 done. The log says so. Mission 1 alone is no sign:
a load fills the kill achievements after the quests (ending.h), so a save past Abaddon reads mission 1 held and not done
for a while. The old file is kept beside the new one first.

An old file goes to `sbo-escalation-<SteamID>-<coop index>.old.txt`. When that one is there already it goes to
`.old2.txt`, then `.old3.txt` and on to `.old9.txt`, so a second new game in a row never writes over the first old file.
With all nine there, or one of them that cannot be read, the new file is not written and the log says so once. The save
then keeps its old tier until a file is moved away. An install keeps every `sbo-*.txt` file.

## Mid-mission play in Online

Schizo's decisions of 19 December. In Online the SBO server keeps the mission record (`story/escalation/online.lua`,
through online.entry's `entry_api`).

- **Resume.** An open run has no time limit. It ends at a new Start or a Give up. While a run is open, story.replay's
  mission save is armed for it from the server's step (`replay eidos7 keep <character> <run> <step> <mission>`). Each
  new step that the status line `mission_save=` reports is posted to `POST /v1/me/missions/step`. A refused step waits
  30 s. Adam's Resume plays the copy when it is this run's at the server's step or later. Otherwise the run's mission
  starts again. Only a mission with a [start](replay.md#a-missions-start-in-online) can start in Online. All 15
  have one. The finales (13 to 15) start only while their [guard](replay.md#the-finales) is in.
- **Done.** The status line `missions=` must read the run's mission not done first and done later. Then the mod posts
  `POST /v1/me/missions/done`. The copy may hold the end already: the game saved after it and closed before the server
  had the done. Then a Resume reads done at once. That counts while the copy plays (`mission_save=`), since a start never
  holds the end of its mission. It does not count for a new run of the same mission while the ended one is still in
  play, nor for her own run in the mission of a host she left.
  A win is kept until the server took it. A done that the server refused for now or did not answer goes again every
  30 s, whatever `missions=` reads by then. It names the session's members of the moment of the win. Taken once she is in
  SBO Xion, it shows its notice only. A game exit or a Lua reload loses the kept win.
- **Invite.** The host of a Coop session invites each member past the handshake into her open run while the start of its
  mission plays (`POST /v1/me/missions/invite`, once per run and member). The run holds 7 members at most.
- **Join.** A member sees the invite of her session's host once as a notice. The invite is also a row on Adam's page.
  Her join (`POST /v1/me/missions/join`) turns her mission save off and loads the start of the host's mission in her own
  game, made from her state of now on the SBO server. A mission this mod has no start for is refused before the join.
  The follow of the host brings her into the host's mission. Her own open run waits as it was: no done of hers is posted
  and no mission save is kept while she is joined. She reads the record every 30 s then.
- **Credit.** The host's done names the session's members (`with`). The server credits each one who joined and has not
  cleared that mission at that tier: her own closed run, the mark and first-clear class XP. One who cleared it gets kill
  XP only. A joiner may join a mission she has not unlocked. She needs the run's tier open.
- **The end of a join.** The server's `joined` says when the host's done credited her (a notice with the class XP) or
  when the host's run closed without it. Leaving the host's session ends the join with no credit. After a game restart in
  the host's session, a joined run still open is hers again. If the host quits first, the mission ends for everyone.
  The host can resume later and invite them again.

- **The way home.** Once the server's record marks the run's mission done, she goes back to SBO Xion by herself. The
  game's own story would go on otherwise. The first quiet moment shows a notice that says so. 10 quiet seconds in a row
  start the trip. Quiet means: no scene, load, menu, photo mode or fight, EVE stands and no Survival Protocol run is on.
  Then online.entry writes the character's own state again and SB reloads the Online save (see
  [Create and load a character](../online/entry.md)). What she picked up in the mission stays behind with it, as after
  every mission. A trip that did not start is tried again after twice the quiet time, 300 s at most. When SB loads the
  ended mission again, the trip is made once more. Any Play of hers on the way ends it.
- **A member's way home.** She goes once the server credited her and the host went home. The host's game tells the
  session's members with a mode line (`missionhome <run>`). When his session ends, she waits no longer. A member the
  server did not credit stays where she is.
- **Home from an ending.** The game would go to its title after its ending screen. On the Online save it waits there
  instead ([The hold](replay.md#the-hold-after-an-ending)). She goes home at the first quiet moment, without the 10
  seconds. Only an open SBO menu, a menu of the game in a Coop session, a warp and a Survival Protocol run hold her
  there. When no way home began within 40 s, she goes all the same, with no notice and no result: the server did not
  take the done, she has no open run or it was not her run's ending. Her run stays open and a kept win is posted from
  SBO Xion. A credited member waits 40 s at most for the host. A member who is not credited yet goes after 40 s too. Her
  credit then shows its notice only. She may start a mission of her own before it. The trip needs an answer of the SBO
  server. With none in 75 s the game goes to its title.
- **The result.** The mod keeps the result of the mission she goes home from, for the results page of story.adam. A
  host's comes from the done answer, a member's from the record. The missions newly open and a raised tier show against
  the last record read before the end. When the answer of a first done was lost, the server says that the run counted
  already (`dup`). The next record can say it first: the run is closed and the mission has its mark. Then the class XP
  and whether it was a first clear are not known. A run that another Start replaced did not count: when the mission had
  its mark before, she goes home without a result. The result is given once. Another Play, another character, a Start and
  a join drop it. When the page did not show it before, the notice of the done says it instead. It shows at the first
  quiet moment. A Start or a join can still load just after it. There is no such notice for another character or for a result whose
  class XP is not known. A game restart or a Lua reload loses it.
- **The notice of a done** ("Mission 3 done at Dusk: 800 class XP.", for a member "done with the host") shows when she
  does not go home, or while story.adam cannot show the results page (`M.adam.shows_results()` is not true). The notice
  that she goes back to SBO Xion always shows.

Not built: a public list of runs open to join. It waits for MotherSphere's yes on the party rows (board #212). Only the
host plus one guest share enemies and story in a Coop session. Nothing of this is tested in the game yet.

## For other modules

| Export | Gives |
|---|---|
| `M.escalation.tier()` | 1 (Dawn) to 6 (Extinction). nil off a coop save, in Online, after `sbo off` and while the file cannot be read |
| `M.escalation.state()` | `nosave`, `open` (the tier second) or `broken` |
| `M.escalation.missions()` | The 15 missions at this tier, each `open`, `fresh` or `done`. nil without a tier |
| `M.escalation.done_at(i, t)` | Whether mission i was done at tier t. A tier below the current one reads all 15 done: the file keeps the current tier's marks only. nil without a tier |
| `M.escalation.ever_done(i)` | Whether mission i was done at any tier. nil without a tier |
| `M.escalation.open(i)` | Whether mission i can be played: mission 1 always, any other once the one before it was done at any tier, the finales once mission 12 was. One done once stays open. A new tier locks nothing. When it is not: false, `previous`. nil without a tier |
| `M.escalation.top()` | The highest tier open: the tier itself. nil without a tier |
| `M.escalation.name(i)` | Mission i's name in the player's language: the game's quest title where one quest is the mission, else SBO's |
| `M.escalation.run()` | Her open run in Online, `{run, mission, tier, step}`. nil without one, off Online, while she plays a host's run and on her way home |
| `M.escalation.resumable()` | Whether that run's mission save is on this PC at the server's step. nil until the native part has looked for it: Resume then asks her to try again in a moment |
| `M.escalation.invite()` | The invite of her Coop session's host, `{run, mission, tier, host}`, or nil |
| `M.escalation.member()` | The host's run she plays, or nil |
| `M.escalation.result()` | The result of the mission she goes home from, until it was seen, else nil: `run`, `mission`, `tier` (the run's), `verdict` (`ok` or `dup`), `first`, `xp`, `opened` (the numbers of the missions newly open), `raised` (her new tier or nil), `members` (`{steamid, first, xp}` each, those her done credited), `host` (a member's only), `told` (true: the notice of the done was said, so nothing says it again), `character`, `home` (true once she stands in SBO Xion). With `dup` `first` and `xp` are nil: not known. A first clear can pay 0 XP (the server's day limit), so only `first` tells one |
| `M.escalation.result_seen(run)` | That result was shown: `result()` gives it no more |
| `M.escalation.giveup(done)`, `M.escalation.join(done)` | Asked of the SBO server: true, or false and why (`wait`, `no_run`, `no_invite`, `online`) |
| `M.escalation.tick()` | The runtime's 250 ms tick |
| `M.escalation_page` | The page |

## Files and tests

| File | Job |
|---|---|
| `story/escalation/tier.lua` | The tier of one save, its file, the raise |
| `story/escalation/missions.lua` | What a read of the missions changes at a tier |
| `story/escalation/ui/page.lua` | The page |
| `story/escalation/commands.lua` | `sbo difficulty` |
| `story/escalation/online.lua` | The mission record of the Online save, mid-mission play, the way home |
| `story/escalation/wiring.lua` | The save's key, the reads, the file |
| `native/src/story/escalation/ending.h` | The achievements' lookup: the story's end and the five kills |
| `native/src/story/escalation/ending_game.inc` | The way to EVE's set once a second on the game thread, the status line `ending=` |
| `native/src/story/escalation/missions.h` | The 15 missions from the quest unit and the achievements, the line's text |
| `native/src/story/escalation/missions_game.inc` | That read once a second on the game thread, the status line `missions=` |
| `native/src/story/escalation/route.h` | The limits of SB's route search, the bytes of its call |
| `native/src/story/escalation/route_game.inc` | The hook on that call, its log lines |

`tests/lua/story/escalation/`: `tier_test`, `missions_test`, `online_test`, `ui/page_test`, `commands_test`, `wiring_test`
and `off_test`.
`tests/native/story/escalation/ending_test.cpp` and `missions_test.cpp` run the two reads over a fake memory image.
`route_test.cpp` runs a model of SB's route search with and without the limits.
