# Outlands (experimental)

Outlands is the first world map of SBO's Online world. Its persistent level, `/Game/SBO_World/Outlands_P`, streams
SB's Wasteland, SB's Great Desert and Exile's Road between them as one World Composition map with no loading screen
inside it. The Great Desert is moved by (+5418, -126) m from SB's own place, so every Desert coordinate below adds
(541800, -12600, 0) cm to SB's. Exile's Road fills the 3024 m between the two landscapes with generated landscape
tiles.

Outlands is Online only. The warp takes the Online save alone, never a coop save, so Coop stays the story coop on
the coop save. SB's world rows `WasteLandA` and `WasteLandB`, their zones and their levels are not changed.

The module `world.maps.outlands` is a staff test tool of the first build. Its words are left out of the usage line.
In Online every word but `sbo outlands status` is a developer test word: it runs once the SBO server has logged it for
staff with the `dev` power. Its lines go to `UE4SS.log` as `[SBO][OL]` and the native part's to `sbo-link.log`.

## The test pak

The level is in the container `zSBO_Outlands` (`zSBO_Outlands.utoc`, `.ucas` and `.pak`). Each region past the Wasteland
has a pak of its own: Exile's Road's ground tiles are in `zSBO_Outlands_ExilesRoad`, the Great Desert's levels in
`zSBO_Outlands_Desert`. The mod does not ship them and the repository cannot build them: the map tools stay outside the
repository. Without the paks the module asks nothing. The module looks for them once a Lua load in
`SB/Content/Paks/~mods`. The map's `.utoc` must name `SBO_World` and `Outlands_P.umap`. Each region pak's `.utoc` must
name the level `REGION_PAKS` in `data.lua` gives it (`ExilesRoad_x0_y0.umap` for Exile's Road, `Desert_P.umap` for the
Desert), because `Outlands_P` lists the levels of every region pak.

## The rows

`native/src/world/maps/outlands/outlands_rows.h` adds three rows through SB's AddRow, asked in the world before the
first warp of a game run and read back:

| Table | Row | ID | Donor | Patches |
| --- | --- | --- | --- | --- |
| WorldTable | `SBO_Outlands` | 7133 | `CombatTestMapMk2` | UMapPath `/Game/SBO_World/Outlands_P.Outlands_P` |
| ZoneTable | `Zone_SBO_Outlands_WL` | 1000133 | `Zone_WLA_10` | WorldAlias, ZoneType 5, NpcTransitType 0, no EnterEvents, no ActiveEvents |
| ZoneTable | `Zone_SBO_Outlands_GD` | 1000134 | `Zone_WLB_10` | the same |

The zone donors are SB's open-world play zones, so EVE keeps SB's `P_Eve_ExtraSprint` on enter. Their events are
SB's story and spawn events, so the copies have none. ZoneType 5 is the type SB keeps as the arrival's zone with no
zone volume at the place. SB's own save queues nothing in it and SB's zone warp refuses to start there, as in SBO
Xion.

## sbo outlands

`sbo outlands <point>` puts EVE at one of the test points below. From another map, SBO Xion included, the native
part makes SB's URL warp into the point's zone (`outlands enter <zone index> <x> <y> <z> <yaw>`). Its guard is SBO
Xion's with two changes. It takes the Online save only. It starts from a zone of type 3, 5 or 6 only when that
zone is SBO Xion's or one of Outlands' two. Inside Outlands the point is reached by a put 10 cm over it with no load.
Each put is declared to the SBO relay first.

