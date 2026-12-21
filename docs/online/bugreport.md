# Bug reports

A bug report goes from the game to the SBO server: a reason, the player's description and the end of her SBO logs.
Staff read it on the SBO server (SBO-Server `docs/moderation.md`, "Bug reports"). Nothing goes to GitHub or Discord.
The module is `online.bugreport`. Players use its form on the pause menu's Online tab (Help, Report a problem) or
on the SBO menu's Help tab (F5), in Online too. `sbo bugreport` in the console makes and sends a report
too.

## The form

The form follows the approved mock of 2026-12-21. It is a sub-page of the pause menu's Online page
(`ui/kit/online_page.lua`), opened by Help's Report a problem, in the layout of the game's Settings page with Help
selected in the left list:

| Row | Value | Left or right | Enter, A or a click |
| --- | --- | --- | --- |
| Header: Report a problem | | | |
| Reason | Crash, Visual bug, Connection, Coop, Online or Other | The previous or next one | The next one |
| Description | A text box of several lines (two rows high) with its count `0/2000` right-aligned under it | Nothing | The box gets the keys |
| Header: What will be sent | | | |
| One compact line a log that goes | Its size in KB, `, the end of the file` when only its end goes | Nothing | The refusal beep |
| SBO and game versions, a compact line | `<SBO version> · 1.5.0` | Nothing | The refusal beep |
| Send to staff | Confirm | Nothing | Sends |

The log lines are 64 units high, drawn by the mod. With all six logs, the versions line and the answer line, Send to
staff stays inside the rows window. Under Send to staff an answer line shows what came of the last Confirm: a refusal
in red, the sending words, then `Bug report 12 sent. Thank you.` in teal or the server's answer in red. New words in
the box empty it. A sent report empties the description, unless new words were written since the send. Under the rows,
right-aligned, the key hints read `◀ ▶ Change    Enter Select    Esc Back`. The pane shows Report a problem and the
mock's words (where the report goes, who reads it, the user name out of the paths, no chat, 90 days, 3 a day).

Confirm with an empty or blank description plays the refusal beep and the answer line says
`Write first what happened.` Otherwise it makes the report again from the logs, the reason and the words now, then
sends it. A refusal of the send (below) shows its words on the answer line. The server's daily limit is an answer to a
send that went: it shows there too, after the sending words.

The box is UMG's `MultiLineEditableTextBox` (read in the build's code: its class and its `GetText`, `SetText`,
`SetHintText` and `SetIsReadOnly`). Enter types a new line in it. While the box has the keys, Esc alone ends the
typing on the keyboard. A click off the box ends it too and acts as a click. The other keys, the mouse wheel, the
mouse moving, a held direction and a drag do nothing on the page. The box keeps 2000 characters. The pad's words go
to the form's pad keyboard (`online/bugreport/ui/keys.lua`, its copy of the chat's): the first word shows it under
the row, at once when A started the typing. The D-pad moves, A types the key, B deletes one character (with nothing
typed it ends the typing), Y types a space, Done ends it. A typing the pad started gives the box no focus.

Q and E are the game's tab keys on the keyboard (`UI_LeftShoulder` and `UI_RightShoulder`, LB and RB on a pad). While
the box types, the form calls the native part's `sbo_pause_typing` each frame. The pause menu's hook
(`native/src/ui/pause_tab.h`) then drops both on the Online and Shop tabs for 500 ms after the last call, so they type
in the box and never switch the tab. An older `StellarBladeOnline.dll` without that export leaves them to the game.

In Online the Online page shows Help with Report a problem as its only row. The SBO menu's Help tab (F5) does the same
(`ui/kit/hub_help.lua`, its `online`).

### On the SBO menu (F5)

Report a problem on the Help tab opens the same form as a page. `online/bugreport/ui/hub_box.lua` draws it in the
column of the menu's rows, in the layout of the table above: the description two rows high with its box of several
lines and its count, one compact line a log, then Send to staff with the answer line under it. The mock's words (where
the report goes and the rest) stand under the answer line, since this menu has no pane. The key hints at the bottom are
the game's own hint parts with Change, Select and Back.

| | Pause menu page | SBO menu page |
| --- | --- | --- |
| Up and down | Every row, the log lines too | Reason, Description and Send to staff |
| A click on Reason | The previous reason on the left half of its value, the next one on the right half | The next one |
| Pad keyboard | Yes | No |

The box is the kit's field of several lines (`ui/kit/kit.lua`, `b.field` with `multi`), read-only until Enter on
Description or a click on it gives it the keys. W, A, S, D, Z, Q, E, F and Space type there then (`main/keys.lua`).
Enter starts a new line. Esc ends the typing. A click off the box ends it too and acts as a click. Closing the menu or
changing its tab ends it and hides the form.

At the launch after a run that ended as `cut` (below), a notice says once, as soon as a world shows, that the game did
not close normally and where Report a problem is: pause menu, Online, Help, Report a problem. That way exists in
Online and outside it.

