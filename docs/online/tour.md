# Lily's guide

Module `online.tour`. Lily stands in SBO Xion and walks a new player through SBO's systems, one quest at a time. The
tests pass. Nothing of it has run in the game yet.

## What players see

On the Online save, Lily stands a few steps in front of the city arrival in SBO Xion. Within 2.5 m of her
the SBO menu's hint shows her name. `menu_key` (F5), or View held on a controller, opens her page. The same page is on
the SBO menu's Modes tab, anywhere in the world. The player's own saves and the coop saves never show it.

The page starts the guide, goes on with it after a skip, or skips it with Skip the guide. During the guide, Skip this
step leaves the current quest not done and goes on with the next one. Each skip asks first: Select opens a Yes and a No
row under it. Only Yes skips. It lists every quest.
Select on a done quest plays it again. After a skip, or once the guide is finished, every quest can be played again.

| Quest | Done when | Today |
|---|---|---|
| Tour of SBO Xion | each stop reached (Kaya's shop, SP cabinet) | while Survival Protocol is installed |
| Talk with other players | the social steps (message, Global chat, party, mute, block, report) | passed over: the steps wait for the SBO server |
| Talk to Adam | Adam's framing line was heard (`story.adam`'s `adam.seen()`) | given while `story.adam` is on |
| Look into the closet (optional) | the pause menu's Equipment page closes | after the first story mission |
| Open the function wheel (optional) | the function wheel closes | after the first story mission |
| Bring out the rifle (optional) | the rifle is out | after the first story mission |
| Visit Survival Protocol (optional) | Survival Protocol's menu closes | after the first story mission |

The story starts at Adam. Lily never sends the player to walk to Eidos 7. The optional stops are given and listed only
once the first story mission is done. That record is the SBO server's, so they wait until it exists. With only them
left, the guide waits (`state=wait`) without Lily's last line. Once the mission is done they come by themselves.

The next quest comes by itself. Lily says it in one line on screen once her line for it is approved (all but Adam's
quest have one). Until then the quest comes without a line. Each skip's Yes and No rows show Lily's skip line in the
detail line. When the optional stops open after the first mission, Lily says so first.

At each later arrival in SBO Xion (the intro seen on this slot), Lily says one reminder line for the first hour's next
target: Aria, Adam or the social quest. The HUD line stays.

The page's detail line says which key or button to use. A quest whose system is missing is passed over: Survival
Protocol when it is not installed, a module that is off. It can be played later from the page.

On the Online save a HUD line at the top left names the first hour's next target: Lily's tour stop or social step
while one is her current quest, else "Get a discipline from Lieutenant Aria" while the character has no class
(`fight.classes`), else "Talk to Adam" until his framing line is heard (`story.adam`). The class on the
Online save is the SBO server's record. A server without that record has no Aria. Adam sends EVE to her first, so
neither of them is a target or a quest there. Skip the
guide drops only Lily's tour stop and social step: Aria and Adam stay. The line hides once all are done, while the game
is paused, while the chat's box is open and at `sbo off`. The target is `M.tour.target()` for the map icons.

The line has the place and the look of the game's own quest line: the main quest's icon, "Lily's guide" in orange, the
target in grey under it. It comes and goes with the game's markers, so a scan shows it again.

World markers (Q14): Aria and Adam each get a marker until the first talk with them (Aria until a class is set, Adam
until his framing line is heard), whatever Lily's current quest is. The game draws them as its own quests' through
[`world.markers`](../world/markers.md): the next target as a main quest, the other as a side quest. The place of each
NPC comes from its module: `M.classes.at()` and `M.adam.at()` return `{at=the anchor over the NPC, feet=its place,
yaw=the way it faces}` or nil. Adam's is his talk spot in SBO Xion (`story/adam/spot.lua`), on the Online save. Aria's
is where she stands (`fight/classes/trainer/aria.lua`). `M.tour.marks()` lists the markers to draw.

