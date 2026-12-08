# Presence

New module `online.presence`, made by `tools/new_module.py`. It has one console word and no game code yet.

## What players see

To fill in: what the module does in the game and its console words. `sbo presence` and `sbo presence status` answer its
status line for now.

## How it works

To fill in: its files in `mod/StellarBladeOnline/Scripts/online/presence/` and `native/src/online/presence/`, what its
`wiring.lua` builds, the modules it reads later and the fields of `M` it sets.

## Tests

`tests/lua/online/presence/off_test.lua` checks that a failure of this module at load turns this module off alone.
`tests/lua/online/presence/presence_test.lua` checks `sbo presence`. `tests/native/online/presence/presence_test.cpp`
builds its header on the build machine.
