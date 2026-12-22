# Features and test status

Each feature of the mod is listed below with what has been tested in game and when. [Matrix XIII](world/matrix13.md) and
[Lily's signal](world/lily-signal.md) have their own pages. The [README](../README.md) gives the short version, and the
[documentation index](README.md) lists the page that describes each feature in full.

## Status

Stellar Blade Online is an experimental beta. This version runs on Stellar Blade's Steam build 26123051 only, which
Steam installed on 2026-11-05; versions up to 0.8.0 run on build 24463856 only. On another build `sbo status` shows
`engine=off`, and every feature that reads the game's memory stays off (see [INSTALL.md: Update](../INSTALL.md#update)).

Two-PC coop was first played on 2026-10-17, one PC on Linux with Proton and one on Windows, between Belgium and Brazil
at about 240 ms ping. On 2026-10-21 two players on 0.4.0 played on the automatic coop saves with shared enemies and
same place (each enemy in the same spot on both screens). On 2026-11-01 two PCs played 0.7.0-beta.1 with its ghost fix:
joining with CNS packs no longer crashed. Apart from the 2026-11-01 session, no version after 0.4 has been played on two
PCs, so nothing else added since 0.4 has been tested between two PCs: shared quests, the shared world, story together,
the friend's revive, the cutscene wait, kills that count only for a player who took part, Night Operation's run, levels,
revive and challenges, Doro races, the coop line at camp phone booths, the .pak mod list and CNS outfits over the link,
`sbo gift` and the pose rate that adapts to Steam's queue.

On one PC, the Leviathan viewer and its free camera ran on 2026-10-22, the Lion was fought on 2026-10-24, the
first-launch guide opened, and on 2026-10-27 the coop saves loaded and `sbo nightop shop` opened its shop screen. On
2026-11-12 the recruiter's Join took one PC to the SBO lobby in Xion's training room, and on 2026-11-14 to a hall lobby
with a local pak. No match lobby has held two players in game yet (see
[SBO lobby: Test status](online/lobby.md#test-status)).

0.6.0-beta.1 to beta.3 use link protocol 13. 0.7.0-beta.1 uses protocol 14 and does not link with them. 0.7.5 uses
protocol 18 and does not link with 0.7.0-beta.1 or with the first 0.7.5 test build (protocol 17). Builds after it, 0.8.0
to 0.10.0, use protocol 19, for Matrix XIII's world rows, and do not link with 0.7.5. 0.11.0 uses protocol 20, for the
PvP test and the match lobbies. It does not link with 0.10.0 or older. 0.12.0 and 0.12.1 use protocol 29, for the
shared world, story together, sessions of up to 4 players, the score attack, the travel to the host, the fishing
tournament, Doro races in matches, the ghost's drone, sounds, effects and faces, then spectate, the first-press
finisher and the QTE owner in boss fights. They do not link with 0.11.0 or older. This version uses protocol 37, for
the weather calendar and the hour a private match pins, then ghosts of up to 32 parts and the SBO sign-in's proofs in
Public lobbies. It does not link with 0.12.1 or older: every player has to update.

In this version every on/off setting is on by default, the experimental ones and the test tools included: the ghost's
dyes and effects, the spawn filter, the name tag in your photos, shared quests, the shared world, story together, the
revive, the solid partner, the Load Shortcut saves, the PvP test, the SBO lobby, score attack, the fishing tournament,
Doro races in matches, the photo hunt, the bike, gun mode, the day and night cycle and the emote wheel's D-pad Left
hold. The status strip shows its compact form. F7's travel to the host is on. A `sbo-settings.txt` written by
0.5.0-beta.1 to 0.10.0 that holds the old off values is changed once at the next load (see
[Settings](players/settings.md#sbo-settingstxt)). Most of these features have not been tested in game.
`shortcut_load=on` lets `sbo shortcut load` write a developer save that can unlock Steam achievements, which cannot be
taken back.

## Features

- F5 opens the SBO menu, the menu for admins and debugging. It keeps every player row too. Its first row opens the
  Create a session screen, where the host picks who can join and the session rules before Start. Public, the default,
  lists the Coop session in Find a session for every player of the same version. Friends only opens it to the host's
  Steam friends, Invitation to a Steam invite or a 7-character join code, Private to nobody. A player who is not the
  host's Steam friend waits until the host accepts them. With Friends join without asking off, the host's friends wait
  too. The invited friend joins once their save has loaded, even if Steam had to start their game. The menu also finds
  sessions, invites, leaves and changes the settings. F6 shows the status and F8 leaves the session. On any controller
  the game reads (a DualSense with Steam Input off included), the pad drives the menu once F5 has opened it. The mouse
  works in it too.
- The game's pause menu gets an Online tab after Settings. RB on Settings (E on the keyboard) or a click on the tab
  opens the Online page, laid out like the game's Settings page: SBO's settings and session rows with their values.
  Its rows change a value, take a key or run as the game's Settings rows do, through the same code as the SBO menu.
  Host a session asks first, then hosts with the rules set on the page, the pause menu staying open. Invite a friend
  and Write a bug report run in place too. Find a session (its searches, sessions and joins), Join with a code (a
  picker over the code's characters) and Guide show their own rows on the page. Chat closes the pause menu, then opens
  the chat box. The page has no Test tools: they stay in the SBO menu. The page and its mouse were tested in game;
  its rows were not tested in game yet.
- While at least one other player is linked with you, the game's tutorial popups and record popups are off in your
  game (Hide popups online, on by default). Your own values come back when you leave. The game's settings file keeps
  them the whole time. Not tested in game yet.
- While at least one other player is linked with you, the game's own menus do not pause your world (Keep world
  running in menus, on by default, the host's in a Coop session, on in Online): the pause menu, the weapon and ammo
  selection, the inventory, the map, shops and popups. SBO's photo sync pause and cutscene wait still pause. So do the game's photo mode, its loading waits, its
  full-screen videos and the pause popups of a Boss Challenge and of a NIKKE stage. Solo play pauses as before. Not
  tested in game yet.
- At a camp phone booth (any full camp, Xion's booths, the Wasteland and Great Desert warp phones), F5 opens the coop
  line: the menu's session rows, SBO menu and Hang up, and a sentence that says whether the line is free, open or
  linked with your friend. The booth's own fast travel works as before. The line is not tested in game yet.
- Your friend's EVE appears in your world as a ghost: a display-only copy that moves as she moves, wears her outfit and
  has your friend's Steam name above it. Her ponytail moves as cloth, as in solo (on by default). Her hair colour and
  her attack and skill effects are optional looks, on by default. None of the three looks is tested in game yet.
- Session notices show in small text above your health bars, for example when a friend joins or leaves, when the
  connection is lost or when the two versions do not match. If a guest loses the host's session, their game tries to
  rejoin it for 60 s.
- During a session, Enter opens a text box to chat with your friend, and in the SBO lobby with the players of your
  match lobby. Chat lines show in a feed at the top left of the screen and are kept in memory only.
- Your friend's card at the top left shows their name with their ping and map, then their HP, shield and Beta. A
  marker over their ghost shows their name and HP, and an arrow at the edge of the screen points to them when they are
  out of view. The card, marker and arrow stay inside the screen at any resolution and menu size.
- Group play, not tested in game yet:
  - as the guest, F7 puts you where the host last stood on solid ground, through the game's own position warp on his
    map. From another map it first travels to the camp nearest him through the game's own fast travel. The game's
    fast travel does not check whether your save has activated a camp, so the mod reads the activated camps itself
    and travels only to one of them; `sbo travel probe` and `sbo mxiii leave` use the same read;
  - when one EVE is down, the shared enemies near the other one fight it, and a down EVE gets no kill by standing near
    one; with the experimental revive (on by default), a friend who stands next to the downed EVE for 3 s revives it
    where it fell;
  - on the death screen, F7 gets you up in place and takes you back to a living friend on your map;
  - a player who falls in a shared boss fight watches a living friend and gets up in place when the boss falls,
    reaches its next phase or comes to one of its HP scenes (spectate, on by default; see
    [fight/enemies.md](fight/enemies.md#down-in-a-boss-fight-spectate));
  - the guest's game pauses while a cutscene plays in the host's game;
  - with the shared world on, a camp rest brings the enemies of that area back in the game of each other member who
    stands there;
  - a member in a Boss Challenge, a NIKKE stage, the training room or another place for one player pauses online play
    toward her until she is back, with a notice;
  - the experimental solid partner option (on by default) stops your EVE at your friend's ghost.
- Doro races: record a track by setting checkpoints with F9, then race it alone against the clock or against your
  friend, each racer drawn as a Doro (Dororong). The race has a countdown, a timer, checkpoint markers and a ranking.
  It gives no reward or achievement and writes nothing to a save. In the SBO lobby a Doro race is also a match mode
  for 2 to 8 players (see [SBO lobby and matches](#sbo-lobby-and-matches)). Doro races are not tested in game yet
  (see [online/modes/race.md](online/modes/race.md)).
- The fishing tournament: in a Coop session the host types `sbo fish start` (10 minutes, or 1 to 60). Every player
  then fishes where she wants with the game's own fishing. Each catch scores the Fishing Points SB pays for it, 0 for
  trash and boxes. A corner board shows the top three and your place. The host's game checks each catch and sends the
  ranking, which a result panel shows. Your best of each length goes in `sbo-records.txt`. The fish stays in your
  coop save's inventory. It writes no game memory: each game reads its catches from SB's fishing log book. Not tested
  in game yet (see [online/modes/fishing.md](online/modes/fishing.md)).
- The photo hunt: in a Coop session on Xion, the Wasteland or the Great Desert, the host types
  `sbo photohunt start` (15 minutes, or 1 to 60). The host's game draws three photo targets of its map from SB's
  photo challenges. Every player then looks for them and photographs them with the Camera. SB's own photo check judges
  each selfie photo: close enough, in the centre, faced and not hidden. The first valid photo of a target that reaches
  the host takes its point. A card shows the three targets and who took each. The host's game sends the ranking,
  which a result panel shows. Your best of each world goes in `sbo-records.txt`. The native part calls SB's check on
  the game thread. Its one write to game memory is the setup byte SB itself sets on a photo challenge row before it
  checks it. Not tested in game yet (see [online/modes/photohunt.md](online/modes/photohunt.md)).
- Difficulty: every coop save has a difficulty tier from its first moment, Dawn (1) to Extinction (6). A save starts
  on Dawn. The next tier opens once missions 1 to 12 and one ending are done at the current one. A first story run
  counts on Dawn. Raid kills never raise it. The tier sets the enemies' world tier line, the raid bosses' gap rule and pay and the
  classes' XP. The page Difficulty on the SBO menu's Modes tab and `sbo difficulty` show it. Dawn on a fresh save and
  the rise by story missions are not tested in game yet (see [story/escalation.md](story/escalation.md)).
- The bike: F3, the function wheel (D-pad Right held 1 s, or F1 held) or `sbo bike` puts EVE on a motorbike from
  the game's files, on any save. She rides it with the left stick, leans into turns, drifts with R2 or B and jumps with
  the game's Jump; her attacks and items are off while she rides. Your friend's ghost of you and the match-lobby ghosts
  show the bike. It stays where she gets off, one place for each save, where the players linked with you see it too. Its
  riding model adapts dCharisma1's Eve On Wheels, with his consent. It is not tested in game yet (see
  [vehicles/bike.md](vehicles/bike.md)).
- Gun mode: F4 (`gun_key`) or a tap of D-pad Right gives EVE the NIKKE DLC's rifle outside its missions, on any save,
  as a third-person shooter. `gun_mode=off` (Options, Controls) turns it off. While its rifle layer is rebuilt, the
  key only shows the notice `Gun mode: rebuilding`. It brings the rifle out only with the pak `zNGMSpike_P`
  installed. The release zip ships it. Gun mode ran in game on one PC on 2026-11-20 and
  2026-11-21, on game build 26123051. It has not been played between two players. An earlier version of its rounds on
  a coop save ran in the 2026-11-21 test: the count's first read came 0.37 s after the rifle out. Its page records no
  game test of the fixes the rounds got after that test (see
  [fight/gunmode.md](fight/gunmode.md#rounds)).
- The function wheel: D-pad Right held 1 s, or F1 held: the SBO menu, gun mode, bike, Warp to Xion, Warp to last camp,
  Chat, Survival Protocol (with SP's SBO mode installed).
- Day and night: the sun moves across the sky on the maps that can show it, by one clock that every SBO player shares
  through UTC, so players on the same map see the same sky with no network message. One real hour is one game day; the
  night runs from about :52 to :12 past each hour. It runs in solo play, in Coop sessions, in the hall lobbies, in
  Matrix XIII and in Night Operation, which keeps midnight. On the Wasteland, the Great Desert, Eidos 7 and 9, Matrix 11, Spire 4 and
  both NIKKE minigame maps the painted sky dome gives way to a real sky, orange near the horizon at dawn and dusk. At
  night the sun light goes off (no light through the ground), the sky, the fog and EVE's lights get darker, a cold
  moon light takes over and stars come out. Xion swaps to the game's own night dome. Rooms, caves and labs keep their
  own light. Talks, cutscenes and the game's menus show the hour of the world around them, with no change of light when
  they open or close. The NIKKE boss arena and the story places keep their fixed light. The Terrace hall gets a day: its
  night lamps go out and its fog takes a day sky. `daynight=off` (Options, Display) gives each map Stellar Blade's own fixed light in solo play.
  At night EVE's drone lights the way up to 15 m ahead of it; `drone_light=off` (Options, Display) keeps Stellar Blade's
  own faint drone light. Its wide beam has not run in game yet.
  `sbo daynight hour <h>` pins an hour for tests. The light moves to a new hour over 2 seconds when photo mode closes,
  when Night Operation starts or ends and when `sbo daynight hour` changes the hour. It ran in game on 2026-11-18 on
  v0.11.0-277-gd9bb23bf. Keeping the cycle's light through talks, cutscenes, menus and choice boxes came after that
  build. So did the 2-second glides. Neither has run in game yet (see
  [the day and night cycle](world/daynight-internals.md)).
- Weather (stage 1, nothing drawn yet): each region gets its own weather from the day and night clock, the same on
  every PC with no network message. The calendar holds clear days, rain, storms, snow, sandstorms, toxic storms and
  wind, with a dawn mist and a night aurora. Rain or a storm comes on about 1 game day in 6 where rain fits, for 7.5 to
  20 real minutes. `sbo weather forecast` lists the next spells. `weather=off` and `daynight=off` count in solo only:
  Coop sessions, matches and the realm keep both on. Steam's server time corrects a PC clock more than 3 s off. It has
  not run in game yet (see [Weather](world/weather.md)).
- The team shop: `sbo teamshop` on a coop save opens Stellar Blade's own shop screen, the one the vending machines
  open, with outfits made by SBO team members for gold. For now it sells one item: the Gothic Rose suit, the game's cut
  `BS_1000` outfit, for 5000 gold. The game does the buy and puts the suit in EVE's inventory. Each player buys in
  their own game. Nothing of the shop goes over the Steam link. Its rows go in at the title screen and never reach your
  own saves. It has not been tested in game yet (see [world/teamshop.md](world/teamshop.md)).
- The Stellar Closet: the game's Equipment page holds it. Open it from the pause menu, from the Closet row of the SBO
  menu's Online tab or with `sbo closet menu`. In it EVE wears pieces of different outfits together, slot by slot:
  base body, skin suit, underwear, stockings, top, pants, shoes, gloves, belt, coat, cape, jewellery and body
  hardware. A full-body outfit overrides the body slots. Its page records one check in game: the read of the stock hairs for the Head tab
  passed on 2026-11-27 with 25 hairs and 3 ponytails (see [closet/closet.md](closet/closet.md)).
- Characters: `sbo character <id>` puts one of 12 SBO characters on EVE in place of her own look. Lily has 7 outfits,
  so the list holds 18 ids. On a coop save the character is an item that EVE wears. It stays in that save, which
  `sbo saves export` then refuses. In Online the character is display only. Your own saves refuse it. The character creator opens at the first Online arrival while no
  character is stored, then from `sbo character pick` or the Character row of the pause menu's Online page. It shows
  the pick on SB's own menu stage. The pick is kept in `sbo-creator.txt` and on the SBO server when signed in. Players
  of the shared world receive it as a look number, which nothing draws yet. The characters' pak `zSBO_Characters_P`
  ships with the next release. The creator has not been tested in game (see
  [characters/characters.md](characters/characters.md)).
- The Xion lift (experimental test tool): `sbo lift place` places each end of a lift where EVE stands, its top end in
  Stellar Blade's Xion and its bottom end in SBO Xion. The cabin is Stellar Blade's own, spawned at run time.
  `menu_key` in the cabin, or View held 1 s on a pad, starts the ride. It needs the Steam link, a coop save and the
  zSBO_Xion test pak. Its page records no game test (see [world/xionlift.md](world/xionlift.md)).
- `sbo leviathan` shows Leviathan, a Naytiba cut from the game whose models and animations are still in its files, as
  a display-only model in front of EVE, with a free camera for filming. `sbo gardener` and `sbo tendril` do the same
  for two more cut Naytibas, the Gardener and the Tendril (see
  [fight/bosses.md](fight/bosses.md#cut-enemy-preview-sbo-leviathan-sbo-gardener-and-sbo-tendril)). In the viewer none
  of them can be fought: the game has no entry for them in its character table (`sbo gardener fight` and
  `sbo tendril fight`, below, add the Gardener's and the Tendril's). `sbo mann`, `sbo nier`, `sbo orcal` and
  `sbo enya`
  show the early Mann model, the NieR collaboration's three cut machines and prototype statues of Orcal and Enya the
  same way.
- `sbo lion` spawns the Lion, a boss cut from the game, as a real enemy to fight on a coop save. The game's files keep
  its model, animations and attacks but no table row, so the mod adds the 222 rows it needs to the game's tables in
  memory. `sbo lion intro` plays its entrance first. It writes nothing to a save, and only your game has it (see
  [fight/bosses.md](fight/bosses.md#cut-boss-sbo-lion)).
- `sbo gardener fight` spawns the Gardener the same way: a cut artillery Naytiba about 20 m tall that never walks and
  shells EVE from its mouth. The mod adds the 13 rows it lacks to the game's tables in memory. It is not tested in game
  yet (see [fight/bosses.md](fight/bosses.md#cut-enemy-sbo-gardener-fight)).
- `sbo tendril fight` spawns the Tendril the same way, a cut Naytiba that strikes with four chains on its head. The
  game has no skill presentations for its animations either, so the mod builds them in memory from its own clips, and
  adds the 107 rows it lacks. It is not tested in game yet (see
  [fight/bosses.md](fight/bosses.md#cut-enemy-sbo-tendril-fight)).
- `sbo wear` puts EVE in two cut hairs (mechanical cat ears and rabbit ears) and four cut suits, Gothic Rose among
  them, by changing the meshes drawn. Your equipment and saves stay as they are, and your friend's ghost of you shows
  the look too (see [eve/eve.md](eve/eve.md#cut-hairs-and-suits-sbo-wear)).
- `sbo scene` plays two scenes cut from the game through its own cutscene player, each at its place in the world:
  Emil's farewell from an ending of the first DLC and Orcal's monologue from the 2022 trailer. It writes nothing to a
  save and has not been tried in game yet (see [story/scenes.md](story/scenes.md#cut-scenes-sbo-scene)).
- `sbo lines` shows the subtitles of four scenes cut before they were voiced in the chat's feed, timed as the game's
  sequences give them: the first meeting with Adam, Quest_Sub_015 with Mann and Orcal's last message, Quinn and Sky
  Hall. The text comes from your game, which has most of them in English and Korean only, so other languages show the
  Korean. `sbo lines enya` plays seven voice takes of Enya and Su that the game never uses. Neither has been tried in
  game yet (see [story/scenes.md](story/scenes.md#cut-scene-lines-sbo-lines)).
- `sbo fly` and `sbo slowmo` switch on the developer flight (a third press of the space bar in the air, or R2 held)
  and slow motion (R1) that the game ships turned off, on a coop save. The flight in this form has not been tried in
  game yet (see [eve/eve.md](eve/eve.md#debug-flight-and-slow-motion-sbo-fly-and-sbo-slowmo)).
- `sbo glide` brings back EVE's cut glide: with Jump held in the air, she falls at a tenth of the normal gravity, on a
  coop save. It has not been tried in game yet (see [eve/eve.md](eve/eve.md#cut-glide-sbo-glide)).
- `sbo chainspin` asks for EVE's cut Tachy Mode ChainSpin once, while she is in Tachy Mode: a spin of four hits whose
  last one stuns, with no button and no wing animation. `sbo devmenu` runs the 20 rows of the game's developer menu
  that still work (no damage, speed, attack, gauges, enemy rows), and `sbo devinfo` opens its quest debugger or
  player info panel. These test commands have not been tried in game yet (see
  [eve/eve.md](eve/eve.md#cut-tachy-skill-sbo-chainspin) and
  [cutmenus/menus.md](cutmenus/menus.md#developer-menu-sbo-devmenu-and-sbo-devinfo)).
- `sbo emote <name>` plays one of EVE's clips through the game's own animation call: 31 photo-mode poses held until
  she moves (grouped under the categories of the game's cut Social Action menu), two waves, and six clips of hers made
  for two enemies with no character in the game files: the Chariot, which was cut (its struggle and her takedown on
  it), and Kali, possibly an early name of a shipped enemy (her takedown on Kali and Kali's grab). It has not been
  tried in game yet (see [eve/eve.md](eve/eve.md#emotes-sbo-emote)).
- The emote wheel: hold F2 (`emote_key`), or D-pad Left for 0.3 s on a controller (`emote_pad`), to open a wheel in
  the look of the game's own item wheel. Point at an emote with the mouse or the right stick and let go: EVE plays it,
  as `sbo emote <name>` does. Its 8 pages are Greeting, Expression, Orders, Emotions, Pose 1, Pose 2, Dance and Cut.
  The game keeps running while the wheel is open. `emote_pad=off` turns the D-pad Left hold off. It has not been
  tested in game yet (see [players/interface.md](players/interface.md#emote-wheel)).
- `sbo shortcut` lists the 15 developer saves of the cut Load Shortcut menu, read from the game's files: the map and
  camp each one starts at. `sbo shortcut load` writes one as coop slot 5 for Load Game, without its achievement
  list. It needs `shortcut_load=on` (the default), and what is left of the developer's progress can still unlock
  Steam achievements. Neither has been tried in game yet (see
  [cutmenus/menus.md](cutmenus/menus.md#cut-load-shortcut-saves-sbo-shortcut)).
- At its first run the mod opens a guide of nine pages, with art of Mother Sphere by timediffer24. The Guide row of the
  SBO menu and `sbo guide` open it again (see [players/interface.md](players/interface.md#guide)).
- Each player's .pak mods are named over the link, and a notice says which ones the other player lacks. A friend's CNS
  outfit shows on your ghost of them when your own CNS packs declare its files (see
  [online/partner.md](online/partner.md#mods-and-cns-outfits)).
- If `UE4SS-settings.ini` has `HookBeginPlay` or `bUseUObjectArrayCache` on, a notice says so: the first can crash the
  game when EVE lets go of a movable crate (see [docs/players/troubleshooting.md](players/troubleshooting.md)).
- Solo test tools run the whole ghost pipeline on one PC: a network loopback, and a recording with its replay.
  `sbo where` compares positions between two PCs.
- The mod never writes your unlocks or equipment, and writes your own saves only when you export a coop save over one
  of them (`sbo saves export`, after a backup). It changes the inventory only when you buy in Night Operation's shop
  or send and take a `sbo gift`, on a coop save, or pay 500 betacrystal to bring the bike back at Xion, on any save
  (see [docs/vehicles/bike.md](vehicles/bike.md#bringing-it-back-at-xion)). It reads your saves to make separate coop copies of them (see
  [docs/players/saves.md](players/saves.md)).

The ghost is display only, and items are not shared, except the consumables sent with `sbo gift`. The experimental
Shared enemies option (SBO menu, Options, Combat) is on by default. It ran with same place on two PCs on 2026-10-21,
with 0.4.0 (see [Status](#status)). It has not been tested in game on build 26123051. It shares common enemies only
while both players play a coop save (see [fight/enemies.md](fight/enemies.md#shared-enemies-experimental)). Same place, same
spawns, shared bosses, shared flinches and stagger resistance build on it. They are experimental and on by default too.
A shared boss ends with the first finisher press on any screen (the host's `boss_finish`). With story together on, its
QTE goes to the player whose hit brought it down (see [fight/enemies.md](fight/enemies.md#the-finisher)).
The host's settings decide them for both games. As guest, the Same place row of your SBO menu can still turn same
place off on your screen. Shared flinches show a light hit's flinch in both games. Stagger resistance raises an
enemy's poise for a short time after it reacted to hits from two or more players (see
[fight/enemies.md](fight/enemies.md#flinches-and-stagger-resistance)). The
experimental Shared quests option (Options, Saves) is on by default and untested in game. While both players play a
coop save, it makes the quest steps that the host and the guest make together in the guest's game too, through the
game's own quest functions (see [players/playing-with-a-friend.md](players/playing-with-a-friend.md#shared-quests-experimental)). A
quest step the guest makes first moves the host's quest too, with Story together on or off. The experimental Shared
world option (Options, Session) is on by default and untested in game. While both players play a coop save, a door, lever, switch, crane, lift or shortcut that one player works changes in the other's game too,
puzzle doors and water gates included. Chests, supply boxes and anything else that gives an item stay each player's
own. The end of the AltesLab trap floor raises the scaffolding in both games. Each zone also catches up when
a player enters it: the doors and switches the other changed there come in, the host's state winning a conflict (see
[world/objects.md](world/objects.md)). The experimental Story together option (Options, Session) is on by default and
untested in game. While both players play a coop save, a cutscene or a talk the host plays plays in the guest's game
too, with the host's choices, QTE results and skips. A story trip the host starts takes the guest along (see
[story/together.md](story/together.md)).

## SBO lobby and matches

The recruiter near Roxanne in Xion now appears at each Xion load, on any save. On a coop save, his Join choice saves
the game and takes EVE to the SBO lobby, a waiting room in Xion's hidden training room. Its menu searches for a public
match lobby of a mode or hosts one, hosts a private one with a join code, or joins one by its code. A match lobby
holds up to 8 players, each shown to the others as a ghost, with chat and a mute for each player; nobody waits for the
host's answer, and the link goes through Steam's relays only. When 2 players have linked, a countdown of 10 s starts
(5 s when the lobby is full). Score attack is the first mode built. At 0 every player of a score attack lobby plays the
same challenge from her spot in the lobby room, picked by the host or drawn at random. Each game sends its score and
time. The host's game checks them and sends the ranking, which the result panel shows; each player's best match run is
kept in `sbo-records.txt` (see [Score attack](online/modes/scoreattack.md)). In a Doro race lobby every player
races the same track at once as a Doro, from her slot on its start line: the host's pick, or one drawn at random among
the tracks the room offers. Xion's training room has an official track, `xion_eight`; a host can also offer a track
she recorded in the room. Each game sends its splits and its time. The host's game checks them against the track and
sends the ranking, the shortest time first. Each player's best time on a track goes in `sbo-records.txt` (see
[Races in a match](online/modes/race.md#races-in-a-match)). The free-for-all is not built: at 0
nobody travels to an arena and nothing is scored. Leave reloads the save made at Join, next to the recruiter. Five hall
lobbies replace the training room when the hall lobby pak is installed; the code is in this version, but the pak is not
published yet. `sbo pvp` tests PvP damage between two linked friends: hits on a stand-in at the friend's ghost take HP
off her EVE, never below 1 HP. See [SBO lobby and matches](online/lobby.md).

Tested in game, on one PC only: the Join and the travel to Xion's training room (2026-11-12) and to a hall lobby with a
local pak (2026-11-14), each time with a Search that found nobody and hosted a lobby. Not tested in game: Leave and the
return, any match lobby with two or more players, private matches, the countdown and the round's start, score attack,
Doro races in matches, the PvP test and the black screen held over each arrival.

## Night Operation

This project found Night Operation in the game files: a multiplayer wave-survival mode that Shift Up prototyped and cut
before release. Its recruiter was meant to stand next to Roxanne in Xion's Scrap Market. The plan is to bring the mode
back for friends over Steam, started from the recruiter's Join choice. A Night Operation run holds two players at most
today: in a Coop session of more than 2 players the host cannot start one (see
[More than 2 players](players/playing-with-a-friend.md#more-than-2-players)). The match lobbies hold eight players but
run no Night Operation yet. Join takes you to the [SBO lobby](online/lobby.md) instead. The mod never contacts the
cut mode's online services (Shift Up's servers).

`sbo nightop start` runs five timed waves of the game's monsters at EVE where she stands, with an 8-minute timer and a
score, on a coop save. `sbo nightop start easy`, `hard` or `nightmare` changes the number of monsters (15 to 40 in
all, 20 at normal), the time limit and the shop points. With no Steam session it is a solo run. In a session the host
types it, at his level, and both games get the same waves while both screens show one timer and one score; with shared
enemies on, each wave monster has one HP bar and one death in both games. With the experimental revive on, a dead EVE in
such a run is down for 30 s: her partner revives her with the interact key, as the cut mode planned, or she revives
herself a few times a run (`sbo nightop revive`).

A run that ends in success or time up gives points for a shop of seven items: four of the game's, and three cut items
the mod adds back (two stimpacks and the Shock Bolt ammo for EVE's gun). `sbo nightop shop` opens it in the game's own
shop screen, with your points shown as the cut Beta Seed, and on a coop save Roxanne in Xion offers the run's levels
and its supplies among her choices.

The shop screen ran in game on 2026-10-27. One solo run on 2026-10-28 spawned its waves, some monsters inside walls, but
tracked none of them. The fixes for the tracking and for the spawn points are untested, and so are the levels, the
revive, the purchases and Roxanne's choices (see [docs/online/modes/nightop.md](online/modes/nightop.md#the-coop-run)).

`sbo challenge` runs five short fights on the same code, two of them against the game's target dummies, and keeps each
one's best run in `sbo-records.txt`. They need a coop save and give no shop points. Four are solo. The fifth, the
Shooting Range, rebuilds the game's cut shooting test with its score widget, and the host can start it for both players.
They have not been tested in game yet either (see [online/modes/challenges.md](online/modes/challenges.md)).

Two research previews also run only on a coop save. `sbo recruiter` brings back the cut recruiter near Roxanne, and
you can talk to him; the mod also brings him back by itself at each Xion load, on any save, and he appeared that way in
game on 2026-11-14. `sbo no` tests parts of the cut mode in a solo game. Neither preview is a playable mode.
