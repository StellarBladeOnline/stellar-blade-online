# Adam

Module `story.adam`. Adam gives the Starfall Squad its missions in Online. This first part has his talk, his missions
page, the squad's ready check as pure logic and his spot in SBO Xion. His spot is 7 m to the right of Lieutenant
Aria's place (Q8). Within 2.5 m of it, on the Online save, the SBO menu's hint reads **Talk to Adam**. SB's interact
button, menu_key or View held starts his talk there. No body stands at the spot yet: the asset paths of SB's Adam body
are not strings in the game's exe, so Ghidra cannot confirm them. Nothing here is tested in the game yet.

## What players see

On the SBO menu's Modes tab in Online (never on a coop save: Adam is Online's), the page **Adam: missions**:

| Row | What it does |
| --- | --- |
| Join the host | On top while the host of her Coop session invited her into a running mission. Its value names the mission and the tier. Select joins it: Eidos 7's start loads (see [Difficulty](escalation.md), mid-mission play). |
| Resume | While her own run is open. It plays on from her last save in the mission when that save is on this PC. Otherwise Eidos 7 starts again. |
| Give up | While her own run is open. It ends the run with no credit. |
| Talk to Adam | Closes the menu and opens his talk, as his spot in SBO Xion does. |
| Missions are not available yet | Shown in place of the rows below while there is no mission record. The SBO server keeps the record in Online (ESC-4). Until it does, the page shows this row. |
| Tier | Left and right change the tier, within the tiers every squad member has open. It starts at the highest of them. The squad is the player alone until the Online party exists. |
| 1 to 13 | Each mission at that tier: Done, Open or Locked. Select on a locked one names the mission to finish first (the one before it; mission 10 for the three endings). Select on another one picks it. |
| Start | Refuses with a reason: without a class, "See Lieutenant Aria for a discipline first". With one, mission instances are not on the server yet. |

The mission record is Difficulty's (`story.escalation`, exports `open`, `done_at`, `top`, `name`, `run`, `resumable`,
`invite`, `giveup` and `join`). Resume calls story.replay's `resume()` or `online()`.

## His talk

Subtitles only: Adam has no voice yet. The lines are the approved ones of `first_hour_lines_draft`.

- Without a class (fight.classes' `classes.state()`, nil off a coop save): "Not yet. See Lieutenant Aria first...",
  then the list holds End Conversation alone.
- The first talk with a class: the framing line once ("The Airborne left records..."). It is marked heard in
  `sbo-adam-<SteamID>-<coop index or online>.txt`. This local file is interim: it moves to the Online save's ledger with
  ESC-4.
- A later talk opens the list at once. Its repeat lines wait for approved lines.
- The list: Missions (opens his page), Squad (refuses: the Online party is not on the server yet), End Conversation.

A line shows for its text's time. Select or Back skips it. The talk closes in a fight, in a cutscene, with EVE down and
on `sbo off`.

## Exports

- `adam`: `talk()` starts his talk (true, or false and why). `seen()` is whether the framing line was heard on this
  save (nil off a save of ours). Lily's guide reads it for its objective. `at()` is his spot's place for Lily's world
  marker: `{at=the anchor over him, feet=his floor, yaw=the way his body faces}` (yaw nil without a body), nil off the Online save and after `sbo off`.
- `adam_talk`: the talk box as a screen (`main/base.lua`'s `open_screen`, ticked by `main/pass.lua`).
- `adam_page`: his missions page on the Modes tab.

## The squad's ready check

`story/adam/squad/ready.lua` is the ready check as pure logic. Nothing calls it until the Online party exists (Q52). The
leader starts it. A member without a class, or without the mission or the tier open, cannot ready and is told why. The
mission starts with the members ready once 30 s passed, or at once when every member is ready.
