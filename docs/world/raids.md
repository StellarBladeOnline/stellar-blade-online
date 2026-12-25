# Raid bosses

Raid bosses are Survival Protocol's (SP's) raid lines, fought for Beta Seeds. The module is `world.raids`. SP is a
separate mod: the bosses' names and stats come from its `sbo-catalogue.txt` at run time. Without SP's raid lines the
page has no raid, the kiosk shows no hint and the flow writes nothing.

Its lines go to `UE4SS.log` as `[SBO][RAID]`. By 14 December 2026 raid zones were
fought alone in the game and each raid boss was killed: see
[Bosses the story ends](#bosses-the-story-ends). A raid with its 10 Beta Seeds warp (`sbo raid go`) has not been tested
in game.

## A raid

A warp costs 10 Beta Seeds. A kill pays `25 x tier` for the first kill of that tier on a day, then `5 x tier`. The
boss is down for one hour of real time after a kill. Raids are single play: a Coop session refuses them.

On screen a raid's tier is called Rank. "Tier" is the difficulty only, Dawn to Extinction. The code, the console words
and this page say raid tier.

Every tier is fought in SP's arena for now. `world/raids/spots.lua` has no open-world place yet, so the open-world
path (leave SBO Xion, travel, `raid spawn`) is not reached.

The kiosk in SBO Xion is the raid post by the Tetrapod, between Lieutenant Aria and Adam. It answers within 2.5 m of
Nova's place.

## The Online save's raids

On the Online save Adam offers the raids: Raid bosses in his talk, or the same page on the SBO menu's Modes tab. The SBO
server decides which are open and what a kill pays. SP's warp price, its ledger, the raid zones, the grade points and the
sword glow stay off there. `world/raids/online/list.lua` holds the raids:

| Raid | Opens with mission | Rank | Fought in zone |
| --- | --- | --- | --- |
| Gigas | 3 | 1 | W3, Wasteland |
| Stalker | 5 | 3 | W1, Wasteland |
| Tachy | 7 | 5 | W4, Wasteland |
| Juggernaut | 6 | 3 | G4, Great Desert |
| Belial | 10 | 4 | G1, Great Desert |
| Elder | 15 | 5 | G2, Great Desert |

A raid opens once its mission was done at any difficulty. A locked raid hides its boss's name. Each raid has an
arrival place 40 to 75 m from the boss (`out` in the list), where a revive brings her back too.

`world/raids/online/trip.lua` runs one raid. The server opens the run (`POST /v1/me/raids/start`). `online.entry` writes
the save with the raid's place and SB reloads it there. The boss comes once EVE is within 90 m of its spot, at the raid's
rank. When she dies or goes 100 m away it leaves and comes back whole at her next approach. Her kill is posted
(`POST /v1/me/raids/done`) again every 10 s until the server answers. SBO Xion's warp brings her home meanwhile. Leave the raid
gives the run up (`POST /v1/me/raids/giveup`). The bosses need SP's rows, which are asked at the title: without SP the
page says so. Raids are single play for now.

A kill whose answer did not come before the game closed is not paid: the run is not kept on the PC.

## Nova

Nova is the raid NPC at the kiosk, on the Online save only. SB's interact button, menu_key or View held at the kiosk
starts her talk (`world/raids/nova/talk.lua`, drawn by `world/raids/nova/ui/talk_box.lua`). She has subtitles only.
Her body is one of [Xion's residents](residents.md). Her first talk plays three lines. Then the rows Find a party and Not now show. A return
visit plays one of three return lines at random, then the same rows. Not now plays her answer and ends the talk. Find a
party says it is not available yet: no party finder exists.

The first talk completes the Wasteland unlock event. It writes `met=1` to `sbo-nova-<SteamID>.txt`, one file a Steam
account. The export `nova_met()` reads it: true or false, nil while the SteamID cannot be read. This local file is
interim. It moves to the Online save's ledger with ESC-4.

An arena raid writes the pending file, spends the seeds, then starts SP's raid trip. A won fight pays the kill. A lost
fight pays nothing. A trip that ends with no result gives the 10 seeds back. A refund is paid only for a warp the
ledger spent.

## Raid zones

`zones/` holds 12 open-world raid zones: W1 to W6 in the Wasteland (WasteLandA) and G1 to G6 in the Great Desert
(WasteLandB). Each zone has a max tier from 1 to 6 (`zones/list.lua`). Six of them are known zones, marked `fixed=true`:
their boss always comes at the max tier. The other six draw a tier up to their max. Every spot was read in game with
`sbo raid spot`. Two spots stand at least 190 m apart, so EVE leaves one zone's 100 m leash before she is within 90 m of
another spot.

| Map | Known zones (tier) | Zones that draw (max tier) |
| --- | --- | --- |
| Wasteland | W3 (1), W1 (3), W4 (5) | W5 (3), W6 (4), W2 (4) |
| Great Desert | G4 (3), G1 (4), G2 (5) | G5 (5), G6 (6), G3 (6) |

- EVE within 160 m of a zone's spot: the zone asks the native part to load ahead its boss's blueprint class and the
  warp it arrives under (`raid warm`, `B.CLASS` and `B.WARP` in `zones/bodies.lua`) with SB's async loader. The native
  part holds the classes of one boss at a time. They are let go once EVE is farther than 160 m from every spot or a
  Coop session or Online begins.
- EVE within 90 m of a zone's spot: the zone asks the native part for its boss (`raid spawn`, as a raid does). The
  native part sets the boss's draw distance to 120 m. SB draws an actor with no EventSpawn row up to 50 m only, so the
  boss is out of sight until then. SB's large monster warp (`Despawn/M_Common_WarpLarge`) plays at its place first and
  the draw distance follows 0.15 s later. If the warp is not in memory or does not start, it follows at once. A spawn
  refused because EVE stands in another of SB's zones is asked again after 2 s. The spawn waits until the load
  answers. EVE within 60 m ends that wait.
- The boss comes from 22 bodies (`zones/bodies.lua`) at a raid tier (`zones/draw.lua`). In a known zone the tier is its
  max. In the others the max tier has 40 %, one below has 35 %. The lower tiers share 25 %. A body is likelier near its
  home tier. Scarlet has the same small weight at every tier. The draw is seeded by the save and the zone's kill count,
  so a zone keeps its boss until it is killed.
- The raid tier adds 2 to 10 to the MaxHP rate and 0.3 to 1.5 to the attack rate.
- SB's boss bar shows the boss's title at that tier in the game's language (`raid_bosses` in every `ui/text/` file).
  The SB names in a title stay in Latin letters.
- EVE farther than 100 m, or on another map: `raid drop`. The boss comes back whole at the next visit.
- A kill by EVE pays 5 x tier for the first kill of that zone on a day, else 2 x tier, under
  `raidz<zone>t<tier>@<day>#<unix>`. There is no entry price. The zone then rests 900 s. While SP's ledger refuses the
  pay (a Night Operation run or its shop), the kill waits and is paid once the ledger takes it. A pending pay survives
  a Lua reload or a game restart: its key waits in a pending file (see Files).
  The waiting kill's own ledger line is no kill of its day: the retry pays the amount the first try asked, with or
  without a difficulty tier.
- A dead boss's body goes after the time its row gives, 10 s at most. Tachy's goes after 1.8 s: her
  row gives 134.5 s and she has no death animation. She goes down with her own knockdown animation, which SB's show
  `Condition/Result_State_KnockDown_S_Bw_Boss` plays. 1.2 s later SB's large monster warp
  (`Despawn/M_Common_WarpLarge`) plays over her. 0.15 s after it her body is hidden. Both shows load ahead with her
  class. If she cannot go down, the warp plays at once. It also plays at once when the knockdown is not on her body
  0.1 s after it began or goes from it later. If the warp cannot play, her body is hidden at once. These times stand
  still in a pause and in photo mode. After a fault in these steps her body is hidden and a later one goes after 0.6 s.
  `raid boss <guid> dead` in the log has one line per step: `she goes down`, `warp over its body`, `hidden`, each with
  the reason when it was not played. `its fall does not play` comes when the knockdown is not on her body.
- A kill by anything else pays nothing. The zone waits 30 s before it asks again.
- Zones run in single play only. They wait in Online (Online pays from the server wallet), during sbo off, photo mode
  and a raid. A Coop session or Online that begins with a boss up ends it with no pay, as a map load does. sbo off
  despawns the boss. A fault of the native part despawns it too, except a fault in SB's own code during the raid job:
  that boss stays to the game.

`sbo-link.log` gets three lines per boss. `raid boss <guid> arrives` says that the warp plays, or why not.
`raid boss <guid> seen` has EVE's distance, the draw distance before and after, SB's default and the boss's height.
`raid boss <guid> ground` has its height 3 s later. A drop of more than 300 cm means the ground was not loaded at the
spot.

`raid warm: <n> of <n> in memory after <ms> ms` comes once per load. `raid gap <ms> ms` names each frame gap over 50 ms
in the 10 s after a spawn. It has the time since the spawn and since the boss's character was found, the boss's battle
mode and target and its distance from EVE.

### Map icons

`raid_icons()` gives the map icon data of the raid zones (Schizo, 17 December 2026: all 12 with their max tier, known
zones and god spots marked). One `{id, world, at, max, known, god}` per zone that has a spot, in an area that
world.areas' `area_open` says is open. In Online the Wasteland's six come once story mission 3 is done, the Great
Desert's six once mission 7 is. Off the Online save all 12 come. `max` is the zone's max with a difficulty tier: 6 for
a god spot, 5 for G6. `zones/icons.lua` holds it. Data only: nothing puts an icon on SB's map yet. That needs Ghidra
facts first.

## Bosses the story ends

Some of SB's bosses cannot die alone. An effect row holds their HP at a floor or at 1 HP. The row's end is the story's,
which a raid has not. The native part puts SB's own row on such a boss (`kPhases` and `phase_row` in
`native/src/world/raids/raid.h`), at most once a second per boss.

| Boss | Held at | What the native part puts on it | In game, tier 1 |
| --- | --- | --- | --- |
| Providence | 30 % | `MinimumHP_Dispel` | Killed |
| Raven | 60 % | `M_Raven_PhaseChange`, which starts her phase 2 | Killed |
| Scarlet | her floor, then 5 % in phase 2 | `M_Scarlet_PhaseChangeStart`, then `MinimumHP_Dispel` | Killed |
| Mann | his floor, then 1 HP | `M_Mann_PhaseChange`, then `Passive_Immortal_Dispel` | Killed |
| The two Royal Guards | 1 HP | `Passive_Immortal_Dispel` | Killed |
| Unidentified Naytiba | 40 % in phase 2 | `M_RavenBeast_Phase3`, before its own phase change moves EVE to the story arena | Killed |

- SB puts a boss's first floor on at its spawn, as a percentage of the MaxHP it has then. The native part puts the same
  row on once more after the raid's raise, so the percentage is one of the raised MaxHP.
- The Elder Naytiba's phase change flies it to a place of its story arena, 824 m away on the Wasteland. A boss more than
  150 m from its spot for 5 s is put back (`zones/home.lua`). The Elder was killed in game after three such returns.
- The Unidentified Naytiba flies to its story arena once in each of its phases 2 and 3. It fires three orbs at that place
  and takes no damage until they end. `zones/home.lua` puts it back at its spot, where no orb lands. The native part then
  puts `M_RavenBeast_FlyRoutine1_Dispel` on it, SB's row for three orbs shot down (`Orbs` in `raid.h`). It falls, is
  stunned and takes damage again. The log says `away from its orbs`. Seen in game in phase 2, not in phase 3.
- Each of the 22 raid bosses was killed in game between 12 and 14 December 2026, most of them at tier 1 with raised
  attack and no damage to EVE.
- Providence's area explosion kills EVE within 100 m unless she shoots its orbs down first. That is SB's own attack.
- `sbo-link.log` has a line for each row: `raid boss <guid> held at its floor: effect <row> put`, `held at 1 HP` or
  `floor after the raise`. `refused` comes in place of `put` when SB does not take it. `UE4SS.log` has
  `raid zone: the boss strayed <n> m` for a return.

## Difficulty

Every coop save has a [difficulty tier](../story/escalation.md), Dawn (1) from its first moment. The zones read the
player's tier (`M.escalation.tier()`). Only without one (its file cannot be read, `story.escalation` is off) do they run
as described above. The gap rule and the god spot W6 worked in a game test alone on 14 December 2026 (8dcb960df), with a
save whose story was finished. The god spot's enrage after 900 s was not waited for.

On a fresh save the player is on Dawn. Every raid boss above raid tier 1 brings the gap rule below: tier 2 one step, the
higher ones two or more. The god spots come at tier 6. A kill pays as a tier 1 kill, 100 Beta Seeds a day at most. This
is the design's rule: raid bosses above the player's tier are not meant to be beaten for pay yet.

**The gap rule.** A boss above the player's tier puts effect rows on EVE (`zones/gap.lua`). A notice says it when the boss
is up.

| Gap | EVE takes | EVE's melee and ranged attack rate |
| --- | --- | --- |
| 1 | x1.5 | -0.25 |
| 2 or more | x6 | -0.5 |

The rows are SBO's own in EffectTable (IDs 9103001 to 9103006, the native part's `raidgap` batch). Each lasts 4 s and
gives its stat back at its end. The zone puts them on again every 2 s while the boss is up. It does not in photo mode or
a pause. The rows then end by themselves. `zones/gap_rows.lua` asks for the batch at the title on the coop save files.
It needs no raid line of SP, as the zones do not. It asks once the class tools' rows are in, or after 5 s at the title:
the request queue holds 8 lines and the other title batches fill it. It reads the rows back. A row that reads back other
than written turns the rule off for that game run. No row goes on EVE before that. The log says once why not. Each stat
has its own flag, since the game ends a running effect when another one with the same flag starts. The rule also covers
`sbo raid try`. Whether it applies is fixed when the boss is asked: a boss that came while the tier could not be read
keeps its fight once it reads.

