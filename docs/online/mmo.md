# SBO shared world

The shared world puts players of one map in channels on the SBO server's relay, `sbo-world`. It needs the SBO sign-in,
which every build has (see [SBO sign-in](auth.md)). A release talks to `auth.stellarbladeonline.com`. The owner's local
test build (`tools/install.py --auth-local`) talks to her own `sbo-api` on 127.0.0.1:8787. Other players of her channel
fill the realm's body slots (see Realm bodies).

The server side is SBO-Server's `docs/relay.md` (realm wire revision 9) with `docs/api.md` for SBO names. The mod's
code is written from those pages.

The realm wire number (`kRealmWire` in `native/src/online/mmo/wire.h`) is separate from the link protocol. Wire 6 adds
her lean, her turn roll and up to four older action records to `presence` and to `mid` entries. Wire 7 keeps wire 6's
layout as it is and adds the relay's `announce` message (see Announcements from the server). Wire 8 keeps wire 7's
layout as it is. The `bye` the relay sends with the reason `kicked` carries the sanction card (see The sanction card).
The relay's `mute` and `mute_end` bring her chat mute at once (see The chat mute). Wire 9 keeps wire 8's layout as it
is except the relay's `chat`. Both `chat` kinds take the scope 2, `global`. The relay's `chat` carries the sender's
name after her SteamID (see Chat below). The SBO server answers a join of another wire with 426 `old_wire`, which
shows the update notice. A wire 9 game and a wire 8 server refuse each other in the same way.

## Commands

- `sbo realm on` joins the shared world on the current map. The game signs in to SBO first when it holds no valid
  sign-in. A build without the sign-in refuses it on screen and with `realm on refused` in `sbo-link.log`.
- `sbo realm off` leaves it. The game sends `bye` three times, so the relay frees the seat at once.
- `sbo realm` or `sbo realm status` shows the native part's `realm=` line.
- `sbo realm with <steamid>` adds that SteamID to the members her join lists. `sbo realm with off` drops it. It is
  for the one-PC group test with a member bot (`sbo-world-bots --host <her steamid>`). A build without the sign-in
  refuses it.
- `sbo realm probe on` logs what the realm sender reads of her EVE into `sbo-link.log`: each action record, each
  clip or show name missing from the tables and one counter line a second (`realm act:` and `realm probe:` lines).
  The status gets a `realm_acts` counter line. `sbo realm probe off` stops the log. It is refused after `sbo off`.
- `sbo realm mirror <0-18>` feeds her own sender into the realm's body slot 191, 3 m to her right: look 0 is EVE in
  her outfit, 1 to 18 a roster body. It needs no sign-in and no session. The native part writes the drawn slots to
  `sbo-realm-bodies.txt` (`gen <n>`, then one `b <slot> <f|s> <who> <look> <outfit hex> <name hex|-> <gear>` line a
  slot), at most twice a second. `sbo realm mirror off` empties the slot. The mirror takes `realm at`'s state bits,
  gun stance and gun shots as her presence does, so her bike, her rifle and her shots show on it.
