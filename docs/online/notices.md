# Announcements and notices

The module `online.notices` shows two things the SBO server holds for players in Online. SBO staff's announcements
show as a banner over the game and its menus. The player's own notices (sanctions, lifts, appeal answers, staff
messages) are listed on the Online page of the pause menu. Each sanction that keeps the sign-in or gives it back has
an Appeal row there.

It needs the [SBO sign-in](auth.md) and online.entry's API client ([Online entry](entry.md#server-calls)).
Its lines go to `UE4SS.log` as `[SBO][NT]`.

## Announcements

SBO staff write an announcement on the server with `sbo-admin announce`. It has an id, a level, a text of 1 to 200
bytes of UTF-8 and an end. It reaches the game in two ways:

- While EVE is seated in the shared world, the relay sends it at once over realm wire 7. The relay sends the live ones
  again after each first hello. The native part keeps them on a board that writes the `ann=` line of the status file
  ([Announcements from the server](mmo.md#announcements-from-the-server)). online.mmo reads that line and exports it as
  `realm_announcements()`.
- While she is signed in to SBO but not seated, the game asks `GET /v1/announcements` every 60 s. It asks only while
  online.entry's client is ready (the sign-in holds, no flow call can come) and not busy with another call. A failed
  call is asked again 60 s later.

The two lists are merged by id. Both hold only live announcements: an id that leaves a list has ended for the rest of
the Lua load. An announcement also ends when its end time passes on the PC's UTC clock. A PC clock off by some minutes
ends it that much early or late. An end that staff send (`sbo-admin announce end <id>`) does not depend on the clock.
The start time is kept but not read, since the PC clock may lag the server's.

A record is skipped, with one log line, when its id is not 1 to 4294967295, its level is not `info`, `warn` or
`urgent`, its text is not 1 to 200 bytes or a time is not an integer. Control bytes in the text show as `?`.

### The banner

One announcement shows at a time, the lowest live id first. It shows for 8 s (info), 12 s (warn) or 20 s (urgent),
counted from when it shows. Each one shows once a Lua load: a Ctrl+R reload shows the live ones again. A map load,
photo mode or a rebuild of the on-screen UI hides it. It shows again from the start once the UI is back. An
announcement that ends while it shows goes at once. `sbo off` hides it. While the on-screen UI is off for the Lua
load (`sbo ui off`, or a UI fault), there is no banner. Nothing moves to the notice line above EVE.

The banner is drawn with SB's own HUD pieces, the way SB draws its quest and task notices, with no box or panel:

- the place: SB's notice column at the top centre of the screen (`WB_MainHUD_Master`'s `Overlay_Noti_TopCenter1` and
  `2`), above the quest notice's text so the two never overlap;
- the shade: SB's soft HUD shadow `/Game/Art/UI/Texture/HUD/HUD_MoreShadow` at alpha 0.4, as
  `WB_MainHUD_SystemNoticeSlot` uses it, 2800 by 300 on the kit's 3840 by 2160 canvas;
- the bar: a flat white bar at half alpha, 1200 by 6, as `WB_Common_Toast_Message`'s `bar_bottom`;
- the words: the level word (Announcement, Warning or Urgent) in SB's Bold font (`/Game/Art/Font/Bold`) at 30 over the
  text in Bold at 36, wrapped at 2400, both centred with a black shadow. SB's quest notice texts have a black outline
  the kit cannot set;
- the colours: Warning in the orange of SB's quest notice head (`WB_MainHUD_NotiQuest`'s `TextTitle`, DD8B37), Urgent
  in the red of SB's toast message (`WB_Common_Toast_Message`'s `text_title`, D95043), Announcement in the kit's text
  white (ECECEC);
- the sound: SB's `/Game/Sound/UI/ui_notice_Cue` for info, `ui_SystemNotice_Cue` for warn and urgent.

The banner never takes the mouse or the input. `main/ui.lua` builds it last, so it draws over every other group of
the kit.

## Notices on the Online page

