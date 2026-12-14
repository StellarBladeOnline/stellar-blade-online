# Classes

Module `fight.classes`. A player chooses one of 8 classes on each coop save. Each class has two or three tools, which a
wheel on the grenade button will open. So far the module has the classes, the choice and the class page. The tools do
nothing yet. The tests pass. Nothing of it has run in the game.

## What players see

The SBO menu's Modes tab has a row "Class" on a coop save, alone or in a Coop session. Its page lists the classes in
four pairs, then "No class". The chosen one says "Chosen".

- Select (A, Enter or a click) chooses the class. The detail line says what its tools do.
- Left or right (D-pad, stick or arrow keys) names the tools of the class under the cursor. It chooses nothing.

| Pair | Class | Tools, with their cooldown |
|---|---|---|
| Healing | Vitalist | Heal pulse 45 s, Second wind 240 s |
| Healing | Overseer | Mending field 60 s, Sentry 45 s |
| Defense | Exoguard | Shield boost 45 s, Brace 40 s |
| Defense | Mechanist | Beta battery 60 s, Barrier 45 s |
| Attack | Descender | Ricochet 40 s, Shockwave 30 s |
| Attack | Lancer | Scanner 35 s, Long shot 35 s |
| Balanced | Tachyon | Counter window 30 s, Surge 60 s |
| Balanced | Beta Splicer | Stasis 45 s, Shield breaker 30 s, Slow field 50 s |

The player's own saves and Online have no class: the page has no row there. `sbo class` then says why.

`sbo class` and `sbo class status` log the class of this save and its tools. `sbo class pick <class|none>` chooses as
the page does. The class words are `vitalist`, `overseer`, `exoguard`, `mechanist`, `descender`, `lancer`, `tachyon`
and `splicer`. Online refuses every use of `sbo class` but `status` ([Online locks the
settings](../players/settings.md#online-locks-the-settings)).

## How it works

| File | Job |
|---|---|
| `fight/classes/classes.lua` | the classes and their tools, data only: the EffectTable row of each tool, its cooldown, how long it runs, the range within which it needs an enemy |
| `fight/classes/choice.lua` | the class of one save: its file, its state, the choice and why it is refused |
| `fight/classes/ui/page.lua` | the page |
| `fight/classes/commands.lua` | `sbo class` |
| `fight/classes/wiring.lua` | the save's key, the exports `classes` and `classes_page` |
| `native/src/fight/classes/classes.h` | empty: the native part comes with the wheel |

The choice is one line, `v1 class=<class|none>`, in `sbo-class-<SteamID>-<coop index>.txt` in the mod's folder. A
missing file, another version or an unknown class means no class. The file is read once when the save changes.

`M.classes.state()` gives the class's word, or nil. Off a coop save, in Online, before the Steam link and after `sbo
off` it gives nil and why. `M.classes.pick(id)` gives true, or false and why. A choice is refused while a tool of the
class cools down. The function `cooling` in `wiring.lua` gives those seconds. It answers nil until the tools run.

The rows 9101001 to 9101099 that `classes.lua` names are not in the game's tables yet.

## Tests

`tests/lua/fight/classes/`: `classes_test.lua` (the data and its words), `choice_test.lua` (the file, the refusals),
`ui/page_test.lua` (the page in the SBO menu's tab), `commands_test.lua` (`sbo class`), `wiring_test.lua` (the save's
key and the refusals through `main.lua`) and `off_test.lua` (a failure at load turns this module off alone).
`tests/native/fight/classes/classes_test.cpp` builds the native header.