- `sbo realm bench <0-64> [full|simple|mix]` puts that many test bodies in slots 192 to 255 on a ring around her,
  with or without a session, with one `realm bench:` line a second of frame times in `sbo-link.log`.
  `sbo realm benchset <word> <value>` changes one bench setting until `sbo realm bench off`. The words are on
  [Realm bodies for modders](realm-bodies.md#debug-words).

## Realm bodies

[Realm bodies for modders](realm-bodies.md) gives the wire records, the events, the rates, the body build and how to
add a move or a character.

Each realm slot the native part draws becomes a plain actor built by Lua (`online/mmo/bodies/bodies.lua`): look 0 is
EVE built from the outfit record with SB's own tables (`ItemTable`, `EquipmentTable`, `EquipmentMaterialTable`),
looks 1 to 18 are the roster rows copied in `online/mmo/bodies/looks.lua` (`python3 -I tools/realm_tables.py looks`
writes it). An unknown look or a body mesh that does not load gives EVE's base suit and one log line. Each body runs
the realm AnimBP `SBO_Realm_AnimBP` of the realm pak `zSBO_Realm_P` (`tools/realm/README.md`) with shadows and URO on.
Without that pak every body is single-node (SB's locomotion blend space, one log line). Lua writes
`sbo-realm-display.txt` (`gen <n>`, `body <slot> <who> <actor> <mesh> <anim> <f|s|n> [a]`, `clip <id> <object>`,
objects as addresses; with the AnimBP also `vars` with its variable offsets read through reflection, `fn play|stop`
with the two montage UFunctions and `slot 0|1` with the FNames `DefaultSlot` and `UpperSlot`) and asks
`realm display <gen>`. It sends `realm view <bits>` when her photo mode (1) or an SB solo area (2) changes. Bit 4,
inside an interior, is not sent yet: no module says when EVE is inside an SBO Xion room. A slot of the far set is a
simple body on the same actor: single-node on the locomotion blend space, no shadow, the last LOD on every mesh, no
hair AnimBP, no earrings or face accessory, the post-process AnimBP off, no moves. Its speed comes from its two newest
places in steps of 0, 150, 300, 500 and 700 cm/s. A full body with a name gets a name tag while it is drawn and
under 30 m from her camera; `realm_frame` (run by `main/frame.lua`) turns the tags to the camera each frame. The gear
number of each `b` line adds pieces on the same actor (no rebuild): 1 EVE's sword `LightSword1` at the hand socket
`Weapon` while the slot is in combat or plays a move (a clip or show record other than gun mode's shot or reload clip),
2 gun mode's rifle there while its animation byte has the rifle bit, 4 SB's bike under it while its state has the bike
bit. The bike leaves out the weapons and the rifle the sword. A simple body draws the bike only. Each mesh loads the
first time a body wants it. One that does not load gives one log line. The native part checks each object against the
object array, places each root 100 ms late (a far body 500 ms late) and
hides the bodies in her cutscene, her photo mode and SB solo areas. A stranger marked interior (state bit 7) hides
while she is not inside. On an AnimBP body it writes
`Speed`, `Direction`, `Mode`, `Sprint`, `Battle`, `LockOn`, `Rifle` and `JumpKind` each frame and plays each move as a
dynamic montage (`PlaySlotAnimationAsDynamicMontage` through `ProcessEvent`, blend in 100 ms, out 150 ms); a stop is
`Montage_Stop` with 150 ms, a jump sets `JumpKind` for 250 ms. A single-node body replays the moves with SB's
single-node calls. Its status line `realm_bodies` gives `slots`, `drawn`, `full`, `simple`, `audible`, `plays`, `skipped`, `gate`
(notifies swallowed), `refused` (display objects that failed the check, each once a game run with a
`realm bodies: refused` log line that names it and why), `hooks`, `fx` (show keys started), `fx_capped`,
`fx_missing` (keys whose asset or socket was not loaded yet), `steps` (footsteps played), `steps_capped`, `abp_set`
and `abp_wait` (bodies whose realm AnimBP variables were written, bodies that waited for their anim instance, each
counted once until the body is rebuilt), `abp_calls` (montage calls), `rb_late`,
`rb_gap`, `rb_need` (clip ids Lua loads next) and `rb_fx` (show asset indexes Lua loads next). Lua sweeps the actors
listed in `sbo-realm-actors.txt` after a Lua reload.

Sounds and effects play for the audible set only: the nearest 8 full bodies within 30 m of her, none while the bodies
hide. When a show's first clip starts on such a body (a show with no clip: at its record's time), the native part
starts the show's sound, Niagara and trail keys of `shows_table.h` at their times (`online/mmo/bodies/showkeys.h`):
`SpawnSoundAttached` and `SpawnSystemAttached` on the body mesh at the key's socket, a trail through
`SpawnEmitterAttached` on the body's sword, then `BeginTrails` between its two sockets and `EndTrails` at the key's
end. Keys aimed at the weapon also go on the sword; with no sword
shown they are skipped. A key more than 100 ms late is dropped. Caps: 16 keys a second a body, 4 spawns a frame, 8
trails at once. A body that leaves the set drops its waiting keys and ends its trails. For this Lua adds to
`sbo-realm-display.txt` the five UFunctions (`fn sound|system|emitter|begin|end`), the two default objects the static
ones run on (`cdo gameplay|niagara`), each socket name of `shows.lua` as an FName (`sock <index> <FName index>
<number>`), each body's sword while shown (`weapon <slot> <component>`) and each show asset the native part asked in
`rb_fx` (`asset <index> <object>`, one loaded a pass). The first show that needs an asset plays without that key.
SB's own footstep notify needs an SBCharacter owner, so the notify gate passes each footstep of an audible body to the
native part, which plays the sounds of her own EVE's footstep set for that key and her last surface (surface 0 when
hers has no record), 32 a second for all bodies (`online/mmo/bodies/footstep.h`). Known limits: a sound key that does
not follow its socket still follows it; a Niagara key's scale stays 1; the 31 clips with SB's held sound notify state
(ladder slide, wall run) play those sounds on any full body.

- `sbo name` asks her SBO name from the server. `sbo name <pseudo>` checks the name first (`PUT /v1/me/name` with
  `"check":true`, nothing stored), then sets it. The answer comes as a notice in the player's language. A name over 48
  bytes is refused before any request. Spaces stay: `sbo name Ana Lia` asks for `Ana Lia`. A build without the
  sign-in refuses it.

While realm is on, a map change leaves the session and joins the new map's region.

## SBO names

Other players in the shared world see her SBO name, never her Steam name. The game sends an empty name in `hello`.
sbo-api gives the relay her name at each join (`n=`). After a change, a staff reset or a grant the relay sends a new
`roster_add` for her slot: `sbo-link.log` writes `realm roster rename: slot n`. The log names the slot only, never
the player.

The rules of a name are the server's (api.md "SBO names"). Every refusal has its own words: the length, a character
SBO names do not take, two alphabets mixed, the digits, the separators, reserved, not allowed, a name sanction, taken,
too soon (with the day of her next change), too many requests. The game shows the server's word only: it never says
which list matched.

A first join without a name answers 428 `name_required`. The realm closes with the notice "Choose an SBO name to join
the shared world". Once `sbo name <pseudo>` sets a name, the game joins once more on its own. While no character is
stored, this answer also counts as an Online arrival: the character creator opens on its Identity tab.

## Her character

The SBO server keeps the character she picked in the [character creator](../characters/characters.md): `eve` or a
roster id, never an asset path. The game reads it with `GET /v1/me/character` and sets it with
`PUT /v1/me/character`, with the API token of the sign-in. A build without the sign-in refuses both. The creator asks
the stored character once per sign-in and sends the pick at Confirm.

Lua asks the native part through `online.mmo`'s `realm` export:

| Lua | Request line | Does |
| --- | --- | --- |
| `realm.name_check(text)` | `realm name check <hex>` | Checks a name alone (`PUT /v1/me/name` with `"check":true`). The `name=` line's word is `free` when no one holds it. Nothing is set |
| `realm.character()` | `realm character` | Asks her stored character |
| `realm.character(id)` | `realm character <id>` | Sets it. An id is 1 to 32 bytes of a-z, 0-9 and `_`. Lua refuses any other id before the request |
| `realm.character_state()` | none | The `chr=` line read: state, id, note, word, busy |
| `realm.name_state()` | none | The `name=` line read |
| `realm.look(n)` | `realm look <n>` | Keeps the look for `hello` and `presence`, sends `profile` on a change while seated. A whole number from 0 to 4294967295. It needs no sign-in |

One character call runs at a time. A second one is refused while the first runs.

| Answer | Word on the `chr=` line |
| --- | --- |
| 200 to the GET | `shown`, with the state `none` (never picked) or `set` and the id |
| 200 to the PUT | `set`, with the id |
| 400 `character_unknown` | `character_unknown` (an id the server does not list) |
| Any other 400 | `bad_request` |
| 401 | none the first time: one new sign-in, then the same call once more. A second 401 gives `refused` |
| 429 | `rate_limited` |
| 404, a 5xx, no answer, a 200 the game cannot read | `unreachable`. The stored state and id stay as they were |

`sbo-link.log` gets one line for each answer, for example `realm character: http 404, the server has no character
route: unreachable` from a server older than the route.

The Online page shows her name in the SBO category, section SBO name. Select reads it again from the server. The page
has no text box: she types the name with `sbo name` in the console. Until she selects the row or types `sbo name`,
the row shows "Not read yet". The character creator's Identity tab has a text box for the name
([Characters](../characters/characters.md#identity)). It checks the name alone first (`realm name check`), then sets
it at Confirm.

## What the game sends

- The join over HTTPS, `POST /v1/realm/join` with the API token of the sign-in. Its body names the map's hash as
  `region`, the link protocol, the mod's x.y.z version and the game build. A solo player names herself as host with no
  members. The host of a Coop session lists her members past the handshake, 7 at most. A member names her host and
  lists none. A match lobby is no group. When the group changes while realm is on, the game leaves the session and
  joins again with the new group. A member whose host has no seat yet gets 409 and tries again every 7 s.
- Over UDP, sealed with AES-128-GCM and the join's key: `hello` with an empty name, then `presence` 10 times a second,
  `ping` every 2 s and `ack` for each reliable message. `presence` (43 to 63 bytes) carries the map's hash, EVE's
  place in centimetres, her yaw, her velocity, the state flags, the animation class and her newest action record
  (wire 4), then her lean, her turn roll and up to four older records younger than 500 ms (wire 6, see Realm bodies).
  While the realm sender runs on the game thread, the place, the velocity, the native state bits, the animation class
  and the records come from its latest state. A latest state older than 500 ms (a load, a fault) gives way to
  `realm at`'s place. Lua asks `realm at` when its words change, once more at the next 250 ms pass (her stop, no
  speed), at once after a `realm map` and at least once a second. Lua's state bits of `realm at` (photo, bike, menu,
  passage, interior) are added to it. Its gun stance (the rifle out) sets the rifle bit and the aim mode (air, swim,
  glide, climb and interaction keep theirs).
  Its newest gun shot is a record too: one `aseq` counts over the game thread's records and the shots. Each new one
  of either gets the next `aseq` in the order they were seen. One seen before the newest record already sent is
  dropped and counted in `lost=`. Lua reads gun mode's `gunshot` export once a frame: a count
  that changed keeps the clip's id (`P_Eve_GunNikke_Shoot` or `P_Eve_GunNikke_Reload`) and the time, sent once as
  `<id>,<ms since>` in the next `realm at`, so the replay starts as late as the shot did. While the stance holds, the
  game thread drops SB's NIKKE shot show (`P_Eve_GunNikke_ShootSlug1`) its show hook sees, so each shot is sent once.
- The look and the outfit: `hello` and `presence` carry the worn character's look number (`characters/roster.lua`'s
  `look`, 0 for EVE). Lua gives it with `realm look <n>` at each change of the worn character. `hello` and `profile`
  carry her 24-byte outfit record (`realm outfit`) while she plays EVE, else version 1 and zeros. A change of either
  after the first `hello` sends one `profile` (0x43) with an empty name, inside `rel`, after the `welcome`. The relay
  takes one a second, counted from the last one it took: the next one goes 1 s after the relay's ack of the last one.
  A later change waits. The one sent then holds the newest values. The same value sends nothing.
