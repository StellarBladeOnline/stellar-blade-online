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
| Hair salon | Kasim's hair salon, the one of the game's Xion |
| Request board | Nova and the raid post |

A place shows only while its module is on and has it. The cabinet and the shop need Survival Protocol. The cabinet stands
in the underground district, 10 m below the streets of the picture. The pointer on an icon shows its name and one line about
it, in the player's language.

Start Tracking on an icon follows its place, as on the game's own icons. The compass and the game's quest line then show
it until you stop tracking it or close the game. [Quest markers](markers.md) draws it, so it needs that module and
Lily's tour (`online.tour`), which hands the targets over.

The map opens with the game's map key or its tab in the game menu, with mouse and keyboard or a gamepad. The world does
not pause.

## How it works

- `mod/StellarBladeOnline/Scripts/world/mapmarks/places.lua` lists the places and reads where they are from the modules
  that own them.
- `mapmarks.lua` hands them to the native part when they change: `mapmarks set <id>:<x>:<y>:<z> ...` (whole
  centimetres, 16 at most, `:1` after one you follow) or `mapmarks off`.
- `skin.lua` gives the game's icon widgets their picture and words. The game's text table has none for SBO's places. It
  also hears Start Tracking and Stop Tracking. The game keeps no target of SBO's: each icon has a target name that no
  table of the game knows, so the game drops it at once.
- `native/src/world/mapmarks/mapmarks.h` holds the addresses, the map row's fields and the icon's layout. The game draws
  the map by the row `Xion_Ground` of its map table, which belongs to the world Xion. While you are in SBO Xion the row
  belongs to SBO Xion. When you leave, the row is the game's again. The game shows a map only while you stand inside
  the box of its map volume. That box ends 3 cm above the floor of the underground district, so it is made 4 m deeper
  for the same time.
- `mapmarks_game.inc` does that on the game thread, only while no logic of the game runs beside it. It also answers the
  map page's own lock test, opens the map key's two gates (the zone's type, and the story
  achievement an Online character does not have) and hands the page SBO's icons in the frame it builds its icons. A
  fault turns the part off until the game restarts.
- `mapmarks_worker.inc` takes Lua's lines, swaps the map page's two vtable slots and writes the status line.

The status line is `mapmarks=<why> open=<0|1> marks=<n> built=<n>`. `why` is `on`, `off`, `build`, `fault` or the word of
what was not as expected: `registry`, `table`, `row`, `alias`, `index` or `key`. With `key` only the map key stays
blocked and the menu's tab works. `built` counts the times the game took SBO's icons. Nothing of this is saved.

## Tests

`tests/lua/world/mapmarks/`: `mapmarks_test.lua` (one line at each change, a lost line, the places), `skin_test.lua` (the
pictures and words, a click, the game's own icons left alone) and `off_test.lua` (a failure at load turns this module off alone).
`tests/native/world/mapmarks/`: `mapmarks_test.cpp` (the words, the row given and put back, nothing written when
anything is not as expected, the icons for the one frame, the map volume's box).
