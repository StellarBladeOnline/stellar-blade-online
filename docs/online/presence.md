# Presence

What your Steam and Discord friends see while you play SBO. The Lua side and the native helpers are in this build. The
Windows part that talks to Steam and Discord is not: today nothing reaches Steam or Discord yet.

## What players see

| Mode | Steam friends list | Discord |
| --- | --- | --- |
| Solo | Stellar Blade's own line, if the game set one | "Solo" |
| Coop session you host, Public or Friends only | You are grouped with its players | "Coop", "Hosting", (players of max) |
| Coop session as a guest | No group yet | "Coop", "Guest", (players of max) |
| Coop session running Night Operation, a fishing tournament or a photo hunt | as above | The mode's name, "Coop", (players of max) |
| Coop session running Survival Protocol | as above | "Survival Protocol", (players of max) |
| Invitation or Private session | No group | "Coop", "Private session", no player count |
| Survival Protocol run, solo | The game's own line | "Survival Protocol" |
| Matchmaking (Score attack, Doro race) | No group | The mode's name; then "In the lobby" or "In a match", (players of 8); the time counts the search, the lobby, then each round from its start |
| Online | Join Game, with `presence_join=on` | "Online" and the region's name |

- Discord's lines are in your SBO language. Discord also shows the time played in the current mode.
- No player name, lobby id or join code is shown. The Steam group and the Discord party id are a hash of the lobby id.
- Stellar Blade sets its own Steam line (`steam_display`) only when a story activity starts. On a save where those are
  done, friends see "Stellar Blade" with no second line.
- Discord shows the activity only when your Discord privacy settings share your activity.

The settings `steam_presence`, `discord_presence` and `presence_join` are on by default
([Settings](../players/settings.md)), in the Session category. They are the only settings that still change in Online:
the pause menu's Online page shows them there.

Whether a session you host counts as Public, Friends only, Invitation or Private comes from the lobby itself (the
native link's `who=`), not from Who can join: that setting counts at your next host.

`sbo presence` prints what is shown now.

### Discord on Linux and the Steam Deck

The game runs under Proton, which cannot reach the Linux Discord client by itself. Use GE-Proton 11-1 or later and
add `PROTON_DISCORD_BRIDGE=1 %command%` to the game's launch options in Steam. Valve's Proton has no bridge. On the
Steam Deck, Discord must run as well (Desktop Mode, or the Flatpak added as a non-Steam game).

## How it works

- `mod/StellarBladeOnline/Scripts/online/presence/presence.lua` (`M.presence`): `main/pass.lua` ticks it every 250 ms.
  It works out the state from the link's status (`mode()`, `host()`, `crowd()`, `match()`, `lobby()`), the realm's
  state (online.mmo's `realm`), the modes' exports (Night Operation's `night`, `fishing`, `photohunt`, Survival
  Protocol's `sp_party`) and the three settings. It writes `sbo-presence.txt` when the state changes. It also writes
  it every 5 s, so the native part knows the module still runs.
- `online/presence/place.lua` is its copy of online.entry's `place.lua`: the realm's map hash to the region's name.
- `sbo-presence.txt`: a head line `presence 1`, then `key=value` lines: `session` (the Lua run's token from
  `sbo-session.txt`), `steam`, `discord`, `join`, `group` (the lobby id, `0` for none), `size`, `follow`, `details`,
  `state`, `start` (Unix seconds), `party` (`n/max`), `image`, `image_text`.
- `native/src/online/presence/presence.h` reads that file and drops a state 15 s old or from another Lua run.
  `keys.h` makes the three Steam keys SBO owns (`steam_player_group`, `steam_player_group_size`, `connect`) and
  finds the game's clear with a read-back every 2 s. `follow.h` reads `+sbo_follow <token>` joins. `discord.h` makes
  the frames of Discord's local RPC, the activity, its 128-byte text limit and a pace of one update per 15 s.
- SBO never calls `ClearRichPresence`: Stellar Blade's own `steam_display` stays. SBO removes a key of its own by
  setting it to an empty value.

Not built yet: the Windows part (the Steam calls, callback 337, the Discord pipe), the SBO server's follow token for
`+sbo_follow`, a guest's group (the link does not tell a guest her lobby's type yet) and the Steam group of a party
that enters a public match together.

## Tests

- `tests/lua/online/presence/presence_test.lua`: the state by mode, the settings, the file, its writes and
  `sbo presence`.
- `tests/lua/online/presence/off_test.lua`: a failure of this module at load turns this module off alone.
- `tests/lua/ui/kit/menu_lock_test.lua`: the three settings change in Online, the others do not.
- `tests/native/online/presence/presence_test.cpp`, `keys_test.cpp`, `follow_test.cpp`, `discord_test.cpp`: the
  file's parse, the Steam keys and the read-back, the follow token and the connect value's safety rules, the Discord
  frames, clamp, activity, pace and retry.