- Other players: `roster_add` gives each slot's SteamID, look, outfit record and name. `mid` entries (34 to 54 bytes, 10
  a second, at most 35 a batch) and `far` entries (10 bytes, 2 a second, at most 119 a batch) give each slot's place and
  state. A slot is a full body while it is in one of the last three mid sets, a simple body while it is in the far set
  only. Each slot keeps its newest action record with the older ones of its entry: a record is newer when its `aseq` is
  ahead by 1 to 127 modulo 256. The `aseq` is forgotten when another SteamID takes the slot, at `roster_remove` and when
  the slot comes back into the mid set. A `roster_add` for the same SteamID keeps it, so her last move does not play
  again. The viewer checks the relay's bytes again: a mid or far entry with state bits 8 to 15, animation bits 6 and 7
  or action bits 12 to 15 set is left out, a malformed outfit record counts as version 1 and zeros. Both count in
  `bad=`. `gap=` counts the moves a jump of `aseq` skipped that the entry's older records did not cover.
- The game's reliable messages (`rel`) are numbered from 0, with at most 64 in flight. Each one is sent again after
  500 ms, with the wait doubled at each resend. An ack that frees one sets the wait back to 500 ms. With no ack 8 s
  after the fifth send, the game sends `bye lost` three times and joins again after the backoff.
