# Announcements and notices

New module `online.notices`, made by `tools/new_module.py`. It has one console word and no game code yet.

## What players see

To fill in: what the module does in the game and its console words. `sbo notices` and `sbo notices status` answer its
status line for now.

## How it works

To fill in: its files in `mod/StellarBladeOnline/Scripts/online/notices/`, what its `wiring.lua` builds, the modules it
reads later and the fields of `M` it sets.

## Tests

`tests/lua/online/notices/off_test.lua` checks that a failure of this module at load turns this module off alone.
`tests/lua/online/notices/commands_test.lua` checks `sbo notices`.
