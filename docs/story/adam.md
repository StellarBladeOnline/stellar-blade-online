# Adam

Module `story.adam`. Adam gives the Starfall Squad its missions in Online. This first part has his talk, his missions
page, the squad's ready check as pure logic and his spot in SBO Xion. His spot is 7 m to the right of Lieutenant
Aria's place (Q8). Within 2.5 m of it, on the Online save, the SBO menu's hint reads **Talk to Adam**. SB's interact
button, menu_key or View held starts his talk there.

## The hologram and the pod

The Adam of SBO Xion is a hologram of what EVE remembers of him. The missions are her recorded memories. A player lives
one in the memory pod behind him. He knows that the real Adam is gone. He never says how: no line of Online tells the
end of SB's story.

- `body/stand.lua` puts his body at the spot while EVE is near it in Xion on the Online save. It takes the body away
  otherwise and on `sbo off`.
- `body/holo.lua` gives his body SB's own hologram materials, the ones SB draws Raven's hologram with. Each slot keeps
  his own textures. He stands in his normal look until all of them are loaded. His meshes write custom depth. Without it
  his eyeballs, his teeth and the far side of his head show through his face. The bands that run over him tear 4 cm
  sideways in place of SB's 30.
- The pod is SB's open drop pod (`DropPod_Open_Static`), 2 to 3 m behind him, without collision. Its open side faces the
  place EVE arrives at. Nothing starts at the pod itself: his talk opens the missions screen.
- The pod has a look of its own, so it is not one of the burnt [arrival pods](../online/arrival.md). It wears SB's clean
  materials `MI_Droppod_02` and `MI_Droppod_01` with their blue lamps. A blue light stands in front of its open side.
  When one of these is missing, the pod keeps SB's burnt look. The log says so once. Untested in game.
- He does not wait for the materials and the pod. SB's own load of the city can hold them back for more than 10 s. One
  log line names a part that is late. It is asked for again after 2 s, then every 30 s.
- His mouth and his hands move while a line shows (`talk/mouth.lua`, `body/gestures.lua`). The mouth follows his
  voice, or the letters of the line when its wave does not play. The gestures are SB's own clips of him, blended over his idle.
  `sbo adam gesture <name>` plays one.
- `sbo adam here` and `sbo adam pod` place the body and the pod where EVE stands, for a look in the game. The log gives
  the numbers to write into `stand.lua`.

## The missions screen

Missions in his talk opens a screen of its own (`ui/missions/`). It covers the whole view in the look of SB's own pages:

- on top, how many of the tier's 13 clears are done, and the six tiers with SBO's emblems;
- on the left, the 15 missions: Done, Open or Locked at that tier, with SB's icon of the boss;
- in the middle, the mission in focus: SB's own painting of the place, SB's cut-out of the boss, a text of one or two
  sentences, the tier and the reward;
- on the right, the squad (the player alone until the Online party exists) and the buttons: Start, or Resume and Give
  up while her own run is open, with Join the host on top while there is an invite.

A locked mission shows its place and which mission to finish first, never its boss. A finale shows no name, picture or
text until mission 12 is done, and its own name only once it was done. So the list tells no ending.

| Keyboard and mouse | Pad | What it does |
| --- | --- | --- |
| Arrow keys, W A S D | D-pad, left stick | Move in the list, and to the buttons and back |
| Q, E | LB, RB | The tier |
| Enter, Space, left click | A | Pick the mission, then the button. Give up asks a second time. |
| Esc | B | Close |

The files: `model.lua` holds what the screen shows and does, without the engine. `view.lua` draws it. `art.lua` names
each picture. The frames and small icons come from the keep. A painting (3 to 11 MB) is loaded off the game thread once
the focus rested for 0.15 s on its mission. SBO's seven emblems (`emblems/*.png`, under `assets/`) are read one a tick
once EVE is in Online, so opening the screen reads no file. The game is not paused. The screen closes in a fight, in a
cutscene, with EVE down, on `sbo ui reset` and on `sbo off`.

While the UI kit cannot show the screen, Missions opens the page below.

## The results page

A player finished a mission and is back in SBO Xion: a page over the whole view shows once what the run brought her
(`ui/results/`). story.escalation keeps the result (its export `result()`). It drops it at another Play, on another
character and at the next Start.

- The left column holds the mission's number and name, the tier, the class XP and the class she played. Under them are
  the missions the run opened, at most two, or the new tier. Then come the tier's 13 clears with the new one lit, and
  the button Continue.
- The right side shows SB's cut-out of the boss. The background is the mission's painting. The missions without a boss
  (4, 8, 9 and 12 to 15) show the painting alone.
- Every value is one the SBO server sent. A first clear with 0 XP says that the XP limit is reached,
  or without a class that there is no class XP. A repeat says so.
  An answer sent again has no XP column. No deaths, no time and no kills: nothing counts them.
- A run that opened nothing has no such block. The clears and the button move up.