The rows act on EVE's own stats. So x1.5 and x6 apply to every loss of HP while the boss is up: other enemies, falls,
hazards and her own items that cost HP. Her shield takes no more than before.

**The tier and the pay.** No raid kill raises the tier. Only the story missions do
([Difficulty](../story/escalation.md)). A kill pays by the lower of the boss's tier and the player's tier at the kill. When
the player's tier cannot be read at the kill, the tier at the spawn counts. A kill whose pay is refused waits and is tried
again. It belongs to its save: it goes on only while that save is loaded. It is kept in memory, so a restart of the game
loses it.

| Boss | Pay |
| --- | --- |
| At or above the player's tier | 5 x pay tier for the zone's first kill of the day, else 2 x |
| One tier below | 50 % of it |
| Two or more below | 20 % of it |

All zones together pay 100 x the player's tier a day at most. The last kill pays what is left. A later kill pays 0: its
key is still written, the zone rests and a notice says why. The day's sum comes from the `raidz` keys of SP's ledger. It
counts every kill of that day, also those paid with no cap by a version before every save had a tier. The first kills
after an update can then pay 0 until the next day.

**God spots.** Each map has one: W6 in the Wasteland and G3 in the Great Desert (`god=true` in `zones/list.lua`). Its boss
always comes at raid tier 6. G6 rolls tier 5 at most, so no other zone has a tier 6 boss. The gap rule does not apply
there. The boss has its own values (`F.GOD` in `zones/flow.lua`):