Where `world.markers` cannot draw them (off, or an older DLL), `online/tour/ui/marker.lua` does. In view it draws a
diamond over the NPC with the distance past 15 m. Out of view or behind it draws an arrow on the screen's edge with the
distance. It is the tour's copy of the partner marker of `online/partner/hud.lua`. The kit's `project()` gives the
camera. `ui/kit/hud_parts.lua` places the marker or the arrow. They move every 250 ms with the tour's tick. The line
then stays on the screen.

## Lily's intro

Once a character slot, when EVE has arrived in SBO Xion and Lily stands there too, Lily speaks her intro as subtitles.
It starts as the loading screen lifts (`warp=idle` in the DLL's engine line). Her parts are held in memory from the
title on (`core/keep.lua`), so she stands there by then. The intro waits for a new character's
[arrival movie](arrival.md). It waits 10 s at most for the loading screen and her body. It also waits while a screen of
SBO's is open. It shows her name and the line low in the middle of the screen. Six lines in four beats, each advanced with A, Enter or a left click. Back skips nothing: the intro cannot be skipped. While
it shows, it holds the game's input (UI-only input mode), so EVE does not move and the camera does not turn. Under the
last line two rows:
Show me around and Later, reached with the D-pad or arrow keys and Select, or with a mouse click. Show me around plays
Lily's answer and starts the guide. Later plays hers and leaves the guide on her page. The answer closes by itself once
her voice is over, or with a press. Then the slot's intro file marks it seen. An intro closed before its end (its view
gone, `sbo off`) is not marked and plays at the next arrival.

Her body, face and hair take the light channels and the custom depth of EVE's own mesh (`online/tour/light.lua`). SB
lights its characters on other channels than the scenery. On the engine's default channel her hair draws flat. The log
line `lily: stands at` ends with the channels she got.

Her mouth follows her voice. `online/tour/voice/mouths.lua` holds how loud each wave is, 30 values a second, written by
the voice build. `voice/mouth.lua` turns them into the mouth shapes of her face each frame. If her body comes
after her first line began, her mouth and her gesture start as soon as she stands. She has a gesture
for each line (`voice/gestures.lua`), one of SB's own talk clips of EVE blended over her idle by SBO's realm AnimBP. Without
that pak she stands still. Adam and Aria greet when the camera shows them. `sbo tour gesture <name>` plays one gesture.

