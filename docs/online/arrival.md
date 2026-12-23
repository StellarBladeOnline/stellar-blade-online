# Arrival

Module `online.arrival`. It is a new character's first way into SBO Xion on the Online save. A movie of 76 s
shows the drop pods over Earth, the city at night and its people, the name of the game and the fall onto the gate road.
Then EVE stands beside her open pod there and the player walks into the city. Its music is the pak `zSBO_Arrival_P`.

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
`second <n> of 76` or `ends`.

## The movie

It plays once a character, by the mark. Only this player sees it. The world runs on.

| Second | Cuts | Picture | With it |
|---|---|---|---|
| 0 to 7 | 1, 2 | Four closed pods over Earth | It fades in over 0.8 s |
| 7 to 32 | 3 to 17 | The city and the faces of its people, quicker once the beat comes at 14.05 | "Xion" at the lower left, second 7.3 to 10 |
| 32 to 41 | 18 to 21 | The beat stops. Lights come over the city. Lily's smile goes, she looks up and the camera goes up with her look | The flames of the pods burn from 30 on. From 32 to 47 they burn at a tenth of their speed, as in slow motion |
| 41 to 47 | 22 to 33 | From hit to hit of the music: one person after the other looks up, the burning pods come nearer | |
| 47 to 51.06 | 34 | Earth again, the pods below | The name of the game, second 47 to 51 |
| 51.06 to 53.31 | 35, 36 | Beside the pods, then down with them | |
| 53.31 to 54.81 | 37, 38 | Down the crack in the rock, over Aria's head | |
| 54.81 to 56.05 | 39 | The gate road | The pods hit at 55.06, 55.31 and 55.56, each nearer to the camera. The own pod hits at 56.03 |
| 56.05 to 61 | 40 | Black, on the hardest hit of the music | EVE is put at her landing. From 58.6 on the name of the game puts itself together again. It is whole at 63.8 |
| 61 to 71 | 40 | EVE from the front. She limps out of the smoke of her pod, bent over, an arm at her ribs | The picture crawls out of the black until 69, behind the title. The glow of the ground ends under the black |
| 71 to 76.5 | 41, 42 | Behind her, the bridge and the city before her | From the cut on the light is the game's own. From 74.5 on the view blends to her own camera while the black bars open |

- **Cuts.** Every cut is a hard one. It is black at the start, over the landing and after a skip only.
- **People.** Nobody only stands there. `movie/acts.lua` lists what each person does and when. It starts up to 1 s
  before the cut, so the person already moves when the picture comes. The clips are the game's own.
  They belong to the modules that stand these people: `online.tour` (Lily), `story.adam`, `fight.classes` (Aria) and
  `world.residents` (Kasim, Kaya). While one of these is off, its people stand as before or are not there.
  Lily turns to the sky at 36.04 and back at the landing. Captain Nova is not in the movie until her own look is made.
- **Faces.** `movie/faces.lua` lists the moods and who has which one when. A mood is a set of weights of the face's
  shapes, read from the game's photo mode clips. Everybody blinks. Aria's mask leaves her brows and eyes. Kasim's face
  has no shapes. At the landing and at each other end every shape is 0 again.
- **EVE.** `movie/limp.lua` has her clips, the smoke and the seconds of both. The clips are SB's own and go through
  the native part (`anim play`), as the emotes do. They do not move her. So she starts 150 cm behind
  her landing and is moved along at 50 cm a second, the pace of the walk, until 130 cm past it. Then her own
  time is slowed (`PACE`), so that she takes about 3 s to stand upright. A skip ends all of it.
  When the game refuses her landing there is no limp.
- **Light at the end.** The last hard cut also ends the movie's light and colours (`own` in `movie/shots.lua`). The engine
  drops them in the last frame of the blend to her camera, so any that is left flips the picture. A fade to a number cannot
  match: the game's own light changes with the scene.
- **Night.** The city was filmed at 23:00. The movie holds that hour from the load on
  ([Time of day](../world/daynight-internals.md)). It lets it go under the landing's black and at each other end. While
  `world.daynight` is off, the movie plays in the light there is. `sbo daynight` stays as it is set.
