# Online entry

The module `online.entry` puts an Online entry on SB's title menu. Choosing it opens the Online flow: the sign-in with
the SBO server, the account ID, the three character slots, then the load into SBO Xion. The entry also logs what
reaches it, for the game test of the title menu.

It needs the Steam link and the native part. The flow needs the SBO sign-in, which every build has (see
[SBO sign-in](auth.md)). `sbo off` collapses the entry again.

## What it does on the title menu

SB's title menu (`WB_Lobby_Menu_Set`) has 14 fixed buttons. One of them, `WB_Lobby_Menu_Btn_ShortCut`, is collapsed
and SB binds no action to it: the game's code has no handler for it and does nothing when it is accepted. The module
shows that slot with the text Online in the menu's language. SB's `RefreshMenuItem` sets the buttons' visibility again
each time it runs, so a post-hook on it shows the slot again. The module never uses the `TestMap` or `PSN` slots: both
start SB actions.

Two more post-hooks log what reaches the menu's slots: `EventNotification` (`PressAccept` and the other events) and
`EventWidgetFocusActive` (the slot that takes the focus). Each line says whether SB's last input was a gamepad
(`SBBlueprintLibrary::IsLastInputDeviceGamepad`, which reads no when the title has no SB player controller).

Once a title visit it also logs the classes of the player controller, the pawn and the game mode. The same line says
whether the controller is an `SBPlayerController`.

## The Online flow

The flow opens on the title, on SBO's kit (`online/entry/flow.lua` holds the logic, `online/entry/ui/screen.lua` draws
it). Its list and its creator show on the Online map over SB's lit menu stage. A message on the title shows over a dark
shade; on the map nothing dims the stage. Up and down move, left and right change the character, Enter, Space or A picks, Esc or B goes back, a left
click picks a row or a slot. While the cursor is on the text box it takes the keys. The game's input comes back once the
flow closes. The mouse cursor shows while the flow has the input. SB takes the input back when the player returns from
another window. The kit then takes it again within 0.5 s, so the flow stays open.