- Its MaxHP rate is 21 in place of 10. That is x22 in place of x11, as if it took half the damage.
- It appears 2.6 m behind EVE every 5 to 8 s (`zones/blink.lua`).
- 900 s after it is up it is enraged: EVE gets the rows of a gap of two until the fight ends. A notice comes 60 s before
  and at the time. Photo mode and a pause stop the clock.

**The fight's log lines.** The native part writes two lines per raid boss to `sbo-link.log`, for tuning the numbers above.
The first comes when the boss is up with its raised stats. The last comes when it is killed or gone, with the seconds
between the two. Both have the boss's MaxHP, its attack (stat 26) and EVE's MaxHP. The seconds include photo mode and
pauses.

## Grade points

Grade points are the raid currency (`grades.lua`). Each raid kill pays them on top of its Beta Seeds: a raid zone kill
and an arena raid won in SP. Nothing else pays them. They have no cap. Seeds never buy them and they never turn into
seeds. Not tested in game.

A kill pays `rank x raid tier`:

| Boss | Rank |
| --- | --- |
| Home tier 1 or 2 in `zones/bodies.lua` | 1 |
| Home tier 3 or 4 | 2 |
| Home tier 5 or 6. Scarlet (no home tier) | 3 |
| Any boss on a god spot | 4 |

