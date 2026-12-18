# Realm bodies for modders

In the shared world each player sees the others as realm bodies. The sender's game reads what EVE plays and sends a
few bytes per move. Each viewer's game builds a body of the character that player chose and replays Stellar Blade's
own clips on it. No bone is sent. Playing together over the Steam link does not use this: the ghost of
`online.partner` keeps its bone-by-bone copy.

The drawing has passed its host tests only. Its game tests (the mirror, bots on a local relay, the bench) are still
to run. The rates and caps on this page come from the code, not from a measure in the game.

The code is the `online.mmo` module: `mod/StellarBladeOnline/Scripts/online/mmo/` and `native/src/online/mmo/`. The
session, the join and the commands are on [SBO shared world](mmo.md). The relay's side is SBO-Server's `docs/relay.md`
(realm wire revision 8) and `world/README.md` (the bots and the load test).

## The parts

| Part | Files | Thread |
| --- | --- | --- |
| Sender | `native/src/online/mmo/acts/acts.h`, `acts_game.inc`, `latest.h`, `outfit.h`; Lua's `online/mmo/acts/items.lua` | Game thread, then the realm worker |
| Wire | `native/src/online/mmo/wire.h`, `session.h`, `glue/realm.h` | Realm worker |
| Slot table | `native/src/online/mmo/bodies/table.h`, `feed.h`, `bench.h` | Worker writes, game thread copies |
| Body build | `mod/StellarBladeOnline/Scripts/online/mmo/bodies/bodies.lua`, `build.lua`, `outfit.lua`, `looks.lua`, `load.lua`, `ponytail.lua`, `paths.lua` | Lua, every 250 ms |
| Drawing | `native/src/online/mmo/bodies/bodies_game.inc`, `display.h`, `smooth.h`, `replay.h`, `rules.h` | Game thread |
| Sounds and effects | `native/src/online/mmo/bodies/showkeys.h`, `footstep.h`, `notify.h`, `notify_game.inc` | Game thread |
| Tables | `mod/StellarBladeOnline/Scripts/online/mmo/bodies/clips.lua`, `shows.lua`; `native/src/online/mmo/bodies/clips_table.h`, `shows_table.h` | Written by `tools/realm_tables.py` |
| AnimBP | The pak `zSBO_Realm_P`, built by `tools/realm/realm_pak_build.py` | See `tools/realm/README.md` |

The worker and the game thread share two blocks under a sequence counter: the sender's latest state (one writer, the
game thread) and the 256-slot table (one writer, the worker). Neither side waits for the other. Slot 191 is the mirror,
slots 192 to 255 the bench.

## The wire

Revision 4 puts two records inside existing messages. Revision 6 adds the lean and roll bytes and up to four older
action records after the action record. None has a kind byte. Every number is little-endian.

### The action record

Six bytes at the end of `presence` (offset 34) and of each `mid` entry (offset 25).

| Offset | Field | Type | Meaning |
| --- | --- | --- | --- |
| 0 | `aseq` | u8 | One more for each new record. Wraps at 256 |
| 1 | `action` | u16 | 0 back to locomotion, 1 jump, 2 double jump, 3 to 15 reserved, 16 to 4095 a clip id (a show id when `arg` bit 7 is set). Bits 12 to 15 are 0 |
| 3 | `ago` | u16 | Milliseconds from the moment the sender saw the move to the moment the presence left. Stops at 65535 |
| 5 | `arg` | u8 | Bits 0 to 3 the sender's animation slot (0 to 15), bit 4 loop, bit 5 hold (the last frame stays until the next record), bit 6 reserved (0), bit 7 show |

### The lean, the roll and the older records

Revision 6 puts these right after the action record.

| In `presence` | In a `mid` entry | Field | Type | Meaning |
| --- | --- | --- | --- | --- |
| 40 | 31 | `lean` | i8 | The sender's wall slide value x 127 (see The lean). Every value is valid |
| 41 | 32 | `roll` | i8 | The sender's turn roll in 0.25 degree steps (see The roll). Every value is valid |
| 42 | 33 | `prev_n` | u8 | How many older records follow, 0 to 4 |
| 43 | 34 | `prev` | `prev_n` x 5 B | The records before the newest one, newest first |