- Her declared moves (wire 5): `travel` (0x46, inside `rel`, 15 bytes) tells the relay's referee that EVE is about to
  jump, so it counts no teleport. It carries a kind (1 warp, 2 respawn, 3 load, 4 put, 5 sp), whether a target
  follows and the target's x, y and z in cm. A target beyond 1,048,576 cm on an axis goes out as no target. The
  declarations come from:
  - SB's warp start `FUN_141cdfe70`: while the realm is on, a detour on it declares each warp SB accepted (`warp`).
    A camp travel names a camp and goes out with no target. So does a warp whose place is all zero. Every other warp
    (SB's position warps, SBO's own spot warp) goes out with its place. The detour's bytes go back when the realm is off, at `sbo off` and after its
    first fault.
  - The world's camp process type (world +0x1c4): a rise to 2, the death screen's respawn request, declares
    `respawn` with no target.
  - A session opened on another map than the last one declares `load` first.
  - Lua: SBO Xion's put (the recovery and the Tetrapod door), the move onto her parked bike (`put` with the target)
    and each map load of the title's Online flow (`load`), through online.mmo's `realm_travel` export
    (`realm travel <kind> [<x> <y> <z>]`). Nothing is asked while the realm is off. `sbo realm travel` is refused
    from the console in Online.
  A declaration made with no live session is logged as not declared. The staff teleport (`sbo gm tp`) is declared
  by sbo-api. A `load` names no target. The relay records it. How the SBO server judges a move is its own rule,
  kept in the server's private docs. Most of the Online flow's loads come before the realm turns on in SBO Xion, so
  they are logged as not declared.