- **Start.** The module reads the mark when EVE comes to SBO Xion. A movie that is due counts as an open screen of SBO
  from then on. So [Lily's intro](tour.md#lilys-intro), the menu hints and the quest line wait. The movie starts once
  EVE has stood there for 1 s, SB's loading screen is gone and no other screen or menu is open. SB's loading screen is
  waited for 10 s at most.
- **Loading.** The pods are made ready while SB's loading screen is still up. The movie begins black with the input
  held until the pods and Earth are ready, 10 s at most. Pods that come later join it where they should be by then. An
  Earth that is late is left out. When another camera keeps the view for those 10 s, EVE is put at her landing and there
  is no movie.
- **The first look.** The game stalls for 1.3 s when it first draws Earth. It loads some blocks of the city only while
  the camera is near and drops them 10 s later. Each such load stalled a cut for up to 525 ms. So the camera visits
  every cut before the landing for three frames while it is still black. `movie/city.lua` keeps the loaded blocks until
  the landing. A cut to a lamp's light also needs that lamp's shadow map. The engine drops unused ones once its pool is over
  400 MB. A new one stalled a cut for 100 to 400 ms. So `movie/targets.lua` holds `r.RenderTargetPoolMin` at 2000 from
  the load to the landing and at each other end gives the game's value back. Then the camera looks at the first picture. Second 0 begins once ten frames in a row took 50 ms or less, after 4 s at most.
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
on the arrival square: farther away Kaya and Kasim have no bodies. `sbo arrival play 44` starts at that second.
`sbo arrival skip` ends the movie as the skip on screen does.

## The music

One track in three parts (`movie/music.lua`): hopeful over the city, tense from second 32 on, mysterious
again as EVE stands before her pod. The third part goes on after the movie, through [Lily's intro](tour.md#lilys-intro).
Then the music of the game comes back.

It needs the pak `zSBO_Arrival_P` in `~mods/SBOArrival`. Without it, or when its wave is not
found, the movie runs with the game's own music and the log says so once.

- **The title's sounds** are in the wave: a shimmer of metal and glass as the letters come together at second 47 and from
  59 to 63.8, and as they go from 65.8 on. They are generated with ElevenLabs.
- **Two waves** under `/Game/Sound/SBO/Arrival/Music`. `Arrival_movie` starts with second 0. Its first 57.8 s belong to
  the picture. Its hits are measured on the wave: `BEATS` in `movie/shots.lua`. The cuts are on them. Then the third part begins with its first round. After 121.8 s `Arrival_loop` takes over. It is one
  round of the third part and loops. A late frame starts it that much into itself. `Arrival_movie` ends with the loop's
  first 0.25 s, so there is sound under a late switch.
- **Skip.** The third part starts from its beginning over 1 s. The same holds for each other early end of the movie. In
  the third part a skip changes nothing. A character whose second try did not end gets no movie and no music.
- **The game's music** is silent from before second 0 to the end of the third part. A SoundMix sets the sound classes
  `BGM` and `BGM_*` to volume 0, as on the [title screen](entry.md#the-title-look). Voices and effects stay.
- **Volume.** The game's Music slider times its Master slider, read every 2 s.
  While a screen or a talk of SBO is open, the third part goes down to 18 % of that (-15 dB) over 0.6 s and comes back
  after it. At the full volume it was 7 dB louder than Lily's voice.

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

`sbo arrival shot <n>` plays one cut of the movie on SBO Xion's map. It then holds the last picture until
`sbo arrival shot off`. Another `shot <n>` goes on from one to the next. The numbers are those of the table above, 1 to
41. The hour is not held for a shot: `sbo daynight hour 23` shows it as in the movie.

- Only this player's camera moves. EVE stays where she is. The world runs on.
- The shot counts as an open screen of SBO too. The game keeps its
  input, so the console still works. `menu_key` ends the shot too.
- Kaya, Kasim, Aria and Adam have bodies only within 150 m of EVE. For their cuts she stands on the arrival
  square.
- The view is taken only from EVE. A cutscene, a talk or a boss fight that has the view keeps it. When something else
  takes the view, the shot ends.
- A map change, `sbo ui reset` and `sbo off` end it. After a Lua reload the first pass gives the view back to EVE and
  removes the camera. Its path is kept in `sbo-arrival-camera.txt` until then.

A cut (`movie/shots.lua`) has its second and two points. A point is a place, a turn, a field of view and a light. The
light is the bias of the exposure in stops. The map's own bias shows the city too dark from far off. The camera goes
from one to the other at one speed. With `ease` it starts and ends at a stand. `movie/path.lua` adds these:

- **Look.** The colours, the bloom, the dark rim, the grain and the fringe of a cut: `Shots.LOOKS`.
- **Focus.** On a face the rest is out of focus. In some cuts of the city the focus is pulled from near to far.
- **Beat.** The fringe and the view pulse with each hit of the music (`Shots.CUTS.beats`).
- **Blow.** A cut may start with a wider view (`punch`) and more light (`kick`). The camera may shake (`shake`).
- **Jumps.** A cut with `jump` shows its last second closer and tilted to the other side. When it is shorter than 2 s
  that is its last half second.
- **The sky.** `A` and `BA` point a camera at the pods up on their line, `behind` puts it behind a person.

For players sensitive to light no second has more than three kicks of light. `path_test.lua` checks each second.

The look is written on the movie's own camera, only what changed. EVE's camera is never touched. So the look is gone
with the movie's camera at every end.

**Faces.** `Shots.HEADS` holds the place and the direction of each head. `Shots.face()` works out a camera before it. A
person who moves in the city is one changed line there.

**Earth.** Earth and the stars are two actors 60 km beside SBO Xion (`movie/space.lua`), without collision, seen by this
player only. Each 250 ms pass makes one, hidden, once its assets are in memory. The assets load from the start of the
game on, as the pods' do. They are gone with the landing, the skip, each other end, a held shot's end, another map and
`sbo off`. After a Lua reload the first passes remove them. Their paths are kept in `sbo-arrival-space.txt` until then.

## The screen

This lies over the picture of the movie. `sbo arrival screen` plays cut 34 with it alone. The title shows from second 2
on then. The screen ends by the skip, or by itself after 30 s.

- **Bars.** Two black bars leave a picture of 2.39 to 1. On a screen wider than that there are none. A held shot has
  the bars too. At the movie's end they open from 74.5 to 76.5. The skip hint goes with them.
- **Title.** STELLAR BLADE ONLINE, from second 47 on for 4.05 s: [The title](#the-title).
- **Skip.** The hint shows at the bottom right from second 2 on, with the game's own glyph for Back: Esc, or B on a
  controller. Pressed once, it reads "Press again to skip". Pressed again within 3 s, it skips. A click on the hint
  counts as a press. Enter, A, `menu_key`, the right mouse button and a click elsewhere do nothing.
- **Input.** The screen holds the game's input with the mouse cursor, so EVE does not move and the game's pause menu
  does not open. The cursor waits in the bottom right corner until the player moves the mouse. The game is never
  paused. The input comes back 0.15 s after the end. `sbo off`, `sbo ui reset` and a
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

## The title

`ui/title/motion.lua` says where each part is at a time. `ui/title/view.lua` draws it on the kit. It follows the music's
beat of half a second:

| Second of the movie | What happens |
|---|---|
| 47.0 | STELLAR slams in, a letter each 0.03 s |
| 47.5 | BLADE does the same |
| 48.0 | ONLINE comes out of other signs. Each sign is right after 0.45 s |
| 49.0 | A slash parts the line along its slant |
| 49.5 | The line is whole again |
| 48.5, 49.5, 50.0 | A glitch of 0.12 s |
| 50.6 | The letters fly at the camera. They are gone at 51.02 |
| 58.6 | On the black after the landing lines of light gather. The letters flicker in one by one, torn and out of their place |
| 63.8 | The name is whole, on a hit of the music |
| 65.8 | The letters shimmer, flicker and drop out one by one while the picture comes. They are gone at 68.7 |

- **Pictures.** The letters of STELLAR BLADE and the two halves of the line are 13 pictures, white on alpha. A text
  that changes its size has each sign drawn anew in each frame. ONLINE is text, because its size stays. The pictures are in
  `assets/sbo/SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline/Scripts/online/arrival/ui/title/` through Git LFS and ship
  in the mod's folder. `tools/arrival_title.ps1` draws them in
  FZShangYiTiS (`FZSHANGYTJW`), the font of the logo in the game's title menu, with the sizes and places of that logo. The
  font is Founder's and comes with the game. The script needs its file, which this repository does not hold. It prints the
  numbers that `motion.lua` needs. ONLINE is in the same font, from the game.
- **Loading.** The pictures are read one a frame while the movie loads under black. `sbo arrival screen` reads them in the first
  frames before the title.
- **Without them.** When a picture is missing or not in at second 47, the name stands in the middle as plain text for
  the same time. The log names the picture.
- **Chance.** The signs, the bars and the shake look random but come from the time alone. So each showing is the same.

## The landing

`sbo arrival land` puts EVE at her landing beside her pod: (-18438, 17607, 660), facing the gate bridge and the city.
Her camera looks past the pod at the bridge.
She can walk from there to Lily, Aria and Adam. The place is in `landing.lua`. The movie puts her there with the same
call.

In Online the move is declared to the SBO relay first, as each put of EVE (`docs/online/mmo.md`). The game can refuse
the spot. Then one more try follows after 250 ms. Refused twice, she stays where she is and the log names why.

## The pods

`sbo arrival pods` lets four of SB's drop pods fall onto the gate road, once. It moves no camera: hold shot 39
first to see them. `sbo arrival pods clear` takes them away. Only this player sees the fall. In the movie the same pods
are over Earth first.

- **Path.** Up to second 53.31 the pods are over Earth, where the cuts need them. From 32 to 47 they are high up on
  their line over the city, for the shots of the sky (`Fall.SKY`). They are 3 to 7 times their size there: at 200 m a
  pod with its fire is a thread of light. The sky over Xion is only a narrow
  crack in the rock. Each pod falls along the same line from the crack to its own place, seen from below at yaw -5 and
  pitch 40, at 110 m/s. The cameras of cuts 34 to 37 go with the pods. Change both together.
- **The hit.** A pod drives 115 cm into the ground, which hides its pointed foot. Its top swings from the line to its
  lean and rocks for a moment. The hit is SB's own for its pods, with a burst of rock and one of dirt.
- **The crater.** Plates of rock stand up around the pod, blocks and stones lie farther out and the ground is burnt
  (`pods/crater.lua`). They show with the hit. The stones are rocks of SB with the materials of the rocks beside the gate road,
  tinted as warm as its sand (`Crater.TINT`). In the fall the burn glows until the pods stand still at 56.98, then it holds embers as on the standing pods. The open
  side of the own pod is free.
- **Times.** All are seconds of the movie. The flames start at 30. The hits are at 55.06, 55.31, 55.56 and 56.03, the own pod
  last. 0.95 s after it an open pod stands in its place, under the black. The closed ones take the turn of the standing
  pods in the same frame. `sbo arrival pods` starts at second 53.31.
- **Numbers.** The lines, the times and the four places are in `pods/fall.lua`, nowhere else.
- **Models.** SB's burnt pods, `DropPod_Static` and `DropPod_Open_Static`. The trail, the fire and the hit on the
  ground are SB's effects for its own pods. The pods have no collision.
- **Loading.** The meshes, the materials and the five effects load off the game thread from the start of the game and stay in
  memory (`core/keep.lua`). A load asked for at the arrival waits behind the map's own. Then each 250 ms pass makes one
  pod, hidden. Then each pass makes nine pieces of
  a crater. The first pod moves when all are there. For the movie an asset that is late is asked for again for 30 s.
  After that, and for `sbo arrival pods` after 10 s, nothing falls without a mesh. An effect is left out.
- After the fall the standing pods take their place. On another save than the Online one the fallen pods stand until
  `clear`. Another map and `sbo off` end them too. After a Lua reload the first passes remove them, one a pass. No
  new pod is made before that. Their paths are kept in `sbo-arrival-pods.txt` until then.

### The standing pods

The three closed pods and the open one stay on the gate road for every player on the Online save, also for a character
that came long ago. Each player's own mod makes the same four, so nothing is sent.

- They are made when EVE comes within 150 m of the own pod and go beyond 160 m, as Adam's pod does. One is made per
  250 ms pass, once its mesh is in memory. Then their craters are made, nine pieces a pass. With EVE far away nothing stands.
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
| `movie/shots.lua` | The cuts: their places, looks, blows and the faces |
| `movie/camera.lua` | The camera: the view taken, moved each frame with its look, given back |
| `movie/space.lua` | Earth and the stars: made, shown, taken away |
| `movie/city.lua` | The blocks of the city: kept loaded, let go |
| `movie/targets.lua` | The engine's render targets: kept, let go |
| `movie/acts.lua` | What the people do in their cuts, no engine call |
| `movie/faces.lua` | What their faces show, no engine call |
| `movie/limp.lua` | EVE after the crash: her clips, her steps, the smoke |
| `landing.lua` | EVE put at her landing, declared first |
| `pods/fall.lua` | The pods' numbers, over Earth and in the fall, and where a pod is at a time, no engine call |
| `pods/pods.lua` | The pods of the movie: made, moved each frame, taken away |
| `pods/stand.lua` | The pods that stay on the gate road for everybody |
| `pods/crater.lua` | The craters: their pieces, made and shown |
| `pods/load.lua` | The pods' assets, loaded off the game thread |
| `ui/screen.lua` | The bars, the black, the name of the city, the time of the title, the skip hint and the input |
| `ui/title/motion.lua` | The title: where each part is at a time, no engine call |
| `ui/title/view.lua` | The title: its pictures read, its parts drawn, the plain text without them |
| `wiring.lua` | Builds them and sets `M.arrival`, which `main/pass.lua` ticks, `main/frame.lua` runs each frame and `main/base.lua` asks for the keys |

## Tests

`tests/lua/online/arrival/mark_test.lua` covers the four contents of the file, a broken one, an old character, no
character, the two tries and `sbo arrival status`.
`tests/lua/online/arrival/movie/movie_test.lua` covers the movie: the order and the black by the second, the waits before
the start, the first look at Earth, a start in the middle, the night and Earth at each end, the skip at many seconds
with the keyboard, the controller, the mouse and the command, each part that fails, the two tries, another map, `sbo off`, `sbo ui reset`, Lily's intro that waits and `sbo arrival play`.
`tests/lua/online/arrival/movie/music_test.lua` covers the music: the mute before second 0, the switch to the loop, the
skip, each end and its fade, a missing pak or wave, a Lua reload and its calls into the game.
`tests/tools/arrival_audio_test.py` covers `tools/arrival_audio.py` up to the import, which it fakes.
`tests/lua/online/arrival/movie/path_test.lua` covers the path, the cuts, the faces, pictures as they
were filmed and the kicks of light in each second.
`tests/lua/online/arrival/movie/camera_test.lua` covers the view, the look, a map change, a Lua reload and
`sbo arrival shot`. `tests/lua/online/arrival/movie/space_test.lua` covers Earth and the stars: hidden, shown,
gone, late, missing. `tests/lua/online/arrival/movie/city_test.lua` covers the held blocks, `targets_test.lua` beside it the render targets.
`tests/lua/online/arrival/movie/acts_test.lua` checks that each cut on a face has an act or a mood. `limp_test.lua` beside it covers EVE's clips, her way without a jump, the smoke and a stop in the middle. `faces_test.lua` covers the moods, the blinks and the faces at rest after the end. The tests of the
people's own modules check that they have it.
`tests/lua/online/arrival/landing_test.lua` covers the landing: declared first, refused once and twice.
`tests/lua/online/arrival/pods/pods_test.lua` covers the path, the fall, a missing asset, a map change, a Lua reload and
`sbo arrival pods`. `tests/lua/online/arrival/pods/load_test.lua` covers the loader.
`tests/lua/online/arrival/pods/crater_test.lua` covers the craters: their pieces, the tint, a late or missing asset.
`tests/lua/online/arrival/pods/stand_test.lua` covers the standing pods: the two distances, a late mesh, a Lua reload
and the change from the fallen ones.
`tests/lua/online/arrival/ui/screen_test.lua` covers the bars, the title's seconds, its plain text, the skip with the
keyboard, the mouse and the controller and the input that comes back.
`tests/lua/online/arrival/ui/title/motion_test.lua` covers the title by the second and places as they were filmed.
`tests/lua/online/arrival/ui/title/view_test.lua` covers its pictures: the files, one a frame, a new root, a missing one.
`tests/lua/online/lobby/wiring_test.lua` covers the game's HUD: hidden with the movie, back after it, nothing asked
while `online.arrival` is off.
`tests/lua/online/arrival/off_test.lua` checks that a failure of this module at load turns this
module off alone.