| Point | Place (m, Outlands frame) | Zone | Source of the height |
| --- | --- | --- | --- |
| `camp` | Central Scrap Plains camp (131.5, 122.8) | WL | SB's spawn point `WLA40_Camp_01` |
| `rim` | the north rim notch (650, 0) | WL | landscape 33.0 m, 2 m above |
| `x7` | the filled x7 strip (1000, -80) | WL | landscape 17.6 m, 2 m above |
| `plana` | Exile's Road (1890, -300) | WL | landscape 46.6 m, 2 m above |
| `planb` | east of Exile's Road (1890, 1000) | WL | landscape 49.9 m, 2 m above |
| `outer` | by Exile's Road (2450, -400) | WL | landscape 29.2 m, 2 m above |
| `passage` | Exile's Passage camp (5218.0, -520.4) | GD | SB's spawn point `WLB10_Camp_01` |
| `oasis` | Oasis camp (5880.1, -106.9) | GD | SB's spawn point `WLB10_Camp_02` |
| `labgate` | Abyss Levoire Entrance (6123.7, -6.8), 56 m east of the lab gate | GD | SB's save point `WLB10_Camp_02_SV` |
| `proof` | Exile's Road (3450, -1250), the start of the rewritten-tile test | WL | landscape -11.8 m, 2 m above |
| `north` | the Desert's north (8298, -379), the float test past 5.24 km on X | GD | landscape -47.7 m, 2 m above |
| `xion` | SBO Xion's city point | `Zone_SBO_Xion` | SBO Xion's arrival point |

`proof` lies 1579 m from `Road_A_y4` and 1636 m from `Road_B_y2`, past their 1.5 km stream distance, so neither
tile is loaded where the rewritten-tile test starts. `Road_A_y4` holds the rewritten tile: SBO
wrote its ground. `Road_B_y2` is its control, a plain copy of the same SB tile. `north` stands where a float steps by
0.0625 cm on X.

`xion` is the staff's way back. It needs SBO Xion's rows, not Outlands' pak. `sbo outlands status` prints the pak,
the rows, the native part's last answer, EVE's place with the nearest point, the recovery, the arrival hold and the
switch-off. `sbo outlands recover [on|death|off]` sets the recovery's mode until the next arrival.

`sbo outlands water`, inside Outlands, says and logs SB's water height at EVE's place: SB's
`GetWorldWaterHeight` of `SBBlueprintLibrary` on one location. It gives the top of SB's swim box at the place, or
SB's ocean height where SB has set one, or -1048576 cm with no water. Outlands holds no ocean actor. Any other
height where no swim box stands would mean SB's ocean was carried in from another map. SB adds its waves to the
ocean, so the ocean of Eidos 7 reads near 11758 cm, not exactly that.

`sbo outlands clouds on|off`, inside Outlands, sets the console variable `r.VolumetricCloud` to 1 or 0 through
`ExecuteConsoleCommand`, then says and logs the value read back. It serves the clouds' frame-time check: the same
place and camera for 30 s with the clouds on, then 30 s off. SB never sets the variable back. So a 0 set this way goes
back to 1 when EVE leaves Outlands and at `sbo off`. It never touches SB's own switch `r.VolumetricCloud_Hide`.

## Arrival

World Composition streams the tiles around EVE after the load. At each arrival and each staff move her move input is
held. The hold ends after 8 s, or after 1 s once two passes in a row read no streaming level pending
(`IsStreamingStatePending`). If she is not walking then, a line traced down from 100 m over the point finds the
ground and she is put on it. `plana` and `planb` were set from the planned ground of Exile's Road's copied tiles before
build 1 of the pak. They rely on that trace.

## Falls and deaths

`world/maps/outlands/recover.lua` is a copy of SBO Xion's recovery. EVE under Z -260 m is put back on the last place
she walked on, or on the stay's arrival point. A dead EVE gets SB's in-place respawn. The lowest landscape ground is
-207 m in the Wasteland and -256 m in the Great Desert.

## The switch-off

The kept level-design tiles hold SB's logic actors, which would run under SBO's world row. While EVE is in Outlands,
every actor of 48 SB classes is hidden, with no collision and no tick, as its tile streams in: SB's zone and
world-transition triggers, spawn points, vending machines, supply boxes, teleport machines and Tetrapods, skill
machines, storage, lootable corpses, can boxes, angel remains, battle areas, quest markers, level sequences and IED
cars. The class list is `D.SWITCH_OFF` in `world/maps/outlands/data.lua`, read from the level dumps of build 26123051.
`sbo off` puts every actor still there back as it was.

## Online

The map's realm hash is 1489134866 (`58c26512`). The SBO server's `regions` line needs it before players can join
the realm there. The realm bodies count Outlands' two zones as the realm's own, so players see each other there.
Weather uses the Wasteland's region for the whole map. Day and night use the Wasteland's values and its sky dome
`E03_ENV`.