An older record is the action record without its `aseq`: `action` (u16), `ago` (u16), `arg` (u8), with the same
meanings. Its `aseq` is the newest one's less 1 for the first, less 2 for the second and so on, modulo 256. The viewer
refuses a datagram with a `prev_n` over 4. An older record with action bits 12 to 15 set leaves its entry out, as the
newest one does.

### The state and anim bytes

`state` is a u16 in `presence` and `mid` entries, a u8 (its low byte) in `far` entries. Bits 8 to 15 are 0.

| Bit | Meaning | Set by |
| --- | --- | --- |
| 0 | Combat | Native sender |
| 1 | Cutscene | Native sender |
| 2 | Photo mode | Lua, in `realm at` |
| 3 | On the bike | Lua, in `realm at` |
| 4 | Down | Native sender |
| 5 | A menu open | Lua, in `realm at` |
| 6 | Passage | Lua, not sent yet |
| 7 | Interior | Lua, not sent yet |

`anim` is a u8. Bits 0 to 3 give the locomotion mode: 0 ground, 1 air, 2 swim, 3 glide, 4 climb, 5 interaction, 6 aim,
7 lock-on. When several hold, the first of interaction, glide, swim, climb, air, aim and lock-on wins. Bit 4 is sprint,
bit 5 the rifle of gun mode. Bits 6 and 7 are 0.

### The outfit record

Twenty-four bytes in `hello`, `profile` and `roster_add`, before the name's length. A player whose look is not 0
sends version 1 and zeros.

| Offset | Field | Type | Meaning |
| --- | --- | --- | --- |
| 0 | `ver` | u8 | 1 |
| 1 | `flags` | u8 | Bits 0 and 1 the ponytail: 0 Long, 1 Short, 2 Removed. Bits 2 to 7 are 0 |
| 2 | pad | u16 | 0 |
| 4 | `suit_colour` | u8 | The colour index of each part. 255 leaves that part on its mesh's own materials |
| 5 | `hair_colour` | u8 | |
| 6 | `ear_colour` | u8 | |
| 7 | `face_colour` | u8 | |
| 8 | `suit` | u32 | `ItemTable` `ID`. 0 is none or unknown |
| 12 | `hair` | u32 | `ItemTable` `ID` |
| 16 | `ear` | u32 | `ItemTable` `ID` (Accessory1) |
| 20 | `face` | u32 | `ItemTable` `ID` (Accessory2) |

A viewer treats a malformed record (another version, a flag bit or a pad byte set, ponytail value 3) as version 1 and
zeros. An item id the viewer's game does not know counts as none for that part.

### Sizes

| Message | Way | Size |
| --- | --- | --- |
| `hello` 0x01 | Game to relay | 33 B plus the name |
| `presence` 0x02 | Game to relay | 43 B plus 5 for each older record (43 to 63 B) |
| `profile` 0x43, inside `rel` | Game to relay | 30 B plus the name |
| `mid` 0x13 entry | Relay to game | 34 B plus 5 for each older record (34 to 54 B), 35 at most and 1200 B at most in one batch |
| `far` 0x14 entry | Relay to game | 10 B, 119 at most in one batch. Place in 50 cm steps, yaw in one byte, `state` and `anim`, no action record |
| `roster_add` 0x51, inside `rel` | Relay to game | 40 B plus the name |

The look is a u32 in `hello`, `presence`, `profile` and `roster_add`: 0 is EVE, 1 to 18 a row of
`characters/roster.lua`.

## The events

The sender watches EVE on the game thread once a frame. Each event makes one record.

- A1, a clip starts. For each of her custom animation slots that plays, the sender reads the play's GUID, then the
  other fields, then the GUID again. Two different GUIDs mean the game wrote the slot during the read: the slot waits a
  frame. A GUID other than the last one seen in that slot is a new play. Its clip's name goes through `clips_table.h`
  to an id. A name not in the table makes no record. It is counted. The probe logs each such name once.
