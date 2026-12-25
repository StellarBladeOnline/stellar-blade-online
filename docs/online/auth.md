# SBO sign-in

Public play in Stellar Blade Online needs a sign-in with the SBO server, `auth.stellarbladeonline.com`. Public play is
a Public Coop session, the Public tab of Find a session, a Public match lobby and Search in the
[SBO lobby](lobby.md#search), whichever mode it searches. Solo play never contacts the server. Neither do Friends
only, Invitation and Private Coop sessions, the Friends tab's search or a Private match (one that only a join code
opens).

Every build signs in, releases included. The owner's local test build (`tools/install.py --auth-local`, see
[Building](../dev/building.md)) only changes where the sign-in goes: `http://127.0.0.1:8787` in place of
`auth.stellarbladeonline.com` (`kEndpoint` in `native/src/online/auth/login.h`, picked by the CMake option
`SBO_AUTH_LOCAL`). The switch is `kSignIn` in `native/src/link/protocol.h`, `true` in every build. Set to `false`, it
brings back public play as it was before the sign-in: no contact with the server, no SBO peer proof sent or asked, the
status `auth=off 0 0 0`.

## When the mod signs in

The mod signs in when you do one of these without a valid sign-in:

- host a Public Coop session. Public is the default of Who can join on the
  [Create a session screen](../players/interface.md#create-a-session-screen), so Host a session signs in unless you
  pick Friends only, Invitation or Private;
- open the Public tab of [Find a session](../players/playing-with-a-friend.md#finding-a-session), or run
  `sbo list public`;
- join a Public Coop session or a Public match lobby, from a row, a Steam invite, the Friends tab or `sbo join`;
- start Search in the SBO lobby with free-for-all, score attack or Doro race picked, or run
  `sbo match search <mode>`.

The notice `Signing in to SBO for public play.` shows. The request waits for the sign-in, then goes on: the session is
hosted, the list searches or Search starts. Only the newest public request waits: a later host, join, list, match or
leave request drops it. A join waits in another way: you enter the lobby at once, then your game holds its first
message to the host until the sign-in ends. If the sign-in fails, you leave that lobby.

After `sbo off` no sign-in starts until the game restarts.

## What the mod sends

The mod asks Steam for a Web API ticket for the identity `sbo-auth` (`GetAuthTicketForWebApi`, SDK 1.59). It opens one
HTTPS connection to `auth.stellarbladeonline.com` on port 443. It reads the server's public keys there with
`GET /.well-known/jwks.json`, asks a file check challenge with `POST /v1/login/challenge` (see
[File check](#file-check)), then sends the ticket as lower-case hex in `POST /v1/login`:

```json
{"ticket":"<hex>","mod":"0.12.1","protocol":37,"steam_build":26123051,"stamp":"6ad8eff1","image":"15fa3000",
 "sbo_build":"v0.12.1-1549-gb7edb374",
 "integrity":{"nonce":"<64 hex>","dll":"<64 hex>","lua":"<64 hex>","paks":"<64 hex>"}}
```

The server asks Steam whose ticket it is. The mod cancels the ticket once the server has answered. `mod` is the x.y.z of
the mod's version, `protocol` the link's protocol, `steam_build` Steam's build of the game, `stamp` and `image` the
game exe's TimeDateStamp and SizeOfImage as `%08x`, `sbo_build` the mod's whole version (`git describe`). The server's
version gate reads the first five (SBO-Server `docs/api.md`, "Version gate"). `integrity` is left out when the server
has no challenge route (404) or a file of SBO could not be read. Any other failed challenge (no answer, 429, 5xx, a body
that is no challenge) posts no login: the sign-in fails with no answer and waits its retry time. So a full challenge
limit never makes an honest install sign in without its nonce.

The request carries nothing else of yours: no save, no setting, no Steam name. Its User-Agent is
`SBO/<mod version>`. The server sees the PC's IP address, as any web server does. WinHTTP uses Windows' proxy
settings.

## File check

The SBO server signs in only a build it knows: its copy of each build's files comes from `sbo-admin builds add`
(SBO-Server `docs/operations.md`). The owner's test builds get there with `tools/install.py --build-copy <dir>`, which
writes the build in the release zip's layout.

1. At each sign-in and renewal the mod hashes its DLL and the Lua files that `sbo-files.txt` names, with SHA-256.
   `sbo-files.txt` lies in the mod folder. `tools/install.py` writes it in every install and every zip: one path a line,
   every file of the package. Only its `Scripts/` paths that end in `.lua` count, sorted by bytes. A `.lua` file it does
   not name stays out of the hash: a file an older build left, or one written in game.
2. At sign-in the mod posts `{"sbo_build":"<version>"}` to `/v1/login/challenge`. The answer holds a one-time nonce
   (64 hex digits) and up to 16 ranges of SBO's paks (`{"path","offset"}`). The mod refuses a challenge with more than
   16 ranges, or a path that is not under `SB/Content/Paks/~mods/`, holds `..`, a backslash or a colon, or is longer
   than 200 bytes.
3. It reads at most 64 KiB at each range and adds the nonce to each hash:
   - `dll`: the DLL's bytes, then the nonce as 32 raw bytes;
   - `lua`: for each listed file, its path, a NUL, its size in decimal, a NUL, its bytes (a missing file: size 0, no
     bytes); then the nonce;
   - `paks`: for each range, its path, a NUL, the offset, a NUL, the count of bytes read, a NUL, the bytes; then the
     nonce.
4. A 403 `challenge_expired` (the nonce was used, older than 60 s or unknown after a server restart) asks one new
   challenge and posts the login again.

The hashes of the DLL and of the Lua files are made from the bytes on disk at each sign-in and renewal, so a Lua file
changed after the game started still shows. A new Lua load (Ctrl+R) drops the sign-in in every mode and leaves the
shared world. When a sign-in was held or under way, a new one starts at once on its own, in solo and Coop too: a new
challenge, the hashes of the files on disk at that time. A failure the server did not decide (no answer, an error) tries
again after the usual wait (30 s, doubled up to 15 min). A refusal (ban, file check, version) ends it. Ctrl+R keeps
working in every mode. A Public Coop session gets the new proof. The shared world and the Online flow's calls go on once
it holds.

The check stops an old install, an edited Lua file or a changed pak. It cannot stop an edited DLL that answers with the
hash states of the clean files: the server's grants and its checks of the shared world stay the lock.

## Version gate

With a release manifest held, the server refuses an older mod with 403 `update_required` and the version to install.
The mod drops its proof and token and shows `SBO <version> is out. Update SBO to play Online. Friends only and
Invitation sessions still work.` A file check refusal is 403 `integrity` with the parts that differ and the newest build
the server knows. The mod shows `SBO's files differ from version <version>. Reinstall SBO to play Online. Friends only
and Invitation sessions still work.` Both retry like a server that does not answer.

## What the mod keeps

A sign-in gives two credentials, both signed by the server with ES256 and valid for 12 h:

- the API token (audience `sbo-api`), for calls to the server. This version makes none. The token never goes to
  another player;
- the peer proof (audience `sbo-peer`), at most 512 bytes, which other players check. It names your SteamID. It gives
  no right on the server, so a copied proof lets nobody act as you there.

Both stay in the game's memory. They never go into a file, a log line, `sbo-status.txt` or Lua.
`tests/tools/auth_secrets_scan_test.py` checks this in `native/src/glue/steam.cpp`, `native/src/glue/auth.h`,
`native/src/glue/crash.h`, `native/src/online/auth/` and `native/src/link/`: no log, file or notice call there names the
ticket, the token or a proof. A game restart forgets them: the next public request signs in again.

While you stay in public play (in a Public Coop session or a Public match lobby, as host or guest, or with a public
request waiting), the mod signs in again 30 min before the proof ends. Outside public play it does not renew.

The mod checks its own proof before it uses it: the signature must verify with the server's keys. The keys come from the
JWKS fetched at each sign-in. A slot holds one key built into the mod, used only while no JWKS fetch of this game run
gave a key. Once one did, a key the server took out of its JWKS is trusted no more, the built-in one included. The slot
is empty in this version, so a sign-in whose JWKS fetch fails cannot check its proof (see [Building:
Releases](../dev/building.md#releases)). A proof that does not verify counts as no answer from the server.

Proofs are judged on the server's clock: the PC's clock plus the difference between the issue time (`iat`) of your own
proof and the PC's clock when it came. A PC clock hours off still accepts valid proofs. A proof is valid from 60 s
before its `iat` to 60 s after its end.

## What other players see

- The host of a Public Coop session or a Public match lobby writes her proof in the lobby key `sbo_proof`. When a
  Public match lobby changes owner, the new owner writes hers.
- A joiner checks the host's proof right before her first message to the host. It must verify with the server's keys,
  name the SteamID of the lobby's owner and be within its 12 h. A host whose proof fails is left before any message. In
  a quick match, Search leaves that lobby and searches again.
- The joiner sends her own proof in that first message, the hello. The host checks it with the joiner's SteamID. A
  joiner whose proof fails is refused. She sees `<host> refused the link: this public session needs a valid SBO
  sign-in`.
- A Public Coop session holds up to 4 players. Each guest proves herself to the host only. The host's `let` line
  names the members it let in, all of them past its check, so guests greet each other with hellos of five fields and
  check no proof.
- A Public match lobby holds up to 8 players. Every guest greets every member. Each of her hellos carries her proof.
  She sends none of them before the host's proof passed. A guest checks another guest's proof at that guest's first
  hello. A guest whose proof fails is refused: that guest never links with her while the lobby lasts.
- The Public tab hides a session whose `sbo_proof` does not pass the check for the SteamID in its `sbo_owner`. The
  Friends tab checks none.
- A running Coop session or match is never checked again. A proof that ends or a ban that lands while you play
  changes nothing until the next join.

If the host's proof ends while she hosts (every renewal failed), `sbo_proof` becomes empty. New joiners then leave
before any message. The players already in the session stay.

## A proof signed with a newer key

The server can change its signing key. During the change its JWKS lists the new key and the previous one. A proof whose
key id (`kid`) is not among the mod's keys waits for one new JWKS fetch before it is judged. The mod fetches the keys
for that reason at most once each 10 min. Meanwhile the host leaves that hello unanswered (the joiner's game sends it
again each 10 s) and a joiner holds her hello to the host. If the key is still missing after the fetch, the proof
fails.

## Bans

The server refuses a banned account's sign-in with HTTP 403 and the error `banned`. The mod drops its proof and token at
once and shows `SBO has banned this account from public play: <reason>`, with the server's reason cut to 60 bytes, or
`no reason given`. The ban takes effect at the account's next sign-in. A proof given before the ban stays valid until
its end, so other games accept it for at most 12 h after the ban. Solo play and Friends only, Invitation and Private
Coop sessions are not affected.

Since realm wire 8 the 403 also carries the sanction card (`card`: kind, reason, rule, case, until, appeal). The mod
reads it with the same rules as the realm's card (`online/auth/card.h`, its copy of `online/mmo/card.h`). A card of
kind `kick` or one that breaks a rule is dropped. The login keeps the last card and counts them on a line of its own:

```
acard=0
acard=<n> <kind> <appeal 0|1> <until ms> <case> <rule as hex or -> <reason as hex or ->
```

online.notices shows each new card once on SB's popup, with no pause and no dim (see
[Announcements and notices](notices.md#the-sanction-card)).

After a refusal for a ban the next sign-in waits the usual retry time, unless a call of the Online flow waits for a
token (`online/entry/api.h`): then the mod signs in again at once. So her next Online entry and Try again on the title
always ask the server, which answers with the card again or with a new token once the ban is lifted. Lua stops its
other calls while online.entry holds a ban ([Online entry](entry.md#bans)), so only her own Online entry signs in
again.

A license borrower's 403 holds the server's fixed English text as its `reason` and a card of kind `ban_owner`. The mod
drops that reason: the `auth=` line carries none. `online/auth/auth.lua` sees the `acard=` card's kind and shows the
card's `owner_body` in the player's language (`The owner of the Steam license you play on is banned from Online.`) in
place of the banned notice. The account itself is not banned. online.entry's banned pane at the title does the same.

## When the server does not answer

A sign-in lasts 12 h, so a short outage stops nobody who signed in before it. A failure other than a ban keeps a proof
that is still valid. Once that proof ends, a public request shows the notice that the server does not answer. Solo play,
the Friends tab's search and Friends only, Invitation and Private Coop sessions work as always.

These count as no answer: no connection, a timeout, an answer over 64 KiB, an answer the mod cannot read, any HTTP
status other than 200 or the ban, a proof that does not verify, no ticket from Steam within 10 s or a ticket Steam
refused. WinHTTP's timeouts are 10 s to resolve the name, 10 s to connect, 10 s to send and 15 s to receive.
The mod never follows a redirect: a 3xx answer counts as no answer, so the ticket never goes to another host. A
sign-in or a fetch of the keys starts no read of an answer 60 s after it began: an answer still coming in by then
counts as no answer.

After a failure the next sign-in waits 30 s. Each further failure doubles the wait, up to 15 min. A sign-in that works
resets it. A public request made during the wait without a valid proof is refused with the notice of the last outcome.

## Notices

Every language table in `mod/StellarBladeOnline/Scripts/ui/text/` has these notices under `auth`. The English ones:

| When | Notice |
| --- | --- |
| A sign-in starts | `Signing in to SBO for public play.` |
| The sign-in worked | `Signed in to SBO: public play is open.` |
| The account is banned | `SBO has banned this account from public play: <reason>` |
| The owner of the Steam license she plays on is banned | `The owner of the Steam license you play on is banned from Online.` (the `card` table's `owner_body`) |
| The last sign-in got no answer | `The SBO server does not answer: public play stays closed until it does. Friends only and Invitation sessions still work.` |
| The proof ended while the next sign-in waits | `Your SBO sign-in expired: public play stays closed until the server answers. Friends only and Invitation sessions still work.` |
| You left a host whose proof failed | `Could not join: that public session's host has no valid SBO sign-in.` |
| As host, you refused a joiner whose proof failed | `A player without a valid SBO sign-in was refused.` |
| The server refused SBO's files | `SBO's files differ from version <version>. Reinstall SBO to play Online. Friends only and Invitation sessions still work.` |
| The server's version gate refused this SBO | `SBO <version> is out. Update SBO to play Online. Friends only and Invitation sessions still work.` |

The signing notice shows only when no outcome has shown since the state was last `off`, so renewals and retries show
none. Each outcome shows when it differs from the last one shown. A public request refused while the account is
banned, the server does not answer, the proof expired or the server refused the files or the version shows that notice
again.

The first two notices wait while a screen of the [Online entry](entry.md) or its loading screen is up. They would
show beside the character list. Once the entry's screens are gone, the notice of the state at that time shows. The
other notices show at once.

## How it works

The module is `online.auth` (see [Structure](../dev/structure.md)):

| File | Holds |
| --- | --- |
| `native/src/online/auth/ticket.h` | The Steam Web API ticket's facts: callback 168, the flat call names, the 2560-byte ticket, the identity `sbo-auth` |
| `native/src/online/auth/json.h` | The JSON reader for the server's answers and base64url, with a 64 KiB cap |
| `native/src/online/auth/jwt.h` | The proof's parser and claim checks, the JWKS reader, the key id lookup |
| `native/src/online/auth/keys.h` | The built-in key slot and the key ring |
| `native/src/online/auth/login.h` | The endpoint, the login's state, renewal and retry waits, the server's answers, the drop at a new Lua load with the sign-in again after it, the gate on public requests with the release of a held one, the wait for an unknown kid, the status line |
| `native/src/online/auth/integrity.h` | The file check: the challenge's checks, the framing of the three hashes, the login body with the version gate's fields |
| `native/src/glue/auth.h` | WinHTTP on a thread of its own for each job (no redirect followed, 60 s of reads at most), the ES256 check and the file check's SHA-256 with CNG (bcrypt) |
| `native/src/glue/steam.cpp` | The login's pass on the Steam worker (run right before the link's tick) with the link's proof checker, the hashes made at each sign-in |
| `native/src/link/core/proofs.inc` | The proofs in the link: `sbo_proof`, the hello's proof, the hold of a joiner's hello |
| `mod/StellarBladeOnline/Scripts/online/auth/` | The status line turned into notices |

The headers under `native/src/online/auth/` make no Windows call and build on Linux for their tests. The link carries
proofs as opaque text and asks the glue's checker, which answers pass, fail or wait. With no checker set, every proof
fails. The hello's sixth field and `sbo_proof` came with protocol 33 (see
[The Steam link: Handshake](steam-link-internals.md#handshake)). Protocol 34 raised a proof's cap from 440 to 512
characters, as SBO-Server's `docs/api.md` sets it: a proof carries her SBO name in its `nam` claim, 433 characters with
a name of 48 bytes. A hello may then be 577 bytes (`kMaxHello`), every other message 512.

In a Public lobby the link shows the SBO name of a proof that passed in place of the Steam name: the host sees each
joiner's, a joiner sees the host's, every member of a Public match lobby sees the others'. A guest of a Public online
session holds no other guest's proof, so she sees the other guests' Steam names. The host of a Public Coop session
writes her SBO name in `sbo_host`. The Public tab of Find a session shows the name from each row's proof. Friends only
and Invitation sessions keep Steam names.

The native part writes one line to `sbo-status.txt`:

```
auth=<state> <asks refused> <bad hosts> <players refused>[ <ban reason or version>]
```

The state is `off`, `signing`, `ok`, `banned`, `unreachable`, `expired`, `integrity` or `update`. The first count is the public requests
refused, plus the joins left because the sign-in failed. The second is the hosts left because their proof failed, the
third the joiners this game refused as host, plus the other guests of a Public match lobby whose proof failed. The ban
reason follows `banned`, the version `integrity` and `update`, each cleaned and cut to 60 bytes. A ban with a card of
kind `ban_owner` has no reason on the line. `online/auth/auth.lua` reads the line every 250 ms and shows
a notice for each change.

`sbo-link.log` names each step without the ticket, the token or the proof: `signed in until <UTC time>`,
`sign-in failed: <cause>` (the server's error word cut to 40 bytes, `http <status>`, `no answer`,
`proof did not verify` or a Steam cause), `sign-in refused: banned`, `sign-in refused: SBO's files differ from
<version> (<parts>)`, `sign-in refused: update SBO to <version>`, `public request refused: <state>`,
`held public request dropped`, `keys fetched again: <n> keys` and `keys not fetched: http <status>`. The file check
adds `sign-in check: DLL hashed, <n> Lua files of sbo-files.txt hashed (<bytes> bytes, <n> missing)` and
`sign-in check: <n> pak ranges` (or `no challenge (http 404)`, or `no challenge (<cause>), no login posted`) at
each sign-in, `new Lua load: the SBO sign-in dropped`, `sign-in again after the new Lua load` and `sign-in dropped:
it started before the new Lua load`.