The pause menu's Online page gets a Notices block in its SBO category once the player has signed in to SBO this Lua
load. Its first row is Read again. Its value is Not read yet before the first answer. After a failed read it is "The
SBO server did not answer. Select to try again." After a good one it is None, or how many notices the server
answered. Select reads them again.

The notices are read with `GET /v1/notices` once after each sign-in and at each Read again. A failed read is asked
again 60 s later.

Under Read again come the newest 20 notices, the newest first. Each row shows the kind's name and New or the day it was
written (UTC, `YYYY-MM-DD`). Its pane shows the notice in the player's language and the day it was written. A missing
field reads None.

| Kind | Row | Pane |
| --- | --- | --- |
| `sanction` | Sanction | The scope, the start, the end (or no end) and the reason |
| `lift` | Sanction lifted | The scope and the reason |
| `appeal_answer` | Appeal answer | Staff kept or lifted the sanction, with their answer |
| `report_outcome` | Report outcome | Staff acted on the case, or closed it with no action |
| `name_reset` | Name reset | The reason |
| `removal` | Removed from the shared world | An SBO check took you out for one session |
| `message` | Staff message | The message's text |
| `character_rename` | Character renamed | The old name, the new one and the reason |
| any other | Notice | This notice needs a newer SBO to show. |

The server marks a notice read at its first answer. The game keeps it New for the rest of the Lua load.

When the read after a sign-in holds new notices, the banner says so after the live announcements, as an info one for
8 s: "2 new notices. Read them on the Online tab of the pause menu." A Read again press never shows it.

### Appeals

A sanction notice gets an Appeal row under it when its body carries the server's appeal text and a sanction id. Its
pane says each sanction takes one appeal within 6 months of the decision. A staff member who did not decide it answers
with a notice.

The first Select asks for a second one within 3 s. The second Select sends the appeal at the next tick where the API
client is free, before any other call. The player adds no words of her own in this build:

```
POST /v1/appeals
{"sanction_id":<id>,"text":"I ask SBO staff to review this sanction. Sent from the Notices page in game."}
```

The pane then says the server's answer:

| Answer | Pane |
| --- | --- |
| 200 with the appeal's id | Appeal sent. The staff answer comes as a notice. |
| 409 `already_appealed` | This sanction was already appealed. |
| 403 `too_late` | Too late to appeal: more than 6 months passed since the decision. |
| anything else | The SBO server did not take your appeal. Select to try again. |

Once an appeal is sent or answered, Select on its row says that state again and sends nothing.

sbo-api refuses the sign-in of a player under a play sanction (`403 banned`). A play sanction with an end gets its
Appeal row: once it ends she signs in again and has the rest of the 6 months, as its appeal text says. A play sanction
with no end gets no Appeal row, since the game could never send it.

## Commands

| Command | What it does |
| --- | --- |
| `sbo notices` or `sbo notices status` | One status line: `notices: <n> live announcements, <n> shown; <n> notices, <n> new; signed in` (or `not signed in`) |

Any other word answers `Use: sbo notices [status]`.

## Server routes

The three routes go through online.entry's API client (its `entry_api` export). The native part runs one call at a
time with the API token. Its allowlist (`native/src/online/entry/api.h`) takes these routes with these verbs only, on
the exact paths. A first 401 asks one fresh sign-in, then the same call again.

| Route | When | Answer read |
| --- | --- | --- |
| `GET /v1/announcements` | every 60 s while signed in and not seated | `{"announcements":[{"id":,"level":,"text":,"from":,"to":}]}`, the live ones |
| `GET /v1/notices` | once after each sign-in, at each Read again | `{"notices":[{"id":,"kind":,"at":,"read_at":,"body":,"sanction_id":}]}` (SBO-Server `docs/api.md`) |
| `POST /v1/appeals` | the second Select of an Appeal row | `{"appeal":<id>}`, or the error words above |

## How it works