- A2, a jump. The jump count going to 1 gives action 1, going to 2 gives action 2. Landing is no event: the `anim`
  mode leaves air.
- A3, back to locomotion. Every slot stopped (not playing, or at weight 0 for 100 ms) after a play gives action 0.
- A4, the running skill, is not sent. A skill reaches viewers through the clips and the shows it plays.
- A5, a show starts. A hook on the show's anim key start sees each show that plays on her EVE. A show whose first
  clip was the record of the same 100 ms takes over that record (the show's id with `arg` bit 7). A show with no such
  clip gets its own record after 100 ms. A second anim key of the same show inside its longest key is not new.

Gun mode's shots and reloads are SBO montages, which A1 does not see. Lua reads `fight.gunmode`'s `gunshot` export
once a frame and sends the newest shot in the next `realm at` as `<clip id>,<ms since>`. The native part makes it a
record like the others. While the rifle is out, SB's own NIKKE shot show is dropped so that each shot goes out once.

The game thread keeps its last five records with the times they were made. At each pass the worker gives every new
one an `aseq`, oldest first, with the gun shots in their place by time. A presence carries the newest record and up to
four older ones younger than 500 ms, each with its own `ago`. A presence lost on the way is made up by the next one
while its records stay in that window. The probe counts the records made less than 100 ms after the last one
(`superseded`) and the pairs made in one frame (`pairs`). Both ride in the history. `lost=` on the `realm=` line counts
the records that never got an `aseq`: one seen before the newest record already sent, or one of more than five made
between two worker passes.

### The `aseq` rule

A viewer keeps the newest `aseq` of each slot. A record is newer when its `aseq` is ahead by 1 to 127 modulo 256. An
older or equal one is ignored, so the same record riding in ten presences plays once. The older records that came with
a newer one play too when they are ahead of the slot's `aseq`, oldest first. A jump they do not cover counts the moves
the viewer never saw (`gap=` on the `realm=` line, `rb_gap` on the `realm_bodies` line). The first record of a slot,
and the first one after its `aseq` was forgotten, plays alone.

The `aseq` is forgotten when another SteamID takes the slot, at `roster_remove` and when the slot comes back into the
mid set. A `roster_add` for the same SteamID (a new look, outfit or name) keeps it: otherwise her last move would play
again.

## Rates

| What | Rate |
| --- | --- |
| `presence`, game to relay | 10 a second |
| `ping` | Every 2 s |
| `profile` | On a change of look or outfit. The relay takes one a second |
| `mid` entries | 10 a second: the 39 nearest players within 150 m, kept until 175 m |
| `far` entries | 2 a second: the rest within 1 km |
| `sbo-realm-bodies.txt` | At most twice a second, from the worker |
| Lua's body pass | Every 250 ms. One asset resolves per pass, four clips load per pass |
| Moves started | 16 a frame for all bodies. The rest start a frame later, further into their clip |
| Sound, Niagara and trail keys | The audible set only: the nearest 8 full bodies within 30 m. 16 keys a second a body, 4 spawns a frame, 8 trails at once |
| Footsteps | 32 a second for all audible bodies |

Each player sends about 1.0 KB/s up. A viewer in a channel of 40 players, all within 150 m, receives about 14.1 KB/s
while no older record rides. Each older record adds 5 B to her presence and to each of her mid entries while it is
younger than 500 ms.
SBO-Server's `world/tools/loadtest.py full40` checks both numbers within 15 % on the relay.

## Timing on the viewer

The game thread draws each root D late: 200 ms plus the measured jitter, 250 ms at most. It keeps the last four
samples and blends between the two around the drawn time. Past the last one the velocity carries the body up to
300 ms, then it holds. A body more than 2 m from its target, or between two samples more than 10 m apart, snaps. A far
body is drawn 500 ms late between its 2 Hz samples.

Moves follow the same delay. A record's elapsed time is `e = ago + 4 x age + rtt / 2` plus the wait since it arrived
(`age` is the mid entry's 4 ms steps since the relay got that presence). When `e` is under D the move waits `D - e`
and starts at the clip's start. Otherwise it starts now, `e - D` into the clip. A clip that would start less than
150 ms before its end is skipped unless `arg` says loop or hold. Each older record gets its time from its own `ago`.
A record never starts before the slot's last one. Two presences can reach the viewer with different delays, so a
newer record's own time can come first. It then starts at the last record's time, right after it. A show with keys
but no anim key starts its keys at its own time in the same order and plays no move. A newer record never cancels a
waiting play. It drops only a show's waiting anim keys after its first one that would start after it: her next move
cut that show in her own game. Plays due in the same frame start in `aseq` order, so the newest one is the last
montage call. The probe's `realm play:` line gives each play's own `aseq`.

### The lean

`lean` is the sender's `CurrentWallSlideSideValue` x 127, rounded. That float (`ASBCharacter` + 0xc98, returned by
`GetWallSlideSideValue`) is the Y that SB's own AnimBP gives `IdleRun_BS_Peaceful2D`. It is 0 unless a wall is at her
side. SB keeps it within 0.2, so the byte stays within 25. The sender sends 0 while its size is 0.01 or less: SB's
AnimBP then sees no wall slide. The viewer writes `lean / 127` to the realm AnimBP's `Direction`. In the open the body
runs on the blend space's Y 0 clips. Along a wall it plays SB's `Proto_*_Slide_*` clips on the side she gives.

### The roll

`roll` is the sender's `MoveInputDirectionAngle` x 4, rounded and clamped to 120 (30 degrees). That float is a
variable of SB's player AnimBP `CH_P_EVE_01_AnimBP_New`: the Y it gives `IdleRun_BS_Peaceful2D_Roll`, whose axis runs
from -30 to 30 degrees with the `Proto_*_Roll_L` and `Proto_*_Roll_R` clips at its ends. SB eases it toward the angle
between her facing and her move input. It scales it by how long she has run (full after 2 s). The target is 0 while
she stands or slides along a wall. The sender reads her mesh's anim instance (`ACharacter` + 0x328, then
`USkeletalMeshComponent` + 0x890) each frame. It finds the variable's offset by name once a class, the way SB's
`SetFloatPropertyByName` walks a class. A class without the variable sends 0.