- Chat: a line typed in Online goes as `chat` (0x41, inside `rel`): the scope (0 say, 2 global), then the text as a
  length byte and 1 to 200 bytes. A say line reaches the players of her region and channel within 60 m. A global line
  reaches every player the server welcomed, in every region and channel. The mod sends no channel line (scope 1). Lua
  writes the line to `sbo-say.txt` after a tab and its scope (`\tsay <text>`, or `\tglobal <id> <text>` with Lua's
  number of the line), so the native part sends it to the realm only, never on the Steam link. It goes after the
  `welcome`, one a second at most with four waiting, under the relay's chat limit (1 a second, burst 5). Lua hands
  realm lines on at that rate too. Lines typed faster wait in Lua, where a fifth one stays in the box. A line typed
  before the `welcome`, after the end or with four waiting is refused. Lua then marks it not sent. A global line also
  meets the relay's slowmode (wire 9): one per player every N seconds, with no burst. N comes in the `welcome`
  (`slowmode_s`, 0 to 3600, 0 is off). Staff change it live with `notice` `slowmode` (code 11). The native part hands
  each value to Lua as `slowmode <n>` in `sbo-chat.txt`. Lua counts N from the global line she typed. The chat box
  shows the seconds left and keeps a global line typed sooner. The native part holds a global line at the front of
  its queue while the last one waits for its ack, then until N s minus the relay's grace of 1 s after that ack. The
  relay took the last line before its ack left. So jitter, resends and the lines ahead in the queue never bring two
  global lines closer than the relay allows. A line the relay still refuses (a staff change not heard yet) gets
  `notice` `slowed` (code 10) with the seconds she waits and `chat_rel`, the number of the game's `rel` that held the
  line. The native part keeps the `rel` number and Lua's id of its last 128 global lines. It hands the notice to Lua
  as `slowed <s> <id>` with the id of the line in that `rel`, also when the notice comes after later lines left. A
  `rel` it no longer keeps gives id 0. Lua marks the line with that id not sent with those seconds and starts the
  countdown from them. Both lines carry numbers only. A staff
  session gets 0 in the `welcome` and in each live change, so its global lines never wait. The relay's
  `chat`
  (0x55, wire 9) holds the scope, the sender's SteamID, her name (`name_len` 0 to 48, then the bytes) and the line.
  Its lines go to `sbo-chat.txt` as `realm <say|channel|global> <name>\t<text>`. The name is the one the relay's
  `chat` carries, the same as her `roster_add` name, so a global line from another channel or map names its sender
  too. An empty name falls back to her roster name, else `#` and the last 4 digits of her SteamID. A channel line can
  still come from the server's test bots. The feed shows it without a mark. The relay never sends a player her own
  line back.

EVE's place also comes from Lua every 250 ms (`K2_GetActorLocation` and `K2_GetActorRotation`): `presence` uses it while
the realm sender's latest state is missing or stale.

## The map hash

A region is one map. Its number is FNV-1a 32 of the map's world package path in lower case
(`online/mmo/hash.lua`). SBO Xion is 2009219326 (`77c240fe`). Xion is 3786820721 (`e1b64c71`). Lua sends the hash at
each map change with `realm map <hash>`. It also fills the map field of every pose the link sends to a friend. No peer
reads that field yet.

## When the server says no

| Answer | Notice | What the game does |
| --- | --- | --- |
| 200 | Joined the shared world, channel n. | Opens the UDP session |
| 400, 500 | The SBO server refused the join. | Nothing until `sbo realm on` again |
| 401 | none the first time | Signs in again and joins once more. A second 401 is refused |
| 403 banned | SBO has banned this account from the shared world. End of the ban: date. | Realm off for this run. With a card (wire 8): the card's hold, as after `bye kicked` |
| 403 update, 426 | Update SBO to join the shared world. | Realm off for this run |
| 404 | No shared world on this map. | Waits for a map change |
| 409 | Your host is not in the shared world. (after 8 tries) | Tries again every 7 s |
| 428 | Choose an SBO name to join the shared world: type sbo name followed by the name you want. | Nothing until a name is set, then one more join |
| 403 removed | The removed notice above, once a streak | No join before `retry_after` (60 s without one), a map change included |
| 429 | none | Waits `retry_after`, then tries once more |
| 503 full | The shared world is full. | Tries again after 60 s, 120 s, 240 s, then every 300 s |
| No answer, 503 | The SBO server cannot be reached. Friends only and Invitation sessions still work. | The same backoff |

The game never posts more than 8 joins in 60 s. The server allows 10.

A live session that ends:

