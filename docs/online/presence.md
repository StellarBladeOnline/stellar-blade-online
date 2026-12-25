# Presence

What your Steam and Discord friends see while you play SBO. Steam shows it in this build. Discord shows it once the
build has the owner's Discord application ID; until then the log says `discord: off: this build has no Discord
application ID`.

## What players see

| Mode | Steam friends list | Discord |
| --- | --- | --- |
| Solo | Stellar Blade's own line, if the game set one | "Solo" |
| Coop session, Public or Friends only | You are grouped with its players | "Coop", "Hosting" or "Guest", (players of max) |
| Coop session running Night Operation, a fishing tournament or a photo hunt | as above | The mode's name, "Coop", (players of max) |
| Coop session with a [raid boss](../world/raids.md) up | as above | "Raid bosses", "Coop", (players of max) |
| Coop session running Survival Protocol | as above | "Survival Protocol", (players of max) |
| Invitation or Private session, as host or guest | No group | "Coop", "Private session", no player count |
| Survival Protocol run, solo | The game's own line | "Survival Protocol" |
| A raid boss up, solo | The game's own line | "Raid bosses" |
| Match joined with its code | No group | The mode's name, "Private match", no player count |
| Matchmaking (Score attack, Doro race) | No group | The mode's name; then "In the lobby" or "In a match", (players of 8); the time counts the search, the lobby, then each round from its start |
| Online | Join Game, with `presence_join=on`, once the SBO server hands out follow tokens (not built yet) | "Online" and the region's name: Xion in SBO Xion, the Wasteland or the Great Desert in Outlands by where EVE stands, Matrix XIII, SBO lobby in a hall |

- Discord's lines are in your SBO language. Discord also shows the time played in the current mode.
- No player name, lobby id or join code is shown. The Steam group is a random number the host makes for each lobby, so
  it tells nobody the lobby's id or join code. Discord gets the player count with no party id: a Public lobby holds the
  random number beside the host's SteamID, so the number on Discord would tie her Discord account to her Steam account.
- Stellar Blade sets its own Steam line (`steam_display`) only when a story activity starts. On a save where those are
  done, friends see "Stellar Blade" with no second line.
- Discord shows the activity only when your Discord privacy settings share your activity.

The settings `steam_presence`, `discord_presence` and `presence_join` are on by default
([Settings](../players/settings.md)), in the Session category. They still change in Online, as does `crash_reports`
([Crash reports](crash.md)). No other setting does: the pause menu's Online page shows them there. With `pause_tab=off`
the SBO menu's Settings tab shows them.

Whether a session counts as Public, Friends only, Invitation or Private comes from the lobby itself (the native link's
`who=`), not from Who can join: that setting counts at your next host. A guest's game reads it from the lobby's data:
`sbo_list` on a Public session, `sbo_group` on a Public or Friends only one, neither on the others.

`sbo presence` prints what is shown now.

### Discord on Linux and the Steam Deck

The game runs under Proton, which cannot reach the Linux Discord client by itself. Use GE-Proton 11-1 or later and
add `PROTON_DISCORD_BRIDGE=1 %command%` to the game's launch options in Steam. Valve's Proton has no bridge. On the
Steam Deck, Discord must run as well (Desktop Mode, or the Flatpak added as a non-Steam game).

## How it works

- `mod/StellarBladeOnline/Scripts/online/presence/presence.lua` (`M.presence`): `main/pass.lua` ticks it every 250 ms.
  It works out the state from the link's status (`mode()`, `host()`, `crowd()`, `match()`, `group()`), the realm's
  state (online.mmo's `realm`), the modes' exports (Night Operation's `night`, `fishing`, `photohunt`, Survival
  Protocol's `sp_party`, the raids' `raid`), EVE's place in Outlands and the three settings. It writes
  `sbo-presence.txt` when the state changes. It also writes it every 5 s, so the native part knows the module still
  runs.
- `online/presence/place.lua` is its copy of online.entry's `place.lua`: the realm's map hash to the region's name.
- `sbo-presence.txt`: a head line `presence 1`, then `key=value` lines: `session` (the Lua run's token from
  `sbo-session.txt`), `steam`, `discord`, `join`, `group` (the lobby's `sbo_group`, `0` for none), `size`, `follow`,
  `details`, `state`, `start` (Unix seconds), `party` (`n/max`), `image`, `image_text`.
- `native/src/online/presence/presence.h` reads that file and drops a state 15 s old or from another Lua run.
  `keys.h` makes the three Steam keys SBO owns (`steam_player_group`, `steam_player_group_size`, `connect`) and
  finds the game's clear with a read-back every 2 s. `follow.h` reads `+sbo_follow <token>` joins. `discord.h` makes
  the frames of Discord's local RPC, the activity, its 128-byte text limit and a pace of one update per 15 s.
- SBO never calls `ClearRichPresence`: Stellar Blade's own `steam_display` stays. SBO removes a key of its own by
  setting it to an empty value.
- `glue/steam.cpp` writes the Steam keys on the worker (`presence_steam_pass`) with the optional exports
  `SteamAPI_ISteamFriends_SetRichPresence` and `GetFriendRichPresence`. It reads the group back every 2 s and writes
  the keys again after the game's clear. When the read cannot see our own keys, it writes them again every 30 s
  instead (`rich presence: our own keys cannot be read back` in `sbo-link.log`).
- Callback 337 (Join Game on a friend's rich presence) is registered with the link's other callbacks. A
  `+connect_lobby <id>` value joins that lobby the way an invite does. A `+sbo_follow` value is only logged.
- At start the glue also reads Steam's launch command line (`GetLaunchCommandLine`) and takes a `+connect_lobby`
  from it when the process command line has none.
- `online/presence/presence_worker.inc` (in `glue/tick.cpp`) runs the Discord pipe on a thread of its own. It opens
  `discord-ipc-0` to `-9`, waits for READY and sends the activity at most once per 15 s. A clear goes at once. A
  fault in the thread turns the Discord part off until the game restarts, with one log line. Its lines start with
  `discord:`.

Not built yet: the SBO server's follow token for `+sbo_follow` and the Steam group of a party that enters a public
match together.

## Tests

- `tests/lua/online/presence/presence_test.lua`: the state by mode, the settings, the file, its writes and
  `sbo presence`.
- `tests/lua/online/presence/off_test.lua`: a failure of this module at load turns this module off alone.
- `tests/lua/ui/kit/menu_lock_test.lua`: the three settings change in Online, the others do not.
- `tests/native/online/presence/presence_test.cpp`, `keys_test.cpp`, `follow_test.cpp`, `discord_test.cpp`: the
  file's parse, the Steam keys and the read-back, the follow token and the connect value's safety rules, the Discord
  frames, clamp, activity, pace and retry.