It opens once EVE stands in SBO Xion with the loading screen gone and SBO's HUD shown. No screen of SBO or of the game
may be open. No scene and no fight may run. Until then it waits. Enter, Space, Esc, a right click, a left click on the
button and the pad's A and B close it, from 0.3 s after it opened. The game is not paused. It closes too in a fight, in
a cutscene, with EVE down, on a map change, on `sbo ui reset` and on `sbo off`.

The files: `model.lua` holds what it shows, without the engine. `view.lua` draws it. The class and tier emblems are
read one a tick before it opens. The painting and the cut-out load off the game thread and fade in. The columns take
the first look that fits their words: two font sizes with the note beside the XP, then three with the note under it.

While the UI kit cannot show the page, the notice of the mission done shows in its place, once.

`sbo adam results [mission]` shows the page with made-up values of a first clear of that mission (1 to 15, 2 unless
given). It writes nothing and pays nothing.

## The missions page

On the SBO menu's Modes tab in Online (never on a coop save: Adam is Online's), the page **Adam: missions**:

| Row | What it does |
| --- | --- |
| Join the host | On top while the host of her Coop session invited her into a running mission. Its value names the mission and the tier. Select joins it: the start of that mission loads (see [Difficulty](escalation.md), mid-mission play). |
| Resume | While her own run is open. It plays on from her last save in the mission when that save is on this PC. Otherwise that mission starts again. |
| Give up | While her own run is open. It ends the run with no credit. |
| Talk to Adam | Closes the menu and opens his talk, as his spot in SBO Xion does. |
| Missions are not available yet | Shown in place of the rows below while there is no mission record. The SBO server keeps the record in Online (ESC-4). Until it does, the page shows this row. |
| Tier | Left and right change the tier, within the tiers every squad member has open. It starts at the highest of them. The squad is the player alone until the Online party exists. |
| 1 to 15 | Each mission at that tier: Done, Open or Locked. Select on a locked one names the mission to finish first (the one before it; mission 12 for the three endings). Select on another one picks it. The names follow the rule of the missions screen: a locked mission shows its place without its boss. A finale shows its name only once it was done. |
| Start | Asks the SBO server to start the picked mission, then loads its [start](replay.md#a-missions-start-in-online). Refuses with a reason: without a class, "See Lieutenant Aria for a discipline first". For a mission without a start yet (missions 13 to 15 so far), "This mission cannot start yet". The server opens no run then. |

The mission record is Difficulty's (`story.escalation`, exports `open`, `done_at`, `top`, `name`, `run`, `resumable`,
`invite`, `giveup` and `join`). Start asks story.replay's `has_start()` first and calls its `online()`. Resume calls its
`resume()` or `online()`. Each takes the mission's number. `online()` reads her state from the SBO server first. So the
notice that the mission started, or that it did not load, comes after that answer.

## His talk

Each line is voiced and shows its subtitle while it plays: the waves of `zSBO_AdamVoice_P`
(`/Game/Sound/SBO/Adam/SBO_Adam_<set>_<line>_VO`, English for every language). `tools/adam/adam_voice/build.py` builds
the pak: the hologram sound on each line, -22 LUFS, mono 24 kHz. The pak has its own folder, `SBOAdamVoice`. It can be
swapped or left out there. Without it the text shows alone.

His voice is AI-generated. Chatterbox made it after a short sample of the game's Adam. No recording of the game's actor
is in the pak.

The lines are the approved ones of `first_hour_lines_draft`.

- Without a class (fight.classes' `classes.state()`, nil off a coop save): "Not yet. See Lieutenant Aria first...",
  then the list holds End Conversation alone.
- The first talk with a class: the two framing lines once ("I know. You were told Adam is gone..."). They are marked heard in
  `sbo-adam-<SteamID>-<coop index or online>.txt`. This local file is interim: it moves to the Online save's ledger with
  ESC-4.
- A later talk opens the list at once. Its repeat lines wait for approved lines.
- The list: Missions (opens the missions screen), Squad (refuses: the Online party is not on the server yet), End Conversation.

A line shows while its wave plays, or for its text's time without one. Select or Back skips it and cuts the voice. The talk closes in a fight, in a cutscene, with EVE down and
on `sbo off`.

## Exports

- `adam`: `talk()` starts his talk (true, or false and why). `seen()` is whether the framing line was heard on this
  save (nil off a save of ours). Lily's guide reads it for its objective. `at()` is his spot's place for Lily's world
  marker: `{at=the anchor over him, feet=his floor, yaw=the way his body faces}` (yaw nil without a body), nil off the Online save and after `sbo off`.
  `shows_results()` is true while the results page can show. story.escalation then keeps back its notice of a mission
  done.
- `adam_talk`: the talk box, the missions screen and the results page as one screen (`main/base.lua`'s `open_screen`, ticked by `main/pass.lua`).
- `adam_page`: his missions page on the Modes tab.

## The squad's ready check

`story/adam/squad/ready.lua` is the ready check as pure logic. Nothing calls it until the Online party exists (Q52). The
leader starts it. A member without a class, or without the mission or the tier open, cannot ready and is told why. The
mission starts with the members ready once 30 s passed, or at once when every member is ready.
