# World tiers

World tiers raise the open world's enemies by Survival Protocol's (SP's) world tier lines and pay their kills in Beta
Seeds. The module is `fight.tiers`. SP is a separate mod: SBO reads its `sbo-catalogue.txt` at run time and holds no
SP file. Without SP's SBO mode the module opens no file of its own, shows no row and sends the native part
`tiers off` only. There are two exceptions. A guest of a Coop session runs the host's group with no journal of her
own. A mission of the Online save is raised by SBO's own copy of the lines (`raises.lua`).

Its lines go to `UE4SS.log` as `[SBO][WT]`. It has not been tested in game. The native job that raises the
enemies and watches their deaths is `native/src/fight/tiers/tiers_game.inc`. It runs on SB's logic thread as the
shared enemies' job does, behind its own latch: the first fault ends world tiers until the game restarts. Its rules
are in `native/src/fight/tiers/tiers.h`, which makes no game call.

## When it is on

World tiers are on by default on every coop save, solo and in a Coop session. `sbo tiers off` turns them off for this
save. The save's [difficulty tier](#the-difficulty-tier) still applies then. In a Coop session the host decides for
every player: his game sends its state on the mode word `tiers` while a guest is linked, at each change and every 5 s.
The line is `off`, or `on <seed>` then `;<n> <hp> <atk> <e1> <e2> <e3>` per line his game runs. While his save has a
difficulty tier the line also has [it](#the-difficulty-tier). A guest's game runs his group in place of her save's
setting and her SP lines, so the same enemy gets the same tier and the same raise on every PC. It waits off until his
line comes and refuses that word from any other member. They stay off while:

- on a coop save, SP is not installed or has no world tier lines (on the host, or solo: a guest runs the host's lines);
- Night Operation's run is on, its shop screen is open or an SP trip is on;
- a race is armed;
- EVE is on neither a coop save nor in a memory mission of the [Online save](#the-online-save);
- on a guest, the host's line says off or has not come yet.

The native part also holds new rolls by itself outside a Public zone (SB's zone row type is not `Zone_Public`), in a
theater scene, in photo mode, in a net mode other than 0 and during a map load. It skips an actor SB keeps inactive
(FSBActor +0x26a8 is 0), such as a story boss parked before its zone event. That actor rolls once SB wakes it. A
parked boss does not hold back the Monsters near it. Under one group each actor rolls once per life:
one still in the map after a warp, a camp rest or a respawn keeps its tier and is never raised twice. The first census
in play after a load forgets the actors it did not find. A kept one among them leaves with no pay.

## The difficulty tier

A coop save has a difficulty tier, 1 Dawn to 6 Extinction. [Its page](../story/escalation.md) says how it rises. This
module reads it from `M.escalation.tier()`. The chance to roll a tier and the odds follow it: see [The roll](#the-roll).
From Dusk (2) on it also raises the enemies that roll nothing and the bosses:

| Enemy | On Dawn | On a later tier, here Eclipse (3) |
| --- | --- | --- |
| Rolls no tier | The game's own stats | The line of tier 3 |
| Rolls 1 or 2 | The line of the tier it rolled | Its own tier, with the line of tier 3 |
| Rolls 3 to 6 | The line of the tier it rolled | Its own tier, with that tier's line |
| A boss | The game's own stats | The boss line of tier 3, HP and attack, whatever tier SP has opened (see [Story bosses](#story-bosses)) |
| A scripted spawn, an add near a live boss, a summon | Nothing | Nothing |

An enemy that rolls a tier keeps that tier's colour, speed, size, trait and pay at every difficulty tier. Its HP and
attack are those of the higher line of the two. The player count multiplies every row of the table, the first and the
last too: see [enemy scaling](scaling.md).

A raise by the difficulty tier alone is plain. It has SP's HP and attack of that tier and nothing more: no colour, no
speed, no size, no trait, no Beta Seeds. It is in none of the status line's lists (`tk=`, `tw=`, `tc=`, `td=`, `tb=`)
and not in `tiered=`. `raised=` counts it. Every boss raise is plain while the save has a difficulty tier.

The difficulty tier also applies with `sbo tiers off`. Then no enemy rolls: on Dawn nothing is raised, from Dusk on
every enemy has the plain raise. The rest of the list above still turns it off: no SP, a race, Night Operation, an SP
trip. The holds of the native part count too.

Lua sends `tiers base <n>` in the group after the seed, or `tiers base <n> only` while the save's world tiers are off.
Dawn is sent too, as `tiers base 1`. Without a difficulty tier it sends neither. Another tier is a new group: the raises
move in place (see [The roll](#the-roll)). `M.tiers.base()` gives the tier of the group that runs, 1 on Dawn and 0 with
no group. `story.escalation` counts a mission only while it is at or above the save's tier.

In a Coop session the host's tier counts for every player. His line then starts with `on <seed> base <n>` or `on <seed>
base <n> only`. A line without it means no difficulty tier. A guest on an older SBO does not read a line with a base.
Her game keeps the last line it read, or stays off. From this version on a guest's `UE4SS.log` says once that the host's
line does not read. Both games need the same version: one from before the odds followed the tier rolls other tiers.

From Dusk on a memory mission of the Online save also has more enemies: see [enemy density](density.md). Those extras have no spawn row.
This module gives them the line of the difficulty tier, as every plain enemy. They never roll a tier, so they pay no
Beta Seeds.

It has not been tested in game.

## The Online save

On the Online save the tiers run while a memory mission is in play. They use the tier picked at Adam for that run, not
the character's highest tier. A member who joined the host's mission gets the tier of his run and follows his line. The
seed is the run's, so a run keeps its coloured enemies after a restart of the game. The rules are those of a coop save:
the raises, the rolled tiers with their colours, the story bosses, the remixes. The rolls are always on. `sbo tiers on`,
`off`, `pay`, `bosshp` and `remix` and the World tiers page belong to a coop save.

A member who leaves the host's session, or whose host's run ends without her credit, still stands in his mission. The
tiers are off for her there, also with an open run of her own. They come back when she resumes it, starts or joins a
mission or presses Play.

The HP and attack of a tier come from `fight/tiers/raises.lua` there, the same numbers as SP's world lines. So a missing
or older `sbo-catalogue.txt` never leaves the enemies plain. After a fault of the native part they stay plain until the
game restarts. Adam then refuses Start, Resume and Join above Dawn and asks for a restart, because a mission counts for
the tier it was started at.

The kills pay no Beta Seeds: the SBO server decides the pay in Online. No journal is opened. A coop save opened later in
the same game run skips the kills made in Online. With no open run the tiers are off. SBO Xion is not a public zone, so
no enemy is raised there with a run open.
[Enemy density](density.md) runs in a mission by the same tier.

## The roll

Each eligible normal enemy (a Monster whose spawn row has no story event, spawned more than 50 m from a live boss's
spawn place) rolls once per life. The chance and the odds rise with the [difficulty tier](#the-difficulty-tier), at any
player count. The odds are in percent of the enemies that roll a tier:

| Difficulty tier | Chance | 1 Swarmer | 2 Rusher | 3 Brute | 4 Splitter | 5 Juggernaut | 6 Revenant |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 Dawn | 10 % | 70 | 20 | 7 | 2 | 0.8 | 0.2 |
| 2 Dusk | 15 % | 50 | 27 | 13 | 6.5 | 2.5 | 1 |
| 3 Eclipse | 20 % | 35 | 27 | 20 | 11 | 5 | 2 |
| 4 Abyss | 25 % | 23 | 24 | 23 | 17 | 9 | 4 |
| 5 Void | 30 % | 15 | 19 | 22 | 21 | 15 | 8 |
| 6 Extinction | 40 % | 8 | 13 | 19 | 23 | 22 | 15 |
| None known | 25 % | 40 | 25 | 15 | 10 | 6 | 4 |

- Under one seed a spawn never gets a lower tier at a higher difficulty tier.
- A tier SP sends no line for (an older SP sends tiers 1 to 3 only) comes out at the highest tier below it that has one.
- A story boss comes out at the difficulty tier from Dusk on and gets no raise on Dawn. With no difficulty tier it comes
  out at the highest SP tier open (1 to 6).

A spawn row with any EventOnDead, EventOnBattle, EventFirstTimeOnBattle or ConditionsTrigger entry is scripted: a
quest, a gate or an area change hangs on that enemy, so it never rolls. In the game's 1.5.0 EventSpawnTable that is 28
of the 382 Monster rows of the Wasteland (`Zone_WLA_*`), none of the 82 of `Zone_WLAN_10` and 33 of the 670 of the
Great Desert (`Zone_WLB_*`). A live active boss holds back the Monsters spawned within 50 m of its spawn place: its
fight's adds. Before, it held back its whole spawn zone. The open world's zones span whole areas (`Zone_WLA_10` alone
holds 209 Monster rows), so one living open-world boss left most of the Wasteland plain.

The status line's `elig=` counts the seen actors that were eligible when first seen. `seen=` counts every logic actor,
NPCs and bosses too. `tiered=` counts the eligible ones that got a tier, over the same actors as `elig=`, so
`tiered/elig` is the rate: about the chance of the table. `raised=` is not: it counts every raise since the game
started: bosses too, an actor that left the map too and a pooled body raised again when it comes back alive. Over the
436 Wasteland Monster rows that can roll (464 less the 28 scripted ones), one seed's rate has a spread of 1.4 points on
Dawn to 2.3 on Extinction (one standard deviation). `sbo tiers` shows all four.

A tier enemy gets its tier's raise on top of [enemy scaling](scaling.md)'s player-count raise. Each rate grows by
(1 + its rate now) x the tier's rate, so the two multiply whichever comes first.

| Tier (SP's name) | HP | Attack | Colour | Beta Seeds |
| --- | --- | --- | --- | --- |
| 1 Just Warming Up | +50 % | +20 % | green | 1 |
| 2 Bring It On | +100 % | +35 % | blue | 1 |
| 3 Blade Dancer | +150 % | +50 % | red | 2 |
| 4 Don't Blink | +200 % | +65 % | purple | 3 |
| 5 Nightmare Descent | +300 % | +80 % | gold | 5 |
| 6 Omega | +400 % | +100 % | orange | 10 |

On a coop save the HP and attack come from SP's world lines (`online/modes/sp/legacy/spmenu.lua` writes them in `sbo-catalogue.txt`).
SP's boss lines go on by the same steps: +25 % HP and +10 % attack a tier, so boss tier 6 is +150 % HP and +60 %
attack. A boss gets the HP of its line from Dusk on only, with the rules of [Story bosses](#story-bosses). With no
difficulty tier (base 0) a boss gets its line's attack raise only.

Every roll is drawn from the seed Lua sends (`tiers seed <n>`), the spawn row id and the spawn index only. Nothing a
game counts by itself goes in. Solo the seed comes from the native part's run (the time the game started), so the
rolls change at each game launch. The host keeps that seed in a Coop session and sends it to every guest with his
lines. A spawn keeps its tier for as long as the group stays.

Whether an enemy may roll is not in the seed. A Monster spawned within 50 m of a live active boss's spawn place does not
roll. Both places are spawn places: the place SB spawned the actor at (logic actor +0x624), its spawn point's place for
a spawn row. Every game reads the same spawn place for one spawn key, unless SB gave that spawn another spawn point or a
place of its own. A boss SB summons gets the place its summon picks, an actor's place among them, which each game reads
for itself. Where the boss and the adds walked on each game changes nothing. Each game takes that add as seen at its
first census. Under one group it does not roll again while it lives, even after the boss dies. A game that first sees
the add after the boss died rolls it by the seed. So a guest who joins after a boss fight can raise an add that the
host's game left plain. Each save also has its own story state: a boss may be dead on one PC and alive on another. Every
game gives an add the same tier only when the boss was alive and active on each game at its first census, or on none.

A new group rolls every enemy again. A new seed, new lines and another difficulty tier each count as a new group. `near`
alone does not. The next census moves the raise of each enemy raised under the group before in place, through SB's
ApplyStat as the raise made it. Each rate goes from what it holds straight to its value before the raise times the new
line's factor. An enemy that rolls no tier gets back the rates it had before the raise. The same tier at the same line
changes nothing. HP gets the MaxHP gained only, so a hurt enemy keeps the HP it lost. A lower MaxHP holds HP at most it:
the job never writes HP down, because a drop of HP runs SB's on-hit effects. A raise that [enemy scaling](scaling.md)
made after the tier raise stays: only the tier's factor comes out. An enemy in pending death keeps its raise, so its
kill pays at its tier. Away from a live boss an enemy's tier and raise then come from the group and its spawn key alone,
whatever each game rolled or raised before. A guest's enemies raised under her own seed and lines before she joined get
the host's tier once his line comes. They get hers again when she leaves. A line's effects would stay on an enemy (SBO
has no removal call for them yet). SP's lines carry none. A game keeps every raised enemy still in its map, with no cap:
a cap would fill by each game's own history and leave a spawn plain on one game while another raises it.

`tiers off` stops the job. No enemy rolls and the kill watch stops. Every raise stays, so the same group sent again
after it changes nothing. The Night Operation shop screen, a race or an SP trip turns the tiers off for a while, on
the host for every guest too. A hurt enemy comes out of it with the HP and MaxHP it had. During an off, an enemy
raised before it stays raised on each game that raised it. A game that first sees that spawn during the off leaves it
plain until the tiers are on again. On a guest, a race, Night Operation or an SP trip on her game turns only her game
off.

`sbo tiers force` is refused in a Coop session: the other games would roll that spawn by the seed. A force asked
before the session and not used yet is dropped: while the game is the host or a guest of a Coop session, its group
carries `tiers force 0` after the seed.

Lua sends the native part its lines one a pass: `tiers seed <n>`, which starts a group, `tiers base <n>` while the save
has a difficulty tier, one `tiers set <n> <hp> <atk> <e1> <e2> <e3>` per SP line (1 to 6 for the tier enemies, 7 to 12
for the boss lines up to SP's highest open tier or up to the difficulty tier), then `tiers on`, which hands the whole
group to the job. A group sent again while on (a new seed, a tier SP opened) leaves no time off: the job keeps the last
group until the new one is whole. `tiers off` stops the job at once.

## Story bosses

From Dusk (2) on a story boss gets the HP and the attack of the boss line of the save's difficulty tier, on top of its
own actor. It keeps its own actor, script, scenes, phases and finish. Only the stats change: MaxHPRate (stat 4), the HP
it gains with it (stat 1) and the attack rate (stat 28). It gets no colour, speed, size, trait or pay, as any plain
raise. On Dawn it keeps the game's own stats.

- **When.** Once, at full HP, after SB woke the boss (FSBActor +0x26a8 not 0): a parked boss waits for its zone event.
  Each new actor gets its own raise, so Elder's second body gets one too.
- **Its floors.** A boss's phase floor (`MinimumHP_95p` to `MinimumHP_0.5p`, EffectTable 1001300 to 1001322) holds a
  percent of the MaxHP the boss had when the row started. SB can start it before the raise. So the native part puts the
  running floor row on again in the turn of the raise and at each later change of the boss's MaxHP, fight.scaling's
  raise among them. The row's Overlap Change ends the old one, which gives its floor back. The new one holds the same
  percent of the raised MaxHP. Without it a 60 % floor would sit at 24 % of a MaxHP raised by 150 %. A hard hit could
  then pass the phase line. Each percent trigger of SB (spawn-row conditions, phase stances, behaviour trees, effects
  that end at a percent) reads the live MaxHP, so it fires at the same percent. The 1 HP hold and the finish are
  absolute and stay as they are.
- **Never lowered while it lives.** A boss whose MaxHP was raised keeps its raise until it dies or leaves the map, also
  when a new group comes (another difficulty tier, `sbo tiers bosshp off`, the host's line in a Coop session). A lower
  MaxHP would hold its HP at its old floor, above every phase line. The fight could not go on. A boss raised with
  attack only still moves to the new line.
- **Left out.** The prologue zone `Zone_SD_10` (every spawn row with an EventSpawnId of 1710xxxxxx, the Beholder
  `SD_10_E_CharS_053` among them): the Beholder's trigger at 3600 HP is absolute and would fire late on a raised MaxHP.
  Bosses there get the attack raise only. A zone that is not Public (SB's zone row +0x25 is not `Zone_Public`) holds the
  whole census: no boss there gets a raise at all. Boss Challenge stages (zone type 5) are such zones. A summoned boss
  (EventSpawnId 0) and a raid boss get nothing from this module. The Royal Guards are Monsters with a story event and
  get no tier.
- **The limit.** A boss's MaxHPRate stays below 50: SB's row 5050003 ends there. A raise that would reach it is not
  made. The lines (0 to 10) and fight.scaling stay far below it.
- **Coop.** Both games raise their own copy of the boss with the host's line and put its floor on again themselves.
  The switch below is the host's for every player.

`sbo tiers bosshp off` sends the boss lines with no HP for this game launch: from then on a new boss gets its attack
raise only. `sbo tiers bosshp on` (the default at each game launch) turns it back on. `sbo tiers bosshp` says the
state. It has not been tested in game.

### Game test

Back up the SaveGames folder and the files `sbo-tiers-*.txt`, `sbo-escalation-*.txt` and `sbo-settings.txt` of
`Mods\StellarBladeOnline` first, with the game closed. Check the dates after a restore: Steam Cloud can bring a newer save
back. Go on to a step only when the step before passed. In every step die once and reload once.

0. No new code, Boss Challenge: a coop save with the boss challenges open, alone. `scaling_online` on and `sbo sp
   players 2` double the boss's MaxHP through fight.scaling. Fight Abaddon (60 %), Tachy (75 and 45 %), Raven (60 %).
   fight.scaling does not put the floor on again: expect the floor at about 30 % and not 60 %.
1. `sbo raid try <boss> <tier>` on a coop save: the raid's floor after its raise, as a known good case.
2. One story boss with this build on a save at Dusk or above: Abaddon in DED10 (`sbo replay eidos7 <0-3>`). Its MaxHP is
   its base times (1 + the line's HP), its HP equal to it. The floor is 60 % of the new MaxHP right after. At 60 % HP
   it stops, its phase follows within a few seconds, then 1 HP, the finish and its scene. The quest step completes.
3. The hard cases, each from a save kept just before the fight: Tachy (scene at 45 %), Raven (its scene plays only
   between 60 and 25 %), Elder (the second body gets its own raise and floor), Providence (two endings). Last: one fight
   in a Coop session with a guest.

A floor above the boss's MaxHP, a floor from the old MaxHP after the first turn, HP held at a floor for more than 15 s,
a doubled MaxHP after EVE's death or 1 HP with no finish prompt: stop the test, leave the game and restore the save.

## Colours

A raised enemy shows its tier by colour, as in SP: the table above. A boss of boss tier `n` gets tier `n`'s colour.

The native part finds each raised actor's character on the game thread every 250 ms. It uses SB's two lookups by
GUID and never runs them while a logic task runs. It lists the addresses in the status line as
`tc=<tier>.<boss>.<hex address>;...`. `fight/tiers/paint.lua` is a copy of SP's tint code. It finds those addresses
among the SBCharacter actors of EVE's world, at most one scan a second. It paints at most 4 actors a pass. Before the
first paint it saves each slot's material. A class with a body tint (8 classes, SP's list) gets its `Base Color Tint`
at `1 + (colour - 1) * 0.35` in each channel. Every class gets `EmissiveColor` set to the colour and
`EmissivePower` 8. A slot with no glow mask of its own has SB's placeholder texture `DefaultTexture_RGB` as its
`Emissive`, which shows the words "RED Channel" when it glows. Such a slot gets no glow and that `Base Color Tint`. On
a body with such a slot, each slot with a mask of its own gets that body tint beside its glow. A body whose slots all
lack a mask glows nowhere (`CH_M_NA_14`). It gets 5 times the colour as `Base Color Tint`. Schizo picked the first two
values in a comparison in the game (2026-12-22). A tint of 3 times the colour with `EmissivePower` 20 was too strong. SP's 1.8
times with 4 was too faint in daylight (Schizo, 2026-12-09).
SB turns each slot into a dynamic material instance on the first call.

## Speed and size

Each tier enemy also gets its SP tier's speed and size (Schizo, 2026-12-10). `fight/tiers/body.lua` is a copy of SP's
code. `paint.lua` applies them with the colour and gives them back with the look: off, a fault, sbo off and 8 s after
the enemy left the list (its death, no tier any more, a map change).

| Tier | SP name | Speed | Size |
|---|---|---|---|
| 1 | Swarmer | 1.30 | 0.80 |
| 2 | Rusher | 1.55 | 1.00 |
| 3 | Brute | 1.45 | 1.35 |
| 4 | Splitter | 1.65 | 1.15 |
| 5 | Juggernaut | 1.40 | 1.60 |
| 6 | Revenant | 1.60 | 1.20 |

- The speed goes through the enemy's own `CustomTimeDilation` up to 1.08 and the rest through its movement
  (`MaxWalkSpeed`, `MaxAcceleration`, the yaw of `RotationRate`). A faster animation would wait at SB's hit frames,
  which run on world time. Tier 6 takes its whole speed as dilation, as SP's erratic Revenant. No enemy runs past 1.6.
- Only the enemy's own dilation changes, never the world's and never below the value it had. Nothing slows.
- SB sets an enemy's dilation itself through its time scale command (`FSBChangeTimeScale::Execute`, 0x141b1e390).
  While SB slows the enemy, its tier leaves the dilation alone. A look given back resets the dilation only while the
  enemy still holds the tier's: a value SB set since stays. Once SB's slow ends, `paint.lua`'s look at the enemy sets
  the tier's speed again. It looks at 4 enemies a pass (250 ms), so with many of them this takes a second or more.
- An enemy that grows is lifted by its capsule's half height times the growth plus 5 cm, so its feet stay above the
  ground. It shrinks in place.
- A boss keeps its own speed and size. Its arena and its fight's triggers are SB's.
- A later tier on the same enemy starts from its saved values, not from the tier before.
- In a Coop session each game applies them to its own copy of the enemy. Both games give a spawn the same tier.

## Traits

`fight/tiers/traits.lua` is a copy of SP's tier abilities. Each trait has its own switch, `sbo tiers trait <name>
<on|off>`, held for this game launch. `sbo tiers trait` shows them. Dash, blink, stomp, quake and split are off in a
Coop session whatever their switch: each game would move or measure its own copy of the enemy against its own EVE, or
spawn bodies the other game does not have.

| Trait | Tier | What it does | Default | Coop session |
|---|---|---|---|---|
| `frenzy` | 1 Swarmer | When one falls, the other tier 1 enemies within 20 m run 35 % faster for 6 s (at most 1.6), at most once a second | on | on: each game speeds up its own copies |
| `dash` | 2 Rusher | Every 8-12 s, from 10-30 m out, it jumps up to 9 m toward EVE (never closer than 2.5 m). Not while it fights or runs a skill: then it tries again 2 s later | off until a game test | off: each game would move its copy toward its own EVE |
| `blink` | 6 Revenant | Every 5-8 s (the first after 3-7 s) it appears 2.6 m behind EVE, up to 70 cm to a side, facing her. Floor tentacles (`CH_M_NA_14_*`) stay put | off until a game test | off: each game would move its copy behind its own EVE |
| `stomp` | 3 Brute | Every 6-9 s with EVE within 7 m it stomps. EVE within 3.5 m loses 5 % of her HP | off until a game test | off: each game would measure its own copy |
| `quake` | 5 Juggernaut | Every 9-12 s with EVE within 12 m it starts a quake that lands 1.2 s later. EVE within 5 m of it then loses 10 % of her HP. An enemy that fell before it lands does nothing | off until a game test | off: each game would measure its own copy |
| `split` | 4 Splitter | One death in five bursts into two plain `DED_M_ClriketA_01` at the body, 1 m apart, facing EVE. They get no tier | off until a game test | off: the other game would not have the two bodies |

A frenzy and a split start only on a death the native part saw: its kill watch found the kept actor's life state at 3
(Dead), whoever killed it. The status line lists each such death with the character's address from the look before as
`td=<number>.<hex address>;...`, the newest 16. An enemy that leaves the list alive starts neither: SB pooled or
despawned it, or a new group took its tier. An enemy whose actor is gone left out of sight and starts neither. The
traits act only while the native part is on and the game is not paused. A hold (a cutscene, photo mode, a load, net
mode, a zone that is not Public), a pause, a status with no tiers line, off, a fault and sbo off stop them: every frenzy
ends, a quake under way does not land and every trait timer starts again.

The stomp and the quake hurt EVE through two rows of SBO's own: `SBOTier_Hurt05` and `SBOTier_Hurt10` in
EventActorEffectTable, copies of SP's `RL_HZ_E_Hurt05` and `RL_HZ_E_Hurt10`. Both copy SB's shipped row
`AYL_01_E_ActorEff_009` and name SB's effect rows `HPPercentRateDamage5` and `HPPercentRateDamage10`, so they need no
pak. The native part adds them as the `traits` rows batch (`native/src/fight/tiers/traits_rows.h`). `fight/tiers/hurt.lua`
asks for them at the title on the coop save files and reads them back, only while SP is installed: world tiers never
run without it. The read-back also covers the donor's target, eventor, conditions and caster, so an SB update that
changes the donor row turns both off. It then fires them through `CreateSBZoneEvent` of kind 2, the only zone event it
may fire. Without the rows the stomp and the quake log `not fired`. SP's warning effect, dust, camera shake and sound
are not ported.

The stomp's and the quake's distances are measured across. Both need the enemy in battle (SB's `IsBattle`, its battle
mode) and EVE's feet within 2 m of the enemy's feet, up or down. The feet are the bottoms of their capsules, so a big
enemy that stands higher on her floor still reaches her. An enemy that has not noticed her, or one on a floor or
walkway below or above her, does nothing. As in SP, an enemy that stayed within 1.5 m of one place for 10 s at its
looks is stuck and does nothing either. A quake checks EVE's feet again when it lands.

The split spawns SB's own `DED_M_ClriketA_01` (CharacterTable ID 15003001), SP's split character, through
`fight/tiers/split.lua`: one create request per body with cheat on and key 0, as `core/enemy.lua` does. The key
becomes the body's EventSpawnId. An enemy with EventSpawnId 0 has no spawn row and never rolls, as SB's own summons.
So the two bodies stay plain: no tier colour, stats, speed or size, no frenzy and no Beta Seeds. SP gave its split
bodies tier 1. SP's `RL_SPLIT_*` spawn rows are not needed: they spawned at SP's arena spawn point. SP's warning
effect and sound are not ported.

A raised actor whose character SB's lookup does not find gets no address in `tc=`. With `tc=-` the paint makes no
call and writes no line. The first colour of a class writes `world tiers: <class> coloured (tier <n>, <path>)`, the path `base tint and glow` or `glow`.
With placeholder slots the line ends with `, placeholder slots tinted: <count>`. A scan that
matches none of the listed addresses writes `paint: a scan of ... matched none`, once a minute at most.

- Held (map load, net mode, zone, theater, photo mode) and a status read with no tiers line: no engine call. Painted
  enemies keep their colour.
- Off, `sbo tiers off`, the host's off in a Coop session, a race, Night Operation and an SP trip: the saved materials
  go back at once. The stat raise stays (see [The roll](#the-roll)). The colour comes back once the tiers are on
  again.
- A fault and sbo off: the saved materials go back at once. The stat raise stays on those actors until they leave the
  map. The colour does not.
- A raised enemy that dies keeps its colour and size while its body lies there. The status line lists those bodies as
  `tb=<hex address>;...`. Its saved materials go back 8 s after the body is gone. One that despawns alive gets them
  back 8 s after it leaves the list. SB pools bodies,
  so a body that comes back plain must not look raised. A body whose actor is alive again under the
  same GUID leaves `tb=` as well. An actor that no longer exists is forgotten with no call.
- A slot 0 that is no longer the painted instance (SB set its own material) is painted again. A mesh at another
  address (streaming made it again) is painted again with its own materials saved. UE4SS gives a new object at each
  property read, so the mesh is compared by address. 4 enemies are checked a pass.
- An engine error is logged once per class. That actor stays unpainted until it leaves the list. A paint that fails
  before it saved the materials gives the actor no speed or size either: nothing would give them back.
- A pass slower than 8 ms is logged as `paint: slow pass`, at most once a minute.

A class with no `EmissiveColor` parameter keeps its look. That has not been checked in game.

## Remixes

From Dusk (difficulty tier 2) on, some enemies of the open world spawn as a stronger body of a later area. A
WLA_M_HedgeBoarB_01 in the Wasteland can come as a WLB_M_LurkerB_01 of the Great Desert, for example. The spawn row
stays the game's own: its place, patrol path, respawn and death events are SB's. Only the body changes. The remix
keeps its own CharacterTable stats (its MaxHP and attack): nothing is copied from the enemy it replaces. The
difficulty tier's raise and a rolled tier then apply to it as to any other enemy. On Dawn every enemy is the game's
own.

The native part is `native/src/fight/tiers/remix/`. `remix.h` holds the rules and the lists and makes no game call.
`remix_game.inc` turns SpawnRequest::Execute's call to NewActor (0x141c11e66) to its own function through the int3 pad
0x141c11821. It changes the character ID there and nothing else. The call is swapped in one 16-byte
compare-and-swap and swapped back after `sbo off`, a fault, world tiers off or the switch off. The function runs behind
its own latch: the first fault ends remixes until the game restarts.

A spawn can be a remix only when all of this holds:

- world tiers run a group, its remix switch is on and the map's tier is Dusk or higher;
- no net mode other than 0, no theater scene and no photo mode, also while EVE stands in a zone that is not Public;
- its character is on the list of originals: rank Normal1 to Normal3 Monsters of the class A body (55 cm capsule
  radius) of Eidos 7, Altess Levoire, the Wasteland, Matrix 11, the Great Desert, Abyss Levoire, Spire 4 and Eidos 9,
  with their night variants. Start-pose and story variants are not on it;
- its spawn row is a plain zone-entry spawn (SpawnType EnterZone) that starts active (bSpawnToActive);
- its row has no story event (EventOnDead, EventOnBattle, EventFirstTimeOnBattle, ConditionsTrigger), no event on
  spawning, no spawn effect, no spawn show, no tag and no AI group;
- its row is not one of the three that a zone event or a quest also names (DED30_E_CharS_015, DED30_E_CharS_017,
  ME_04_E_CharS_058);
- its row's zone is a Public zone;
- it is not within 50 m of a story boss's spawn point. A boss whose point SB has not registered is passed over. Until
  15 December such a boss of the spawn's own zone held back every spawn of that zone: Zone_WLA_10 made no remix.

Then the seed and the spawn key (EventSpawnId, SpawnIndex) decide, so every game of a Coop session picks the same body
for the same spawn, a respawn included:

| Difficulty tier | Dawn | Dusk | Eclipse | Abyss | Void | Extinction |
| --- | --- | --- | --- | --- | --- | --- |
| Spawns made as a remix | 0 % | 25 % | 35 % | 45 % | 55 % | 70 % |
| Guest bodies per area and rank | 0 | 2 | 2 | 3 | 3 | 4 |
| Guest bodies per area (all ranks) | 0 | 3 | 4 | 5 | 6 | 8 |
| Remixes one rank higher (elite) | 0 % | 0 % | 0 % | 10 % | 20 % | 30 % |

These numbers are our own choice (15 December: remixes must be seen from Dusk on and ramp up by tier). Every value
rises with the tier. The draws use their own salts, so they are not the tier roll. Size and speed stay with the tier
roll: a remix gets no size of its own.

The body comes from a later area with the same rank. An elite comes from the next rank (a Normal2 row gets a Normal3
body), never two ranks higher. A Normal3 row has no elite. The guest's blueprint family (the `CH_M_NA_<nn>` of its
class path) is never one that the original's area has: a SE_M_LumpWhite_01 for a WLA_M_LumpB_01 (both family 30) is
no remix. For one seed each area and rank has a fixed list of guest bodies, one per family, shuffled by the seed. The
first is stronger than the area's strongest original of that rank, so every original has a fit. A tier takes the
first bodies of that list, and the area's three ranks share the cap above. The rank with the most originals in the
area takes its bodies first. A higher tier only adds bodies. A spawn takes one of its slots that has more MaxHP than
the original. With none, it keeps SB's enemy. Guests are the class A bodies of each area in `remix.h`. The
DroidTurrets, the SunFlower and the Beholder are held back until a game test shows they walk.

For Zone_WLA_10 with the seed 486492558, Normal2 gets WLB_M_LurkerB_01 and UME_M_SkullSpear_01 at Dusk, and
UME_M_SkullSword_01 from Abyss on. Normal3 gets UME_M_SkullHammer_01, Normal1 WLB_M_LurkerA_01 from Eclipse on. The
Great Desert, Abyss Levoire, the night areas, Spire 4 and Eidos 9 have one guest or none left after these rules.

The map's tier and seed are fixed at each map load and at a new seed (a guest taking the host's group). A tier change
in the middle of a map waits for the next load, so a respawn gets the same body on every game. Lua sends
`tiers remix off` in the group while the switch is off. The host's line then has ` noremix` after the seed and base, so
a guest's game follows the host's switch.

A remix is made only from a body whose blueprint class is in memory. At the first fix of the tier after a load the
native part asks SB's streamable manager (RequestAsyncLoad, as raid bosses do) for every guest body of the areas and
ranks of the spawns recorded before it, also when none of them drew a remix. A spawn that draws a remix asks for all
bodies of its area and rank too. One load starts a frame. A spawn whose body is not in memory yet keeps SB's enemy:
nothing waits for a load. Once the class is found in memory the next spawns that pick it become remixes. So no body
loads in one frame when EVE comes near. The bodies asked stay under the map tier's cap of the table above. At the cap
a body the map does not want is let go before a new one is asked. At a map load the classes the last map did not ask
for are let go. A class that does not load is asked again only after the next map load.

`UE4SS.log` says each remix as `tiers remix: spawn <id>.<index>: <original> made as <remix>`, each class as `tiers
remix: <name> in memory after <n> ms`, a frame over 50 ms at a guest's first make as `tiers remix: frame of <n> ms at
the first <name>`, a body let go at the cap as `tiers remix: <name> let go for a body of this map`, the map's tier as `tiers remix: tier <n>, seed <n> until the next map load` and
a refusal or fault once. The status line adds `rx=<on|off|dawn|held|faulted|refused> rt=<the map's tier> rs=<remixes
made since the map load> rc=<spawns that kept their enemy while the body loaded> rr=<classes in memory>/<classes
asked>`. `sbo tiers` and `sbo tiers remix` read them.

Not known yet, to check in game: how a remix walks a patrol path made for the original, whether both games of a Coop
session have the class in memory at the same spawn (a spawn made before the class loaded keeps SB's enemy on that game
only, so the pair refuses it as `charId`), whether a remix near an SBO raid boss matters (raid bosses have no spawn
row) and whether the classes alone are enough to avoid a frame gap. It has not been tested in game.

## Pay

A kill pays once. The first kill of a spawn pays in full: the seeds of the table above, a boss `10 x n` for boss tier
`n`. Later kills of the same spawn pay under a cap of 50 seeds an hour. A spawn keeps its tier for the whole game launch
(the seed comes from the game launch, the host's in a Coop session), so a tier spawn comes back at the same tier at each
respawn until the game restarts. Solo, a tier enemy is her kill only when it dies with our EVE as its last player (she
hit it or it targeted her). A death by an ally, another enemy or a fall pays nothing. While the pair of a Coop session
is linked, Lua sends `tiers seed <n> near`: a tier enemy that dies within 50 m of her is her kill too, so each player
near the kill gets the full seeds in their own game. The enemies are already harder by the player count. The open kills
are paid every 30 s as one ledger line `pay wt-<n>` in SP's ledger for this save (see [Survival
Protocol](../online/modes/sp.md)). `sbo tiers pay` pays them now.

The journal is `sbo-tiers-<steamid>-<index>.txt` in `Mods\StellarBladeOnline`. It holds the setting, the kills not paid
yet, the first kills and the cap's lines of the last hour.

## Commands and page

| Command | What it does |
| --- | --- |
| `sbo tiers` / `sbo tiers status` | The state, this save's setting, the kills and the respawn seeds paid this hour. Then the nearest raised enemies (up to 4): tier, metres, clock hour from EVE's facing (12 ahead, 3 right) and height |
| `sbo tiers on` / `sbo tiers off` | This save's setting |
| `sbo tiers pay` | Pays the open kills now |
| `sbo tiers force <1-6\|boss>` | The next spawn that can roll gets that tier (a test word) |
| `sbo tiers remix` / `sbo tiers remix <on\|off>` | The [remixes](#remixes)' line, or their switch for this game launch. On by default. In a Coop session the host's switch counts |
| `sbo tiers trait` / `sbo tiers trait <name> <on\|off>` | The tier traits' switches, for this game launch |
| `sbo tiers bosshp` / `sbo tiers bosshp <on\|off>` | The story bosses' HP raise from Dusk on, for this game launch (on by default): see [Story bosses](#story-bosses) |

The World tiers page on the SBO menu's Modes tab shows the setting, the state and the open seeds. Select turns the
setting over, says why the tiers are off or held, or pays now. The reasons are in the menu's language
(`ui/text/`, `tiers.why_...`). One from Survival Protocol and a file error show in English, as in the log.

## Tests

`tests/lua/fight/tiers/`: `pay_test` (the journal, first kills, the cap, the batches), `tiers_test` (on and off, the
lines one a pass with no `tiers off` before a group, the seed of each game launch, `near` while the pair is linked, the
host's line in a Coop session and a guest's game running it, the difficulty tier with world tiers on and off, the remix
switch in the group and on the host's line, the remix line, the kill intake, the `tc=` list handed to paint, `bosshp
off` sending the boss lines with no HP, solo and in the host's line), `paint_test` (the colour per tier, 4 paints a pass, held, off, the 8 s restore,
the slot-0 repaint, a mesh made again), `commands_test`, `ui/page_test`, `wiring_test` and `off_test`.
`tests/native/fight/tiers/tiers_test.cpp` checks the native rules: the chance and the odds of each difficulty tier, no
lower tier at a higher one, the same tier on every game for one seed whatever each game rolled before, a new seed and
new lines moving each raise in place to the stats of a fresh raise, a hurt enemy keeping the HP it lost through an off
and new lines, a dying enemy keeping its tier for its pay, a guest with a solo history ending with the host's tiers and
stats, the float adds that land a rate on its target, no cap on the raised enemies, the staged group, a missing tier
line, the difficulty tier's plain raises, a rolled tier kept with the higher line, Dawn with no plain raise and no boss
raise, a boss's attack raise with no difficulty tier, the raise that multiplies with the player count, the boss
hold-back by spawn places, the 50 m kill while the pair is linked and none solo. The story bosses: the HP raise from
Dusk on only, not with bosshp off, not in the prologue zone, not at the MaxHPRate limit, a live raised boss that keeps
its raise under a new group and the floor put on again once after the raise and at each change of MaxHP.
`tests/native/fight/tiers/remix/remix_test.cpp` checks the remixes: each row rule on fake row blocks, none on Dawn,
the rate of each tier, the same body for one seed and spawn key, a higher tier never taking a remix away, the draw
apart from the tier roll, one body per area and rank from a later area, rank kept, a stronger body with another
appearance, the boss hold-back, the hold for a cutscene or photo mode in any zone, the patched block, the pad and
the patch state.
`tests/native/fight/tiers/beat_test.cpp` checks the job's arm, its beat, the stale and doubled runs and its latch.