`online/notices/wiring.lua` reads online.entry's `entry_api` and online.mmo's `realm_announcements` and `realm` at
call time. With online.entry off the module calls nothing. With online.mmo off it reads no relay list and counts EVE
as not seated, so it asks the server. It exports:

- `notices_tick(off)`: `main/pass.lua` calls it each 250 ms under `guarded('notices', ...)`. After `sbo off` it only
  hides the banner.
- `notices_block(words)`: the Notices block, listed in `main/input.lua`'s blocks of the Online page.
- `notices_banner`: the banner, set by the build step `banner`, which `main/ui.lua` runs last. It stays nil until then.

The sign-in check reads the first `auth=` line of the status file. It is the module's copy of the characters' check
(`characters/wiring.lua`).

| File | Holds |
| --- | --- |
| `mod/StellarBladeOnline/Scripts/online/notices/wiring.lua` | The manifest, the late reads, the exports |
| `mod/StellarBladeOnline/Scripts/online/notices/notices.lua` | The tick: the calls, the banner's timing, the new notices item, the Notices block, the appeals, the state |
| `mod/StellarBladeOnline/Scripts/online/notices/board.lua` | The two announcement lists merged by id, what is live, what comes next |
| `mod/StellarBladeOnline/Scripts/online/notices/inbox.lua` | The notices answer checked and sorted, each kind's row, which sanction offers an appeal |
| `mod/StellarBladeOnline/Scripts/online/notices/ui/banner.lua` | The banner on the kit |
| `mod/StellarBladeOnline/Scripts/online/notices/commands.lua` | `sbo notices` |

The native board of the relay's announcements is online.mmo's (`native/src/online/mmo/announce.h`). Its line in
`sbo-link.log` is `realm announce: <id> <info|warn|urgent> until <to_ms>`, never the text.

## Log lines

- `[SBO][NT] announcement <id> from relay|http skipped: <why>`: a record skipped, once per id, source and reason.
- `[SBO][NT] /v1/announcements: http <status>, asked again in 60 s`, with `no answer` in place of `http <status>` when
  none came; the same for `/v1/notices`. Each is written once until that route answers again.
- `[SBO][NT] <route>: not asked: <why>`: the API client refused the call, written once the same way.
- `[SBO][NT] /v1/appeals for sanction <id>: http <status> <error>: <state>`: each appeal's answer. `no answer` stands in
  place of `http <status>` when none came. The error word shows only when the answer has one. The state is `sent`,
  `twice`, `late` or `failed`. A refused call writes `not asked: <why>` after the colon.

## Tests

- `tests/lua/online/notices/board_test.lua`: the two lists merged by id, the lowest live id next, an id that leaves a
  list ended, one past its end, bad records skipped with one line each, control bytes read as `?`.
- `tests/lua/online/notices/notices_test.lua`: on fakes ticked each 0.25 s, the calls and their gates, the banner's
  times and sound, a lost or new view, an end while shown, `sbo off`, a failure logged once, the Notices block, Read
  again, the new notices item after a sign-in, the Appeal row and each server answer.
- `tests/lua/online/notices/inbox_test.lua`: each kind's row over the bodies of SBO-Server `docs/api.md`, a missing
  field, New for the Lua load, the newest 20 first, invalid notices left out, the Appeal row under a sanction that
  keeps the sign-in or gives it back and none under a play sanction with no end.
- `tests/lua/online/notices/ui/banner_test.lua`: the banner on a fake kit: its group, place, pieces and colours, `up`,
  `put`, `show` and `hide`.
- `tests/lua/online/notices/commands_test.lua`: `sbo notices` and its use line.
- `tests/lua/online/notices/off_test.lua`: a failure of this module at load or in its build step turns this module off
  alone.
- `tests/lua/online/mmo/mmo_test.lua` covers the `ann=` line read; `tests/native/online/mmo/announce_test.cpp`,
  `wire_test.cpp` and `session_test.cpp` cover the board, the wire 7 message and its hand-on;
  `tests/native/online/entry/api_test.cpp` covers the three routes of the allowlist.
