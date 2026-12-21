# Bug reports

A bug report goes from the game to the SBO server: a reason, the player's description and the end of her SBO logs.
Staff read it on the SBO server (SBO-Server `docs/moderation.md`, "Bug reports"). Nothing goes to GitHub or Discord.
The module is `online.bugreport`. Its player form is not built yet: until it is, `sbo bugreport` in the console makes
and sends a report.

## What players see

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
| 503 `storage_full` | `Bug report not sent: the SBO server has no room for reports. Try again tomorrow.` |
| 400 `bad_text` | `Bug report not sent: the SBO server refused a character in <log name or your description>.` |
| 400 `bad_request` or `https_required`, 413 | `Bug report not sent: the SBO server did not take its form. Update SBO.` |
| 401 | `Bug report not sent: the SBO sign-in failed. Try again later.` |
| 500 | `Bug report not sent: the SBO server failed. Try again later.` |
| no answer in 70 s | `Bug report not sent: the SBO server did not answer. Try again later.` |
| any other status | `Bug report not sent: the SBO server answered <status>.` |

A send is refused at once, with its own words, at the title screen, while the sign-in holds a ban, while SBO waits for
another answer from its server or while online.entry is off. `sbo bugreport status` gives the last send and how the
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
When the JSON escapes make the body too long, the largest log loses more lines from its start.

Before the preview, each text goes through `online/bugreport/clean.lua`:

- bytes that are not UTF-8 are removed, as are lone surrogates and overlong forms;
- a terminal's ANSI escapes (`ESC [` ... a final byte from `@` to `~`) are removed;
- every C0 control but tab and line feed is removed (the CR of a CR LF among them), as are DEL, the C1 controls,
  U+061C, U+200B to U+200F, U+2028 to U+202E, U+2060 to U+206F and U+FEFF;
- the user name in `C:\Users\<name>\` becomes `<user>`, in any case and with either slash (Proton's
  `C:\users\steamuser\` too), as does the name in Proton's `Z:\home\<name>\`;
- each line of another player's chat goes: the shared world's `realm chat say <who>: <text>` and
  `realm chat channel <who>: <text>` events, which `sbo-link.log` and the last events of `sbo-report.txt` hold.

These are the server's own text rules (SBO-Server `docs/api.md`, "POST /v1/bug-reports"), so a cleaned report passes
them. Her description goes through the same steps.

## How the last run ended

At each launch the native part moves the last run's `sbo-link.log` to `sbo-link.old.log`. At a process exit its
`DllMain` writes `worker stopped: process exit` as the last line, with ` (after a fault)` when the native part had
faulted. `last_run()` reads the end of `sbo-link.old.log`: `exit`, `fault`, `cut` (no such line: the process ended
without it, as a crash, a kill from the task manager or a power cut do) or nil (no `sbo-link.old.log`). The form can
offer a report at the launch after `cut`.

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

The send writes the previewed body to `sbo-bug-report.json` in the mod folder, then asks online.entry's API client
(its `entry_api` export) for `POST /v1/bug-reports` with no body. The native part
(`native/src/online/entry/api.h`) takes that route with its body from the file: the glue reads it (at most 2097152
bytes) and deletes it, then posts the call with the API token like every Online entry call. A first `401` asks one
fresh sign-in and posts the same body again. The module deletes the file once the answer comes. Each Lua load deletes one left behind.

Log lines start with `[SBO][BR]`. They give the state, the body's size and the number of logs, never her words.

## Tests

- `tests/lua/online/bugreport/clean_test.lua`: the text rules, checked against the server's own refusal rule over
  every byte value and every two-byte and three-byte sequence.
- `tests/lua/online/bugreport/report_test.lua`: the collection over real files (the caps, the line starts, the
  escapes, the six names only), the send's refusals and each server answer's words, the call that never answers,
  `last_run()` and the length of every word in every language.
- `tests/lua/online/bugreport/bugreport_test.lua`: `sbo bugreport` and the console handler that gives it its whole text.
- `tests/lua/online/bugreport/off_test.lua`: a failure of this module at load turns this module off alone.
- `tests/native/online/entry/api_test.cpp`: the route and its body from the file, from 1 byte to 2 MiB, never as hex.