## The console

```
sbo bugreport <reason> [<description>]
sbo bugreport send
sbo bugreport status
```

`<reason>` is one of `crash`, `visual`, `connection`, `coop`, `online` or `other`. The words after it are the
description, at most 2000 characters (more are cut). The first command only makes the preview. Nothing leaves the PC:
the answer lists each log that would go with its size, marks the logs cut to their end and names the logs that were
not found. For example:

```
bug report ready, 1.4 MB, crash, 30 characters of description: UE4SS.log 412.0 KB (its end), sbo-link.log 30.2 KB;
not found: sbo-fight.log, sbo-quests.log, sbo-report.txt. ...
```

`sbo bugreport send` sends that preview, exactly as it was made. A second send needs a new preview. The answer of the
SBO server comes as a notice in the game's language:

| Server answer | Notice (English) |
| --- | --- |
| 200 | `Bug report 12 sent. Thank you.` |
| 429 `daily_limit` | `Bug report not sent: 3 reports a day at most. Try again in 5 h.` (hours rounded up) |
| 403 `banned` | `Bug report not sent: SBO has banned this account.` |
| 429 `rate_limited` | `Bug report not sent: 10 sends an hour at most. Try again in 30 min.` (minutes rounded up) |
| 507 `share_full` | `Bug report not sent: your reports on the SBO server fill your 16 MB. Each one is kept 90 days.` |
| 503 `storage_full` | `Bug report not sent: the SBO server has no room for reports now. Try again later.` |
| 408 `too_slow` | `Bug report not sent: it took more than 30 s to reach the SBO server. Try again later.` |
| 409 `report_in_progress` | `Bug report not sent: the SBO server is still taking your last report. Try again in a moment.` |
| 404 `not_found` | `Bug report not sent: this SBO server does not take bug reports.` |
| 400 `bad_text` | `Bug report not sent: the SBO server refused a character in <log name or your description>.` |
| 400 `bad_request` or `https_required`, 413 | `Bug report not sent: the SBO server did not take its form. Update SBO.` |
| 401 | `Bug report not sent: the SBO sign-in failed. Try again later.` |
| 500 | `Bug report not sent: the SBO server failed. Try again later.` |
| no answer in 70 s | `Bug report not sent: the SBO server did not answer. Try again later.` |
| any other status | `Bug report not sent: the SBO server answered <status>.` |

