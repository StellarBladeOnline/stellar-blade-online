# Map marks

The game's own map opens in SBO Xion and shows SBO's places. The game blocks its map in a warp zone, which SBO Xion is.
SBO Xion has the streets of the game's Xion, so the game's picture of Xion fits it.

## What it shows

| Icon | Place |
|---|---|
| The game's own | You |
| Dungeon | Adam and his pod, where the missions start |
| Star | Lieutenant Aria |
| Person | Lily |
| Monster | The Survival Protocol cabinet |
| Shop | The Beta Seeds shop |

A place shows only while its module is on and has it. The cabinet and the shop need Survival Protocol. They stand in the
underground district, 10 m below the streets of the picture. The pointer on an icon shows its name and one line about
it, in the player's language.

The map opens with the game's map key or its tab in the game menu, with mouse and keyboard or a gamepad. The world does
not pause.

## How it works

- `mod/StellarBladeOnline/Scripts/world/mapmarks/places.lua` lists the places and reads where they are from the modules
  that own them.
- `mapmarks.lua` hands them to the native part when they change: `mapmarks set <id>:<x>:<y>:<z> ...` (whole
  centimetres, 16 at most) or `mapmarks off`.
- `skin.lua` gives the game's icon widgets their picture and words. The game's text table has none for SBO's places.
- `native/src/world/mapmarks/mapmarks.h` holds the addresses, the map row's fields and the icon's layout. The game draws
  the map by the row `Xion_Ground` of its map table, which belongs to the world Xion. While you are in SBO Xion the row
  belongs to SBO Xion. When you leave, the row is the game's again.
- `mapmarks_game.inc` does that on the game thread, only while no logic of the game runs beside it. It also answers the
  map page's own lock test, lets the map key through and hands the page SBO's icons in the frame it builds its icons. A
  fault turns the part off until the game restarts.
- `mapmarks_worker.inc` takes Lua's lines, swaps the map page's two vtable slots and writes the status line.

The status line is `mapmarks=<why> open=<0|1> marks=<n> built=<n>`. `why` is `on`, `off`, `build`, `fault` or the word of
what was not as expected: `registry`, `table`, `row`, `alias`, `index` or `key`. With `key` only the map key stays
blocked and the menu's tab works. `built` counts the times the game took SBO's icons. Nothing of this is saved.

## Tests

`tests/lua/world/mapmarks/`: `mapmarks_test.lua` (one line at each change, a lost line, the places), `skin_test.lua` (the
pictures and words, the game's own icons left alone) and `off_test.lua` (a failure at load turns this module off alone).
`tests/native/world/mapmarks/`: `mapmarks_test.cpp` (the words, the row given and put back, nothing written when
anything is not as expected, the icons for the one frame).