The viewer writes `roll / 4` to the realm AnimBP's `Roll`, clamped to -30 to 30. A `lean` other than 0 sets its
`Wallslide`: `lean` is 0 exactly where SB's `IsWallslide` is false. SB's Ground plays the roll blend space unless
`IsWallslide` holds, then the wall slide one. The realm pak built for this DLL copies that switch in its Ground
(`tools/realm/README.md`).

## The body build

Lua builds each drawn slot as a plain actor (`/Script/Engine.Actor`, tag `SBORealmBody`, collision off) at the place
the native part writes.

- Look 0 is EVE in the player's outfit, built from the outfit record with SB's own tables of the viewer's game
  (`ItemTable`, `EquipmentTable`, `EquipmentMaterialTable`), the way SB's menu builds EVE from equipment
  (`online/mmo/bodies/outfit.lua`). Nothing of it ships with SBO.
- Looks 1 to 18 are the rows of `looks.lua`, online.mmo's copy of the drawing fields of `characters/roster.lua`.
- An unknown look, or a body mesh that does not load, gives EVE's base suit and one log line per look.
- Every body uses `CH_P_EVE_01_Skeleton`, so one EVE clip set drives every character. A row with `resize=true` keeps
  the character's own size: online.mmo claims the real size from the shared `core/skeleton_size.lua` while such a
  body is drawn.

A body is a full body while its slot is in one of the last three mid sets, a simple body while it is in the far set
only. The switch happens on the same actor with no rebuild.

| | Full body | Simple body |
| --- | --- | --- |
| Animation | The realm AnimBP `SBO_Realm_AnimBP` of `zSBO_Realm_P`, its variables written each frame, moves played as dynamic montages in `DefaultSlot` or `UpperSlot` | Single-node, the locomotion blend space only |
| Speed | From the wire's velocity | From its two newest places, in steps of 0, 150, 300, 500 and 700 cm/s |
| Shadow, LOD | Shadows on, URO on | No shadow, the last LOD on every mesh |
| Pieces | Hair AnimBP, earrings, face accessory, post-process AnimBP | None of these |
| Name tag | Under 30 m from her camera | None |
| Sounds and effects | When in the audible set | None |

