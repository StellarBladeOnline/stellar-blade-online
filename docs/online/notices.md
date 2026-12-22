# Announcements and notices

The module `online.notices` shows what the SBO server holds for players in Online. SBO staff's announcements show as
a banner over the game and its menus. The player's own notices (sanctions, lifts, appeal answers, staff messages) are
listed on the Online page of the pause menu. Each sanction that keeps the sign-in or gives it back has an Appeal row
there. A staff kick or a play ban shows the sanction card over the paused game. A chat mute shows on the banner and
as a [notice](../players/interface.md#notices).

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
  online.entry's client is ready (the sign-in holds, no ban is known, no flow call can come) and not busy with another
  call. A failed call is asked again 60 s later.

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

sbo-api refuses the sign-in and every other call of a player under a play sanction (`403 banned`), the notices and
the appeal included. A play sanction with an end gets its Appeal row: once it ends she signs in again and has the rest
of the 6 months, as its appeal text says. A play sanction with no end gets no Appeal row, since the game could never
send it.

## The sanction card

The sanction card says why staff removed her from the shared world or banned her from Online. It comes with the
relay's `bye kicked` (realm wire 8), with a realm join refused for a ban, with a sign-in refused for a ban
([The sanction card](mmo.md#the-sanction-card)) and with a call of the Online flow refused for a ban
([Online entry](entry.md#bans)). It never names a staff member: it is signed "SBO staff" and, when it
has one, the case number.

The module reads three lines of the status file each 250 ms: `rcard=` (the realm's last card), `acard=` (the
sign-in's) and `okick=<none|wait|shown> <n> <dim 0|1>` (online.saves' kick hold, see
[Kicked: the card, then the title](mmo.md#kicked-the-card-then-the-title)).

- In Online, while the hold says `shown`, the game is paused. The module dims the screen with SB's loading fade
  (`LoadingScreenFadeAuto`: from 0 to 0.7 over 0.5 s, tag None, a lifetime of 130 s) and hides its throbber and game
  tips. It sends the fade's FGuid with `saves online dim <A> <B> <C> <D>`, so the hold ends that dim. Then the card
  shows on SB's own popup `WB_Common_Popup` with one button (ButtonType 1): Return to title. The button asks `saves
  online kick`. A Lua load shows the card again, since the game stays paused, with no second dim once the hold's
  line says `1` (it holds the first dim's FGuid). The card goes once the hold ends. After the press it never shows
  again, though the hold's line still says `shown` until the native part's next frame.
- A sign-in refused with a card shows it once per refusal, at the title or wherever the sign-in ran, with no pause and
  no dim. Its one button is Close. The first read after a Lua load only remembers the count. While the hold's card
  shows, it waits.
- A realm join refused with a card returns to the title with no card in the world. Its card shows once at the title,
  once no hold is under way, with no pause and no dim. Its one button is Close. A realm card the hold never showed
  (the hold refused or given up) does the same. The first read after a Lua load only remembers the count.
- A call of the Online flow refused with a card (her Online entry, Try again, a Play) shows it once per refusal, with
  no pause and no dim, then the flow's banned pane shows under it. Its one button is Close. The module reads it from
  online.entry's `entry_card` export: the last such card with the count of them in this Lua load, which starts at 0.
  While another card shows, it waits.

The popup's title is "Removed from the shared world" for a kick, "Banned from Online" for a ban. Its lines:

| Kind | Lines |
| --- | --- |
| `kick` | Reason: the reason. Rule n, when it has a rule |
| `ban` | Reason: the reason. Rule n, when it has a rule. Ends date and time (her local time), or Permanent. "You can appeal from the Notices page." when it offers an appeal: she sends it once the ban has ended, since the server refuses her Notices page while it holds |
| `ban_owner` | "The owner of the Steam license you play on is banned from Online." Ends date and time, or Permanent. "You can play Online again when that ban ends." when it has an end. Never the owner's reason, rule or case |

Under the lines comes the signature: "SBO staff", or "SBO staff, case n". A `<` or `>` of the reason is dropped on
screen: SB's rich text would read it as a tag. When SB's popup cannot be made (logged once), the kit's panel shows the
same words.

While the card shows it holds the game's input with the mouse cursor. `main/keys.lua` and `main/input.lua` give it
every key, pad button and click first. Enter, Esc, a pad's A or B and a left click on the button press it. Every other
key, button and click does nothing. A press in the first second after it shows does nothing: a press made in play
before it opened never answers it.

## The chat mute

A chat sanction cuts her chat lines on the relay. When staff mute her while she is seated, the relay sends the card of
her mute at once (realm wire 8, the `rmute=` line: see [SBO shared world](mmo.md#the-chat-mute)). Its notice shows on
the banner at once as a warning for 12 s, in front of what waits. An announcement or a count it cuts short shows again
from the start after it:

- head: "Muted in the chat until" the end in her local date and time, or "Muted in the chat" with no end;
- text: "Reason:" and the reason, then the rule ("Rule 4.2", when it has one) with "SBO staff" or "SBO staff, case n".

The head shows as a notice too, or the line above EVE while the UI is down. When the mute ends, by a lift
or at its end, the banner says "The chat is open again." as an info for 8 s, as does a notice. The end is said only
after a mute was said this Lua load. A reason the SBO server's cleaning left empty reads "No reason given." in her
language.

The relay's messages count on the `rmute=` line. The first read of a Lua load only takes the count: the mute in force
then is said by the notices. The answer of `GET /v1/notices` (once after each sign-in, at each Read again) lists her
live sanctions: `{"scope":"chat","until":<Unix s or null>,"reason":}`. The first chat one shows on the banner as a
warning for 12 s, after the live announcements, with the same head and the reason over "SBO staff": that answer holds
no rule and no case. It is the fallback for a mute that came while she was not seated.

One mute is said once a Lua load, from the relay or from the notices: both name it by its end. The game never pauses
for it.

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

`online/notices/wiring.lua` reads online.entry's `entry_api` and `entry_card` and online.mmo's `realm_announcements`
and `realm` at call time. With online.entry off the module calls nothing. With online.mmo off it reads no relay list
and counts EVE as not seated, so it asks the server. It exports:

- `notices_tick(off)`: `main/pass.lua` calls it each 250 ms under `guarded('notices', ...)`. After `sbo off` it only
  hides the banner. The chat mute's feed line goes through the runtime's `M.tell` (`main/base.lua`).
- `notices_block(words)`: the Notices block, listed in `main/input.lua`'s blocks of the Online page.
- `notices_banner`: the banner, set by the build step `banner`, which `main/ui.lua` runs after every group of ours but
  the card. It stays nil until then.
- `sanction_card`: the card's input (`is_open`, `nav`), set by `new`. Its view is made by the build step `card`, which
  `main/ui.lua` runs last, so the card draws over the banner. `notices_tick` shows, hides and remakes it.

The sign-in check reads the first `auth=` line of the status file. It is the module's copy of the characters' check
(`characters/wiring.lua`).

| File | Holds |
| --- | --- |
| `mod/StellarBladeOnline/Scripts/online/notices/wiring.lua` | The manifest, the late reads, the exports |
| `mod/StellarBladeOnline/Scripts/online/notices/notices.lua` | The tick: the calls, the banner's timing, the new notices item, the Notices block, the appeals, the state |
| `mod/StellarBladeOnline/Scripts/online/notices/board.lua` | The two announcement lists merged by id, what is live, what comes next |
| `mod/StellarBladeOnline/Scripts/online/notices/inbox.lua` | The notices answer checked and sorted, each kind's row, which sanction offers an appeal |
| `mod/StellarBladeOnline/Scripts/online/notices/ui/banner.lua` | The banner on the kit |
| `mod/StellarBladeOnline/Scripts/online/notices/card.lua` | The `rcard=`, `acard=`, `okick=` and `rmute=` lines read, which card shows when (the Online flow's included), its words, each new chat mute message once, the mute notices |
| `mod/StellarBladeOnline/Scripts/online/notices/ui/card.lua` | The card on SB's popup or the kit's panel, its dim, its button and its input |
| `mod/StellarBladeOnline/Scripts/online/notices/engine.lua` | SB's loading fade as the dim, its throbber and tips hidden |
| `mod/StellarBladeOnline/Scripts/online/notices/commands.lua` | `sbo notices` |

The native board of the relay's announcements is online.mmo's (`native/src/online/mmo/announce.h`). Its line in
`sbo-link.log` is `realm announce: <id> <info|warn|urgent> until <to_ms>`, never the text.

## Log lines

- `[SBO][NT] announcement <id> from relay|http skipped: <why>`: a record skipped, once per id, source and reason.
- `[SBO][NT] /v1/announcements: http <status>, asked again in 60 s`, with `no answer` in place of `http <status>` when
  none came; the same for `/v1/notices`. Each is written once until that route answers again.
- `[SBO][NT] <route>: not asked: <why>`: the API client refused the call, written once the same way.
- `[SBO][NT] card: <kind> shown[ over the hold]`, `card: Return to title asked` (or `not asked: <why>`), `card: no dim:
  <why>`: the sanction card. No line holds its reason or a staff member's name.
- `[SBO][NT] /v1/appeals for sanction <id>: http <status> <error>: <state>`: each appeal's answer. `no answer` stands in
  place of `http <status>` when none came. The error word shows only when the answer has one. The state is `sent`,
  `twice`, `late` or `failed`. A refused call writes `not asked: <why>` after the colon.

## Tests

- `tests/lua/online/notices/board_test.lua`: the two lists merged by id, the lowest live id next, an id that leaves a
  list ended, one past its end, bad records skipped with one line each, control bytes read as `?`.
- `tests/lua/online/notices/notices_test.lua`: on fakes ticked each 0.25 s, the calls and their gates, the banner's
  times and sound, a lost or new view, an end while shown, `sbo off`, a failure logged once, the Notices block, Read
  again, the new notices item after a sign-in, the Appeal row and each server answer, the chat mute on the banner once,
  the relay's mute at once in front of an announcement with its feed line, its end said only after a mute was said,
  one mute said once from either source, the card's view driven at each tick (the Online flow's card included) and
  stopped at `sbo off`.
- `tests/lua/online/notices/card_test.lua`: the `rcard=`, `acard=`, `okick=` and `rmute=` lines, the card's words for
  each kind in every language, an empty reason, which card shows when (the Online flow's once per new count from the
  first), each new chat mute message once, the mute notices.
- `tests/lua/online/notices/ui/card_test.lua`: the card on a fake SB popup and on the kit's panel: its words, one
  button, the dim made once with its FGuid sent, the input held, the dead first second, each press, the removal and
  the input given back, a remake after a root build.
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
