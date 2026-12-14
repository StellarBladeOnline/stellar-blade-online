# Classes

Module `fight.classes`. A player chooses one of 8 classes on each coop save. Each class has two or three tools. Holding
the grenade button opens their wheel in place of the game's grenade wheel. The choice, the 17 tools and `sbo class`
worked in a game test on 14 December 2026 (6b891ef76). The wheel, the grenade button on a keyboard and the rows for a
locked enemy worked in a second one that day (1d21fd7ae). The levels, the class tree and its nodes worked in a third one
that day (c1c0d3a33 and later). It used a test file with every class at level 30. No pad and no Coop session were tried.
All 17 class skills on the [Burst buttons](#the-burst-buttons) started in a fourth one that day (2bfe3b863), on a
keyboard alone. A button whose skill had just been changed with `sbo class burst` did nothing on the first press in 6 of
about 165 tries. It worked seconds later. The cause is not known. It took no Burst. 58 presses with no change all worked.
The game's Burst buttons on screen show no icon for a class skill where EVE has not bought her own skill of that button.

## What players see

The SBO menu's Modes tab has a row "Class" on a coop save, alone or in a Coop session. Its page lists the classes in
four pairs, then "No class". Each class shows its level. The chosen one says "Chosen" with it.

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

Under it the tab has a row "Class tree" once a class is chosen. Its page has the class's level and free points, its
XP, "Reset points" and its three branches with their four [nodes](#the-nodes).

- Left or right says what the node under the cursor does.
- Select says the same with the node's cost, or with why it cannot be taken. A second Select within 10 s takes it. A
  node's value is "Taken", its cost or the Escalation tier it still needs.
- Reset points gives every point of the class back at no cost, on a second Select within 3 s. It is refused in a fight
  and while a tool cools down.
- While the progress file cannot be read, the page has one row that says so. Select says why.

The player's own saves and Online have no class: the pages have no row there. `sbo class` then says why.

| Command | What it does |
|---|---|
| `sbo class`, `sbo class status` | logs the class of this save, each tool with its cooldown, `x2` while it holds two charges, the seconds until it is ready and the seconds it still runs, whether the tools' rows are in, what the held grenade button does, the four [Burst buttons](#the-burst-buttons) and the tier band. A button shows `own` for EVE's own skill, else the class skill with its Burst and its cooldown, and `locked while it cools down` after a use from the wheel or a button. The native part's `burst=` line follows |
| `sbo class pick <class\|none>` | chooses as the page does: `vitalist`, `overseer`, `exoguard`, `mechanist`, `descender`, `lancer`, `tachyon`, `splicer` |
| `sbo class tool <1-3>` | uses that tool of the class |
| `sbo class tree` | logs the class's level, its XP, its free points, the nodes taken in each branch and what the next one needs |
| `sbo class take <1-3>` | takes the next node of that branch, asked once |
| `sbo class reset` | gives the points of the class back, asked once |
| `sbo class wheel` | a test word: opens the class wheel with no button held |
| `sbo class ready` | a test word: every tool is ready again. The game's own cooldown of a Burst button runs on |
| `sbo class band <a\|b\|c\|auto>` | a test word: fixes the tier band until `auto` or a Lua reload |
| `sbo class burst <1-4> <skill\|auto>` | a test word: puts a skill of any class on that Burst button until `auto`, another class, another save or a Lua reload. The skills are those of [the table](#the-burst-buttons) |
| `sbo class burst fill` | a test word: gives 2,400 Burst once through the game's own effect row, which waits 3.5 s |

`ready`, `band` and `burst` are refused with a friend linked. Online refuses every use of `sbo class` but `status` ([Online
locks the settings](../players/settings.md#online-locks-the-settings)).

## The class wheel

Hold the grenade button to open the wheel. It is the player's own button of the game's key settings, on the pad or the
keyboard. A short tap throws the grenade as before. The wheel shows the class's name in its centre. Its first page,
Tools, has the tools of the class, each with "ready" or the seconds left. A tool that holds two charges has "x2" after
its name. The seconds move while it is open. The next page, Grenades, has the grenades EVE carries with their counts. The one chosen there is the one the next tap throws. The
game runs on, alone and in a Coop session.

| Input | Keyboard and mouse | Controller |
|---|---|---|
| Point | Move the mouse away from the centre | Right stick |
| Use the tool or select the grenade | Let go of the grenade button, or left click | Let go of the grenade button, or A |
| Change the page | Q (A on an AZERTY keyboard) or E; a right click is the next page | LB or RB |
| Close, nothing used | Esc | B |

Letting go of the grenade button with nothing pointed at closes the wheel and uses nothing. A tool that still cools
down, or that has no enemy near, says so and is not used. The wheel refuses to open where the tools are off (see
[A tool used](#a-tool-used)), while EVE is down and in a cutscene. It closes with nothing used when one of these
starts, when the game pauses and when its window loses the focus.

The grenade button opens the game's own wheel with no class and wherever the tools are off. It also does while SBO's UI
is off (`sbo ui off` or a fault) or its wheel did not load, until the mod reloads. The same holds when the button
cannot hold SBO's wheel: one of the wheel's own (Q, E, A, the left or right mouse button, LB, RB, A or B on the pad), a
pad trigger, or a key with Shift, Ctrl or Alt. `sbo class` then says so. When SBO's wheel could not open, the
screen says it and the button is the game's for 2 s.

## The Burst buttons

With a class chosen, the game's own four Burst skill buttons start skills of the class, on the keyboard and on the pad.
The game takes the Burst and holds the cooldown. EVE keeps her own skill on every other button. All four are her
own again within 250 ms with no class, after `sbo off` and wherever the tools are off (see [A tool
used](#a-tool-used)).

| Class | Button 1 | Button 2 | Button 3 |
|---|---|---|---|
| Vitalist | `heal_pulse` 500 Burst, 12 s | `vital_strike` 600, 8 s | her own |
| Overseer | `mending_field` 600, 15.5 s | `sentry` 500, 12.5 s | her own |
| Exoguard | `shield_boost` 500, 18 s | `brace` 400, 15 s | her own |
| Mechanist | `barrier` 500, 15 s | `beta_battery` 500, 20 s | her own |
| Descender | `shockwave` 500, 8 s | `ricochet` 500, 18 s | her own |
| Lancer | `scanner` 400, 15 s | `long_shot` 600, 10 s | her own |
| Tachyon | `counter_window` 300, 15 s | `surge` 600, 20 s | her own |
| Beta Splicer | `stasis` 500, 15 s | `shield_breaker` 500, 10 s | `slow_field` 600, 18 s |

Button 4 is always her own. Second wind is on the wheel only. A skill does what the tool of the same name does, with
the nodes the player took. The nodes' cooldowns, charges and seconds off another tool count on the wheel only. A
cooldown is never shorter than the effect runs plus 0.5 s, so a node that makes the effect longer can raise it. Vital
strike is new: one heavy blow of 600 % that heals 15 % of max HP when it hits.

- A button takes the Burst with no enemy near, as EVE's own Burst skills do. The wheel refuses there.
- Both ways share one clock. After a press the wheel says how long the tool cools down. After a press or a use from the
  wheel the button refuses and takes nothing until that cooldown ends and the effect is over.
- Where the story has not opened the Burst gauge yet, a class opens it. It stays open until the next load, also with no
  class.
- A use in a fight gives the XP of a tool used.

`burst/slots.lua` writes the live rows. In SkillCommandTable the button's row gets `SkillAlias` = `SBOClass_Burst<n>` or
`SBOClass_VitalStrike` and `SkillPriorityAlias` = None. The skill's own SkillTable row gets `CoolTime` and
`UseEnergyAmount` before. While the skill cools down on the shared clock the amount is 1,000,000, which the game
refuses. The game's own cooldown is not enough: it can lose track when EVE's stance starts anew, as after a guard. A look
every 2 s repairs the rows. A command row that another mod changed is left alone, with one log line.

`SBOClass_Burst1` to `4` are an animation with no blow. The effect comes from Lua. The native part
(`native/src/fight/classes/burst/burst.h`) reads the four cooldowns through SB's own `FUN_141a511d0` each frame while
Lua polls `sbo_tool_burst`. A start is a jump of a cooldown to nearly its whole `CoolTime`. `burst/watch.lua` then calls
`use.burst`, which puts the tool's row on EVE. If the skill cannot start by then, as when EVE went down in that moment,
the Burst is gone and one log line says why. The status file's line
`burst=<gauge>/<max> open=<0|1> cool=<a>,<b>,<c>,<d>` has the gauge and the four cooldowns in seconds, `-` for a command
that gives none. It is `burst=-` while nothing polls, `burst=fault` after a fault and `burst=off` after `sbo off`. After
a fault every button is EVE's own until the game restarts. The wheel works on.

While one button is the class's and that line says `open=0`, Lua puts SB's row `Eve_ModeOpen_Burst_Eff` (8000404) on
EVE, every 2 s at most and not while she is down or in a cutscene.

## How it works

| File | Job |
|---|---|
| `fight/classes/classes.lua` | the classes and their tools, data only: the EffectTable row of each tool, its cooldown, how long it runs, the range within which it needs an enemy |
| `fight/classes/choice.lua` | the class of one save: its file, its state, the choice and why it is refused |
| `fight/classes/ui/page.lua` | the class page |
| `fight/classes/ui/tree_page.lua` | the class tree page: its rows, the second Select, the words of a refusal |
| `fight/classes/ui/notes.lua` | what each node does, in one sentence of the player's language |
| `fight/classes/ui/wheel.lua` | the class wheel's pages on the kit's wheel (`ui/kit/wheel.lua`) and what a choice does |
| `fight/classes/commands.lua` | `sbo class` |
| `fight/classes/tools/cooldown.lua` | the seconds each tool owes and those its effect runs |
| `fight/classes/tools/use.lua` | a tool used: the checks, the tier band, the effect put on EVE, what the nodes add to it |
| `fight/classes/burst/skills.lua` | the skill of each Burst button by class, its Burst and its cooldown, the four command rows as shipped, data only |
| `fight/classes/burst/slots.lua` | the four Burst buttons pointed at the class's skills and put back |
| `fight/classes/burst/watch.lua` | the start of a skill on a Burst button, the closed gauge opened |
| `fight/classes/progress/progress.lua` | the XP and the nodes of one save: the curve, the caps, the file |
| `fight/classes/progress/xp.lua` | the XP read from the Beta Seeds ledger and from tools |
| `fight/classes/progress/nodes.lua` | the 96 nodes, data only |
| `fight/classes/progress/tree.lua` | what the nodes taken make of a tool, why a node cannot be taken |
| `fight/classes/rows/list.lua` | the tools' table rows as the native part writes them, for the read-back |
| `fight/classes/rows/rows.lua` | asks for the rows at the title and reads them back |
| `fight/classes/wheel/button.lua` | the grenade button: asks the native part for it, polls the hold each frame, reads the grenades and the locked enemy's distance |
| `fight/classes/wheel/keys.lua` | the player's buttons of the grenade action, read from the game's input settings |
| `fight/classes/wiring.lua` | the save's key, the two files, where the tools are off, what the tools read of other modules, the exports `classes`, `classes_page`, `class_tree_page` and `class_rows` |
| `native/src/fight/classes/classes_rows.h` | the rows: the `classes` batch |
| `native/src/fight/classes/wheel/hold.h` | the detour's bytes, the game's checks it repeats and the hold from the ask to the release |
| `native/src/fight/classes/wheel/grenade.h` | the list of the grenades carried and the guard of a choice |
| `native/src/fight/classes/wheel/lock.h` | the distance to the enemy EVE is locked on to |
| `native/src/fight/classes/wheel_game.inc`, `wheel_worker.inc` | the game thread's and the worker's side of the three |
| `native/src/fight/classes/burst/burst.h`, `burst_game.inc` | the start of a Burst skill, the gauge, the `burst=` line |

The choice is one line, `v1 class=<class|none>`, in `sbo-class-<SteamID>-<coop index>.txt` in the mod's folder. A
missing file, another version or an unknown class means no class. The file is read once when the save changes.

`M.classes.state()` gives the class's word, or nil. Off a coop save, in Online, before the Steam link and after `sbo
off` it gives nil and why. On a coop save its third answer is the save's key. `M.classes.pick(id)` gives true, or
false and why. A choice is refused while a tool of the class cools down, with the seconds left. It is also refused while
an enemy within 30 m fights EVE.

## A tool used

`M.classes.use(i)` uses tool `i` of the class. It gives true, or false, why and the seconds left. A refusal is said on
screen in the menu's words, asks nothing of the game and starts no cooldown. The checks, in order:

1. A class is chosen on a coop save, out of Online, and the tools' rows are in.
2. No race, no match lobby (score attack, the Doro races, PvP), not in the SBO lobby, no `sbo pvp`.
3. SBO's rifle is put away. EVE is not on the bike.
4. The tool is ready, its own effect has ended and 1 s has passed since another one.
5. EVE is in the world and alive, with no warp or respawn under way and no cutscene: the status line's `theater=` names
   none and no level sequence holds her.
6. For a tool with a range, a living enemy within that range plus 3 m. It need not have seen EVE. SB measures to an
   enemy's side, up to 2.91 m from its middle. The look is `core/player.lua`'s `enemy`: one list of the characters, once
   a use.

Scanner, Long shot and Stasis take the enemy EVE is locked on to when it is within their range, else the nearest one.
`sbo_tool_lock` gives the metres to its side at that moment. Each of the three has a second row (`SBOClass_...Lock`)
whose target filter takes the locked enemy alone. SB's wall test still holds: a locked enemy behind a wall is not hit.
Long shot picks its target after its 1 s, so a lock let go meanwhile makes it miss. Sentry always takes the nearest.

Then `core/effect.lua` puts one row on EVE and the cooldown starts. The tools run alone, in a Coop session, in raids,
among world tiers' enemies, in Survival Protocol and in Night Operation.

`main/pass.lua` runs `M.classes.tick` every 250 ms. It takes the time of the pass off each tool's seconds while the game
is not paused. A shop or a dialogue choice counts as a pause, since the shared pause read takes the game's mouse cursor
for one. The cooldowns stand still there while a tool's effect runs on. A pass that comes late, as after a map load,
counts as 1 s. There is no world clock in it, so a new map changes nothing. The cooldowns are not saved. A Lua reload or another save makes every tool ready.

Stasis and the slow field have a row for each tier band: a for tiers 0 to 2, b for 3 and 4, c for 5 and 6. The band comes
from the highest of four tiers: the escalation tier the enemies fight at and world tiers' enemies within 30 m
(`M.tiers.near(30)`, among the 4 nearest), the raid boss that is up (`M.raid.tier()`) and the Survival Protocol run
(`M.sp_party.tier()`). A run whose tier is not read gives c.

## Levels and nodes

Each class has a level from 1 to 30 on each coop save. Level n takes 30 x n x n XP after level n-1. A level gives one
point. The points buy nodes in the class's three branches of four. Node n costs n points and needs the node before it.
Node 3 also needs escalation tier 2, node 4 tier 4.

| Where the XP comes from | XP |
|---|---|
| A raid zone or arena boss | 100 x its tier or the player's, the lower one. A fifth of it for a boss two or more tiers below the player |
| A Survival Protocol run, world tier kills | 10 for each Beta Seed paid |
| A class tool used while an enemy within 30 m fights | 2 |

`M.classes.tick` reads the Beta Seeds ledger every 10 s through `M.sp_raid.keys('')`. Each line counts once, for the
class chosen at that moment. Tool XP waits in memory for the next line, 30 s after the last write at most. Nothing is
read or written in a frame. One read of 2,000 ledger lines took 6 ms outside the game.

Escalation's tier sets the highest level and the XP of a day:

| Escalation | closed | 0 | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|---|---|
| Highest level | 3 | 5 | 8 | 12 | 15 | 20 | 25 | 30 |
| XP a day, all classes together | 2,000 | 2,000 | 3,000 | 4,000 | 5,000 | 6,000 | 7,000 | 8,000 |

XP over either limit is lost. A class three or more levels below the best one gets up to 7 times the XP. While
Escalation's file does not read, or its module is off, nothing counts and the ledger's lines wait. A new level and a
full day are said on screen.

The file is `sbo-class-progress-<SteamID>-<coop index>.txt` in the mod's folder:

```
v1 day=2026-12-14 got=1240 last=pay:wt-12
vitalist xp=20110 tree=3.2.0
```

`got` is the XP counted that day, `last` the newest ledger line counted, `tree` the nodes taken in each branch. A file
that does not parse in full is never written over: the tools work without nodes and no XP counts until it is repaired.
The same holds for the `.tmp` beside it when a write stopped and left nothing else.
A file another program holds is read again every second. The key is the slot: a new game in it finds the old classes.

`Tree.tool(class, taken, i)` gives tool `i` as the nodes make it. With no node it is the tool of `classes.lua`: one row,
one cooldown. Nodes can change its row, time, range and cooldown. They can also do this:

- Second charge: each use adds one cooldown to what the tool owes. It is ready while it owes one cooldown or less.
- Seconds off: the other tool owes that many seconds less, never under 0.
- More rows: they go on EVE right after the tool's own. One of them can be another tool of the class. That one starts
  no cooldown and none of its own nodes' extras. It is not ready until it ends. Sentry and Counter window are left out
  while they run already. Shockwave and Long shot run 1 s at most. Started within 1.5 s of their last start, their row
  follows once the 1.5 s are over.
- Later casts: After shock and Double shot ask the tool's row again after 2 s, Second fill fills the shield after 10 s.
  The 250 ms pass counts them down. They are dropped at another save, where the tools are off and while EVE cannot use
  one.

A tool's effect starts again only after it ended plus 0.5 s, 1.5 s after its last start at least. The game refuses a
second Brace, Barrier, Sentry or Long shot while one runs. Two counter windows would add up.

### The nodes

The branch of both tools holds nodes that join the two. Beta Splicer has three tools, so each branch is one tool's. The
sentences are those of the class tree page. `ui/notes.lua` takes seconds and charges from `nodes.lua`. It holds the
numbers of the table rows itself. `ui/notes_test.lua` compares them with `rows/list.lua`.

| Class | Branch | Node 1 | Node 2 | Node 3 | Node 4 |
|---|---|---|---|---|---|
| Vitalist | Heal pulse | **Quick pulse.** Heal pulse is ready 5 s sooner. | **Deep pulse.** Heal pulse heals 45% of max HP, not 35%. | **Shield pulse.** Heal pulse also fills 40% of the shield. | **Twin pulse.** Heal pulse holds two charges. |
| Vitalist | Second wind | **Early wind.** Second wind is ready 20 s sooner. | **Long wind.** Second wind lasts 120 s, not 90 s. | **Strong wind.** Second wind heals 60% of max HP, not 45%. | **Hard return.** Second wind cuts damage by 35% for 8 s after its heal. |
| Vitalist | Both tools | **Field medic.** Heal pulse makes Second wind ready 10 s sooner. | **Fresh start.** Second wind makes Heal pulse ready at once. | **Beta pulse.** Heal pulse also gives 100 Beta. | **After glow.** Heal pulse heals another 15% of max HP after 5 s. |
| Overseer | Mending field | **Quick field.** Mending field is ready 6 s sooner. | **Shield field.** Mending field also fills 40% of the shield. | **Still field.** Mending field also starts Slow field for 4 s. | **Twin field.** Mending field holds two charges. |
| Overseer | Sentry | **Quick sentry.** Sentry is ready 5 s sooner. | **Long sentry.** Sentry lasts 16 s, not 12 s. | **Heavy sentry.** Sentry deals 70% of your attack, not 50%. | **Rapid sentry.** Sentry hits every 700 ms, not every 1000 ms. |
| Overseer | Both tools | **Shared watch.** Sentry makes Mending field ready 8 s sooner. | **Safe post.** Mending field makes Sentry ready 8 s sooner. | **Guard post.** Sentry also cuts damage from shots by 30% for 10 s. | **Full post.** Mending field also starts Sentry if it is not running. |
| Exoguard | Shield boost | **Quick shield.** Shield boost is ready 5 s sooner. | **Long shield.** Shield boost lasts 20 s, not 15 s. | **Thick shield.** Shield boost raises max shield by 75%, not 50%. | **Second fill.** Shield boost fills the shield again after 10 s. |
| Exoguard | Brace | **Quick brace.** Brace is ready 4 s sooner. | **Long brace.** Brace lasts 10 s, not 8 s. | **Firm brace.** Brace cuts damage by 45%, not 35%. | **Twin brace.** Brace holds two charges. |
| Exoguard | Both tools | **Shield brace.** Brace also fills 40% of the shield. | **Linked plates.** Each tool makes the other ready 6 s sooner. | **Shot plates.** Brace also cuts damage from shots by 30% for 10 s. | **Ram.** Shield boost also starts Shockwave. |
| Mechanist | Beta battery | **Quick battery.** Beta battery is ready 6 s sooner. | **Big battery.** Beta battery gives 400 Beta, not 300. | **Warm battery.** Beta battery also fills 40% of the shield. | **Twin battery.** Beta battery holds two charges. |
| Mechanist | Barrier | **Quick barrier.** Barrier is ready 5 s sooner. | **Long barrier.** Barrier lasts 14 s, not 10 s. | **Thick cover.** Barrier also cuts all damage by 15% for 14 s. | **Slow cover.** Barrier also starts Slow field for 4 s. |
| Mechanist | Both tools | **Charged cover.** Barrier also gives 100 Beta. | **Linked tools.** Each tool makes the other ready 6 s sooner. | **Salvage.** Beta battery also heals 10% of max HP. | **Spare parts.** Both tools are ready 6 s sooner. |
| Descender | Ricochet | **Quick ricochet.** Ricochet is ready 4 s sooner. | **Long ricochet.** Ricochet lasts 14 s, not 10 s. | **Hard ricochet.** Ricochet deals 50% of your attack, not 35%. | **Opening shock.** Ricochet also starts Shockwave. |
| Descender | Shockwave | **Quick shock.** Shockwave is ready 3 s sooner. | **Strong shock.** Shockwave deals 260% of your attack, not 200%. | **Wide shock.** Shockwave reaches 9 m, not 6 m. | **After shock.** Shockwave strikes again after 2 s. |
| Descender | Both tools | **Shock feed.** Shockwave makes Ricochet ready 5 s sooner. | **Blood shock.** Shockwave also heals 10% of max HP. | **Hot blood.** Ricochet also raises attack by 10% for 10 s. | **Twin shock.** Shockwave holds two charges. |
| Lancer | Scanner | **Quick scan.** Scanner is ready 4 s sooner. | **Long mark.** Scanner lasts 14 s, not 10 s. | **Deep mark.** Scanner: the marked enemy takes 35% more damage, not 25%. | **Marked shot.** Scanner also starts Long shot. |
| Lancer | Long shot | **Quick reload.** Long shot is ready 4 s sooner. | **Heavy shot.** Long shot deals 400% of your attack, not 300%. | **Short breath.** Long shot hits after 400 ms, not 1000 ms. | **Double shot.** Long shot strikes again after 2 s. |
| Lancer | Both tools | **Shot feed.** Long shot makes Scanner ready 5 s sooner. | **Calm breath.** Scanner also heals 10% of max HP. | **Beta scope.** Scanner also gives 100 Beta. | **Spare round.** Long shot holds two charges. |
| Tachyon | Counter window | **Quick counter.** Counter window is ready 3 s sooner. | **Long counter.** Counter window lasts 11 s, not 8 s. | **Wide counter.** Counter window makes the perfect window 140 ms longer, not 100 ms. | **Time slip.** Counter window also starts Slow field for 4 s. |
| Tachyon | Surge | **Quick surge.** Surge is ready 6 s sooner. | **Long surge.** Surge lasts 13 s, not 10 s. | **Strong surge.** Surge raises attack by 25%, not 15%. | **Deep surge.** Surge: each melee hit heals 2% of max HP. |
| Tachyon | Both tools | **Surge feed.** Counter window makes Surge ready 6 s sooner. | **Surge guard.** Surge also fills 40% of the shield. | **Double time.** Surge also starts Counter window if it is not running. | **Twin surge.** Surge holds two charges. |
| Beta Splicer | Stasis | **Quick stasis.** Stasis is ready 5 s sooner. | **Beta drain.** Stasis also gives 100 Beta. | **Deep stasis.** Stasis lasts up to 1 s longer against enemies of tier 3 and up. | **Twin stasis.** Stasis holds two charges. |
| Beta Splicer | Shield breaker | **Quick breaker.** Shield breaker is ready 3 s sooner. | **Deep breaker.** Shield breaker breaks 45% of a shield, 25% of a boss's. | **Stun breaker.** Shield breaker also stuns. | **Leech breaker.** Shield breaker also fills 40% of the shield. |
| Beta Splicer | Slow field | **Quick slow.** Slow field is ready 5 s sooner. | **Life field.** Slow field also heals 10% of max HP. | **Long slow.** Slow field lasts up to 2 s longer against enemies of tier 3 and up. | **Weak field.** Slow field also marks an enemy: it takes 25% more damage for 10 s. |

## The wheel opened

`M.classes.tick` sends `tool on <pad bits> <key> <key>` where the wheel may open and `tool off` anywhere else. The
buttons are those of the action `Item_UseUtil`. They are read once, again after the pause menu's Settings tab was left
and after the title. While it is on, the native part has a detour on SB's `FUN_141e34d00`, which opens the grenade
wheel once the button was held long enough. The detour takes that call when all of this holds:

- Lua polled `sbo_tool` in the last 500 ms. A Lua that died or reloads gives the game's wheel back.
- One of those buttons is down and the game's window is in front.
- Every check the game makes before it opens its wheel passes, except that the player owns a grenade. The tools need
  none.

Any other call goes to the game. A call taken clears the HUD's hold fields, so the release throws no grenade. `sbo_tool`
then tells Lua each frame: asked, held, released or lost. Only the device that took the hold can end it: the pad's
button pressed in a keyboard hold changes nothing. `main/frame.lua` runs `M.classes.frame`, which opens the wheel at
"asked". `sbo off`, `tool off` and a fault take the detour out. UE4SS.log and the native log say when it goes in and out.

`M.classes.open(device,held)` opens the class wheel. It gives true, or false and why, which it also says on screen.
`device` is `'pad'` or `'key'`. `held()` says whether the opener's button is down: true, false once it is released
(the slot pointed at is used) or nil when it cannot be told, as with another window in front (nothing is used). After
a close by A, a click, B or Esc the game gets its input back 0.15 s after `held()` stops giving true, 2 s at most.
Without `held` the wheel stays until one of them closes it, as from the console. `M.wheel.is_open()` says whether a
wheel is up.

The native part reads the grenades every 250 ms while the tools are on. The status file's line `tool=<off, armed,
refused or fault> sel=<index> items=<index:name:count,...>` has the ones with a count above 0. The wheel shows their
names in the player's language from the game's own item names. A choice sends `tool grenade <index>`. The native part
then selects it as the game's wheel does.

## The tools' rows

A tool is one EffectTable row put on EVE. The `classes` batch adds 94 EffectTable rows (IDs 9101001 to 9101194) and 6
TargetFilterTable rows (9101901 to 9101906) through SB's own AddRow, as every batch of `native/src/rows/rows.h`. The
tools below use the first 45 and 5. The others, 9101101 to 9101194 and 9101906, are for the class trees
(`fight/classes/progress/nodes.lua`). The batch needs no pak and no Survival Protocol.
It also adds 11 rows for the class skills on the [Burst buttons](#the-burst-buttons): 5 in SkillTable (9102001 to
9102005), 4 in SkillActiveStepTable (9102101 to 9102104), one in SkillResultTable (9102201) and one in EffectTable
(9101195).
Mending field uses SB's own `Item_Heal_Grenade` (8000117). The keep (`core/keep.lua`) loads what its effects show ahead:
the first field of a session gave a 280 ms frame in the game test.

`main/pass.lua` asks for the batch at the title on the coop save files, once a game run, never after `sbo off`.
`rows.lua` then reads every written field back. `M.class_rows.ready()` is true once all of them read back as written. A
refusal, a fault or one wrong field keeps it false for the game run and logs why under `[CL]`. After a Lua reload the
rows are read back again. No row is written into a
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
| Barrier | `SBOClass_Barrier` | 10 s: 30 % less damage from most shots (a few enemy shots have no range flag) |
| Ricochet | `SBOClass_Ricochet` | 10 s: a hit of EVE's deals 0.35 x her attack to enemies within 6 m, at most every 0.4 s |
| Shockwave | `SBOClass_Shockwave` | 2 x attack and a stun to enemies within 6 m |
| Scanner | `SBOClass_Scan` | 10 s: the nearest enemy within 15 m takes 25 % more damage and shows its weak point; it ends on an enemy that takes 85 % less damage or better |
| Long shot | `SBOClass_LongShot` | after 1 s the nearest enemy within 40 m takes 3 x attack |
| Counter window | `SBOClass_Counter` | 8 s: the perfect dodge and parry window 0.1 s longer |
| Surge | `SBOClass_Surge` | 10 s: attack +15 %, each hit heals 1.5 % of max HP |
| Stasis | `SBOClass_StasisA`, `B`, `C` | the nearest enemy within 15 m at a tenth of its speed |
| Shield breaker | `SBOClass_Breaker` | 35 % of the shield of enemies within 6 m, 20 % of a boss's |
| Slow field | `SBOClass_SlowA`, `B`, `C` | 8, 6 or 4 s: enemies in the field where EVE stood at half speed |

Five facts of the game set their numbers:

- Stasis runs on the clock of the enemy it slows. Its life in the row is the wanted time times 0.1, the speed left:
  0.4 for 4 s. The three rows last 4, 3 and 2 s on a normal enemy, 2.5, 1.9 and 1.3 s on an elite, 1.5, 1.1 and 0.8 s
  on a boss. The row holds the state `DisableTimeScale`, so a slow field or EVE's own slow does not stretch these times.
  The first one or two frames still run at full speed, so the short ones lose some of their time, more at 30 fps than
  at 60. That loss is not measured yet. An enemy in a phase change is left alone.
- A slow field would slow its own clock too. `bIgnoreTimeScale` keeps its time. It leaves projectiles alone, since SB
  would slow EVE's own with them.
- SB adds the scanner's mark to the enemy's own damage reduction. In a flight or a phase change a boss has 90 to 100 %
  of it. The mark ends there, so it lets no damage through. It ends for good: it does not come back after the flight.
- Damage reduction rows add up. Brace alone gives 35 %.
- Above 100 % less damage from shots a shot heals EVE. Her best gears and exospines give 65 % together, so the barrier
  stays at 30 %. SB's help after several deaths in a story fight adds 10 %, up to three times. Once the sum is 100 %
  the barrier ends.

## Tests

`tests/lua/fight/classes/`: `classes_test.lua` (the data and its words), `choice_test.lua` (the file, the refusals),
`ui/page_test.lua` (the page in the SBO menu's tab), `ui/tree_page_test.lua` (the tree page there: a node by two
Selects and by two clicks, each refusal, the reset), `ui/notes_test.lua` (the sentence of each node in every language
and its numbers against the rows), `ui/wheel_test.lua` (the wheel's pages, its seconds, a choice, the
grenades' rows), `commands_test.lua` (`sbo class`), `burst/skills_test.lua`, `burst/slots_test.lua` and `burst/watch_test.lua` (the
table of the Burst buttons; the live rows written, repaired and put back; the poll, a start and the gauge),
`tools/cooldown_test.lua` (the
seconds on a fake clock: a pause, a map load, the gap between two tools, two charges), `tools/use_test.lua` (each
refusal, the band's row, the test words, every class's full tree, the later casts), `tools/plain_test.lua` (with no
node each tool is the one of the game test, over 40,000 random steps), `progress/progress_test.lua`,
`progress/xp_test.lua` and `progress/tree_test.lua` (the curve, the caps and the file; each ledger line; each node and
every mix of them), `wiring_test.lua` (the save's key, the progress file, the refusals, where the tools are off, the
band, the wheel by mouse, by pad and by the held grenade button, the Burst buttons and when the rows are asked, through `main.lua`),
`wheel/button_test.lua` (the requests, the hold, the grenades, the locked enemy), `wheel/keys_test.lua` (which buttons
can hold the wheel), `rows/list_test.lua` (the Lua list against the
native rows and the tools' times), `rows/rows_test.lua` (the ask at the title, the read-back, each refusal) and
`off_test.lua` (a failure at load turns this module off alone). `tests/native/fight/classes/classes_rows_test.cpp`
builds each row as the game would hold it and checks its numbers and that nothing of the copied row is left. Each row
of the class trees must be its tool's row with the listed fields changed and no other.
`tests/native/rows/rows_test.cpp` runs the whole batch. `tests/native/fight/classes/wheel/` has `hold_test.cpp` (the
patch's bytes, each check, the hold), `grenade_test.cpp` (the status line, the guard of a choice) and `lock_test.cpp`
(the distance). `tests/native/fight/classes/burst/burst_test.cpp` checks when a cooldown is a start and the `burst=`
line.