- SP's arena draws its raid boss and its result does not name it. So an arena raid counts its tier as the home tier:
  tiers 1 and 2 are rank 1, 3 and 4 rank 2, 5 and 6 rank 3.
- A later kill of the same zone on the same day pays a third. For an arena raid that is a later win of the same tier
  on that day. The day is the one of the kill's ledger key.
- With [Escalation](../story/escalation.md) open, a boss one tier below the player's tier pays half, two or more below
  a fifth. A boss above the player's tier pays its full rank x tier.
- A kill pays 1 at least.
- A kill by anything but EVE, a lost arena fight and the test boss of `sbo raid try` pay nothing.

The points are paid where the seeds are: alone on a coop save. A Coop session refuses raids and ends a zone boss with no
pay. Online has no grade points: `have()` answers `grade points are off in Online`. The kill notice says them after the
seeds, as `+<n> grade points, <total> in all.` (`graded` in every `ui/text/` file). The notice of a kill whose day's
seeds were earned says them too. The Raid bosses page shows the points in a row under the seeds' heading. Select on it
says what pays them.

**The wallet.** Each coop save has its own file, `sbo-raid-grades-<steamid>-<index>.txt` in `Mods\StellarBladeOnline`.
Its first line is `v1 grades`. Then one line a step: `paid <ledger key> <n>` for a kill, `spent <key> <n>` for a spend.
The points are the paid sum less the spent sum. A [replay save](../story/replay.md) uses the file of the save it was
made from, as its class does. A replay save whose source is not known has no grade points.

