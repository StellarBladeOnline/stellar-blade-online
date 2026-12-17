# Staff tools

The SBO staff (admins, senior moderators, moderators and junior moderators) act on players of the shared world from
the game. Every action goes through
sbo-api's staff routes (SBO-Server `docs/api.md`, "Staff routes"). The server checks her staff row and her role at each
request and writes each action into the moderation log with `"via":"game"`. The tools run in every build, against the
sign-in's server: `auth.stellarbladeonline.com` in a release, her own `sbo-api` on 127.0.0.1:8787 in the owner's local
test build (`tools/install.py --auth-local`).

Cases, appeals, the export and the erasure of a player's data and the staff list stay on the server console.

## Who sees the tools

The API token of a staff member carries a `stf` claim, `admin`, `senior`, `moderator` or `junior`, when she plays on
her own license. The claim shows the staff block and opens the `sbo gm` words. It grants nothing: the server reads her staff row again at
each request. Without the claim every `sbo gm` word but `sbo gm` itself answers "You are not staff on this account."
with no request sent.

## Ranks

The server holds each role's powers (SBO-Server `api/src/staff.ts`, the owner's answer of 2026-12-08). The game sends
every word to the server, which refuses a word the role does not hold.

| Role | From the game |
| --- | --- |
| `admin` | every word, the weather and the developer test words included |
| `senior` | profile, kick, warn, note, mute, ban of any length (permanent included), unban, name reset, teleport, watch |
| `moderator` | profile, kick, warn, note, mute, name reset, teleport, watch; no ban and no unban |
| `junior` | profile, kick, warn, note, mute of 1 hour at most, watch; no ban, unban, name reset or teleport |

## Commands

The slot is the roster slot of a player of her channel in the shared world. The staff block lists them.

