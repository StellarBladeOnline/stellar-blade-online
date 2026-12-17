# Areas

`world.areas` says which areas an Online character may be in. It holds the data only: no wall keeps a player out of a
closed area yet. The wall needs facts read in Ghidra first (how SBO Xion and Xion connect to the Wasteland and the
Great Desert on foot).

## The rule

Schizo's decision of 17 December 2026, on the Online save only:

| Area | World | Open |
| --- | --- | --- |
| SBO Xion | `SBOXion` (SBO's name) | Always |
| Xion | `Xion` | Always, until MotherSphere answers whether SB's own Xion is a place in Online (question 2) |
| Wasteland | `WasteLandA` | Once story mission 3 (Eidos 7 to Gigas) is done at any tier |
| Great Desert | `WasteLandB` | Once story mission 5 (Matrix 11) is done at any tier |

The missions done come from story.escalation's `ever_done`. It gives nil in Online until the tier ledger is on the
Online save (server work). Until then only the two Xions are open in Online. Off the Online save the rule does not
apply: every area is open, so solo and Coop play do not change.

`sbo areas` (or `sbo areas status`) lists the open areas and says whether the rule applies.

## How it works

- `mod/StellarBladeOnline/Scripts/world/areas/rule.lua`: the rule, pure. `Rule.open(id, online, ever)` and
  `Rule.list(online, ever)`.
- `wiring.lua` sets two exports. `area_open(world)` gives true or false, nil for an area the rule does not know.
  `areas_open()` gives the open areas' ids. With this module off both are stubs that give nil: a reader takes that as
  closed. world.raids reads `area_open` for its raid zone icons (`raid_icons`).

## Tests

`tests/lua/world/areas/rule_test.lua` checks the rule and `sbo areas`. `tests/lua/world/areas/off_test.lua` checks that
a failure of this module at load turns this module off alone.
