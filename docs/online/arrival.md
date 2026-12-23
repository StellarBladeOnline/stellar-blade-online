# Arrival

Module `online.arrival`. It is a new character's first way into SBO Xion on the Online save. A movie of 60 s flies
through the city, shows the splash and lets the drop pods fall. Then EVE stands beside her open pod on the gate road and
the player walks into the city. The tests pass. Nothing of it has run in the game yet. Its music waits for its pak.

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

`sbo arrival` and `sbo arrival status` answer the character, its word and the movie, as
`arrival: character <id>, mark movie (never started, the movie is due), movie due`. The movie is `off`, `due`, `loads`,
`second <n> of 60` or `ends`.

## The movie

It plays once a character, by the mark. Only this player sees it. The world runs on.

| Second | Shot | Picture | With it |
|---|---|---|---|
| 0 to 9 | 1 | Along the long bridge into the city | "Xion" at the lower left, second 4 to 7 |
| 9 to 15.5 | 3 | Kaya in her shop | |
| 15.5 to 22 | 4 | Kasim in front of his salon | |
| 22 to 31 | 5 | Over the north bridge to the hangar square | |
| 31 to 34 | 6 | Aria | |
| 34 to 37 | 7 | Adam and the memory pod | |
| 37 to 40 | 8 | Captain Nova with the raid terminal | |
| 40 to 45 | 9 | From the gate bridge to the square at the end of the long bridge | |
| 45 to 51 | 10 | Up to the crack in the rock | The splash from second 47 to 51 |
| 51 to 54.4 | 11 | Down the rock, Xion below | The pods start to fall at second 51 and shoot past the camera |
| 54.4 to 57 | 12 | The own pod hits the road | It is black from the hit at second 56 on. EVE is put at her landing then |
| 57 to 60 | 13 | The open pod with EVE before it, then the view over her shoulder | From second 58.8 on the view blends to her own camera |

- **Black.** Between two shots at different places the picture goes dark for 0.2 s, stays black for 0.3 s and comes
  back in 0.2 s. Shot 10 goes on where shot 9 ends, so there is none between them.
