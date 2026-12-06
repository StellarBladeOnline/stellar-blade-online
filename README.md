# Stellar Blade Online

**Online play for Stellar Blade on PC over Steam: Coop sessions of 2 to 4 players, with a test lobby for matches of
up to 8 players.**

<img align="right" width="200" src="mod/StellarBladeOnline/Assets/MotherSphere.png" alt="Mother Sphere, illustration by timediffer24">

Stellar Blade Online (SBO) is a UE4SS mod made of Lua scripts and a native DLL. It has two ways to play together:

- Coop: two players play the story together on a coop save. The link goes through the Steam client that the game
  already runs. The host's game decides the rules.
- Online (in development): the Online entry of the title menu signs in to the SBO server. Each Steam account has one
  SBO ID and up to 3 characters, each with its own Online save. The server decides every rule. The server is in the
  private repository StellarBladeOnline/SBO-Server and runs on its owner's PC only for now.

The mod was called StellarCoop until October 2026. Its folder is now `Mods/StellarBladeOnline`, its DLL
`StellarBladeOnline.dll` and its console commands start with `sbo`. The coop saves keep their file names
(`StellarBladeCoop00.sav` to `04.sav`).

[![License: SBO License 1.0](https://img.shields.io/badge/License-SBO%20License%201.0-blue.svg)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/StellarBladeOnline/stellar-blade-online?include_prereleases&label=release)](https://github.com/StellarBladeOnline/stellar-blade-online/releases)
[![Nexus Mods: Stellar Blade Online](https://img.shields.io/badge/Nexus%20Mods-Stellar%20Blade%20Online-d98f40)](https://www.nexusmods.com/stellarblade/mods/4011)
[![Game: Stellar Blade on Steam (PC)](https://img.shields.io/badge/game-Stellar%20Blade%20%28Steam%2C%20PC%29-informational)](https://store.steampowered.com/app/3489700/)
[![Platforms: Windows, Linux with Proton](https://img.shields.io/badge/platforms-windows%20%7C%20linux%20%28proton%29-lightgrey)](#requirements)

---

## Install

1. Install UE4SS 4.0: SBO's UE4SS 4.0 package on [Nexus Mods](https://www.nexusmods.com/stellarblade/mods/4200).
2. Download `StellarBladeOnline-<version>.zip` from the
   [Releases](https://github.com/StellarBladeOnline/stellar-blade-online/releases) page and unzip it into the game folder. The
   zip holds `SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline/`, so the mod lands in the Mods folder.
3. Start the game. On the title screen the mod opens its guide, then asks whether to play on coop saves. Choose
   Decide later until you have backed up your saves. Load a save and press F6. The screen shows
   `Coop: not in a session.`

Close the game before you copy, change or delete any mod file. The mod runs on game build 26123051, which Steam
installed on 2026-11-05; version 0.8.0 and older need build 24463856 (see [Status](#status)). [INSTALL.md](INSTALL.md)
has the full guide.

| Setup | Notes | Guide |
| --- | --- | --- |
| Windows | The three steps above. If Windows Defender quarantines `StellarBladeOnline.dll`, `UE4SS.log` says `Native part not loaded` and the keys do not work. | [Install](INSTALL.md#install), [Windows Defender and SmartScreen](INSTALL.md#windows-defender-and-smartscreen) |
| Linux with Proton, Steam Deck | The same zip. If UE4SS never starts, set the game's Steam launch options to `WINEDLLOVERRIDES="dwmapi=n,b" %command%`. | [Linux and Steam Deck](INSTALL.md#linux-and-steam-deck) |
| From source, on Linux | Install Git LFS (`git lfs install`) before you clone: the paks under `assets/` are stored with it. `python3 tools/install.py [--game <Stellar Blade folder>]` runs the tests, builds the DLL with clang-cl and copies the mod. `--assets` also installs the paks. It backs up the files it replaces into `~/SBO-install-backups`. | [Building from source](docs/dev/building.md) |

## Status

Stellar Blade Online is an experimental beta. This version runs on Stellar Blade's Steam build 26123051 only, which
Steam installed on 2026-11-05. Versions up to 0.8.0 run on build 24463856 only, which Steam no longer serves. On any
other build, `sbo status` shows `engine=off reason=build stamp ...` (or `reason=code bytes differ`), and the ghost, the
coop saves and every other feature that reads the game's memory stay off until a release supports it. Setting Steam's
automatic updates to Wait until I launch the game stops background updates, but Steam still installs a waiting update
when the game starts ([INSTALL.md: Update](INSTALL.md#update)).

Two-PC coop was first played on 2026-10-17, between a Linux PC with Proton and a Windows PC.
[Features and test status](docs/features.md#status) lists every later test and what has not been tested between two
PCs yet. The SBO lobby has run on one PC only, and no match lobby has held two players in game yet. Leave and the
return to Xion have not run in game, nor has the restore at the title after a failed return. In the lobby EVE wears
Stellar Blade's `Preset_Eve_Max` build, and only that return or restore gives the coop save its own skills and
equipment back ([SBO lobby: Leaving](docs/online/lobby.md#leaving)).

This version uses link protocol 36 and does not link with 0.12.1 or older, so every player has to update. Every on/off
setting is now on by default, the experimental ones included; most of them have not been tested in game
([Settings](docs/players/settings.md#sbo-settingstxt)).

## What it does

- F5 opens the SBO menu. Its first row, Host a session, opens the Create a session screen: pick who can join, the
  players (2 to 4, you included) and the session rules, then Start hosts a Steam lobby. Public, the default, lists the
  Coop session in Find a session for every player of your version. Friends only opens it to your Steam friends,
  Invitation to a Steam invite or a 7-character join code, Private to nobody. Find a session lists the Coop sessions
  you can join. See [Playing with a friend](docs/players/playing-with-a-friend.md).
- Your friend's EVE appears in your world as a ghost: a display-only copy that moves as she moves, wears her outfit and
  has your friend's Steam name above it. Items are not shared, except the consumables sent with `sbo gift`. See
  [Ghost](docs/online/partner.md).
- Your friend's card at the top left shows their ping, map, HP, shield and Beta. During a session, Enter opens a chat
  box. See [Interface](docs/players/interface.md#partner-hud).
- The SBO lobby (a test) is a waiting room in Xion's training room for matches of up to 8 players. On a coop save,
  talk to the recruiter near Roxanne and choose Join. Its menu searches for a public match of a mode, hosts a private
  one with a join code, or joins one by code. A countdown starts once 2 players have linked. In a
  [score attack](docs/online/modes/scoreattack.md) match every player then plays the same challenge from her spot.
  The host's game ranks the scores (untested in game). The free-for-all is not built yet, so its round's start takes
  nobody to an arena. `sbo pvp` tests PvP damage between two linked friends. See
  [SBO lobby and matches](docs/online/lobby.md).
- Shared enemies (experimental, on by default) give each common enemy one HP bar and one death in both games, while
  both players play a coop save. Same place, same spawns and shared bosses build on them, and the host's settings
  apply to both games. See [Shared enemies](docs/fight/enemies.md).
- The shared world (experimental, on by default, not tested in game yet) makes a door, lever, switch, crane, lift or
  shortcut that one player works change in the other's game too, while both play a coop save. Chests, supply boxes
  and other loot stay each player's own. See [Shared world](docs/world/objects.md).
- Story together (experimental, on by default, not tested in game yet) plays the host's story scenes in the guest's
  game too, with his choices, QTE results and skips, while both play a coop save. See
  [Story together](docs/story/together.md).
- Coop saves (`StellarBladeCoop00.sav` to `04.sav`) are copies of your own saves that the mod makes on the title
  screen. Night Operation, the challenges, shared enemies, shared quests, the shared world and story together run on
  them only. Nothing goes back to your own saves unless you export it. See
  [Coop saves](docs/players/playing-with-a-friend.md#coop-saves).
- Group play adds the friend's revive and shared quests (both experimental and on by default), a pause while a
  cutscene plays in the host's game and travel to where the host stands (F7, not tested in game yet). On the death
  screen F7 takes you back to a living friend. See [Playing with a friend](docs/players/playing-with-a-friend.md).
- In Doro races you record a track with F9 checkpoints, then race it alone or against your friend, each racer drawn
  as a Doro. See [Doro races](docs/online/modes/race.md).
- The fishing tournament: in a Coop session the host types `sbo fish start` (10 minutes, or 1 to 60). Every player
  then fishes where she wants with the game's own fishing. Each catch scores the Fishing Points SB pays for it. Not
  tested in game yet. See [Fishing tournament](docs/online/modes/fishing.md).
- The photo hunt: in a Coop session on Xion, the Wasteland or the Great Desert, the host types
  `sbo photohunt start` (15 minutes, or 1 to 60). The host's game draws three photo targets of its map from SB's
  photo challenges. The first valid photo of a target that reaches the host takes its point. Not tested in game yet.
  See [Photo hunt](docs/online/modes/photohunt.md).
- The bike (not tested in game yet): F3, the function wheel (D-pad Right held 1 s, or F1 held) or `sbo bike` puts
  EVE on a motorbike from the game's files, on any save. Your friend's ghost of you rides it too. See
  [The bike](docs/vehicles/bike.md).
- Gun mode (experimental): F4 (`gun_key`) or a tap of D-pad Right gives EVE the NIKKE DLC's rifle outside its
  missions, on any save, as a third-person shooter. It brings the rifle out with luke77's pak `zNGMSpike_P`, which the
  release zip installs. Without it the key shows the notice `Gun mode: rebuilding`. It has been played on one PC
  only, not yet between two players. See [Gun mode](docs/fight/gunmode.md).
- The emote wheel: hold F2, or D-pad Left for 0.3 s on a controller, point at an emote and let go. EVE plays it, as
  `sbo emote <name>` does. Not tested in game yet. See [Emote wheel](docs/players/interface.md#emote-wheel).
- The Stellar Closet: the game's Equipment page, opened from the pause menu, the Closet row of the SBO menu's Online
  tab or `sbo closet menu`, lets EVE wear pieces of different outfits together, slot by slot. Its page records one
  check in game: the read of the stock hairs for its Head tab passed on 2026-11-27. See [Stellar Closet](docs/closet/closet.md).
- Night Operation is a multiplayer wave-survival mode that Shift Up cut before release. `sbo nightop` runs five timed
  waves alone or for both players, and the points buy items in a reward shop. `sbo challenge` runs five short fights
  on the same code. See [Night Operation](docs/online/modes/nightop.md).
- The mod brings back content that was cut from the game, or shipped switched off, and is still in its files: a viewer
  for Leviathan and other cut models, the cut Lion (`sbo lion`), the Gardener and the Tendril to fight, cut hairs and
  suits (`sbo wear`), emotes, the developer flight and slow motion, the cut glide, cut scenes and subtitles, the Load
  Shortcut saves and the developer menu. See [Cut enemies](docs/fight/bosses.md), [EVE's cut moves](docs/eve/eve.md),
  [Cut scenes](docs/story/scenes.md) and [Cut menus and the mailbox](docs/cutmenus/menus.md).
- `sbo mxiii` (experimental) travels to a camp in Matrix XIII, an area cut before release. It needs the zMXIII_P
  test pak, which the repository keeps under `assets/` but the release zip leaves out. See [Matrix XIII](docs/world/matrix13.md).
- Lily's signal adds two quests of the mod's own near the end of the story. The second leads through Matrix XIII and
  needs the same test pak. See [Lily's signal](docs/world/lily-signal.md).
- Day and night: on the maps that can show it, the sun moves across the sky by one clock that every SBO player shares
  through UTC. One real hour is one game day. `daynight=off` gives each map Stellar Blade's own fixed light. The cycle
  ran in game on 2026-11-18. The light kept through talks, cutscenes and menus came after that build, as did the
  2-second glides. Neither has run in game yet. See [Day and night](docs/world/daynight-internals.md).
- The team shop: `sbo teamshop` on a coop save opens Stellar Blade's own shop screen with outfits made by SBO team
  members, sold for gold. For now it sells the Gothic Rose suit for 5000 gold. Not tested in game yet. See
  [Team shop](docs/world/teamshop.md).
- The Xion lift (experimental test tool): `sbo lift place` sets each end of a lift between Stellar Blade's Xion and
  SBO Xion where EVE stands, with Stellar Blade's own lift cabin. It needs a coop save and the zSBO_Xion test pak. Its
  page records no game test. See [Xion lift](docs/world/xionlift.md).
- Survival Protocol (SP) by SchizoEffective runs inside SBO: a roguelike wave mode in Stellar Blade's own menus, with
  its own voice, music and outfits, world tiers and raid bosses. Its paks are in `assets/sp`. See
  [Survival Protocol](docs/online/modes/sp.md), [World tiers](docs/fight/tiers.md) and [Raids](docs/world/raids.md).
- The Online entry of the title menu (in development, local test server only): sign-in, your SBO ID, three character
  slots and a character creator on the menu stage, then SBO Xion. In Online a player changes no setting. See
  [Online entry](docs/online/entry.md).
- Solo test tools run the whole ghost pipeline on one PC: a network loopback, and a recording with its replay. See
  [Keys and commands](docs/usage.md#solo-testing-loopback-record-replay).

[Features and test status](docs/features.md) gives the test status of the coop, Night Operation and cut-content
features; Matrix XIII and Lily's signal have their own pages.

## Requirements

| Requirement | Details |
| --- | --- |
| Game | Stellar Blade on Steam (PC), game build 26123051. [INSTALL.md: Update](INSTALL.md#update) says how to stop Steam from updating the game in the background. |
| UE4SS | UE4SS 4.0, as packaged in SBO's UE4SS 4.0 package on [Nexus Mods](https://www.nexusmods.com/stellarblade/mods/4200) (Stellar Blade mod 4200). |
| System | Windows, or Linux with Proton (Steam Deck included). |
| Console | Optional: ConsoleEnablerMod (in that UE4SS package) for the `sbo` console commands. The keys work without it. |
| Playing together | The same game build and the same link protocol: 36 in this version, which does not link with 0.12.1 (protocol 29) or older versions. |

## Documentation

| Document | Purpose |
| --- | --- |
| [Install](INSTALL.md) | Install, update and uninstall on Windows, Linux and Steam Deck |
| [Playing with a friend](docs/players/playing-with-a-friend.md) | Hosting, joining, join codes and the coop saves |
| [SBO lobby and matches](docs/online/lobby.md) | The recruiter's Join, the lobby menu, match lobbies of up to 8 players, the hall lobbies, the PvP test |
| [Keys and commands](docs/usage.md) | Every key and `sbo` console command, and the F6 and `sbo status` lines |
| [Features and test status](docs/features.md) | What the features do and when each was tested |
| [Troubleshooting](docs/players/troubleshooting.md) | Common problems and which logs to send |
| [Building](docs/dev/building.md) | Building from source: the toolchain, `tools/install.py` and releases |
| [How it works](docs/README.md#how-stellar-blade-online-works) | The internals pages, for anyone who reads the code |

[The documentation index](docs/README.md) lists every page, Night Operation and the cut content included.

## Disclaimer

Stellar Blade Online is an unofficial fan mod. It is not affiliated with or endorsed by Shift Up or Sony Interactive
Entertainment. Stellar Blade and its assets belong to their owners. The mod runs on your own copy of the game.

## Credits

Survival Protocol inside SBO is SchizoEffective's work, merged from his pull requests. Night Operation's run
(`sbo nightop`), the challenges (`sbo challenge`, which run on the same code) and the friend's revive adapt code from [Survival Protocol](https://www.nexusmods.com/stellarblade/mods/4009) by SchizoEffective (Nexus
Mods, Stellar Blade mod 4009). The author gave permission, and the code is distributed here under the SBO License (see
[NOTICE](NOTICE)). The challenge list follows Survival Protocol's graded stages: five difficulty stages picked from a
list before a fight. [Night Operation: Credits](docs/online/modes/nightop.md#credits) lists the adapted parts and the files
that mark them.

The bike's riding model and its lean adapt code from [Eve On Wheels](https://www.nexusmods.com/stellarblade/mods/4165)
by dCharisma1 (Nexus Mods, Stellar Blade mod 4165). With his written consent, the code is distributed here under the
SBO License (see [NOTICE](NOTICE)). The bike's sounds and its get-on and get-off animations come from Eve On Wheels
2.5.0 in the pak `zSBO_BikeKit_P`: its own work, CC0 sounds and CC BY-SA 3.0 Stunt Rally sounds (NOTICE lists them).
Nothing of its Batcycle model ships.

The bike's riding rig (`bike_pose=rig`) adapts the puppet ride of Eve Hoverbike by kwisatz (GitHub sarojratul). With
his written permission, the code is distributed here under the SBO License (see [NOTICE](NOTICE)). No file of Eve
Hoverbike ships with the mod.

Mother Sphere illustration by timediffer24 (https://x.com/timediffer24), given to this project; not covered by the SBO
License. It is `mod/StellarBladeOnline/Assets/MotherSphere.png`, shown in the guide the mod opens at its first run. The
release zip does not contain it.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) and [AGENTS.md](AGENTS.md). Work on a branch made from `dev` and open a pull
request into `dev`. `dev` and `main` take changes only through pull requests.

## License

[SBO License 1.0 or later](LICENSE) © 2026 MotherSphere and the Stellar Blade Online contributors

Stellar Blade Online is free to use, study, change and share under the SBO License, version 1.0 or any later version
that MotherSphere publishes. GPL-3.0 gives these freedoms too. The SBO License gives them to everyone except the
parties it excludes, which its Appendix A and [EXCLUDED-PARTIES.md](EXCLUDED-PARTIES.md) list (AyakaMods in version
1.0). It adds rules of its own: only MotherSphere may sell the mod, running it as a server for other people needs
MotherSphere's written permission, a modified version that you release needs a name of its own, and if other people
play with your modified version over a network, you offer them its source code. Hosting or joining a game while you
play is not running a server. Versions up to 0.9.0 were released under GPL-3.0-or-later and stay under it.
[NOTICE](NOTICE) holds the credits and lists the parts under other terms.
