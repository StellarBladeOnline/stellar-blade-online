# Survival Protocol

Module `online.modes.sp`. It starts a run of Schizo's Survival Protocol (SP) from the coop save and brings EVE back
to that save after the run. It pays SP's runs in Beta Seeds and sells SP's rewards for them. It relays SP's own
online-session lines on SBO's Steam link. It ships SP's scripts (see
[Legacy scripts](#legacy-scripts-port-phase-1)) and no `spnet.dll`.

The module's own code holds no SP stage, tier or reward name. They come from SP's files at run time. Only SP's scripts
in `legacy/` hold them.

## Without Survival Protocol

SBO shows SP's parts only while SP's SBO mode is installed: SP's
`Mods\StellarBladeOnline\SurvivalProtocol\sbo-catalogue.txt` exists and holds an `sbo=` line of 1 or more
(`economy.installed()`). Otherwise:

- The SBO menu shows no Modes tab, no Survival Protocol row and no SP page. The menu reads as it did before SP was
  added.
- The cabinet and Kaya's shop in SBO Xion show no hint. F5 there opens the SBO menu on its Online tab. View held
  there does nothing.
- `sbo sp start` refuses: `no reward list yet: start Survival Protocol once` with no catalogue, or `this Survival
  Protocol has no SBO mode: update it` with a catalogue that has no `sbo=` line. Nothing is written.
- The relay neither reads `sbo-link-out.txt` nor writes `sbo-sp-link-in.txt`. The economy writes no file:
  `sbo-sp-player.txt` and the ledger wait for SP. Only the catalogue is looked for, at most every 2 s.

The check reads the catalogue at most every 2 s. Installing or removing SP shows at the next menu draw after that.

One case still shows SP's parts without a working SP: SP turned off in UE4SS's `Mods\mods.txt` while its catalogue
file stays. The row, page and spots show. A start goes to SP's stage without SP's scripts: no result comes.
The game's own Exit or `sbo sp back` bring EVE back.

## SP's rows and its condition pak

SP's old game tables pak `RoguelikeMode_P` carried 14 full SB tables, which must not ship as they are. SBO adds SP's
own rows to SB's tables at run time instead: 1,617 rows in seven batches, `sp1` to `sp7`
(`native/src/online/modes/sp/sp_rows.h`, written by `tools/sp/rows/gen.py` from the diff of SP v0.1.8's tables against
build 26123051). They hold the stage rows `BC_RL_D1` to `BC_RL_D6`, the wave, phase and zone event rows, SP's effects,
items, conditions, turntable tracks and enemies. They also patch the 7 shipped boss rows SP changes. The rows nothing
reaches stay out. `online/modes/sp/rows/rows.lua` asks the batches one after the other at the title on the coop save files while SP
is installed, so the EventSpawn rows are in before `FSBGameWorld::Init` files them under their zones. Each batch reads
`sp<n>=rows added=<n>/<n>` in `sbo-status.txt` once it is in. The aggro order's two rows (see Enemies go for EVE at once)
follow as their own batch `spaggro`, then the strains' six effects (see The strains) as `strains`, then the arrivals'
five effects (see The arrivals) as `arrive`. No start waits for those three.
SB builds its Boss Challenge stage map (client `+0x3628`) once, at the client's init before the title, from the rows
BossChallengeTable holds then. So the map has no SP stage. `sbo sp start` adds the asked one (`BC_RL_D1` to `BC_RL_D6`)
when the map has no key of that name, with SB's own steps for a new stage (`online/modes/sp/run.h`). The other stages
and their records stay as they are.
SP's 40 text keys go in at run time too (`native/src/online/modes/sp/text.h`): 20 item names in `ItemStringTable` and
20 turntable titles in `StringTable_UI`, the keys SP's item and turntable rows name. SB has no row add for a string
table, so the game thread adds each key the way SB's `ImportStrings` adds one, under the table's two locks. It never
calls `ImportStrings`, which clears the table first. The pass runs every 250 ms once the `sp1` batch was asked, at the
title too. It stops at `sbo off`. A key already in the table keeps its text. A table that lost SP's keys gets them
again. Each pass that wrote says `sptext <table>: <n> of SP's 20 keys added (pass <p>)` in `UE4SS.log`. The 2 copyright
keys SP's old table changed keep the game's text.

SP's condition pak `zSBO_SPConditions_P` holds only the 39 condition assets SP's effect rows load (`SP_MobAlive`,
`SP_Phase_c02` and the like), no table. `tools/sp/conditions/build.py` takes them out of SP v0.1.8's pak and builds it
into `build/sp-conditions`. The build that passed the game test of 2026-12-06 is in `assets/sp/`.
`tools/install.py --assets` and the SP assets archive carry it. `tools/install.py --sp-pak <folder>` copies it into
`SB\Content\Paks\~mods\SurvivalProtocolConditions`, each file checked against the sha256 the installer pins. The same
step backs up and removes the condition-only `RoguelikeMode_P` an older `--sp-pak` put in `~mods`. Any other
`RoguelikeMode_P` stays: the installer says to set it aside.

Every start refuses before anything is asked or written while a batch is not in or the pak's `.pak`, `.ucas` or
`.utoc` is missing: `sbo sp start`, the page, the cabinet and the raids. It also refuses while SP's own tables pak
`RoguelikeMode_P` is in `~mods` (its `.ucas` over 1 MB): its 14 full tables already hold SP's rows, which SBO refuses
to add twice. SBO never moves or deletes it. The player sets it aside. The refusal names what is
missing or what to set aside and goes to `UE4SS.log`. A save loaded before the batches went in needs a visit of the title first. None of this has run in
game yet.

## What players see

| Command | What it does |
| --- | --- |
| `sbo sp` / `sbo sp status` | `sp: <mode>[ linked][ with <friend>], n=<players>[ (fake)], relay <n> out <m> in`: the link role, the partner, the player count and the SP lines relayed each way |
| `sbo sp start <tier> [me\|friends]` | Start a run of SP's tier 1 to 6 from the coop save. Alone with no session, or as the host of any Coop session that is not a match lobby. The second word is [who can join](#who-can-join). Without it no session is opened and linked guests are offered the run |
| `sbo sp players <1-4>` / `sbo sp players off` | Set a fake player count for tests, or clear it. It counts only while no one is linked: a linked pair is always 2. The status line shows `n=<n> (fake)` |
| `sbo sp back` | Leave the run now: SB reloads the coop save |
| `sbo sp seeds` | The Beta Seeds on this coop save |
| `sbo sp shop` | SP's rewards, one a line: number, name, tier, price, then `owned`, `not for sale`, `locked` or `needs …` |
| `sbo sp buy <n>` / `sbo sp buy <id>` | Buy reward `n` of `sbo sp shop`, or the reward of that id, with Beta Seeds. The reply names the reward |
| `sbo sp pay` | Pay the last run now instead of at the next 2 s check |
| `sbo sp menu` / `sbo sp menu <tab>` | Open SP's menu on its last tab, or on `protocol`, `rewards`, `jukebox` or `settings`. A refusal gives the reason |
| `sbo sp gc <keep\|generational [minormul [majormul]]\|incremental [pause [stepmul]]>` | Set the Lua GC of the next run, for tests. `keep` leaves the GC as it is. A parameter of 0 or none keeps Lua's |

SP has no host, join, invite or leave of its own. There is one session: the Coop session is SBO's own
(`sbo host`, `sbo join`, `sbo invite`, `sbo leave` and SBO's menus). SP is a mode played inside it. `sbo sp host`,
`sbo sp join`, `sbo sp leave` and `sbo sp invite` are refused with the usage line.

### SP's menu

SP has a full-screen menu of its own in Stellar Blade's Settings-page widgets (`ui/menu.lua` for its rows,
`ui/menu_view.lua` for the drawing). It opens from:

- the first row of SP's page, Open Survival Protocol (it closes the SBO menu first);
- the cabinet spot (PROTOCOL) and Kaya's shop (REWARDS) in SBO Xion;
- the SP clerk's Survival Protocol (PROTOCOL) and Beta Seeds shop (REWARDS) choices;
- `sbo sp menu [tab]` in the console.

It opens in the game world only. It refuses with the game paused or showing a menu, also a menu held while the world
runs on (`no_pause`), in photo mode, during a cutscene or while another screen holds the input. The same reasons close it, as do a map change and `sbo ui reset`.

| Tab | Left list | Rows |
| --- | --- | --- |
| PROTOCOL | SP's tiers | [Who can join](#who-can-join) (left and right change it), Start run (Leave the run while a run is on, Select twice within 3 s), the tier's best wave and clears, its owned colourways, accessories and tracks |
| REWARDS | SP's tiers | The wallet, then the tier's rewards with Owned, Locked, Needs ..., Not for sale or the price. Select twice within 3 s buys |
| JUKEBOX | none | Track (left and right step through SP's unlocked tracks), Play or Stop, Now playing. A close stops a track the menu started |
| SETTINGS | none | Music volume and SP sounds: Quieter, Normal or Louder |

LB and RB on a pad, E and Q on a keyboard, or a mouse click on a tab, change the tab. Up and down move. Right or Select goes from the left
list into the rows. Left and Back go back to the list. Back on the list closes. The mouse picks a tab, list item or row once it moves onto it.
Every action works by pad and by keyboard and mouse.

Its art is Survival Protocol's own, read from `Mods\StellarBladeOnline\SurvivalProtocol` (SBO's SP asset archive puts
it there, see [assets/sp](../../../assets/sp/README.md)): the focused tier's three background layers
`Backgrounds\<d1..d5|omega>\sp_bg_<tier>_<L0_sky|L1_far|L2_mid>_2048x1152_v02.png`, dimmed under Stellar Blade's
menu shades. The detail pane's icons come from `Icons\` (`sp_icon_<n>_<colour>.png` for a tier, `reward_*.png` and
`track_<role>.png` for rewards and tracks, their `_sil.png` silhouette when not owned). One PNG is imported per frame
at most. Two tiers' backgrounds are held at a time. A missing file leaves the black screen behind it and is logged
once. The record, the owned counts, the jukebox and the audio need SP's scripts (`legacy/`): without them those rows
fall back to the catalogue or to one row that says why.

### SP's page

The SBO menu's Modes tab has a Survival Protocol row while SP's SBO mode is installed, in every session state.
Select opens SP's page and puts its title on the status line. Back returns to that row. LB and RB (Q and E) reach the
tab like any other. Every row works by pad and by keyboard and mouse. Each row runs its
`sbo sp` word through the console's checks, so `sbo off` refuses it and the log line is the console's. The answer
shows as the note under the rows.

| Heading | Rows |
| --- | --- |
| (none) | Open Survival Protocol: closes the SBO menu, then opens SP's menu on PROTOCOL |
| Runs | Leave the run, while a run is on: a second Select within 3 s runs `sbo sp back`. Then one row per tier of SP's catalogue, its name and Open or Locked. Select on an open tier runs `sbo sp start <tier>`. A locked tier says to clear the one before it in SP |
| Runs | Not available now, when the catalogue cannot be read or the save is not a coop save: Select shows why |
| Beta Seeds: n | SP's rewards under a heading per tier, each with Owned, Not for sale, Locked, Needs another reward or its price. A refused buy answers at once. Otherwise the first Select asks and a second Select of the same row within 3 s buys |
| Outfits show after a game restart | A note under the shop |

A heading with no row under it is not shown. The page is never empty.

### The function wheel

Slot 6 of the [function wheel](../../players/interface.md#function-wheel) (D-pad Right held, or F1 held) is Survival
Protocol while SP's SBO mode is installed. Its release opens SP's menu on PROTOCOL once the wheel has given the input
back, within 1 s, or says why it cannot. F5 > Modes and the spots still open it.

### The spots in SBO Xion

Two spots in SBO Xion open SP's menu: the cabinet on PROTOCOL, Kaya's shop on REWARDS. Within 1.5 m of the cabinet the
hint reads `F5  Survival Protocol`. Within 2 m of the counter of Kaya's shop the talk prompt shows at her. The interact
button, F5 or View held on a pad opens the menu there.

The cabinet spot is in the underground district at (-84, 6875, -962), between the pillars next to the vending kiosk,
read in game on 3 December 2026. There is no cabinet model yet. The shop's spot is at (-8177, -1880, 30) in front of
Kaya, who is one of [Xion's residents](../../world/residents.md).

The menu's Start run starts the run as the page does. EVE first leaves SBO Xion for her last coop save. After the
run she stands where that save put her, not at the cabinet.

### The SP clerk in SBO Xion

A Xion guard, the SP clerk, stands beside the stall keeper at the vending kiosk. Talk to him with the game's own Talk
prompt. His choice box lists `Survival Protocol`, `Raid bosses`, `Beta Seeds shop` and End Conversation. Each of the
first three plays the end of his dialogue. 3 s later, once the game is not paused and holds none of its menus
(`no_pause`), SP's menu opens on PROTOCOL, the SBO menu opens on the raid page's first raid row, or SP's menu opens
on REWARDS. The labels are the menu's words in the menu's language, written when he comes. The kiosk's machines stay scenery. The two spots above
stay as they are.

He comes at each SBO Xion load with SP installed, on any save. `xion/clerk.lua` does this in memory for the game run
and saves nothing:

1. Three unused test rows of `TheaterSelectDataTable` get the labels and the exec `Success4`, his graph's End
   Conversation: `Test_TS_SYS01_Spotter_Choice_1` (ID 180), `Test_TS_SYS01_Spotter_Choice_2` (181) and
   `Test_TS_Emil_Choice_2` (185). Each is checked, written and read back.
2. `spclerk on`: the native part points the cache entry of his choice list `TS_Xion_Barry_Choice_TEST` at those three
   rows and Barry's End Conversation `TS_Xion_Barry_Choice_TEST_4` (`native/src/online/modes/sp/xion/clerk.h`, a copy
   of Night Operation's `roxanne.h`). He comes only once the `spclerk` line reads `on`, so the list's own rows (Barry's
   shop and two SubQuest017 rows) never show. Until it reads `on` Lua asks `on` again every 2 s (a load can keep the
   rows' gate shut). After 10 s without `on` the clerk stops for that load.
3. The unused spawn row `Test_Dialogue_01_E_CharS_022` (ID 75024022) becomes a ZoneEvent spawn of `N_XionGuardA` in
   zone `Zone_SBO_Xion`, at `TeleportPoint_Xion_MultiPlay`, with SaveType 0, no path and the graph
   `Xion00_NPC_Barry_Test`. Its despawn filter `LV_TempTestMap_LevelTargetFilter_001` (ID 6604001) is pointed at it.
   Then `CreateSBZoneEvent(0, row)`. He is looked for every 3 s until +30 s and moved to the kiosk at
   (-484.6, 6624.0, -962), yaw 159.

Leaving SBO Xion takes him with the map and asks `spclerk off`. `sbo off` fires `CreateSBZoneEvent(5, filter)` while
EVE is in SBO Xion. The native part takes no request after `sbo off`: his list keeps our four names until the game
restarts. Only his test graph shows that list. No other SBO module edits these rows.

`sbo sp clerk` (or `sbo sp clerk status`) gives his step and the `spclerk` line. `sbo sp clerk here` moves him to
EVE and logs the place as a `KIOSK={...}` line, to set his place after a game test. `sbo sp clerk go`, a test tool,
moves EVE to 1.5 m from his place at the kiosk, in SBO Xion only. It declares no travel to the SBO relay, so Online
refuses it like the other test words. The log lines start with
`[SBO][SP] clerk:`.

## A run from the coop save

`sbo sp start <tier>`, the page's tier rows and the cabinet start a run the same way:

1. SBO checks first. A refusal writes no file and asks nothing of the native part. It refuses after `sbo off`, off a
   coop save, before the Steam link is up, in a Coop session as a guest (the host starts the run), for a tier SP
   does not list or has locked, while a run is under way, while Night Operation's shop screen is open or its run is
   on, while an SBO lobby session record is open or while `sbo-result.txt` holds an unpaid run. It also refuses when
   `sbo-status.txt` has no `sprun` line (the native part is off or older) and while SP's rows or its condition pak
   are missing (see [SP's rows and its condition pak](#sps-rows-and-its-condition-pak)).
2. In SBO Xion, EVE first goes back to the coop save (`sprun back`). The start goes on 5 s after she is there
   (`Run.SETTLE`). A start on the frame her map load ended crashed SB in the stage's load.
3. SBO writes SP's run request `sbo-sp-request.txt` with a new run id, then asks `sprun start <tier> <stage>`. The
   stage word is the tier's stage in SP's catalogue.
4. The native part checks the game state, makes SB's full save of the coop save and waits for its write. It then
   starts SP's stage through SB's Boss Challenge entry. The game's own Boss Challenge screen never shows. SP arms the
   run from the request.
5. SP writes `sbo-result.txt` at the end: a clear, a death or its own leave (ESC or its EXIT row, `ended=quit`). 3 s
   later SBO asks `sprun back`. After a won or a lost run SBO first shows the end page (see [The end page](#the-end-page))
   and asks `sprun back` on its confirm, 3 s after the result at the earliest, or 30 s after the result. SB reloads the coop save as it was before the run. A way back that the game refuses
   for now (a cutscene, photo mode, the death screen past its prompt) is asked again every 2 s.
6. The run's Beta Seeds are paid on that save once (see [Payout](#payout)).

`sbo sp back` and the page's Leave the run end a run at once. A host or a solo player waits
until her start is answered. The game's own Exit buttons still lead to the title: load the coop save there.

SBO removes the request after a refusal, a result, the game leaving the run and at each Lua load with no run on. It
tries again each tick until the file is gone, so a request left behind never arms a later run.

A Lua reload during a run takes it up again from the native part's status line.

The outcome of a run goes to `UE4SS.log` as `[SBO][SP] run over: …`. No notice shows on screen.

The run's modifiers (two rolled on waves 5 and 15 plus the [upgrade cards](#upgrade-cards)) show as chips in the right column under the enemy roster: an icon and
the name on a dark plate, with a few words of the upside (green) and the downside (red) under the name
(`upShort` and `downShort` in `legacy/generated.lua`). The full text shows in the splash as the modifier is rolled. The chips stay clear of the partner card, the feed and chat, the
hazard banner, the wave counter, EVE's HP and the game's skill point gauge that shows after a kill (the second chip and
the ones after it sit under it). Five chips fit: two random modifiers and three cards.

### Upgrade cards

After waves 4, 10 and 14 a row of three cards shows above the wave counter for 12 s. The fight goes on: no pause, no
cursor. A wave break shorter than that leaves the row up into the next wave. After wave 10 and in a wave whose end SP does
not report the row comes with the count of the next wave.

A card is one of SP's run modifiers (`legacy/generated.lua`). It shows the modifier's name, its full upside and its full
downside, so a card that takes jumping, sprinting or dash attacks away says so. The random modifiers of waves 5 and 15
stay. A card is on for the rest of the run and gets a chip. Her own card is on at once. The enemy card is on from the count
of the next wave in every game, so each enemy has the same speed, size and strain for every player. A splash names the
card and that wave as the vote ends. No card comes twice in a run and none is a modifier she has.
Tachy Unbound is no card.

| After wave | Cards | Who picks |
| --- | --- | --- |
| 4 and 14 | Her own: 30 modifiers that change EVE alone | Each player her own, for her game only |
| 10 | Enemy cards: 19 modifiers that change the enemies' effects, speed, size or strains | The team, one vote each |

| Pick | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Take a card | Hold 5, 6 or 7 for 0.4 s | Hold RB, press D-pad Right: the marked card |
| Mark the next card | - | Hold RB, press D-pad Left |

With no press the first card is hers when the time ends. A card she marked and did not take is hers in the last second.
1 to 4 are SB's own Beta and Burst skill keys and 5 to 0 are bound to nothing, so each card shows 5, 6 or 7 before its
name. The game gets the pad's presses too: SB leaves no button free. D-pad Left held 0.3 s still opens the emote wheel and D-pad
Right held 1 s the function wheel. The row hides and reads no key under a menu, while the chat box is open and in photo
mode. Its time goes on then, except in the pause menu of a player alone.

Her own three are picked from the run id, her SteamID and the wave (`cards/cards.lua`). No line is sent. Her own cards are
left out when a shared run picks its random modifiers, so every game still rolls the same ones (`rlTeamMods`). A player who
has the rolled one as her own card gets another own modifier in its place (`rlModInstead`).

Time Dilation slows the enemies. It is offered and rolled only in the run of a player alone (role `solo`). Should another
player come in anyway, it no longer slows them from the next wave on (`rlMobSpeedSet`).

The team vote (`cards/vote.lua`) uses three mode words:

- `spvote <run> <id> <a> <b> <c> <left>`, the host's offer: `id` is the wave, the cards are places in `GEN.MODS`, `left`
  the seconds left. Every game shows these three. The host sends it again to a player who becomes a voter while the vote
  is open: she was held for the next wave, or her link was gone.
- `spvoted <run> <id> <1-3>`, a player's vote, to everyone. The first one of each player counts. A down player votes. One
  who waits for the next wave or is on her way does not. A game that has voted says it again to a new voter.
- `spchosen <run> <id> <place> <on>`, the host's result: the card with the most votes, the lower number at a tie. It comes
  once everyone has voted or the time is over. One whose link went during the vote is waited for. `on` is the wave whose
  count puts the card on: the next one, or the one after it when the wave is already won, since the line takes up to a
  second (`rlTakeCard`).

`spvote` and `spchosen` count from the host of the Coop session only. The enemy card also goes on the host's state line
as `<on>:<place>`, waves 11 to 14. A guest who missed the result or joins later takes it from there. Alone the vote is her pick.

A down player picks too. Her game sends the EVE effects of all her modifiers again a second after she stands up
(`rlEveRows`), since a respawn gives her a new pawn.

The cards end with the run, a map load, `sbo off` and a Lua reload. EVE's death ends them in a run alone. A guest who
lost the link gets her open cards again. A team vote comes back with the time that is left.

### The end page

After a won run (`ended=clear`, or `ended=host` with `final=1` for a guest whose host won) SP's own menu opens by
itself in the arena as PROTOCOL COMPLETE, before SBO sends EVE home. It is drawn with Stellar Blade's widgets like the
rest of SP's menu. Its rows: the tier and its name, Waves survived (`<waves> / 20`), Beta Seeds earned (`+<n>`, the
payout's own figure from `economy/rules.lua`), Now open (the tiers the run's clear opened, only when it opened one)
and Return to Stellar Blade Online. The detail pane reads
`New in the shop: <name> (<price> Beta Seeds), …` for each reward the shop sells now that it did not sell at the start
of the run, counting the run's seeds. With none the line is empty. A raid shows "Raid boss defeated" and only the tier,
Now open (when the raid opened a tier) and Return rows. The status line counts the seconds to the way back.

A lost run (`ended=fail`, or `ended=host` with `final=0`) shows the same page as RUN OVER, solo too. It opens 3 s after
the result, once SP's own fail screen has shown. A guest who only waited gets it with 0 waves and 0 Beta Seeds. When the
host left, the line under the title says so. Any refusal of the open that lasts 3 s sends EVE home, a pause too: Stellar
Blade's death screen may pause the game. A leave, a quit and a lost raid have no page.

After a run with other players each of them has a row before Return: her name and, when she was not playing at the end,
her state (down, waiting, on the way, away, out of the run).

Select (A or Cross on a pad, Enter on a keyboard) or a mouse click anywhere confirms. Back, the menu key and the tabs
do nothing there. Without a confirm the way back goes 30 s after the result. The screen opens with the menu's own
guards: a pause closes it and it opens again after. A cutscene or a missing game world that lasts over 3 s skips the
screen. Eve goes home. `sbo sp back`, the game leaving the run and
`sbo off` end it as before. Host and guest each see their own screen and leave on their own confirm. After a Lua
reload mid-run the screen has no shop line and no Now open row.

Now open compares SP's tiers at the run's start (`run/run.lua` keeps the list) with SP's catalogue after the result
(`economy.opened`). When no win screen came on screen before the way back (skipped, refused until the 30 s or no
summary), the way back says each of those tiers in its own notice: `Survival Protocol: <name> is now open.` A won run
that opened no tier gets `Survival Protocol: protocol complete.` in its place (`ended=clear` says won also when the
summary could not be read). A lost run gets no notice, except
`The host left. The run is over.` on a guest whose page did not show. SP's own PROTOCOL COMPLETE splash, which named the tiers in a
run outside SBO, does not show in an SBO run.

### The native part's words

Lua writes `sprun list`, `sprun start <tier 1-6> <stage word>` and `sprun back` to `sbo-request.txt`. The stage word
is 1 to 40 of `A-Z a-z 0-9 _`. `sbo-status.txt` gets one line:

```
sprun=<verb> asks=<n> why=<word> tier=<t> saved=<0|1> start=<al> arrived=<0|1> back=<al> returned=<0|1> left=<0|1> ended=<none|results|death> newest=<slot> slot=<slot> held=<byte>
```

`sprun=off` before the first request of a game run. `sprun=fault asks=<n> where=<text>` after a fault, which stops
the part until the game restarts. `-` is a value not read or a call not made.

`why=` is `none` or the refusal: `off`, `build`, `fault`, `client`, `names`, `coop`, `slot`, `newest`, `busy`, `run`,
`retry`, `flow`, `phase`, `warp`, `camp`, `reload`, `logic`, `theater`, `photo`, `nosave`, `inzone`, `manager`,
`queue`, `unsaved`, `timeout`, `key`, `game`, `nostart`, `left`, `dying`, `exiting`, `source`, `notrun`, `notarena`,
`stuck` or `verb`. `native/src/online/modes/sp/run.h` says what each means. `newest` refuses a start when the title's
newest save slot is not the loaded slot: SB builds the arena loadout from the newest slot.

`stuck` means SB refused its reload after the run's flags were written. Quit to the title without saving.

The native part runs on the game thread behind its own fault latch. `held=` is read for the game test only.

For the SP clerk, Lua writes `spclerk on` and `spclerk off` (`Command::sprun` 4 and 5 in `link/protocol.h`, through
the `sprun` dispatch). `sbo-status.txt` gets a second line after the `sprun` line:

```
spclerk=<unread|absent|on|off|other> asks=<n> want=<on|off> why=<none|unread|absent|other|name|alloc|busy|net|gate>
spclerk=fault asks=<n> where=<text>
```

`off` is the list's own four rows. `absent` means SB's select cache has no entry for the list. `other` is an entry
that holds anything else: it is never touched. The swap runs on the game thread from the `sprun` part's tick, under
its own fault latch and the rows' gate (net mode 0, no logic task in flight), so not after `sbo off` or after a
fault of the run part.

## Coop sessions

A run is played in the normal SBO Coop session: any session we host that is not a match lobby (`sbo host`, the
menu's Host a session). SP has no session of its own kind: it runs inside SBO's. A match lobby does not carry SP's
lines: `sbo sp start` refuses there.

### Who can join

The row Who can join stands above Start run on SP's menu. The focus starts on Start run. The last choice is kept in
`sbo-sp-who.txt`. Before the first one it is Friends while we host, else Only me.

| Choice | Word | What Start does |
| --- | --- | --- |
| Only me | `me` | No one is offered the run. With no session it is a solo run. In a session SP reads no one linked until it is over |
| Friends | `friends` | The linked guests are offered the run. With no session SBO opens a Friends only one for `C.CAP` players, waits for it, then starts the run |
| Anyone | `public` | Off, see below |

- What would refuse the run (a locked tier, an unpaid result) refuses before a session opens.
- A session that does not open within 30 s starts no run. Neither does a run refused once it is open. A notice says
  that the run did not start.
- In Online on an SBO server without invites the start must name the guest. Friends then waits until one is linked,
  also in a session that is open with no one in it. A notice says so once. The line `open to join` shows meanwhile.
  Then the run starts by itself. The wait has no limit: `sbo leave` or a start with Only me ends it.
- A run that named no guest on such a server is open to no one: no line shows and a friend who links reads that she
  plays in the next run.
- A guest has no such row: the host starts the run.
- After a Lua reload of the host the choice of the run under way is forgotten. In a Coop run on a coop save the linked
  guests are then offered it.

Anyone is behind one constant, `C.PUBLIC` in `coop.lua`. It is `false` until four players share the same enemies. With
it off the choice is not listed, `sbo sp start <tier> public` refuses, no lobby is made public by SP, no player is let
in unasked and the session list says nothing of a run. With it on:

- With no session SBO opens a Public one. In a session that is not public the start refuses.
- The host's game answers `allow` for each player at the door from the start until the run is over. No question shows
  (`online/session/join.lua`). The block list comes before.
- While the door is open in Online, the rules word of the host's row in the session list ends with
  `_sp<tier><wave, two digits>`. `online/session/ui/sessions_model.lua` reads it back.
- The offer ends with ` public`. A player who found the lobby in the session list and is no Steam friend of its host
  leaves the session (`leave`) once she left the run. She leaves too when she is not in the arena 90 s after her first
  offer. The time of a travel under way does not count. A run that ended for everyone keeps her there.

### Back after a lost link

A guest whose link to the host is lost has 60 s to come back (`C.WAIT_S` in `legacy/coop.lua`). The native part's
rejoin does the work: 3 tries in 60 s. A host who is silent while the link still stands counts as a lost link too.

- `sbo-sp-link-in.txt` then has ` wait=1`. SP holds her at her wave: no wave starts on her side and a death leaves her
  down (`waitLink`).
- She waits until the first line of the host after her return. In the wave she left she plays on. In a later wave she is
  held until his next wave, as a player who joins late.
- Her run ends with `ended=host` when 60 s pass, when the rejoin fails or when the host is in another run by then. A
  host who left on purpose ends it at once, as before.
- The host's run keeps its number and its phase marks while no one is linked.
- A host who won keeps saying `win` with that run's number for 60 s, from home too, or until his next run. A guest who
  was away at the win reads it when she is back. She gets the final bonus, the clear and the next tier.
- Her place in the run is kept for 75 s (`C.STAY` in `coop.lua`), longer than she waits. No other guest is offered it
  meanwhile. The Steam lobby keeps no place: when another player took the last one there, she cannot come back.
- The waves she missed are not paid: they count into `joined`. When the team wins while she is held, wave 20 is missed
  too. `waves` and `final` stay true. The sub-boss bonus is lost once `joined` passes 10.

Not tested in the game: her enemies of the wave she left, after her return.

### Find a run and Quick join

Both are behind the same constant `C.PUBLIC`. With it off neither row shows. `sbo sp find` and `sbo sp quick` then
answer with the usage line, which does not name them. With it on both show under Start run, in Online only and while
EVE is in no session.

| Row | Word | What it does |
| --- | --- | --- |
| Quick join | `sbo sp quick <tier>`, `sbo sp quick off` | Joins the best open run of the tier, else hosts a public run of it |
| Find a run | `sbo sp find` | Opens the [Sessions screen](../../players/interface.md#sessions-screen) with the public runs alone. Each row reads the host, the tier, the wave and the players |

`run/find.lua` runs Quick join. It asks for `list public` and takes the rows with the tier, a free place and a wave up
to `C.LAST_JOIN`. The lowest wave comes first, then the most players, then the best ping. It joins one, at most three
one after the other. A lobby that does not take EVE within 12 s, or a host who does not let her in within 30 s, counts
as a failed try. Then it hosts a public run. A notice says which of the two happened. While it runs the row reads
Searching. Select on it ends the search, the join or the session on its way. A tier that is locked for EVE refuses
before the search. Two players who press Quick join together both host.

### The offer

- The host's `sbo sp start <tier>` (or the page) starts the host's run. Once SB's entry has started it, SBO offers it
  to the linked guests every 2 s: `spoffer <SP's version> <tier> <run id> <wave> <SteamID>[,<SteamID>…]` on the mode
  line. The line reaches every member, so it names who is meant.
- `C.CAP` in `coop.lua` is the number of players of one run, the host included: 2 for now. Named are the first linked
  guests who are not in the run, as long as a place is free. A guest on her way keeps her turn. The start goes with
  any number of guests linked.
- `C.LAST_JOIN` is the last wave with an open door: 17. No offer goes from wave 18 on, nor once SP's wave file says
  `state=end`.
- A linked guest who finds the door closed or the run full is told once: `spnext <run id> <SteamID>[,<SteamID>…]`. She
  reads that she plays in the next run. She is offered this one all the same when a place gets free.
- In Online the SBO server must know a guest before she joins. The host's game asks it with
  `POST /v1/me/sp/runs/<run>/invite {character, steamid}` for each guest a place is free for. She is offered the run
  only after the server said yes. An invite with no answer, an http 5xx or a 429 is asked again after 10 s. After any
  other refusal the next guest gets the place. One run takes 16 different guests at most.
- An older server has no `invites` in `GET /v1/me/sp`. Its start route names the first linked guest. Only that guest is
  offered the run.
- After a Lua reload of the host in Online no one new is offered the run.
- A join the server answers with `late` (the host's result or her own is in) ends her trip. She reads that the run is
  over for her.
- The guest's SBO then starts its own run of that tier with role `guest`. SP decides whether the tier is open for the
  guest. A start her own SBO refuses is tried again after 10 s.
- She answers at each change with `spstate <run id> <word> [reason]`:

  | Word | Meaning |
  | --- | --- |
  | `coming` | On her way to the arena |
  | `wait <reason>` | Her game cannot travel now: the native part's refusal, or `server` |
  | `hold` | In the arena, held until the next wave |
  | `play` | In the run |
  | `away` | In the run, with the pause menu or a held menu open for more than 30 s |
  | `no` | Out of this run. She is not named again. From the host: he left the run before its result |

  `hold`, `play` and `away` come from her `sbo-wave.txt`. The host counts a word for its sender only. A guest who links again
  is asked anew.
- A refusal that passes by itself (`flow`, `phase`, `warp`, `camp`, `reload`, `logic`, `theater`, `photo`, `nosave`,
  `inzone`, `queue`, `dying`, `busy`) keeps the guest's trip. SBO removes SP's request, then writes it and asks
  `sprun start` again every 2 s. The same goes for `sprun back` out of SBO Xion. In Online a join that got no answer, an
  http 5xx or a word that passes is asked again after 10 s. A notice says once why she waits. Any other refusal ends
  her trip. A host's or a solo start is never tried again.
- Leave the run works while she waits. Her trip also ends when no offer has named her for 10 s of play (40 passes, so a
  loading screen does not count).
- A run she has left is over for her: SBO never takes it up again. In Online the outbox names it, also after a Lua
  reload. A Coop run left before a Lua reload is taken again when the host offers it.
- A host whose SP has another version gets `no`. She reads `Survival Protocol: you and the host need the same SBO
  version.` once. Her game neither joins nor travels.
- Only the host of the Coop session offers a run. A `spoffer`, `spnext`, `spvote` or `spchosen` line from any other member is refused. So is an SP
  line that speaks as the host (`h` first). Each sender's first refusal is logged.
- SP's own lines go through SBO as they are. SBO never reads them. The host's SP keeps the newest line of each guest
  (`legacy/coop.lua`). It counts a guest while her line says `arena` or `run` in his run and is at most 8 s old. A
  guest's SP reads the host's line only. The lines carry SP's own version (021). Lines of another version are not
  used.
- The host's SP also sends a state line: `h spst <version> <run> <modifiers> <events>`. The modifiers are
  `<wave>:<place in GEN.MODS>`, joined with `/`. The events are his last 3 phase events, `<number>:<type>:<name>`. The
  line goes out once at each change and once for each guest who comes into the run or comes back after 8 s of silence.
  It is not repeated. The host line names only the newest event: a guest who missed one between two reads takes it from
  the state line and runs both in order.
- A guest who joins past wave 1 gets what the earlier waves set for the whole run (`rlJoinCatchUp`): one life, the
  modifiers of waves 5 and 15, the enemy card after wave 10 and Omega's faster enemies. The state line names the modifiers
  and the card. Without it she picks the modifiers from the run id.

The relay's files:

- SP writes `sbo-link-out.txt` in `Mods\StellarBladeOnline\SurvivalProtocol\`: lines `<seq>|<line>`, the newest 64. SBO
  sends each line with a seq above the last one taken on the mode line with word `sp`, 2 a pass at most. Lines from
  before the Lua load, or that come while no one is linked, are not sent. The file is not read while no one is linked.
- SBO writes `sbo-sp-link-in.txt` in `Mods\StellarBladeOnline\`: first
  `link=<up|down> role=<host|guest|none> n=<players>` with ` rev=<k>` (online.group's revives of us in this run, none
  while 0) ` fail=alldown` and ` wait=1` (below) when they apply, then `<seq>|<steamid>|<line>` for each `sp` line heard, with its
  sender's SteamID, the newest 64. The seq only rises. The first pass, the session's end and `sbo off` write `link=down`. Without SP installed the file is not
  written. `n` is 1 + the linked members, in a run 1 + the linked members of that run. With no one linked it is the
  fake count of `sbo sp players`, or 1.
- SP writes `sbo-wave.txt` in its folder: `run=<id> wave=<n> seq=<k> state=<hold|run|end> joined=<n>`, with
  ` down=1` while she is down at a wave start and ` away=1` while she is away. `joined` is the first wave the player plays
  plus the waves she missed after a lost link ([Back after a lost link](#back-after-a-lost-link)). The
  `sp_party` export (`n()`, `in_run()`, `wave()`) hands the player count, the run's phase (`in_run()` is true while
  the phase is `run`) and that line (`{run, wave, seq, state, joined, down, away}`, the last two booleans, nil when the file is missing
  or bad) to `online.group`. Its `tier()` is the run's tier while `in_run()`, nil otherwise, for `fight.classes`.

Both files are rewritten whole through a `.tmp`, a remove and a rename. A reader takes the `.tmp` while the file is
missing.

The pause menu pauses only your own game. The friend plays on. While a friend is linked, SP makes EVE unhurtable as
the pause menu opens (`PAUSE SHIELD` in `UE4SS.log`). Damage comes back 2 s after the menu closes, so an enemy frozen
mid-swing does not land its hit. Each shield (pause, boss entrance, arena load-in, phase test) keeps its own end.
EVE becomes hurtable only when no shield is on (`rlShieldEnd`): the shield that ends last puts damage back. A pause
inside a boss entrance shield or the load-in shield ends without making EVE hurtable while that shield is on. A run
that ends in the pause menu puts damage back at once unless another shield is on. A solo pause changes nothing.

An SB menu can also stay open while the world runs on (`no_pause`: the kit's `menu_held`, handed to SP's scripts as
`legacy/host.lua`'s `menu_held`). SP treats it as a pause for the shield and its HUD: EVE is unhurtable while the menu
is held and for 2 s after it closes. SP's HUD, the hazard banner and the hazard overlays are hidden while it is held.
The hazards and the tier abilities run on. While the shield is on SP sends EVE none of its `RL_HZ_E_` rows (hurt,
stun, slow) from a hazard, a tier ability or a modifier: nobody has shown that `bCanBeDamaged` stops them. The
enemies' rows (`RL_HZ_M_Stun`) still go. The stuck-enemy, wave and win clocks shift only after a real pause. Without
`menu_held` in the kit nothing changes.

`sbo off` stops SP's timers, so a shield would never reach its own end. SP's relay tick calls `legacy/host.lua`'s
`halt()` while SBO is off. It ends every SP shield that is on (pause, boss entrance, arena load-in, phase test) and
puts damage back (`SHIELDS OFF (sbo off)` in `UE4SS.log`). With no shield on it writes nothing. A shield end still
pending does nothing.

SP also stops when the loader turns this module off (`off_modules['online.modes.sp']`, set when its wiring raises).
The loader then sets every export to its stub, the relay tick too. It calls no off hook of the module. So
`legacy/host.lua`'s guard calls `halt()` itself: each game-thread callback of SP that comes while SP is off (a hook, a
map hook, `ExecuteInGameThread`) ends the shields first (`SHIELDS OFF (SP off)`). A callback from UE4SS's timer thread
does not: it must not write game memory.

Ghosts stay `online.partner`. Revive stays `online.group`. Shared enemies stay `fight.enemies`. SP's partner puppet
stays off in SBO mode: the partner is not seen in the arena.

With `no_pause` on, SB's menus keep the world running in a Coop session (`online/session`). `legacy/host.lua` hands
SP's scripts the kit's `menu_held` (`RL_SBO_MENU_HELD`), read also with the kit off. The pause menu plays the title's
`Menu_Start` / `UIStudio` sequence. 0.5 s later SP takes the game paused or a menu held as the pause menu: the run
goes on. With neither it takes the sequence as an exit to the title and stops the run. SP's HUD is hidden while a menu
is held. The hazards, the tier abilities and the stuck-enemy, wave and win clocks keep running, as the world does.
Without `menu_held` in the kit nothing changes.

The SBO lobby has no Survival Protocol match mode: a match lobby does not carry SP's lines. Players use the normal
Coop session.

## Beta Seeds and the reward shop

A Survival Protocol run started from SBO pays Beta Seeds into Night Operation's wallet of this coop save.
SP's rewards are bought with them. The code is in `economy/`.
`economy.lua` reads Night Operation's wallet only through its `seeds` export (`points`, `change`).
While Night Operation is off, nothing is paid or sold.

### Earning

A clear or a fail pays the waves reached times the tier's seeds per wave.
It adds each bonus whose boss died. A quit pays 0.
In a run with 2 or more players `legacy/sbo.lua`'s `settle` picks the words of each result, so the SBO server takes it:

| End of the run | Result |
| --- | --- |
| The team won, the guest played a wave | `host`, 20 waves, the final bonus |
| The team won, the guest only waited | `host`, 0 waves |
| The guest leaves | `left`, her waves |
| The host leaves | `fail`, the cleared waves (`HOST_LEFT`, one line) |
| The guest's game crashed (Online) | `left`, the waves of `sbo-wave.txt` |
| The host's game crashed (Online) | `quit`, 0 waves |

A payout of 0 (a quit, or a run that reached no wave) gets its ledger line `done` at once.
The wallet is not changed and no notice shows.

| Tier | Per wave reached | Sub-boss bonus | Final boss bonus | Full clear (20 waves) |
| --- | --- | --- | --- | --- |
| 1 | 1 | 5 | 15 | 40 |
| 2 | 2 | 7 | 20 | 67 |
| 3 | 2 | 10 | 25 | 75 |
| 4 | 3 | 12 | 30 | 102 |
| 5 | 4 | 15 | 35 | 130 |
| 6 | 5 | 20 | 60 | 180 |

### Prices

A colour version costs 15, an accessory version 25 and a track 15.
Each price is multiplied by the tier factor and rounded down: tier 1 x1, 2 x1.5, 3 x2, 4 x2.5, 5 x3, 6 x4.
A reward of kind `prime` costs 150.
A reward of a kind other than `colour`, `accessory`, `track` or `prime` has no price: `sbo sp shop` shows it as
`not for sale`.

A reward is for sale only when its tier was cleared at least once.
An owned reward is never sold: owned in SP's catalogue or in SBO's bought list.
A reward with `needs` ids is sold once all of them are owned. SP's catalogue says which ids a reward needs.
SBO's repository holds no reward name: the names come from SP's catalogue.
A bought outfit shows after a game restart.
With SBO installed a won run unlocks no outfit version: SP owns a colour or accessory version only when it was bought
here. Wins in SP alone (SP's `progress.txt`) no longer own versions inside SBO, so the shop sells them. SP's DekCNS list
`survival_protocol_outfits.dekcns.json` names only the bought versions. Tracks are earned as before.

`sbo sp buy` takes the reward's number in `sbo sp shop` or its id.
An id is a word with an underscore, as `d1_c2`. A number is read first.
While a payout or a purchase is still pending, a buy answers that it is still being settled. Try again in a moment.

### Payout

`main/pass.lua` ticks `M.sp` every 250 ms. After the bridge, the economy works at most every 2 s.
It settles the ledger, then reads `sbo-result.txt`.
It pays the run when the result names this player's SteamID and coop slot index and the ledger has no line for it.
A result for another slot of this SteamID stays on disk for its own save: `economy.request` refuses until that save's
ledger has its line.
A result for another SteamID is not held: the next request lets SP write over it.
A file that is half written, of another `version` or with a bad number is logged once and not paid.
While Night Operation's shop screen is open or its run is on, the payout waits for a later check.
The notice says `Survival Protocol: +N Beta Seeds, M in all.`
When the ledger, the bought list or the wallet cannot be written, the notice says the seeds could not be saved, once per
run. `UE4SS.log` says why.
`Ledger.pay` marks that case with a third value, `unwritten` (`Ledger.UNWRITTEN`).
For the wallet, the mark comes from the `seeds` export's `change`. The notice follows the mark, not the words of why.

Each payout and each purchase has a ledger line: `pay <run id>` or `buy <item id>`, the amount, the wallet count before,
the state. The line is written `pending` before the wallet changes and `done` after.
A pending line is settled by the wallet count alone, so a crash never pays twice.
A count that matches neither side marks the line `unclear`, changes nothing and is logged.
An `unclear` line keeps its key, as `done` and `pending` lines do: the same run, item or key is never paid or charged
again. Only a `dropped` line frees its key.
A rewrite keeps only the newest 100 `done` world tier lines (`pay wt-<n>`, `Ledger.WORLD_KEEP`). Every other line
stays.
The 2 s check parses the ledger only when the ledger or `sbo-result.txt` changed, or a line is still `pending`.

A ledger line that does not parse stops the ledger. Nothing is paid or bought. The file is not rewritten, so the line is
not lost.
The check logs `<ledger file> needs a look` once. `sbo sp pay` and `sbo sp buy` answer the same.

A file of SBO's that exists but cannot be opened is never written over.
The check logs why once and tries again at each later check.
`sbo sp pay`, `shop`, `buy` and `economy.request` answer false and why. They do not raise.

`economy.request(tier, role)` writes SP's run request with a new run id, `<steamid>-<index>-<time>-<counter>`.
The tier is a whole number from 1 to 6. The role is `solo`, `host` or `guest`.
It refuses while `sbo-result.txt` holds an unpaid run of this save, or cannot be read or parsed.
It also refuses while that file holds a run of another save of this SteamID that the save's own ledger has no line for:
`another save has an unpaid Survival Protocol run`.
In Online the start refuses for an unpaid run of any coop save. A run that pays 0, such as a quit, does not count there.
The run (`run/run.lua`) calls it right before `sprun start`, never before a reload of SBO's own.

### The files

| File | Folder | Written by | Holds |
| --- | --- | --- | --- |
| `sbo-night-<steamid>-<index>.txt` | `Mods\StellarBladeOnline` | Night Operation | The wallet: one line, the count |
| `sbo-sp-ledger-<steamid>-<index>.txt` | `Mods\StellarBladeOnline` | SBO | The ledger lines of this coop save |
| `sbo-sp-bought-<steamid>.txt` | `Mods\StellarBladeOnline` | SBO | The reward ids bought, one a line, for every save |
| `sbo-sp-request.txt` | `Mods\StellarBladeOnline` | SBO | The run request: run id, SteamID, slot, tier, role, then kind=raid for a raid and party=<run id> for a guest (the host's run id, kept over a Lua reload). Removed after the run |
| `sbo-sp-who.txt` | `Mods\StellarBladeOnline` | SBO | The last choice of Who can join: `me` or `friends` |
| `sbo-sp-player.txt` | `Mods\StellarBladeOnline` | SBO | This player's SteamID: its digits only, no line end |
| `sbo-result.txt` | `Mods\StellarBladeOnline\SurvivalProtocol` | SP | The last run's result. A request SP refused gives `ended=quit` and `why=<word>` |
| `sbo-catalogue.txt` | `Mods\StellarBladeOnline\SurvivalProtocol` | SP | The rewards, the cleared count of each tier, `sbo=<n>` (SP's SBO mode) and one line a tier: `tier=<1-6>\|<open 0/1>\|<stage word>\|<name>` |
| `sbo-link-out.txt` | `Mods\StellarBladeOnline\SurvivalProtocol` | SP | SP's online-session lines for the partner |
| `sbo-wave.txt` | `Mods\StellarBladeOnline\SurvivalProtocol` | SP | The run's wave, its start seq and state |
| `sbo-sp-link-in.txt` | `Mods\StellarBladeOnline` | SBO | The link state, the player count and the members' SP lines |

SBO writes its files through a `.tmp` file and a rename.
When the rename fails, the complete `.tmp` stays. The file is never written in place.
While the file is missing, SBO reads its `.tmp`.
Seeds belong to a coop save. Bought rewards belong to the SteamID.

SP reads `sbo-sp-player.txt` to find `sbo-sp-bought-<steamid>.txt`.
SBO writes it the first time the economy reads this player's SteamID and coop slot in a Lua load.
`sbo sp seeds` and `sbo sp shop` write it too when it is not written yet.
A later check, buy or request writes it again only when the SteamID changed.

## How it works

| File | Job |
| --- | --- |
| `wiring.lua` | Builds the economy, the run, the relay (`M.sp`), the page (`M.sp_page`), the spots (`M.sp_spots`) and the clerk. `uses` Night Operation (the wallet), the SBO lobby (its record) and raid bosses (its `raid_page`, for the clerk) |
| `commands.lua` | `sbo sp` and its words |
| `coop.lua` | The relay of SP's lines, the host's offer `spoffer` and the guest's answers `spstate`. `sbo sp start` picks the role here: solo, or host in a session. Who can join and the session a run opens |
| `run/run.lua` | The run: the checks, the way out of SBO Xion, the request, `sprun start`, SP's result, `sprun back`, the request's removal |
| `economy/` | Beta Seeds: the catalogue and result files, the ledger, the shop, the payout, the run request |
| `ui/page.lua` | SP's page on the SBO menu's Modes tab |
| `cards/cards.lua` | The upgrade cards: which modifiers are cards, the offers, the 12 s, the pick |
| `cards/vote.lua` | The team vote: its lines, the count, the tie |
| `ui/cards.lua` | The cards' row on screen and its input |
| `xion/spots.lua` | The cabinet spot and Kaya's shop in SBO Xion and their hint |
| `xion/clerk.lua` | The SP clerk: his rows, `spclerk on`, his spawn and despawn, his picks. A copy of Night Operation's recruiter spawn and Roxanne's choices |
| `native/src/online/modes/sp/xion/clerk.h` | The clerk's select cache swap with no Windows call, a copy of Night Operation's `roxanne.h`. `run_game.inc` runs it on the game thread, `run_worker.inc` takes `spclerk on` and `off` |
| `native/src/online/modes/sp/run.h` | The native trip with no Windows call: the guards, the stage pick by its word, the trip's states, the status line. `run_game.inc` reads the game and calls SB on the game thread. `run_worker.inc` takes Lua's requests |

`main/pass.lua` calls `M.sp.tick` every 250 ms, also after `sbo off` (the relay then writes `link=down` once and
does nothing more). The clerk ticks after the relay, also after `sbo off`. The relay runs the run's tick after its own.
The run's tick runs the economy's payout only while no run is under way.

The shared menu code reaches the module only through its exports. `main/ui.lua` hands `M.sp_page` to the menu.
`main/pass.lua` asks `M.sp_spots.hint` for the hint. `main/keys.lua` and `main/input.lua` ask `M.sp_spots.press` before
they open the normal menu.

### Legacy scripts (port phase 1)

SP's scripts at its tag `sp-port-base` (2e9967b) are in `mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/`: all of
them except `spnet.lua`. Each copy has SBO's license lines and one line that names its source. In `main.lua` the
`RL_ONELOOP` line is set to `true`. The other edits are marked `(SBO port)` and named in each copy's source line:
`main.lua` loses its dead UE4SS 3.x timer branch and sends its zone events through one guarded call. One of its comments that named
`SBBlueprintLibrary`'s `CreateSBZoneEvent` with a dot is reworded. `hazards.lua`'s
Ctrl+I hi-res shot only logs a line. `main.lua` logs its wave floor only while the floor is on (`nofloor` unset).
With SBO installed `main.lua` leaves the title menu's `WB_Lobby_Menu_Btn_ShortCut` slot to SBO's `online/entry`: no
hide, no rename, no PressAccept hook. `spmenu.lua` owns an outfit version only when it was bought (see
[Prices](#prices)).

- `legacy/host.lua` loads them when the module starts, in an environment of their own. SP's globals, its
  replacements of `RegisterHook`, `ExecuteWithDelay`, `print` and the other UE4SS functions and its timer queue stay
  there. `_G` and the other modules see no change.
- Each copy is loaded under the name `Mods\StellarBladeOnline\SurvivalProtocol\Scripts\<file>.lua`. SP's own path
  code then finds SP's folder `Mods\StellarBladeOnline\SurvivalProtocol`: SP's state files, its exchange files with
  SBO and its media are there. `legacy/host.lua` makes the folder when it is missing. No file is read from a `Scripts`
  folder of SP.
- The old folder `Mods\RoguelikeMode` of SP's own install is never needed. When it exists, SBO reads it only for the
  check below and for the carry-over. The installed SP must be off: `RoguelikeMode : 0` in UE4SS's `Mods\mods.txt`
  and no `Mods\RoguelikeMode\enabled.txt`. With it on, nothing loads and `UE4SS.log` gets one line that says why.
- Before SP loads, `Host.carry` copies the player's files from `Mods\RoguelikeMode` into SP's folder once:
  `progress.txt`, `sp_state.lua`, `sp_state.bak`, `audio_settings.txt`, `tachy.txt`, `font.txt`, `menu_motion.txt`,
  `mods_midleft.txt`, `no_staged_menu.txt`, `outfits_all.txt`, `progress_before_013.txt`, `sp_state_before_013.lua`
  and `sp_state_before_013.bak`. A file is copied only where SP's folder has none. Each copy goes through
  `<name>.tmp`, its size is checked, then it is renamed. The old folder's files are never changed or removed.
  `sbo-carried.txt` in SP's folder lists each name settled, one a line. A name in it is never copied again, so a file
  the player deletes stays deleted. `UE4SS.log` gets one line with the count of files carried. SP's test, crumb and
  exchange files, `reset_progress_013.txt` and the folders `Scripts`, `Announcer`, `Music`, `Icons` and `Backgrounds`
  are never copied. The menu's icons and backgrounds come from SBO's SP assets only (`assets/sp` or the SP assets archive).
- `tools/install.py --uninstall` keeps `Mods\StellarBladeOnline\SurvivalProtocol`, the player's SP progress, and
  says so.
- SP's timers run from `main/frame.lua` through the `sp_frame` export, once a frame.
- SP's new-object watches (SBCharacter, AIController, LevelSequenceActor) are listed while SP's run is on, each class on
  its own phase. Each class is listed every `Host.IDLE_POLL_S` (1 s), except for `Host.SPAWN_WINDOW_S` (3 s) after
  SP's last spawn ask, when it is listed every `Host.POLL_S` (0.1 s). A spawn ask is a spawn row (kind 0) or a wave or
  boss phase (kind 22) that `runZoneEvent` sent; it sets `rlSpawnAskedAt`. SP's own asks for enemies (the split,
  zombie swap and Tachy rows and the phases SP sends) all go through `runZoneEvent`. The game's own phase chain sends
  waves 2 and on with no ask of SP's, at a phase's end or by its timer 4-18 s after the count. So SBCharacter and
  AIController are also listed every `Host.POLL_S` from SP's first counted wave on a map (`rlWaveCountedAt`,
  `rlWaveLoad`) to the run's end. All classes are listed at once after a map load and when the run comes on.
  SBCharacter listed every `Host.POLL_S` was most of the poll's 22.9 MB of Lua garbage in wave 1 of the run of
  8 December 11:16. The idle rate saves that garbage only before the first counted wave.
- The host lists through core/unreal.lua's `actors_of` in the player's world. It keeps the player from the last list
  while that one is valid and no map load came since. The class hash route only unwraps each actor: the engine already
  leaves out the actors that are gone.
  An actor is keyed by its address. Its name is read only when its address was not in the last list, after a map
  load, for a list made by a walk of every object and for the first list after `sbo off` or the module off. An actor
  that keeps its address between two lists (a pooled body) is not new. A new actor at a destroyed one's address is new
  when the destroyed actor left the list before its memory was used again. A new actor built at that address between
  two lists keeps the old name and is not new: a limit the host accepts for about 165 ms a second of name reads.
  Each watch keeps two tables and swaps them, so no table is made a frame. Pooled bodies show
  only through a new AIController. SP speeds up an intro cutscene at most `Host.IDLE_POLL_S` after its sequence player
  is built, `Host.POLL_S` inside the spawn window.
- SP's AIController notice logs `AICTRL new controller ... s after the last spawn ask` for each new controller seen
  within 10 s of a spawn ask, at most 100 lines a Lua load. A controller seen during a map load or on a map loaded after
  the ask is not logged. SP's SBCharacter notice logs `SBCHAR new body <class> ... s after the last spawn ask` the
  same way, at any age and at most 100 lines a Lua load. With no ask on that map it logs `SBCHAR new body <class>
  with no spawn ask on this map`. A body seen after the window and before the first counted wave is one the window
  missed. These lines size `Host.SPAWN_WINDOW_S`.
- No class is listed every frame, also not after a spawn request: listing SBCharacter and AIController every frame
  held frames for 25-119 ms in GC steps. The game spawns SP's enemies from a zone event, which hands SP no reference.
  So the spawn hide (see Arrivals) sees a new body or a pooled body's new controller up to `Host.POLL_S` late inside
  the spawn window and in the waves. It sees one up to `Host.IDLE_POLL_S` late outside both.
- SP's key binds are read on the game thread with the player controller's `IsInputKeyDown`, at most once in
  `Host.KEY_S` (1/30 s). Each read is a UE4SS call that makes Lua garbage: SP's 51 keys read 30 times a second grew the
  heap 13.5 MB in wave 1 of the run of 8 December 11:16. A pass reads only the keys of binds that can fire.
  `coopmenu.lua`'s keys are not kept at all (see below). Control is read first: 11 of SP's keys are bound with Control
  only and are read only while it is held. The controller is kept between passes while it is valid and no map load
  came.
- SP's `NotifyShowEvent` hooks (`rlShowDispatch` on SBCharacter, on Tachy's class and on each mob's class,
  `rlNativePhaseCallback` on the player's class) are not handed to UE4SS. SB sends that event from its logic task too,
  off the game thread. UE4SS then ran SP's callback on that thread in SBO's Lua state while the game thread ran SBO's
  Lua: the crash of 9 December 20:17:20 in wave 9 (`luaH_getint` under UE4SS's ProcessEvent pre-callbacks on
  TaskGraphThreadHP 14). `UE4SS.log` gets one line `legacy: SP's NotifyShowEvent hooks are not handed to UE4SS`. The
  native part replaces SB's two senders of the event (0x14245b240 for the show data, 0x14268e610 for ASBCharacter)
  while SP's host asks for them: each `sbo_sp_show` call is its ask. Each replacement queues the event as SB passes it
  (the actor's address, the tag and the custom name as FNames) without reading the FName pool on SB's thread, then
  makes SB's own calls. Each frame the host reads up to `Host.SHOW_LINES` (64) events from the queue through
  `sbo_sp_show` and hands each to `rlShowDispatch`, the first callback SP hooked (`rlTachyInit` hooks SBCharacter at
  SP's load, before any other path). `rlShowDispatch` routes `SP_WavePhase` to `rlNativePhaseCallback`. `sbo_sp_show`
  reads the names' text on the game thread and keeps SP's five events (`SP_WavePhase`, `SP_MobAlive`, `SP_MobDead`,
  `SP_TachyDown`, `SP_TachyUp`). The host sees every SP event of every class, where UE4SS called only the hook of the
  class's own function. So SP does not look for a class's own `NotifyShowEvent` inside SBO (`rlMobHook`,
  `rlNativeBindPawn`, Tachy's body): most classes have none and each miss took 32 to 58 ms in a fight. Each of SP's map pre-hooks first drops the events still queued
  (`legacy: <n> show events of the old map dropped at the map load`): SP's pre-hook counts the load, so an old map's
  actor address read after it would pass as one of the new map's. SP's boss trace (`RL_FLAGS.bosstrace`) sees SP's
  five events only. `sbo-status.txt` gets `spshow=<in|waiting|idle|off|refused|fault> queued=<n> dropped=<n>`
  (`queued` counts every event the senders saw). `UE4SS.log` gets `spshow: SB's NotifyShowEvent senders ... hooked`,
  `spshow: idle, SP's host does not ask ...` and a line for a refusal, a fault or events dropped on a full queue
  (1024). While the host asks, the native part also writes SP's living enemies four times a second:
  `spfoes=<in|idle|off|fault> frost=<0|1> <address>.<GUID>.<charId>.<low>.<spawn ID>.<spawn index> ...`, at most 64 of
  them. The address is the character's in hex, `low` is 1 at or below half its HP and `frost` is 1 while EVE carries a Rusher's slow
  (`native/src/online/modes/sp/foes.h`). The senders go in and back only at a frame with no SB logic task in flight. They go back 30 frames after the
  host's last ask (the SP module off, SP's scripts not loaded), at `sbo off` and after a fault.
- SP's PERF line counts the host's own work as `host keys` (SP's key binds read), `host poll` (SP's new-object
  watches listed) and `host shows` (SP's show events read and handled). A host frame of 100 ms or more logs `legacy: slow frame` with the time of the keys, the poll and
  SP's loop and the Lua heap before and after that frame. That line comes at most once in 10 s. The next frame logs
  `legacy: Lua heap ... at the frame after the slow one`: a drop of tens of MB there shows a Lua GC cycle. The
  `PERF wave` line gives the Lua heap at wave start and at wave end.
- A class poll over 16 ms logs `legacy: <class> poll took ...` with the list time split into the engine call and the
  Lua around it, SP's callbacks and the Lua heap before and after. It comes at most once in 10 s a class.
- `PERF lua heap growth by block (KB this wave)` names the 6 blocks that grew the Lua heap most in the wave: SP's timer
  callbacks by where they were written, `host keys` and `host poll`. A timer callback that grew the heap less than
  4 KB is not named: such callbacks add up under `tm small` or `gt small`. A block in which the heap dropped (a GC step)
  adds 0.
- When SP's run comes on, the host sets the Lua GC to `Host.RUN_GC`: generational with Lua's own multipliers. It does
  this behind the run's load screen, since entering generational mode runs one full collection. The GC is the one of
  SBO's whole Lua state, so every module's Lua runs with it during the run. The host logs `legacy: Lua GC <mode> for
  the run (was <mode>), <ms> ms`, as `generational (minormul 0, majormul 0)` and `incremental (pause <p>, stepmul <s>)`
  name them. The GC goes back to what it
  was when the run goes off, at `sbo off` and with the module off. That logs `legacy: Lua GC <mode> again (<why>)`, with
  `run off`, `sbo off` or `SP off`. In the waves SP's poll makes about 1 MB of young garbage a second. In game on
  8 December (waves 1-5, per 10000 frames) generational cut the frames over 33 ms from 14.6 to 3.4 and those over 50 ms
  from 5.0 to 1.5. Its minor collections take 17-22 ms about every 9 s. One major collection (88 ms) came in 11 minutes.
- `sbo sp gc <keep|generational [minormul [majormul]]|incremental [pause [stepmul]]>` sets the Lua GC of the next run,
  to compare them. `keep` leaves the GC as it is. A parameter of 0 or none keeps the one Lua has.
- After SP's PERF lines of a wave the host logs `legacy: frames wave <n>: <count> frames, <k> over 16.7 ms, <k> over
  25 ms, <k> over 33.3 ms, <k> over 50 ms, worst <ms> ms, Lua GC <state>` for the wave that ended. The state is `set for
  the run`, `as at boot` or `stopped`. `legacy: frames wave end` counts the part of a wave before the run ended (a death,
  `sbo sp back`). A frame is the time between two calls of the host's `frame()`. A gap of a second or more (a load) is not one.
- SP's `StaticFindObject` cache also keeps a path that was not found: it is looked up again after 5 s or after a map
  load. A real lookup over 10 ms logs `path lookup took ... ms` with its path.
- Retiring a body or bringing it back hides or shows it at once. Its capsule's collision call runs as a game-thread
  callback of its own (`rlSolidSoon`). The PERF line names it `capsule collision`. `rlMoveActor` runs a call still
  waiting before it teleports a body. The lift of a body that a tier, a modifier or a hazard made bigger (`rlLift`)
  waits behind it in a callback of its own. SP no longer calls `SetActorEnableCollision`: SB's takes two values. The
  call with one failed each time, which cost 13 to 27 ms a body in the runs of 25 December.
- `HITCH log write` and `HITCH crumb write` name a file write that took 16 ms or more. `HITCH in rescue: <class>`
  names the body that held the `inactive rescue` tick and its slowest step.
- `sbo off`, or this module off in SBO's settings, pauses SP: its hooks, keys, map hooks and timers return at once.
- SP's test switch files in SP's folder are not read inside SBO: `open_tiers.txt` (tiers and rewards open
  without clears), `debugflags.txt` and `benchflags.txt` (aggro, gates and safety off, among others) and `beta.txt`.
  They change play and a player edits them. The SBO server decides the play rules. `UE4SS.log` gets one line for each
  such file found.
- `spnet.lua` is not shipped. SP's `dofile` and `require` of it get a stand-in whose net is never available. With SBO
  installed SP's co-op then runs on `sbonet.lua`, whose files SBO's relay carries over the link.
- SBO hosts, joins, invites and leaves. `coopmenu.lua`'s key binds (C, H, G, J, L) are not kept: `UE4SS.log` gets
  one line `legacy: coopmenu.lua's key binds are not kept`. `spmenu.lua`'s `invitePopup` is replaced by a refusal, so
  coopmenu closes its session popup at once (`popup not built`). Its co-op line bridge (`rlCoop`) stays for SP's run sync.
- A raise while SP loads stops the load there. `UE4SS.log` gets one line with the message.
- SP's zone events pass `RL_ZONE.allowed` (`tests/tools/matchmaking_scan_test.py` holds the Ghidra proof and the
  check of SP's installed pak): a fixed list of named rows. Kind 2 goes to 89 of the effect rows SP's scripts name and
  to the heal row `SE_10_E_ActorEff_011`. `RL_AE_RavenPhase2`, `RL_AE_ScarletPhase2`, `RL_AE_ElderPhase2` and
  `T_Item_RecoveryItems` stay refused. The Raven and Scarlet rows attach game effect rows (`M_Raven_PhaseChange`
  and the three `M_Scarlet_` rows `RL_E_ScarletPhase2` chains). Those rows are in the game's paks, so Ghidra cannot
  show whether their actions warp: an effect row's actions include `EffectAction_WarpCamp`.
  Kind 13 goes to SP's refill and LP rows. Kind 32 goes to the six arenas' finish
  rows. Any other row is refused.
- Kind 22 (ZonePhaseEvent) goes to SP's 318 RL phase rows only: for each prefix `RL_`, `RL2_` .. `RL6_` the rows
  `Phase_001` to `Phase_008`, `Phase_010` to `Phase_018` and `PB1_<boss>`, `PB2_<boss>` for the 18 bosses of
  `generated.lua`. SP's waves, its boss waves (wave 10, wave 20 and a raid's final boss), a join at a wave, SP's wave
  kicks and resyncs and the host's phase relay therefore run in SBO. Why: SP's pak replaces the game's
  ZonePhaseEventTable. Each of those rows runs only kinds 0 and 2. Its spawns (kind 0) name SP's own spawn rows, whose
  event fields are all empty. Its actor effects (kind 2) name SP's own effect rows, which have no event field. It starts the next phase only
  through its NextPhaseEvent, which names another row of the list. No row in that closure has kind 15, 16 or 19 (the
  matchmaking kinds) or a nested kind 22. The names SP's script can build with no row behind them (`Phase_000`,
  `Phase_009`, `Phase_019` and `Phase_020` of each prefix) stay refused. The game would fire nothing for them, so no
  SP feature is lost. Any other name sent with kind 22, also by the host's relay, is refused.
- Kind 0 (Spawn) goes to SP's 150 split and Tachy spawn rows only: for each prefix `RL_`, `RL2_` .. `RL6_` the rows
  `SPLIT_01_E_CharS_001` to `SPLIT_12_E_CharS_002` (`GEN.SPLIT_ROWS`) and `TACHY_E_CharS_001`. SP's split, zombie
  swap, wave floor, online extra enemies and Tachy therefore run in SBO. Why: all five event arrays of those rows are
  empty. Their characters and those characters' effects name no zone event or phase row. The game fires a spawned
  actor's events only from its own row, which it finds by the row's Id. The arena starter rows (for example
  `Xion_Boss_Mann_E_CharS_001`, whose death starts the waves through a ZonePhaseEvent) stay refused. Any other name
  sent with kind 0 is refused.
  The first refusal of each kind and row logs one line.
- SP's UE4SS 1.3 thread gate (`RL_ONELOOP` in `main.lua`) reads `IsInGameThread` as UE4SS gives it. On "Stellar
  Blade UE4SS 1.3" it drops new objects made off the game thread, as with SP alone. SBO UE4SS v4 queues those
  constructions and runs them later on the game thread, so they reach SP.

`tests/lua/online/modes/sp/legacy/host_test.lua` checks the host with the real copies and fake UE4SS functions.
`title_test.lua` drives the title setup with fake widgets, `spmenu_shop_test.lua` the shop-only outfits and
`floor_log_test.lua` reads the wave floor's log condition. `menu_held_test.lua` plays the pause menu's sequence with an
SB menu held, in a pause and with neither: the run goes on in the first two only. It checks SP's HUD under a held
menu.

### Wave 1

Wave 1 is the arena's starter enemy and 2 more. SP counts the starter as wave 1 once GET READY has played and Eve is
inside the arena. The starter waits unaware for Eve (`InteractionState` 1). The batch count no longer reads that as dead
before wave 1 (`rlRecountable`). A guest held until the host's next wave keeps the old rule. Right after the count SP
sends the 2 adds through the split rows (`GEN.SPLIT_ROWS`) with the seeded picks of the extras, so host and guest place
them alike (`WAVE 1 ADDS`). The extras of a coop run come in the same call.

The starter's death starts the game's wave 2 (its row's ZonePhaseEvent). SP cannot hold that phase. Wave 1's enemies
that still live when wave 2 is counted join wave 2 and fight on (`WAVE 2: <n> live enemies of wave 1 fight on in it`).
The carryover sweep leaves them alone. So does the tentacle sweep at wave 2's start: SP reads the carried bodies before
it, so a carried floor tentacle (`CH_M_NA_14`) stays.

### Enemies go for EVE at once

SP's older pushes (a damage and a noise stimulus, the battle state event, a move order) never set the target of an
enemy's AI. SP now fires `RL_AE_Aggro` (zone event kind 2). It puts the effect `RL_E_Aggro` on every actor tagged
`RL_Mob`, with EVE as its constructor. The effect carries SB's own `bAggroToConstructorActor`: the game targets her,
holds that for 3 s and starts the enemy's battle mode. The rows are SBO's own (ID 9105001 in EffectTable and
EventActorEffectTable, the native part's `spaggro` batch, `native/src/online/modes/sp/aggro_rows.h`).

The order goes out as each enemy is shown at its gate and once more 0.4 s after the last one. One order reaches the
whole wave, so SP sends at most one per 0.25 s (`rlAggroOrder`). Each second `rlAggroKeep` asks again while an enemy is
out of battle, 6 times an enemy and wave. An enemy that still does not fight is brought next to EVE after 12 s. The
teleport of a still enemy after about 8 s (`rlRescueTick`) stays. `UE4SS.log` has one line a wave:
`AGGRO wave <w>: <x> of <y> in battle at 0.5 s, <z> teleported`. Then `AGGRO wave <w>: over, <z> teleported` comes with
the next wave.

SP keeps the older pushes for bosses, for a single enemy already in battle, on a linked guest, in a raid, in a joined
run and while the rows are not in. In a shared run the host's order sends every enemy at the host's EVE first. The
effect works on the actor type Monster only, so SP's boss rows stay out. The Royal Guards are of that type and take an order sent for another enemy. An enemy still
hidden before its reveal (1.1 s at most) takes one too. None of this has run in game yet.

### The same picks in every player's game

Each game of a shared run builds its own enemies. What every player must see alike is not picked with `math.random`: it
comes from `rlRunRandom(name, w, i)`. That is a number from 0 to 1 made of the run id, the name of the pick, the wave and
a counter. `rlRunId` gives the run id: the party's (`party=` in SP's request, the host's run id a Coop guest carries),
else the player's own. In Online all players have one run id. A player alone gets other picks in each run.

These picks go through it: the modifiers of waves 5 and 15, the hazards, the places and rows of the extra enemies, the
first gate of an arrival and the colour of Omega's sub-boss.

A pick about one enemy (`rlBodyRandom`) uses the enemy's wave, spawn id and spawn index: its strain, a modifier's
step up, whether a Splitter splits and into which rows. The spawn ids come up to 0.5 s after an enemy is built, so with
two or more players SP gives the strains 0.3 s after the count (`RL_ARRIVE_KEYS_S`). At a gate the enemies are still hidden then.
Each enemy is picked on its own. The share of the wave that gets a strain is then an average. A player alone keeps the
fixed share. The log line `STRAINS wave <w>: <n> enemies picked from the run id, <k> without a spawn key` counts the
enemies the native list did not name. Those are told apart by class and order alone.

These stay each game's own: the spawn gates of the older arenas, the bosses (the host's line carries his choice), the
places of a hazard around EVE, the split children's exact spots, the strains' own timers, sounds and music.

`tests/lua/online/modes/sp/legacy/shared_picks_test.lua` runs two such games side by side.

### Extra enemies in a coop run

Each player past the first adds half the wave's size in enemies, rounded up (`rlExtraCount`). A 3-enemy wave has 5
enemies with 2 players, 7 with 3 and 9 with 4. Waves 10 and 20 get none. The size is the wave's counted enemies before
the extras. Wave 1 is always 3. SP sends the extras 3.5 s after a wave's count (wave 1 at once) through the split rows,
seeded from the run id, so both games pick the same rows and places.

Host and guest can count a different size for one wave (a late part of the wave, a re-used body). So the host's size
counts for both. The host line carries it as `<wave>:<size>` in its last field. A linked guest waits up to
5 s for the host's size of her wave. Then she uses her own count. Wave 1's enemies that joined wave 2 are not part of
wave 2's size. `sbo sp players <n>` still sets the player count while no one is linked. The log line reads
`WAVE EXTRAS wave <w>: <k> extra enemies for <n> players (wave size <s>, <from>)`. `<from>` is `host`, `own`, `own (no host size)` or `fixed` (wave 1).

A wave with its extras holds at most 16 enemies (`RL_ARENA_MAX`), as many as the native part pairs in a shared fight
(`kMaxPairs`). SP's largest roster wave has 7 enemies (tier 6). With 4 players it gets 9 of its 12 extras. When the size
plus the extras would pass the cap, the extras are cut and SP logs `WAVE EXTRAS wave <w>: <k> extras capped to <m>`.

Wave 1's live enemies fight on in wave 2 and each game has its own number of them. So wave 2 leaves room for all of
wave 1: its cap is 16 minus wave 1's full size, which is 11 enemies with 2 players, 9 with 3 and 7 with 4. That is
computed, so every game gets the same number. Split children come on top of the cap.

With two or more players the extras stand 9 to 14 m around the arena's centre, the same places in every game. A player
alone gets wave 1's adds around EVE.

`tests/lua/online/modes/sp/legacy/wave_size_test.lua` loads those functions from the source with fakes.

### Arrivals

The game builds every SP enemy on the arena's one spawn point. SP hides each enemy the moment it first sees it there
and shows it only once it stands at its gate or ring point, inside the arrival puff (`RL_HIDE` in `main.lua`):

- First sight is the SBCharacter notice (a new body) or the AIController notice (a pooled body handed out again gets a
  new controller, not a new body). It comes up to 0.1 s after the body or controller exists, up to 1 s outside the
  spawn window and the waves (see the host's poll above). The hide runs in the notice itself on the game thread. Only an enemy on the spawn
  point during a run is hidden. Eve, a boss (it keeps its own entrance), a body in the game's pool, a body counted in a
  wave and not pooled since, a raid and the bench word `nogates` are left alone. A pooled body that becomes a split
  child is held hidden through the 600 ms wait before it is moved.
- The game's visibility refresh (`FUN_142043c90` on build 26123051) recomputes AActor `bHidden` and overwrites a Lua
  hide. So `rlHideTick` hides each registered body again every frame from SP's loop. It walks only the registry.
- Gates: `spread()` moves each body while hidden. The first gate is one outside the camera's forward cone when there is
  one (`PlayerCameraManager`). The bodies are shown off-camera spots first, 0.2 s apart at most and all within 0.5 s to
  1.1 s. A second reveal at 1.5 s stays as the safety it was.
- A pooled body picked as a split child less than 20 s after its last time as one is not placed again. It is shown at
  once where it stands, not after the 3 s timeout.
- Split rows (wave 1's adds, the extras, the floor and the zombie swap): the shimmer (`hz.warpFx`) goes off when
  `rlTierSplitChild` places the body, no longer at the request. At most 3 shimmers go off a request, as at the request
  before. Bench words `noarrivalfx` and `nowarpfx` turn them off. The body shows 0.32 s later, each reveal at least
  0.2 s after the last one (`rlHideSlot`). The places stay the seeded ones, so host and guest still put them alike. Only the
  order and the delay are each game's own.
- The wave-1 starter is hidden from the zone load. It stays hidden until wave 1 is counted. It then appears at its
  gate with the adds. Spawn calibration (`rlSpawnCalibrate`) still takes a starter the spawn hide holds. A guest who
  joined a running Coop run (`rlJoinHeld`) gets no starter hold: her starter is shown after the 3 s timeout.
- Safety: a body not placed 3 s after it was hidden (or 3 s after its reveal was due) is shown where it stands. The
  starter's hold ends 3 s after a wave is counted and never lasts past 120 s. Each such case logs `SPAWN HIDE: <class>
  shown where it stands`. A body back in the game's pool (pool flag set, no live AI controller) is dropped without
  being shown and logs `SPAWN HIDE: <class> dropped as pooled`. The "no controller" half is SP's own reading, not
  checked in game at this point. A held body with the pool flag and its controller is shown. A retired body stays
  hidden.
  The registry is emptied at a map load, a run reset, the run's end and `sbo off` (those but the map load show what it
  holds).

`tests/lua/online/modes/sp/legacy/spawn_hide_test.lua` loads those functions from the source with fakes.

### The arrivals

An arena with an entry in `RL_ARRIVALS` (`legacy/main.lua`) has an arrival of its own. The Great Desert (`e05`,
Difficulty 2) is the only one so far. A new arena needs one table entry: the mark, its sound, the burst, the landing
effect, the thud, the speed of the leap and the classes with a digging-out show. `core/keep.lua` loads them all at the
title off the frame. Without one in memory that effect or sound stays out. Nothing is loaded during a run.

- 0 s: a mark in the sand at each gate the wave uses and one low sound. The wave's name shows for 1.0 s from the same
  moment and fades from 0.55 s on. Wave 1's name waits for "Get ready", so it can come up to 8 s after the marks.
- 0.3 s at the latest: the enemies move to their gates hidden, once each has its spawn key.
- 0.55 s: the first enemy appears, the others 0.12 s apart, all within 0.5 s. The small ones come first.
- Antlions, Hydras, LesserLurkers and Lurkers dig themselves out. Each gets its row of the batch `arrive` by GUID and
  is shown a frame later. The row plays the class's own show. It holds the enemy's AI and all damage for 1.1 s.
- Every other enemy shows on the ground inside a burst of sand, leaps 1.6 m up out of it and lands with a thud. The
  last one of several lands harder.
- With no row, no GUID or no show in memory the enemy is shown at its gate at once. A body still hidden 0.6 s after its
  turn is shown where it is. The log says so (`ARRIVE: <class> shown late`).
- Each enemy faces EVE. It gets the order to go for her as its own arrival ends.

The first gate comes from the run id and the wave (`rlRunRandom`), the next gates from the enemy's place in the wave. The bodies
are ordered by size, class, spawn ID and spawn index. Both PCs of a Coop session read these alike, so they use the same
gates. The spawn IDs come from the `spfoes` line, which can be 0.5 s old. `rlArrive` asks for missing ones every 50 ms
for 0.3 s (`RL_ARRIVE_KEYS_S`). After that a body without one counts as 0. An enemy just back from retirement is not
teleported. Its mark and its burst come where it stands. Its place in the count stays, so the gates of the others do
not shift. A wave with such an enemy draws its marks once the order is known. In the desert the game brings most of them
back at its own spawn point, 30 m from the arena's centre (`rlD2Outside`). Such an enemy moves to its gate at its own
turn, still hidden. The wave's line says `from outside`.
At most one effect, teleport or row starts in a frame (`rlArriveTurn`). Boss waves, raids and the bench words
`nogates` and `noarrivalfx` keep the arrival above. Split children keep their shimmer.

`RL_ARRIVE_OFF = true` turns the arena's arrival off. `RL_ARRIVE_KIND = "show"`, `"leap"` or `"plain"` forces one kind.
Both are globals of SP's scripts for tests in the game. The log has one line a wave (`ARRIVE wave <n>: ...`) and one an
enemy with its kind and GUID. The wave's line counts the missing spawn keys and names each enemy's class, key
(`<spawn ID>.<spawn index>`) and gate, in order. That list must be the same on both
PCs of a Coop session.
`tests/lua/online/modes/sp/legacy/arrivals_test.lua` loads the functions from the source.

### Tier colours

`rlTintNew` in `legacy/main.lua` colours a tiered enemy. `applyTier` calls it. `resetLook` gives a pooled body its
own materials back, so a recycled body comes back plain.

- The colours are those of world tiers ([tiers.md](../../fight/tiers.md)). Every slot gets `EmissiveColor` at the tier
  colour with `EmissivePower` 8. A class with a body tint (`hasBaseTint`, 8 classes) also gets `Base Color Tint` at
  `1 + (colour - 1) * 0.35` in each channel.
- A slot whose `Emissive` texture is `DefaultTexture_RGB` has no glow mask of its own. That texture is a picture of
  words. The slot gets that `Base Color Tint` and no glow. On a body with such a slot, each slot with a
  mask of its own gets that body tint beside its glow.
- A body whose slots all lack a mask glows nowhere. Its `Base Color Tint` is 5 times the colour.
- A slot that already held an instance of the game's keeps its own `EmissivePower`.
- A dead body keeps its colour until SP uses that body again.
- Each slot gets its own dynamic material instance. Its material and each value are saved before the first write.
- The records go by body address. SP writes to a saved instance only while the body's mesh has the saved address and
  the slot still holds that instance. A body at a reused address is left alone. A map change drops every record.
- The first body of a class logs one line: `TINT <class>: base tint and glow, placeholder slots tinted: <count>`, or
  `glow` for a class with no body tint.

The old tint wrote every slot: the body tint at the colour x 1.8, or the glow colour with `EmissivePower` 4. Players
saw text-like marks on the skin: the glow of the placeholder texture. Test switches bring back one old write at a
time. Put the words on the first line of `tintflags.txt` in SP's folder (`Mods\StellarBladeOnline\SurvivalProtocol`).
SBO reads only the words that start with `tint` there. Outside SBO, SP's `debugflags.txt` takes them too. The tint
needs SBO's `core.unreal`. Outside SBO the log says `TINT off: core.unreal not loaded` and no enemy is coloured. Each
switch on logs `TINT switch <word> is on`.

| Switch | What it does |
|---|---|
| `tintoff` | No colour. |
| `tintold` | The old writes on every slot. |
| `tintnoboost` | The old writes with `Base Color Tint` at the colour, no x 1.8. |
| `tintnoglow` | The old writes with no `EmissivePower`. |
| `tintbaseonly` | The old writes, `Base Color Tint` only. |
| `tintglowonly` | The old writes, `EmissiveColor` only (with `EmissivePower` 4 unless `tintnoglow` is on too). |

`tests/lua/online/modes/sp/legacy/tint_test.lua` loads `rlTintNew` from the source with fake meshes and materials.

### The strains

An enemy colour is a strain on screen. "Tier" is the difficulty's word there. The roster at the top right names each
strain seen in the run and what it does (`splegacy.strains` in `ui/text/`). The code keeps the numbers 1 to 6
(`TIERS`, `lastTier` in `legacy/main.lua`). Every effect touches only this game's own enemies and its own EVE.

`legacy/main.lua` looks at the bodies each 400 ms (`taTick`). The effects in `RL_STRAIN_FX` are loaded off the frame
and held by `core/keep.lua`. `rlStrainClear` ends everything at a run's start and end, a map load and `sbo off`.

- **Green, Swarmer** (`rlStrainGreen`): each one that falls speeds up the other Swarmers within 20 m by 35 % for 6 s.
  When the last living one dies, it leaves poison where it last stood. The pool lies 3 s and reaches 2 m. EVE loses
  5 % of her HP (`RL_HZ_E_Hurt05`) at 0.5, 1.5 and 2.5 s while she stands in it. Two pools at most: a third closes
  the oldest. The living Swarmers are counted over SP's registry, since the wave set is replaced at each count. A
  downed one still lives. No pool comes while a split child is on its way, after the run or within 3 s of a kill SP
  sent itself (`RL_AE_KillMobs`, `rlForceKill`). With no poison effect in memory the arrival shimmer stands in and
  the log says so.
- **Orange, Revenant** (`rlRevenantWarn`, `rlRevenantStrike`): every 5 to 8 s it shimmers where it stands and at a
  spot 1.8 m behind EVE, with the sound `tier_warn`. Half a second later it stands on that spot, facing her. It does
  not come when EVE is more than 3 m from where she stood, after the run, while paused or when it is dead or downed.
  It tries again 2 s later. One Revenant warns at a time. The blow itself is still the enemy's own choice: it does
  not swing on arrival yet. The log line `STRAIN orange: <n> strikes, cancelled: ...` counts both.

- **Blue, Rusher**: a hit it lands slows EVE's movement by 30 % for 2 s. `rlStrainEach` gives each living Rusher the
  row `SBOStrain_FrostHit` again every 1.5 s. The game starts `SBOStrain_Frost` on whom its hit lands. The world keeps
  its speed. Ice shows at the screen's edge while the native part sees the slow on EVE (`rlStrainFrost`). Her body
  glows blue for half a second: `rows/frost_glow.lua` builds that Show and writes it into the row. It no longer leaps.
- **Red, Brute** (`rlStrainRage`): at half health it roars once. From then on it gets `SBOStrain_Rage` and
  `SBOStrain_RageRange`, 50 % more damage. Its stomp takes 10 % of EVE's HP every 3 to 4 s. It was 5 % every 6 to 9 s.
  It stays enraged when healed.
- **Yellow, Juggernaut** (`rlStrainGuard`): while one lives, up to 6 other enemies within 12 m of it lose 60 % less HP
  and shield (`SBOStrain_GuardHP`, `SBOStrain_GuardShield`). Never a boss or another Juggernaut. Two Juggernauts in
  reach count once. A protected body turns half gold. Every 0.8 s three shimmers run from the Juggernaut to it. It
  gets its own colour back when the shield ends, at most 2.5 s before the rows run out. The shockwave is gone.

The rows go to an enemy by its GUID (`core/effect.lua`), at most 8 requests a look. Each lasts 2.5 s, so nothing takes
one off. None goes to a boss, to a dead or downed enemy, while paused or after the run. Without the native part's
`spfoes` line these effects stay off.

`tests/lua/online/modes/sp/legacy/strains_test.lua` loads those functions from the source with fake bodies.

### Boss waves

SP starts each boss phase itself. Its boss watchdog in `legacy/main.lua` starts the phase again when the boss has not
come 10 s after the start: every 8 s, at most 4 times. After the 4th try it picks another boss of the same pool
(`BOSS RE-PICK`).

- No retry and no re-pick while a live enemy stands in the arena. The watchdog first counts SP's wave set. When that is
  empty it walks SP's registry and then the game's own character list (`rlArenaHolders`). A body holds the arena when
  it is an enemy class, is not dead, is shown and is within the arena's radius. "Shown" is `AActor::bHidden` (+0x58
  bit 0x20). The game's pool flag `bCharacterHiddenInGame` (+0x3040) does not decide it: the game can set that flag
  on a body that still fights. The log line `BOSS WATCHDOG: ... stands in the arena - no retry while it lives` names
  the body with its `is`, `bat`, `hidden` and `pool flag` values. A re-pick that waits logs `BOSS RE-PICK: waiting`.
- The wait has a bound (`rlHolderBound`). A holder fights while it is in battle (`IsBattle()`). Standing still does
  not change that. A holder in battle is never moved or parked. Its hold clock starts again while it is in battle.
  45 s after its hold began, a holder out of battle is brought next to Eve and pushed at her
  (`BOSS HOLDER: ... brought next to Eve`). The bring goes through `rlWarpToEve` with its own tag (`boss holder
  bring`). So the battle refusal still holds. 90 s after its hold began, a holder still out of battle is parked: moved
  out, hidden, without collision and marked retired (`BOSS HOLDER: ... parked`). The watchdog then goes on. Paused
  time does not count toward the hold.
- A wave body with the pool flag or SP's retired mark counts as alive while it is shown inside the arena.
- After a re-pick the old boss's main class still counts as the boss. The boss that comes first is the boss. A second
  boss body of another class while the first one lives is moved out, hidden and loses its collision (`BOSS DOUBLE`).
  It is taken out of its batch before the batch is counted. A double alone moves no wave counter and shows no splash.
  A second body of the same class (the Royal Guard Pair) and the escorts are left alone.
- `EBEHAV` counts bodies the game pooled apart from bodies SP retired. `LIMBO DIAG exit` says which flag hid a body
  and adds `alive` and `hidden`.

`tests/lua/online/modes/sp/legacy/boss_arena_test.lua` loads those functions from the source with fake bodies and a
fake clock. It checks the bring at 45 s, the park at 90 s and a holder in battle left alone for 10 min, moving or still.

### The group on screen

In a run each other player has a line at the right edge, under the waiting notice (`ui/party.lua`, kit group
`sp_party`): her name, her health and what she does, as `Ada · 82 % · fighting`. The states are fighting, DOWN,
waiting, on the way, away and reconnecting. They come from her vitals and her last `spstate` word. The host sends his
own `spstate` too. Everyone sends hers again when a player links. A member with a lost link reads reconnecting for 60 s,
then her line goes. One who leaves the run loses her line at once. It is hidden when the waiting notice's menus are up.

### The waiting notice

During a run you host with no one linked, one line sits on the right edge of the screen (`ui/notice.lua`, kit group
`sp_notice`): `SP host · open to join (1/2)`. The second number is `C.CAP`. An SBO host session with no run shows no
line. Neither does a run for Only me, nor one past wave 17. It is hidden when linked, as a guest, with the game paused (menus, cutscenes), with one of its menus held while the world runs on (`no_pause`) and
in photo mode. Its words are `sp.notice.open` in every `ui/text/`
file.
`tests/lua/online/modes/sp/ui/notice_test.lua` checks it over a fake kit.

## Not done yet

- The upgrade cards have not run in game: the row's place beside SB's own HUD, what SB does with RB and the
  D-pad in a fight, two players over the link. The cards' names and effects are SP's English in every language.
- Tested in game on 3 December 2026, solo by keyboard: SP's leave, a death paid once, the page's start and leave, no
  second payout, both spots in SBO Xion and the cabinet's start. Not tested yet: the way back from a clear, a buy, the
  pad, two players over the link.
- Not tested in game: the group's lines, the page of a lost run over SP's fail screen and Stellar Blade's death screen,
  a guest's return after a lost link.
- No on-screen notice for a refused start after the save or a refused guest start. They go to
  `UE4SS.log`. The page does not show a run's last outcome.
- The guest answers nothing to the host's start. Only SP's own lines tell the host the guest's state.
- A start the native part refuses on the host (a cutscene, photo mode) never starts the guest.
- In a match lobby the host's run runs alone: mode lines do not pass there. Nothing refuses a host start in one.
- A Lua reload on the host between its start and the arena loses the start sent to the guest.
- With this module off in SBO's settings, an old `link=up` left in `sbo-sp-link-in.txt` by a crash stays until the
  module is on again.
- SP turned off in UE4SS with its catalogue file kept: see [Without Survival Protocol](#without-survival-protocol).
- The page's words are English in every language file until they are translated.
- Gigas (`RL_PB2_Gigas`, `CH_M_NA_05`) did not come in the 7 December match: the game ran its phase 5 times and built
  no body. Its conditions are in the game's pak tables, which Ghidra cannot read. To test it, put a file
  `testboss.txt` with the line `- Gigas` in `Mods\StellarBladeOnline\SurvivalProtocol\` and play a tier-1 solo run.
  Once with the arena clean at the end of wave 19, once with a wave-19 enemy left standing.
- The SP clerk has not run in game. To read there: whether `CreateSBZoneEvent(0, row)` spawns him with zone
  `Zone_SBO_Xion`, whether the Lua write of `CharacterAlias[1]` sticks, whether the select cache holds his list
  (`spclerk=on`), his place at the kiosk, the camera on his choice box (the theater attaches `N_Barry`), the picks by
  pad and by keyboard. SB may spawn a row once per game run: a second SBO Xion load may need a game restart.

## Tests

`tests/lua/online/modes/sp/off_test.lua` checks load isolation.
`tests/lua/online/modes/sp/sp_test.lua` checks `sbo sp`.
`tests/lua/online/modes/sp/coop_test.lua` checks the relay on a fake link and in-memory files: the seq rules, the
lines not sent, the per-pass cap, the `link=` line, whom the host's offer names and when it stops, the guest's start
and her answers.
`tests/lua/online/modes/sp/offer_test.lua` runs a host and a guest over one fake link, the guest with her own run and
Online outbox: a start refused twice and then accepted posts one result.
`tests/lua/online/modes/sp/run/run_test.lua` checks the run: each refusal with no file written (a missing
`zSBO_SPConditions_P` file among them), the way out of SBO
Xion, the order of the request and `sprun start`, the result and the way back, the request's removal and a Lua
reload mid-run. It also checks the hold after a won run: the confirm, the 30 s timeout and the trip's ends during it.
It checks a guest's trip that waits: each word that passes, SBO Xion, Leave the run and the server's refusals.
It checks the page of a lost run and the host who left. With no win screen shown it checks the notice of the opened tiers, the won notice when none opened and no notice
after a lost run.
`tests/lua/online/modes/sp/run/find_test.lua` checks Quick join over a fake link: the row it picks, a failed join, no
row, the cancel in each state.
`tests/lua/online/modes/sp/legacy/result_test.lua` checks each result of a run with more than one player against a
copy of the SBO server's rule.
`tests/lua/online/modes/sp/legacy/coop_guests_test.lua` checks SP's own lines with three guests: the count, one who
leaves, another version and a guest who hears the other guests. It also checks the state line, a missed phase event and
a late joiner's modifiers. It checks a lost link of 5, 45 and 61 s, a silent host, a run that ended meanwhile and
wave 20.
`tests/lua/online/modes/sp/cards/cards_test.lua` checks the upgrade cards over fake games of one run: the two kinds, the
offers, the time, the vote, forged lines, a late joiner and the clean end. `cards/vote_test.lua` checks the vote's lines
and count, `ui/cards_test.lua` the row and both inputs, `legacy/shared_picks_test.lua` the cards beside the shared rolls.
`tests/lua/online/modes/sp/ui/page_test.lua` checks the page's rows and selects.
`tests/lua/online/modes/sp/ui/party_test.lua` checks who has a line in the group, each state, a lost link and the end
page's list.
`tests/lua/online/modes/sp/ui/menu_test.lua` checks SP's menu and its end page.
`tests/lua/online/modes/sp/xion/spots_test.lua` checks the spots with made-up places (in the test file only).
`tests/lua/online/modes/sp/economy/` checks earning and prices (`rules_test`), the file formats (`contract_test`),
the ledger (`ledger_test`), the shop (`shop_test`) and the payout, the console words' bodies, the request, the file
errors and `sbo-sp-player.txt` (`economy_test`).
`tests/native/online/modes/sp/run_test.cpp` checks the native trip's guards, stage pick, states and status line.
`tests/native/online/modes/sp/text_test.cpp` checks the 40 text keys and the pass over fake tables: the waits, the
adds under both locks, the keys left alone, the refill and the log line.
`tests/lua/online/modes/sp/xion/clerk_test.lua` checks the clerk over a fake game side: his rows (none of another
module's, in `clerk.h`'s order), the labels, no spawn before `spclerk=on`, the look and the kiosk, a pick and its page,
nothing without SP, `spclerk off` on leaving, the despawn on `sbo off` and `sbo sp clerk`.
`tests/native/online/modes/sp/xion/clerk_test.cpp` checks the swap against fake memory: on, off, a moved element
array, an entry the game rebuilt and the refusals.
`tests/lua/main/menu_test.lua` checks the Modes tab, the page and the spots with the real `main.lua`, with SP and
without it.
`tests/lua/online/modes/sp/legacy/host_test.lua` checks the load of SP's scripts with the real legacy `main.lua` in a
temporary Mods folder: SP's folder `StellarBladeOnline\SurvivalProtocol`, made when missing, the refusal while the
installed SP is on and the test switch files. It checks the carry-over too: the listed files copied as they are with
no `.tmp` left, the player's own file in SP's folder kept, `reset_progress_013.txt`, crumbs, exchange files and
`Icons` never copied, the old folder only read, a deleted file never copied back, no old folder and the one log line
before the load.
`tests/lua/online/modes/sp/legacy/loadin_test.lua` checks SP's arena load-in in a run SBO started: Eve held on the
arena's start spot until SB's warp ended.
`tests/lua/online/modes/sp/legacy/pause_shield_test.lua` checks the pause shield: off with a friend linked, back 2 s
after the menu closes, no write in a solo pause, a boss entrance shield in the grace and a run that ends in the menu.
It checks a pause inside a boss entrance shield and inside the load-in shield: EVE stays unhurtable until that
shield's own end.
It also checks `halt()` at `sbo off` inside the pause grace and inside a boss entrance shield. It checks that a hook
of SP that fires while the module is off ends the pause shield. With an SB menu held while the world runs on it
checks the shield and SP's HUD. A hazard started while the menu is held keeps its banner and overlay collapsed and
sends EVE no `RL_HZ_E_` row until the grace ends.
`tests/lua/online/modes/sp/legacy/mod_chips_test.lua` checks the modifier chips' boxes on a fake canvas against the
partner card, the feed and chat, the hazard banner, the roster, the counter, EVE's HP and the game's skill point
gauge. It checks that every
modifier of `legacy/generated.lua` has its short lines and fits its plate and that the chips hide.
`tests/lua/online/modes/sp/legacy/sbo_test.lua` checks that `legacy/sbo.lua` finds SBO's folder from SP's folder in
both layouts: `Mods\RoguelikeMode` beside `Mods\StellarBladeOnline` and `Mods\StellarBladeOnline\SurvivalProtocol`.
`tests/lua/online/modes/sp/legacy/tint_test.lua` checks the tier colour: the body tint at a share of 0.35, the glow at
power 8, no glow on a placeholder slot, 5 times the colour on a body with no glow, the materials back at a reset and each test switch.
