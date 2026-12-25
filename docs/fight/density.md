# Enemy density

Module `fight.density`. Its lines go to `UE4SS.log` as `[SBO][DENS]`.

## What players see

From Dusk on, a memory mission of the Online save has more enemies. A group meets more on every tier, Dawn too: 30 %
more for each player past the first ([Groups](#groups)). Each extra is a copy of an enemy kind that lives in that place now. It
stands 25 to 40 m from that enemy's spawn point. SB makes it with its own create request and a key of ours, so it
fights, drops and pays as its kind does. Nothing is added on Dawn for one player. A coop save never gets extras.

The extras of one zone reset are made once. A camp rest, EVE's death or a zone change removes them in SB. The module
then makes them again in the new reset, on the same anchors.

## When it runs

On the Online save while a memory mission is in play, by the tier of that run. With a guest in the same mission only the
host's game makes them. It holds (status line `density=held why=<word>`) while:

| Word | Why |
| --- | --- |
| `nosave` | No memory mission in play, a coop save, or `story.escalation` is off |
| `dawn` | The run is on Dawn and the host plays it alone |
| `native` | The native part is not loaded |
| `guest` | A guest in the host's mission: the host's game makes the extras |
| `busy` | An SP trip or Night Operation's run (online.modes.sp's `sp_world.busy()`) |
| `solo` | A solo area (training room, Boss Challenge, an SP arena and the other zone types `Link.solo` names) |
| `photo` | Photo mode |
| `cutscene` | A theater plays or EVE is held by a level sequence |
| `load` | No EVE in the world |

`sbo density off` turns it off until `sbo density on` or the next Lua load. It is on by default.

## How it picks a place

1. **Index.** Once a Lua load it reads every EventSpawnTable row (`ForEachRow`, then `FindRow` by name), a share each
   tick within 2 ms. Each row's spawn point gets one kind. Of two rows on one point the stronger kind counts.
   - **anchor**: SpawnType EnterZone, SaveType None or ResetZone, not `bResetZoneKeepObject`, no entry in
     EventOnSpawning, EventOnDead, EventOnBattle, EventFirstTimeOnBattle or ConditionsTrigger, no TagName, no SpawnEffectList entry other than `LV_MetaAction`, a character (the first CharacterAlias) whose
     CharacterTable ActorType is Monster (3), whose Rank is not Animal, Boss or Elite and whose name is not a stationary
     kind (`DroidTurret`, `TurretLaser`, `Ground`, `SunFlower`, `Statue`, `Barnacle`).
   - **boss**: a BossMonster (4) or a Boss rank. No extra within 100 m of its point.
   - **scripted**: an NPC, a quest event's row, a row with an entry in one of those lists, a TagName or
     `bResetZoneKeepObject`. A row that could not be read is scripted too. No extra within 50 m.
   - **plain**: any other Monster: of a zone event, with a save of its own, with a spawn effect, animals, Elites,
     stationary kinds. No extra within 20 m.
2. **Spawn points.** Every 5 s it lists the spawn points (`SBSpawnPoint`) of EVE's world. Those within 250 m of her
   whose `SpawnPointName` names a row of the index count, with their place.
3. **Alive.** Once a second it reads the standing characters near EVE. An anchor point with one within 15 m counts as
   alive for this zone reset. SB makes a body only within about 60 m of EVE, so an anchor is seen alive when she passes
   it. A living anchor proves SB spawns it in this state of the story, so a row with CheckAchievements can be one.
4. **Draw.** An anchor gets an extra when the FNV-1a hash of its row Id falls under the tier's share. The same draw
   serves every tier and group, so a higher share keeps the anchors of the lower ones.
5. **Place.** Eight places 25 to 40 m from the point, an eighth of a turn apart, angle and distance by hash. The first one
   60 to 110 m from EVE (on the ground) that no rule refuses is settled on the navmesh (`settle.lua`, a copy of Night
   Operation's `W.settle`), then checked again. Refused: more than 3 m above or below the anchor's point, the limits
   of step 1, within 100 m of a raid spot (`rules.lua`'s copy of the 12 spots), within 20 m of another extra.
6. **Create.** `ServerRequest_CreateActor(<the anchor's CharacterTable Id>, place, yaw facing the point, false, true, 0,
   key, 4, None, false)`. The key is `0xE0000000 | n << 8 | 4`: the range of the shared enemies' extras
   (`game/spawn_sync.h`), slot 4 (stage 4b uses 1 to 3). n counts up from a number taken from the clock at the Lua
   load. One create a tick at most. A place whose ground was refused is not tried again in this zone reset. The anchor's
   next place comes on a later tick.

The zone reset is the world's address with the engine line's area and reset count of ` rest=<n>:`. A new one forgets
the extras made. So does a solo area (the hub) or no difficulty tier (`nosave`): the next play of the mission loads the
world anew, with the same area and count. While the line has no area (no engine line, or the world and SB's logic name different zones) it waits with
`why=zone`, so that the same zone reset after it makes nothing again.

## Numbers

Numbers of this module's own choosing, within the limits of `facts_density.md` (section 4: 8 living extras near EVE is
the highest number with a test behind it).

| Tier | Share of anchors, solo | Near EVE (120 m), solo | Near EVE, two players | Made per zone reset, solo | Made per zone reset, two players |
| --- | --- | --- | --- | --- | --- |
| Dawn | 0 | 0 | 2 | 0 | 6 |
| Dusk | 8 % | 3 | 4 | 9 | 10 |
| Eclipse | 14 % | 4 | 5 | 12 | 12 |
| Abyss | 20 % | 6 | 6 | 18 | 14 |
| Void | 26 % | 7 | 7 | 21 | 16 |
| Extinction | 33 % | 8 | 8 | 24 | 18 |

"Near" counts the places of the extras made in this zone reset, not the bodies: Lua sees no body past about 60 m.
A dead extra still counts until the zone resets. The made total bounds the logic actors that far extras keep.

## Groups

MotherSphere's table of 25 December 2026: 30 % more enemies for two players, 60 % for three and 90 % for four. Enemies
keep their health and damage. Bosses get more health ([enemy scaling](scaling.md)). `R.limits(tier, players)` in
`rules.lua` adds 30 points to the share for each player past the first, up to every anchor once. It adds 1 to the near cap and 6 to
the total for each further player, up to 8 and 24. So the caps, not the share, hold the count in a crowded place.

`group.lua` counts the players: the host and each member past the handshake who does not stand in a solo area (SBO Xion
is one). They count only while both games run the [shared fight](enemies.md) (`fight=on` and `her=on` on the `fight=`
line). The shared fight does not run in plain Online play yet (`fight_slot` in `native/src/game/slot.h`), so until it
does a group gets the numbers of one player. A player who joins or leaves changes the share at the next tick. Extras already made stay.

## With a guest

Only the host's game makes extras, by his tier. Without the shared fight the guest has none. The shared enemies (`fight.enemies`, same spawns) send each key of the
extras' range to the guest's game, which makes the same body and pairs it. Her game refuses one with `no such enemy`
while she has no living enemy of that kind, then takes it again later. The caps with a group stay low: each extra takes one
of the 16 pairs the shared enemies hold, besides the extras of `enemy_extra`.

## Status line

`sbo density` (or `sbo density status`):

`density=<on|off|held> why=<word> tier=<1-6> rows=<read>/<all> points=<n> anchors=<alive>/<n> made=<n> next=<key>`

`why` while on: `index` (rows being read), `zone` (no area on the engine line), `scan` (spawn points being read), `wait` (no place now), `made`, `ground`
(the last place was refused after the navmesh), `full` (the near cap), `spent` (the zone reset's total), `keys` (n
ran out).

Log lines: `index: <n> EventSpawnTable rows, their names read in <ms> ms` (one ForEachRow in one tick: over 50 ms is
a fail of the game test), `made 0x<key>: <character> (<Id>) at x,y,z, <m> m from EVE, <m> m from
<point>; ...`, `<point>: no extra (<why>)` and `zone reset <epoch>: <n> extras made in <epoch> forgotten`.

## What it does not do yet

- No native despawn. A living extra far from EVE keeps its logic actor until the zone resets (SB releases its body
  past about 80 m). The made total bounds them. A despawn past 120 m by the raid module's pattern (despawn job
  `0x141b08a30`) needs a native part: a later step.
- No tier of its own for an extra: `fight.tiers` gives it the difficulty tier's HP and attack. It rolls no colour.
- No longer view distance: an extra keeps SB's default pooling distance. SB's summons call `0x141a69560(fsb, 1, d, 0)`
  for that: a later native step.
- No check of camps or area control volumes: their places are not known as data. The 50 m around scripted rows and
  the alive rule stand in for cutscene triggers.
- No settings row: the switch is the console word.

## Game test

Seen on 24 December 2026 in mission 4 on Extinction, one player: extras in WLA_10 and WLA_40, their HP and attack raised
as the tier says, one fought EVE, new ones came after her death, and the frame rate stayed the same with the switch on
and off.

1. In mission 4 on Dusk or higher, solo. Open the console (F10 twice) and type `sbo density`.
   Expect `density=on why=index` at first, then within about a minute `why=wait` with `rows=<n>/<n>` equal.
2. Walk on into the Wasteland. Expect `anchors=<alive>/<n>` to rise as EVE passes enemies. Then expect a log line
   `made 0xE....04:` with a distance from EVE of 60 to 110 m.
3. Walk to the place the line names. The extra's body appears at about 60 m. It must fight, go home after a chase, die
   and pay as its kind does, then vanish.
4. Rest at a camp. Expect `zone reset ...: <n> extras made in ... forgotten`. The extra must be gone. New ones come in the
   new reset.
5. `sbo density off`: `density=off why=word`, no new `made` lines. `sbo density on` brings it back.
6. Watch the frame gap line: no gap over 50 ms at the index or the scans. The `index:` line gives the time of the
   names' read.
7. On Dawn alone: `density=held why=dawn` and no `made` line. With a second player in the mission `made` lines come.
8. Two players in one mission (after 1 to 7): the host's `made` lines, the guest's game shows the same extra (her log: `spawned` for the
   key). A guest's own `sbo density` says `why=guest`.

## Tests

`lua5.4 tests/lua/fight/density/rules_test.lua`, `density_test.lua`, `group_test.lua`, `settle_test.lua`, `commands_test.lua`,
`wiring_test.lua` and `off_test.lua`.
