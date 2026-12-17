# Lily's guide

Module `online.tour`. Lily stands in SBO Xion and walks a new player through SBO's systems, one quest at a time. The
tests pass. Nothing of it has run in the game yet.

## What players see

On the Online save, Lily stands a few steps in front of the city arrival in SBO Xion. Within 2.5 m of her
the SBO menu's hint shows her name. `menu_key` (F5), or View held on a controller, opens her page. The same page is on
the SBO menu's Modes tab, anywhere in the world. The player's own saves and the coop saves never show it.

The page starts the guide, goes on with it after a skip, or skips it with Skip the guide. During the guide, Skip this
step leaves the current quest not done and goes on with the next one. Each skip asks first: Select opens a Yes and a No
row under it, and only Yes skips. It lists every quest.
Select on a done quest plays it again. After a skip, or once the guide is finished, every quest can be played again.

| Quest | Done when |
|---|---|
| Choose your character | the character creator closes |
| Look into the closet | the pause menu's Equipment page closes |
| Open the function wheel | the function wheel closes |
| Open the chat | the chat box closes |
| Bring out the rifle | the rifle is out |
| Visit Survival Protocol | Survival Protocol's menu closes. Lily gives 15 Beta Seeds |
| Look at the Beta Seeds shop | Survival Protocol's menu leaves its REWARDS tab |
| Go to Eidos 7 | EVE stands in Eidos 7, where the story begins |

The next quest comes by itself. Lily says it in one line on screen. The page's detail line says which key or button to
use. A quest whose system is missing is passed over: the chat outside a session, Survival Protocol when it is not
installed, a module that is off. It can be played later from the page.

`sbo tour` and `sbo tour status` log the chain and whether Lily stands. `sbo tour here` puts her where EVE stands in SBO
Xion until the mod reloads and logs the `Lily.AT` line for `online/tour/lily.lua`.

## How it works

| File | Job |
|---|---|
| `online/tour/quests.lua` | the quests in order, which one pays |
| `online/tour/chain.lua` | the state of one save: the current quest, skip, replay, the seeds owed |
| `online/tour/lily.lua` | when her body stands, her spot |
| `online/tour/body.lua` | the engine calls that load her parts and make the actor |
| `online/tour/ui/page.lua` | the page |
| `online/tour/wiring.lua` | the save's key, each quest's signal |

The tour and the social quest are kept per account: one line in `sbo-tour-<SteamID>-online.txt`
(`v2 state= at= done= social= owed=`). Lily's intro is kept per character slot: `sbo-tour-intro-<character id>.txt`,
keyed by the character the title's Online flow loaded (`entry_flow.played()` of `online.entry`). A second slot shares the
account's tour and gets its own intro. A `v1` line from the 8-quest chain belongs to an old tester: it reads as skipped
with the social quest skipped, and its intro is unseen. Both files are interim: where the SBO server keeps first-hour
progress is still an open question for MotherSphere.

`main/pass.lua` ticks `M.tour` every 250 ms. A quest reads one export of the module it shows, such as `M.gun.out()`.

Lily is a display actor like the district's NPCs: collision off, no SB character, no AI. Her body comes from SBO's pak
`zSBO_Characters_P`. Her parts load one a pass as soon as EVE is on SBO Xion's map, behind the entry load. She stays there
wherever EVE walks. She leaves on another map, when the map loads again and at `sbo off`. Without the pak one log line says so. Her spot then works with no body.

Her place in `lily.lua` is computed from the city arrival (4 m ahead of it). It needs a check in the game.

## The gift

Lily pays 15 Beta Seeds once on each coop save, the price of one tier 1 colour. The payment is one line in Survival
Protocol's ledger under the key `tour-lily`, through online.modes.sp's `sp_tour` export. The chain writes the amount as
owed before it pays. A crash between the two pays at the next start, and the ledger refuses a second payment.

The ledger takes coop saves only. In Online the seeds stay owed: the SBO server must keep the progress and pay there.

## Tests

`tests/lua/online/tour/`: `chain_test.lua` (order, replay, skip, the gift over a crash, bad files), `lily_test.lua` (her
body's life and her spot), `ui/page_test.lua`, `tour_test.lua` (`sbo tour`), `wiring_test.lua` (the signals through
`main.lua`) and `off_test.lua` (a failure at load turns this module off alone).
