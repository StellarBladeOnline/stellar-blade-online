<p align="center">
  <img src="docs/images/readme/hero.jpg" width="100%" alt="Stellar Blade Online, an unofficial online mod for Stellar Blade on PC. The Terrace hall lobby at night.">
</p>

<p align="center">
  <a href="https://github.com/StellarBladeOnline/stellar-blade-online/releases"><img src="docs/images/readme/b-download.png" width="190" alt="Download"></a>
  <a href="INSTALL.md"><img src="docs/images/readme/b-install.png" width="190" alt="Install guide"></a>
  <a href="https://discord.gg/tvFApEEVfj"><img src="docs/images/readme/b-discord.png" width="190" alt="Discord"></a>
  <a href="https://stellarbladeonline.com"><img src="docs/images/readme/b-site.png" width="190" alt="Website"></a>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-SBO%20License%201.0-555.svg" alt="License: SBO License 1.0"></a>
  <a href="https://github.com/StellarBladeOnline/stellar-blade-online/releases"><img src="https://img.shields.io/github/v/release/StellarBladeOnline/stellar-blade-online?include_prereleases&label=release&color=dc8834" alt="Latest release"></a>
  <a href="https://www.nexusmods.com/stellarblade/mods/4011"><img src="https://img.shields.io/badge/Nexus%20Mods-Stellar%20Blade%20Online-dc8834" alt="Nexus Mods: Stellar Blade Online"></a>
  <a href="https://store.steampowered.com/app/3489700/"><img src="https://img.shields.io/badge/game-Stellar%20Blade%20%28Steam%2C%20PC%29-555" alt="Game: Stellar Blade on Steam (PC)"></a>
  <a href="#requirements"><img src="https://img.shields.io/badge/platforms-windows%20%7C%20linux%20%28proton%29-555" alt="Platforms: Windows, Linux with Proton"></a>
</p>

<img align="left" width="180" hspace="20" src="mod/StellarBladeOnline/Assets/MotherSphere.png" alt="Mother Sphere, illustration by timediffer24">

**Multiplayer for Stellar Blade on PC over Steam: Coop sessions of 2 to 4 players, with a test lobby for matches of
up to 8 players.**

Stellar Blade Online (SBO) is a UE4SS mod made of Lua scripts and a native DLL. It has two ways to play together:
Coop and Online.

The mod was called StellarCoop until October 2026. Its folder is now `Mods/StellarBladeOnline`, its DLL
`StellarBladeOnline.dll` and its console commands start with `sbo`. The coop saves keep their file names
(`StellarBladeCoop00.sav` to `04.sav`).

<br clear="left">

<a name="modes"></a>
<h2><img src="docs/images/readme/h-modes.png" width="100%" alt="Modes"></h2>

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/images/readme/mode-coop.jpg" width="100%" alt="Coop: play the story together"><br>
      Two players play the story together on a coop save. The link goes through the Steam client that the game
      already runs. The host's game decides the rules.
    </td>
    <td width="50%" valign="top">
      <img src="docs/images/readme/mode-online.jpg" width="100%" alt="Online: in development"><br>
      In development. The Online entry of the title menu signs in to the SBO server. Each Steam account has one SBO
      ID and up to 3 characters, each with its own Online save. The server decides every rule. The server is in the
      private repository StellarBladeOnline/SBO-Server. For now it runs on its owner's PC only.
    </td>
  </tr>
</table>

<a name="install"></a>
<h2><img src="docs/images/readme/h-install.png" width="100%" alt="Install"></h2>