- **Start.** The module reads the mark when EVE comes to SBO Xion. A movie that is due counts as an open screen of SBO
  from then on. So [Lily's intro](tour.md#lilys-intro), the menu hints and the quest line wait. The movie starts once
  EVE has stood there for 1 s, SB's loading screen is gone and no other screen or menu is open. SB's loading screen is
  waited for 10 s at most.
- **Loading.** The pods are made ready while SB's loading screen is still up. The movie begins black with the input
  held and plays when they are ready, after 10 s at most. Pods that come later still fall when they
  are ready by second 51. Without them it plays with no fall. When another camera keeps the view for those 10 s, EVE
  is put at her landing and there is no movie.
- **Skip.** Esc or B twice, or two clicks on the hint ([The screen](#the-screen)). It works while the movie loads too.
  The picture is black at once. EVE is put at her landing and the open pod stands on the road, 1.5 s at most. Then the
  black goes.
- **The end is always the same.** EVE stands at her landing, the mark is `seen`, her camera, the input and the game's
  HUD are back. That holds for the last second, for the skip, for a part that fails and for a camera or a screen that
  something else took. It holds for `sbo ui reset` too. The log names the reason. Should the game refuse the landing
  twice, she stays in the city.
- **The one exception.** A map change, `sbo off` and a Lua reload give everything back and leave EVE where she is. The
  mark stays at its try, so the movie plays at the next login. A character whose second try did not end either gets no
  movie. EVE is put at her landing.
- **The mark.** The try is written before the first picture. `seen` is written with the landing.
- After the movie Lily's intro starts, as it does for every new character.

In Online only `status` and `skip` are open to every player. The other words are developer test words for the staff
(main/lock.lua).

For a test, `sbo arrival play` plays the movie again for any character in SBO Xion. It never touches the mark. Start it
on the arrival square: farther away Kaya and Kasim have no bodies. `sbo arrival skip` ends the movie as the skip on
screen does.

## The music

One track in three parts (`movie/music.lua`): hopeful over the city, tense from the first falling pod on, mysterious
again as EVE stands before her pod. The third part goes on after the movie, through [Lily's intro](tour.md#lilys-intro).
Then the music of the game comes back. It has not been heard in the game yet.

It needs the pak `zSBO_Arrival_P` in `~mods`. The repository does not hold it yet. Without it, or when its wave is not
found, the movie runs with the game's own music and the log says so once.

- **Two waves** under `/Game/Sound/SBO/Arrival/Music`. `Arrival_movie` starts with second 0. Its first 57.8 s belong to
  the picture. Then the third part begins with its first round. After 121.8 s `Arrival_loop` takes over. It is one
  round of the third part and loops. A late frame starts it that much into itself. `Arrival_movie` ends with the loop's
  first 0.25 s, so there is sound under a late switch.
- **Skip.** The third part starts from its beginning over 1 s. The same holds for each other early end of the movie. In
  the third part a skip changes nothing. A character whose second try did not end gets no movie and no music.
- **The game's music** is silent from before second 0 to the end of the third part. A SoundMix sets the sound classes
  `BGM` and `BGM_*` to volume 0, as on the [title screen](entry.md#the-title-look). Voices and effects stay.
- **Volume.** The game's Music slider times its Master slider, read every 2 s.

The first of these ends the third part, once the player has control:

| What | Fade |
|---|---|
| Lily's intro was over 30 s ago | A crossfade of 4 s into the game's music |
| 5 minutes without Lily's intro | The same |
| A fight, a cutscene of the game, a travel or a respawn, a lost connection, another map | 1.5 s, at once |
| `sbo off` | None |

- A travel is each warp of the game: a memory, a mission, Survival Protocol, a raid, a booth. It is read from the
  engine line of the status file. A move inside SBO Xion is no warp and ends nothing.
- `online.mmo` calls a connection lost 60 s after its session went.
- With Lily's guide off, the 5 minutes count.
- An intro that is closed before its end is not over. One that plays again from Lily's page counts anew.
- After a Lua reload the first pass with EVE there stops the sound and gives the game's music back. The mute is found by
  its name, `SBO_ArrivalMute`. The sound's path is kept in `sbo-arrival-music.txt` until then.
- The seconds stand at the top of `movie/music.lua`.

`python -I tools/arrival_audio.py --movie <cut.wav> --loop <loop.wav> --work <folder> --out <folder>` builds the pak with
the steps of `tools/sp/audio/build.py`. The cut is 121.8 s long, the loop 64 s. Another length is refused. The script
adds the 0.25 s itself. Its cook has not run yet.

## The shots

`sbo arrival shot <n>` plays one shot of the movie on SBO Xion's map. It then holds the last picture until
`sbo arrival shot off`. Another `shot <n>` goes on from one shot to the next. The numbers are the storyboard's, 1 to 13.
Shot 2 is left out: in the game it showed a fence.

- Only this player's camera moves. EVE stays where she is. The world runs on.
- The shot counts as an open screen of SBO too. The game keeps its
  input, so the console still works. `menu_key` ends the shot too.
- Kaya, Kasim, Aria, Adam and Nova have bodies only within 150 m of EVE. For shots 3 to 8 she stands on the arrival
  square.
- The view is taken only from EVE. A cutscene, a talk or a boss fight that has the view keeps it. When something else
  takes the view, the shot ends.
- A map change, `sbo ui reset` and `sbo off` end it. After a Lua reload the first pass gives the view back to EVE and
  removes the camera. Its path is kept in `sbo-arrival-camera.txt` until then.

A path is a list of points with a time, a place, a turn, a field of view and a light (`movie/shots.lua`). The light is
the bias of the exposure in stops. The map's own bias shows the city too dark from far off. Between two points
everything moves with a soft start and end. Two points at one time are a cut. The movie is all shots as one path.

## The screen

This lies over the picture of the movie. `sbo arrival screen` plays shot 10 with it alone. The splash starts at second 2
then. The screen ends by the skip, or by itself after 30 s.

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
  the input, the movie ends and the card shows. EVE is at her landing then.
- **The game's HUD.** It is hidden while the movie or a held shot is up. `online.lobby` owns that request
  (`M.hud_pass` in `online/lobby/wiring.lua`), so it is asked there: `hud hide on` within 250 ms, `hud hide off` after
  the end. The native part passes its own key to the game's keyed HUD request, as the game's photo mode and menus do
  with theirs ([Architecture](../dev/architecture.md)). `sbo off` takes the key out. After a Lua reload the first pass
  asks `off`. `sbo-link.log` says "for the lobby" for the movie too. While `online.lobby` is off, the game's HUD
  stays.

The texts are in `ui/text` under `arrival`. The name of the city is the one of the weather forecast
(`weather.regions.xion`).

## The landing

`sbo arrival land` puts EVE at her landing beside her pod: (-18438, 17607, 660), facing the gate bridge and the city.
Her camera looks past the pod at the bridge.
She can walk from there to Lily, Aria and Adam. The place is in `landing.lua`. The movie puts her there with the same
call.

In Online the move is declared to the SBO relay first, as each put of EVE (`docs/online/mmo.md`). The game can refuse
the spot. Then one more try follows after 250 ms. Refused twice, she stays where she is and the log names why.

## The pods

`sbo arrival pods` lets four of SB's drop pods fall onto the gate road, once. It moves no camera: hold shot 11 or 12
first to see them. `sbo arrival pods clear` takes them away. Only this player sees the fall. The movie starts the same
fall at second 51.

- **Path.** The sky over Xion is only a narrow crack in the rock. Each pod falls along the same line from the crack to
  its own place: 460 m, seen from below at yaw -5 and pitch 40, in 4.2 s. In the last 0.4 s it turns upright. The camera
  of shot 11 goes down beside the line, slower than the pods, so change both together.
- **Times.** The first three pods start at 0, 0.25 and 0.5 s. The own pod starts at 0.8 s and lands at 5 s. 0.3 s later
  an open pod stands in its place.
- **Numbers.** The line, the times and the four places are in `pods/fall.lua`, nowhere else.
- **Models.** SB's burnt pods, `DropPod_Static` and `DropPod_Open_Static`. The trail, the fire and the hit on the
  ground are SB's effects for its own pods. The pods have no collision.
- **Loading.** The two meshes and the three effects load off the game thread from the start of the game and stay in
  memory (`core/keep.lua`). A load asked for at the arrival waits behind the map's own. Then each 250 ms pass makes one
  pod, hidden. The first pod moves when all are there. For the movie an asset that is late is asked for again for 30 s.
  After that, and for `sbo arrival pods` after 10 s, nothing falls without a mesh. An effect is left out.
- After the fall the standing pods take their place. On another save than the Online one the fallen pods stand until
  `clear`. Another map and `sbo off` end them too. After a Lua reload the first passes remove them, one a pass. No
  new pod is made before that. Their paths are kept in `sbo-arrival-pods.txt` until then.

### The standing pods

The three closed pods and the open one stay on the gate road for every player on the Online save, also for a character
that came long ago. Each player's own mod makes the same four, so nothing is sent.

- They are made when EVE comes within 150 m of the own pod and go beyond 160 m, as Adam's pod does. One is made per
  250 ms pass, once its mesh is in memory. With EVE far away nothing stands.
- They are away while a fall is on, after `sbo arrival pods clear` until the next fall or another map, and after
  `sbo off`. After a Lua reload the first passes remove the old ones, from `sbo-arrival-stand.txt`.
- They have no collision. EVE walks through them.

## Files

| File in `mod/StellarBladeOnline/Scripts/online/arrival/` | What it does |
|---|---|
| `mark.lua` | The mark: `state()`, `try()` and `done()`, no engine call |
| `commands.lua` | `sbo arrival` |
| `movie/movie.lua` | The movie: when it is due, its order, its black, the skip and its end, no engine call |
| `movie/music.lua` | The music: its waves, the mute of the game's music, what ends it |
| `movie/path.lua` | Where the camera is at a time, no engine call |
| `movie/shots.lua` | The points of each shot, and all of them as one path |
| `movie/camera.lua` | The camera: the view taken, moved each frame, given back |
| `landing.lua` | EVE put at her landing, declared first |
| `pods/fall.lua` | The fall's numbers and where a pod is at a time, no engine call |
| `pods/pods.lua` | The falling pods: made, moved each frame, taken away |
| `pods/stand.lua` | The pods that stay on the gate road for everybody |
| `pods/load.lua` | The pods' assets, loaded off the game thread |
| `ui/screen.lua` | The bars, the black, the name of the city, the splash, the skip hint and the input |
| `wiring.lua` | Builds them and sets `M.arrival`, which `main/pass.lua` ticks, `main/frame.lua` runs each frame and `main/base.lua` asks for the keys |

## Tests

`tests/lua/online/arrival/mark_test.lua` covers the four contents of the file, a broken one, an old character, no
character, the two tries and `sbo arrival status`.
`tests/lua/online/arrival/movie/movie_test.lua` covers the movie: the order and the black by the second, the waits before
the start, the skip in each shot with the keyboard, the controller, the mouse and the command, each part that fails, the
two tries, another map, `sbo off`, `sbo ui reset`, Lily's intro that waits and `sbo arrival play`.
`tests/lua/online/arrival/movie/music_test.lua` covers the music: the mute before second 0, the switch to the loop, the
skip, each end and its fade, a missing pak or wave, a Lua reload and its calls into the game.
`tests/tools/arrival_audio_test.py` covers `tools/arrival_audio.py` up to the import, which it fakes.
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