- Each write is the whole file through a `.tmp` and a rename. While the file is missing its `.tmp` is read, as after a
  rename that failed.
- A kill is paid under its key in SP's ledger (`raidz<zone>t<tier>@<day>#<unix>` or `raid<tier>@<day>#<kill id>`). A
  key in the file is never paid again.
- The points are paid before the seeds. A kill whose seeds wait (SP's ledger refuses) has its points already and the
  retry finds them paid. A write that fails, or a file that cannot be read, holds the seeds too: the kill waits and is
  tried again.
- A damaged file (another head line, a line that does not parse, a key twice, more spent than paid) is never written
  over. It gives no points and no spend. Its kills pay their seeds only and the log says so. It is read again at each
  ask, so a mended file counts at once.
- An arena kill whose pay waits is in the pending file and survives a Lua reload. A zone kill whose pay waits keeps
  its key in `sbo-raidz-<steamid>-<index>.txt` and survives a Lua reload or a restart. Its points are paid already.

**For other modules.** The export `raid_grades` has two calls:

| Call | Answer |
| --- | --- |
| `have()` | The points of the save loaded, or nil and why (no coop save, Online, the slot not read yet, a damaged file) |
| `spend(key, amount)` | True the first time for that key. False and why: too few points, `already spent` for a key spent before, a bad key or amount (a key has no space and at most 120 bytes, the amount is a whole number of 1 or more), or a `have()` refusal |

While `world.raids` is off its stub answers nil. A module that buys with points lists `world.raids` in `uses`.
[Classes](../fight/classes.md#variants) spend them on skill variants, under the keys `class-variant-<skill>`.

## Sword glow

A raid boss kill unlocks a reward nothing else gives: a glow on EVE's sword in the colour of the boss's raid tier. It is
looks only. It changes no stat and costs no Beta Seeds. The module's `glow/` folder holds it. Picking a colour and the
glow on the sword worked in a game test on 14 December 2026. The unlock notice and a Lua reload were not tried.

| Tier | 1 | 2 | 3 | 4 | 5 | 6 (the god tier) |
| --- | --- | --- | --- | --- | --- | --- |
| Colour | Green | Blue | Red | Purple | Gold | Orange |

**Unlocking.** A kill of tier N unlocks glow N on that coop save, in SP's arena or in a raid zone. Lower tiers stay
locked until a boss of their own tier falls. The lock is read from SP's ledger, the one record of the kills. These count
too: a kill above the player's tier (at the boss's tier), a kill that paid 0 because the day's seeds were earned and a
kill from before the glow existed. A kill by anything but EVE and the test boss of `sbo raid try` do not count. A zone
kill whose pay still waits when the game closes is lost with its seeds, so it unlocks nothing. The first kill of a tier
shows a notice that names the tier and the page.

**Choosing.** The rows are at the end of the Raid bosses page, outside a raid: Off, then one row per tier. Select picks at
once. A locked row says which kill unlocks it. The default is Off. The pick is kept per Steam account and save slot in
`sbo-raid-glow-<steamid>-<index>.txt` in `Mods\StellarBladeOnline` (`v1 glow=<0-6>`), written through a `.tmp` and a
rename. A missing or bad file reads as Off. The player's save is never touched. Delete the file while the game is
closed to go back to Off. Without SP's raid lines the page is on the Modes tab once a colour is unlocked or picked.

**On the sword.** `glow/sword.lua` finds the sword through `WeaponComponent` of EVE's Blueprint, with no scan. It looks
every 250 ms while a colour is picked and makes no engine call while the pick is Off. It writes two slots a pass.

- Blood Edge glows on the strips of its glow mask, not on the whole blade. They are the parts SB heats after a perfect
  parry. Its material takes `Emissive_Color` and `Emissive_Intensity`, which are black and 0 by default.
- A closet weapon with a glow of its own takes the raid colour at its own brightness: its `EmissiveColor` is written only
  where its `EmissivePower` is above 0. The raid glow wins while a colour is picked, because the player picked it. Off
  gives the weapon its own glow back. A closet weapon whose material has none of these parameters does not glow.
- A weapon picked in the closet, an equipment change or a map load gives the sword another mesh or new material instances.
  The next pass writes the glow again.
- The values from before come back when the pick is Off, on `sbo off`, when the save is left, in Online and after a fault.
  After a fault the glow stays away until the sword or the pick changes. `UE4SS.log` says why once.
- After a Lua reload with the glow on, Blood Edge and the slots a closet weapon has past the third come back at once. A
  closet weapon's own glow colour in one of the first three slots comes back only once the game sets the sword again (an
  equipment change or a map load).

