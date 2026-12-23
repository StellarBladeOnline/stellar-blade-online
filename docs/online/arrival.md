# Arrival

Module `online.arrival`. It is a new character's first way into SBO Xion on the Online save. The tests pass. Nothing of
it has run in the game yet. Only the mark below exists so far. No screen shows and EVE is not moved.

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

## Files

| File in `mod/StellarBladeOnline/Scripts/online/arrival/` | What it does |
|---|---|
| `mark.lua` | The mark: `state()`, `try()` and `done()`, no engine call |
| `commands.lua` | `sbo arrival` |
| `wiring.lua` | Builds them and sets `M.arrival`, which `main/pass.lua` ticks and `main/base.lua` asks for the keys |

## Tests

`tests/lua/online/arrival/mark_test.lua` covers the four contents of the file, a broken one, an old character, no
character, the two tries and `sbo arrival status`. `tests/lua/online/arrival/off_test.lua` checks that a failure of
this module at load turns this module off alone.
