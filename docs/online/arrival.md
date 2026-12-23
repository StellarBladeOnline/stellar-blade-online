# Arrival

Module `online.arrival`. It is a new character's first way into SBO Xion on the Online save. The tests pass. Nothing of
it has run in the game yet. The mark, the camera shots, the movie's screen, the falling pods, the landing and the
standing pods exist so far. The movie does not start by itself.

## Which character has had it

One small file a character, `sbo-arrival-<character id>.txt` in the mod's folder, holds one line:

| File | Meaning | Word |
|---|---|---|
| none | The arrival never started | `movie` |
| `v1 try=1` | It started and did not end: a crash, a map change, a closed game. It starts once more | `again` |
| `v1 try=2` | The second one did not end either. EVE is put at her landing with no movie | `place` |
| `v1 seen` | It is over | `seen` |

- The id is the one `online.entry` gives for the character played (`M.entry_flow.played()`), on the Online save only.
  On any other save there is no character here.
- A character that had [Lily's intro](tour.md) is not new. It counts as `seen` without a file.
- While `online.tour` is off, nothing can tell an old character from a new one. There is no word then, nothing would
  play and nothing is written.
- A line this version does not know counts as `seen`. A file that is there and does not read gives no word.
- The try is on the disk before the movie starts. Without it the movie does not start.

`sbo arrival` and `sbo arrival status` answer the character and its word, as
`arrival: character <id>, mark movie (never started, the movie is due)`.

## The shots

`sbo arrival shot <n>` plays one shot of the movie on SBO Xion's map. It then holds the last picture until
`sbo arrival shot off`. Another `shot <n>` goes on from one shot to the next. The numbers are the storyboard's, 1 to 13.
Shot 2 is left out: in the game it showed a fence.

- Only this player's camera moves. EVE stays where she is. The world runs on.
- The shot counts as an open screen of SBO, so the menu hint, Lily's intro and the quest line wait. The game keeps its
  input, so the console still works. `menu_key` ends the shot too.
- Kaya, Kasim, Aria, Adam and Nova have bodies only within 150 m of EVE. For shots 3 to 8 she stands on the arrival
  square.
- The view is taken only from EVE. A cutscene, a talk or a boss fight that has the view keeps it. When something else
  takes the view, the shot ends.
- A map change, `sbo ui reset` and `sbo off` end it. After a Lua reload the first pass gives the view back to EVE and
  removes the camera. Its path is kept in `sbo-arrival-camera.txt` until then.

A path is a list of points with a time, a place, a turn and a field of view (`movie/shots.lua`). Between two points
everything moves with a soft start and end. Two points at one time are a cut.

## The screen

`sbo arrival screen` plays shot 10 with the movie's screen over it. The splash starts at second 2. The screen ends by
the skip, or by itself after 30 s.

- **Bars.** Two black bars leave a picture of 2.39 to 1. On a screen wider than that there are none. A held shot has
  the bars too.
- **Splash.** It takes 4 s. The bars open. Two thin gold lines draw outwards from the middle. The name comes in
  between them. One flash follows. Then everything fades and the bars come back. It is made of kit images and one kit
  text.
- **Skip.** The hint shows at the bottom right from second 2 on, with the game's own glyph for Back: Esc, or B on a
  controller. Pressed once, it reads "Press again to skip". Pressed again within 3 s, it skips. A click on the hint
  counts as a press. Enter, A, `menu_key`, the right mouse button and a click elsewhere do nothing.
- **Input.** The screen holds the game's input with the mouse cursor, so EVE does not move and the game's pause menu
  does not open. The game is never paused. The input comes back 0.15 s after the end. `sbo off`, `sbo ui reset` and a
  map change give it back at once. After a Lua reload the kit gives it back.
- **SBO's own HUD.** While the bars show, no other group of SBO draws: no menu hint, no notice, no partner card, no
  quest line (`kit.alone` in `ui/kit/kit.lua`). They come back as they should be by then. When the sanction card takes
  the input, the movie ends and the card shows.
- **The game's HUD.** It is hidden while the movie or a held shot is up. `online.lobby` owns that request
  (`M.hud_pass` in `online/lobby/wiring.lua`), so it is asked there: `hud hide on` within 250 ms, `hud hide off` after
  the end. The native part passes its own key to the game's keyed HUD request, as the game's photo mode and menus do
  with theirs ([Architecture](../dev/architecture.md)). `sbo off` takes the key out. After a Lua reload the first pass
  asks `off`. `sbo-link.log` says "for the lobby" for the movie too. While `online.lobby` is off, the game's HUD
  stays.

The texts are in `ui/text` under `arrival`.

## The landing

`sbo arrival land` puts EVE at her landing beside her pod: (-18438, 17607, 637), facing the gate bridge and the city.
She can walk from there to Lily, Aria and Adam. The place is in `landing.lua`.

In Online the move is declared to the SBO relay first, as each put of EVE (`docs/online/mmo.md`). The game can refuse
the spot. Then one more try follows after 250 ms. Refused twice, she stays where she is and the log names why.

## The pods

`sbo arrival pods` lets four of SB's drop pods fall onto the gate road, once. It moves no camera: hold shot 11 or 12
first to see them. `sbo arrival pods clear` takes them away. Only this player sees the fall.

- **Path.** The sky over Xion is only a narrow crack in the rock. Each pod falls along the same line from the crack to
  its own place: 400 m, seen from below at yaw -5 and pitch 40, in 3 s. In the last 0.4 s it turns upright. The line was
  reckoned from the picture of shot 11.
- **Times.** The first three pods start at 0, 0.5 and 1 s. The own pod starts at 2 s and lands at 5 s. 0.3 s later an
  open pod stands in its place.
- **Numbers.** The line, the times and the four places are in `pods/fall.lua`, nowhere else.
- **Models.** SB's burnt pods, `DropPod_Static` and `DropPod_Open_Static`. The trail, the fire and the hit on the
  ground are SB's effects for its own pods. The pods have no collision.
- **Loading.** The assets load off the game thread. Then each 250 ms pass makes one pod, hidden. The first pod moves
  when all are there. Without a mesh nothing falls. An effect that does not load is left out.
- After the fall the standing pods take their place. On another save than the Online one the fallen pods stand until
  `clear`. Another map and `sbo off` end them too. After a Lua reload the first pass removes them. Their paths are kept
  in `sbo-arrival-pods.txt` until then.

### The standing pods

The three closed pods and the open one stay on the gate road for every player on the Online save, also for a character
that came long ago. Each player's own mod makes the same four, so nothing is sent.

- They are made when EVE comes within 150 m of the own pod and go beyond 160 m, as Adam's pod does. One is made per
  250 ms pass, after its mesh loaded off the game thread. With EVE far away nothing is loaded and nothing stands.
- They are away while a fall is on, after `sbo arrival pods clear` until the next fall or another map, and after
  `sbo off`. After a Lua reload the first pass removes the old ones, from `sbo-arrival-stand.txt`.
- They have no collision. EVE walks through them.

## Files

| File in `mod/StellarBladeOnline/Scripts/online/arrival/` | What it does |
|---|---|
| `mark.lua` | The mark: `state()`, `try()` and `done()`, no engine call |
| `commands.lua` | `sbo arrival` |
| `movie/path.lua` | Where the camera is at a time, no engine call |
| `movie/shots.lua` | The points of each shot |
| `movie/camera.lua` | The camera: the view taken, moved each frame, given back |
| `landing.lua` | EVE put at her landing, declared first |
| `pods/fall.lua` | The fall's numbers and where a pod is at a time, no engine call |
| `pods/pods.lua` | The falling pods: made, moved each frame, taken away |
| `pods/stand.lua` | The pods that stay on the gate road for everybody |
| `pods/load.lua` | The pods' assets, loaded off the game thread |
| `ui/screen.lua` | The bars, the splash, the skip hint and the input |
| `wiring.lua` | Builds them and sets `M.arrival`, which `main/pass.lua` ticks, `main/frame.lua` runs each frame and `main/base.lua` asks for the keys |

## Tests

`tests/lua/online/arrival/mark_test.lua` covers the four contents of the file, a broken one, an old character, no
character, the two tries and `sbo arrival status`.
`tests/lua/online/arrival/movie/path_test.lua` covers a path and the table of shots.
`tests/lua/online/arrival/movie/camera_test.lua` covers the view, a map change, a Lua reload and `sbo arrival shot`.
`tests/lua/online/arrival/landing_test.lua` covers the landing: declared first, refused once and twice.
`tests/lua/online/arrival/pods/pods_test.lua` covers the path, the fall, a missing asset, a map change, a Lua reload and
`sbo arrival pods`. `tests/lua/online/arrival/pods/load_test.lua` covers the loader.
`tests/lua/online/arrival/pods/stand_test.lua` covers the standing pods: the two distances, a late mesh, a Lua reload
and the change from the fallen ones.
`tests/lua/online/arrival/ui/screen_test.lua` covers the bars, the splash, the skip with the keyboard, the mouse and the
controller and the input that comes back.
`tests/lua/online/lobby/wiring_test.lua` covers the game's HUD: hidden with the movie, back after it, nothing asked
while `online.arrival` is off.
`tests/lua/online/arrival/off_test.lua` checks that a failure of this module at load turns this
module off alone.
