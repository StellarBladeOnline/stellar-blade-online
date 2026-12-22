# Quest markers

SBO's targets are drawn by the game itself, as its own quest targets: the mark on the compass, and the marker over the
place with its metres. SBO adds them to the game's list of quest targets and the game does the rest. Today
[Lily's guide](../online/tour.md) uses it for Aria, Adam and the stops of her tour.

## When they show

The game's rules decide, the same as in its own Xion:

- In SBO Xion the compass and the marker show for about 11 seconds after a new main target. A scan shows them again.
- The compass shows every target. In the world only the nearest one has a marker, with its distance in metres.
- The marker hides out of view and far away. The compass gives the direction.

The main target has the orange icon of a main quest. Another one has the teal icon of a side quest. A place you track on
the [map](mapmarks.md) has the icon of a request.

SBO takes its targets out of the list while one of its own screens is open, on another map and at `sbo off`. At the
title the game frees the whole list. Nothing of it is saved.

## How it works

- `mod/StellarBladeOnline/Scripts/world/markers/markers.lua` holds `M.markers.want(list, hide)`. The caller hands it the
  targets every 250 ms. It asks the native part only when they change: `markers set <type>:<x>:<y>:<z> ...` (whole
  centimetres, 8 at most), `markers off`, and `markers show` at a new main target. It returns true and whether the game
  shows them now, or nil when the native part does not draw them. The caller then draws its own.
  `M.markers.follow(list)` holds the places the player tracks on the map. They go after the caller's targets, without
  one that stands at the same place.
- `native/src/world/markers/markers.h` holds the entry's layout, the addresses and one look at the list: ours that are
  no longer wanted go out, missing ones go in through the game's own add. The game rebuilds the list at eight events,
  the scan among them, and drops ours. The next frame puts them back.
- `native/src/world/markers/markers_game.inc` runs that look each frame on the game thread, in the game only and never
  while the game's logic runs beside it. A fault turns the part off until the game restarts.
- `native/src/world/markers/markers_worker.inc` takes Lua's lines and writes the status line.

The status line is `markers=<on|off|build|fault> held=<0|1> all=<n> set=<5 digits>`. `held` is 1 while ours are in the
list and `all` counts every entry in it. The digits are the bytes of the game's tracking set: read the list again, a
scan, a new target, shown, not to be shown.

## Tests

`tests/lua/world/markers/`: `markers_test.lua` (one line at each change, when the game is asked to show, a lost line, no
native part) and `off_test.lua` (a failure at load turns this module off alone). `tests/native/world/markers/`:
`markers_test.cpp` (the words, the list with the game's own entries around ours, the bindings, the status line).
