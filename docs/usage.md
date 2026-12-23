# Keys and console commands

To install the mod, see [INSTALL.md](../INSTALL.md). The other player pages are listed in the
[documentation index](README.md), and what happens behind each feature is in [How it works](README.md#how-stellar-blade-online-works). The mod's
`sbo shortcut` messages, its `sbo-settings.txt` and some code comments still name this page for sections that have
moved; [Sections that moved](#sections-that-moved), at the end, gives the new place of each one.

Close the game before you change any file in the mod folder.

## Keys

The keys work with or without the console. They need the native part (`StellarBladeOnline.dll`).

| Key (default) | Action | Console equivalent |
| --- | --- | --- |
| F5 | Open the [SBO menu](players/interface.md#sbo-menu) on its Online tab, or close it from any tab. In the [SBO lobby](online/lobby.md#the-lobby-menu), open the lobby menu, or sit on a hall seat within 1.5 m that has no chair | (none) |
| View held 1 s, on a [controller](players/interface.md#controller) | With the SBO menu open, close it. On the pause menu's [Equipment page](players/interface.md#equipment-page), take the preview picture of the outfit under the cursor. In the SBO lobby, sit on a hall seat or stand up. In the [Xion lift](world/xionlift.md#the-ride)'s cabin, start the ride | (none) |
| LB, RB, on a controller | Change the tab of the SBO menu, of the SBO lobby's Settings screen or of the [Sessions screen](players/interface.md#sessions-screen). Q (A on an AZERTY keyboard) and E do the same in the SBO menu | (none) |
| RB or E on the Settings tab of the game's pause menu, or a click on its Online tab | Open the Online page: host, find or join a Coop session, the settings, the guide and the bug report ([Pause menu](players/interface.md#pause-menu)) | (none) |
| Y, on a controller | Refresh the Sessions screen's list, or stop the search that runs | `sbo list public\|friends` |
| F6 | Show the status: one line on screen (see [Notices](players/interface.md#notices)) and in `UE4SS.log` | (a short form of `sbo status`) |
| F7 | As the guest, travel to where the host last stood on solid ground (from another map, through the camp nearest him first), or cancel the travel that `follow_host=always` is about to start ([Following the host](players/playing-with-a-friend.md#following-the-host)). On the death screen, while its offer shows, get up in place and go back to a living friend on your map, or cancel `always`'s way back ([Back to a friend after a death](players/playing-with-a-friend.md#back-to-a-friend-after-a-death)) | `sbo travel host` |
| F8 | Leave the session | `sbo leave` |
| F9 | While you record a [Doro race](online/modes/race.md) track, set a checkpoint where EVE stands; nothing otherwise | `sbo race cp` |
| F3 | Put EVE on the [bike](vehicles/bike.md) or take her off it; a refusal shows its reason on screen | `sbo bike` |
| D-pad Right held 1 s, on a controller | Open the [function wheel](players/interface.md#function-wheel) (the SBO menu, gun mode, bike, Warp to Xion, Warp to last camp, Chat, Survival Protocol with SP's SBO mode installed), in a world with none of the mod's screens or the game's menus open | (none) |
| F4 | Bring the NIKKE rifle out or put it away ([gun mode](fight/gunmode.md), experimental; without the optional `zNGMSpike_P` pak it shows only the notice "Gun mode: rebuilding"). `gun_key` in `sbo-settings.txt` sets the key. G is left to Stellar Blade, which binds it to a menu action | `sbo gun` |
| A tap of D-pad Right (released within 0.4 s), on a controller | The same as F4, except while you watch a friend after a fall (spectate): that tap then switches the member you watch | `sbo gun` |
| F2, held | Open the [emote wheel](players/interface.md#emote-wheel). Point at an emote with the mouse and release F2 to play it | `sbo emote <name>` |
| F1, held | Open the [function wheel](players/interface.md#function-wheel), the same as D-pad Right held; pressed while the SBO menu is open, close the menu | (none) |
| The grenade button of the game's key settings, held, on the keyboard or a controller | With a [class](fight/classes.md#the-class-wheel) chosen on a coop save, open the class wheel in place of the game's grenade wheel. Point with the mouse or the right stick and release the button to use a tool or select a grenade. A tap stays the game's | `sbo class wheel` |
| The game's four Burst skill buttons, on the keyboard or a controller | With a class chosen on a coop save, start [the class's skills](fight/classes.md#the-burst-buttons) for Burst. A button with no class skill starts EVE's own (not tried in the game yet) | (none) |
| J, L, I, K, U, O, C, Backspace, P; L3, the right stick, LT, RT, Square, R3 on a controller | On the pause menu's [Equipment page](players/interface.md#equipment-page), on the Nano Suit or Earring list: turn, zoom and raise [the studio camera](closet/closet.md#the-studio-camera) (J, L, U, O, I, K), camera mode on and off (C, L3; in it the right stick turns and zooms, LT held with the right stick pans and raises, Square with the right stick moves the light, Square with LT or RT steps the light), reset the camera (Backspace; R3 in camera mode), take a preview picture (P) | `sbo closet menu` opens the page |
| V, Shift+U, Shift+O; D-pad Left or Right, LT, RT in camera mode on a controller | On the Equipment page, on the Nano Suit or Earring list: take the next [preview light](closet/closet.md#preview-lighting) preset (V; D-pad Left or Right in camera mode), step its intensity down and up (Shift+U, Shift+O; Square with LT or RT in camera mode) | (none) |
| G, Right arrow; R3, D-pad Right on a controller | On the Equipment page: favourite the custom outfit under the cursor (G, R3), open its Colour and options page (Right arrow, D-pad Right) | `sbo closet favourite <fit>` |
| D-pad Left held 0.3 s, on a controller | Open the emote wheel. Point with the right stick and release D-pad Left to play. A tap of D-pad Left alone stays the game's | `sbo emote <name>` |
| LB held, then D-pad Left, on a controller | Open the [chat](players/interface.md#chat-on-a-controller) box on its keyboard, as Enter does on the keyboard. The Chat entry of the function wheel does the same. The game still gets LB and D-pad Left | (none) |
| Left and Right arrows; D-pad or left stick left and right | While you watch a friend after a fall in a shared boss fight ([spectate](fight/enemies.md#down-in-a-boss-fight-spectate)) and no menu, screen or box is open, watch the previous or next member alive on your map | (none) |
| Enter | During a session or in the SBO lobby, open the [chat](players/interface.md#session-chat) box, then send a line; Esc closes the box | (none) |
| none | Host a session at once (`host_key`) | `sbo host` |

You can change F1, F2, F3, F4, F5, F6, F7, F8 and F9 on the SBO menu's Settings tab or in
[sbo-settings.txt](players/settings.md#sbo-settingstxt). The same page turns the D-pad Left hold off (`emote_pad`).
Only the file sets `host_key`. A key passes its action to the game thread, where the same checks as for the console
command apply (`sbo off` included). The log says `key F5: menu`. The other keys then log the usual `OK:` or `STOP:`
line; F5 logs one only when the menu cannot open.

Before the menu existed, F5 hosted. A settings file written by an older version has no `menu_key` line: the menu then
opens on that file's `host_key` (F5, or the key you set there, such as Shift+F5), and no key hosts at once. To keep a
key that hosts at once, set both `menu_key` and `host_key`.

## Console commands

The console comes with ConsoleEnablerMod (see [INSTALL.md](../INSTALL.md#requirements)) and opens with F10 or `~`.
Every command starts with `sbo`. Each answer goes to `UE4SS.log` as a `[SBO] OK: ...` or
`[SBO] STOP: ...` line. An unknown command prints the usage line. In Online the words that change play, a
setting or a rule are refused with a `STOP:` line.
[Online locks the settings](players/settings.md#online-locks-the-settings) lists them.

| Command | What it does |
| --- | --- |
| `sbo host` | Open the [Create a session screen](players/interface.md#create-a-session-screen), as the menu's Host a session row does. Where it cannot open, host a Coop session at once as `who_can_join`, `friends_ask` and `max_players` say: a Public or Friends only session, an Invitation session with a [join code](players/playing-with-a-friend.md#join-codes), or a Private one nobody can join |
| `sbo host public\|friends\|invitation\|closed` | Host at once with that word in place of `who_can_join`; `friends_ask` applies under `public` and `invitation` |
| `sbo invite` | Open the Steam invite dialog again while you are in a lobby |
| `sbo join` | Join the first Steam friend found in a Stellar Blade lobby |
| `sbo join <lobby id>` | Join that lobby (digits only) |
| `sbo join <code>` | Join the lobby of that [join code](players/playing-with-a-friend.md#join-codes), in capitals or not, with or without the dash |
| `sbo list public\|friends` | Search the session list's Public Coop sessions, or your Steam friends' ones |
| `sbo list` | Print the last session list's rows, numbered; with no list yet, search the Public sessions |
| `sbo join <row>` | Join the Coop session of that row of `sbo list` (1 to 99) |
| `sbo copy` | Put your join code on the clipboard while you host with one (the menu's Copy my code row) |
| `sbo allow <SteamID>` / `sbo deny <SteamID>` | Let in or refuse the player who is not your Steam friend and waits for your answer |
| `sbo remove <SteamID>` | Remove a player from the session you host and put them on your [block list](players/playing-with-a-friend.md#block-list): they cannot come back to any game you host |
| `sbo block <SteamID>` | Put a player on your block list without a session; a player in the game you host is removed as well |
| `sbo unblock <SteamID>`, `sbo unblock all` | Take one player off your block list, or empty it |
| `sbo blocked` | Print how many players your block list holds (the file keeps only hashes, so it cannot name them) |
| `sbo leave` | Leave the session (F8) |
| `sbo match search <mode>`, `sbo match create <mode> [hour]`, `sbo match cancel`, `sbo match end`, `sbo match join <code>`, `sbo match leave` | A [match lobby](online/lobby.md#search) of up to 8 players (experimental). The modes are `scoreattack`, `race` and `ffa`. A `scoreattack` round plays a challenge in the lobby room ([Score attack](online/modes/scoreattack.md)). A `race` round races a track in the lobby room ([Races in a match](online/modes/race.md#races-in-a-match)). An `ffa` round's start does not take anyone to an arena yet. `search` joins an open public lobby of that mode, or hosts one when none is open; `create` hosts a private one that players join with its [join code](players/playing-with-a-friend.md#join-codes), with the hour of the game day pinned for its members when an hour is given (0 to under 24, `9.5` is 09:30); `cancel` stops a search; `end` ends the round you host; `join <code>` and `leave` work like `sbo join <code>` and `sbo leave`. `search` and `create` are refused while you are in a lobby. They run from the console anywhere and on any save, not only in the SBO lobby; outside it they have not been tested in game |
| `sbo mute <SteamID>` / `sbo unmute <SteamID>` | Drop that player's chat lines, or show them again, in any lobby until the game closes (experimental). The `member=` lines of `sbo status` start with each member's SteamID, masked to its last 4 digits, which these commands take too |
| `sbo travel host` | As the guest, travel to where the host last stood on solid ground (F7), or cancel the travel that `follow_host=always` is about to start ([Following the host](players/playing-with-a-friend.md#following-the-host)). On the death screen it does what F7 does there |
| `sbo travel spot [<world>] <x> <y> <z>` | Solo test of the spot warp: the game's own position warp to that place in whole centimetres, yaw 0, with no camp and no session; with a world of the game's story worlds (`core/worlds.lua`), that world's name goes into the warp's record. The result is in `UE4SS.log` and `sbo-link.log` ([The spot warp](online/group-internals.md#the-spot-warp)) (test command, coop save only) |
| `sbo travel probe <camp>` | Solo test of the follow's travel: the game's own fast travel to one of its 120 camps that your save has activated (the `activated=` line of `sbo status`), with no session and no host's answer; any other camp is refused, see [Following the host](players/playing-with-a-friend.md#following-the-host) (test command, coop save only) |
| `sbo status` | Print the full state: link, friend, notices, pose path, save slot, ghost |
| `sbo report` | Write `sbo-report.txt`, to send with a bug report |
| `sbo mark [text]` | Write a numbered line in your logs and your friend's, to line up the steps of a [test played together](#sbo-mark) |
| `sbo where` | Print one line of positions to compare between two PCs |
| `sbo near [metres]` | Print the zone objects the game spawned within that range of EVE (8 m by default, 100 at most), nearest first: row, class, position, state, whether hidden, whether it collides. A test tool for the Matrix XIII map |
| `sbo puppet` | Turn the ghost on or off by hand |
| `sbo basesuit` | Draw the ghost's body and hair on the base suit, or back on her own meshes |
| `sbo look` | Show which looks are on |
| `sbo look <cloth\|dyes\|effects\|drone\|sounds\|faces> <on\|off>` | Turn one look on or off until the mod reloads |
| `sbo cns` | Show whether the ghost's CNS part is on and which mod assets the crash sentinel set aside |
| `sbo cns reset` | Clear the set-aside list, turn the CNS part on again and build the ghost again |
| `sbo wear [<name>\|off [hair\|suit]]` | Put a [cut hair or suit](eve/eve.md#cut-hairs-and-suits-sbo-wear) on your EVE (display only, untested in game), or give the game's back |
| `sbo character [<id> [mix]\|off\|list\|status]` | Put one of SBO's [characters](characters/characters.md) on your EVE in place of her own look, give her own look back, list them or print the status line. Coop saves and Online only. On a coop save the character is an item, which [stays in that save](characters/characters.md#on-a-coop-save) and blocks `sbo saves export`. `mix` works in Online only |
| `sbo character pick` | Open the [character creator](characters/characters.md#the-character-creator) on its Character tab (untested in game) |
| `sbo character stage <id>\|eve\|on\|off` | Test words for [SB's menu stage](characters/characters.md#console-words): a character or EVE on the stage EVE, the stage entered by the native part, or EVE's look back on it and the stage left (untested in game) |
| `sbo lines [<name>\|stop]` | Show the subtitles of a [scene cut before it was voiced](story/scenes.md#cut-scene-lines-sbo-lines) in the chat's feed, or play unused voice takes, or end it (untested in game) |
| `sbo emote [list\|<name>\|off]` | Play one of [EVE's clips](eve/eve.md#emotes-sbo-emote) (a photo-mode pose held until she moves, a wave, a clip of the Cut category; untested in game), list them or end it |
| `sbo bike` | Put EVE on the [bike](vehicles/bike.md) or take her off it, on any save (untested in game) |
| `sbo bike status` | The bike's preload, whether it is on EVE, whether she rides (with the way of her riding pose, `rig` or `hold`), its four riding values, where it is [parked](vehicles/bike.md#where-the-bike-stays) (`parked on <map>`, with `<n> m away` on her map, or `no place yet`) |
| `sbo bike tune [<name> <value>]` | The four [riding values](vehicles/bike.md#sbo-bike), or one changed for your next rides until the mod reloads. A change is refused on the guest of a Coop session and in Online |
| `sbo gun [status]` | Alone: bring the NIKKE rifle out or put it away, as `gun_key` does ([gun mode](fight/gunmode.md), experimental). `status` prints one line: whether the rifle is out, firing mode or moving, the key and the shots fired, as `gun mode on (moving), key F4, 12 shots` |
| `sbo loopback <delay ms> <jitter ms> <loss %>` | Run your own ghost through a simulated network on one PC |
| `sbo loopback off` | Stop the loopback |
| `sbo record` / `sbo record off` | Record what you send (table and poses) to `sbo-record.bin` |
| `sbo replay` / `sbo replay off` | Play `sbo-record.bin` back as a ghost, in a loop |
| `sbo bench ghosts <0-64> [full\|mid\|far] [ring <1-300>] [nocloth] [noshadow] [add]` | Put up to 64 local ghosts on a ring around EVE that replay her own pose, with a `Bench:` line a second in `UE4SS.log` of what they cost ([Ghost bench](#ghost-bench-sbo-bench); developer command, untested in game) |
| `sbo bench off` / `sbo bench` | Remove the bench ghosts and stop the lines / say whether the bench runs |
| `sbo nightop [start [easy\|normal\|hard\|nightmare] [noaggro\|nomove]\|stop]` | [Night Operation's run](online/modes/nightop.md#the-solo-run-sbo-nightop) at one of four [levels](online/modes/nightop.md#levels), solo or, started by the host at his level, [for both players](online/modes/nightop.md#the-coop-run) (one solo run in game, on 2026-10-28, tracked none of its monsters and spawned some inside walls; the fixes for the tracking and for the spawn points are untested in game; coop save only; `stop` on any save) |
| `sbo nightop revive` | In a coop run with `revive=on`, while your EVE is down: revive her yourself, a few times a run ([Down and revive](online/modes/nightop.md#down-and-revive)) (untested in game, coop save only) |
| `sbo nightop shop` | Night Operation's [reward shop](online/modes/nightop-shop.md#the-shop-screen-sbo-nightop-shop) in the game's own shop screen, your points as Beta Seeds, with its seven items (two cut stimpacks and the cut [Shock Bolt](online/modes/nightop-shop.md#cut-ammo-shock-bolt) ammo among them; the Shock Bolt only once EVE's gun can fire it) (the screen opened in game; buying from it is untested; coop save only) |
| `sbo nightop buy [<n> [count]]` | The same shop from the console: your points and its seven items, or a buy of 1 to 10 of one of them (untested in game, coop save only) |
| `sbo scoreattack [status\|pick <challenge>]` | [Score attack](online/modes/scoreattack.md#settings-and-commands) (untested in game): alone or `status`, one line with the host's challenge pick, your last round, its state and its ranking; `pick random`, a challenge's name or its number (1 to 5) sets the pick as the lobby menu's Challenge row does. Only the host's pick counts. Needs the Steam link |
| `sbo fish [status\|start [<minutes>]\|stop]` | [Fishing tournament](online/modes/fishing.md#settings-and-commands) (untested in game): alone or `status`, one line with your last tournament, its state, its clock, the board and the ranking; `start` on the host of a Coop session starts one of 10 minutes, or of 1 to 60, for every player past the handshake; `stop` on the host cancels it in every game. Needs the Steam link |
| `sbo photohunt [status\|start [<minutes>]\|stop\|try [<row> ...]]` | [Photo hunt](online/modes/photohunt.md#settings-and-commands) (untested in game): alone or `status`, one line with your last round, its state, its clock, the board, the ranking, the photo checks' state and the targets your map offers; `start` on the host of a Coop session starts one of 15 minutes, or of 1 to 60, with three photo targets of the host's map for every player past the handshake; `stop` on the host cancels it in every game; `try` checks up to 3 targets at each selfie photo for 5 minutes, alone, each photo logged. Needs the Steam link |
| `sbo sp [status\|start <tier>\|back\|seeds\|shop\|buy <n\|id>\|pay\|gc <keep\|generational [minormul [majormul]]\|incremental [pause [stepmul]]>]` | [Survival Protocol](online/modes/sp.md) (tested solo in game on 3 December 2026 for `start`, `back` and the payout after a death; not yet for a win, `buy`, a controller or two PCs; `start` needs SP's SBO mode): alone or `status`, the link role, whether a partner is linked and the SP lines relayed; `start <tier>` saves the coop save and starts SP's tier 1 to 6 ([A run from the coop save](online/modes/sp.md#a-run-from-the-coop-save)); `back` leaves the run for the coop save; `gc` sets the Lua GC of the next run, for tests (`keep` leaves it as it is; a parameter of 0 or none keeps Lua's). SP has no session words of its own: a run with a friend goes inside SBO's Coop session (`sbo host`, `sbo join`, `sbo invite`, `sbo leave`). Needs the Steam link. The four [Beta Seeds](online/modes/sp.md#beta-seeds-and-the-reward-shop) words need a coop save. `seeds`, `buy` and `pay` also need Night Operation on. `shop` does not: `seeds` says the Beta Seeds on this save; `shop` lists SP's rewards, one a line, with their prices; `buy` buys a reward by its number in `shop` or by its id (a word with an underscore, as `d1_c2`); `pay` pays the last run now instead of at the next 2 s check |
| `sbo tiers [on\|off\|pay\|force <1-6\|boss>\|trait [<name> <on\|off>]\|bosshp [on\|off]]` | World tiers (untested in game, needs Survival Protocol's world tier lines, the host's in a Coop session): alone, one line with the native part's state, this save's setting, the enemies seen and raised, the kills and the respawn seeds paid this hour; `on` or `off` sets world tiers for this coop save (the save's [difficulty tier](story/escalation.md) stays on the enemies either way); `pay` pays the kills not paid yet now instead of at the next 30 s batch; `force` puts that tier, or the boss line, on the next enemy that can take one (refused in a Coop session); `trait` shows the tier traits' switches or sets one for this game launch; `bosshp` shows or sets the story bosses' HP raise from Dusk on for this game launch (on by default, see [Story bosses](fight/tiers.md#story-bosses)). A coop save only. In a Coop session the host's setting and lines decide for every player |
| `sbo scaling [status]` | Enemy scaling (untested in game): the native part's line, `scaling=<on\|off> n=<players> seen=<n> raised=<n> why=<word>` |
| `sbo raid [status\|list\|go <tier>\|leave\|spot\|grades]` | Raid bosses (`go` is untested in game, needs Survival Protocol's raid lines): alone or `status`, the raid's state, then each tier's state; `list` one line per raid; `go <tier>` starts that raid as its row on the raid page does, with no second Select; `leave` leaves the raid that is on; `spot` logs EVE's map and place; `grades` the save's grade points, kills paid and spends. A coop save only, alone |
| `sbo arrival [status\|play [<second>]\|skip\|shot <1-56>\|shot off\|screen\|pods [clear]\|land]` | [The arrival](online/arrival.md) of a new character (untested in game): alone or `status`, the mark of the played character, as `arrival: character <id>, mark movie (never started, the movie is due), movie due`; `play` plays the whole movie in SBO Xion, or the rest of it from a second on, and leaves the mark as it is; `skip` ends the movie with EVE at her landing; `shot <n>` plays that cut of the movie in SBO Xion and holds its last picture until `shot off`; `screen` plays the title's cut with the name of the game and the skip hint, for 30 s or until the skip; `pods` lets the arrival pods fall onto the gate road, `pods clear` takes them and the standing pods away; `land` puts EVE at her landing beside her pod |
| `sbo tour [status\|here]` | [Lily's guide](online/tour.md) (untested in game): alone or `status`, the quest chain of this save and whether Lily stands; `here` puts Lily where EVE stands in SBO Xion until the mod reloads and logs the line that keeps her there |
| `sbo class [status\|pick <class\|none>\|tool <1-3>\|tree\|take <skill> [1-6]\|try <skill> <1-6> <0-10>\|try off\|wheel\|ready\|band <a\|b\|c\|auto>\|burst <1-4> <skill\|auto>\|burst fill\|variant <skill> <on\|off\|buy>\|rifle <on\|off>\|drone <on\|off>]` | [Classes](fight/classes.md) (the grenade button on a pad is untested in game): alone or `status`, the class of this coop save, its tools with their cooldowns and the seconds left, then the wait of [Field dressing](fight/classes.md#field-dressing) for every class but the Vitalist, the [variants](fight/classes.md#variants) that are on, whether their rows are in, what the held grenade button does, the skill on each [Burst button](fight/classes.md#the-burst-buttons) with its cost, its cooldown, the charges left and the lock, then the tier band; `pick` takes `vitalist`, `overseer`, `exoguard`, `mechanist`, `descender`, `lancer`, `tachyon`, `splicer` or `none`, as the class page on the SBO menu's Modes tab does; `tool` uses that tool of the class; `tree` logs its XP and its skills with the [steps](fight/classes.md#xp-and-steps) of each node and the variant bought; `take` buys the next step of that node of a skill, or opens the skill when no node is given, as the class tree page does; `wheel` opens the [class wheel](fight/classes.md#the-class-wheel) with no button held. `ready` (every tool and Field dressing ready again), `band` (the tier band of stasis and the slow field), `burst` (a skill of any class on a Burst button, or `fill` for 2,400 Burst) `try` (a node with that many steps until a Lua reload, at no cost and not saved; `off` ends it) and `variant` (buys a skill's variant with grade points or switches it, as the class tree page does) are test words, refused with a friend linked. `rifle off` turns the class skills off while SBO's rifle is out until `rifle on` (the default: they run with it) or a Lua reload. `drone off` makes Long shot hit with nothing seen until `drone on` (the default: it fires the missile of EVE's drone) or a Lua reload. A coop save only, refused in Online |
| `sbo difficulty [status]` | [Difficulty](story/escalation.md) (untested in a Coop session): the difficulty tier of this coop save by its name and its place (`Dawn, tier 1 of 6` on a save with no file), its 15 story missions (`open`, `fresh` or `done`, the page on the SBO menu's Modes tab lists them by name) and the raw reads. No word sets a tier. A coop save only |
| `sbo replay eidos7 [<0-3>]` | [Story replay](story/replay.md) (experimental, untested in game): writes a save in which Eidos 7 plays as on a first run, made from that coop save, as coop slot 5 for Load Game. Typed twice within 10 s, at the title with coop saves on, alone. The old slot 5 is backed up first. Without a number, how the last one went. Refused in a session and in Online |
| `sbo challenge [<name>\|stop]` | [Challenges](online/modes/challenges.md): the list with each best run, a start by name or number (1 to 5), or the end of the run that is on (untested in game, coop save only; solo but the [Shooting Range](online/modes/challenges.md#shooting-range), which the host can start for both players; `stop` on any save) |
| `sbo no [heal\|rule\|spawnpt\|actor]` | Night Operation probe (research preview, coop save only) |
| `sbo recruiter [off]` | Night Operation recruiter (research preview, coop save only). He also appears by himself at each Xion load, on any save; `off` keeps him away until the next one |
| `sbo scene [emil\|orcal\|stop]` | Play a [cut scene](story/scenes.md#cut-scenes-sbo-scene) through the game's cutscene player (untested in game, coop save only), list the scenes or stop the one that plays |
| `sbo leviathan`, `sbo gardener`, `sbo tendril`, `sbo mann`, `sbo nier`, `sbo orcal`, `sbo enya`, each with `[list]\|show\|move\|skin\|cam\|play\|off` | Read a [cut model](fight/bosses.md#cut-enemy-preview-sbo-leviathan-sbo-gardener-and-sbo-tendril)'s assets, or show it in front of EVE with a [free camera](fight/bosses.md#free-camera) to film it, one model at a time and no enemy spawned (test commands; `show` and the camera turned on on a coop save only) |
| `sbo lion [intro]\|rows\|control`, `sbo lion brain skulling\|lurker`, `sbo lion unfreeze [init]` | The [cut Lion](fight/bosses.md#cut-boss-sbo-lion) as an enemy to fight (test command; fought in game on 2026-10-24): spawn one, with its entrance first; add its rows only; spawn an Antlion through the same call; pick the tree of the next Lions; put back the engine switches that can freeze its mesh (spawns on a coop save only) |
| `sbo gardener fight [intro\|half\|skulling\|rows]` | The [cut Gardener](fight/bosses.md#cut-enemy-sbo-gardener-fight) as an enemy to fight (test command, untested in game): spawn one, with its entrance first, at half size, or with the Lion's tree; add its rows only (spawns on a coop save only) |
| `sbo tendril fight [rows]` | The [cut Tendril](fight/bosses.md#cut-enemy-sbo-tendril-fight) as an enemy to fight (test command, untested in game): spawn one, with the Shows of its attacks built in memory first; add its rows and build its Shows only (spawns on a coop save only) |
| `sbo chainspin` | EVE's [cut Tachy Mode ChainSpin](eve/eve.md#cut-tachy-skill-sbo-chainspin), started once while she is in Tachy Mode (test command, untested in game, coop save only) |
| `sbo mxiii` | A camp travel into the [cut Matrix XIII area](world/matrix13.md) and a camp there. It is an experimental test command, solo and on a coop save only. It needs the v5 zMXIII_P test pak, which the mod does not ship. On 2026-10-27 its travel arrived with test pak v2 after a reload, on build v0.6.0-beta.3-250-g51dbdf1. On 2026-10-28 its rows went in at the title, on build v0.6.0-beta.3-258-g9bb5cd5. On 2026-11-18 its travel arrived at the Tetrapod camp with the v5 pak, on build v0.11.0-277-gd9bb23bf |
| `sbo mxiii 30` | The same with a travel to a second camp, in the area's third zone (experimental test command, untested in game; needs the v5 test pak; solo, coop save only) |
| `sbo mxiii leave` | The way out of Matrix XIII: a travel back to the camp where EVE respawned before `sbo mxiii`, or to another camp your save has activated (test command; ran in game on 2026-10-28, build v0.6.0-beta.3-258-g9bb5cd5, with test pak v3; solo, coop save only) |
| `sbo xion`, `sbo xion gate` | SB's warp into [SBO Xion](world/maps/sboxion.md), an empty copy of Xion in a world of SBO's own, at its city point or its gate point (experimental test command, untested in game; needs the zSBO_Xion test pak, which the mod does not ship; solo or in a Coop session, where each player enters with this command; coop save or the Online save only) |
| `sbo xion leave` | The way out of SBO Xion: SB's reload of the coop save or the Online save, which the native part runs only from SBO Xion (test command, untested in game; coop save or the Online save only) |
| `sbo xion status` | One status line: the pak, the rows, the native part's last answer, EVE's place, the nearest waypoint and, inside SBO Xion, the recovery's state, the rooms' state, the NPCs' state and the last look (characters, levels, zone, area, EVE's life state) |
| `sbo xion rooms on` or `off` | Inside SBO Xion, with a pak that holds its [rooms](world/maps/sboxion.md#the-rooms) (five, eleven or fifteen, then the gate G18 of the [underground district](world/maps/sboxion.md#the-underground-district) with the eighth to thirteenth full test builds; G18 and E2 with the fourteenth): puts Stellar Blade's closed doors back (`off`, for a look at them) or hides them again so the rooms are open (`on`). Alone, it prints the rooms' state (experimental; the first five rooms ran in game) |
| `sbo xion tetrapod in` or `out` | Inside SBO Xion, with the full test pak: puts EVE inside [the Tetrapod](world/maps/sboxion.md#the-tetrapods-door) or back in front of it. Alone, it says whether she is inside (test command, untested in game) |
| `sbo xion tetrapod probe`, `probe <n>` or `probe only <n>` | Inside SBO Xion, with the full test pak: puts EVE inside the Tetrapod with no part solid, then makes its parts solid one each pass, from part 1, from part n or part n alone, to find the one that kills her. Its lines go to `UE4SS.log` ([the probe](world/maps/sboxion.md#the-probe); test command, untested in game) |
| `sbo xion npc`, `sbo xion npc <n>` or `sbo xion npc turn <degrees>` | Inside SBO Xion, with the full test pak: the clip or the turn of [the NPC](world/maps/sboxion.md#the-npcs) nearest to EVE. Alone, it prints its state and its clips (test command, untested in game) |
| `sbo lily signal` | [Lily's signal](world/lily-signal.md) by hand: the mod's quest "On Time", then `sbo mxiii`'s camp travel (experimental test command, no recorded run in game; "On Time" itself started in game on 2026-11-18, build v0.11.0-277-gd9bb23bf; needs the zMXIII_P test pak; solo, coop save only) |
| `sbo lily signal quest\|travel\|next\|status` | The quest alone, the travel alone, the task of the step "On Time" is at (a test word), or one status line (the status on any save) |
| `sbo lily talk prologue\|arrival\|finale [kit]` | One of Lily's talks by hand, in the game's subtitle box or, with `kit`, in the mod's own subtitles; `sbo scene lily` is the prologue talk (same conditions as `sbo lily signal`) |
| `sbo lily hold on\|off` | The talks' reading holds on or off until the next Lua load (any save) |
| `sbo fly on\|off`, `sbo slowmo on\|off` | The game's [developer flight and slow motion](eve/eve.md#debug-flight-and-slow-motion-sbo-fly-and-sbo-slowmo): a third press of the space bar in the air flies (test commands, untested in game; on on a coop save only) |
| `sbo glide on\|off` | EVE's [cut glide](eve/eve.md#cut-glide-sbo-glide) while Jump is held in the air (test command, untested in game; on on a coop save only) |
| `sbo shortcut` | List the [cut Load Shortcut menu's saves](cutmenus/menus.md#cut-load-shortcut-saves-sbo-shortcut) in `sbo-link.log` (test command, untested in game, any save) |
| `sbo shortcut load <map> <1-4>` | Write one of those saves, without its achievement list, as [coop slot 5](cutmenus/menus.md#loading-one-sbo-shortcut-load) for Load Game (test command, untested in game; needs `shortcut_load=on`, typed twice within 10 s, at the title with coop saves on; can unlock Steam achievements) |
| `sbo devmenu [list\|<row>]` | The rows of the game's [developer menu](cutmenus/menus.md#developer-menu-sbo-devmenu-and-sbo-devinfo) that still work: the list, or one row on EVE or the enemies near her (test command, untested in game; a row on a coop save only) |
| `sbo devinfo quest\|player\|off` | The game's [quest debugger or player info panel](cutmenus/menus.md#developer-menu-sbo-devmenu-and-sbo-devinfo), opened or closed (test command, untested in game, any save) |
| `sbo story [dump\|find]` | Write the [story dump](dev/story-dump.md) to `sbo-story-dump.txt` in the mod folder: the story lines of the game's live save object, or with `find` a list of the objects that may hold them; a `sbo-story.txt` file in the mod folder asks the same while a world is loaded (test command, untested in game, any save, read only) |
| `sbo gift [send <item> [count]\|take [n]]` | The [cut mailbox as a gift box](cutmenus/menus.md#cut-mailbox-sbo-gift): what waits in yours, a gift of 1 to 10 consumables to your linked friend, or the gifts that wait put into your inventory (untested in game, coop save on both sides) |
| `sbo race record <name>\|cp\|save [laps]\|cancel` | Record a [Doro race](online/modes/race.md) track (untested in game) |
| `sbo race start <name>\|quit` | Start a Doro race on that track as the host or alone (coop save only), or leave it; refused in a match lobby |
| `sbo race match [status\|pick <name>\|<number>\|random]` | [Doro races in matches](online/modes/race.md#settings-and-commands) (untested in game): alone or `status`, one line with `race_match`, the official tracks, the host's track pick, the tracks the room offers and your last round with its ranking; `pick` sets the pick as the lobby menu's Track row does. Only the host's pick counts. Needs the Steam link |
| `sbo race look on\|off`, `sbo race probe doro`, `sbo race drive [probe\|off\|<name> <value>]` | [Doro race](online/modes/race.md) test and tuning commands: the Doro look with no race, a Doro that plays each of its animations, the drive probe, and the driving values (test commands; `look on`, `probe doro` and `drive probe` on a coop save only) |
| `sbo fight on\|off\|status` | Shared enemies (experimental, on by default, coop save only) |
| `sbo fight probe\|record\|replay`, `sbo fight test hp\|sh\|st <change>`, `sbo fight test kill` | Shared enemies' solo test tools (experimental, coop save only) |
| `sbo fight pilot status\|probe\|on\|off`, `sbo fight pilot test freeze\|cmc\|drive\|replay\|target\|exec` | [Same place](fight/enemies.md#same-place-experimental) (experimental, on by default) and its solo test steps |
| `sbo fight pilot test bstart\|phase\|finish\|summon` | Solo tests of [shared bosses](fight/enemies.md#shared-bosses-experimental) on the boss copy of a replay (experimental) |
| `sbo fight spawn probe` | Solo probe of [same spawns](fight/enemies.md#same-spawns-experimental) (experimental, coop save only) |
| `sbo spectate on\|off\|status\|test` | [Spectate](fight/enemies.md#down-in-a-boss-fight-spectate) after a fall in a shared boss fight (on by default, untested in game): `on` and `off` until the Options row changes or the mod reloads, whatever `spectate` says; `status` prints the native part's state, its press filter and the camera; `test` is the solo probe at the death screen (coop save only, no session, with `sbo loopback 0 0 0` running so that your life state is read): the death screen held hidden, a camera over your EVE, then the in-place respawn and one result line in `UE4SS.log` |
| `sbo pvp on\|off\|status` | The [PvP test](online/lobby.md#the-pvp-test) with your linked friend, who types it too: a stand-in at their ghost takes your hits for their game, down to 1 HP (test command, untested in game; needs `pvp_spike=on` and `shared_enemies=off`, coop save only) |
| `sbo lobby enter\|leave\|status` | The [SBO lobby](online/lobby.md) by hand: `enter` saves the coop game and takes you to the lobby, as the recruiter's Join does; `leave` brings you back to where you stood; `status` prints one line (test command, untested in game; needs `sbo_lobby=on`, coop save only) |
| `sbo lobby hop\|back\|view [set]\|seq <alias>\|parts` | The SBO lobby's test commands: `hop` goes from the lobby to the NK_Boss_Scarlet arena when no match lobby is open, and `back` returns to the lobby from there; `view` prints the camera's location, rotation and FOV, and `view set` uses that view for the lobby menu's camera until the mod reloads; `seq` plays one of Xion's light sequences, `Xion_10_E_Seq_011`, `_013`, `_012` or `_019`, in the lobby; `seq done` and the native `called` line only say that Stellar Blade was asked, because the game first checks the row's condition against EVE's save and plays nothing, with no log line, when it fails or when that sequence already plays (`_011` plays only before Xion's phase 2, `_019` only once `Quest_Epic_11` is done); `parts` makes each Stellar Blade widget part of the lobby screens once and logs the result (test command, untested in game; needs `sbo_lobby=on`, coop save only) |
| `sbo quests on\|off\|status` | [Shared quests](players/playing-with-a-friend.md#shared-quests-experimental) (experimental, on by default, coop save only) |
| `sbo quests probe\|record\|replay` | Shared quests' solo test tools (experimental, coop save only) |
| `sbo quests force <number>` | As the guest, make the step that quest holds for your own kill, or for a place the game's tables cannot give, where you stand; type it twice within 10 s |
| `sbo world on\|off\|status` | The [shared world](world/objects.md) (experimental, on by default): `on` and `off` until the mod reloads, whatever `shared_world` says; `status` prints the `world=` line |
| `sbo daynight [on\|off\|status\|hour <h>]` | The [day and night cycle](world/daynight-internals.md) (on by default, untested in game; a test tool, never written to `sbo-settings.txt`): alone or `status`, one line with the request and its reason, the map's row, the native part's hour and sun and the real minutes until the next night; `off` gives Stellar Blade's own light and `on` the clock again, until another word or a Lua reload; `hour <h>` pins the hour, 0 to under 24 with decimals (`13.5` is 13:30), until `on`, `off` or a Lua reload, refused while `daynight=off` in solo; `off` refused outside solo; any save |
| `sbo weather [status\|forecast\|set <kind> [hours]\|clear\|aurora]` | The [weather](world/weather.md) (on by default, untested in game): alone or `status`, the weather here as the native part prints it; `forecast`, every region's spells in the next 120 real minutes in local time; `set <kind> [hours]` (a test tool: `clear`, `rain`, `storm`, `snow`, `sand`, `toxic` or `wind`, for 1 to 24 game hours, 4 by default) puts a test spell on this map's region; `clear` takes the test spells away; `aurora` shows a test aurora in a dark sky until the same word or `clear`. `set`, `clear` and `aurora` work in solo only. Never written to `sbo-settings.txt`; any save |
| `sbo notices [status]` | One line on the [SBO staff's announcements and your notices](online/notices.md): how many announcements are live, how many showed, how many notices the SBO server answered, how many are new, whether you are signed in to SBO |
| `sbo teamshop` | The [team shop](world/teamshop.md): the game's own shop screen with the outfits the SBO team sells for gold (untested in game, coop save only) |
| `sbo scenes on\|off\|status` | [Story together](story/together.md) (experimental, on by default): `on` and `off` until the mod reloads, whatever `shared_story` says; `status` prints the `story=` line |
| `sbo freeze <seconds>` / `sbo freeze off` | Hold the [synced photo mode](players/playing-with-a-friend.md#synced-photo-mode)'s pause alone, 1 to 3600 s |
| `sbo revive test` | Solo test of the [revive](players/playing-with-a-friend.md#revive-by-your-friend-experimental): at the death screen, call the game's in-place respawn on your EVE once (coop save only, no session, with `sbo loopback 0 0 0` running so that your life state is read) |
| `sbo guide` | Open the [guide](players/interface.md#guide) on its first page, on the title screen or in the world |
| `sbo keys reset [<name>\|all]` | Put one key back to its default (`menu`, `host`, `status`, `leave`, `follow`, `race` or `bike`), or every key with `all` or no name, as the [Settings tab's Controls rows](players/interface.md#settings-tab) do. A key whose default another action holds stays as it is |
| `sbo ui reset` | Close the SBO menu and the chat box. The game gets its keys back at once |
| `sbo ui off` | Remove the SBO menu, the chat box, the feed, the partner HUD, Night Operation's card and result panel, the guide and the coop saves' question until the mod reloads |
| `sbo saves probe` | Log what the mod reads of the save file name and the plan of the next copy pass; writes nothing |
| `sbo saves convert` / `sbo saves coop` | At the title: make the [coop copies](players/playing-with-a-friend.md#coop-saves); `coop` then switches the game to them |
| `sbo saves main` | At the title: switch back to your own saves, while no coop save has been loaded since the game started |
| `sbo saves refresh <0-4>` | At the title, while the game uses your own saves: replace that slot's coop copy, even one played in coop, with a new copy of your save. Type it twice within 10 s; the old copy goes to `SBOBackups` first |
| `sbo saves export <0-4> <0-4>` | At the title, while the game uses your own saves or the coop copies: write that coop copy over that save of yours, to play it without the mod (untested in game). Type it twice within 10 s; your save goes to `SBOBackups` first, and a coop copy that holds the mod's items, stands in Matrix XIII or is a shortcut save is refused ([players/saves.md](players/saves.md#coop-saves)) |
| `sbo saves online <map> <1-4>` / `sbo saves online off` | A test of the Online save for the team (untested in game): at the title, with `shortcut_load=on`, write a sample as `sbo-online.txt`, build `StellarBladeOnln00.sav` from that shortcut save with it, switch the game to the Online save and hold the game's newest-save pick on it until the game restarts. Type it twice within 10 s. Leaving the Online save needs a game restart. `off` drops a write not done yet ([players/saves.md](players/saves.md#online-save)) |
| `sbo off` | Stop everything until the game restarts |

### Session commands

- `sbo host` works like the menu's Host a session row: it opens the Create a session screen, whose Start hosts. The
  screen opens in a world while you are in no lobby. Anywhere else `sbo host` asks the native part at once: while you
  host, it says `Invite a friend from the Online tab.`, or says `Nobody can join a private session.` in a
  Private session. A guest's host request is refused. With a word (`sbo host closed`) it hosts at once with that word
  in place of `who_can_join`; any other word is refused. While you host, a word (the one typed, else `who_can_join`)
  other than your session's is refused with the notice `You already host a session: leave it first to host with
  another Who can join.` Leave with `sbo
  leave`, then host again. Under `public` and `invitation`, `friends_ask=on` makes your Steam friends wait for your answer too. The request ends with `max_players`, the players the lobby holds (2 to 4),
  for example `host public ask 4`.
- `sbo list public` and `sbo list friends` start a search, one at a time and 5 s apart at least. The search is
  refused in a lobby and while a match search runs, with the reason in the log and the feed. The rows come a few
  seconds later. `sbo list` then prints them on one line, best ping first:
  `list public done, 2 rows: 1. <host> 1/4 45 ms b07 WLB10_Camp_01 rules ebwsqr200 (Steam friend) | 2. ...`. A `-`
  stands for a ping or a region the row lacks. The rules word has a letter for each session rule on (e shared
  enemies, b bosses, w shared world, s story together, q shared quests, r revive), then the
  boss HP scale in percent. `sbo join 1` joins the first row: a player who is not the host's Steam friend then waits
  for the host's answer, as does any player when the host has `friends_ask=on`.
- `sbo join` and `sbo join <lobby id>` do not wait for a save to load, unlike an accepted invite. Without an id it
  joins the first friend found in a Stellar Blade lobby; the log says `no friend is in a Stellar Blade lobby` when
  there is none. A lobby id is digits only, and any other text is taken for a join code.
- `sbo leave` works like F8.
- `sbo report` writes `sbo-report.txt` in the mod folder: versions, the save folder, DLLs loaded from other mods, the
  status, a summary of save folder changes and the last 100 events. Its SteamIDs and join codes are masked, as in the
  logs (see [Which logs to send](players/troubleshooting.md#which-logs-to-send)).
- `sbo allow`, `sbo deny`, `sbo remove`, `sbo block`, `sbo mute` and `sbo unmute` take a full SteamID, or the 4
  digits the logs show after `***` for one. With the 4 digits they act on the one player in your lobby whose SteamID
  ends in them. When two players do, use the full SteamID from `sbo-status.txt` in the mod folder, which keeps it
  whole. `sbo unblock` takes the 4 digits only for a player blocked in this game run: `sbo-status.txt` lists each
  one whole on a `block=<SteamID> <name>` line. For a player blocked in an earlier game run it needs the full SteamID,
  which the player can give you ([Block list](players/playing-with-a-friend.md#block-list) says where they find it).

### Ghost commands

- `sbo puppet` turns the ghost on or off by hand. The ghost turns on automatically when a session starts (the link
  going from none to host or guest). If you turn it off with `sbo puppet`, it stays off until the next session.
  Turning it on draws nothing at first: it publishes your EVE's capture, and a ghost is drawn once a table comes back
  from a linked friend, the loopback or a replay.
- `sbo basesuit` draws the body and hair on the base suit whatever the table names, and rebuilds the ghost. Run it
  again to go back to each part's own mesh.
- `sbo look` with no arguments prints the same `look:` line that each load logs, for example
  `look: cloth=on dyes=off effects=off drone=on sounds=on faces=on`.
  `sbo look <cloth|dyes|effects|drone|sounds|faces> <on|off>` changes one look until the mod reloads (game start or
  Ctrl+R) and rebuilds the ghost. It does not change `sbo-settings.txt`. See [Looks](online/partner.md#looks).
- `sbo cns` prints one line: `CNS part on` (or `off (<error>)`), then the mod assets set aside after a crash, each with
  its outfit, or `none`. `sbo cns reset` clears both and builds the ghost again. See [When a mod asset
  fails](online/partner.md#when-a-mod-asset-fails).

### `sbo where`

`sbo where` prints one line to compare between the two PCs, with or without a link or a ghost:

```
where map=<map> eve=<x,y,z> yaw=<yaw> mesh=<x,y,z> camp=<id>:<class>@<x,y,z> camp_m=<m>
spawn=<id>:SBSpawnPoint@<x,y,z> spawn_m=<m> origin=<x,y,z> composition=<flag> rebasing=<flag> ghost=<...>
```

- Positions are in centimetres, distances in metres.
- `eve=` is your EVE actor's location. `mesh=` and `yaw=` belong to her main mesh, which is what your friend's ghost of
  you is placed from.
- `camp=` is the nearest object of the four camp classes `Env_VendingMachine_C`, `Env_VendingMachine_Simple_C`,
  `Env_Camp_TeleportMachine_C` and `Env_Camp_TeleportMachine_Tetrapod_C` (vending machines and phone booths): its data
  id (`EnvActorName`), class, position and distance, or `none`. Camps are placed in the levels, so the same id should
  give the same position on both PCs. The search walks every object, so it runs only for this command.
- `spawn=` is the nearest `SBSpawnPoint` (its `SpawnPointName`), found the same way. A map can stream every camp out
  (Spire IV does) while its spawn points stay loaded, so this field gives a reference point anywhere on such a map.
- `origin=` is the world origin (`GetWorldOriginLocation`). `composition=` and `rebasing=` are the world settings'
  world composition and origin rebasing flags.
- `ghost=` is `<source>@<x,y,z> ghost_yaw=<yaw> ghost_m=<m> ghost_age=<s>`: where the main mesh of the ghost's EVE
  last was (before the loopback's 2 m offset), its yaw, its distance from your mesh and the seconds since that pose.
  The source is `peer`, `loopback` or `replay`. Otherwise `ghost=` reads `waiting` (a table for your map, no pose
  placed yet), `elsewhere:<her map>` or `none`.
- If the camp or spawn point search, the world origin or the world settings fail, that field reads `?(<why>)` and the
  rest of the line still prints. The map, EVE's position and her mesh are read without a guard: if one of them fails,
  the command prints `STOP:` with the error instead of the line.

### `sbo mark`

`sbo mark` and `sbo mark <text>` put one numbered line in your `sbo-link.log` and `UE4SS.log`, and in your friend's.
Type it before each step of a test you play together, so that the steps line up in the four logs you send.

- Your game numbers your marks from 1. The count goes on after Ctrl+R and starts again at 1 when the game restarts.
  Your friend's game numbers their own marks.
- The text is cleaned like a chat line and cut to 100 bytes. Unlike a chat line, it goes into both players' logs,
  `sbo status` and `sbo report`, so type only what you would put in a bug report. A mark with no text ends at its
  number (`mark 3`, `mark=3 ours`).
- With `sbo mark boss start` as your third mark, your `sbo-link.log` gets `mark 3: boss start` and your `UE4SS.log`
  gets `[SBO] OK: asked the native part: mark boss start`, then `[SBO] link: mark=3 ours: boss start`.
  Once you are linked, your friend's `sbo-link.log` gets `mark 3 from <your Steam name>: boss start`, and their
  `UE4SS.log` gets `[SBO] link: mark=3 from <your Steam name>: boss start`.
- The `mark=` line of `sbo status` keeps the last mark, yours or your friend's, until the game exits. `UE4SS.log`
  copies that line when it changes, so two marks less than a quarter of a second apart can show there as one line.
  `sbo-link.log` has every mark.
- Without a linked friend, the mark goes to your own logs only. A mark Steam does not send logs
  `mark <n> not sent to <name>`. Your friend's game takes at most 10 chat lines and marks a second from you and drops
  the rest, with one line a minute in their `sbo-link.log`: `dropped marks from <name>: over the rate limit`.
- It needs the native part (`sbo mark needs the Steam link` without it), and `sbo off` refuses it.

### Solo testing: loopback, record, replay

These three commands run the ghost pipeline on one PC. They need the native tick and the ghost on (`sbo puppet`).

- `sbo loopback <delay ms> <jitter ms> <loss %>` (0 to 1000, 0 to 500, 0 to 100) sends your own EVE through an
  in-process network: that one-way delay, plus or minus the jitter, with each 1200-byte segment of a pose lost at that
  rate. The table is never lost. The ghost is yours, so it walks 2 m to your right. It keeps that side while it shows,
  so it does not circle you when you turn. `sbo loopback 0 0 0` shows it with no delay. New settings drop what is in
  flight and send the table again. `sbo loopback off` removes the ghost.
- `sbo record` records what is sent (the table and your poses), with or without the loopback or a linked friend, for
  up to 120 s or 25 MiB, or until `sbo record off`. The recording is kept in memory. When it stops, it is written to
  `sbo-record.bin` in the mod folder if it holds a pose. The name is fixed, so a new recording replaces the last one.
  Rename the file by hand to keep it.
- `sbo replay` checks the whole of `sbo-record.bin` before anything plays and refuses a file that fails, with the
  reason (`protocol` for a file made under another protocol, which includes every file made before protocol 37). It
  then plays the file in a loop as the remote side, each pose re-stamped as if sent now, until `sbo replay off`, which
  removes the ghost. The generation, map and positions stay as recorded: the ghost wears the recorded outfit and walks
  where you walked, with no offset, and the map gate applies.
- During `sbo loopback` with no friend linked, a chat line you send comes back as your friend's, and your own HP,
  shield and gauges stand in for theirs on the partner card (`mate=` in `sbo status`).
- The loopback and the replay never run together. Either one replaces a linked friend until it is off: nothing is sent
  to the friend meanwhile, what they send is ignored, and their ghost is removed. When it stops, you are linked again:
  your table goes to them at once, and theirs comes back within 5 s: their game sends it again when your poses reach
  them after the gap. A recording can run at the same time as either one.

See [dev/architecture.md](dev/architecture.md#loopback-record-and-replay) for the parts of the pipeline each one tests.

### Ghost bench: `sbo bench`

`sbo bench` measures what ghosts cost on your PC, with no session (a developer command, untested in game). Its ghosts
are local: nothing is sent, so no other PC sees them. It needs the native tick and the ghost on (`sbo puppet`). With
the ghost off it answers `turn the ghost on first: sbo puppet`. How it works is in
[online/partner-internals.md](online/partner-internals.md#ghost-bench).

- `sbo bench ghosts <n> [full|mid|far] [ring <m>] [nocloth] [noshadow] [add]` puts n ghosts (0 to 64) on a circle of
  m metres around your EVE (1 to 300, 5 by default). They replay her own pose. The first 4 s after the bench starts are
  recorded, then played in a loop, so what she does in those 4 s repeats.
- `full` (the default) is a friend's ghost without faces, world effects, sounds or drone. `mid` draws LOD 1 with
  no shadow, no cloth and no name tag, written every 2nd frame. `far` draws the base suit's body and hair at their
  lowest LOD with no shadow, no cloth, no dyes and no name tag, written every 4th frame. `nocloth` and `noshadow` take
  cloth or shadows off any tier.
- Without `add`, the new ghosts replace the bench ghosts already there. With it, they join them, up to 64 in all.
  `sbo bench ghosts 0` gives the lines with no ghost, for a baseline.
- The console passes six words after `sbo bench`. A seventh word is dropped without a refusal:
  `sbo bench ghosts 16 mid ring 40 nocloth add` loses `add` and replaces the set.
- From the next second on, `UE4SS.log` gets one line a second, on one line:
  `[SBO] Bench: 16 ghosts (16 mid at 40 m), 16 of 16 taken, 16 drawn, 9 rendered; frame mean 16.7 ms, worst
  24.1 ms (60 frames); native tick mean 0.41 ms, max 1.20 ms; Lua ghosts 0.250 ms a frame; 480 written, 0 refused`.
  Every 10 s it ends with `; working set <MB> MB, private <MB> MB`. Each field is explained in
  [The line a second](online/partner-internals.md#the-line-a-second).
- `sbo bench off` removes the bench ghosts and stops the lines. `sbo bench` alone answers `Bench off.` or
  `Bench on: <n> ghosts (<groups>), <d> drawn (sbo bench off ends it).`
- `sbo off` ends the bench. A map change builds each bench ghost again on the new map, as for any ghost. Ctrl+R ends it:
  the next load removes the bench ghosts left in the world, with `Bench: <n> ghosts of an earlier Lua load removed.`
- While the bench runs, `stray_parts=` in `sbo status` counts the bench ghosts' parts.

### Commands that need a coop save

`sbo no` (the probe) and `sbo recruiter` (the cut recruiter) are research previews of the cut Night Operation mode,
not a playable mode. They run only on a [coop save](players/playing-with-a-friend.md#coop-saves) and need preparation first: read
[online/modes/nightop-previews.md](online/modes/nightop-previews.md) before you use them. The recruiter also appears by himself
at each Xion load, on any save. Otherwise they stop with:

```
STOP: sbo no runs only on a coop save (INSTALL.md: Coop saves); now <the slot line>
```

(`now no slot status` without the native part.)

`sbo nightop`, Night Operation's run and its shop, and `sbo challenge`, the challenges, run only on a coop save too,
with the same `STOP:` line under their own names, except `sbo nightop stop` and `sbo challenge stop`, which work on
any save. See [online/modes/nightop.md](online/modes/nightop.md#the-solo-run-sbo-nightop) and
[Challenges](online/modes/challenges.md).

- With no Steam session, `sbo nightop start` starts a solo run. A level may follow `start`: `easy`, `normal` (the
  same as none), `hard` or `nightmare`. It sets the number of monsters in each wave (15 to 40 in all), the time limit
  (9:00 to 7:00) and the shop points (50 % to 200 %). See [Levels](online/modes/nightop.md#levels).
- In a session, only the host starts a run, at his level, and it is for both players. The guest's game checks her
  side and joins without a question, or the host gets a notice with the reason she cannot. On the guest's game the
  command answers `STOP: the host starts a coop run`. See [online/modes/nightop.md](online/modes/nightop.md#the-coop-run).
- In a coop run, a dead EVE whose player has `revive=on` is down for 30 s. Her partner revives her by holding the
  interact key (F, or the pad's right trigger) for 3 s next to her, or she types `sbo nightop revive` (3 times a run
  at easy, 2 at normal, 1 at hard, none at nightmare). See [Down and revive](online/modes/nightop.md#down-and-revive).
- `sbo nightop shop` opens the game's own shop screen with the seven items, your points as Beta Seeds while it is
  open (see [online/modes/nightop-shop.md](online/modes/nightop-shop.md#status-lines)). `sbo nightop buy` lists the
  points your runs gave and the seven items, and `sbo nightop buy <n> [count]` buys 1 to 10 of item n into the coop
  save. Items 5 and 6, the cut Burst and Beta Stimpacks, need table rows the native part adds with the Lion's (see
  [Cut boss](fight/bosses.md#cut-boss-sbo-lion)), and item 7, the cut [Shock
  Bolt](online/modes/nightop-shop.md#cut-ammo-shock-bolt) ammo, rows of its own: a buy of one asks for them first, and
  the screen asks for both. Your points are in `sbo-night-<steamid>-<index>.txt` in the mod folder, one file per Steam
  ID and coop slot. See [online/modes/nightop-shop.md](online/modes/nightop-shop.md).
- `sbo challenge range` (or `sbo challenge 5`) starts the Shooting Range: three rounds of 3, 4 and 5 of the game's
  target dummies, all around EVE, in 2:00. It is made for the drone's ranged mode, which needs the gun the story
  unlocks; the sword reaches the dummies too. Alone it needs no Steam session; in a session the host starts it for
  both players, as a coop Night Operation run. Its score also shows on the cut test widget `WB_ShootingTrainingTest`.
  See [online/modes/challenges.md](online/modes/challenges.md#shooting-range).
- On a coop save, Roxanne in Xion offers Night Operation (Easy, Normal, Hard) and its supplies in her dialogue. See
  [online/modes/nightop-shop.md](online/modes/nightop-shop.md#night-operation-at-roxannes).

The ghost, the link and every other command except `sbo fight` (see [Shared
enemies](fight/enemies.md#shared-enemies-experimental)), `sbo spectate test`, `sbo race start`, `sbo race look on`,
`sbo race probe doro` and `sbo race drive probe` (see [Doro races](online/modes/race.md)), `sbo leviathan show`,
`sbo leviathan cam` when it turns the camera on (and the same two in the six other [viewer
commands](fight/bosses.md#cut-enemy-preview-sbo-leviathan-sbo-gardener-and-sbo-tendril)), `sbo lion`, `sbo lion intro`,
`sbo lion control`, `sbo gardener fight` with no word, `intro`, `half` or `skulling`, `sbo tendril fight` with no word,
`sbo chainspin`, `sbo revive test`, `sbo mxiii`, `sbo lily signal` (not `status`), `sbo lily talk`, `sbo lift place`,
`sbo lift remove`, `sbo lift ride`, a scene of `sbo scene`, `sbo fly on`, `sbo slowmo on`, `sbo glide on`, a row of
`sbo devmenu` and `sbo gift` (see [cutmenus/menus.md](cutmenus/menus.md#cut-mailbox-sbo-gift)) run on any save.
`sbo fight pilot` runs on any save too, since same place only moves enemies while shared enemies run.

### `sbo off`

`sbo off` stops the following until the game restarts, even across a Lua reload:

- the ghost, EVE's capture, the loopback, a recording (which is written), a replay and the
  [ghost bench](#ghost-bench-sbo-bench) (its ghosts removed);
- engine reads and the Steam link;
- the screen notices, the SBO menu, the chat box, the feed and the partner HUD (the game gets its keys back) and the
  chat history (cleared);
- a [score attack](online/modes/scoreattack.md#what-stops-a-round) round (your run ends as aborted and your game
  sends nothing more; the other players count you as a player who left) and a death screen its respawn hid (shown
  again);
- a [fishing tournament](online/modes/fishing.md#what-stops-a-tournament) (your game sends nothing more and stops
  its book reads; the host counts you as a player who left);
- a [photo hunt](online/modes/photohunt.md#what-stops-a-photo-hunt) (your game sends nothing more and its photo
  checks stop; the host counts you as a player who left);
- a Night Operation run or a challenge (it ends as aborted, and so does the partner's coop run; your shop points stay
  as they are), the Night Operation poller, the Night Operation shop screen (closed, its seeds back in your wallet) and
  Roxanne's Night Operation choices (her own two back, and a run booked at her dropped);
- the recruiter (despawned in Xion if he was brought there, and not brought back again);
- the SBO lobby's table rows (back to the game's values);
- the shared quests;
- the shared world (its hooks are taken out of the game's slots);
- story together (its hooks are taken out of the game's slots; a scene of hers still paused is given back);
- the photo pause (released; the native tick keeps running for this alone);
- [spectate](fight/enemies.md#down-in-a-boss-fight-spectate) (the death screen it hid is shown again with the game's
  own value, its press filter goes out of the death screen's slot and the view comes back to your EVE);
- a Doro race (left as a DNF, or cancelled before GO, with EVE's movement values put back), the drive probe, a race
  track being recorded (dropped, nothing written) and the Doro look (EVE drawn again);
- a Doro race (left as a DNF, or cancelled before GO, with EVE's movement values put back by the native part), the
  drive probe, a race track being recorded (dropped, nothing written), the Doro look (EVE drawn again) and a
  [Doro race round](online/modes/race.md#what-stops-a-round) of a match (the other players count you as a player who
  left);
- the cut model display and its free camera (`sbo leviathan` and the other viewer commands; the view goes back as it
  was);
- what `sbo lion` is doing (a wait for its rows, its search, its entrance copy, its log lines; a living Lion stays),
  and the same for `sbo gardener fight` and `sbo tendril fight` (a living Gardener or Tendril stays);
- the `sbo wear` look (your EVE's own hair and suit come back) and a `sbo lines` scene;
- the game's developer flight and slow motion (`sbo fly` and `sbo slowmo`: the game's values come back), the cut glide
  (`sbo glide`: EVE's glide flag is cleared) and a `sbo emote` clip (it blends out);
- the [bike](vehicles/bike.md) (EVE gets off: the game's actions, her movement values and her mesh come back; the native part
  frees the bike's loaded files);
- the day and night cycle (Stellar Blade's own light, sky domes and SkyCreator time come back);
- the game's developer panels (`sbo devinfo`: closed);
- a `sbo shortcut` list under way and the gift toast (taken off the screen).

When a `sbo devmenu` row ran, `sbo off` runs its `clear` and `lockswitch` rows once more, but that `clear` reaches
only the enemies near EVE at that moment, and both are skipped while a respawn or a warp is under way (see
[Developer menu](cutmenus/menus.md#developer-menu-sbo-devmenu-and-sbo-devinfo)). A `sbo gift send` caught after
the items left your inventory and before the gift reached your mailbox file stops there. Those items go into the
mailbox file. They come back the next time the game starts on that coop save. There are two limits. A `sbo off`
while the game is paused, then a quit before it plays again, can give them back twice. A Lua reload (Ctrl+R) in that
wait loses them. [cutmenus/menus.md](cutmenus/menus.md#cut-mailbox-sbo-gift) lists the cases that can lose or double
a gift. Gift lines from your friend that arrive after `sbo off` are dropped without an answer. Afterwards only
`sbo status` and `sbo report` answer. Every other command answers `STOP: sbo off is active until the game restarts`, and
so do the menu, host, leave and bike keys. The race key does nothing.

## Status lines

### The status key (F6)

F6 gives one line, in the log (`OK: ...`) and on screen as a notice:

- `Coop: not in a session.`
- `Coop: hosting, no friend yet.`
- `Coop: <name> is connecting.`
- `Coop: hosting <name>.` or `Coop: in <name>'s game.` (`Paused by <name>.` while their photo mode pauses your game;
  a lost friend adds `Connection lost.`). In a session of more than 2 players, `<name>` is the host on a guest and the
  pair on the host (else the first guest linked), then ` +<n>` for the other members linked. `Paused by <name>.` names
  the host alone: only the host's photo mode pauses a guest past 2 players.
- `Coop: invite held until your save has loaded.`
- `Coop: rejoining your friend's game (try <n>/3).`
- `Coop: waiting for Steam.`
- `Coop: the Steam link stopped; sbo status says why.`

### `sbo status`

`sbo status` prints the full state on one log line, its parts separated by ` | `. In that line each SteamID shows as
`***` and its last 4 digits, the join code and the lobby id as the code's first 3 characters and `****`, as in every
line the mod writes to its logs. `sbo-status.txt` in the mod folder holds the same state with them whole.

- Steam: `mod=<version> proto=30 steam=<waiting|ready>`, then the Steam ID, app id, game build, overlay, relay
  availability and callback counts, your Steam name on a `me=` line, then `blocked=<n>`: the players on your
  [block list](players/playing-with-a-friend.md#block-list). A `block=<SteamID> <name>` line follows for each player you
  blocked in this game run.
- Link: `link=<none|host|guest> lobby=<id>`, with `pending=1` while a lobby call runs, `held=<lobby>` for an invite held
  and `rejoin=<n>/3` while rejoining. In a lobby, `who=<friends|public|invitation|closed>` follows: the type it was
  made with. A match lobby is `public` or, joined with its code, `invitation`. In a Public or Friends only Coop session,
  `group=<number>` ends the line: the random number your Steam friends see as your group
  ([Presence](online/presence.md)). While you host, a
  `code=<join code|none> refused=<n>` line follows: the join code (`none` outside an Invitation session) and the number
  of players refused for the rest of this lobby, blocked players who came in included; then a `pending=<SteamID>
  <name>` line for each player who waits for your answer (not your Steam friend, or any player with `friends_ask=on`),
  in the order the native part asks about them. As a joiner who waits for the host's answer, a `wait=<seconds left>
  <host's name>` line. While a session list lasts, a `list=` line and a
  `session=` line per row ([The session list](online/steam-link-internals.md#the-session-list)). In a Coop session,
  `host=<host's SteamID> pair=<pair's SteamID or 0, yours when you are the pair> max=<max_players, 0 before a guest
  heard it>` and `players=<the players in the session as the host counts them, you and the host included, 0 before a
  guest heard it>` ([Sessions of more than 2 players](online/steam-link-internals.md#sessions-of-more-than-2-players)).
  Then a `peer=...` line per lobby member (handshake, lost flag, RTT), a `friend=<linked 0|1> <lost 0|1> <name>` line,
  after a [sbo mark](#sbo-mark) a `mark=<n> ours: <text>` or `mark=<n> from <name>: <text>` line (no `: <text>` for a
  mark with no text), a `mate=<13 numbers>` line with your friend's HP, shield, Beta, Burst and Tachy for the partner
  card, then her zone type (while their last reading is under 3 s old; your own during `sbo loopback`), a
  `vit=<SteamID> <13 numbers>` line for each member linked whose last reading is under 3 s old (neither line in a match
  lobby), a `life=<state> <hp>` line
  with your own EVE's life state (1 or 6 alive, 3 to 5 dying or dead) and HP for the revive, a `night=<line>` line with
  your friend's last Night Operation line while a session holds, and the last 8 notices as `notice=<n> <text>`. While
  you host, `camps?=<n>` is your game's number for the oldest request for the camps nearest you still waiting for an
  answer, else for the last one (your answer to that number goes to that guest alone, with her own id); as the guest,
  `camps=<id> <answer>` is the host's last answer ([Following the
  host](players/playing-with-a-friend.md#following-the-host)).
  While linked, `spot?=<n>` is your game's number for the oldest request for your last ground point still waiting for
  an answer, else for the last one taken. `spot=<id> <answer>` is the answer to your own last request
  ([The spot lines](online/steam-link-internals.md#the-spot-lines)).
- Pose path: `engine=on` (then `loopback=on <delay> <jitter> <loss>` or `loopback=waiting` until EVE's capture comes,
  `record=on`, `replay=on`, `remote=<generation> <count> <loopback|replay|peer>`, then in a match lobby or an online
  session of more than 2 players `remote<k>=<generation> <count>` for each other member's ghost slot k from 1 to 6), or
  `engine=off reason=<why>`; then `warp=<idle|busy> me=<n>` (a respawn or a warp under way, and your EVE's id, for the
  revive) with `zonetype=<0-6> area=<zone|none> rest=<n>:<zone>:<type> starts=<n>` (your zone's type, 2 to 6 a
  [solo area](players/playing-with-a-friend.md#solo-areas); the zone a rest resets, `none` while the world and the
  game's logic name different zones; your own zone resets with the zone and type of the last one; every start of
  one, see [Rests between members](online/group-internals.md#rests-between-members)),
  `travel=<state> travel_calls=<n>` (the last travel's state: `idle`, `pending`, `warping`, `arrived` or
  `refused:<why>`, and the travel requests handled so far), `anim=<state> anim_id=<n>` (the last `sbo emote` clip or
  bike pose the native part took and what became of it: `idle`, `playing`, `ended`, `ended:weight`, `stopped`,
  `refused:<why>` or `fault`, see [Emotes](eve/eve.md#emotes-sbo-emote)), `bike=<off|loading|ready|failed:<why>|fault>
  bike_gate=<on|off|refused:<why>>` and `bike_life=<n>` (the
  [bike](vehicles/bike-internals.md#status-words-and-the-latch)'s preload, the game's actions while EVE rides, her life
  state), `gun_life=<n>` (EVE's life state for [gun mode](fight/gunmode.md)'s death screen keys), `keep=<asked> <settled> <in>` or `keep=fault` (the counts of the
  [keep](dev/architecture.md#files-shared-by-lua-and-the-native-part)'s paths: asked by Lua, settled, found in
  memory), `theater=<none|sequence|->` or `theater=fault` (SB's theater, read every 100 ms: `none`, the sequence it
  plays, or `-` while its first take loads or its name is not read), `items=<ask> <count>` or `items=<ask> none <why>`
  (the answer to [`sbo
  gift`](cutmenus/menus.md#cut-mailbox-sbo-gift)'s last inventory read, by its number; why is `unpinned`, `noeve`,
  `nomanager`, `nobucket` or `unread`), `spectate=<on|off|faulted> hud=<n|->` (the
  [spectate](fight/enemies.md#down-in-a-boss-fight-spectate) setting or its latch; the death screen's state as last
  read, `-` while your EVE stands), `fish=<ask> <ID>:<count>,...`, `fish=<ask> -` or `fish=<ask> none <why>` (the
  answer to the [fishing tournament](online/modes/fishing.md#the-book-read)'s last read of SB's fishing log book, by
  its number; why is `unpinned`, `noeve`, `nobook` or `unread`), `photohunt=<ask> <shots> <v1>,<v2>,<v3> <l1><l2><l3>`
  or `photohunt=<ask> none <why>` (the answer to the last ask of SB's photo check for the
  [photo hunt](online/modes/photohunt.md#the-photo-check): the selfie photos since the ask, then for each row the last
  photo SB found valid and its answer at the last photo; why is `unpinned`, `off` or `fault`), and `nightop=on` or
  `nightop=rule` while the probe's poller runs.
- Activated camps: `activated=<n>:<camp>,<camp>,...` lists the camps of the game's camp table (simple and full camps,
  phone booths, tetrapods) that the game's own camp list would show for this save, read every 2 s while you play,
  followed by `rested=<camp>`, the camp where EVE respawns (that of her last rest or fast-travel arrival), when the
  mod knows it. `activated=none:<why>` means there is no read now: `flow` or `phase` at the title or during a load,
  `fault` once a fault stopped the read until the game restarts, and another word for a part of the game the mod found
  missing. After a fault, `sbo-link.log` has
  `camps read off: fault 0x... at StellarBladeOnline.dll+0x... reading 0x...; sbo travel probe and sbo mxiii leave refused until the game restarts`, once.
  [`sbo travel probe`](players/playing-with-a-friend.md#following-the-host) and `sbo mxiii leave` take only camps from
  this list.
- Save slot: `slot=<coop|main|none|unknown> index=<n|?> marker=<n|none|bad|?> saves=<coop|main|off|?>` (see
  [players/saves.md](players/saves.md#coop-saves)). `saves=` names the save files the game uses: `main` for your own,
  `coop` for the coop copies (`StellarBladeCoop00.sav` to `04`), `off` when the mod cannot read the file name (another
  game build, or a check failed), and `?` before the first read or once the name moved in the game's memory (no switch
  until the game restarts). `sbo-link.log` logs each change as `save name: saves=<value>`, with the reason for `off`
  and `?`. After `sbo off` it keeps the last value read, since the game keeps that file name until it exits.
- Coop save copies: `convert=<idle|busy <done>/<jobs>|done|error:<why>>`, the last copy pass (`idle` before any).
- Shared enemies: `fight=on mode=<on|probe|record|replay> ...` with its counts, `fight=waiting mode=<mode> why=<what it
  waits for>`, `fight=stopped why=<why>` or `fight=off`, with `her=<state>` while a friend is linked (see [Shared
  enemies](fight/enemies.md#shared-enemies-experimental)). While it runs, the line ends with `boss=<0|1>` (a boss fight on your side),
  `battle=<n>` (enemies in battle within 30 m of your EVE) and `epoch=<zone>/<n>/<resets>` (same spawns' zone and epoch,
  and how often your own zone reset this run). In every state but `fight=off`, spectate's words come right after
  `her=` (in its place while no friend is linked): `spec=<0|1> watch=<member|-> up=<-|boss|phase|scene> upn=<n>
  her_spec=<member|-> mem=<0|1>`, then while it runs `fin=<member|->` and `qte=<member>:<try>|-` (see
  [Shared bosses](fight/enemies.md#shared-bosses-experimental)).
- Same place: `pilot=on piloted=<n>`, `pilot=off why=<why>`, `pilot=stopped` or `pilot=refused why=<why>` (see
  [Same place](fight/enemies.md#same-place-experimental)).
- Shared quests: `quests=off`, `quests=waiting mode=<mode> why=<friend|save|game>`, `quests=on mode=<mode>
  role=<role> partner=<on|off>` (on a host with several guests, then `with=<SteamID>` of the first guest whose side is
  on) or `quests=stopped` (see [Shared quests](players/playing-with-a-friend.md#shared-quests-experimental)), then the last 8
  quest notices as `quest_note=<n> <kind> <number> <name> <zone or ->`, with the guest's SteamID after a host's
  `ahead` note, then the last `sbo quests status` answer as `quests_status=<n> <line>` lines.
- Shared world: `world=off`, `world=waiting why=<friend|match|save|partner>`, `world=on`, then its counters, or
  `world=stopped`, `world=off why=build` or `world=off why=sbo_off` (see [Shared world](world/objects.md#status-line)
  and the counters in [Shared world: how it works](world/objects-internals.md#status-line)).
- Story together: `story=off`, `story=waiting why=<friend|match|save|partner>`, `story=on`, then `scene=` and its
  counters, or `story=stopped`, `story=off why=build` or `story=off why=sbo_off` (see
  [Story together](story/together.md#status-line) and the counters in
  [Story together: how it works](story/together-internals.md#status-line)). Its changes are not logged as `link:` lines:
  its counters move with each position of a shared scene.
- Day and night: `sky=<state> h=<hour> el=<sun's elevation> ...`, the [day and night cycle](world/daynight-internals.md#the-request-and-the-status-line)'s
  state, hour, sun and moon, light factors and env volumes. Its changes are not logged as `link:` lines: its hour moves
  each second.
- Weather: `wx=<state> r=<region> k=<kind> a=<amount> ...` and `wxf=now=<s>;<region>:<kind>:<from>:<to>;...`, the
  [weather](world/weather-internals.md#the-status-lines) here and the coming spells. Their changes are not logged as
  `link:` lines: the amount moves every 250 ms.
- Photo mode: `photo=<0|1|s|c> peer_photo=<0|1|s|c> frozen=<0|1> sync=<both|notice|off>`: yours and your friend's (`s`
  for selfie mode, `c` on the host while a cutscene plays: the [cutscene wait](players/playing-with-a-friend.md#cutscene-wait)), whether your game holds
  the photo pause (`sbo freeze` holds it too), and the `photo_sync` your friend gets (`notice` when your game cannot
  pause).
- Last event: `last=<the last sbo-link.log event>`.
- Ghost: `ghost=on parts=<n> leaders=<n> basesuit=<0|1> left_out=<n> table=<generation> source=<source>
  collide=<on|off|failed>`, `ghost=waiting`, `ghost=hidden map` or `ghost=off`, plus `stray_parts=<n>` if ghost parts
  that are not this load's ghost stand in the world. Once the [solid partner](online/partner.md#solid-partner-experimental)'s capsule
  exists, `collide=` adds `solid=<0|1>` and `changes=`, the times it turned solid and the times each rule let your EVE
  through (`a` hidden or off, `b` overlap, `c` height, `d` movement mode, `e` 2 s of contact, `g` your friend down).

Each changed status line, except the per-peer ones, the `fight=` line, the `mate=`, `vit=` and `life=` lines, the
`night=` line (Night Operation's run logs each one as an `[NR]` line), the `story=` line and the `sky=` line, also goes
to `UE4SS.log` as `[SBO] link: ...`.
Each load logs the save slot as `link: slot=...`.

## Sections that moved

Each section that left this page is listed under its old name, with its new place.

| Section | Now in |
| --- | --- |
| SBO menu | [players/interface.md](players/interface.md#sbo-menu) |
| Coop line | [players/interface.md](players/interface.md#coop-line) |
| Controller | [players/interface.md](players/interface.md#controller) |
| Mouse | [players/interface.md](players/interface.md#mouse) |
| Options | [players/interface.md](players/interface.md#settings-tab) |
| Focus watchdog | [players/interface.md](players/interface.md#focus-watchdog) |
| Session chat | [players/interface.md](players/interface.md#session-chat) |
| Partner HUD | [players/interface.md](players/interface.md#partner-hud) |
| Status strip above the card | [players/interface.md](players/interface.md#status-strip-above-the-card) |
| Playing with a friend | [players/playing-with-a-friend.md](players/playing-with-a-friend.md) |
| Your world and your friend's | [players/playing-with-a-friend.md](players/playing-with-a-friend.md#your-world-and-your-friends) |
| Join codes | [players/playing-with-a-friend.md](players/playing-with-a-friend.md#join-codes) |
| Following the host | [players/playing-with-a-friend.md](players/playing-with-a-friend.md#following-the-host) |
| A player down | [players/playing-with-a-friend.md](players/playing-with-a-friend.md#a-player-down) |
| Revive by your friend (experimental) | [players/playing-with-a-friend.md](players/playing-with-a-friend.md#revive-by-your-friend-experimental) |
| Camp rests in a shared area | [players/playing-with-a-friend.md](players/playing-with-a-friend.md#camp-rests-in-a-shared-area) |
| Known limits | [players/playing-with-a-friend.md](players/playing-with-a-friend.md#known-limits) |
| Guide | [players/interface.md](players/interface.md#guide) |
| Coop saves | [players/playing-with-a-friend.md](players/playing-with-a-friend.md#coop-saves) |
| Synced photo mode | [players/playing-with-a-friend.md](players/playing-with-a-friend.md#synced-photo-mode) |
| Photo mode pause (experimental) | [players/playing-with-a-friend.md](players/playing-with-a-friend.md#photo-mode-pause-experimental) |
| Cutscene wait | [players/playing-with-a-friend.md](players/playing-with-a-friend.md#cutscene-wait) |
| Doro races | [online/modes/race.md](online/modes/race.md) |
| Recording a track | [online/modes/race.md](online/modes/race.md#recording-a-track) |
| Starting a race | [online/modes/race.md](online/modes/race.md#starting-a-race) |
| Slots and countdown | [online/modes/race.md](online/modes/race.md#slots-and-countdown) |
| Driving | [online/modes/race.md](online/modes/race.md#driving) |
| Rules | [online/modes/race.md](online/modes/race.md#rules) |
| Results | [online/modes/race.md](online/modes/race.md#results) |
| The Doro look | [online/modes/race.md](online/modes/race.md#the-doro-look) |
| Limits | [online/modes/race.md](online/modes/race.md#limits) |
| Races in a match | [online/modes/race.md](online/modes/race.md#races-in-a-match) |
| Track files | [online/modes/race.md](online/modes/race.md#track-files) |
| Teleport screen | [players/interface.md](players/interface.md#teleport-screen) |
| Night Operation previews | [this page: Commands that need a coop save](#commands-that-need-a-coop-save) |
| Night Operation's shop screen and Roxanne's choices | [online/modes/nightop-shop.md: Status lines](online/modes/nightop-shop.md#status-lines) |
| Cut enemy preview: `sbo leviathan`, `sbo gardener` and `sbo tendril` | [fight/bosses.md](fight/bosses.md#cut-enemy-preview-sbo-leviathan-sbo-gardener-and-sbo-tendril) |
| Other cut models: `sbo mann`, `sbo nier`, `sbo orcal` and `sbo enya` | [fight/bosses.md](fight/bosses.md#other-cut-models-sbo-mann-sbo-nier-sbo-orcal-and-sbo-enya) |
| Free camera | [fight/bosses.md](fight/bosses.md#free-camera) |
| Cut boss: `sbo lion` | [fight/bosses.md](fight/bosses.md#cut-boss-sbo-lion) |
| Cut enemy: `sbo gardener fight` | [fight/bosses.md](fight/bosses.md#cut-enemy-sbo-gardener-fight) |
| Cut enemy: `sbo tendril fight` | [fight/bosses.md](fight/bosses.md#cut-enemy-sbo-tendril-fight) |
| Cut Tachy skill: `sbo chainspin` | [eve/eve.md](eve/eve.md#cut-tachy-skill-sbo-chainspin) |
| Cut ammo: Shock Bolt | [online/modes/nightop-shop.md](online/modes/nightop-shop.md#cut-ammo-shock-bolt) |
| Cut area: `sbo mxiii` (experimental) | [world/matrix13.md](world/matrix13.md) |
| SBO Xion: `sbo xion` (experimental) | [world/maps/sboxion.md](world/maps/sboxion.md) |
| Lily's signal (experimental) | [lily-signal.md: Status lines](world/lily-signal.md#status-lines) |
| Cut hairs and suits: `sbo wear` | [eve/eve.md](eve/eve.md#cut-hairs-and-suits-sbo-wear) |
| Cut scenes: `sbo scene` | [story/scenes.md](story/scenes.md#cut-scenes-sbo-scene) |
| Cut scene lines: `sbo lines` | [story/scenes.md](story/scenes.md#cut-scene-lines-sbo-lines) |
| Emotes: `sbo emote` | [eve/eve.md](eve/eve.md#emotes-sbo-emote) |
| Debug flight and slow motion: `sbo fly` and `sbo slowmo` | [eve/eve.md](eve/eve.md#debug-flight-and-slow-motion-sbo-fly-and-sbo-slowmo) |
| Cut glide: `sbo glide` | [eve/eve.md](eve/eve.md#cut-glide-sbo-glide) |
| Cut Load Shortcut saves: `sbo shortcut` | [cutmenus/menus.md](cutmenus/menus.md#cut-load-shortcut-saves-sbo-shortcut) |
| Loading one: `sbo shortcut load` | [cutmenus/menus.md](cutmenus/menus.md#loading-one-sbo-shortcut-load) |
| Developer menu: `sbo devmenu` and `sbo devinfo` | [cutmenus/menus.md](cutmenus/menus.md#developer-menu-sbo-devmenu-and-sbo-devinfo) |
| Cut mailbox: `sbo gift` | [cutmenus/menus.md](cutmenus/menus.md#cut-mailbox-sbo-gift) |
| Shared enemies (experimental) | [fight/enemies.md](fight/enemies.md#shared-enemies-experimental) |
| Same place (experimental) | [fight/enemies.md](fight/enemies.md#same-place-experimental) |
| Same spawns (experimental) | [fight/enemies.md](fight/enemies.md#same-spawns-experimental) |
| Spawn filter (experimental) | [fight/enemies.md](fight/enemies.md#spawn-filter-experimental) |
| Extra enemies (experimental) | [fight/enemies.md](fight/enemies.md#extra-enemies-experimental) |
| Shared bosses (experimental) | [fight/enemies.md](fight/enemies.md#shared-bosses-experimental) |
| Shared quests (experimental) | [players/playing-with-a-friend.md](players/playing-with-a-friend.md#shared-quests-experimental) |
| sbo-settings.txt | [players/settings.md](players/settings.md#sbo-settingstxt) |
| Looks | [online/partner.md](online/partner.md#looks) |
| Mods and CNS outfits | [online/partner.md](online/partner.md#mods-and-cns-outfits) |
| Mods you both have | [online/partner.md](online/partner.md#mods-you-both-have) |
| When a mod asset fails | [online/partner.md](online/partner.md#when-a-mod-asset-fails) |
| Solid partner (experimental) | [online/partner.md](online/partner.md#solid-partner-experimental) |
| Notices | [players/interface.md](players/interface.md#notices) |
| Files in the mod folder | [players/settings.md](players/settings.md#files-in-the-mod-folder) |