1. Connect. The flow asks `GET /v1/me/account`. The native part signs in first when no sign-in holds. A build without
   the sign-in, a server that does not answer, a closed world (`503 world_unreachable`), a refused mod version or a
   server error each show a message with Try again and Back. Solo play stays open. A ban shows the banned pane (see
   [Bans](#bans)). Each entry asks the server this way before anything loads, also with a token kept from earlier.
   With the slots read, the flow loads the Online map in one level load (`online/entry/map/`):
   - the `zSBO_Online` pak must be in `~mods` or `LogicMods` (`core/pak_gate.lua`);
   - the native part adds the `onlinemap` rows (`native/src/online/entry/map/map_rows.h`): the world row
     `SBO_Online` (UMapPath `/Game/SBO_Online/Online_Studio.Online_Studio`), the type-5 zone row `Zone_SBO_Online`
     and the env row `SBO_Online_Arrival` whose ZoneList is that zone. Lua reads them back;
   - `sbo-online.txt` gets no character data, only the map's arrival: camp `SBO_Online_Arrival` and the spot of the
     pak's spawn point `SBO_OnlineStudio`. SB's load takes the camp's ZoneList as the zone, so it opens the map;
   - `saves online B07 1`, then SB's Continue once the slot line says `saves=online`.
   SB's loading screen with the connect lines stays up until EVE stands on `/game/sbo_online/online_studio`. There
   EVE (the pawn) is hidden and her movement is off (`SetActorHiddenInGame`, `DisableMovement`), so she never falls
   or shows. The characters module enters SB's menu stage the way SB's game menu does (`character_title.enter`: the
   map's `BP_Studio_GameMenu`, found by its StudioTag, SB's HUD hidden, the stage EVE dressed) and holds it for the
   flow: no in-game creator opens and no character is worn on that map. The black lifts and the slots show once the
   stage answers on (20 s at most, else the failed message). Back does nothing once Continue is sent. Try again on the
   map reads the slots again with no load. A missing pak shows a message that says so. Refused rows, no
   `saves=online` in 30 s, the title still shown 60 s after Continue or a load that ends on another map shows the
   failed message and asks `saves online off`.
2. Account ID. With no ID yet, one text box asks for it. The screen says that the ID is permanent. `PUT
   /v1/me/account` stores it; a taken or refused ID is said under the box. A name sanction (`403 name_sanction`) is a
   message with Try again and Back: only staff lift it.
3. Slots. `GET /v1/me/characters` gives three slots, drawn in the layout of SB's Load Game list. A filled slot shows
   the character's name and level, the character and the play time, the last place and the last login date. The server
   sends the last place as the realm map hash in decimal; `online/entry/place.lua` names it by its region in
   `core/regions.lua` (`entry.places` in the menu's words), else it shows `-`. A deleted
   slot shows its restore deadline. An empty slot says so.
   - A filled slot offers Play and Delete. Delete asks for the character's name typed again, then sends `DELETE
     /v1/me/characters/<id>`. The server keeps the character 7 days.
   - A deleted slot offers Restore (`POST /v1/me/characters/<id>/restore`). Past its `purge_at` the server answers
     `410` until it purges the character: the slot then says that it is being deleted and offers Back alone.
   - An empty slot opens the create screen: the character's name (free, not unique) and the character from the
     characters module's roster (EVE first). `POST /v1/me/characters` creates it.
4. Play. The flow sends `POST /v1/me/characters/<id>/select`, then reads `GET /v1/me/online?character=<id>` and writes
   `sbo-online.txt` from it (`online/entry/shell.lua`, in the format of `native/src/online/saves/shell.h`). The arrival
   camp is the server's `camp` when its map and alias pass `shell.h`'s name rule and the mod knows that camp's spot (the
   server keeps none). Else it is camp `Xion_10_EnvS_060` of `E04`. The log line says which and why. It asks
   `saves online play <Zone_SBO_Online's FName index>` (online.saves, `native/src/online/saves/play.h`): the file
   written into the template kept from the connect's read over `StellarBladeOnln00.sav`, then SB's in-game reload
   `0x141cf2610` of that file, only while the client stands in `Zone_SBO_Online`. The flow's screen closes. SB loads
   the shell in its own Xion. Once EVE stands there the flow asks SBO Xion's enter warp (`sbo xion city`), then
   `realm on` once EVE stands in SBO Xion. SB's loading screen with "Loading SBO Xion..." stays up through both loads.

The way home from a mission takes the same road (`entry_home`, asked by story.escalation, see
[Mid-mission play in Online](../story/escalation.md#mid-mission-play-in-online)). `sbo-online.txt` still holds the state
of the last Play. So the flow reads `GET /v1/me/online` of the played character again and writes the file from it. It
selects nothing and sends nothing of the mission to the server. Then it asks `saves online hub <index> <number>` with
the FName of the zone EVE stands in, behind SB's loading screen, and goes on as after a Play. Most of SB's zone names
end in a number (`Zone_WLA_10`), which SB keeps apart from the name's index. SB's reload shows the title's map for some
seconds. Until that shows, the flow waits 10 s. Without it the screen goes, she
plays on where she is and story.escalation asks again later. The native guard refuses the reload while a cutscene plays.
The same guard runs before the save is written, so a refused trip leaves the Online save as it is. `sbo off` ends a trip
SB has not started yet. After `sbo on` story.escalation asks again.
The log lines start with `entry: flow: home:`. Not tested in the game yet.

The export's `fresh(on)` does the first half alone: it reads the state and writes the file. story.replay asks it before
[a mission's start](../story/replay.md#a-missions-start-in-online), which is made from the same file.

A reload SB never starts in 60 s (its guard refused it: sbo-link.log has the `online play` line), a missing
`Zone_SBO_Online` name or a refused word shows the failed message on the map with Try again.

### Bans

SBO-Server refuses every player route of a player under a play sanction with `403 banned` and the sanction card, the
sign-in included (see [The sanction card](notices.md#the-sanction-card)). The ban is for Online only: solo play and
Coop stay open.

This needs SBO-Server 192cc6e or later on the server first. An older one checks the ban at the sign-in, the realm join
and the Online writes only. It answers `GET /v1/me/account` with 200 to a token signed before the ban, so the flow's
first call clears the ban it holds and the Online save loads. Deploy the server before this mod, or with it.

- A `403 banned` to a call of the flow shows the banned pane in place of the message. Nothing loads. The pane's title
  is "Banned from Online". Its lines are the card's: the reason ("No reason given." when the server's cleaning left
  none), the rule, the end in her local date and time or Permanent, "SBO staff" with the case number, "You can appeal
  from the Notices page." when the card offers an appeal, then "Solo play stays open." The server refuses her Notices
  page and her appeal while the ban holds: she appeals once it has ended. A license borrower's ban shows
  the card's `owner_body` and its end, never the owner's reason, rule or case. A 403 from an older server with no card
  shows its reason alone, with no end line.
- A `403 banned` on the Online map (the list, the creator's calls, Delete, Restore, Play's select and its
  `GET /v1/me/online`, Try again there) first asks SB's return to the title, as Back does. The flow's screen closes
  while SB returns. The pane shows once the title shows. Nothing of the Online save stays loaded.
- No answer while the status file's `auth=` line says `banned` (the sign-in was refused for a ban, so the native part
  holds no token) shows the banned pane with the sign-in's `acard=` card. No answer while the flow holds a ban shows
  that ban's pane: after a ban the sign-in's `429` (5 sign-ins a minute), its retry wait or a network failure says
  nothing new. It never shows "The SBO server does not answer" for a ban. When the answer is read one pass before the
  `auth=` line, the pane takes the message's place at the next pass. With no ban known, no answer keeps the server-down
  message.
- Each `403 banned` with the server's card to a call of the flow is counted. online.notices shows each new one on the
  sanction card, with no pause (online.entry's `entry_card` export).
- The flow holds the ban from then on. It also takes one from a `403 banned` to another caller of the API client
  (online.notices, Survival Protocol, her outfit, the play rules), from the sign-in's ban and from a realm card of kind
  `ban` or `ban_owner` that came since the first read of the Lua load (`rcard=`: a ban in the shared world, a realm
  join refused for a ban). While it holds one, `entry_api`'s `ready()` is false. The play rules and her outfit wait
  too: only the flow asks the server.
- The next Online entry and Try again ask the server again. Still banned: the card shows again, then the pane. A 2xx
  answer to a call of the flow says the ban is gone: the flow goes on as usual. After a sign-in refused for a ban, a
  call of the flow that waits for a token signs in again at once, with no retry wait (see
  [SBO sign-in](auth.md#bans)).

### Back to the title

On the map Back, Esc and `sbo ui reset` ask `saves online back <Zone_SBO_Online's FName index>`: SB's own return to the
title `0x141cda420` (online.saves, `native/src/online/saves/play.h`), under SB's black. If the title does not show in
60 s, EVE is shown on the map and the stage is left; SB's game menu has Quit to Title. `sbo off` on the map does the
same at once and asks nothing. EVE keeps her movement off there: the map has no collision, so walking would drop her.
While the flow holds her on the map, a movement mode SB sets again (`CharacterMovement.MovementMode` not 0) is undone
on the next 250 ms pass.

The save name goes back once the title shows, never before: until then every SB save request goes to the Online
shell. At each title pass with the name on `Onln`, no shell write and no connect under way, the native part writes the
name it held before the switch (`StellarBladeSave` or `StellarBladeCoop`), releases the pick and reads SB's slot list
again (`0x141cd7310`, under StartLobby's own condition), so Continue and Load Game see her own saves. That covers
Back, SB's Quit to Title, a staff kick's return ([SBO shared world](mmo.md#kicked-the-card-then-the-title)), `sbo
off` on the map and a flow that stopped. The log line starts with `online home:`.
A connect runs from the switch to `Onln` until a save is loaded or `saves online off`. The title seen again after
Continue with load mode 0 (SB's fade, a slot popup) keeps the name on `Onln`: SB's load `0x141cd8230` takes the file
name from the current save name (`0x141cf9520`), so a name put back there would load her own file.

### Out to a place of SB's own maps

The export `entry_home` has `out(at, name, still, on)` beside its way home. `at` is `{map, camp, at}`: the save's MapName,
a camp of that map and "x y z yaw". It writes the save's place, asks `saves online` and lets SB reload, with the same
guards as the way home. `on(true)` comes with SB's loading title, before EVE stands there. `world.raids` uses it for
the raids at Adam.

### Server calls

The API token never reaches Lua. Lua asks `entry api <n> <verb> <path> [<body as hex>]` in `sbo-request.txt`. The native
part (`native/src/online/entry/api.h`, posted by `glue/realm.h`) takes only the flow's routes: `GET` and `PUT
/v1/me/account`, `GET` and `POST /v1/me/characters`, `DELETE /v1/me/characters/<id>`, `POST
/v1/me/characters/<id>/restore`, `POST /v1/me/characters/<id>/select`, `GET /v1/me/online?character=<id>`, `PUT
/v1/me/equipped` and `GET /v1/rules` (below). It also takes Survival Protocol's routes and the three routes of
online.notices: `GET /v1/announcements`, `GET /v1/notices` and `POST /v1/appeals`. It never takes `POST
/v1/me/online/changes`: the server grants every gain. It posts one call at a time with the API token. A first `401` asks
one fresh sign-in, then the same call again. The answer goes to `sbo-entry-api.txt`:

```
sbo-api <n> <status>
<body>
```

Status 0 means no answer: no connection, a timeout or a failed sign-in. Lua counts a call with no answer in 60 s as
status 0.

### The play rules

`online/entry/rules.lua` asks the SBO server's [play rules](../players/settings.md#play-rules) through the same client:
`GET /v1/rules`, which answers `{"rules":{"<name>":<value>,...},"version":<n>}`. A value is a number, `true`, `false` or
a text, as `sbo-settings.txt` wrote it before. It asks once the sign-in holds (the `realm=` line says `signin=1`), then
every 600 s. A failed call is tried again 60 s later. It asks only while the Online flow is closed, no load runs and the
title does not show, so its call never meets one of the flow's. It does not ask while the flow holds a ban
([Bans](#bans)). The last good answer stays until the mod reloads, never
in a file. The module exports it as `entry_rules`; `main/rules.lua` applies it in Online only. In solo and Coop the
play rules come from `sbo-settings.txt`. Its lines in `UE4SS.log` start with `[SBO][EN] entry: rules:`.

### Her outfit in Online

Other players see the outfit the SBO server holds for the played character, never the one her game sends. So
`online/entry/equip.lua` sends each piece EVE wears to the server with `PUT /v1/me/equipped`
`{"character","slot","item"}`, through the same client. It reads the pieces from the native `realm_outfit` line of the
status (the shared world's sender): the suit, the hair, the earrings and the face accessory as the slots `suit`,
`hair`, `ear` and `face`, the words SBO-Server's relay reads. `item` is the ItemTable row, `null` for none. At the next
load the Online save's shell (`online/entry/shell.lua`) puts those four slots on SB's equip types 5, 8, 10 and 11
(NanoSuit, Hair1, Accessory1, Accessory2). It starts from the `equipped` map of the Play's `GET /v1/me/online`. A
piece of those four slots that her Online inventory lacks gets an item line of count 1 in the shell, so EVE wears it:
the server took it at `PUT` as an official SB cosmetic open to every account or as an owned one. The answer's `open`
lists the ItemTable rows of every official SB cosmetic, open to every account in Online. Each one her Online inventory
lacks gets an item line of count 1 as well, so SB's equipment menu lists every open cosmetic. When the server's
answer names no Tumbler (`Recovery_HP_Potion`), the shell gives her one of 6, all 6 charged. SB refills it at a camp and after a
death only when she holds it, so without it a memory mission has no heal. When the server's slots name no suit, the
shell keeps the template's suit (`BS_Green_Suit` on B07 1) if her items hold it. At each
Online entry it sends her whole outfit once: all four slots, also the pieces the server already holds, so nobody shows
an empty outfit. `UE4SS.log` then says `entry: equip: her whole outfit goes to the SBO server`. After that it sends a
piece only when it differs from the server's. It sends one call every 2 s at most, only in Online with a played
character and while no flow call can come. From a Play's select until its `GET` answers it sends nothing. The
`realm_outfit` line the status holds when that map comes shows EVE from before the load (a previous Online session or
Coop), so only a line with a newer `gen` counts. The entry's `realm on` makes the native watch publish such a line
once it read her outfit again, also when the outfit did not change.

- 200: others see the piece.
- 409 `not_held` or 400 `unknown_item`: others keep seeing the server's piece. The notice `The SBO server did not take
  this outfit piece. Other players see the outfit it holds.` shows once a piece. The piece goes again only after she
  wears another one.
- No answer, a 429, a 503 or a 5xx: the piece goes again 30 s later.

EVE keeps a refused piece on her own screen until the next load, which dresses her from the server's items. Solo and
Coop send nothing. Its lines in `UE4SS.log` start with `[SBO][EN] entry: equip:`.

### Each character's closet look

The SBO server keeps one closet look per Online character: a body and at most one piece per slot, or none. Bodies
and pieces are SBO's curated entries and SB's stock suits, hair, ponytails, earrings and glasses (`SB.<row>`,
Schizo's rule of 2026-12-20). Pieces of other mods are never part of it. A look with body `null` holds pieces over
the suit of her save. `GET /v1/me/characters` gives it as each character's `look`. The closet module holds the same
looks on this PC (`closet_online_look`, `closet_wear_look`, `closet_studio_look` and `closet_online_character`, in
`docs/closet/closet.md`).

- **The select screen.** On an EVE slot the stage wears that slot's look over SB's dress (`closet_studio_look`).
  Another character, an empty or deleted slot and a slot with no look show SB's look. Before another character's
  dress the look comes off: the closet's give-back writes EVE's own parts on the stage. A look the closet cannot put
  on yet (no studio found) is asked again each pass. `UE4SS.log` says `the slot's closet look ... waits: <why>` once.
  The look comes off the stage when the list goes (Play, the creator, a message, Back, `sbo off`).
- **Play.** After the select the closet is told the slot's id and keeps the server's look of that slot
  (`closet_wear_look`). It wears it once EVE stands in a world. The server's look wins over the one this PC kept. A
  server with no look route gives no `look` key: then the closet keeps its own and nothing goes to the server.
- **A change.** `online/entry/closet_look.lua` sends the look EVE wears with `PUT /v1/me/look`
  `{"character","look"}` when it differs from the server's. Nothing goes until EVE is seen in the server's look in a
  world off the Online map: before that she may still wear the look of before the Play. A server look this PC cannot
  wear never arms it, so the server's look stays. A changed look goes once it held 5 s. `look` is null only when the
  closet says `none` (the closet wears nothing). A look that is no Online look (`other`, a piece of another mod)
  sends nothing. A 200 is held. A 400 (`bad_look` and its why) is logged and the look does not go
  again until it changes. A 503 `closet_closed` (the server has no curated list) or a 404 waits 300 s. Anything else
  goes again 30 s later. Solo and Coop send nothing. Its lines start with `[SBO][EN] entry: closet look:`.

What other players see of the look waits for MotherSphere (design board #212, Q6 and Q13).

## The title look

On SB's title screen the entry also shows SBO's own title movie and plays SBO's title music. No game file is
replaced.

- Movie (`online/entry/look/look.lua` over `online/entry/look/engine.lua`): `SB/Content/Movies/SBO_Title.bk2`
  (Bink 2, 2458x1440, 24 fps, 214 frames, a seamless loop). SB's title widget `WB_Lobby_C` plays
  `Movies/EVE_Title.bk2` or, by the ending seen, `Movies/EVE_Title_Fusion.bk2` in its own player, the asset
  `TitleMediaPlayer`. Each tick at the title that finds one of them open there opens SBO's in its place. The log says
  `look: movie Movies/EVE_Title.bk2 -> Movies/SBO_Title.bk2`.
  SB draws the movie larger than the screen, because its own movies have a spare edge for wide screens. SBO's has
  none. While it plays, the widget's picture `BinkMedia` is scaled until the movie just covers the screen.
  `sbo off` at the title gives the picture its scale back and lets SB open its own movie. Without the file SB's movie
  stays.
- Music (`online/entry/look/look.lua` over `online/entry/look/engine.lua`): `/Game/Sound/SBO/Title/Music/Title_loop`,
  a looping SoundWave in the `zSBO_Title_P` pak. SB's music classes
  are muted with a SoundMix while the title shows, and the loop plays at the game's Music slider times its Master
  slider. Leaving the title fades it out over 1.5 s and lifts the mute. Without the pak, SB's music stays.
- `python -I tools/title_audio.py --wav <loop.wav> --work <folder> --out <folder>` builds `zSBO_Title_P` with
  `tools/sp/audio/build.py`'s project, import, cook and pack steps.

## The newest save in SBO Xion

In a zone of type 5 SB builds EVE again from the save it takes as the newest of its slot list (`0x141cf3750`), not
from the slot it loaded. The native part makes the same pick from the same list and writes it to `sbo-status.txt`:

```
newestsave=<slot> count=<entries> entered=<slot> list=<slot>@<time>,...
```

`entered` is the slot the game loaded. `newestsave=off` means another build or `sbo off`; `newestsave=? <why>` means a
read failed. Once a stay in SBO Xion the module copies that line to the log.

## Log lines

Every line is in `UE4SS.log` under `[SBO][EN]` and starts with `entry:`. The native part logs each server call
in `sbo-link.log` as `entry api <n>: <verb> <path>: http <status>`, never its body.

| Line | When |
| --- | --- |
| `entry: title visit <n>` | The title screen shows |
| `entry: title classes: controller <class> (SBPlayerController: yes\|no), pawn <class>, game mode <class>` | Once a visit |
| `entry: hooks on: RefreshMenuItem, EventNotification, EventWidgetFocusActive` | Once a Lua load |
| `entry: title menu found: ShortCut shown as "<text>" (its visibility was <n>)` | Once a visit |
| `entry: RefreshMenuItem: ShortCut shown as "<text>" (its visibility was <n>)` | Each time SB refreshes the menu |
| `entry: event <event> on <slot> [(the Online entry)] (last input gamepad: yes\|no\|?)` | Each event on a slot |
| `entry: focus on <slot> [(the Online entry)] (last input gamepad: yes\|no\|?)` | Each slot that takes the focus |
| `entry: Online accepted: the Online flow opens` | `PressAccept` on the Online entry |
| `entry: Online accepted; it opens in a later build (no action)` | `PressAccept` while the flow cannot open (no kit, or already open) |
| `entry: flow: open`, `entry: flow: closed` | The flow opens or closes |
| `entry: flow: screen <screen> [(<message>)] [note <note>]` | Each screen the flow shows |
| `entry: flow: call <n>: <verb> <path>`, `entry: flow: answer <n>: http <status>` | Each server call and its answer |
| `entry: flow: home: ...` | The way home from a mission: the file written, the reload seen, or why it did not start |
| `entry: flow: play slot <n> (<model>)` and the load's steps | Play: the select, `sbo-online.txt`, `saves online play`, the reload, the warp, `realm on` |
| `entry: flow: load stopped: <why>` | A load step failed: the title shows the message |
| `entry: flow: the Online map pak ...`, `onlinemap rows: ...`, `entry: flow: EVE stands on the Online map: the list shows` | The load to the Online map after the connect |
| `entry: flow: the load to the Online map stopped: <why>` | That load failed: the message shows |
| `entry: flow: banned from Online: the banned pane shows, nothing loads` | A call of the flow refused for a ban, or no answer while a ban is known |
| `entry: flow: banned on the Online map: saves online back asked, the pane shows at the title` | That refusal on the Online map: SB returns to the title first |
| `entry: flow: the SBO server answered: the ban is gone` | A 2xx answer to a call of the flow while a ban was known |
| `entry: flow: a realm card of a ban: Online waits for the SBO server's answer` | A new `rcard=` card of a ban |
| `entry: flow: an SBO server call refused for a ban: Online waits for the server's answer` | A `403 banned` to any caller of the API client while no ban was known. For the flow's own first refusal it comes just before `banned from Online` |
| `entry: title visit <n> left: ...` | The counts of the visit |
| `entry: SBO Xion: newestsave=...` | Once a stay in SBO Xion |

`sbo entry` prints the module's state: its hooks, the visit and the counts.
