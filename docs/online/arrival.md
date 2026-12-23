# Arrival

Module `online.arrival`. It is a new character's first way into SBO Xion on the Online save. The tests pass. Nothing of
it has run in the game yet. The mark and the camera shots of the movie exist so far. The movie does not start by itself.
EVE is not moved.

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

## Files

| File in `mod/StellarBladeOnline/Scripts/online/arrival/` | What it does |
|---|---|
| `mark.lua` | The mark: `state()`, `try()` and `done()`, no engine call |
| `commands.lua` | `sbo arrival` |
| `movie/path.lua` | Where the camera is at a time, no engine call |
| `movie/shots.lua` | The points of each shot |
| `movie/camera.lua` | The camera: the view taken, moved each frame, given back |
| `wiring.lua` | Builds them and sets `M.arrival`, which `main/pass.lua` ticks, `main/frame.lua` runs each frame and `main/base.lua` asks for the keys |

## Tests

`tests/lua/online/arrival/mark_test.lua` covers the four contents of the file, a broken one, an old character, no
character, the two tries and `sbo arrival status`.
`tests/lua/online/arrival/movie/path_test.lua` covers a path and the table of shots.
`tests/lua/online/arrival/movie/camera_test.lua` covers the view, a map change, a Lua reload and `sbo arrival shot`.
`tests/lua/online/arrival/off_test.lua` checks that a failure of this module at load turns this
module off alone.