- 15 s with no datagram, `bye timeout` or `bye lost`: a new join after the backoff.
- `bye server_stop`: a new join at once.
- `bye replaced`: another game of hers took the seat. Notice: You joined the shared world from another game.
- `bye wire`, `bye caps`, `bye flood`: the realm closes. The log names the reason.
- `bye kicked` (close reason 8): staff closed her session. Notice: Staff removed you from the shared world. The realm
  closes until `sbo realm on`. sbo-api checks her sanctions at that join. From wire 8 the bye carries the sanction
  card. On the Online save the game pauses under the card, then goes back to Stellar Blade's title (see
  [Kicked: the card, then the title](#kicked-the-card-then-the-title)).
- `bye removed` (close reason 9, wire 5): the server's movement referee ended her session. Notice: The SBO server
  took you out of the shared world after a movement check. SBO joins again once the server allows it. The game joins
  at once. sbo-api answers 403 `removed` with `retry_after`: no join before that time, a map change included. The
  notice is not said again.

A refusal, a ban, an update, the host's absence, a replaced seat or a closed session waits for `sbo realm on`: a map
change does not join again. A join answer that comes after a map change is dropped. The game joins on the new map.
- No `welcome` after 10 hellos: a new join after the backoff.

The joined flag stays on for 60 s after a lost session. Past that the notice says: Lost the SBO server. Your game
goes on alone.

### The sanction card

Realm wire 8 adds the sanction card to `bye kicked` (relay to game). It tells her why staff removed her from the
shared world or banned her. It never holds the staff member's name, SteamID or role. No log line does either.

| Field | Wire | Range | Meaning |
| --- | --- | --- | --- |
| `kind` | u8 | 0 `kick`, 1 `ban`, 2 `ban_owner`, 3 `mute` | A kick (no sanction), a play ban on her SteamID, a play ban on the owner of the Steam license she plays through, a chat mute (in `mute` only) |
| `appeal` | u8 | 0 or 1 | 1: she can appeal from the Notices page |
| `until` | i64 | 0, -1, or 1 to 9999999999000 | UTC ms of the end. 0 for a kick, -1 for no end |
| `case` | u64 | 0 to 2^53 - 1 | The case number, 0 for none |
| `rule` | u8 length + ASCII | 0 to 16 bytes of `0-9 A-Z a-z . ( ) -` | The rule of the terms as staff typed it, empty for none |
| `reason` | u8 length + UTF-8 | 0 to 200 bytes | What she reads, a text `chat_clean()` keeps as it is. Empty when the server's cleaning left nothing: the game shows its own words, "No reason given." in her language |

On the wire the card follows the reason byte: `card_kind`, `appeal`, `until`, `case`, `rule_len`, `rule`, `len`,
`reason`, 22 + `rule_len` + `len` bytes in all (22 to 238). A `bye` with another reason stays 2 bytes. So does every
`bye` the game sends. The strict reader drops the whole datagram when a `bye kicked`:

- is shorter than its card (a revision 7 relay's 2 bytes included);
- has a field out of its range or a rule byte outside the set;
- has a reason that `chat_clean()` would change;
- breaks a rule between the fields. A kick has `until` 0 and no appeal. A ban ends at -1 or at least 1. An appeal
  comes only with `ban` and an end. `ban_owner` has no rule, no case and no appeal;
- holds a card of kind `mute`.

The game then hears nothing more and ends the session after 15 s of silence.

The 403 `banned` of the realm join and of the sign-in also carry the card, as JSON (`card`, with the six fields), next
to the old `reason` and `until`. A card of kind `kick` there is dropped. `online/mmo/card.h` holds the checks and the
JSON read. The realm keeps the last card and counts them on the `rcard=` line, after `ann=`:

```
rcard=0
rcard=<n> <kind> <appeal 0|1> <until ms> <case> <rule as hex or -> <reason as hex or ->
```

The sign-in's card is on the `acard=` line (see [SBO sign-in](auth.md#bans)). online.notices reads both (see
[Announcements and notices](notices.md#the-sanction-card)).

### The chat mute

When staff mute her chat while she is seated, the relay sends at once `mute` (0x5a, inside a `rel`): the card of the
chat sanction that holds, of kind 3 `mute`, laid out as the card of `bye kicked` (21 + `rule_len` + `len` bytes, 21
to 237). Its `until` is -1 or at least 1. Its `appeal` is 0: the Notices page offers the appeal of a chat sanction. A
new `mute` replaces the last one: a lift that leaves another chat sanction sends the card of that one. `mute_end`
(0x5b, 1 byte, inside a `rel`) says the mute ended: a lift ended it or its end passed. The relay drops her chat lines
until the end of the mute, as before. The strict reader drops the whole datagram when a `mute` is shorter than its
card, holds a card of another kind, an appeal or an `until` of 0, or breaks a rule of the card.

The session hands each one on once, with a log line that names the end only (`realm chat mute: until <ms>`, `until no
end` or `ended`), never the reason, the rule or the case. The realm counts them on the `rmute=` line, after `rcard=`:

```
rmute=0
rmute=<n> mute 0 <until ms> <case> <rule as hex or -> <reason as hex or ->
rmute=<n> end
```

online.notices says each new one once (see [Announcements and notices](notices.md#the-chat-mute)).

### Kicked: the card, then the title

A staff kick (`sbo gm kick`, SBO Server Manager) ends with `bye kicked` and its card. A play ban sends the same kick
with a card of kind `ban` or `ban_owner`. The kicked or banned notice shows first. Then the native part asks
online.saves' kick hold at once (`native/src/online/saves/play.h`). Off the Online save it does nothing: solo, Coop and
the coop save stay where they are.

A realm join refused with a 403 `banned` that holds a card asks the same return with no card before it: no pause, no
dim. The return waits for the same guard. online.notices shows that card at the title, with no pause (see
[Announcements and notices](notices.md#the-sanction-card)).

The game thread holds the ask until SB's game menu would offer Quit to Title. It waits while any of these holds:

- a load, a map change, a warp or SB's in-game reload;
- a cutscene (the theater of `game/theater.h`);
- photo mode, the selfie camera included;
- a request waiting in SB's UI manager, or a screen SB shows from its queue;
- SB's may-pause check `0x141cd5e20` says no: EVE in Coma or Dead (`+0x2600` 2 or 3), a death screen's camp request
  (client `+0xb60`), a boss challenge's screen, a warp (client `+0xa20`), the player actor's `+0x27c8`, the world's
  `+0x354` above 0 or the client's `+0xa18`.

The kick tests no other SB screen. SB's game menu does not test them either: a camp menu, a shop or the inventory
holds the return only where the may-pause check says no.

Once the guard passes, the game thread adds a pause tag of its own, `SBOSanctionCard`, to SB's pause-tag function
`0x1422b07b0`, as SB's game menu does with `GameMenu`. The game freezes. The status says `okick=shown <n> <dim>`.
Lua dims the screen with SB's loading fade and shows the card on SB's popup (see
[Announcements and notices](notices.md#the-sanction-card)). Its one button, Return to title, asks `saves online kick`.
The game thread then removes its tag and gives the dim's entry lifetime 0, so SB ends the dim with its own end fade.
In the same frame it runs the guard again and SB's own return to the title `0x141cda420` (client, 1, -1.0f), the call
the game menu's Quit to Title makes. The return has no zone test, so it works from SBO Xion, the Outlands, Matrix XIII
and any other Online zone. 120 s after the card showed with no press (`kCardSafetyMs`) the return runs anyway. When the
guard does not pass at the press, the return waits for it with no second card, for up to 5 minutes from the card's end.
While SB's tag registry or the player controller is missing, the tag cannot go out: the game thread tries again each
frame and runs nothing else until it is out.

`sbo off` removes the tag and ends the dim with no return. So does the part's first fault; when that last removal
fails too, `sbo-link.log` says SB's pause may stay until the game restarts. After 5 minutes of waiting for the guard
(`kKickWaitMs`) the hold gives up. So do the title and a save name that no longer reads the Online save's. A second
kick while one waits asks nothing more. A reload, Back or slot list request waits while a kick is held, so no SB load
starts under the card. Each step logs one `online kick:` line in `sbo-link.log`. At the title the save name goes back
to her own and SB reads the slot list again, as after Back ([Online entry](entry.md#back-to-the-title)).

`bye removed` and a lost session do not go back to the title.

## Weather from the server

Realm wire 2 adds the `world` message. Each one carries one line:

```
wx <weather region> <from_ms> <to_ms> <kind> <peak 1..100> <ramp_s 1..600>
wx end <weather region> <from_ms>
```

The region is a word of `game/worldclock.h`'s region table, so one storm covers SBO Xion and Xion. The game writes
each `wx` line into the weather's override table with `src=server`, so the `wx=` status line shows `src=server` while
it runs. `wx end` moves its end to now and the weather ramps out. A new session first drops every override of the
server, then takes the relay's snapshot. A lost session keeps them until their own end. The game drops a line with an
unknown region, kind or topic, a span over 6 hours, a start more than 1 hour ahead or a number out of its range, with
one `realm world line dropped` line in `sbo-link.log`. Staff force a storm with `sbo-admin weather force`.

## Announcements from the server

Realm wire 7 adds the `announce` message (0x59, inside `rel`): id u32, level u8 (0 info, 1 warn, 2 urgent), from_ms
u64, to_ms u64, len u8 (1 to 200), then len bytes of UTF-8 text. The strict reader drops the whole datagram on a level
over 2, a from_ms after its to_ms, a length of 0 or over 200, a short read or the kind at the top level. It drops it
too on a text that `chat_clean()` (`link/protocol.h`, the cleaning of relay.md's Chat and names) would change: bad
UTF-8, a control or invisible character, a space at either end.

The session hands each one on once. It still turns control bytes into `?`. `sbo-link.log` gets
`realm announce: <id> <info|warn|urgent> until <to_ms>`, never the text. The native part keeps the live ones on a
board (`online/mmo/announce.h`) that outlives the session, since the relay sends the live ones again after each first
hello. The same id with a lower `to_ms` ends it. An announcement whose `to_ms` passed on the PC's UTC clock goes. An end
the relay sends while no session is open (a map change, a join again) never arrives. So 4 s after a new session's
welcome, the board drops each announcement it held at the session's open that the relay did not send again. The board
holds at most 8. Over that it drops one the relay has not sent again in this session first, then the one that ends
first.

The board is its own line of the realm status block, between `gm=` and `gmr=`:

```
ann=-
ann=<id>,<level 0-2>,<from_ms>,<to_ms>,<hex of the text> ...
```

Records go by id, one space apart. online.mmo reads the line with `Rule.read_announce` and exports
`realm_announcements()`: nil when the status has no `ann=` line (an older DLL), else a list of
`{id=, level='info'|'warn'|'urgent', from=, to=, text=}`. A record with a level over 2, a number that is no integer or
a bad hex text is skipped. online.notices reads the export.

## The clock and the shared features

Each `pong` gives a sample of the relay's clock: `server_ms + rtt / 2` minus the PC's UTC clock at receipt. The
sample with the lowest rtt of the last 8 pongs goes to the world clock (`game/worldclock.h`). From the first one the
clock's source is `realm`, which the `wx=` status line shows as `src=realm`. Steam's 60 s measure stays unused until
10 minutes after the last realm sample.

While the joined flag is on, the weather and the day/night cycle count as not solo. Their Options toggles lock on with
the reason shown. `sbo weather set` is refused. The flag holds 60 s past a lost session.

## How it works

| File | What it holds |
| --- | --- |
| `mod/StellarBladeOnline/Scripts/online/mmo/hash.lua` | FNV-1a 32 of a map path |
| `mod/StellarBladeOnline/Scripts/online/mmo/rule.lua` | The `realm=`, `name=` and `chr=` lines read, a map's hash, its weather region, the words of a name answer |
| `mod/StellarBladeOnline/Scripts/online/mmo/mmo.lua` | The 250 ms tick: `realm map`, `realm at`, the notices; `state()`, the name check, the character calls and the look for other modules; `sbo name`; the Online page's name block |
| `mod/StellarBladeOnline/Scripts/online/mmo/took.lua` | The tick's time by part: one `realm tick, last 60 s` line a minute in `UE4SS.log` while the realm is on, with the longest tick's parts, each part's sum and longest, the bodies' frame work's longest frame and the slowest asset load with its path |
| `native/src/online/mmo/wire.h` | Realm wire 9: header, nonce, the game's messages (`profile`, `travel`, `chat` and `rel` among them), the outfit record, the strict reader with the mid and far entries, the card of `bye kicked` and `mute` and the relay's `chat` with its sender's name, the replay window |
| `native/src/online/mmo/card.h` | The sanction card: its fields, the rules every reader applies, its JSON read, the `rcard=` line and the `rmute=` line |
| `native/src/online/mmo/travel/declare.h` | Her declared moves: the kinds, the outbox from the game thread to the worker, the respawn edge, a warp record's target |
| `native/src/online/mmo/travel/declare_game.inc` | The game thread's part: the detour on SB's warp start and the respawn edge (part of `glue/tick.cpp`) |
| `native/src/online/mmo/name.h` | `GET` and `PUT /v1/me/name`: the check then the change, or the check alone, every answer as one word, one fresh sign-in after a 401 |
| `native/src/online/mmo/character.h` | `GET` and `PUT /v1/me/character`: every answer as one word, one fresh sign-in after a 401 |
| `native/src/online/mmo/session.h` | One session's timers, the look and outfit, the reliable send and receive, the roster, the mid and far sets per slot for the bodies' table, the chat lines both ways, the clock sample; `Mine`, her presence from the latest state |
| `native/src/online/mmo/join.h` | The group, the join body, every answer, the backoff, the 60 s grace, the last card and the kick hold it asks, the status line |
| `native/src/online/mmo/world.h` | The `wx` lines into the weather's override table |
| `native/src/online/mmo/announce.h` | The board of the relay's live announcements and its `ann=` status line |
| `native/src/online/mmo/json.h` | online.mmo's copy of `online/auth/json.h` |
| `native/src/glue/realm.h` | The join's HTTPS thread, the UDP socket, the worker's pass |
| `native/src/glue/realm_crypt.h` | AES-128-GCM on CNG |

The status line, written at each change:

```
realm=<off|signing|joining|hello|on|lost|closed> joined=<0|1> map=<hex8> r=<hex8> ch=<n> n=<roster> rtt=<ms>
      mid=<n> far=<n> err=<word or -> note=<count>:<notice> until=<unix s> signin=<0|1> watch=<0|1> gap=<n> bad=<n>
      lost=<n>
name=<none|set|reset|sanctioned|-> shown=<hex of her name or -> next=<unix s> note=<count>:<word> why=<word or ->
     until=<unix s> busy=<0|1>
chr=<none|set|-> id=<id or -> note=<count>:<word> busy=<0|1>
```

The `chr=` line comes between `name=` and `gm=`. `-` as its state means not asked yet. The note's count goes up at
each answer, so Lua takes two equal answers in a row once each, as on the `name=` line.

`sbo-link.log` gets a line for each join answer (`realm join: ok`, `realm join: region_closed`), each look Lua gives
(`realm look <n>`), the session's start and end, each roster change, each world line, each relay notice and each
notice Lua shows. Chat gets counts only: `realm chat: 2 in, 1 out` (with `, <n> dropped` past 64 lines waiting for
Lua). The line covers the minute that starts with its first chat line. A session that ends logs its last counts at
once. One the game leaves (a map change, `sbo off`) hands them to the next session's line. A refused line gets
`realm chat: a line refused (no welcomed session or 4 waiting)`.
The log never holds the key, the token, a full SteamID, a chat text or a sender's name.

`tools/wine_realm.py` checks the CNG sealing under wine against `docs/relay.md`'s two test vectors and a sealed wire 5
`travel`. With `--live` it also plays one session against a running `sbo-world`.

Each declaration gets a log line: `realm travel warp to <x> <y> <z>`, `realm travel respawn`, `realm travel load`,
with `not declared: no realm session` when no session was live.