- `sbo gm`: her role, as the server reads it. It signs in first when the game never did.
- `sbo gm who <slot>`: that player's SBO name and the sanctions in force. The server logs the look.
- `sbo gm kick <slot> <reason>`: closes her shared world session (`bye kicked`). On the Online save her game pauses
  under the sanction card, then goes back to the title ([SBO shared world](mmo.md#kicked-the-card-then-the-title)).
- `sbo gm mute <slot> 1h|24h|7d <rule> <reason>`: drops her chat lines for that time. A junior mutes for 1 hour. Her
  game shows the mute at once with its end, the reason, the rule and the case, signed "SBO staff"
  ([Announcements and notices](notices.md#the-chat-mute)).
- `sbo gm ban <slot> 24h|3d|7d|30d|permanent <rule> <reason>`: a play ban, for an admin or a senior.
- `sbo gm warn <slot> <rule> <reason>` and `sbo gm note <slot> <rule> <reason>`.
- `sbo gm unban <sanction id> <reason>`: lifts a sanction, for an admin or a senior.
- `sbo gm name reset <slot> <reason>`: her SBO name goes. She shows as `EVE #` and the last 4 digits of her SteamID
  until she picks another.
- `sbo gm weather <region> <kind> <minutes> [peak] <reason>` and `sbo gm weather end <id> <reason>`: admins only.
- `sbo gm tp <slot>` or `sbo gm tp <steamid>` (17 digits): her EVE goes to that player on her map. sbo-api moves
  her to the player's channel first when it differs (two staff seats over the channel's cap). A player on another map
  is not reached: the notice names that map's region and channel. The teleport does not change the hidden watch: the
  confirmation says whether it is on.
- `sbo gm watch on|off`: the hidden watch. The other players of her channel do not see her. Her chat is dropped. A
  change ends her session with `bye` and joins again with `"watch":true` (relay.md "watch").

A rule is a rule number such as `4.2`. A reason is 1 to 400 bytes of text: the rest of the line.

An action on a player runs only when the same command comes twice within 10 s. The first one names the player of that
slot: "kick slot 3 (Lyra): type the same command again within 10 s to confirm." `who` and `watch` run at once.

A teleport's answer is acted on once: only when it names her realm map and comes within 15 s of the ask. Outside a solo
area her EVE takes SB's spot warp (with its fade). In a solo area (SBO Xion, a Boss Challenge zone), where SB refuses
that warp, she is put there by `K2_TeleportTo`. A cutscene, photo mode, a menu, a fight, a load, another travel or a
travel under 10 s ago refuses it. She lands at the player's actor place: a player in the air or on the bike leaves her
to fall to the floor.

Each answer shows as a notice in the player's language: done with the server's lines, refused with the server's
reason, the world server did not answer, too many requests, not staff, no player in that slot, the server cannot be
reached. A request that got no answer may have gone through. The game never sends it again on its own: the notice
says to check the moderation log first.

A staff route wants a token at most 15 minutes old. On 401 `fresh_token` the game signs in again with a new Steam
ticket and sends the same request once more.

## Developer test words in Online

In Online the mod refuses its test words to every player (`main/lock.lua`'s `Lock.DEV`, listed in
[Online locks the settings](../players/settings.md#online-locks-the-settings)). A staff member with the server's `dev`
power can run them there. Only an admin has it. The owner gives it to a staff member by making her an admin in the
server's staff table: no new build is needed.

With the `stf` claim, `main/commands.lua` hands a test word to this module (the `staff_dev` export) instead of refusing
it. The native part posts `{"word":"<word with its arguments>"}` to sbo-api's `POST /v1/staff/dev`. The server writes
a `dev_word` row into the moderation log, then answers yes. The word runs once, through the runtime's `M.run_dev`,
when the answer names the same word within 30 s of the ask. Every other case leaves it refused: a refusal (her role
has no `dev` power), no answer, an unknown result, another request running or a later answer. The settings words,
`sbo bike tune`, `sbo scaling`, `sbo tiers` and the rules never take this path. In solo and Coop the test words run
at once, with no request.

## The staff block

The Online page's SBO category shows a Staff section with the `stf` claim only: her role, the hidden watch (left or
right turns it on or off) and one row a player of her channel, with her slot and SBO name. Select on a player asks her
profile. Select on the role asks `sbo gm`. The page has no text box: actions with a reason go through `sbo gm`.

## How it works

| File | What it holds |
| --- | --- |
| `mod/StellarBladeOnline/Scripts/online/staff/staff.lua` | `sbo gm`'s words as gm lines, the confirmations, the notices, the staff block, the test words' ask and run in Online |
| `mod/StellarBladeOnline/Scripts/main/lock.lua`, `main/commands.lua` | The test words (`Lock.DEV`) apart from the settings words; their path to `staff_dev` in Online and `M.run_dev` (shared pieces) |
| `mod/StellarBladeOnline/Scripts/online/staff/hash.lua` | online.staff's copy of `online/mmo/hash.lua`, to name a region |
| `mod/StellarBladeOnline/Scripts/online/group/travel.lua` | `travel.place`, the teleport's move (online.group owns it) |
| `mod/StellarBladeOnline/Scripts/online/staff/commands.lua` | `sbo gm`; `sbo staff` shows the `gm=` line |
| `native/src/online/staff/staff.h` | The `stf` claim, each staff route's request, every answer as one word, the one fresh sign-in, the status line |
| `native/src/online/staff/json.h` | online.staff's copy of `online/auth/json.h` |
| `native/src/glue/realm.h` | The requests' HTTPS thread with the API token, the roster's slots |

The status lines:

```
gm=<admin|senior|moderator|junior|-> note=<count>:<word> msg=<hex of the message or -> busy=<0|1>
gmr=<slot>:<hex of her name>,...      (staff only)
```

`sbo-link.log` gets a line for each request asked or refused (`gm act asked`, `gm refused: slot`) and each answer's
status (`gm: http 200`). It never holds the token.

## Tests

`tests/native/online/staff/staff_test.cpp` checks every request against `docs/api.md`, the refusals before a request,
every answer and the desk. `tests/lua/online/staff/staff_test.lua` checks the words, the confirmations, the notices,
the teleport's answer, the block and the test words' run on the server's yes alone. `tests/lua/main/lock_test.lua`
checks the test words through `main.lua` in Online and in solo. `tests/lua/online/group/travel_test.lua` checks
`travel.place`.
`tests/lua/online/staff/off_test.lua` checks that a failure of this module at load turns this module off alone.