Without the realm pak every full body is single-node too and replays moves with SB's single-node calls.

The gear number of each `b` line adds pieces on the same actor: 1 EVE's sword `LightSword1` at the hand socket `Weapon`
while `state` has the battle mode bit (SB's `bBattleState`), 2 gun mode's rifle while `anim` has the rifle bit, 4 SB's
bike while `state` has the bike bit, 8 the sword folded at `SC_SwordingPoint` on an EVE body (look 0) outside battle
mode. SB folds the sword whenever battle mode is off. In battle mode it keeps it folded in a few cases (swimming, its
own aim, slope slides, some stances); the realm body shows it in hand then. The bike leaves the weapons out. The rifle
leaves the sword out. A simple body draws the bike only.

The sword is one component that moves between the two sockets. It plays SB's own sword clips once on a single node:
`Weapon_Start` from 0.337 s to the hand, `Weapon_End` from 0.363 s to the hair, the times at which SB's attach key
fires. A sword that was not shown starts at the clip's end. Its edge material's `Opacity` is 1 in hand and 0 in the
hair. No sword goes in the hair while the outfit hides her ponytail (option or a worn row with `bUseHidePonytail`), as
in SB, or when the body mesh has no `SC_SwordingPoint` (one log line a look).

Every body hides during her cutscene, her photo mode and in SB solo areas. A stranger in a cutscene (state bit 1)
hides. A stranger marked interior (bit 7) hides while she is not inside. A stranger in photo mode or a menu stays
drawn.

A viewer rebuilds a body only when the slot's SteamID, look or outfit changes. A new name only changes the tag.

## How to add a move

A move is any clip SB plays in one of EVE's custom animation slots, or any show that plays on her. The tables hold
1,828 clips and 544 shows of build 26123051.

1. Find the name. Run `sbo realm probe on`, play the move, then `sbo realm probe off`. `sbo-link.log` names each
   missing one: `realm act: clip <name> not in the table` or `realm act: show <name> not in the table`.
2. Make an eve-extract listing of your paks: one JSON file per package, at `<dir>/<package path>.json`.
3. Run `python3 -I tools/realm_tables.py tables --listing <dir>`. It reads every clip under
   `/Game/Art/Character/PC/CH_P_EVE_01/Animation/` (outside `event`, `RootMotionData`, `BlendSpace`, `Facial`,
   `Social`, `PhotoMode` and `UIStudio`), the clip paths of `fight/gunmode/data.lua` and every show under
   `/Game/Art/Show/CH_P_EVE_01/` and `/Game/Art/Show/Weapon/Eve/`. A clip or show in another folder needs
   `--extra <folder>`. `--skip <folder>` leaves one out.
4. The tool rewrites `clips.lua`, `shows.lua`, `clips_table.h` and `shows_table.h`. Never edit them by hand. Ids are
   append-only: a new name gets the next id, a row whose name left the listing stays, nothing is renumbered. A name
   found at two paths is refused with both paths on stderr.
5. When the move comes from a new folder or brings a new kind of key, add its package to
   `tests/tools/realm_tables_fixture/` and a check to `tests/tools/realm_tables_test.py`, as `test_gun_clips_included`
   does for the gun clips.
6. Run `python3 -I tests/tools/realm_tables_test.py` and `python3 tools/install.py --dry-run`. The sender looks names up
   in `clips_table.h`, compiled into `StellarBladeOnline.dll`, so a new move needs the new DLL on the sender's PC.

A viewer whose table lacks an id keeps that body on locomotion for that move. A show's kept keys are sound, Niagara and
trail keys. Conditional keys, keys on the other actor, hit-side keys, voice, vibration, decals and camera keys are left
out. Additive plays are not captured.

A move SBO plays itself as a montage (as gun mode does) is not in a custom slot. It needs its clips in the table plus
its own export, which online.mmo reads the way it reads `gunshot`.

## How to add a character

1. Add a row to `characters/roster.lua` (the `characters` module) with the next free `look`: 19 after Iberis. A look
   number is never moved or reused. The body must be built on `CH_P_EVE_01_Skeleton`. Set `resize=true` when the
   character keeps her own size. [Characters](../characters/characters.md) lists the row's fields.
2. Run `python3 -I tools/realm_tables.py looks`. It rewrites `online/mmo/bodies/looks.lua` from the roster. Raise the
   count of 18 in `test_looks_from_roster` of `tests/tools/realm_tables_test.py`.
3. The test words stop at look 18: `kRealmMirrorLooks` in `native/src/link/protocol.h`, `kBenchLooks` in
   `native/src/online/mmo/bodies/bench.h` (its mix gives body j look j % 19) and the `mirror` and `benchset look`
   checks of `online/mmo/mmo.lua`. Raise them with their tests.
4. The server stores the character the creator sends by id and refuses an id it does not list (`character_unknown`).
   Add the id with one `INSERT` into `character_ids` in a new SBO-Server migration (`0013_characters.sql` holds the
   first 19).

The character creator sends the worn row's `look` with `realm look <n>`. A change while seated sends one `profile`.
Viewers whose `looks.lua` lacks the new look draw EVE's base suit for it.

## Debug words

| Word | Does |
| --- | --- |
| `sbo realm probe on` / `off` | Logs each record the sender makes (`realm act:` lines with the clip, the rate and the start), each missing name and one `realm probe:` counter line a second, with her `roll=` byte and `roll_at=` (the variable's offset, 0 for none). A `realm probe: sword=<hand|hair|other> battle=<0|1>` line at the start and at each change of her sword's socket or of SB's battle mode. Adds the `realm_acts` status line. Refused after `sbo off` |
| `sbo realm mirror <0-18>` / `off` | Draws her own sender in slot 191, 3 m to her right, in that look (0 is EVE in her outfit). It needs no sign-in and no session |
| `sbo realm bench <0-64> [full\|simple\|mix]` / `off` | Puts up to 64 bodies in slots 192 to 255 on a ring around her, with or without a session. `mix` makes even bodies full and odd ones simple. Bench 0 gives the line with no body. Writes one `realm bench:` line a second to `sbo-link.log` |
| `sbo realm benchset <word> <value>` | Changes one bench setting until `bench off`: `ring <1-300>` (metres, 5 by default), `acts <0-8>` (records a second per body), `look <0-18\|mix>`, `post`, `hair`, `springs`, `sounds` and `cold` with `on` or `off` |

The bench's `cold on` skips Lua's preload of the core clips and takes any clip of the table, so each clip loads the
first time it arrives. `post off`, `hair off` and `springs off` turn off the post-process AnimBP, the hair AnimBP and
the AnimBP's spring bones on each body at its next pass. `sounds off` empties the audible set. After a Lua reload,
run `sbo realm bench off` once: the Lua switches start again while the native settings stay.

The bench line:

```
realm bench: frames=<n> p50=<us> p95=<us> p99=<us> us tick mean=<us> max=<us> us drawn=<n> full=<n> simple=<n>
             audible=<n> plays=<n> skipped=<n> gate=<n>
```

`frames` and the percentiles are the frame times of the last second. `tick` is the time the bodies' game-thread
work took per frame.

On the relay's side, `sbo-world-bots --look <n> --outfit <48 hex> --acts <per s> --ids <file>` sends bots with a look,
an outfit and action records. `--echo <steamid>` makes each bot copy that player's moves 20 m away, which gives the
delay from her move to its replay. See SBO-Server's `world/README.md`.

## Status lines

`sbo realm status` and `sbo-status.txt` show these lines under the `realm=` line of [SBO shared world](mmo.md):

```
realm_acts records=<n> superseded=<n> unknown=<n> tears=<n> pairs=<n> shows=<n>
realm_outfit gen=<n> suit=<row> hair=<row> ear=<row> face=<row> colours=<a>,<b>,<c>,<d> pony=<0|1|2>
realm_bodies slots=<n> drawn=<n> full=<n> simple=<n> audible=<n> plays=<n> skipped=<n> gate=<n> refused=<n> hooks=<n>
             fx=<n> fx_capped=<n> fx_missing=<n> steps=<n> steps_capped=<n> abp_set=<n> abp_wait=<n> abp_calls=<n>
             rb_late=<n> rb_gap=<n> rb_need=<ids> rb_fx=<indexes>
```

`realm_acts` shows while the probe runs. `realm_outfit` shows once her outfit was read. Each `realm on` publishes it
again with a new `gen` once two reads agree, also when the outfit did not change. `realm_bodies` shows while a body is
drawn or an asset is asked.

Each refused object also gives one log line in `sbo-link.log`, once a game run, with the line of the display file and
the reason, for example `realm bodies: refused clip 1028 0x124ce76c0: not alive in the object array` or
`realm bodies: refused fn play 0x464a9a80: named Foo, not PlaySlotAnimationAsDynamicMontage`. A refused `fn play`,
`fn stop`, `slot 0` or `slot 1` leaves the realm AnimBP's bodies without moves. Socket and slot names compare with
case ignored, as the engine compares FNames: `Weapon` and `weapon` are one name.

| Field | Counts |
| --- | --- |
| `records` | Records the sender made |
| `superseded` | Records made less than 100 ms after the one before. Both ride in the presence's history |
| `unknown` | Plays whose clip is not in the table |
| `tears` | Slot reads skipped because the GUID changed during the read |
| `pairs` | Two records in one frame |
| `shows` | Records that carry a show id |
| `slots`, `drawn`, `full`, `simple` | Slots in the table, bodies drawn, of each tier |
| `audible` | Bodies in the audible set |
| `plays`, `skipped` | Moves started, moves skipped (too late in their clip) |
| `gate` | Clip notifies swallowed on realm bodies |
| `refused` | Objects of Lua's display file that failed the check against the object array, each counted once a game run |
| `hooks` | Hooks held for the bodies |
| `fx`, `fx_capped`, `fx_missing` | Show keys started, dropped by a cap, waiting for an asset or a socket |
| `steps`, `steps_capped` | Footsteps played, footsteps over the cap |
| `abp_set`, `abp_wait` | Bodies on the realm AnimBP whose variables were written, bodies on it that waited because their anim instance was not ready. Each body counts once in each until a take rebuilds it. A count of frames would change the line at each read of the status, a Lua log line each 250 ms |
| `abp_calls` | `PlaySlotAnimationAsDynamicMontage` and `Montage_Stop` calls on realm AnimBP bodies |
| `rb_late` | Moves started late (part of the clip skipped) |
| `rb_gap` | Moves never seen (a jump in `aseq` the older records did not cover) |
| `rb_need`, `rb_fx` | Clip ids and show asset indexes Lua loads next |

## Known limits

- A show's sound key that does not follow its socket still follows it. A Niagara key's scale stays 1.
- The 31 clips with SB's held sound notify state (ladder slide, wall run) play those sounds on any full body. No
  counter shows how often.
- The interior and passage state bits are not sent yet: no module says when EVE is inside an SBO Xion room.
- The realm AnimBP's ponytail physics (one KawaiiPhysics node with SB's settings, on for look 0) is not tested in the
  game yet. Lock-on, swim, glide, climb, aim and rifle play its ground state.
- The first show that needs an asset plays without that key. The asset loads for the next one.
- More than five records between two worker passes lose the oldest (counted in `lost=`). A record waits 500 ms at
  most for a presence that arrives: three lost presences in a row lose it (counted as a gap on the viewer).
- A show's sound, Niagara and trail keys are still cut when a newer record arrives, not when it plays.
- The lean and the roll come with the newest sample. They are not drawn D late like the place: up to 200 ms early.
- The DLL and the realm pak go together. A realm pak built before `Roll` and `Wallslide` makes every full body
  single-node (one log line: `the realm AnimBP has no Roll`).
