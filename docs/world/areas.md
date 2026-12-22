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
| Great Desert | `WasteLandB` | Once story mission 7 (Matrix 11 to Tachy) is done at any tier |

The missions done come from story.escalation's `ever_done`. It gives nil in Online until the tier ledger is on the
Online save (server work). Until then only the two Xions are open in Online. Off the Online save the rule does not
apply: every area is open, so solo and Coop play do not change.

## Lily's line

When an Online player is on the map of a closed area, Lily says one radio line (Q76), as text for now:

- Wasteland: "Whoa, not yet. The Wasteland opens once you've beaten Gigas in Eidos 7. Talk to Adam."
- Great Desert: "Hold on. The Great Desert opens after Matrix 11. Talk to Adam."
- Any other closed area: "That area's still sealed. Adam can send you there once you're ready."

She says it once per approach. It comes again only after the player has been on another map. A loading screen does not
count as leaving. The area is the world whose map in `core/worlds.lua` is the player's map. Without the wall she speaks
once the player is inside the area, not at its edge.

`sbo areas` (or `sbo areas status`) lists the open areas and says whether the rule applies.

## How it works

- `mod/StellarBladeOnline/Scripts/world/areas/rule.lua`: the rule, pure. `Rule.open(id, online, ever)` and
  `Rule.list(online, ever)`.
- `wiring.lua` sets two exports. `area_open(world)` gives true or false, nil for an area the rule does not know.
  `areas_open()` gives the open areas' ids. With this module off both are stubs that give nil: a reader takes that as
  closed. world.raids reads `area_open` for its raid zone icons (`raid_icons`). `areas_tick()` runs Lily's line;
  main/pass.lua calls it every 250 ms.
- `lines.lua`: Lily's line, once per approach. Its words are `areas` in every `ui/text/` file.

## Tests

`tests/lua/world/areas/rule_test.lua` checks the rule and `sbo areas`. `tests/lua/world/areas/lines_test.lua` checks
that Lily's line comes once per approach and only in a closed area on the Online save.
`tests/lua/world/areas/off_test.lua` checks that a failure of this module at load turns this module off alone.
