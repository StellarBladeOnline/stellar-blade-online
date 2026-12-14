# Classes

Module `fight.classes`. A player chooses one of 8 classes on each coop save. Each class has two or three tools, which a
wheel on the grenade button will open. So far the module has the classes, the choice, the class page and the tools' rows
in the game's tables. The tools do nothing yet. The tests pass. Nothing of it has run in the game.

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
| `fight/classes/rows/list.lua` | the tools' table rows as the native part writes them, for the read-back |
| `fight/classes/rows/rows.lua` | asks for the rows at the title and reads them back |
| `fight/classes/wiring.lua` | the save's key, the exports `classes`, `classes_page` and `class_rows` |
| `native/src/fight/classes/classes_rows.h` | the rows: the `classes` batch |
| `native/src/fight/classes/classes.h` | empty: the native part comes with the wheel |

The choice is one line, `v1 class=<class|none>`, in `sbo-class-<SteamID>-<coop index>.txt` in the mod's folder. A
missing file, another version or an unknown class means no class. The file is read once when the save changes.

`M.classes.state()` gives the class's word, or nil. Off a coop save, in Online, before the Steam link and after `sbo
off` it gives nil and why. `M.classes.pick(id)` gives true, or false and why. A choice is refused while a tool of the
class cools down. The function `cooling` in `wiring.lua` gives those seconds. It answers nil until the tools run.

## The tools' rows

A tool is one EffectTable row put on EVE. The `classes` batch adds 40 EffectTable rows (IDs 9101001 to 9101096) and 3
TargetFilterTable rows (9101901 to 9101903) through SB's own AddRow, as every batch of `native/src/rows/rows.h`. It
needs no pak and no Survival Protocol. Mending field uses SB's own `Item_Heal_Grenade` (8000117).

`main/pass.lua` asks for the batch at the title on the coop save files, once a game run, never after `sbo off`.
`rows.lua` then reads every written field back. `M.class_rows.ready()` is true once all of them read back as written. A
refusal, a fault or one wrong field keeps it false for the game run and logs why under `[CL]`. No row is written into a
save.

Each row copies a shipped row, then writes over what that row held for its own job. `classes_rows.h` says which and
gives the addresses that show how SB runs them.

| Tool | Row | What it does |
|---|---|---|
| Heal pulse | `SBOClass_HealPulse` | 35 % of max HP at once |
| Second wind | `SBOClass_SecondWind` | for 90 s HP stops at 5 %; at 6 % or less it ends and heals 45 % |
| Sentry | `SBOClass_Sentry` | 12 s: once a second the nearest enemy within 15 m takes 0.5 x EVE's attack |
| Shield boost | `SBOClass_ShieldUp` | 15 s: max shield +50 %, the shield filled after 0.1 s |
| Brace | `SBOClass_Brace` | 8 s: 35 % less damage |
| Beta battery | `SBOClass_Battery` | 300 Beta |
| Barrier | `SBOClass_Barrier` | 10 s: 40 % less damage from most shots (a few enemy shots have no range flag) |
| Ricochet | `SBOClass_Ricochet` | 10 s: a hit of EVE's deals 0.35 x her attack to enemies within 6 m, at most every 0.4 s |
| Shockwave | `SBOClass_Shockwave` | 2 x attack and a stun to enemies within 6 m |
| Scanner | `SBOClass_Scan` | 10 s: the nearest enemy within 15 m takes 25 % more damage and shows its weak point |
| Long shot | `SBOClass_LongShot` | after 1 s the nearest enemy within 40 m takes 3 x attack |
| Counter window | `SBOClass_Counter` | 8 s: the perfect dodge and parry window 0.1 s longer |
| Surge | `SBOClass_Surge` | 10 s: attack +15 %, each hit heals 1.5 % of max HP |
| Stasis | `SBOClass_StasisA`, `B`, `C` | the nearest enemy within 15 m at a tenth of its speed |
| Shield breaker | `SBOClass_Breaker` | 35 % of the shield of enemies within 6 m, 20 % of a boss's |
| Slow field | `SBOClass_SlowA`, `B`, `C` | 8, 6 or 4 s: enemies in the field where EVE stood at half speed |

Four facts of the game set their numbers:

- Stasis runs on the clock of the enemy it slows. Its life in the row is the wanted time times 0.1, the speed left:
  0.4 for 4 s. The three rows last 4, 3 and 2 s on a normal enemy, 2.5, 1.9 and 1.3 s on an elite, 1.5, 1.1 and 0.8 s
  on a boss. An enemy in a phase change is left alone.
- A slow field would slow its own clock too. `bIgnoreTimeScale` keeps its time. It leaves projectiles alone, since SB
  would slow EVE's own with them.
- Damage reduction rows add up. Brace alone gives 35 %.
- At 100 % less damage from shots a shot would heal EVE. Her gear raises the same stat, so the barrier stays at 40 %.

## Tests

`tests/lua/fight/classes/`: `classes_test.lua` (the data and its words), `choice_test.lua` (the file, the refusals),
`ui/page_test.lua` (the page in the SBO menu's tab), `commands_test.lua` (`sbo class`), `wiring_test.lua` (the save's
key, the refusals and when the rows are asked, through `main.lua`), `rows/list_test.lua` (the Lua list against the
native rows and the tools' times), `rows/rows_test.lua` (the ask at the title, the read-back, each refusal) and
`off_test.lua` (a failure at load turns this module off alone). `tests/native/fight/classes/classes_rows_test.cpp`
builds each row as the game would hold it and checks its numbers and that nothing of the copied row is left.
`tests/native/rows/rows_test.cpp` runs the whole batch. `tests/native/fight/classes/classes_test.cpp` builds the empty
native header.