A send is refused at once, with its own words, at the title screen, while the sign-in holds a ban, while SBO is not
ready to reach its server (the Online entry's flow open or loading), while SBO waits for another answer from its
server or while online.entry is off. `sbo bugreport status` gives the last send and how the
game's last run ended (below).

A report works from any save. Sending signs in to SBO with Steam when no sign-in holds, as the Online entry's calls do
([SBO sign-in](auth.md#when-the-mod-signs-in)).

## What goes out

The server takes six logs (SBO-Server `bug_log_names`). The report sends each one that exists and is not empty:

| Log | Where |
| --- | --- |
| `UE4SS.log` | `ue4ss/`, two folders above the mod's |
| `sbo-link.log`, `sbo-link.old.log`, `sbo-fight.log`, `sbo-quests.log`, `sbo-report.txt` | `Mods/StellarBladeOnline/` |

`sbo-report.txt` exists only after `sbo report` in this run. The whole JSON body is at most 2 MiB (2097152 bytes). The
small logs go whole. The room they leave is shared between the large ones, which keep their end, starting at a line.
A kept end with no line end in it (one line longer than the room) keeps its end from a character's start. When the
JSON escapes make the body too long, the largest log loses more lines from its start (or, with no line end, only
what is over).

The first log that goes starts with one line of SBO's own: `[SBO bug report] SBO <version>, made for Stellar Blade
1.5.0 (Steam build 26123051)`. The server takes no other field, so the versions go there.

Before the preview, each text goes through `online/bugreport/clean.lua`:

- bytes that are not UTF-8 are removed, as are lone surrogates and overlong forms;
- a terminal's ANSI escapes (`ESC [` ... a final byte from `@` to `~`) are removed;
- every C0 control but tab and line feed is removed (the CR of a CR LF among them), as are DEL, the C1 controls,
  U+00AD, U+034F, U+061C, U+115F, U+1160, U+180E, U+200B to U+200F, U+2028 to U+202E, U+2060 to U+206F, U+3164,
  U+FDD0 to U+FDEF, U+FEFF, U+FFA0, U+FFF9 to U+FFFB, U+1D173 to U+1D17A, the tags U+E0000 to U+E007F and the last
  two code points of every plane (U+FFFE, U+FFFF, U+1FFFE, U+1FFFF and so on to U+10FFFF);
- the user name in `C:\Users\<name>\` becomes `<user>`, in any case and with either slash (Proton's
  `C:\users\steamuser\` too), as does the name in Proton's `Z:\home\<name>\` and Linux's `/home/<name>/` where the
  home folder starts a path (a folder named Home inside a path, such as `/Game/UI/Home/`, keeps the name after it);
- each line of another player's chat goes: the shared world's `realm chat say <who>: <text>` and
  `realm chat channel <who>: <text>` events, which `sbo-link.log` and the last events of `sbo-report.txt` hold.

These are the server's own text rules (SBO-Server `docs/api.md`, "POST /v1/bug-reports"), so a cleaned report passes
them. Her description goes through the same steps.

## How the last run ended

At each launch the native part moves the last run's `sbo-link.log` to `sbo-link.old.log`. At a process exit its
`DllMain` writes `worker stopped: process exit` as the last line, with ` (after a fault)` when the native part had
faulted. `last_run()` reads the end of `sbo-link.old.log`: `exit`, `fault`, `cut` (no such line: the process ended
without it, as a crash, a kill from the task manager or a power cut do) or nil (no `sbo-link.old.log`). After `cut`
the notice above offers the form, once a Lua load.

A launch overwrites `UE4SS.log`, so after a crash the report holds the new run's `UE4SS.log`, not the crashed run's.
The server's list has no name for an older `UE4SS.log`.

## How it works

`online/bugreport/wiring.lua` builds `online/bugreport/report.lua` over the mod's folder and UE4SS's folder and sets
the export `bugreport` for the form:

- `preview(reason, description)`: the report, or nil and why. Its table is `{reason, description, logs, bytes,
  missing}`; each log is `{name, text, bytes, size, whole}` (`bytes` of the text that goes, `size` of the file,
  `whole` when nothing was left out). It replaces the last preview not sent.
- `send()`: true and the sending words, or false and the words why not.
- `last()`: `{state, text, report}` of the last send (`sending`, `sent` or `failed`; `text` in the menu's language;
  `report` the server's number once sent), or nil.
- `last_run()`: how the game's last run ended (above).
- `reasons`: the six reason ids. Their names are `T.<language>.bugreport.reasons`.
- `form`: the form (`online/bugreport/ui/form.lua`), which `main/input.lua` gives the Online page as its `report`.
- `pad(word)`: the pad's words while the description is typed (`main/input.lua`'s `pad_event`); true when taken.

The send writes the previewed body to `sbo-bug-report.json` in the mod folder, then asks online.entry's API client
(its `entry_api` export) for `POST /v1/bug-reports` with no body. The native part
(`native/src/online/entry/api.h`) takes that route with its body from the file: the glue reads it (at most 2097152
bytes) and deletes it, then posts the call with the API token like every Online entry call. A first `401` asks one
fresh sign-in and posts the same body again. The module deletes the file once the answer comes. Each Lua load deletes one left behind,
with `sbo-bug-report.json.tmp`, the temporary file a write leaves when its rename fails.

Log lines start with `[SBO][BR]`. They give the state, the body's size and the number of logs, never her words.

## Tests

- `tests/lua/online/bugreport/clean_test.lua`: the text rules. Over every code point from U+0001 to U+10FFFF it
  removes exactly those the server's refusal rule names.
- `tests/lua/online/bugreport/report_test.lua`: the collection over real files (the caps, the line starts, the
  escapes, the six names only), the send's refusals and each server answer's words, the call that never answers,
  `last_run()` and the length of every word in every language.
- `tests/lua/online/bugreport/bugreport_test.lua`: `sbo bugreport` and the console handler that gives it its whole text.
- `tests/lua/online/bugreport/ui/form_test.lua`: the form's rows in the mock's order, the reason's roll, the empty
  description refused on the answer line, the send and its answer, the typing with its hold and the pad keyboard, the
  crash notice said once.
- `tests/lua/online/bugreport/ui/hub_box_test.lua`: the form on the SBO menu over a fake kit (its rows and lines, Send
  to staff under the last one, the answer line, the box, the input, the text to the form, the input given back).
- `tests/lua/ui/kit/hub_help_test.lua`: Report a problem on the SBO menu's Help tab over a fake form and view, alone in
  Online, with its key hints, its focus, its mouse and the ways the typing ends.
- `tests/lua/main/menu_test.lua`: the same page opened, typed in, sent and left through `main.lua`.
- `tests/lua/ui/kit/kit_test.lua`: the kit's field of several lines (its style, read-only until typed).
- `tests/lua/online/bugreport/ui/keys_test.lua`: the pad keyboard model, its copy of the chat's test.
- `tests/lua/ui/kit/online_page_test.lua`: Report a problem's sub-page over a fake form (the box, the compact lines,
  the answer line, the hints, six logs that fit, the typing and the guards that hold while it types, the pad keyboard
  drawn, the ways out).
- `tests/native/ui/pause_tab_test.cpp`: the shoulders dropped on tabs 9 and 10 while a box types, for 500 ms.
- `tests/lua/online/bugreport/off_test.lua`: a failure of this module at load turns this module off alone.
- `tests/native/online/entry/api_test.cpp`: the route and its body from the file, from 1 byte to 2 MiB, never as hex.