The glow works on a coop save only, alone or in a Coop session. Online has no rows and no glow. In a Coop session each
player sees the glow of their own sword only: the ghost's capture leaves these values out
(`raid_glow.names`, read by `online.partner`). The sword in the game's equipment menu is another model and has no glow.

## Files

The money goes through SP's ledger for this save (see [Survival Protocol](../online/modes/sp.md)) under the keys
`raidwarp<tier>#<unix>`, `raidback<tier>#<unix>` and `raid<tier>@<day>#<kill id>`. The pending file
`sbo-raid-<steamid>-<index>.txt` in `Mods\StellarBladeOnline` holds the step under way (`trip`, `kill` or `back`). It
is written through a `.tmp` and a rename. A Lua reload finishes that step with the same key, so it pays once.
The raid zones keep an unpaid kill's key the same way in `sbo-raidz-<steamid>-<index>.txt`.
The grade points are in `sbo-raid-grades-<steamid>-<index>.txt` (see [Grade points](#grade-points)).

## Commands and page

| Command | What it does |
| --- | --- |
| `sbo raid` / `sbo raid status` | The flow's state, the native raid line and each tier's state |
| `sbo raid list` | One line per SP raid: its tier, name, map and state |
| `sbo raid go <tier>` | Starts a raid of that tier, with no confirm |
| `sbo raid leave` | Ends an open-world raid, with no refund |
| `sbo raid spot` | EVE's map and place, for filling `spots.lua` and `zones/list.lua` |
| `sbo raid grades` | The save's grade points, kills paid and spends in one line, or why there are none |
| `sbo raid zones` | One line per raid zone: its map, max tier (`fixed` after it for a known zone, `god spot` for a god spot while the save has a difficulty tier), kills and state |
| `sbo raid try <boss> <tier>` | Test tool: that raid zone boss 10 m east of EVE, never paid. It loads the boss's class first, for 5 s at most. An unknown boss name lists the bosses. Coop save only, refused in Online |
| `sbo raid gap <0\|1\|2\|auto>` | Test tool: that gap's rows on EVE every 2 s in place of the gap rule and of a god spot's enrage, while a raid boss is up and for 30 s without one. 0 puts none on her. `auto` ends it. The save needs no difficulty tier. Coop save only, refused in Online and in a Coop session |
| `sbo raid try off` | Drops the test boss. A zone kill that waits for its pay stays: `try` and `try off` refuse until it is paid |

The Raid bosses page on the SBO menu's Modes tab shows the grade points, then lists one row per raid. Select asks, a
second Select within 3 s starts it. During a raid the page starts with Leave the raid and Online. Online switches to
the SBO menu's Online tab.
The [sword glow](#sword-glow) rows come last.

## Tests

`tests/lua/world/raids/`: `rules_test`, `clock_test` (the keys, the respawn, the first kill of a day), `raid_test`
(the flow, the refunds, a reload, an arena win's grade points), `grades_test` (the ranks, the pay table, the wallet's
file, a kill paid once, a spend once, a damaged file kept, a failed write or read tried again), `kiosk_test`,
`spots_test`, `commands_test`, `ui/page_test`, `wiring_test` and `off_test`. `zones/zones_test` checks the bodies,
zones, draw odds and pay. `zones/flow_test` checks the zone flow without a difficulty tier and with one. It also checks
a zone kill's grade points, its pay rule and a reload with an unpaid kill. `zones/gap_test` checks the gap rule's rows
and `zones/blink_test` the god spot's blink.
`zones/icons_test` checks the map icon data.
`online/trip_test` checks the Online save's raid from the page to home and `ui/online_page_test` its rows.
`glow/glow_test` checks the sword glow's unlocks, pick and notice. `glow/sword_test` checks what is written to the sword,
given back and left alone.
`zones/gap_rows_test` compares the Lua list of those rows with the native one and checks the ask at the title.
`tests/native/world/raids/raid_test.cpp` checks the native raid states and `gap_rows_test.cpp` the native rows.