1. Install UE4SS 4.0: SBO's UE4SS 4.0 package on [Nexus Mods](https://www.nexusmods.com/stellarblade/mods/4200).
2. Download `StellarBladeOnline-<version>.zip` from the
   [Releases](https://github.com/StellarBladeOnline/stellar-blade-online/releases) page. Unzip it into the game folder.
   The zip holds `SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline/`, so the mod lands in the Mods folder.
3. Start the game. On the title screen the mod opens its guide, then asks whether to play on coop saves. Choose
   Decide later until you have backed up your saves. Load a save and press F6. The screen shows
   `Coop: not in a session.`

Close the game before you copy, change or delete any mod file. [INSTALL.md](INSTALL.md) has the full guide.

| Setup | Notes | Guide |
| --- | --- | --- |
| Windows | The three steps above. If Windows Defender quarantines `StellarBladeOnline.dll`, `UE4SS.log` says `Native part not loaded` and the keys do not work. | [Install](INSTALL.md#install), [Windows Defender and SmartScreen](INSTALL.md#windows-defender-and-smartscreen) |
| Linux with Proton, Steam Deck | The same zip. If UE4SS never starts, set the game's Steam launch options to `WINEDLLOVERRIDES="dwmapi=n,b" %command%`. | [Linux and Steam Deck](INSTALL.md#linux-and-steam-deck) |
| From source, on Linux | Install Git LFS (`git lfs install`) before you clone: the paks under `assets/` are stored with it. `python3 tools/install.py [--game <Stellar Blade folder>]` runs the tests, builds the DLL with clang-cl and copies the mod. `--assets` also installs the paks. It backs up the files it replaces into `~/SBO-install-backups`. | [Building from source](docs/dev/building.md) |

<a name="status"></a>
<h2><img src="docs/images/readme/h-status.png" width="100%" alt="Status"></h2>

Stellar Blade Online is an experimental beta.

| Item | State |
| --- | --- |
| Game build | This version runs on Stellar Blade's Steam build 26123051 only, which Steam installed on 2026-11-05. Versions up to 0.8.0 run on build 24463856 only, which Steam no longer serves. |
| Other builds | `sbo status` shows `engine=off reason=build stamp ...` (or `reason=code bytes differ`). Your friend's EVE, the coop saves and every other feature that reads the game's memory stay off until a release supports the build. |
| Game updates | Setting Steam's automatic updates to Wait until I launch the game stops background updates. Steam still installs a waiting update when the game starts ([INSTALL.md: Update](INSTALL.md#update)). |
| Link protocol | 37. This version does not link with 0.12.1 or older: every player has to update. |
| Two-PC tests | Two-PC Coop was first played on 2026-10-17, between a Linux PC with Proton and a Windows PC. [Features and test status](docs/features.md#status) lists every later test and what has not been tested between two PCs yet. |
| SBO lobby | It has run on one PC only. No match lobby has held two players in game yet. The Leave entry and the return to Xion have not run in game, nor has the restore at the title after a failed return. In the lobby EVE wears Stellar Blade's `Preset_Eve_Max` build. Only that return or the restore gives the coop save its own skills and equipment back ([SBO lobby: Leaving](docs/online/lobby.md#leaving)). |
| Settings | Every on/off setting is on by default, the experimental ones included. Most of them have not been tested in game ([Settings](docs/players/settings.md#sbo-settingstxt)). |

<a name="what-it-does"></a>
<h2><img src="docs/images/readme/h-features.png" width="100%" alt="What it does"></h2>

Each entry links to its page. [Features and test status](docs/features.md) gives the test status of the Coop, Night
Operation and cut-content features. Matrix XIII and Lily's signal keep their test status on their own pages.

### Play together

<table>
  <tr>
    <td width="50%" valign="top">
      <b>Coop sessions</b><br>
      F5 opens the SBO menu. Its Host a session row opens the Create a session screen: who can join, 2 to 4 players and the session rules. Start then hosts a Steam lobby: public, friends only, by Steam invite or join code, or private. Find a session lists the Coop sessions you can join.<br>
      <sub><a href="docs/players/playing-with-a-friend.md">Playing with a friend</a></sub>
    </td>
    <td width="50%" valign="top">
      <b>Your friend's EVE</b><br>
      Your friend's EVE shows in your game as a ghost: a display-only copy that moves as she moves, wears her outfit and has your friend's Steam name above it. Items are not shared, except the consumables sent with <code>sbo gift</code>.<br>
      <sub><a href="docs/online/partner.md">Your friend's ghost</a></sub>
    </td>
  </tr>
  <tr>
    <td valign="top">
      <b>Your friend's card and the chat</b><br>
      Your friend's card at the top left shows their ping, map, HP, shield and Beta. During a session, Enter opens a chat box.<br>
      <sub><a href="docs/players/interface.md#partner-hud">Interface</a></sub>
    </td>
    <td valign="top">
      <b>Coop saves</b><br>
      <code>StellarBladeCoop00.sav</code> to <code>04.sav</code> are copies of your own saves that the mod makes on the title screen. The shared features, Night Operation and the challenges run on them only. Nothing goes back to your own saves unless you export it.<br>
      <sub><a href="docs/players/playing-with-a-friend.md#coop-saves">Coop saves</a></sub>
    </td>
  </tr>
  <tr>
    <td valign="top">
      <b>Group play</b> <sub>revive and shared quests experimental</sub><br>
      The friend's revive, shared quests and a pause while a cutscene plays in the host's game. F7 travels to the host (not tested in game yet). On the death screen it takes you back to a living friend.<br>
      <sub><a href="docs/players/playing-with-a-friend.md">Playing with a friend</a></sub>
    </td>
    <td valign="top">
      <b>Shared enemies</b> <sub>experimental</sub><br>
      Each common enemy has one HP bar and one death in both games, while both players play a coop save. Same place, same spawns and shared bosses build on them. The host's settings apply to both games.<br>
      <sub><a href="docs/fight/enemies.md">Shared enemies</a></sub>
    </td>
  </tr>
  <tr>
    <td valign="top">
      <b>Shared world</b> <sub>experimental, not tested in game yet</sub><br>
      A door, lever, switch, crane, lift or shortcut that one player works changes in the other's game too, while both play a coop save. Loot stays each player's own.<br>
      <sub><a href="docs/world/objects.md">Shared world</a></sub>
    </td>
    <td valign="top">
      <b>Story together</b> <sub>experimental, not tested in game yet</sub><br>
      The host's story scenes play in the guest's game too, with his choices, QTE results and skips, while both play a coop save.<br>
      <sub><a href="docs/story/together.md">Story together</a></sub>
    </td>
  </tr>
</table>

### Matches and modes

<table>
  <tr>
    <td width="50%" valign="top">
      <b>SBO lobby and matches</b> <sub>a test</sub><br>
      A waiting room in Xion's training room for matches of up to 8 players. On a coop save, talk to the recruiter near Roxanne and choose Join.<br>
      <sub><a href="docs/online/lobby.md">SBO lobby and matches</a></sub>
    </td>
    <td width="50%" valign="top">
      <b>Score attack and PvP</b> <sub>not tested in game yet</sub><br>
      In a score attack match every player plays the same challenge. The free-for-all is not built yet. <code>sbo pvp</code> tests PvP damage between two linked friends.<br>
      <sub><a href="docs/online/modes/scoreattack.md">Score attack</a></sub>
    </td>
  </tr>
  <tr>
    <td valign="top">
      <b>Night Operation</b><br>
      A multiplayer wave-survival mode that Shift Up cut before release. <code>sbo nightop</code> runs five timed waves alone or for both players, with a reward shop. <code>sbo challenge</code> runs five short fights.<br>
      <sub><a href="docs/online/modes/nightop.md">Night Operation</a></sub>
    </td>
    <td valign="top">
      <b>Survival Protocol</b><br>
      SchizoEffective's roguelike wave mode runs inside SBO in Stellar Blade's own menus. It has its own voice, music, outfits, world tiers and raid bosses. Its paks are in <code>assets/sp</code>.<br>
      <sub><a href="docs/online/modes/sp.md">Survival Protocol</a>, <a href="docs/fight/tiers.md">World tiers</a>, <a href="docs/world/raids.md">Raids</a></sub>
    </td>
  </tr>
  <tr>
    <td valign="top">
      <b>Doro races</b><br>
      Record a track with F9 checkpoints. Then race it alone or against your friend, each racer drawn as a Doro.<br>
      <sub><a href="docs/online/modes/race.md">Doro races</a></sub>
    </td>
    <td valign="top">
      <b>Fishing tournament</b> <sub>not tested in game yet</sub><br>
      In a Coop session the host types <code>sbo fish start</code>. Every player fishes with the game's own fishing. Each catch scores the Fishing Points Stellar Blade pays for it.<br>
      <sub><a href="docs/online/modes/fishing.md">Fishing tournament</a></sub>
    </td>
  </tr>
  <tr>
    <td valign="top">
      <b>Photo hunt</b> <sub>not tested in game yet</sub><br>
      In a Coop session on Xion, the Wasteland or the Great Desert, the host types <code>sbo photohunt start</code>. The host's game draws three photo targets of its map from Stellar Blade's photo challenges. The first valid photo of a target that reaches the host takes its point.<br>
      <sub><a href="docs/online/modes/photohunt.md">Photo hunt</a></sub>
    </td>
    <td valign="top">
      <b>Online entry</b> <sub>in development, local test server only</sub><br>
      Sign-in, your SBO ID, 3 character slots and a character creator on the menu stage, then SBO Xion. In Online a player changes no setting.<br>
      <sub><a href="docs/online/entry.md">Online entry</a></sub>
    </td>
  </tr>
</table>

### EVE

<table>
  <tr>
    <td width="50%" valign="top">
      <b>Gun mode</b> <sub>experimental</sub><br>
      F4 or a tap of D-pad Right gives EVE the NIKKE DLC's rifle outside its missions, on any save, as a third-person shooter. It uses luke77's pak <code>zNGMSpike_P</code>. It has been played on one PC only.<br>
      <sub><a href="docs/fight/gunmode.md">Gun mode</a></sub>
    </td>
    <td width="50%" valign="top">
      <b>The bike</b> <sub>not tested in game yet</sub><br>
      F3, the function wheel or <code>sbo bike</code> puts EVE on a motorbike from the game's files, on any save. Your friend sees her ride it.<br>
      <sub><a href="docs/vehicles/bike.md">The bike</a></sub>
    </td>
  </tr>
  <tr>
    <td valign="top">
      <b>The emote wheel</b> <sub>not tested in game yet</sub><br>
      Hold F2, or D-pad Left on a controller. Point at an emote and let go.<br>
      <sub><a href="docs/players/interface.md#emote-wheel">Emote wheel</a></sub>
    </td>
    <td valign="top">
      <b>The Stellar Closet</b><br>
      The game's Equipment page lets EVE wear pieces of different outfits together, slot by slot. It opens from the pause menu, the Closet row of the SBO menu's Online tab or <code>sbo closet menu</code>. Its page records one check in game, on 2026-11-27.<br>
      <sub><a href="docs/closet/closet.md">Stellar Closet</a></sub>
    </td>
  </tr>
  <tr>
    <td valign="top">
      <b>The team shop</b> <sub>not tested in game yet</sub><br>
      <code>sbo teamshop</code> on a coop save opens Stellar Blade's own shop screen with outfits made by SBO team members. For now it sells the Gothic Rose suit for 5000 gold.<br>
      <sub><a href="docs/world/teamshop.md">Team shop</a></sub>
    </td>
    <td valign="top">
      <b>Solo test tools</b><br>
      A network loopback and a recording with its replay run the whole ghost pipeline on one PC.<br>
      <sub><a href="docs/usage.md#solo-testing-loopback-record-replay">Keys and commands</a></sub>
    </td>
  </tr>
</table>

### World and story

<table>
  <tr>
    <td width="50%" valign="top">
      <b>Day and night</b><br>
      On the maps that can show it, the sun moves across the sky by one clock that every SBO player shares through UTC. One real hour is one game day. In solo, <code>daynight=off</code> gives each map Stellar Blade's own fixed light. The cycle ran in game on 2026-11-18.<br>
      <sub><a href="docs/world/daynight-internals.md">Day and night</a></sub>
    </td>
    <td width="50%" valign="top">
      <b>Matrix XIII</b> <sub>experimental</sub><br>
      <code>sbo mxiii</code> travels to a camp in Matrix XIII, an area cut before release. It needs the <code>zMXIII_P</code> test pak, which the release zip leaves out.<br>
      <sub><a href="docs/world/matrix13.md">Matrix XIII</a></sub>
    </td>
  </tr>
  <tr>
    <td valign="top">
      <b>Lily's signal</b><br>
      Two quests of the mod's own near the end of the story. The second leads through Matrix XIII and needs the same test pak.<br>
      <sub><a href="docs/world/lily-signal.md">Lily's signal</a></sub>
    </td>
    <td valign="top">
      <b>The Xion lift</b> <sub>experimental test tool, not tested in game yet</sub><br>
      <code>sbo lift place</code> sets each end of a lift between Stellar Blade's Xion and SBO Xion where EVE stands, with Stellar Blade's own lift cabin. It needs a coop save and the <code>zSBO_Xion</code> test pak.<br>
      <sub><a href="docs/world/xionlift.md">Xion lift</a></sub>
    </td>
  </tr>
  <tr>
    <td colspan="2" valign="top">
      <b>Cut content</b><br>
      Some content was cut from the game or shipped switched off. It is still in the game's files. The mod brings it back: a viewer for Leviathan and other cut models, the cut Lion (<code>sbo lion</code>), the Gardener and the Tendril to fight, cut hairs and suits (<code>sbo wear</code>), emotes, the developer flight and slow motion, the cut glide, cut scenes and subtitles, the Load Shortcut saves and the developer menu.<br>
      <sub><a href="docs/fight/bosses.md">Cut enemies</a>, <a href="docs/eve/eve.md">EVE's cut moves</a>, <a href="docs/story/scenes.md">Cut scenes</a>, <a href="docs/cutmenus/menus.md">Cut menus and the mailbox</a></sub>
    </td>
  </tr>
</table>

<a name="requirements"></a>
<h2><img src="docs/images/readme/h-requirements.png" width="100%" alt="Requirements"></h2>

| Requirement | Details |
| --- | --- |
| Game | Stellar Blade on Steam (PC), game build 26123051. [INSTALL.md: Update](INSTALL.md#update) says how to stop Steam from updating the game in the background. |
| UE4SS | UE4SS 4.0 from SBO's package on [Nexus Mods](https://www.nexusmods.com/stellarblade/mods/4200) (Stellar Blade mod 4200). |
| System | Windows, or Linux with Proton (Steam Deck included). |
| Console | Optional: ConsoleEnablerMod (in that UE4SS package) for the `sbo` console commands. The keys work without it. |
| Playing together | The same game build and the same link protocol: 37 in this version, which does not link with 0.12.1 (protocol 29) or older versions. |

<a name="documentation"></a>
<h2><img src="docs/images/readme/h-docs.png" width="100%" alt="Documentation"></h2>

| Document | Purpose |
| --- | --- |
| [Install](INSTALL.md) | Install, update and uninstall on Windows, Linux and Steam Deck |
| [Playing with a friend](docs/players/playing-with-a-friend.md) | Hosting, joining, join codes and the coop saves |
| [SBO lobby and matches](docs/online/lobby.md) | The recruiter's Join, the lobby menu, match lobbies of up to 8 players, the hall lobbies, the PvP test |
| [Keys and commands](docs/usage.md) | Every key and `sbo` console command, plus the F6 and `sbo status` lines |
| [Features and test status](docs/features.md) | What the features do and when each was tested |
| [Troubleshooting](docs/players/troubleshooting.md) | Common problems and which logs to send |
| [Building](docs/dev/building.md) | Building from source: the toolchain, `tools/install.py` and releases |
| [How it works](docs/README.md#how-stellar-blade-online-works) | The internals pages, for anyone who reads the code |

[The documentation index](docs/README.md) lists every page, Night Operation and the cut content included.

<a name="credits"></a>
<h2><img src="docs/images/readme/h-credits.png" width="100%" alt="Credits"></h2>

Survival Protocol inside SBO is SchizoEffective's work, merged from his pull requests. Night Operation's run
(`sbo nightop`), the challenges (`sbo challenge`, which run on the same code) and the friend's revive adapt code from
[Survival Protocol](https://www.nexusmods.com/stellarblade/mods/4009) by SchizoEffective (Nexus Mods, Stellar Blade mod
4009). The author gave permission. The code is distributed here under the SBO License (see [NOTICE](NOTICE)). The
challenge list follows Survival Protocol's graded stages: five difficulty stages picked from a list before a fight.
[Night Operation: Credits](docs/online/modes/nightop.md#credits) lists the adapted parts and the files that mark them.

The bike's riding model and its lean adapt code from [Eve On Wheels](https://www.nexusmods.com/stellarblade/mods/4165)
by dCharisma1 (Nexus Mods, Stellar Blade mod 4165). With his written consent, the code is distributed here under the
SBO License (see [NOTICE](NOTICE)). The bike's sounds and its get-on and get-off animations come from Eve On Wheels
2.5.0 in the pak `zSBO_BikeKit_P`: its own work, CC0 sounds and CC BY-SA 3.0 Stunt Rally sounds (NOTICE lists them).
Nothing of its Batcycle model ships.

The bike's riding rig (`bike_pose=rig`) adapts the puppet ride of Eve Hoverbike by kwisatz (GitHub sarojratul). With
his written permission, the code is distributed here under the SBO License (see [NOTICE](NOTICE)). No file of Eve
Hoverbike ships with the mod.

Adam's voice in SBO Xion (`zSBO_AdamVoice_P`) is AI-generated with [Chatterbox](https://github.com/resemble-ai/chatterbox)
by Resemble AI. The game's actor did not record these lines.

Lily's voice on her SBO lines (`zSBO_LilyVoice_P`) is AI-generated with ElevenLabs and
[Applio](https://github.com/IAHispano/Applio). The game's actor did not record these lines.

Mother Sphere illustration by timediffer24 (https://x.com/timediffer24), given to this project; not covered by the SBO
License. It is `mod/StellarBladeOnline/Assets/MotherSphere.png`, shown in the guide the mod opens at its first run. The
release zip does not contain it.

<a name="contributing"></a>
<h2><img src="docs/images/readme/h-contributing.png" width="100%" alt="Contributing"></h2>

Read [CONTRIBUTING.md](CONTRIBUTING.md) and [AGENTS.md](AGENTS.md). Work on a branch made from `dev` and open a pull
request into `dev`. `dev` and `main` take changes only through pull requests. Questions and test sessions go to the
[Discord](https://discord.gg/tvFApEEVfj).

<a name="license"></a>
<h2><img src="docs/images/readme/h-license.png" width="100%" alt="License"></h2>

[SBO License 1.0 or later](LICENSE) © 2026 MotherSphere and the Stellar Blade Online contributors

Stellar Blade Online is free to use, study, change and share under the SBO License, version 1.0 or any later version
that MotherSphere publishes. GPL-3.0 gives these freedoms too. The SBO License gives them to everyone except the
parties it excludes, which its Appendix A and [EXCLUDED-PARTIES.md](EXCLUDED-PARTIES.md) list (AyakaMods in version
1.0). It adds rules of its own:

- Running it as a server for other people needs MotherSphere's written permission. Hosting or joining a game while you
  play is not running a server.
- A modified version that you release needs a name of its own.
- If other people play with your modified version over a network, you offer them its source code.

Versions up to 0.9.0 were released under GPL-3.0-or-later and stay under it. [NOTICE](NOTICE) holds the credits and
lists the parts under other terms.

---

<p align="center">
  <sub>Stellar Blade Online is an unofficial fan mod. It is not affiliated with or endorsed by Shift Up or Sony
  Interactive Entertainment. Stellar Blade and its assets belong to their owners. The mod runs on your own copy of the
  game.</sub>
</p>
