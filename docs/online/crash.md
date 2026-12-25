# Crash reports

SBO can send a report to the SBO server after the game crashed. It does so only when you agreed. Nothing here was tested
in the game yet.

## The question

The title screen asks once a game start while `crash_reports=ask`, the default. It comes after the first-launch
[guide](../players/interface.md#guide) and before the [coop saves](../players/playing-with-a-friend.md#coop-saves)
question.

| Choice | What it writes in `sbo-settings.txt` |
| --- | --- |
| Don't send, Esc or B | `crash_reports=off` |
| Send crash reports | `crash_reports=on` |
| No key for 60 s, the title screen left, `sbo ui reset` or `sbo off` | nothing: the next start asks again |
| The game takes the focus before a key was pressed | nothing: it shows again 5 s later, three times in all |

The cursor starts on Don't send. Up, Down, Enter or Space, the D-pad, A and a left click work. A choice counts from 1 s
after the question shows. If the file cannot be written, a notice says so and the setting stays `ask`.

Change it later in the pause menu: Online, Session, Crash reports. The SBO menu's Settings tab has the same row. It also
changes in Online ([Settings](../players/settings.md#online-locks-the-settings)). Off counts at once for a report that
was not sent yet. The next start deletes its file.

## What a report holds

- your Steam ID, which the server takes from your sign-in;
- the last 256 KiB of SBO's own log of the run that crashed (`sbo-link.old.log`);
- the time of the crash and, when Unreal wrote its crash details, the type, the message, the seconds played, the call
  stack and its hash, the graphics card and its driver version.

Taken out before the report is written:

- the Windows user name in paths;
- the names of your installed mods: in the list of `.pak` files, in the paths of DLLs and in the names of save files. A
  save file keeps its name only when it belongs to the game or SBO. In the call stack, a DLL that SBO does not know
  reads `other`;
- your PC's IP address, which the game writes in front of the crash message.

A SteamID in the log keeps its last 4 digits. A join code keeps its first 3 characters. The names of players you met can
stay in the log. The rest of the crash message stays as Unreal wrote it. The crash dump itself is never read or sent.

The server keeps a report for 90 days. Its backups keep it 30 days more. Only the SBO team reads it.

## When it is sent

1. At game start the mod looks for a crash that Unreal or UE4SS recorded during the last run. A freeze, a power cut or
   a game closed by the task manager is no crash.
2. With `crash_reports=on` it writes `sbo-crash-report.json` in the mod folder. That file is exactly what is sent. You
   can open it.
3. It is sent once SBO has signed in for another reason, such as Online or public play. A report never starts a sign-in.
4. The file is deleted before the report is sent. It comes back only when the server's answer proves that nothing was
   stored. The next start then tries again.

A game start sends one report at most. A report older than 7 days is deleted. A newer crash replaces a report that still
waits. `sbo-link.log` has one `crash report:` line for each step. It never holds the report or the sign-in token.

## How it works

- `mod/StellarBladeOnline/Scripts/online/crash/ask.lua` is the question. Lua writes the setting and does nothing else.
  `online/saves/wiring.lua` puts the question in front of the coop saves' question, so it gets the same keys. With
  `online.saves` off, it does not show.
- `native/src/online/crash/report.h` reads the setting, finds the run's time window, cleans the texts, builds the body
  and decides what each answer means. It is pure.
- `native/src/glue/crash.h` is the Windows side: the crash folders, the files and `POST /v1/bug-reports`. It runs behind
  a fault guard. `sbo-crash-report.busy` exists only while a report is made. One that is still there at the next start
  means that the last try died, so that start makes no report.