The camera (`online/tour/intro/pan.lua`) shows Lily with lines 1 and 2, Adam with line 3, Aria with lines 4 and 5, then
Lily again with line 6 and her answer. Adam's and Aria's pan is a 1.2 s blend to a shot 2.6 m before the NPC, held 3 s.
Lily's shot is close, 1.6 m from her on her right (on her left while EVE stands there), with no hold. The first shot of
an arrival is a cut, so the loading screen lifts on her. A press, the menu key and View held do nothing until the hold is
over, nor during the 1.2 s blend back to EVE, so each pan plays in full. Only this player's camera moves and nothing is
paused. The view is taken only from EVE or from a camera of the intro, so a cutscene keeps its own. EVE
arrives 129 m from Adam and 120 m from Aria, so their bodies are made within 150 m of her. Farther away (the intro
played again from Lily's page) there is no pan and the text goes on. The cameras are removed 1 s after the view is back
on EVE, never while a cutscene holds it. A Lua reload in between sweeps them through `sbo-tour-pan-adam.txt`,
`sbo-tour-pan-aria.txt` and `sbo-tour-pan-lily.txt`.

## The tour's stops

The tour (`online/tour/stops/stops.lua`) has two stops today: Kaya's shop, then Survival Protocol's cabinet. Their
places are a copy of `online.modes.sp`'s spots, so the tour is given while Survival Protocol is installed. When Lily
gives the tour she says her start line. A marker leads to the next stop. Within 2 m of it Lily's radio line for the stop
plays as a notice. After the last stop her end line plays and the quest is done. The raid post has no line of hers yet
and SBO Xion has no closet booth spot: both stops are left out. The stops reached are kept for the
Lua load only: a reload starts the tour again from the first stop.

`sbo tour` and `sbo tour status` log the chain and whether Lily stands. `sbo tour here` puts her where EVE stands in SBO
Xion until the mod reloads and logs the `Lily.AT` line for `online/tour/lily.lua`.

## How it works

| File | Job |
|---|---|
| `online/tour/quests.lua` | the quests in order, which ones are optional |
| `online/tour/chain.lua` | the state of one account: the current quest, skip, skip a step, replay |
| `online/tour/lily.lua` | when her body stands, her spot |
| `online/tour/body.lua` | the engine calls that load her parts and make the actor |
| `online/tour/ui/page.lua` | the page |
| `online/tour/stops/stops.lua` | the tour's stops, their marker and their radio lines |
| `online/tour/voice/mouth.lua`, `mouths.lua` | Lily's mouth while a wave of hers plays |
| `online/tour/voice/gestures.lua` | her gesture for each line of the intro |
| `online/tour/intro/intro.lua` | Lily's intro: its lines, the choice, the answer (copy of Adam's talk) |
| `online/tour/intro/pan.lua` | the intro's camera on Lily, Adam, Aria and back to EVE |
| `online/tour/ui/intro_box.lua` | the intro's subtitles and rows, the input held (copy of Adam's talk box) |
| `online/tour/objective/objective.lua` | the first hour's next target |
| `online/tour/ui/objective_hud.lua` | the objective's HUD line, in the look of the game's quest line |
| `online/tour/ui/marker.lua` | the markers on Aria and Adam without `world.markers` (copy of the partner marker) |
| `online/tour/wiring.lua` | the save's key, each quest's signal |

The tour and the social quest are kept per account: one line in `sbo-tour-<SteamID>-online.txt`
(`v2 state= at= done= social=`). Lily's intro is kept per character slot: `sbo-tour-intro-<character id>.txt`,
keyed by the character the title's Online flow loaded (`entry_flow.played()` of `online.entry`). A second slot shares the
account's tour and gets its own intro. A `v1` line from the 8-quest chain belongs to an old tester: it reads as skipped
with the social quest skipped. Its intro is unseen. Both files are interim: where the SBO server keeps first-hour
progress is still an open question for MotherSphere.

`main/pass.lua` ticks `M.tour` every 250 ms. A quest reads one export of the module it shows, such as `M.gun.out()`.

Lily is a display actor like the district's NPCs: collision off, no SB character, no AI. Her body comes from SBO's pak
`zSBO_Characters_P`. Her parts load one a pass as soon as EVE is on SBO Xion's map, behind the entry load. She stays there
wherever EVE walks. She leaves on another map, when the map loads again and at `sbo off`. Without the pak one log line says so. Her spot then works with no body.

Her place in `lily.lua` is computed from the city arrival (4 m ahead of it). It needs a check in the game.

## The gift

Lily's guide pays nothing on the client. Her 15 Beta Seeds are the SBO server's to pay, once an account, when the
social quest is finished (not on a skip). That route does not exist yet.

## Tests

`tests/lua/online/tour/`: `chain_test.lua` (the Online list, order, replay, skip, skip a step, optional stops, v1 lines,
bad files), `lily_test.lua` (her body's life and her spot), `ui/page_test.lua`, `intro/intro_test.lua` and
`ui/intro_box_test.lua` (the intro), `stops/stops_test.lua` (the stops), `objective/objective_test.lua` (the target, the
markers' list and the HUD line), `ui/marker_test.lua` (the marker and the arrow on a fake kit), `tour_test.lua` (`sbo
tour`), `wiring_test.lua` (the signals through `main.lua`) and `off_test.lua` (a failure at load turns this module off
alone).
