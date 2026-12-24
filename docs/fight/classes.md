# Classes

Module `fight.classes`. A player chooses one of 8 classes on each coop save. Each class has two skills or more. They
start from the game's Burst buttons or from a wheel on the held grenade button. A skill on the wheel is a tool below. A
[passive](#the-passives) starts by itself. A class earns XP. The player spends it on the [nodes](#the-nodes) of its
skills, each bought in 10 steps. Raid [grade points](../world/raids.md#grade-points) buy a [variant](#variants) of each
skill.

The choice, the wheel's 17 tools of that day and `sbo class` worked in a game test on 14 December 2026 (6b891ef76).
Second wind was one of them. It is a passive since 22 December. The wheel, the grenade button on a keyboard and the rows
for a locked enemy worked in a second one that day (1d21fd7ae). No pad and no Coop session were tried. All 17 class
skills on the [Burst buttons](#the-burst-buttons) started in a fourth one that day (2bfe3b863), on a keyboard alone. A
button whose skill had just been changed with `sbo class burst` did nothing on the first press in 6 of about 130 tries.
It worked seconds later. The cause is not known. It took no Burst. 37 presses with no change all worked. The game's
Burst buttons on screen show no icon for a class skill where EVE has not bought her own skill of that button.

A fifth test that day (cded08f66), alone on keyboard and mouse, covered the XP, the steps, the class tree page and the
Mending field:

- The field heals 5 % of max HP a second. Two charges, the recast of Sentry, Barrier and Shield boost, two sentries, two
  marks, two enemies in Stasis and the stun of Shield breaker do what the [nodes](#the-nodes) say. Vital strike with its
  tier 3 node fills 15 % of the shield once on several enemies.
- Keyboard and mouse buy steps, in the order of the nodes that the steps had then. The steps stay
  after a reload of the Lua part. The missions pay once. XP over 25,000 is lost.
- The longest frame gap in the minute of the purchases was 46 ms.

Not tried: the [passives](#the-passives), Field dressing, the variants, a pad, a Coop session, the slow of Barrier at
tier 5, Scanner on a raid boss at a phase change, a story mission finished in play.

## What players see

The SBO menu's Modes tab has a row "Class" on a coop save, alone or in a Coop session. Its page lists the classes in
four pairs, then "No class". The chosen one says "Chosen".

- Select (A, Enter or a click) chooses nothing there. The detail line says the class changes at Lieutenant Aria in
  SBO Xion. Her [class screen](#the-class-screen) chooses it.
- Left or right (D-pad, stick or arrow keys) names the skills of the class under the cursor, then Field dressing for
  each class but the Vitalist. It chooses nothing.

| Pair | Class | Skills, with their cooldown on the wheel |
|---|---|---|
| Healing | Vitalist | Heal pulse 45 s, Vital strike, Purge and Revive (Burst buttons only), Second wind (a passive, 240 s), Triage, Good timing and Field medic (passives) |
| Healing | Overseer | Mending field 60 s, Sentry 45 s |
| Defense | Exoguard | Shield boost 45 s, Brace 40 s, Challenge and Guard slam (Burst buttons only), Counter plate, Stand together, Last plate and Surrounded (passives) |
| Defense | Mechanist | Barrier 45 s, Beta battery 60 s |
| Attack | Descender | Shockwave 30 s, Ricochet 40 s, Drop strike and Frenzy (Burst buttons only), Chain reaction, Executioner, Momentum and Blood rush (passives) |
| Attack | Lancer | Scanner 35 s, Long shot 35 s |
| Balanced | Tachyon | Counter window 30 s, Surge 60 s, Blink strike and Afterimage (Burst buttons only), Rhythm, Quick hands, Flow and Even keel (passives) |
| Balanced | Beta Splicer | Stasis 45 s, Shield breaker 30 s, Slow field 50 s |

The first two skills of a class are open from the start. The others are closed until the player opens them with XP.

Every class but the Vitalist also has [Field dressing](#field-dressing), a heal that starts by itself at low HP. A skill
belongs to one class. No other class can open it, improve it or use it. Second wind is the Vitalist's alone. Only the
test words `burst` and `try` below go past that. Neither reaches Second wind for another class: it has no button.

Under it the tab has a row "Class tree" once a class is chosen. Its page has these rows:

| Row | Value | Select |
|---|---|---|
| Class XP | `1200 / 25000`, from Extinction (tier 6) the number alone | says where XP comes from and the XP of a day |
| each skill, those on the buttons first | the steps bought of those sold, as `12 / 60`, or `Open: 1000 XP` | lists its nodes below it or folds them in again. A closed skill: opens it |
| each node of the skill that is unfolded, as `Upgrade 2: Healing` or `Mastery: Lifeline` | `6 / 10, 500 XP`, `10 / 10`, `4 / 10 · Needs Eclipse` (the tier that sells the next step) or `Later` | buys one step |
| the [variant](#variants) of the skill that is unfolded, below its nodes, as `Slow pulse` | `60 grade points`, then `On` or `Off` | buys it with grade points, then switches it on or off |

- One press buys one step, by pad, keyboard or mouse. Nothing asks again, since every step can be bought in the end.
- A node is named by what it improves. No two nodes of a skill of the Vitalist, the Exoguard or the Descender have
  the same name: `WORDS` in `ui/steps_page.lua` gives the second one a word of its own. Its picture stays that of its
  kind.
- Left, right and Select say what the node does, what it gives now and after its next step. Then comes the price or why
  the step cannot be bought.
- One skill is unfolded at a time. For 0.5 s after the rows moved, a Select buys and opens nothing. The second click of
  a double click would land on another row.
- It works during a fight too. A step counts from the skill's next use. A variant does not: see [Variants](#variants).
- Left and right on a variant row say what it does, with its numbers.
- While the progress file cannot be read, the page has one row that says so. Select says why.

The player's own saves and Online have no class: the pages have no row there. `sbo class` then says why.

### The class screen

Change class in [her talk](#talking-to-lieutenant-aria) opens Lieutenant Aria's class screen over the whole screen, as
`sbo class trainer` does. It has the look of SB's own pages, as Adam's mission screen has: the class's painting from
SB's art book under shades and a thin grid, SB's slot frames and key hints.

- Left: the 8 classes in their four pairs, each with its emblem. The class played says "Your class".
- Middle: the class in focus, with its large emblem in SB's rings, its pair, what it does and its 8 skills with their
  drawn icons: 4 active ones and under them 4 passive ones. A skill that is not in the game yet is dim. One line under
  the tiles says so.
- Right: the class played with its XP, the steps bought of all for the active and for the passive skills of the class in
  focus, its [Field dressing](#field-dressing) and the buttons.

| Button | What it does |
|---|---|
| Choose | picks the class in focus. On the class played it reads No class and drops the class. On the Online save it reads Chosen and does nothing there: a class once picked stays picked |
| Class tree | opens the class tree over this screen. Back returns here. For the class played only |
| Respec | asks first, with the price and the XP that comes back. A second Select runs it. Moving the focus takes the question back. For the class played only |

| Input | Keyboard | Pad | Mouse |
|---|---|---|---|
| move | arrows | D-pad or left stick | a thin frame shows what the pointer is over |
| the first class of the pair before or after | Q or E | LB or RB | |
| go to the buttons, press one | Enter | A | left click on a class shows it, on a button presses it |
| close | Esc | B, the SBO menu button | right click |

A refused choice, tree or respec says why under the buttons. After an answer there, Select and clicks do nothing for
0.5 s unless a direction moved the focus: a double click on Choose picks the class once.

### The tree screen

The first row of the class tree page is "Skill tree". Its Select closes the SBO menu and opens the tree screen at the
next classes tick (within 250 ms). `sbo class screen` opens it at once. The page keeps working beside it until the
screen passes its game test.

The class, its pair and its XP stand on top. Under them stand the six difficulty tiers with their emblems. Each says how
many of 10 steps it lets an upgrade have. The current one is lit, the closed ones are dim.

The tree has two pages, the 4 active skills and the 4 passive ones. Each skill has a lane of its own, 4 lanes one below
the other. On the left is the skill with its drawn icon, its name and the steps bought of all, or the price that opens
it. A skill that is not in the game yet stands there alone, dim, with the words "Not in the game yet". Then come its
nodes (six, a passive has three), each with the icon of what it improves and a row of dots: lit for a step bought, unlit
for a step the current tier sells. At the end of the lane is the [variant](#variants) with an icon of its own, once the
skill is open. A node with every step takes SB's lit frame. A node the tier sells nothing more of is dim, one that only
waits for XP a little less.

The panel on the right shows the focus: its icon, its name, the steps bought, what it does, what it gives now and after
the next step, the price and the button (Buy, Open, Turn on or Turn off). What stands in the way stands above the button,
in the words of the page.

| Input | Keyboard | Pad | Mouse |
|---|---|---|---|
| move the focus | arrows, from the last lane of a page to the first of the next | D-pad or left stick | left click on a node |
| the other page | Q or E | LB or RB | left click on its name |
| open a skill, buy a step, buy or switch the variant | Enter | A | left click on the node in focus or on the button |
| close | Esc | B, the SBO menu button | right click |

The pointer alone moves no focus. A thin ring shows what it is over.

Both screens fade in over 0.25 s and out over 0.18 s. The class tree fades in over the class screen, so the game never
shows between them. `sbo off` and a lost view hide them at once. The painting is large. It is asked for off the game
thread once a class was in focus for 0.15 s. It fades in when it is in memory.

The pause menu's Online page lists Classes in its left list on a coop save, before the SBO category. Its one row,
"Skill tree", shows the class played (or No class) and opens the tree screen once the game closed the pause menu. It
works on any map: steps and variants are bought anywhere. The class itself still changes only at Lieutenant Aria. Back
(Esc, B) on a screen opened there opens the pause menu again and enters the Online page on Classes. Opened from the
SBO menu or with `sbo class screen`, Back only closes it. The way back asks the game for its pause menu through the
closet's open of the Equipment page (`pause_open_equip`), then enters the Online tab: Equipment can show for one tick
(250 ms). With the closet off, or when no pause menu shows within 2 s, Back only closes it, with one line in
`UE4SS.log`.

SB's own Skills page (pause menu tab 5) shows one more prompt at the bottom right while a class is played: "Class Tree"
with the C key on the keyboard, R3 on the pad (the page's input handler `FUN_14bdfb7e0` leaves C, L3 and R3 free).
Either closes the pause menu and opens the tree screen. Back on a screen opened there asks the game for its pause menu
on tab 5 (`sbo_class_open_skills` in the DLL, a copy of the closet's open request) and so returns to SB's Skills page.

The drawings are pictures of the mod folder under `Scripts/fight/classes/`, listed in `ui/art.lua`:

| Folder | Pictures | Size |
|---|---|---|
| `emblems/` | one a class, drawn with Gemini | 256 px |
| `heroes/` | the same emblems for the large view of the class screen | 512 px |
| `icons/` | one a class skill, for all 64 skills of the class design (8 classes, 4 actives and 4 passives each), drawn with Gemini. One whose skill is not in the game yet shows dim | 256 px |
| `kinds/` | one for each thing an upgrade improves and one for Field dressing, drawn with Gemini | 256 px |
| `variants/` | one a variant, drawn with Gemini | 256 px |
| `tiers/` | the six difficulty tiers, copies of Adam's mission screen | 256 px |

Each is imported once with `ImportFileAsTexture2D`, one a classes tick, so no frame reads two files. A failed import is
logged once a picture. Its place then stays empty. The frames, the rings and the paintings are SB's own textures
(`ui/art.lua` lists their paths). They come from the keep (`core/keep.lua`). Until it serves them, a frame is flat
colour.

### Lieutenant Aria's training ground

In SBO Xion a small training ground stands around Lieutenant Aria: her workbench with swords, tools and robot parts on a
perforated wall, a tool chest, two forms to train cuts on and a hologram of SB's common infected soldier on a projector
plate. Every part is a mesh of SB on one plain actor. The bench, the chest and one case block EVE. The rest has no
collision. The steel frame over the bench belongs to the [raid post](../world/residents.md) beside it. The hologram is out
of sight while her talk is open. It is no SB character. It has no row and no AI, so it cannot fight,
die or reach a save. The ground stands while her body stands and goes with it, also at `sbo off`. Its parts load off the
game thread, one prop a pass. A part that is late or missing is said once in the log and the others stand without it.

### Talking to Lieutenant Aria

Her talk works like Roxanne's in SB (Schizo, 15 December). SB's interact button near her starts a short back and forth
between her and EVE, drawn where SB draws its subtitles. Then a choice list shows where SB shows Roxanne's: Change class,
Class tree, Respec and End Conversation. Without a class only Change class and End Conversation show. After a choice, or
after End Conversation, a short closing back and forth plays, then the talk ends.

- Change class opens her [class screen](#the-class-screen). Once it closes, she answers the change, then the closing talk
  plays.
- Class tree opens the [class tree](#the-tree-screen). Back only closes it, then the closing talk plays.
- Respec asks in the list: Yes runs it, No or Back goes back to the list. With nothing to respec she says so.
- Back on the list is End Conversation.

| What | Keyboard | Pad | Mouse |
|---|---|---|---|
| next line | Enter or Esc | A or B | left click |
| move in the list | arrows | D-pad or stick | pointing at a row |
| pick | Enter | A | left click on the row |

The game is not paused: in a Coop session the world goes on. Each line is voiced and shows its subtitle while it
plays: the waves of `zSBO_AriaVoice_P` (`/Game/Sound/SBO/Aria/SBO_Aria_<kind>_<set>_<line>_<who>_VO`, English for
every language), built by `tools/classes/aria_voice/build.py` (each line at -22 LUFS, the level of SB's Roxanne talk, peaks under -1 dBTP; mono 24 kHz, Ogg Vorbis at
CompressionQuality 25, about
946 KB, 57 waves). Aria is ElevenLabs' Eryn (eleven_v4). EVE is an
ElevenLabs baseline through Schizo's Applio EVE model. Without the pak a line shows its text for at least 2 s,
longer for a long line. A fight, a cutscene or EVE down closes the talk. The words are
`classes.trainer.talk` in `ui/text/`. The start set depends on the talks before: the first talk, no class, a class
changed since the last talk, or one of three common sets. The class of the last talk is kept in
`sbo-class-trainer-talk.txt`. `sbo class trainer` opens her class screen without the talk.

EVE's lines play on a coop save only, when the character played is EVE (`character_look` 0, or the characters module
off). On the Online save the player is a new squad member who relives EVE's memories. So Aria speaks alone there, with
any character: the `<kind>_solo` sets (`none_solo`, `common_solo`, `changed_solo`, `respec_ask_solo`, `end_solo`,
`end_none_solo`), and the other sets without EVE's lines. On a coop save the new sets never play: another character hears
the coop sets without EVE's lines. In Online the first talk is `first_online`. The first class picked there (none
before) plays `handoff` in place of the closing talk. The Coop `first` set stays as it is. The SBO
server's class record says whether she was met there. `sbo-class-trainer-talk.txt` is one file for every save.

In Online a respec is free while the XP spent in the class's tree is under 5,000 (Schizo, 17 December). Her class screen
shows Free then. In Online, once a class is picked, the class page has no No class row.

One press buys one step. A Select in the 0.3 s after the open buys nothing: the Enter that opened it. The game is not
paused. The screen closes in a fight, in a cutscene, with EVE down, without a class, at a map change and at `sbo off`.
For a fight and a cutscene it says why on screen.

Keys, the pad and clicks reach both screens through `M.open_screen()` in `main/base.lua`, a shared piece. `main/keys.lua`,
shared too, gives them Q and E as LB and RB.

| Command | What it does |
|---|---|
| `sbo class`, `sbo class status` | logs the class of this save, each tool of the wheel with its cooldown, the seconds until it is ready and the seconds it still runs, or `closed`. The passives with a cooldown and Field dressing follow in the same form for a class that has them. Then the variants that are on, as `variants: Slow pulse`, whether the rows are in, what the held grenade button does, the four [Burst buttons](#the-burst-buttons) and the tier band. A button shows `own` for EVE's own skill, else the class skill with its Burst, its cooldown with the steps bought, the charges left and `locked` while it may not start. The native part's `burst=` line follows. Before the tier band stands what the [passives](#the-passives) do, as `passives: holds 9101002, guard 0, heal 0, power 0, speed 0, Burst 0 of 400, events: parry 1, kill 3`: their rows on EVE, what they add up to in percent (`heal`: how much stronger her heals are), the Burst they gave in the last 10 s and the triggers since the Lua load |
| `sbo class pick <class\|none>` | chooses as the page does: `vitalist`, `overseer`, `exoguard`, `mechanist`, `descender`, `lancer`, `tachyon`, `splicer` |
| `sbo class tool <1-3>` | uses that tool of the class, as the wheel does |
| `sbo class tree` | logs the class's XP and its skills with the steps of each node and a variant bought, as `Heal pulse 10.10.4.0.0.0, Slow pulse on` |
| `sbo class screen` | opens the [tree screen](#the-tree-screen), or says why not |
| `sbo class take <skill> [1-6]` | buys the next step of that node, as the page does. Without a node it opens the skill |
| `sbo class wheel` | a test word: opens the class wheel with no button held |
| `sbo class ready` | a test word: every tool, every passive and Field dressing are ready again. The game's own cooldown of a Burst button runs on |
| `sbo class band <a\|b\|c\|auto>` | a test word: fixes the tier band until `auto` or a Lua reload |
| `sbo class burst <1-4> <skill\|auto>` | a test word: puts a skill of any class on that Burst button until `auto`, another class, another save or a Lua reload. The skills are those of [the table](#the-burst-buttons). A closed one starts with no step |
| `sbo class burst fill` | a test word: gives 2,400 Burst once through the game's own effect row, which waits 3.5 s |
| `sbo class try <skill> <1-6> <0-10>` | a test word: that node has that many steps until a Lua reload. They cost nothing, need no tier and are not saved. A closed skill works while it has some. The page and the file show the bought ones |
| `sbo class try off` | ends every `try` |
| `sbo class variant <skill> <on\|off\|buy>` | a test word: buys that skill's variant with grade points or switches it, as the page does, with the same refusals. `on` and `off` need it bought, `buy` needs it not bought |
| `sbo class rifle <on\|off>` | `off` turns every class skill off while SBO's rifle is out, as before 15 December, until `on` or a Lua reload. `on` is the default: the skills run with the rifle out ([With the rifle out](#with-the-rifle-out)) |
| `sbo class drone <on\|off>` | `off` makes Long shot hit with nothing seen, as before 15 December, until `on` or a Lua reload. `on` is the default: Long shot fires the missile of EVE's drone ([Long shot's drone shot](#long-shots-drone-shot)). Allowed with a friend linked |
| `sbo class events <on\|off>` | a test word: `on` counts every trigger of the [passives](#the-passives), also those no open passive needs, until `off` or a Lua reload. `sbo class` shows the counts |
| `sbo class aria cape <0-1>`, `sbo class aria cape <scalar> <0-100>`, `sbo class aria grey <0-1>`, `sbo class aria skin <on\|off\|r,g,b>` | Lieutenant Aria's look, a test: `cape` sets the scalar `UOffset` of her cape (parent `MA_CH_NPC_Rael_Cape`, default 0.375), the shift of its thin-film colour. With a name it sets that scalar of the cape instead: `UOffset`, `scale`, `Exponet`, `Intensity`, `CapeIntensity`, `HDR_Intensity` or `Noise_UV`. `grey` sets the scalar `Desaturation` (default 1) of her other slots (parents `MA_CH_Monster_Normal` and `MA_CH_Standard`): her chest panel and mask are red in their textures, and the navy tint is a multiply that cannot turn red to blue. `skin on` (the default) sets `BaseTint` (1,0.8,0.7) on her skin (parent `MA_Skin_NPC`). `skin off` puts back the game's tint. `skin r,g,b` (each 0 to 2, for example `skin 0.75,0.55,0.45`) sets that `BaseTint` instead of the warm one. Both act on her body at once and at her next spawns, until a Lua reload |

`ready`, `band`, `burst`, `events`, `try` and `variant` are refused with a friend linked. A band, a skill on a button or
steps tried before the friend came do not count while he is linked. They do not count in Online either. Online refuses
every use of `sbo class` but `status` ([Online locks the settings](../players/settings.md#online-locks-the-settings)).

## The class wheel

Hold the grenade button to open the wheel. It is the player's own button of the game's key settings, on the pad or the
keyboard. A short tap throws the grenade as before. The wheel shows the class's name in its centre. Its first page,
Tools, has the tools of the class, each with "ready" or the seconds left. The seconds move while it is open. The next
page, Grenades, has the grenades EVE carries with their counts. The one chosen there is the one the next tap throws. The
game runs on, alone and in a Coop session.

| Input | Keyboard and mouse | Controller |
|---|---|---|
| Point | Move the mouse away from the centre | Right stick |
| Use the tool or select the grenade | Let go of the grenade button, or left click | Let go of the grenade button, or A |
| Change the page | Q (A on an AZERTY keyboard) or E; a right click is the next page | LB or RB |
| Close, nothing used | Esc | B |

Letting go of the grenade button with nothing pointed at closes the wheel and uses nothing. A tool that still cools
down, that has no enemy near or whose skill is closed says so and is not used. The wheel refuses to open where the tools
are off (see [A tool used](#a-tool-used)), while EVE is down and in a cutscene. It closes with nothing used when one of
these starts, when the game pauses and when its window loses the focus.

The wheel keeps its own long cooldowns and holds one charge. The other numbers of the steps count there too. No passive
is on it, so the Vitalist's wheel has one tool, Heal pulse.

The grenade button opens the game's own wheel with no class and wherever the tools are off. It also does while SBO's UI
is off (`sbo ui off` or a fault) or its wheel did not load, until the mod reloads. The same holds when the button
cannot hold SBO's wheel: one of the wheel's own (Q, E, A, the left or right mouse button, LB, RB, A or B on the pad), a
pad trigger, or a key with Shift, Ctrl or Alt. `sbo class` then says so. When SBO's wheel could not open, the
screen says it and the button is the game's for 2 s.

## Field dressing

Every class but the Vitalist heals itself when it goes badly. While EVE lives with less than 30 % of her max HP, Field
dressing gives back 10 % of max HP after 1, 2 and 3 s, 30 % in all. It is ready again 180 s after its start. A notice
says so each time. It has no button, costs no XP and has no nodes. It does not stop a deadly hit. It ends if EVE goes
down.

- It runs where the tools run (see [A tool used](#a-tool-used)): on a coop save with a class chosen, alone or in a Coop
  session. A race, a match lobby, PvP, the SBO lobby and the bike stop it, as they stop the tools. So do a cutscene and
  photo mode. SBO's rifle out does not.
- Its 180 s run on the clock of the tools' cooldowns. They stand still while the game is paused. They go on after a
  change of the class or of the save, so neither makes it ready sooner. A Lua reload does.
- It holds no tool and no change of the class back while it cools down.

`passives/engine.lua` looks every 250 ms. It takes EVE's HP from the native status, where the `burst=` line ends in
`hp=<HP>/<max HP>`. The native part reads them every 250 ms with the read that the partner card uses (`fight::vitals`),
also while no Burst button is the class's and after a fault of the Burst part. The word is missing while there is no EVE
and after `sbo off`. Field dressing does not start then.

## The passives

`fight/classes/passives/` runs the passive skills of the class being played. No button starts them. Those built
so far belong to the Vitalist, the Exoguard and the Descender. They were not tried in the game this way yet.

Second wind stands on EVE from the moment it is opened. A hit that would take her below 5 % of her max HP stops there.
The row then ends and heals 45 %. A notice says so and names the seconds until it is ready again: 240 with no step. The
row comes back by itself once they are over.

It is off EVE during the rail gun stage against the Demogorgon and for 20 s after it. When the 90 s of that stage are
over a scene kills her and her Revive starts the stage again. Second wind once saved her from it: she floated in space
and the mission could not go on.

Triage makes every heal that EVE gets 30 % stronger while she is under 35 % of her max HP: those of the class and the
potions. It is the sum `heal`, the row `SBOClass_HealUp`. It follows her HP by up to 0.5 s, so a heal in that gap is
not stronger. HP under the share in one pass and higher in the next are a heal that reached her. With the mastery she
then takes up to 50 % less damage for 3 s.

Good timing heals 3 % of max HP at a perfect parry or dodge, once a second. With the mastery Heal pulse is ready up to
2 s sooner too. Its button then shows SB's own countdown for 3 s at most.

Field medic heals 20 % of what a potion heals on top: 8 % of max HP for the potion and the small potion, 12 % for the
tumbler. SB's upgrade that makes a potion heal 10 points more is not counted in it. The tenth step of node 2 lets a
potion end what [Purge](#the-burst-buttons) ends, but no knockdown. The tenth step of the mastery makes every second
potion free: a row of the kind she used puts one back into her bag, at most to what she can carry. The count starts at 0
after a Lua reload.

Counter plate fills 10 % of EVE's shield at a perfect parry, once a second. From the first step of node 2 on a perfect
dodge does it too: a tenth of what a parry gives for each step. With the mastery it also puts `SBOClass_Riposte` on her:
up to 50 % less damage for 5 s. A hit that reaches her starts `SBOClass_RiposteEnd`, which ends it 0.1 s later. So it
cuts one hit and what lands with it. It counts in the 60 % below.

Stand together makes EVE take 8 % less damage, 16 % with all its steps. It is part of the sum `guard`. A ring at her
feet shows it at the start of a fight: when an enemy comes within 15 m after 30 s with none. In a Coop session it works
on the player's own EVE alone.

Last plate sends out a blast when EVE's shield falls to 0, once in 45 s. `SBOClass_PlateBlast` throws the enemies within
6 m back with the two rows of her Pulse Grenade. An enemy that the grenade cannot throw back stands.

- With node 2 `SBOClass_PlateStunArea` comes with it: up to 1.5 s of stun, 0.75 s for an elite. A boss is not stunned.
  With the tenth step it loses 1 balance, none within 10 s after Guard slam hit it.
- The mastery fills the shield at the break, once in 90 s by a clock of its own.
- While EVE is down or in a cutscene a break does nothing and starts neither clock.

Surrounded makes EVE take 5 % less damage for each enemy within 8 m, 20 % at most. A boss counts as three. With the
mastery each of them also adds up to 3 % to her sword and gun damage, 15 % at most. They are parts of the sums `guard`
and `power`. The native part names the enemies near her, the 12 nearest at most. The light comes when the cut reaches
its top, once in 10 s.

Chain reaction makes every active skill of the Descender ready 2 s sooner at a kill, 3 s with node 1. Each 5 % of its
max HP that a boss loses counts as a kill, once in 10 s. With the tenth step of node 2 a boss's broken shield counts
too. The mastery gives 80 Burst with it. The buttons of all four skills then show SB's own countdown for 3 s at most.

Executioner marks an enemy that EVE hits while it has less than 30 % of its max HP. For 0.5 s such an enemy takes 20 %
more damage, 40 % with all steps. Each hit starts that time anew. The hit that puts the mark on deals more too: the
game marks the enemy before it works out the damage.

- The mark lets other players' hits deal more too. It works only in the game that runs the enemy.
- An enemy that SB holds at 90 % less damage or more gets none, as a boss before its phase changes.
- Challenge's mark and this one never add up. With both on one enemy the last one counts.
- No trigger tells of a mark. The light comes when EVE kills an enemy.

Momentum raises EVE's attack by 50 % for her next hit after a perfect parry or dodge, once a second. It waits 10 s for
that hit. It ends 0.1 s after the hit, so a swing that reaches several enemies is stronger for each of them. With the
tenth step of node 2 it counts for two hits: `SBOClass_MomentumTwo` ends in `SBOClass_Momentum`.

Blood rush heals 3 % of max HP at a kill, 4 % with node 1. Each 5 % of its max HP that a boss loses counts as a kill,
once in 10 s. With node 2 an elite or a boss that EVE kills heals another 6 %. With the mastery a heal at full HP fills
the shield instead.

Rhythm gives 100 Burst at a perfect parry or dodge, once a second. Node 1 makes it 130, the mastery 200. With node 2 it
heals 2 % of max HP too. The limit of 400 Burst in 10 s holds for it.

Quick hands makes every active skill of the Tachyon ready 1 s sooner at a perfect parry or dodge, once a second. Node 1
makes it 1.5 s, the mastery 2.5 s. No skill starts within 3 s of its last start. With node 2 it gives 20 Beta too.

Flow counts EVE's hits, one every 0.4 s at most. Every fifth hit adds 3 % damage, 15 % at most. 10 s without a hit end
it, a pause not counted. A hit she takes ends it at once. With the tenth step of node 1 every fourth hit adds. With the tenth step of the
mastery a hit taken takes only half of the count.

- Shots do not count: the game starts no HitTarget chain for them. The damage it adds holds for shots too.
- The game sends that chain for a perfect dodge as well, so a perfect dodge counts as a hit.
- A hit that Afterimage stops counts as one taken. The game starts the same chain for it.
- The light comes when Flow reaches its most, once in 10 s.

Even keel raises EVE's damage by 10 % over 50 % HP. At 50 % and under it she takes 10 % less damage. With node 2 her
attacks are 5 % faster over 50 % HP. With the tenth step of the mastery all of it works at any HP. The light comes when
her HP cross 50 %, once in 5 s. They have to be 5 points past it first, so HP that go up and down there show no light.

- The passives run where the tools run (see [A tool used](#a-tool-used)). Anywhere else, with another class and after
  `sbo off` their rows are taken off EVE.
- Their cooldowns run on a clock of their own, as Field dressing's. A change of the class or of the save makes none
  ready sooner. A Lua reload does. A passive that cools down holds back no tool and no change of the class. Its own
  variant waits for it.
- They work on EVE alone. Nothing they give reaches a friend's EVE in a Coop session.

How a passive works:

1. Its rows with no end, the holders, stand on EVE. The native part reads the effects that run on her on its worker,
   every 50 ms while Lua polls `sbo_tool_burst`. `engine.lua` compares them every 250 ms with those the open passives
   need. A row that is missing in two passes is asked, then again every 2 s while it is still missing. That puts them
   back after a map change or a death. A row that should not run is ended by `SBOClass_PassiveEnd`, which ends every
   holder at once. The wanted ones come back with the next passes. After `sbo off` it is asked three times, 1 s apart.
2. A trigger comes with the same poll as a start on a Burst button. The export gives 1 to 4 results for a button, 5 to
   17 for a trigger and none for nothing. A fault of the Burst buttons does not stop the triggers. The names stand in
   `passives/list.lua`:

   | Results | Trigger | When |
   |---|---|---|
   | 5, 6 | `parry`, `dodge` | a perfect parry, a perfect dodge. A passive that waits for `just` gets the two together, once a second |
   | 7 | `kill` | EVE killed an enemy |
   | 8, 9 | `hit`, `hurt` | EVE hit an enemy, a hit reached EVE. Each once in 0.4 s |
   | 10 | `broken` | her shield fell to 0 |
   | 11, 12, 13 | `potion`, `sip`, `tumbler` | the potion, the small potion, the tumbler |
   | 14 | `wind` | Second wind healed her |
   | 15, 16 | `boss_share`, `boss_broken` | a boss lost 5 % of its max HP, once in 10 s. A boss's shield fell to 0 |
   | 17 | `elite` | the kill was an elite or a boss, beside `kill` |

3. A trigger runs the passives that wait for it. They may heal, fill the shield, give Burst or Beta (`give.lua`), put
   one of our rows on EVE, let the running effect of an active skill go on for longer or make an active skill ready
   sooner. The button of such a skill shows SB's own countdown for 3 s at most. After that it is locked with no number
   until our clock is over. An active skill may wait for a trigger too: its entry stands beside those of the passives.
4. What lasts is added up every 250 ms: less damage taken (`guard`), more sword and gun damage (`power`), more attack
   speed (`speed`), stronger heals (`heal`). Each sum is a row that is asked anew when its number changes. The sums
   are also written with no passive that adds to one while a skill of the class that cuts damage is open. Its limit
   holds that way.

The limits of the class design, for all passives of a class together:

| Limit | Where |
|---|---|
| 8 % of max HP a second. What Surge, Ricochet and Frenzy heal in that second counts. 40 % may wait its turn. Where her own rows make heals stronger, less is asked by that much | `give.lua` |
| 400 Burst in 10 s. The rest is lost. A Burst cost that a skill gives back whole is not cut. It counts in the 400 | `give.lua` |
| 60 % less damage taken. What Brace, Barrier, the Mending field, Purge, Revive, Challenge and Counter plate cut counts, also with no passive | `engine.lua` |
| no active skill again within 3 s of its last start | `tools/cooldown.lua` |

Second wind and Field dressing heal past the first one: each is a row of its own.

The status file's line `passive=on shield=<n>/<max> rows=<id,...> near=<tenths,...> state=<id,...>` stands behind the
`burst=` line. It has her shield, our rows on her and the enemies within 15 m, a boss with a `b`. Each enemy is the
distance to its side in tenths of a metre, rounded up: 7.81 m is `79`. `state` has the game's own rows on her that stun
her, throw her down, block her skills or hold her in a grab (`kStates` in `passives.h`), for Purge. The line is `passive=-` while nothing polls, `passive=unread` when EVE
cannot be read and `passive=off` after `sbo off`. An older native part has no such line. Then no passive runs and one log
line says so. Field dressing still does.

## The Burst buttons

With a class chosen, the game's own four Burst skill buttons start skills of the class, on the keyboard and on the pad.
The game takes the Burst. EVE keeps her own skill on every other button and on one whose class skill is closed. All
four are her own again within 250 ms with no class, after `sbo off` and wherever the tools are off (see [A tool
used](#a-tool-used)).

The Burst slots that show while R1 is held carry SBO's drawn icon of the class skill on that button, in place of
EVE's (`burst/hud_icons.lua`). SB's own rebuild of the slots puts its icon back. The next pass of 250 ms draws ours
again. A button with EVE's own skill shows SB's icon. Every slot shows SB's icon again after `sbo off`. Not tried in
the game yet.

| Class | Button 1 | Button 2 | Button 3 | Button 4 |
|---|---|---|---|---|
| Vitalist | `heal_pulse` 500 Burst, 12 s | `vital_strike` 600, 8 s | `purge` 400, 10 s, once opened | `revive` 1200, 60 s, once opened |
| Overseer | `mending_field` 600, 15 s | `sentry` 500, 12 s | her own | her own |
| Exoguard | `shield_boost` 500, 18 s | `brace` 400, 15 s | `challenge` 300, 12 s, once opened | `guard_slam` 600, 10 s, once opened |
| Mechanist | `barrier` 500, 15 s | `beta_battery` 500, 20 s | her own | her own |
| Descender | `shockwave` 500, 8 s | `ricochet` 500, 18 s | `drop_strike` 600, 10 s, once opened | `frenzy` 600, 20 s, once opened |
| Lancer | `scanner` 400, 15 s | `long_shot` 600, 10 s | her own | her own |
| Tachyon | `counter_window` 300, 15 s | `surge` 600, 20 s | `blink_strike` 500, 8 s, once opened | `afterimage` 400, 15 s, once opened |
| Beta Splicer | `stasis` 500, 15 s | `shield_breaker` 500, 10 s | `slow_field` 600, 18 s, once opened | her own |

The table has the numbers before any step. A skill does what the tool of the same name does, with the steps the player
bought. Vital strike is one heavy blow of 600 % that heals 15 % of max HP when it hits. It is
not on the wheel. EVE may act again 0.3 s after the blow. The skills that have rows in
`looks/list.lua` have a move of their own and glow in the colour of the class ([what a skill looks
like](#what-a-skill-looks-like)).

With the last step of its mastery the heal that is over full HP goes into the shield. `StrikeShield` fills the shield at
the hit. At each start of the skill Lua writes how much into that row (`tools/over.lua`): the 15 % of node 3 and the
part of the heal that finds no room, 100 % at most. Triage's stronger heal counts. It takes EVE's HP and her max shield
from the native status, read up to 0.5 s before. A hit on EVE between the press and the blow is not counted.

Purge ends the effects that hold EVE back: a knockdown, a block of her Beta and Burst skills, a stop of her shield's
refill and a stun by a hit. For 6 s she takes 25 % less damage. It is not on the wheel. Its cast starts the effects, so
they come with the press.

- A row of SB ends others by their flags. SB's own `FastGetup` ends the knockdown that way. Five rows have no flag:
  `BlockEnergySkill`, `BlockShieldRegen_PC`, `BlockShieldRegenWhenShieldZero_PC`, `M_HunchbackB_BlockShieldRegen` and
  `HitStun`. `tools/harm.lua` writes a flag of ours into each while EVE can use Purge or Field medic lets her potions end
  them. It writes None again where the
  tools are off, for another class and after `sbo off`. A flag that another mod wrote stays, with one log line.
- With node 5 no hit stuns her, throws her or knocks her down for up to 5 s. Her hit defence is 4 then. The hits of
  enemies go up to 3. A hit that adds levels of its own can still move her.
- The Burst that the mastery gives back comes in the pass after the start, through the passives' limit of 400 Burst in
  10 s. It is never more than half of what Purge cost.
- It starts while she is stunned, lies on the ground or gets up. The game refuses any skill then but one whose row has
  `bIgnoreBlockSkill`. Lua sets that field in the button's row for as long as the `passive=` line names such a state. It
  is up to 0.3 s late. In a grab and in the flight of a throw she cannot start it.
- It starts while her Burst skills are blocked too. The game refuses each one that costs Burst then. So its button costs
  0 while she has the 400 Burst for it. Lua takes them with `SBOClass_PurgePrice` once it started.

Revive heals EVE alone: 80 % of her max HP in six parts, one a second. It is not on the wheel. It costs 1,200 Burst and
is ready again after 60 s. Its `SBOClass_Revive` is a loop on EVE that puts `SBOClass_ReviveHeal` on her six times. Lua
writes a sixth of its time into the loop, so its six heals always come in the time that the class tree names. The row's
own life ends shortly before a seventh. It ends when EVE goes down. A deadly hit still kills her.

- With node 4 she takes 35 % less damage for 6 s, whatever the time of the heals. The rows of Purge and Revive may run
  together. They would cut 70 %. The passives' sum `guard` takes back what is over 60 %.
- With the mastery `SBOClass_ReviveNow` heals up to 100 % at the press, before the first of the six. They still come.

With the last step of its mastery nothing staggers EVE or knocks her down while Brace runs. Her hit defence is 4 then,
as with node 5 of Purge. The row refuses the effects of the knock-downs, throws and stuns too. A grab of a boss still
takes her.

Challenge turns every enemy within 12 m on EVE for 6 s and hurts none. It is not on the wheel. It is a skill of its own
like Vital strike with a blow that takes all enemies around her. A wall does not matter. With no enemy in reach nothing
starts.

- Each enemy keeps EVE as its target while `SBOClass_Dare` runs on it. Another player's hit does not take it away.
- She takes 10 % less damage for the same time, from every enemy. Together with Brace that can be 65 %. The passives'
  sum `guard` takes back what is over 60 %.
- With node 4 each enemy fills 5 % of her shield. With the mastery each one takes 20 % more damage from everyone. That
  mark ends on a boss as the Scanner's does.

Guard slam is a blow of 600 % on every enemy within 5 m. It is not on the wheel. It throws the enemies down.
No boss falls.

- The first four enemies fill 15 % of her shield each. The hit starts the four rows `SBOClass_Slam4` to `SBOClass_Slam1`
  for each enemy. Each starts only while the one before it runs, so one enemy fills one part. With node 3 three enemies
  fill 20 % each. It is 60 % at most at every step.
- Each step of the mastery adds 10 % attack. With the tenth each enemy loses 3 of its balance. The game counts whole
  points of balance only, so the other steps give none. An enemy that EVE's flash grenade cannot unbalance loses none.

Shockwave comes with EVE's blow, 0.38 s into her move. It stuns normal enemies for 1.5 s and elites for 0.75 s. No boss
is stunned: it loses 1 balance, once in 5 s.

- With the mastery every third Shockwave, from the wheel or from a button, brings `SBOClass_Cataclysm`: the same blast
  again, which takes 2 balance from each enemy, once in 10 s. `tools/use.lua` counts the starts. Another save or
  `sbo class ready` begins at one.
- One player takes 5 balance from a boss in 10 s at most this way. Each player's game counts alone, so two players can
  take more than 6 together.

With Ricochet's mastery each melee hit strikes the enemies near its target twice, the second time 0.2 s later
(`SBOClass_RicochetStorm`). Both jumps heal once node 5 has a step, 2.5 % of max HP a second at most.

Drop strike lifts EVE about 2.5 m off the ground and brings her down on the enemy she is locked on to, or on the nearest
one within 10 m. It is not on the wheel. The blow comes 0.8 s after the press and hits every enemy within 3 m with
800 %.

- It breaks 30 % of a shield first, 15 % of a boss's. The damage falls on what is left of it.
- With no enemy within 10 m the game refuses the press and takes no Burst. It shows nothing then.
- With node 3 it stuns. A boss loses 1 balance instead. Shockwave and it share a wait of 5 s for that.
- With the mastery an elite or a boss takes another 500 %. An enemy killed within 1.5 s of the press gives back the
  Burst and makes the skill ready, once a use. The 3 s of `Cooldown.AGAIN` still run.

Frenzy runs for 8 s. It is not on the wheel. Each hit of EVE's, at most one every 0.4 s, raises her attack by 2 %
for 10 s, 20 % at most. The end of Frenzy takes all of it away.

- With node 4 such a hit heals 1 % of max HP, 2.5 % a second at most.
- With the mastery each enemy she kills makes it 2 s longer, 20 s in all at most. The attack she gained stays then.
- It may start again while it runs. That start begins its time anew.

Counter window runs for 8 s. EVE has 0.1 s more for a perfect parry and a perfect dodge. While it runs a perfect parry
takes 2 balance from the attacker, not 1.

- SB starts a step of its own at a perfect parry or dodge and applies that step's result to the attacker alone.
  `tools/tachyon.lua` writes `SBOClass_ParryResult` into `SkillResultAlias` of the live step while the skill runs. The
  shipped name stands there again within 0.25 s of its end, when EVE goes down, on another map, after `sbo off` and
  after a Lua reload. A name that another mod wrote stays, with one log line.
- With node 4 a perfect dodge takes 1 balance. SB has six steps for it: with and without a lock-on, each for EVE, for
  Tachy Mode and for her fusion form. With node 5 a perfect parry strikes the attacker for 150 % of EVE's attack.
- With the mastery a perfect parry takes 3 balance and the skill runs 1 s longer, 20 s in all at most. Lua writes the
  time left into `SBOClass_Counter` and asks the row again. Her body glows for a moment then.
- What the skill adds takes 6 balance in 10 s at most. After that a perfect parry is EVE's own again until those 10 s
  are over. With node 5 it still strikes back: `tools/tachyon.lua` writes 0 into `SBOClass_CounterBalance` meanwhile.
- The parry of Tachy Mode takes no balance in the game. It stays so.

Surge runs for 10 s. EVE has 15 % more attack and each hit heals her by 1.5 % of max HP, at most every 0.4 s.

- With the first step of the mastery `SBOClass_SurgeSpeed` runs beside it. It makes her attacks faster, by 15 % with all
  ten steps.
- With the tenth step each kill and each perfect parry makes both rows 1 s longer, 20 s in all at most. A hit that takes
  5 % of a boss's HP counts as a kill. The shield of node 4 comes once a use.

Blink strike takes EVE to the enemy she is locked on to, or to the nearest one within 15 m. She is gone from 0.3 to
0.5 s after the press, then stands at the enemy. The blow of 500 % comes 0.75 s after the press. It is not on the wheel.

- With no enemy within 15 m the game refuses the press and takes no Burst. It shows nothing then. It does the same
  while EVE is locked on to an enemy that is farther away, even with another one near.
- With the tenth step of node 4 she lands behind the enemy. `burst/slots.lua` then writes `SBOClass_BlinkVanish` as the
  skill's first step. Before that step the skill has `SBOClass_BlinkCast`.
- Node 4 raises the chance of a critical hit for the skill's own blows alone, by 100 points with all ten steps.
- With the mastery she goes on to a second and a third enemy within the skill's reach, once a blow landed. Each takes
  the whole 500 %. With no other enemy near she strikes the first one twice more for half each. She strikes three times
  at most.
- Nobody can stop her with a light hit from the press on. She takes the damage.

Afterimage waits 6 s for a hit on EVE. She slips 1.3 m aside at the press. It is not on the wheel. The first hit takes
no HP and no shield and does not stagger her. It stuns the attacker for 2 s, an elite for 1 s. A boss is not stunned. It
loses 1 balance, once in 5 s. The hit uses the skill up.

- While it waits EVE loses no HP to poison, a fall or a field either. These are no hits, so they do not use it up. The
  game has no state that stops one hit alone.
- It ends 0.02 s after the hit. A second hit in that time is stopped too, as the pellets of one shot are.
- A perfect parry, a perfect dodge and a guard do not use it up.
- With the tenth step of node 5 it stops a second hit. Both hits must come within the time of the first press.
- With the mastery each stopped hit strikes the attacker back, once in 0.4 s.
- It may take 2 balance from a boss. So `tools/tachyon.lua` leaves 4 of its 6 in 10 s to Counter window while Afterimage
  ran in that time.

- A button takes the Burst with no enemy near, as EVE's own Burst skills do. Drop strike and Blink strike
  refuse there. So does the wheel.
- Both ways share one clock a skill. A start from a button adds the button's cooldown. A use from the wheel adds the
  wheel's. The button refuses and takes no Burst while the skill owes more than its spare charge. The wheel waits until
  the skill owes nothing.
- A skill with two charges can start while it owes one cooldown or less. Each cooldown gives one charge back.
- No skill starts again within 3 s of its last start, whoever started it (`Cooldown.AGAIN`).
- Sentry, Shield boost, Barrier, Scanner and Stasis may start again while they run: their rows replace themselves. Every
  other skill waits until its effect ended plus 0.5 s. The game would refuse it or add it up.
- Where the story has not opened the Burst gauge yet, a class opens it. It stays open until the next load, also with no
  class.
- A use in a fight gives 2 XP, from a button or from the wheel.

`burst/slots.lua` writes the live rows. In SkillCommandTable the button's row gets `SkillAlias` = `SBOClass_Burst<n>`
and `SkillPriorityAlias` = None. A skill that `Skills.ROW` in `burst/skills.lua` names has a row of its own there, as
`SBOClass_VitalStrike`. A button whose `SkillAlias` starts with `SBOClass_` is known as ours, also after a Lua reload.

The skill's SkillTable row is written before the button points at it. `FirstSkillActiveAlias` of `SBOClass_Burst<n>` is
the skill's first step, its cast. `Skills.CAST` names it. A skill without one has `SBOClass_BurstCast`. The game reads
that field at each start, so skills that share a button's row can have a look each.

`CoolTime` is the cooldown with the steps bought, or 3 s for a skill with two charges or one that an open passive may
make ready sooner. `UseEnergyAmount` is the Burst. While the skill may not start on the shared clock the amount is
1,000,000, which the game refuses. `bIgnoreBlockSkill` is true for Purge in a stun and false for every other skill. The
game's own cooldown is not enough: it can lose track when EVE's stance starts anew, as after a guard. A look every 2 s
repairs the rows. A command row that another mod changed is left alone, with one log line.

`SBOClass_Burst1` to `4` are an animation with no blow. The effect comes from Lua. The native part
(`native/src/fight/classes/burst/burst.h`) reads the four cooldowns through SB's own `FUN_141a511d0` each frame while
Lua polls `sbo_tool_burst`. The same poll gives the triggers of the [passives](#the-passives). A start is a jump of a
cooldown to nearly its whole `CoolTime`. `burst/watch.lua` then calls `use.burst`, which puts the tool's row on EVE. If
the skill cannot start by then, as when EVE went down in that moment, the Burst is gone and one log line says why. The
status file's line `burst=<gauge>/<max> open=<0|1> cool=<a>,<b>,<c>,<d>` has the gauge and the four cooldowns in
seconds, `-` for a command that gives none. EVE's HP follow as `hp=<HP>/<max HP>`, for
[Field dressing](#field-dressing) and the passives. It is `burst=-` with the HP while nothing polls, `burst=fault` with
the HP after a fault and `burst=off` after `sbo off`. After a fault every button is EVE's own until the game restarts.
The wheel and the passives work on.

While one button is the class's and that line says `open=0`, Lua puts SB's row `Eve_ModeOpen_Burst_Eff` (8000404) on
EVE, every 2 s at most and not while she is down or in a cutscene.

## How it works

| File | Job |
|---|---|
| `fight/classes/classes.lua` | the classes and the 16 tools of the wheel, data only: the EffectTable row of each tool, the wheel's cooldown, how long it runs, the range within which it needs an enemy |
| `fight/classes/choice.lua` | the class of one save: its file, its state, the choice and why it is refused |
| `fight/classes/ui/page.lua` | the class page |
| `fight/classes/ui/steps_page.lua` | the class tree page: its rows, what a node does and gives, the words of a refusal |
| `fight/classes/ui/art.lua` | the art of the two screens: SB's textures and the drawings of the mod folder, data only |
| `fight/classes/ui/pictures.lua` | reads those drawings, one a call |
| `fight/classes/ui/shell.lua` | what the two screens share: the background, the frames, the hints, the fades, the input and the guards |
| `fight/classes/ui/choice/model.lua` | the class screen's focus, its buttons, the choice, the respec's question and the words |
| `fight/classes/ui/choice/view.lua` | the class screen drawn with the kit |
| `fight/classes/ui/tree/layout.lua` | the class tree's places: the lanes, the nodes in a lane, the moves of the focus |
| `fight/classes/ui/tree/model.lua` | the class tree's lanes, the state of each node, the tiers, the panel's words and the buys, over `store.lua` |
| `fight/classes/ui/tree/view.lua` | the class tree drawn with the kit: its base group and one group a lane |
| `fight/classes/trainer/talk.lua` | Lieutenant Aria's talk: the sets, the choice list, the picks, the wait for her class screen or the class tree |
| `fight/classes/trainer/voice.lua` | her talk's waves played as 2D sounds, one at a time; logs the step that failed |
| `fight/classes/trainer/gestures.lua` | her gestures while she speaks, SB's own talk clips of EVE in the realm AnimBP's slot |
| `fight/classes/trainer/lengths.lua` | each wave's length in seconds, written by `tools/classes/aria_voice/build.py` |
| `fight/classes/trainer/ground/ground.lua` | her training ground: the props, their places, the lights, when it stands |
| `fight/classes/trainer/ground/game.lua` | the engine calls of the training ground |
| `fight/classes/ui/talk_box.lua` | her talk drawn with the kit: the line, the list, the input, the hover, the guards |
| `fight/classes/ui/wheel.lua` | the class wheel's pages on the kit's wheel (`ui/kit/wheel.lua`) and what a choice does |
| `fight/classes/commands.lua` | `sbo class` |
| `fight/classes/tools/cooldown.lua` | the seconds each skill owes, those its effect runs (a running one can go on for longer) and those until it may start again |
| `fight/classes/tools/use.lua` | a skill used from the wheel or a button: the checks, the tier band, the effect put on EVE, the charges |
| `fight/classes/tools/over.lua` | how much of the shield the hit of Vital strike fills |
| `fight/classes/tools/tachyon.lua` | what a perfect parry or dodge does while Counter window runs, the seconds that Counter window and Surge get added |
| `fight/classes/tools/harm.lua` | the flags in SB's rows by which Purge and Field medic find what they end |
| `fight/classes/looks/list.lua` | [the look](#what-a-skill-looks-like) of each active skill of the four starter classes and the light of a passive, data only |
| `fight/classes/looks/shows.lua` | builds the shows of the class played in memory, writes them into the live rows and puts the game's shows back |
| `fight/classes/looks/lights.lua` | the lights of a skill on EVE, from their times to their ends |
| `fight/classes/passives/list.lua` | the passives and the actives that a trigger changes, their triggers and their rows, data only |
| `fight/classes/passives/engine.lua` | runs the passives and Field dressing: their rows on EVE, the triggers, the sums, their cooldowns, the end after `sbo off` |
| `fight/classes/passives/give.lua` | the HP, the shield, the Burst and the Beta that a passive gives, within the limits |
| `fight/classes/burst/skills.lua` | the skill of each Burst button by class, a skill's own row or first step, the skills with no button, the four command rows as shipped, data only |
| `fight/classes/burst/slots.lua` | the four Burst buttons pointed at the class's skills and put back |
| `fight/classes/burst/watch.lua` | the start of a skill on a Burst button, the closed gauge opened |
| `fight/classes/progress/skill_nodes.lua` | every skill: its Burst, its button's cooldown, its numbers with the table fields that hold them, its nodes. Data only |
| `fight/classes/progress/skill_variants.lua` | the variant of every skill: what it does to the skill's numbers. Data only |
| `fight/classes/progress/steps.lua` | what the steps bought and a variant make of a skill, what a step and a variant cost, why a step cannot be bought |
| `fight/classes/progress/store.lua` | the XP, the steps and the variants of one save: the file, the limits, a purchase |
| `fight/classes/progress/xp.lua` | the XP read from the Beta Seeds ledger, the story missions and the skills used, the notice that a step can be bought |
| `fight/classes/rows/list.lua` | the skills' table rows as the native part writes them, for the read-back |
| `fight/classes/rows/rows.lua` | asks for the rows at the title and reads them back |
| `fight/classes/rows/live.lua` | writes the numbers of the steps bought into the live rows. How a number and a name are written there |
| `fight/classes/wheel/button.lua` | the grenade button: asks the native part for it, polls the hold each frame, reads the grenades and the locked enemy's distance |
| `fight/classes/wheel/keys.lua` | the player's buttons of the grenade action, read from the game's input settings |
| `fight/classes/wiring.lua` | the save's key, the two files, where the tools are off, what the skills read of other modules (the grade points of `world.raids` among them), the test words' state, the exports `classes`, `classes_page`, `class_tree_page` and `class_rows` |
| `native/src/fight/classes/classes_rows.h` | the rows: the `classes` batch |
| `native/src/fight/classes/wheel/hold.h` | the detour's bytes, the game's checks it repeats and the hold from the ask to the release |
| `native/src/fight/classes/wheel/grenade.h` | the list of the grenades carried and the guard of a choice |
| `native/src/fight/classes/wheel/lock.h` | the distance to the enemy EVE is locked on to |
| `native/src/fight/classes/wheel_game.inc`, `wheel_worker.inc` | the game thread's and the worker's side of the three |
| `native/src/fight/classes/burst/burst.h`, `burst_game.inc` | the start of a Burst skill, the gauge, the `burst=` line |
| `native/src/fight/classes/passives/passives.h`, `passives_worker.inc` | the effects that run on EVE, the triggers, the enemies near her, the `passive=` line |

The choice is one line, `v1 class=<class|none>`, in `sbo-class-<SteamID>-<coop index>.txt` in the mod's folder. A
missing file, another version or an unknown class means no class. The file is read once when the save changes. A
[replay save](../story/replay.md) has the class, the XP and the steps of the coop save it was made from: both files go
by that save's index. One made from a save SBO cannot tell has no class.

`M.classes.state()` gives the class's word, or nil. Off a coop save, in Online, before the Steam link and after `sbo
off` it gives nil and why. On a coop save its third answer is the save's key. `M.classes.pick(id)` gives true, or
false and why. A choice is refused while a skill of the class cools down or its effect runs, with the seconds left. It
is also refused while an enemy within 30 m fights EVE.

## With the rifle out

Every class skill runs with SBO's rifle out ([Gun mode](gunmode.md)): the wheel and its tools, the Burst buttons and
Field dressing (Schizo, 15 December). Before that the rifle turned them all off. That bar came with the console tools
on 13 December (94f9120b1), before the wheel and the Burst buttons existed. No log, test or Ghidra read asked for it.
`sbo class rifle off` puts it back until `sbo class rifle on` or a Lua reload.

- The tools and Field dressing put an effect row on EVE (`core/effect.lua`). No skill of hers starts, so the rifle stays
  in her hands.
- The class wheel opens on the held grenade button with the rifle at low ready, on the pad and on the keyboard. In
  firing mode (RMB or LT held) the game opens no grenade wheel. SB's `FUN_141e34d00` returns while EVE's character has
  1 at `+0x27b0`, her drone aim, and the object of `FUN_142321b70` has its byte at `+0xaf0` set. `FUN_141a8d1c0` sets
  `+0x27b0` and shows `UI_GetNotice_Cancel_ActiveTpsMode` when it leaves 1. Gun mode's firing mode is that aim
  (`gun_fire=native`, the default). `wheel/hold.h` makes the same check, so the button stays the game's there. Let go
  of RMB or LT, then hold the grenade button.
- While the wheel is up it holds the game's input, as without the rifle. Q, E, the mouse buttons, LB, RB, A and B go to
  the wheel. Gun mode reads its keys through the player controller (`fight/gunmode/input.lua`), which hears none of
  them then. A click uses a tool and fires no round. A right click turns the page and does not aim.
- The Burst buttons are R1 with a face button on a pad and the game's own Burst keys on the keyboard. Gun mode masks no
  Beta or Burst action, unless the player bound one to B or, past the second skill, to Triangle: those are the rifle's
  reload keys. Triangle with L1 or R1 held is a skill, not a reload (`keep_actions` and `skill_mods` in
  `fight/gunmode/config.lua`). A class skill on a button plays the cast of EVE's MeleeCombatBuff
  (`P_Eve_Sword_Burst_MeleeCombatBuff1_1_Cast1`), which gun mode counts as a sword move (`_Burst_` in
  `fight/gunmode/clip.lua`). Her sword replaces the rifle for that cast. The rifle comes back after it. In firing mode
  R1 or L1 with Circle is a dodge of the game's aim. Start a Burst skill at low ready.

## Long shot's drone shot

The Lancer's gun is EVE's drone. Long shot fires its missile (Schizo, 15 December). Before that the nearest enemy
within 40 m took 7 x attack after 1 s with nothing seen. `sbo class drone off` puts that back until `sbo class drone on`
or a Lua reload. This is the switch for the game test: nothing of it has run in game yet.

- The wheel and a Burst button ask `SBOClass_DroneShot` (9101236), or `SBOClass_DroneShotLock` (9101237) on the enemy
  EVE is locked on to, in place of `SBOClass_LongShot` and `SBOClass_LongShotLock` (`shot` in `classes.lua`,
  `tools/use.lua`). Each is Long shot's row with its wait, its range and its filter. It puts nothing on the enemy
  itself. It names a projectile and the filter of its targets.
- SB's `0x141bd3e60`, called by `0x141bc8d40` once the wait is over, makes one projectile for each target of
  `ActiveProjectileTargetFilterAlias` (+0x54c): `ActiveProjectileAlias` (+0x554), from the effect's actor (EVE) to the
  target. SB's own `P_Protector_Crowd2_1` fires the Crowd exospine's shots this way.
- The projectile `SBOClass_DroneMissile` (ProjectileTable 9102401) copies `P_Eve_Gun_ShootMissile1_Projectile1`, the
  missile of EVE's drone gun: a guided missile that follows the enemy, 2,000 to 6,000 cm/s, 3 s at
  most. The normal shot is a straight slug at 20,000 cm/s. The missile looks unlike it and flies long enough to be
  seen: about 1.2 s over 40 m in a straight line.
- Its hit result `SBOClass_DroneShotHit` (SkillResultTable 9102202) copies the missile's own hit: its show, its 0.2 s
  stun and its push. On the enemy it starts `SBOClass_LongShotHit` (Long shot's 7 x attack) and SB's
  `M_Common_HitProjectileCheck`. It leaves out the gun's damage (`SkillDamage_EveRange`), `Check_Dialogue` and the
  exospines' gun effects on EVE, so the hit deals Long shot's numbers alone.
- The steps reach the drone shot as they reach Long shot: the hit (`LongShotHit`), the range (the filters `One4000`
  and `Lock4000`, which both rows name for their targets) and the wait (`StartDelayTime` of all four rows). Snap shot
  fires at once. Two charges fire two missiles.
- No projectile row starts at EVE's drone body. `ESBProjectileTarget` has `MainActor`, `OtherActor`,
  `SkillTargetLocation`, `InputTransform`, `SetLocation` and `StartToDestDirection`. The missile leaves EVE's gun
  socket `SC_GunShoot`, where the drone sits as her gun.
- The damage comes when the missile arrives, about 1.2 s after the wait at 40 m. A missile that hits nothing within its
  3 s deals nothing.
- The Lancer's Reload passive (design 3.6) is not built: no skill gives back gun or drone ammo yet.

## A tool used

`M.classes.use(i)` uses tool `i` of the wheel. It gives true, or false, why and the seconds left. A refusal is said on
screen in the menu's words, asks nothing of the game and starts no cooldown. The checks, in order:

1. A class is chosen on a coop save, out of Online. The skills' rows are in.
2. No race, no match lobby (score attack, the Doro races, PvP), not in the SBO lobby, no `sbo pvp`.
3. EVE is not on the bike. After `sbo class rifle off` SBO's rifle is put away too.
4. The skill is open. It is ready, its own effect has ended and 1 s has passed since another one.
5. EVE is in the world and alive, with no warp or respawn under way and no cutscene: the status line's `theater=` names
   none and no level sequence holds her.
6. For a tool with a range, a living enemy within that range plus 3 m. The steps can make the range longer. The enemy
   need not have seen EVE. SB measures to an enemy's side, up to 2.91 m from its middle. The look is `core/player.lua`'s
   `enemy`: one list of the characters, once a use.

The game starts a skill from a Burst button itself, so `use.burst` checks only 1, 2, 3 and 5. A skill that still owes is
kept shut by its price (see [The Burst buttons](#the-burst-buttons)).

Scanner, Long shot and Stasis take the enemy EVE is locked on to when it is within their range, else the nearest one.
`sbo_tool_lock` gives the metres to its side at that moment. Each of the three has a second row (`SBOClass_...Lock`)
whose target filter takes the locked enemy alone. SB's wall test still holds: a locked enemy behind a wall is not hit.
Long shot picks its target after its 1 s, so a lock let go meanwhile makes it miss. Sentry always takes the nearest.

Then `core/effect.lua` puts the skill's row on EVE and its cooldown starts. The rows that its steps add (`also` in
`skill_nodes.lua`) follow at once. They start no cooldown. The skills run alone, in a Coop session, in raids, among world
tiers' enemies, in Survival Protocol and in Night Operation.

`main/pass.lua` runs `M.classes.tick` every 250 ms. It takes the time of the pass off each skill's seconds while the
game is not paused. A shop or a dialogue choice counts as a pause, since the shared pause read takes the game's mouse
cursor for one. The cooldowns stand still there while a skill's effect runs on. A pass that comes late, as after a map
load, counts as 1 s. There is no world clock in it, so a new map changes nothing. The cooldowns are not saved. A Lua
reload or another save makes every skill ready.

Stasis and the slow field have a row for each tier band: a for tiers 0 to 2, b for 3 and 4, c for 5 and 6. The band comes
from the highest of four tiers: the difficulty tier the enemies fight at and world tiers' enemies within 30 m
(`M.tiers.near(30)`, among the 4 nearest), the raid boss that is up (`M.raid.tier()`) and the Survival Protocol run
(`M.sp_party.tier()`). A run whose tier is not read gives c.

## XP and steps

A class has XP on each coop save. It spends them on the steps of its nodes and on opening its closed skills. There are
no levels, no points and no reset. Beta Seeds buy none of it.

| Where the XP comes from | XP | Counts for the day |
|---|---|---|
| A raid zone or arena boss | 100 x its tier or the player's, the lower one. A fifth of it for a boss two or more tiers below the player | yes |
| A Survival Protocol run, world tier kills | 10 for each Beta Seed paid | yes |
| A class skill used while an enemy within 30 m fights | 2, at most 200 a day | yes |
| A story mission done at the [difficulty](../story/escalation.md) tier | 400 x the tier, once for each mission and tier | no |

The XP of a day has a limit for all classes together. It goes by the difficulty tier:

| Difficulty | Dawn (1) | Dusk (2) | Eclipse (3) | Abyss (4) | Void (5) | Extinction (6) |
|---|---|---|---|---|---|---|
| XP a day | 3,000 | 4,000 | 5,000 | 6,000 | 7,000 | 8,000 |

Every coop save has a tier from its first moment. A fresh save is on Dawn. It has 3,000 XP a day. Its first story run
pays 400 XP a mission. Two steps of each node can be bought. A raid kill pays 100 XP there.

- A class holds 25,000 XP at most until tier 6. What is over it is lost and does not count for the day.
- A class that earned less than half of the best one's XP and less than 223,000 gets 3 times the XP. The day counts them
  before that bonus.
- `xp.lua` reads the Beta Seeds ledger every 10 s through `M.sp_raid.keys('')`. Each line counts once, for the class
  chosen at that moment. With no class its XP is lost.
- The file keeps the highest tier and count of missions that was paid. A tier that rose also pays what was left of the
  tiers before it. Missions done before the file existed are paid once. With no class chosen the missions wait. A tier
  has 15 story missions. The next tier opens after 13 clears (missions 1 to 12 and one finale), so a tier passed since
  pays 13 missions at most. A finale played at that tier after it rose is not paid. The file does not say how many
  missions a tier had when it was written, so a paid count from when it had 13 or 14 stays as it is. Matrix 11 counted as
  one mission then, so its two new parts are paid once after the update. The escalation file moved from 14 missions can
  count fewer missions done than were paid. Those pay nothing until the count passes the paid one.
- Skill XP waits in memory for the next write, 30 s after the last one at most. It goes to the class that used the
  skill, also when another one was chosen since. Nothing is read or written in a frame.
- While the difficulty file does not read or `story.escalation` is off, nothing counts. The ledger's lines and the
  missions wait.
- A full day is said on screen. So is the moment when the class has enough XP for a step it could not buy before.

A step is bought one at a time. A skill on a button has six nodes, a passive has three. The last one is the skill's
mastery. Every node of an open skill sells steps from the first difficulty tier on, in any order. The tier caps how many
of a node's ten steps can be bought:

| Difficulty | Dawn (1) | Dusk (2) | Eclipse (3) | Abyss (4) | Void (5) | Extinction (6) |
|---|---|---|---|---|---|---|
| Steps of each node | 2 | 4 | 5 | 7 | 9 | 10 |

Steps bought past a cap stay, as from a file written when each node had a tier of its own.

The SBO server does not have this table yet. `stepsPrice` in its `api/src/class_rules.ts` still wants every step of the
node before and a tier for each node. In Online it refuses most of the steps that the tree sells below tier 6. The mod
then says so and reads the class record again. The server needs the table before the class tree is used in Online.

| Node | XP a step | XP of the node |
|---|---|---|
| 1, 2 | 500 | 5,000 |
| 3 | 1,000 | 10,000 |
| 4 | 800 | 8,000 |
| 5 | 1,600 | 16,000 |
| a passive's 1 | 300 | 3,000 |
| a passive's 2 | 600 | 6,000 |
| mastery | 3,000, then 1,000 more each: 12,000 for the tenth | 75,000 |

Opening a skill needs no tier. The first one opened costs 1,000 XP, the second 2,000. Passives cost 1,000, 1,500, 2,500
and 3,000, counted apart.

### The nodes

A step moves each number of its node a tenth of the way. Heal pulse at node 2 goes from 35 % to 45 %, 1 % a step. Two
nodes that raise the same number each add their own part, so the order they are bought in changes nothing. An effect
that the node adds starts with the first step at a tenth of its strength.

Some nodes cannot be split, as a second charge. They are fillers: each of their first nine steps makes one number of the
skill 1 % larger. The tenth step gives the node. Two fillers of one skill add up to 18 %. A node that raises a number
can bring more with its tenth step too. The class tree says both then.

Some nodes sell nine steps or none, since their last part does not exist yet. The page says "Later" there.

The table has each number after its node. "Base" is the Burst, the button's cooldown and what the skill does with no
step. "+1 % heal" marks a filler and the number it raises. "(9)" marks a node that sells nine steps, with the value its
tenth would reach.

| Skill | Base | Node 1 | Node 2 | Node 3 | Node 4 | Node 5 | Mastery |
|---|---|---|---|---|---|---|---|
| Heal pulse | 500, 12 s. Heals 35 % | 9 s | heals 45 % | fills 40 % of the shield | heals 15 % more after 5 s | +1 % heal, then two charges | heals 100 %, then HP stays above 0 for 5 s |
| Vital strike | 600, 8 s. 600 % attack, heals 15 % | 6 s | heals 20 % | fills 15 % of the shield | 750 % attack | 450 Burst | heals 40 %, then what is over full HP fills the shield |
| Purge | 400, 10 s. 6 s, 25 % less damage | 8 s | 9 s long | heals 10 % | 35 % less | no hit moves her for 5 s | gives 200 Burst back |
| Revive | 1200, 60 s. Heals 80 % in 6 s | 50 s | in 4 s | heals 100 % | 35 % less damage for 6 s | 900 Burst | heals 100 % at once too |
| Mending field | 600, 15 s. Heals 5 % a second in 4 m | 12 s | fills 40 % of the shield | 6 m | 10 % less damage inside | +1 % heal, then two charges | heals 7.5 % a second (9) |
| Sentry | 500, 12 s. 12 s, 50 % attack each second | 10 s | 16 s long | 70 % attack | a hit each 0.7 s | +1 % damage, then two sentries | +1 % damage (9) |
| Shield boost | 500, 18 s. 15 s, 50 % more max shield | 15 s | 20 s long | 75 % more | fills all of the shield again after 8 s | 400 Burst | fills 5 % a second |
| Brace | 400, 15 s. 8 s, 35 % less damage | 13 s | 10 s long | 45 % less | fills 40 % of the shield | +1 % time, then two charges | 20 % more attack, then nothing staggers EVE or knocks her down while it runs |
| Challenge | 300, 12 s. 6 s, enemies in 12 m turn on EVE, 10 % less damage | 10 s | 16 m | 8 s long | fills 5 % of the shield for each enemy | 20 % less damage | each enemy takes 20 % more damage |
| Guard slam | 600, 10 s. 600 % attack within 5 m, 15 % of the shield for each of four enemies | 8 s | 750 % attack | 20 % of the shield for each of three enemies | 7 m | 450 Burst | 850 % attack. The tenth step: takes 3 balance from each enemy |
| Barrier | 500, 15 s. 10 s, 30 % less damage from shots | 12 s | 14 s long | 15 % less from all damage too | fills 40 % of the shield | +1 % time, then enemies within 6 m 30 % slower | 30 % less from all damage |
| Beta battery | 500, 20 s. 300 Beta | 17 s | 400 Beta | heals 10 % | fills 40 % of the shield | +1 % Beta, then two charges | +1 % Beta (9) |
| Shockwave | 500, 8 s. 450 % attack in 6 m, stuns 1.5 s, an elite 0.75 s, takes 1 balance from a boss | 6 s | 600 % attack | 9 m | strikes again after 2 s, 600 % attack | +1 % damage, then two charges | +1 % damage, then every third one hits twice and takes 2 balance |
| Ricochet | 500, 18 s. 10 s, 35 % attack in 6 m | 15 s | 14 s long | 50 % attack | 9 m | a hit heals 0.5 % | +1 % damage, then every hit jumps twice |
| Drop strike | 600, 10 s. 800 % attack within 3 m, breaks 30 % of a shield, 15 % of a boss's | 8 s | 1,000 % attack | stuns 1.5 s, an elite 0.75 s, takes 1 balance from a boss | 45 % of a shield, 22.5 % of a boss's | 450 Burst | 500 % more attack on an elite or a boss, then a kill gives back its Burst and it is ready again |
| Frenzy | 600, 20 s. 8 s, each hit 2 % more attack, 20 % at most | 17 s | 11 s long | 3 % a hit, 30 % at most | a hit heals 1 % | attacks 10 % faster | a kill makes it 2 s longer, 20 s at most |
| Scanner | 400, 15 s. 10 s, the enemy takes 26 % more damage | 12 s | 14 s long | 35 % more | +1 % time, then a second enemy | 300 Burst | 45 % more (9) |
| Long shot | 600, 10 s. 700 % attack after 1 s, up to 40 m | 8 s | 900 % attack | after 0.4 s | 60 m | +1 % damage, then two charges | later |
| Counter window | 300, 15 s. 8 s, the window 0.1 s longer, a perfect parry takes 2 balance | 13 s | 11 s long | 0.14 s longer | +1 % time, then a perfect dodge takes 1 balance | a perfect parry strikes back for 150 % attack | +1 % time, then a perfect parry takes 3 balance and adds 1 s, 20 s at most |
| Surge | 600, 20 s. 10 s, 15 % more attack, a hit heals 1.5 % | 17 s | 13 s long | 25 % more attack | fills 40 % of the shield | a hit heals 2 % | 15 % attack speed, then a kill or a perfect parry adds 1 s, 20 s at most |
| Blink strike | 500, 8 s. 500 % attack, 15 m | 6 s | 650 % attack | 20 m | a critical hit is 100 points more likely, then she lands behind the enemy | +1 % damage, then two charges | +1 % damage, then three enemies, or a lone one three times |
| Afterimage | 400, 15 s. 6 s, the next hit does nothing and stuns 2 s, an elite 1 s | 12 s | 8 s long | stuns 3 s, an elite 1.5 s | a stopped hit fills 20 % of the shield | +1 % time, then two hits | a stopped hit strikes back for 300 % attack |
| Stasis | 500, 15 s. The times of [its three bands](#the-skills-rows) | 12 s | 100 Beta | bands b and c as long as a and b | +1 % time, then a second enemy | +1 % time, then two charges | later |
| Shield breaker | 500, 10 s. 35 % of a shield, 20 % of a boss's, in 6 m | 8 s | 45 %, a boss 25 % | stuns 1.5 s, an elite 0.75 s | fills 40 % of the shield | 9 m | later |
| Slow field | 600, 18 s. 8, 6 or 4 s by band, in 9 m | 15 s | heals 10 % | 8, 8 or 6 s | later | 13.5 m | +1 % time (9) |

| Passive | Base | Node 1 | Node 2 | Mastery |
|---|---|---|---|---|
| Second wind | 240 s. Heals 45 % | heals 60 % | 180 s | 120 s (9) |
| Triage | heals 30 % stronger under 35 % HP | 40 % stronger | under 50 % HP | 50 % less damage for 3 s after such a heal |
| Good timing | a perfect parry or dodge heals 3 % | 4 % | 5 % | Heal pulse ready 2 s sooner too |
| Field medic | potions heal 20 % more | 30 % more | +1 % of that, then a potion ends blocks on skills and shield | +1 % of that, then every second potion is free |
| Counter plate | a perfect parry fills 10 % of the shield | 14 % | a perfect dodge does it too | 50 % less damage from the next hit, within 5 s |
| Stand together | 8 % less damage | 10 % | 12 % | 16 % |
| Last plate | 45 s. A blast within 6 m when the shield breaks | 35 s | stuns 1.5 s, an elite 0.75 s, takes 1 balance from a boss | fills the whole shield, every 90 s |
| Surrounded | 5 % less damage for each enemy within 8 m, 20 % at most | 6 %, 24 % at most | 10 m | 30 % at most, 3 % more damage for each enemy, 15 % at most |
| Chain reaction | a kill makes the active skills ready 2 s sooner | 3 s | +1 % of that, then a boss's broken shield counts as a kill | a kill gives 80 Burst |
| Executioner | an enemy under 30 % HP takes 20 % more damage | 25 % | under 40 % HP | 40 % |
| Momentum | the next hit within 10 s of a perfect parry or dodge 50 % stronger | 65 % | +1 % of that, then the next two hits | 100 % |
| Blood rush | a kill heals 3 % | 4 % | an elite or a boss heals 6 % more | +1 % of that, then what is over her max HP fills the shield |
| Rhythm | a perfect parry or dodge gives 100 Burst | 130 | heals 2 % too | 200 |
| Quick hands | a perfect parry or dodge makes the active skills ready 1 s sooner | 1.5 s | gives 20 Beta too | 2.5 s |
| Flow | every fifth hit adds 3 % damage, 15 % at most, for 10 s | +1 % of that, then every fourth hit | 21 % at most | 30 % at most, then a hit taken takes only half |
| Even keel | over 50 % HP 10 % more damage, else 10 % less damage taken | 12 % each | attacks 5 % faster over 50 % HP | 15 % each, then all of it at any HP |

All 41 skills sell 1,934 steps for 4,014,000 XP. `steps_test.lua` holds these limits at every step that is sold: no
button has a cooldown under 3 s. Healing over time and from hits gives 8 % of max HP a second at most. Revive is no such
heal: it is one heal in six parts, once in 50 s at most. The general damage cuts of one class are 60 % at most together.
Those of Purge and Revive make 70 %, those of Brace, Challenge and Counter plate 115 %. The engine holds them to 60
while they run together.

### The progress file

`sbo-class-progress-<SteamID>-<coop index>.txt` in the mod's folder:

```
v2 day=2026-12-14 got=1240 used=34 missions=2.5 last=pay:wt-12
vitalist earned=20110 xp=1200 heal_pulse=10.10.4.0.0.0:on vital_strike=3.0.0.0.0.0 second_wind=0.0.0:off
```

| Word | Meaning |
|---|---|
| `day`, `got` | the XP counted that day, before the catch-up bonus |
| `used` | the part of `got` from skills used |
| `missions` | the highest `<tier>.<missions done>` that was paid, `1.0` in a new file |
| `last` | the newest ledger line counted, `-` for none, `?` while the ledger was never read |
| `earned` | all XP the class ever got, for the catch-up bonus |
| `xp` | the XP it can spend |
| a skill's id | the skill is open, with the steps of each node. The first two of a class are open without a word |
| `:on`, `:off` after the steps | the skill's [variant](#variants) is bought and on or off. Without it the variant is not bought. Optional: a file without it reads as before |

- A class with no XP and no step has no line.
- A file that does not parse in full is never written over. No XP counts and nothing can be bought until it is repaired
  and read again. The first two skills of a class work with no step meanwhile. The same holds for the `.tmp` beside it
  when a write stopped and left nothing else.
- A file another program holds is read again every second.
- A file of the first format (`v1`, from the test builds with levels) is copied beside it under the same name with
  `.old.txt` for `.txt`. Once that copy is on disk a new file starts from zero. Without it the file stays as it is.
- The key is the slot: a new game in it finds the old classes.
- A build from before the variants reads a file with `:on` or `:off` as damaged: no steps and no XP. It never writes
  over it. The file is not lost. The newer build reads it again in full.

### Variants

Each skill has one variant (`progress/skill_variants.lua`), bought once with the raid
[grade points](../world/raids.md#grade-points) of the coop save: 60 for a skill on a button, 90 for a passive. A
variant is another way to play the skill: it gives something and takes something. It is a switch. The skill runs as
itself or as its variant.

| Skill | Variant | What changes |
|---|---|---|
| Heal pulse | Slow pulse | heals 60 % more, the button's cooldown 8 s longer |
| Vital strike | Blood price | 40 % more damage, heals nothing |
| Purge | Quick purge | the button's cooldown 3 s shorter, cuts half the damage |
| Revive | Cheap breath | costs 300 less, heals 40 % less, at once too |
| Second wind | Last breath | ready again in half the time, heals half |
| Triage | Last moment | its bonus 50 % larger, works under 30 % less HP |
| Good timing | Held breath | heals 40 % more, never makes Heal pulse ready sooner |
| Field medic | Strong dose | heals 60 % more, every third potion free in place of every second |
| Mending field | Wide field | 50 % wider, heals 30 % less |
| Sentry | Heavy sentry | hits twice as hard, waits twice as long between hits, costs 100 less |
| Shield boost | Quick plate | costs 200 less, runs half as long |
| Brace | Iron stance | cuts a third more damage, runs half as long |
| Challenge | Long grudge | runs 50 % longer, the button's cooldown 4 s longer |
| Guard slam | Full weight | 40 % more damage, fills no shield |
| Counter plate | Parry plate | a parry fills twice as much, a dodge nothing |
| Stand together | Last line | cuts 50 % more damage, only at half of her HP or less |
| Last plate | Heavy plate | stuns twice as long, 50 % more cooldown |
| Surrounded | Close ring | cuts 50 % more for each enemy, half the reach |
| Barrier | Long wall | runs 60 % longer, costs 200 more |
| Beta battery | Trickle cell | half the Beta, half the button's cooldown, half the cost |
| Shockwave | Focused wave | 50 % more damage, its second hit too, 40 % less reach |
| Ricochet | Short fuse | 60 % more damage, runs half as long |
| Drop strike | Heavy fall | 40 % more damage, its button's cooldown 4 s longer |
| Frenzy | Cold fury | 50 % more attack a hit, its hits heal nothing |
| Chain reaction | Domino | skills ready 50 % sooner still, no Burst |
| Executioner | Last cut | 50 % more, from 10 points less HP on |
| Momentum | Quick answer | 40 % stronger still, 3 s to land the hit |
| Blood rush | Small prey | 50 % more at a kill, nothing more for an elite or a boss |
| Scanner | Bright mark | the mark 10 points stronger, 45 at most, runs half as long |
| Long shot | Snap shot | hits at once, 35 % less damage |
| Counter window | Narrow window | the window twice as much longer, runs half as long |
| Surge | Red surge | 50 % more attack, hits heal nothing |
| Blink strike | Close cut | 40 % more damage, 40 % less reach |
| Afterimage | Short shadow | stuns 50 % longer, runs half as long |
| Rhythm | Hard beat | 50 % more Burst, no heal |
| Quick hands | Light touch | skills ready 40 % sooner still, no Beta |
| Flow | Fast current | 30 % more at most, ends after 5 s without a hit |
| Even keel | High tide | 50 % more damage still, no less damage taken |
| Stasis | Cheap freeze | costs 200 less, holds 30 % shorter in every band |
| Shield breaker | Wide break | 50 % more reach, breaks a third less of a shield and of a boss's |
| Slow field | Deep field | 25 % less reach, runs 40 % longer in every band |

- `Steps.values` puts the variant on the numbers after the steps bought: the numbers of the nodes, then each change of
  the variant in order (times, plus, at most). So every node still counts. A reach that shrinks also shrinks the range
  within which the skill needs an enemy.
- The limits of the class design hold: Iron stance cuts 60 % with every step bought. No skill on a button gets a cooldown under 3 s.
  Bright mark stops at 45: the mark ends on a boss held at 90 % only while it takes 45 or
  less (its end at 0.445, `classes_rows.h`). `steps_test.lua` checks the limits of the nodes at every sold step with
  each variant on.
- The wheel's cooldowns are those of `classes.lua`, as with the steps. No variant changes them.
- The page's row of a variant shows its price until it is bought, then `On` or `Off`. Select buys it and it is on.
  Later Select switches it. Left and right say what it does: the numbers in the words come from `Steps.says`, which
  reads the data, so the words cannot drift from it (`tests/lua/ui/text_test.lua` compares them in every language).
- A purchase and a switch are refused in a fight (an enemy within 30 m fights EVE) and while that skill cools down or
  runs, with the seconds left. A purchase is refused with too few grade points and while `world.raids` cannot give
  them (another save, Online, its module off, a damaged wallet).
- The points are spent first, under the key `class-variant-<skill>`, then the progress file is written. A write that
  fails leaves the key spent: the next Select finds it spent and does not pay again.
- The live rows get the variant's numbers with the next 250 ms pass, as a step does. The game reads a row when an
  effect starts, so a switch counts from the skill's next use.
- `sbo class try` keeps the bought variant on the tried steps.

### How steps reach the game

No step has a table row of its own. `Steps.rows` turns the steps of a skill into numbers for fields of SBO's own rows, as
`HealPulse.CalculationValue`. `rows/live.lua` writes them into the live rows in the 250 ms pass: those of every skill of
the chosen class, then those of a skill `sbo class burst` put on a button. Nothing is written before
`M.class_rows.ready()` is true.

- The game reads a row when an effect starts, so a step counts from the next use at the latest.
- Only a field whose number changed is written. A pass with no change looks no row up. One pass looks up 20 rows at most.
- The game keeps these numbers in 4 bytes. `Live.number` rounds its value the same way before it compares, or 0.14 would
  be written in each pass.
- A row that cannot be found or does not hold its number is logged once and tried again every 2 s.
- The rows stay for the game run. After a Lua reload they still hold the last numbers. The [read-back](#the-skills-rows)
  therefore leaves out every field that `skill_nodes.lua` names. It also leaves out the first step of `SBOClass_Burst1`
  to `4`, which `burst/slots.lua` writes.

`Steps.tool` gives `tools/use.lua` the rest: the running time, the range, the charges, the rows to ask with the skill.
`Steps.values` gives `burst/slots.lua` the Burst and the cooldown. What a node names in `last` is among these values
from its tenth step on. Its `also` is no value: `Steps.tool` hands that row out.

### What a skill looks like

`looks/list.lua` has the look of each active skill of the Vitalist, the Exoguard, the Descender and the Tachyon: the
clip EVE plays, the glow of her body in the colour of the class and up to two lights. The values were chosen in the
game on 22 December from a script that showed them. Blink strike keeps the game's own show. A passive has a light alone.
The other four classes have no entry.

**The shows.** The game plays a clip from a show asset. No pak holds one for these clips, so `looks/shows.lua` makes them
in memory, as `fight/bosses/tendril.lua` does. A clip is a copy of `Test/T_Eve_Sword_Normal_TestBuff`, a glow a copy of
`CH_P_EVE_01/Basic/P_Eve_GunNikke_Potion`. The copies stand in the root set, so they stay for the game run. A Lua reload
finds them again. They are made in the 250 ms pass, one a pass, for the class played and only from what the
[keep](#the-skills-rows) has in memory.

**The rows.** Once every show of a skill is made, its name goes into the live rows that `rows` names in the list: the
`ShowPath` of its step, the `ActiveShowPath` of an effect row, with the length and the moves of the step. The rows hold a
show of the game before that. They get it back when a show cannot be made, after `sbo off` and when the module is turned
off. Each of these fields is left out of the [read-back](#the-skills-rows), or a Lua reload would refuse every row.

- `ShowPath` is an FName. `ActiveShowPath` is an FString and takes a Lua string: the wrong kind crashes the game.
- The game reads these fields in the live row each time the step or the effect starts.
- A list of moves keeps its length. `None` stands in the places that are not used.

**The lights.** `tools/use.lua` calls `lights.start(id)` when a skill started, from a button or from the wheel. A passive
calls `x.p.look(id)`. A light is a Niagara component on a socket of the player's own EVE. It is taken away after its
seconds. The clock stands in a pause. No light begins while EVE is down, in a cutscene or after `sbo off`, and those that
shine then go out. A light that fails is logged once.

Others see the move. A Coop session sends EVE's pose and Online sends the name of the clip. The glow shows on the
player's own screen alone. A light may reach a friend as any effect on her body does ([her
effects](../online/partner-internals.md)), without our colour. SBO puts no light on a friend's or an Online player's
body.

The active skills of the Vitalist, the Exoguard and the Descender and the Tachyon's Counter window, Surge and Afterimage
have `rows` today. Blink strike has steps of its own with shows of the game. The others share `SBOClass_BurstCast` and
look as before, with no light. The Tachyon's four moves and lights were seen in the game on 24 December.

### A new skill

1. `burst/skills.lua`: its id in `OF` at the place of its button, or in `PASSIVE`. The first two ids of a class are open
   from the start. Every later one is closed until it is bought. `CAST` names the first step of its own look. A skill
   whose blow or target the shared row does not have gets a SkillTable row of its own in `ROW`.
2. `progress/skill_nodes.lua`: one entry with its Burst, its cooldown, its numbers and its six nodes, or three with
   `passive=true`. The head of the file says what each field means. No two skills may name the same table field.
3. `native/src/fight/classes/classes_rows.h` and `rows/list.lua`: its rows, each number with its value before any step. A
   field that `skill_nodes.lua` names stays out of `list.lua`.
4. `ui/text/`: nothing for one of the 64 skills of the design. Their names stand in `classes.tools` and their lines in
   `classes.about`, in every language. `Skills.ALL` in `burst/skills.lua` has their order on the screens. A number with
   a new name also needs its entry in `SAYS` or `OWN` of `ui/steps_page.lua`.
5. `looks/list.lua`: how it looks. A skill with a first step of its own names its rows in `rows`, each field with the
   value the row holds and the one beside our show. Those fields stay out of `rows/list.lua`.
6. What starts it. A skill that Lua starts by an EffectTable row needs an entry in `classes.lua`, which puts it on the
   wheel as well. A passive needs one entry in `passives/list.lua`: the triggers it waits for and what it does then,
   what it adds while it lasts or the rows it keeps on EVE. The head of the file says what each field means. It also
   lists what an entry can do at a trigger. `engine.power` of `passives/engine.lua` adds one more. An active skill that
   a trigger changes gets an entry there as well. A row of its own with no end has the flag `SBOClass_Passive`, the
   overlap Unique and no number that a step changes.

The page, the file, the live writer, the Burst buttons and `sbo class` take it from these. `steps_test.lua`,
`skills_test.lua`, `classes_rows_test.cpp` and `tests/native/rows/rows_test.cpp` hold the numbers of today's skills and
rows, so they need the new ones.

A node that gets its missing part only loses its `sold`. An id that was released stays, with its number of nodes: a
file that names another one does not parse.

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

## The skills' rows

A skill is one EffectTable row put on EVE. The `classes` batch adds 250 rows through SB's own AddRow, as every batch of
`native/src/rows/rows.h`. It needs no pak and no Survival Protocol.

| Table | Rows | IDs |
|---|---|---|
| TargetFilterTable | 20 | 9101901 to 9101905, 9101911 to 9101916, 9101925 Challenge, 9101926 Guard slam, 9101931 to 9101933 Drop strike, 9101940 to 9101943 Blink strike |
| EffectTable | 177 | 9101001 to 9101096 the tools, 9101112, 9101143 and 9101201 to 9101233 the nodes and the Mending field, 9101195 Vital strike's heal, 9101234 and 9101235 Field dressing, 9101236 and 9101237 Long shot's drone shot, 9101300 to 9101316 and 9101319 the passives, 9101320 and 9101321 Heal pulse, 9101324 to 9101327 Purge, 9101328 to 9101331 Revive, 9101323 Triage, 9101322 and 9101332 to 9101334 Field medic, 9101389 Brace, 9101380 to 9101383 Challenge, 9101384 to 9101388 Guard slam, 9101390 and 9101391 Counter plate, 9101392 to 9101396 Last plate, 9101318 and 9101440 to 9101443 Shockwave, 9101444 to 9101446 Ricochet, 9101447 to 9101453 and 9101466 Drop strike, 9101454 to 9101459 Frenzy, 9101460 and 9101461 Executioner, 9101462 to 9101465 Momentum, 9101508, 9101511 and 9101512 Counter window, 9101513 Surge, 9101509 and 9101510 Blink strike, 9101500 to 9101507 Afterimage |
| SkillResultTable | 8 | 9102201 Vital strike's hit, 9102202 the drone missile's hit, 9102220 Challenge's, 9102221 Guard slam's, 9102250 Drop strike's, 9102240 and 9102241 Counter window's, 9102242 Blink strike's |
| SkillActiveStepTable | 34 | 9102101 to 9102104, 9102110 Heal pulse's cast, 9102111 Purge's, 9102112 Revive's, 9102120 Shield boost's, 9102121 Brace's, 9102122 and 9102123 Challenge's, 9102124 and 9102125 Guard slam's, 9102150 Shockwave's, 9102151 Ricochet's, 9102153 to 9102155 Drop strike's, 9102152 and 9102156 Frenzy's, 9102160 Counter window's, 9102161 Surge's, 9102163 to 9102173 Blink strike's, 9102162 Afterimage's |
| SkillTable | 9 | 9102001 to 9102005, 9102020 Challenge, 9102021 Guard slam, 9102050 Drop strike, 9102040 Blink strike |
| CharacterTable | 1 | 9102301, the Mending field's actor |
| ProjectileTable | 1 | 9102401, the drone missile |

The keep (`core/keep.lua`) loads what the skills show ahead, `Classes.SHOWS` in `classes.lua`: the first Mending field of
a session gave a 280 ms frame in the game test. The list also has the 16 clips, the shows, the glow's materials and the
lights for the moves of the Vitalist, the Exoguard, the Descender and the Tachyon. `fight/gunmode/clip.lua` has the same
16 clips by name: a new move goes into both.

`main/pass.lua` asks for the batch at the title on the coop save files, once a game run, never after `sbo off`.
`rows.lua` then reads back every field that `rows/list.lua` names. `M.class_rows.ready()` is true once all of them read
back as written. A refusal, a fault or one wrong field keeps it false for the game run and logs why under `[CL]`. After a
Lua reload the rows are read back again. No row is written into a save.

Each row copies a shipped row, then writes over what that row held for its own job. `classes_rows.h` says which and
gives the addresses that show how SB runs them.

| Skill | Row | What it does with no step |
|---|---|---|
| Heal pulse | `SBOClass_HealPulse` | 35 % of max HP at once |
| Vital strike | `SBOClass_VitalStrike` (SkillTable) | 600 % of EVE's attack; `SBOClass_VitalHeal` gives 15 % of max HP when it hits |
| Purge | `SBOClass_PurgeCast` (SkillActiveStepTable) | starts `SBOClass_Purge`: 6 s, 25 % less damage. It ends the effects with the flags of `tools/harm.lua` |
| Revive | `SBOClass_Revive` | 6.9 s: `SBOClass_ReviveHeal` gives a sixth of 80 % of max HP after 1 to 6 s |
| Second wind | `SBOClass_SecondWind` | no end: HP stops at 5 %; at 6 % or less it ends and heals 45 % |
| Mending field | `SBOClass_Field` | an actor on the ground that heals 2.5 % of max HP every 0.5 s within 4 m for 15 s |
| Sentry | `SBOClass_Sentry` | 12 s: once a second the nearest enemy within 15 m takes 0.5 x EVE's attack |
| Shield boost | `SBOClass_ShieldUp` | 15 s: max shield +50 %, the shield filled after 0.1 s |
| Brace | `SBOClass_Brace` | 8 s: 35 % less damage |
| Challenge | `SBOClass_Challenge` (SkillTable) | its blow takes the enemies within 12 m: `SBOClass_Dare` turns each to EVE for 6 s. `SBOClass_DareGuard` on her: 10 % less damage |
| Guard slam | `SBOClass_GuardSlam` (SkillTable) | 600 % of EVE's attack on the enemies within 5 m; `SBOClass_Slam1` to `SBOClass_Slam4` fill 15 % of the shield each |
| Beta battery | `SBOClass_Battery` | 300 Beta |
| Barrier | `SBOClass_Barrier` | 10 s: 30 % less damage from most shots (a few enemy shots have no range flag) |
| Ricochet | `SBOClass_Ricochet` | 10 s: a hit of EVE's deals 0.35 x her attack to enemies within 6 m, at most every 0.4 s |
| Drop strike | `SBOClass_DropStrike` (SkillTable) | 8 x attack to enemies within 3 m. `SBOClass_DropBreak` takes 30 % of their shield first, `SBOClass_DropBreakBoss` 15 % of a boss's |
| Frenzy | `SBOClass_Frenzy` | 8 s: a hit of EVE's starts `SBOClass_FrenzyHit` on her, at most every 0.4 s. It adds a `SBOClass_FrenzyStack` of 2 % attack, ten at most. `SBOClass_FrenzyEnd` takes them away at its end |
| Shockwave | `SBOClass_Shockwave` | 4.5 x attack to enemies within 6 m. `SBOClass_ShockStun` and `SBOClass_ShockStunElite` stun them, `SBOClass_BossSway` takes 1 balance from a boss |
| Scanner | `SBOClass_Scan` | 10 s: the nearest enemy within 15 m takes 26 % more damage and shows its weak point |
| Long shot | `SBOClass_DroneShot` | after 1 s the drone missile `SBOClass_DroneMissile` flies to the nearest enemy within 40 m. Its hit `SBOClass_DroneShotHit` deals 7 x attack. With `sbo class drone off`, `SBOClass_LongShot`: after 1 s that enemy takes 7 x attack |
| Counter window | `SBOClass_Counter` | 8 s: the perfect dodge and parry window 0.1 s longer. `SBOClass_ParryResult` adds `SBOClass_CounterBalance`, 1 balance, to a perfect parry |
| Surge | `SBOClass_Surge` | 10 s: attack +15 %, a hit heals 1.5 % of max HP, at most every 0.4 s |
| Blink strike | `SBOClass_BlinkStrike` (SkillTable) | takes her to the enemy within 15 m: 5 x attack. `SBOClass_BlinkMark` stands on each enemy she struck for 1.5 s |
| Afterimage | `SBOClass_Afterimage` | 6 s: EVE takes no damage. A hit on her starts `SBOClass_AfterStun`, `SBOClass_AfterStunElite` and `SBOClass_BossSway` on the attacker and `SBOClass_AfterStop` on her, which ends it |
| Stasis | `SBOClass_StasisA`, `B`, `C` | the nearest enemy within 15 m at a tenth of its speed |
| Shield breaker | `SBOClass_Breaker` | 35 % of the shield of enemies within 6 m, 20 % of a boss's |
| Slow field | `SBOClass_SlowA`, `B`, `C` | 8, 6 or 4 s: enemies in the field where EVE stood at half speed |
| Field dressing | `SBOClass_Dressing` | `SBOClass_DressingHeal` gives 10 % of max HP after 1, 2 and 3 s |

The rows 9101201 to 9101233 are for the nodes and the Mending field. A shield, a heal or a damage cut that a node adds
holds 0 until that node has a step. `StrikeShield`, `RicochetHeal`, `RicochetAgainHeal`, `MeteorHit`, `FrenzyHeal`,
`FieldCover`, `DareFill`, `DareMark`, `SlamBalance`, `PlateBoss`, `CounterStrike`, `AfterShield` and `AfterStrike` start
from another row, so they run before that. Their 0 changes nothing. `DareMark` also leaves out the scanner's state
`ActiveWeakPointDamage`, which would let hits on a weak point deal more.

The rows 9101300 to 9101316 and 9101319 are for the [passives](#the-passives): the holders `SBOClass_OnKill`, `OnHit` and `OnHurt`
with the short markers they start, the tag on an elite that EVE hit, one row each for a heal, a shield, Burst and Beta,
the rows of the sums and `SBOClass_PassiveEnd`, which ends `SBOClass_HealUp` too. The rows of a give and of a sum hold
no number of their own. Lua writes it right before it asks the row.

The rows from 9101320 on are for the skills of the starter classes. `SBOClass_Lifeline` comes with Heal pulse once its
mastery has all ten steps. For 5 s EVE has the state of SB's own `Immortal`, with which her HP stop at 1. It puts
`SBOClass_LifelineRest` on her for 60 s. The game refuses the lifeline while that one runs, so it comes once in 60 s.
`SBOClass_PurgeHeal` and `SBOClass_PurgeGuard` come with Purge from the first step of their node on.
`SBOClass_PurgePrice` takes 400 Burst after a Purge that the button let start for nothing. `SBOClass_ReviveCover` and
`SBOClass_ReviveNow` come with Revive from the first step of their node on.
`SBOClass_BraceSteady` comes with Brace once its mastery has all ten steps, for as long as Brace.
`SBOClass_Cataclysm` comes with every third Shockwave once its mastery has all ten steps, `SBOClass_RicochetStorm` with
every Ricochet once its own has them. `SBOClass_DropStunning` comes with Drop strike from the first step of node 3 on,
`SBOClass_DropMeteor` from the first step of its mastery on. For 1.2 s the hit of the blow starts what they name.
`SBOClass_FrenzyMore` takes the place of Frenzy at a kill once its mastery has a step. Lua writes the time left into it.
`SBOClass_AfterClock` comes with Afterimage once node 5 has all ten steps. `SBOClass_AfterStop` starts
`SBOClass_AfterTwo` for the second hit at its end, which the game does only while that clock is on EVE. The end of the
clock ends it.

What sets these numbers:

- Stasis runs on the clock of the enemy it slows. Its life in the row is the wanted time times 0.1, the speed left:
  0.4 for 4 s. With no step the three rows last 4, 3 and 2 s on a normal enemy, 2.5, 1.9 and 1.3 s on an elite, 1.5,
  1.1 and 0.8 s on a boss. The row holds the state `DisableTimeScale`, so a slow field or EVE's own slow does not
  stretch these times. The first one or two frames still run at full speed, so the short ones lose some of their time,
  more at 30 fps than at 60. That loss is not measured yet. An enemy in a phase change is left alone.
- Field dressing's row lives 3.5 s. SB ends a life before it looks at the loop of that tick, so a life of 3 s would lose
  the third heal. The half second is enough down to 6 frames a second. Revive's row lives
  6.9 s for six heals, 4.6 s for those in 4 s, for the same reason.
- A slow field would slow its own clock too. `bIgnoreTimeScale` keeps its time. It leaves projectiles alone, since SB
  would slow EVE's own with them.
- SB adds the scanner's mark to the enemy's own damage reduction. In a flight or a phase change a boss has 90 to 100 %
  of it. The mark ends once the sum with the mark in it is 44.5 % or more, so it lets no damage through there. That
  holds for the mark of 26 % and for the highest one. An enemy with 70 % keeps its mark. It ends for good: it does not
  come back after the flight.
- Damage reduction rows add up. Brace alone gives 35 %, 45 % with its steps. Purge gives 25 %, 35 % with its steps.
  Revive's cover gives 35 % with its steps. Challenge gives 10 %, 20 % with its steps.
- Above 100 % less damage from shots a shot heals EVE. Her best gears and exospines give 65 % together, so the barrier
  stays at 30 %. SB's help after several deaths in a story fight adds 10 %, up to three times. Once the sum is 100 %
  the barrier ends.
- The Scanner and the Stasis put `SBOClass_Picked` on the enemy they take, for 0.25 s. The filter of their second cast
  (`SBOClass_NextTarget`) leaves out an enemy that carries it, so the second cast takes another one 0.1 s later.
- The slow of the Barrier's node 5 stays where EVE stood when she used it, as Slow field does. Its 30 % is part of
  a JSON text that SB reads. `live.lua` writes numbers alone, so the slow comes whole with the tenth step.

## Tests

`tests/lua/fight/classes/`:

| Test | Checks |
|---|---|
| `classes_test.lua` | the classes, the tools and their words |
| `choice_test.lua` | the file of the choice, the refusals |
| `commands_test.lua` | `sbo class`, its `rifle`, `drone` and `events` words |
| `own_test.lua` | a skill is its own class's alone: opened, improved, used and read from the file. Second wind is the Vitalist's |
| `burst/skills_test.lua` | the skill of each button with its Burst and cooldown |
| `burst/slots_test.lua` | the live rows written, repaired and put back, the cast of each skill in the row it shares, the 3 s of a skill with two charges and of one that a passive makes ready sooner, a start through a stun, a price of 0 |
| `burst/watch_test.lua` | the poll, a start, the gauge, a trigger of the passives, the poll for them with no button ours |
| `passives/engine_test.lua` | made-up passives and Second wind: a row asked, put back and ended, each case in which nothing is asked, the triggers, the clocks, the sums and their limit, also with no passive, the end after `sbo off`. An entry of an active skill and each thing an entry can do. Triage: its share, a heal that finds her under it. Good timing: once a second, Heal pulse sooner with its mastery alone. Field medic: the heal of each potion, what the tenth steps add. Counter plate: once a second, a dodge with its node alone, the cut with its mastery. Stand together: its cut, its light once a fight, its variant at half of her HP. Last plate: one blast in 45 s, the stun with its node alone, the shield on its own clock. Drop strike's mastery: a kill in time, one too late, a second one. Frenzy's mastery: the time left and its most, none without a running Frenzy. Surrounded: a boss as three, its most, its reach, the 60 % with the other cuts. Chain reaction: every active, a boss's shield with the tenth step alone, the Burst. Executioner: its row, its light. Momentum: once a second, the row for two hits with the tenth step alone. Blood rush: a kill, an elite, the shield at full HP. Rhythm: the Burst once a second, the heal with node 2. Quick hands: every active, once a second, never within 3 s of a start, the Beta with node 2. Flow: the hits, its most, 10 s without a hit, a hit taken, half with the tenth step. Even keel: each number over and under 50 % HP, all of them with the tenth step, its light. Field dressing: the 30 %, the 180 s over a change of the class, a pause, each case in which it does not start |
| `passives/give_test.lua` | 8 % HP a second with the rest later, less where heals are stronger, 400 Burst in 10 s, a cost given back whole, HP over the full bar to the shield, 0.25 s between two asks |
| `progress/steps_test.lua` | each skill with no step and with all, a made-up node whose tenth step brings more, the drone shot's wait, the limits, the prices and their sum, each reason a step is refused. Each variant: the numbers it changes after the steps, the limits at every sold step with it, the numbers of its words, its price |
| `progress/store_test.lua` | the file and every wrong line, a file of the first format, a damaged and a held one, a purchase, the XP limits, the catch-up bonus, a variant's word, its purchase once with grade points, a switch and each refusal |
| `progress/xp_test.lua` | each ledger line, skill XP, the story missions, the notice |
| `rows/list_test.lua` | the Lua list against the native rows. A patch is checked or a number of `skill_nodes.lua` or a field of `looks/list.lua` with the same value, never both |
| `rows/live_test.lua` | the numbers written once, a variant switched, at most 20 rows a pass, a row that cannot be found |
| `rows/rows_test.lua` | the ask at the title, the read-back, each refusal |
| `tools/cooldown_test.lua` | the seconds on a fake clock: a pause, a map load, the gap between two tools, the 3 s between two starts, a skill that renews itself, one made ready sooner, one whose effect goes on for longer |
| `tools/over_test.lua` | the shield that Vital strike fills: with and without the last step, node 3, Blood price, 100 % at most, nothing read |
| `tools/harm_test.lua` | the flags of Purge written once, repaired, put back, also after a Lua reload; another mod's flag left alone; a row that is not there; when she is down or her skills are blocked, against the native part's list |
| `tools/tachyon_test.lua` | the results of a perfect parry and dodge ours while Counter window runs on EVE and put back, also by the next Lua load; the 6 balance in 10 s, 4 with Afterimage; the second that each mastery adds; another mod's name left alone |
| `tools/plain_test.lua` | with no step each tool has the row, the time and the cooldown of `classes.lua`, over 40,000 random steps |
| `tools/use_test.lua` | each refusal, the band's row, the test words, a button's use with two charges, the rows the steps add, the row of every third Shockwave, the Burst that Purge gives back, when its button lets it start through a stun or for nothing and the price then, Revive's rows and its wait, Long shot's drone shot rows on the nearest and the locked enemy |
| `ui/page_test.lua` | the class page in the SBO menu's tab |
| `ui/steps_page_test.lua` | the class tree page there over the real `store.lua`: a step by Select and by click, each refusal, the second click on rows that moved, a variant bought, switched and refused, both sentences of a node that raises a number and brings more |
| `ui/wheel_test.lua` | the wheel's pages, its seconds, a choice, the grenades' rows |
| `ui/screens.lua` | no test: the fake kit, keep, pictures and progress file that the tests of the two screens share |
| `ui/art_test.lua` | every drawing listed is a file and every file is listed, each class has its painting, one drawing read a call, one a screen asked for first, the lines of a centred text |
| `ui/choice/model_test.lua` | the class screen's focus, each button in each state, the respec's question, each refusal |
| `ui/choice/view_test.lua` | the class screen by keys alone and by clicks alone, the input held and given back, the guards, the words in every language |
| `ui/tree/layout_test.lua` | the 4 lanes of a page, the two pages, the nodes in a lane, every node reached by arrows |
| `ui/tree/model_test.lua` | the class tree's states, the caps of the tiers, the panel and the buys over the real `store.lua`, each refusal in the page's words |
| `ui/tree/view_test.lua` | the class tree by keys alone and by clicks alone, the dots, a variant, every node by arrows and by mouse, the two pages by LB, RB and clicks, the skills not in the game yet, the textures set once, the guards, the input back, the words in every language |
| `wheel/button_test.lua`, `wheel/keys_test.lua` | the requests, the hold, the grenades, the locked enemy; which buttons can hold the wheel |
| `wiring_test.lua` | through `main.lua`: the save's key and a replay save's, the progress file, where the tools are off, the rifle out with `sbo class rifle on` and `off` (the tools, the wheel, the grenade button, the Burst buttons), the band, Long shot's drone shot and `sbo class drone off`, the wheel by mouse, by pad and by the held grenade button, the Burst buttons, a step bought that reaches its row, Purge's button and its flags, the buttons and the wheel of each class, Field dressing, Second wind from its row to its notice and its end after `sbo off`, a button opened sooner by a made-up passive, `sbo class events`, a variant bought from the page with the grade points and switched by `sbo class variant`, when the rows are asked |
| `off_test.lua` | a failure at load turns this module off alone |

`tests/lua/ui/text_test.lua` checks that the labels, values and notes of the class tree page fit in every language. It
also checks that each variant's words have exactly the numbers of `Steps.says`.

`tests/native/fight/classes/classes_rows_test.cpp` builds each row as the game would hold it and checks its numbers and
that nothing of the copied row is left. `tests/native/rows/rows_test.cpp` runs the whole batch.
`tests/native/fight/classes/wheel/` has `hold_test.cpp` (the patch's bytes, each check, the hold), `grenade_test.cpp`
(the status line, the guard of a choice) and `lock_test.cpp` (the distance).
`tests/native/fight/classes/burst/burst_test.cpp` checks when a cooldown is a start, the `burst=` line and its HP.
