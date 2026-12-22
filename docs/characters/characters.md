# Characters

`sbo character` puts one of SBO's characters on EVE in place of her own look. EVE keeps her moves. On a coop save the
character is an item that EVE wears, so the pick [changes that save](#on-a-coop-save). Your own saves refuse a pick. In
Online it is display only: EVE's equipment and her save stay as they are. The character creator picks the character
other players see. Its first open comes at the first Online arrival.

The characters' meshes are in SBO's pak `zSBO_Characters_P`. That pak is not published yet. It ships with the next
release. Without it `sbo character <name>` answers that the character is missing on this PC.

None of the character creator has been tested in game yet.

## The characters

`characters/roster.lua` holds 18 rows: 12 characters, with Lily in 7 outfits. The id is the console word. The look is
the number other players of the shared world receive for the character. A look number is never moved or reused. EVE
has no row: her look is 0.

| Id | Name | Look |
| --- | --- | --- |
| `tachy` | Tachy | 1 |
| `raven` | Raven | 2 |
| `kaya` | Kaya | 3 |
| `scarlet` | Scarlet | 4 |
| `hazel` | Hazel | 5 |
| `kara` | Kara | 6 |
| `enya` | Enya | 7 |
| `mothersphere` | Mother Sphere | 8 |
| `rael` | Rael | 9 |
| `roxanne` | Roxanne | 10 |
| `lily` | Lily | 11 |
| `lily_stargazer` | Lily (Stargazer Coat) | 12 |
| `lily_rainy` | Lily (Rainy Day) | 13 |
| `lily_shower` | Lily (Shower Day) | 14 |
| `lily_offduty` | Lily (Off-duty) | 15 |
| `lily_dayoff` | Lily (Day Off) | 16 |
| `lily_yorha` | Lily (YoRHa No.9 Type S) | 17 |
| `iberis` | Iberis | 18 |

## On a coop save

A pick puts the body suit `SBOChar_<id>` in EVE's inventory, unless she holds it already. The game then equips it as her
Nano Suit and dresses her in it at each load. SBO adds the character's face and hair.

The item stays in that coop save. `sbo character off` equips the suit EVE wore before. It does not take the item out of
the inventory. SBO has no command that does. While EVE holds a character's item, `sbo saves export` refuses the save
(see [Coop saves](../players/saves.md#coop-saves)). If you want to export a save later, play the character on another
coop slot.

Lily has a second way. When EVE wears one of the game's suits, a pick of a Lily row gives no item. EVE keeps her suit
equipped and Lily shows her own cut of it. A suit with no cut shows Lily in her own outfit. So does a cut that is not on
this PC.

A pick is refused, with a notice, in these cases:

- The game runs on your own saves. Characters play on a coop save and in Online only.
- The character needs a DLC that you do not have: Scarlet needs NIKKE, `lily_yorha` needs NieR:Automata.
  `sbo character list` names the DLC too.
- One of the character's meshes is missing on this PC. Nothing is given then.
- The word is `sbo character <id> mix`. It works in Online only.

A body that is not the character's gives EVE her own face and hair back. The character's return with the character's
body. This covers:

- a suit equipped from the game's menu. Under a Lily row she shows her cut of that suit instead.
- Tachy Mode. Lily shows her cut of the Tachy suit when that cut is on this PC.
- a Stellar Closet look or a `sbo wear` suit put on over the character.

Three files beside `sbo-settings.txt` belong to this:

- `sbo-character-slots.txt` holds one line per coop slot: the character picked there, its Lily row, the character's item
  worn last and the suit `sbo character off` equips. The line `old=read` says that the character of an older build
  (`sbo-character.txt`) was taken over. That happens once, at the first coop save loaded.
- `sbo-character-face.txt` holds what SBO changed on EVE while a character is worn: her hair as the game dressed it, the
  parts hidden. The next Lua load (Ctrl+R) can then still give them back.
- `sbo-character.txt` holds the character worn in Online.

## Console words

| Word | Does |
| --- | --- |
| `sbo character <id>` | Puts that character on EVE. A Stellar Closet look is set aside. It comes back at `sbo character off` |
| `sbo character <id> mix` | In Online only: the same, with EVE's suit materials kept on the character's body |
| `sbo character off` | Gives EVE her own look back. On a coop save the game equips the suit she wore before |
| `sbo character list` | Names the 18 ids with their names |
| `sbo character` or `sbo character status` | Prints the wear's status line |
| `sbo character pick` | Opens the [character creator](#the-character-creator) on its Character tab |
| `sbo character stage <id>` or `sbo character stage eve` | Test word: shows that character, or EVE again, on SB's menu stage. It needs no Steam link |
| `sbo character stage on` | Test word: the native part enters SB's menu stage. While it is on, SB's menu show plays on the stage |
| `sbo character stage off` | Test word: gives the stage EVE her look back, then the native part leaves the stage |
| `sbo character probe fit` | Test word: for 60 s, writes SB's dressing of the menu stage to `UE4SS.log` (see [Suits on the worn character](#suits-on-the-worn-character)) |

Each answer shows as a notice on screen. `sbo character <id>`, `off`, `status` and `pick` need the Steam link.
`sbo character stage on` needs the native part. Without it `sbo character stage off` only gives the stage EVE her
look back.

In Online the worn character is kept in `sbo-character.txt`. It goes on again at the next arrival, once EVE is in the
world. It stays on in cutscenes. A body the game puts on (a suit from SB's menu, `sbo wear`) sets the character aside
until the next `sbo character <id>`. EVE's own body back, at the end of Tachy Mode, brings the character back. The rules
of a coop save are [above](#on-a-coop-save).

A row that keeps the character's own size changes how EVE's clips scale her bones while it is worn.

A character's files that are not in memory load in the background (`characters/load.lua`). EVE keeps the look she has,
a Stellar Closet look too, until all of them are in. Then the character goes on in one frame and her notice shows. A
file that is not in after 3 s is loaded in the frame of the change. If it is not on the PC, the notice says so. A
cutscene or a map load that starts meanwhile delays the character. `sbo character status` says `loading` meanwhile.
`sbo character off` or another character ends the wait.

SB's Esc menu shows the worn character on its stage too. Each time SB dresses the stage EVE (the menu opens, a piece
of equipment changes), the worn character goes on her. EVE comes back on the stage once no character is worn. Under
a character, EVE's hairpin band and her sword folded in her hair are hidden. The sword shows again in her hand.

### Suits on the worn character

On the menu stage the worn character keeps her own outfit. When the cursor of SB's Equipment > Exterior list rests on
a suit of EVE's, that suit goes on the character at her own height. It moves at the first frame after the game
dresses the stage: the stage's `ApplyMeshInfo` event says when. A dress that event misses is found within 0.05 s. The
game dresses the stage at once for the first move after a rest. A later move waits for the game's own delay
(`UIStudioMeshSlotApplyTime`, 0.3 s by default), so a suit can take up to about 0.35 s. The suit the stage showed
when the character first went on it counts as her own outfit: resting on it shows her own outfit again. Stellar Closet
rows on the same list also go on the character at her height. Leaving the list gives her own outfit back.

A suit with a cut for the worn Lily row (`characters/cuts.lua`) shows as that cut on the stage body itself. The follower
that carries the other suits is empty then. A Stellar Closet row goes on the follower. The stage body is hidden under it
and keeps the cut. Back on one of the game's rows, the closet tells the stage that its look goes
(`M.character_stage_off`). The stage shows the cut in that same call, so no frame draws her head alone. The game writes
nothing when the row is the one it dressed last, so the cut does not wait for a write. While a Stellar Closet row shows,
the stage is read at each frame. A cut, shown or hidden under such a row, goes with `sbo character off`. It never counts
as the suit the game put on. A Stellar Closet row previewed after another character's item shows on Lily. Leaving the
row shows her own outfit for a frame, then that character again. The row of the worn character's own item
(`SB.SBOChar_lily`) shows her own outfit over a cut, over another character or over a suit of EVE's. For a worn row
whose place under the look is a suit of EVE's, the closet puts that suit back itself, since it kept the suit's
materials. This holds after the game rebuilds the stage under the look.

Lily's face stops 2.5 to 4.1 cm above the ring where EVE's suits start. Her own body draws her neck there. Under an
EVE suit each Lily row wears a neck band in its place: her body's skin between her face and that ring, cut by
`tools/characters/neckband.py` (`neck` in `characters/roster.lua`). The band shows while a suit of EVE's is on her.
Her own outfit, leaving the list and `sbo character off` take it away. A Stellar Closet row shows it too, as any EVE
suit body does. `Stage.NECK_UNDER_LOOKS` in `characters/stage.lua` holds that choice: set to `false`, a Stellar Closet
row takes the band off and only the game's suits show it. The other characters have no band yet.

A row can also carry its own skin for EVE's suits (`skin` in `characters/roster.lua`): for each of EVE's skin
materials, a material of the row's cooked for that suit's UV layout in SBO's pak. While a suit of EVE's or a Stellar
Closet row is on her, each material slot of that suit that wears one of those EVE skin materials gets the row's
material. The game's dress wraps each slot in a dynamic instance, so the slot's material counts through its parent.
A key can also name a suit mesh: `<suit mesh>|<EVE skin material>`, both object paths. On that mesh it wins over the
material's own key. A suit with a neck ring normal map of its own gets its own material this way. `Roster.skin_on`
splits a map by mesh once, so the step builds no string per slot. The other slots keep the suit's own materials and
the colour picked on the Colour & options page. The step runs after the suit moves onto her, after a Stellar Closet row
goes on and at each tick, since a colour makes new instances. It reads the slots only when the suit's mesh or its
material overrides changed and writes only a slot that changed. Her own outfit, leaving the list and
`sbo character off` leave none of it behind. A suit kept on her while the worn row changes loses the skin of the row
before. Lily's seven rows have skin for EVE's 56 skin materials, from `characters/skins.lua`: one map per group of
rows whose neck bands meet a suit alike (Shower shares Rainy's, DayOff OffDuty's). `tools/characters/skinbake.py`
bakes the maps and writes that file. Five of EVE's skin materials keep EVE's skin: their masters lack parameters her
values use.

Lily's cuts, her neck bands and her skin materials come from SBO's own pak. The first suit that needs one asks the
engine to load it in the background (`characters/ahead.lua`), so the preview holds no frame. The stage keeps what it
showed until the cut is loaded. The worn row's own outfit and another character previewed whole wait the same way. A
background load of that pak took 11 to 50 ms in game. The cursor on another row drops the look that waited. A Stellar
Closet row put on during the wait stays. The cut goes under it once loaded. Another character shows once the row is
left. While a suit's own neck band loads, the row's band shows. While a skin material loads, the slot shows EVE's skin.
A Stellar Closet row avoids both: the closet asks for the band and the skin (`M.character_stage_beside`) with the row's
own mesh and materials, then shows the row once all are loaded. It asks nothing for a row whose mesh is not in memory.

An asset that is not loaded after 1 s is late. The game thread never loads it. A suit whose cut is late shows as a suit
with no cut: her own outfit in Coop. A character with a late asset is not previewed, so the last look stays. A late neck
band or skin material is left out. The next preview that needs the asset asks for it again. When the background load
cannot be used, every asset is loaded in its frame.

Raven in EVE's outfits is a set of tries for tests, in Online only. `sbo character raven_47` puts her in the Cyber Bunny. The ids and
the game's names are in `characters/raven.lua` (133 rows). The list, the creator and the title do not show them. A row
wears the game's own suit mesh with that suit's physics asset. The pak `zSBO_RavenTest_P2_P` holds her head fitted to
EVE's neck ring, a second one without hair for the suits that bring their own hair or a closed head, and her skin
for each of EVE's skin materials. Her neck has EVE's width in these rows. Her hair does not move. The suit's mesh is
one EVE can wear herself, so her face or her skin on the suit tells that the row is on. When the game puts that same
suit on, her skin goes on again.

A colour from the Colour & options page shows on the previewed suit only when that suit has as many material slots as
the character's body. Otherwise the suit keeps the colour it had. Hazel's head is part of her body mesh, so she keeps
her own outfit while the list previews a suit or a Stellar Closet row. A colour picked then is taken off her.

An equipped suit stays on the character on the menu stage. In the world EVE shows in that suit. A Lily row on a coop
save shows her cut of it there too. The next time the game dresses the stage, it shows the same as the world. These
reads run only while the game's menu is open.

`sbo character probe fit` helps check this. For 60 s it writes the stage body's mesh each time it changes. It also
writes each call SB makes to the stage's `ApplyMeshInfo` and `NotifyBP_SetMesh` events with their arguments.

## The character creator

The creator is one screen in SB's menu style with three tabs: Identity, Character and Confirm. It draws over SB's own
menu stage, the studio where SB's Esc menu shows EVE (`BP_Studio_GameMenu_C`).

### When it opens

- At the first Online arrival while no character is stored. An Online arrival is the first of these to turn on: an
  Coop session as host or guest, an arrival in the SBO lobby once its black hold is over, a join of the
  [shared world](../online/mmo.md), a shared world join refused with 428 `name_required`, or the SBO sign-in. The
  creator opens on the Identity tab. A renewal of the sign-in proof (`auth=` signing, expired or unreachable, then
  `ok` again) is no new arrival. The sign-in counts again only after a sign-out.
- `sbo character pick` opens it on the Character tab.
- The Online page of the pause menu has a Characters block with one row, Character. The row shows the stored pick, or
  EVE when none is stored. Select closes the pause menu, then opens the creator on the Character tab. A refusal shows
  a notice on screen: the map has no menu stage, the menu stage is busy, or the creator cannot open now.

The arrival is checked once a second. The creator opens at the first check where every guard below passes. Once it
opened, Back on the Identity tab or a failed guard closes it with nothing saved. The next Online arrival asks again.
An arrival while the creator is already open (opened from the Online page) is spent.

The creator opens in the game world only. It needs EVE in the world and no cutscene, photo mode or pause. It stays
shut during a fight: EVE in battle, or an engaged enemy within 30 m. It also stays shut while EVE rides the bike,
wears the Doro look, holds the rifle out, plays an emote or wears a `sbo wear` suit. A match, the lobby's arrival
hold, another SBO screen or another SBO panel that holds the game's keys keeps it shut as well. While it is open the
same guards run each second. A failed guard closes it with nothing saved. `sbo off` and `sbo ui reset` close it
the same way.

`Ending_P`, `Epilogue_P` and SB's title map have no menu stage. There the creator does not open. It waits for the next
map. A notice on screen says so. The wait reason goes to `UE4SS.log`: `creator: waits: no menu stage in this map: it
waits for the next map`. Two menu stages in the player's world refuse too (`two menu stages in this map: it waits for
one`), since the native part enters the one SB's tag finds.

### The viewer

The native part enters SB's menu stage the way SB's Esc menu does, with SB's own fade and view switch. Before the
enter it hides SB's HUD through SB's keyed HUD request, with its own key `SBOCreator`. The SBO chat entry and the gun
mode entry sit inside SB's HUD, so they go with it. Right after the enter it calls SB's own dressing of the stage EVE
(`FSBGameWorld::StudioPlayerEveAttaches`), the call SB's menu makes at the same point. She wears the player's suit,
hair and accessories with SB's physics, whatever row the player wears in the world.

The stage EVE wears the entry the list shows. The EVE entry gives back her dressed look and asks SB's dressing again.
On a new entry the creator plays SB's equip page shows: `Menu_Start` first, then `Menu_Loop` once `Menu_Start` is
over. `Menu_Loop` is played once per entry, as SB's equip page does. The studio drops it from its list of shows after
one pass (about 1.55 s). EVE's idle goes on. A row change plays no show. The game is not paused. The creator holds
the game's keys, so EVE does not move and Esc never reaches SB.

At the close the stage EVE gets her dressed look back. Then the native part shows SB's HUD again and leaves the stage
with SB's fade. The HUD also comes back after a map change, after `sbo off`, after SB's own menu closed the stage and
after a fault in the stage's game calls.

### Identity

A text box holds the SBO name. Select checks the name with the SBO server alone: nothing is set yet. A free name moves
on to the Character tab. The current SBO name moves on with no check. A name refused as too soon shows the date of
the next change. The next Select then moves on. Confirm sends no name after it. Every other answer stays on the tab
with its words under the box. An empty name, or one over 48 bytes, shows the length rule and sends nothing.

A build without the SBO sign-in shows the Steam name read only, with a line saying the SBO name comes with the
sign-in. Select moves on.

### Character

The list holds 13 entries: EVE first, then Tachy, Raven, Kaya, Scarlet, Enya, Mother Sphere, Rael, Roxanne, Lily,
Iberis, Kara and Hazel. It shows 12 rows and scrolls to keep the shown entry in view. An arrow under the list shows
while entries lie below it.

Under the figure the name sits between two arrows, with the count `n / 13`. Lily's seven rows are one entry. For Lily
a second row shows the outfit with `k / 7`. The outfit is the text between parentheses in the row's name. The plain
`lily` row shows "Default outfit".

Left and right change the entry, or the outfit while the outfit row has the focus. Up and down move between the two
rows. A mouse click on a list entry or an arrow does the same. The right pane reads the row: the height in metres and
the number of outfits. The height is the row's `height_cm` in `characters/roster.lua`, written with each language's
decimal separator (`1.70 m`, `1,70 m`). A row shown at EVE's size has EVE's height of 170 cm. A row with no `height_cm`
shows `?`. `tools/characters/height.py` measured each height from the meshes in the paks: the top of the head above the
lowest foot vertex in the body's bind pose, hair left out.

### Confirm

Select on Confirm does these steps in order:

1. Sets the checked name on the SBO server, when signed in and a new name was checked free.
2. Writes the pick to `sbo-creator.txt` and to `sbo-creator-unsent.txt`, the mark of a pick the server has not
   taken yet.
3. Sends the pick to the SBO server, when signed in.
4. Puts the pick on EVE through `sbo character <id>`, or `sbo character off` for EVE.
5. Gives the stage EVE her own look back, leaves the stage and closes.

### Keys

| Key | Pad | Does |
| --- | --- | --- |
| Q | LB | One tab back. It never closes the creator |
| E | RB | Select on the Identity and Character tabs. Nothing on Confirm |
| Arrows | D-pad | Move on the Character tab |
| Enter | A | Select |
| Esc | B | Back: one tab back. On the Identity tab it closes the creator |

Back on the Identity tab asks "Keep this choice?" when the pick changed since the open or a new name was checked
free. Select keeps it as
Confirm does. No (F, or Y on a pad) closes with nothing saved. Back stays in the creator.

While the Identity text box has the keys, letters, Space, Q and E type into it. Only the arrows, Enter and Esc reach
the creator.

## Where the choice goes

`sbo-creator.txt` holds the pick: `eve` or a roster id. It is a separate file from `sbo-character.txt`, which holds
the row worn now. The two differ after a `sbo character <id>` typed in the console.

Signed in to SBO, the game asks the server for the stored character once per sign-in (`GET /v1/me/character`). It
waits up to 10 checks for the answer before it trusts the file alone.

- The server holds none and the file holds a pick: the game sends the file's pick (`PUT /v1/me/character`).
- The server holds another id: the server wins. The file takes the server's id. EVE wears it once, at the next check
  where every guard passes, unless a new pick changed the file in between.
- The server holds another id while `sbo-creator-unsent.txt` holds the file's pick: the pick wins. The game sends it
  again. This covers a pick whose `PUT` failed: the server unreachable, a 429, or a character request still running.
- No answer, an older server without the route, or any refusal: the file decides.

The server's `set` answer, or a row that holds the marked pick, clears the mark.

The pick reaches other players in two ways:

- A friend over the Steam link: no new message. The ghost copies the meshes EVE wears, once the friend's game has
  `zSBO_Characters_P`. This comes from reading the code. No two-PC test has checked it.
- The shared world: the worn row's look number (0 for EVE) goes in `hello` and `presence`. A change while seated sends
  one `profile`. See [SBO shared world](../online/mmo.md#what-the-game-sends). Each viewer draws that player as the
  look's character ([Realm bodies for modders](../online/realm-bodies.md#the-body-build)). No game test has
  checked it yet.

## How it works

| File | What it holds |
| --- | --- |
| `mod/StellarBladeOnline/Scripts/characters/roster.lua` | The 18 rows: meshes, face, hair, size, look number, Lily's group |
| `mod/StellarBladeOnline/Scripts/characters/skins.lua` | Lily's skin maps: per group of her rows, each EVE skin material with its MIC (written by `tools/characters/skinbake.py`) |
| `mod/StellarBladeOnline/Scripts/characters/cuts.lua` | Lily's cut of each of EVE's suits, per skin group (written by `tools/characters/cuts_table.py`) |
| `mod/StellarBladeOnline/Scripts/characters/raven.lua` | Raven in EVE's outfits: per suit its mesh, physics asset and skin slots, then EVE's skin materials with Raven's MICs |
| `mod/StellarBladeOnline/Scripts/characters/wear.lua` | A row on EVE's own components in Online, kept in `sbo-character.txt` |
| `mod/StellarBladeOnline/Scripts/characters/load.lua` | A character's files loaded off the game thread |
| `mod/StellarBladeOnline/Scripts/characters/face.lua` | On a coop save: the character's face, hair and neck band once the game dressed her body, EVE's own given back after it, kept in `sbo-character-face.txt` |
| `mod/StellarBladeOnline/Scripts/characters/rows/` | The characters' items: their rows asked at the title on the coop save files (`rows.lua`), the list (`list.lua`, written by `tools/characters/rows/gen.py`) |
| `mod/StellarBladeOnline/Scripts/characters/sb.lua` | What the game says of the items: her Nano Suit, the items she holds, the DLC condition of each |
| `mod/StellarBladeOnline/Scripts/characters/slots.lua` | `sbo-character-slots.txt`, one line per coop slot |
| `mod/StellarBladeOnline/Scripts/characters/size.lua` | The character's own size while a row with it is worn: a claim on the shared `core/skeleton_size.lua` |
| `mod/StellarBladeOnline/Scripts/characters/front.lua` | `sbo character`'s notices, the pick and `off` on a coop save, the refusals, the Stellar Closet look set aside first |
| `mod/StellarBladeOnline/Scripts/characters/aside.lua` | The Stellar Closet look set aside, kept in `sbo-character-closet.txt` |
| `mod/StellarBladeOnline/Scripts/characters/commands.lua` | The console words |
| `mod/StellarBladeOnline/Scripts/characters/stage.lua` | A row on the stage EVE's components, the post-hook on SB's rebuild of her (`NotifyBP_SetupTarget`), the hook on SB's dress of her (`ApplyMeshInfo`), the fit mode that moves SB's suits from the stage body onto the follower with the neck band and the row's skin, the fit probe, the menu shows, the native part's calls |
| `mod/StellarBladeOnline/Scripts/characters/fit.lua` | The follower: a skeletal mesh component that draws a mesh with the pose of the body it follows, tagged `SBOFit` (`SBOFitNeck` for the neck band) |
| `mod/StellarBladeOnline/Scripts/characters/ahead.lua` | The background loads: asks the engine for assets by path, then tells when each is loaded through and which ones are late |
| `mod/StellarBladeOnline/Scripts/characters/ui/creator.lua` | The creator's model: entries, tabs, counts, Select and Back, the guards' run |
| `mod/StellarBladeOnline/Scripts/characters/ui/creator_view.lua` | The creator's screen in the kit |
| `mod/StellarBladeOnline/Scripts/characters/arrival.lua` | The first Online arrival and the server's stored character |
| `mod/StellarBladeOnline/Scripts/characters/wiring.lua` | The guards, the exports `character_creator`, `character_look`, `character_block`, `character_roster` (EVE and the roster's ids and names, for the title's Online flow) `character_take` (the character of the slot played from the title, worn after the load), `character_title` (the title's Online flow's stage calls) and `character_frame` (a character whose files are in now goes on, EVE's sword hidden in her hair under a row, then the stage's fit reads, run by main/frame.lua each frame; the fit probe's reads also run without the Steam link), `character_stage_body` (the follower the closet dresses on the menu stage; false under Hazel, where the closet dresses nothing), `character_stage_off` (a closet look goes off that follower: the stage shows what is under it in the same call), `character_stage_beside` (the paths of the neck band and skin materials that go beside a closet look on that follower), the tick and stop |
| `native/src/characters/stage.h` | The stage's enter and leave as a state machine, tested on the host |
| `native/src/characters/stage_game.inc` | The game calls behind the stage's fault guard |
| `native/src/characters/stage_worker.inc` | The stage's log lines |

The characters tick runs every 250 ms: the wear first (in Online), then the stage, then the items' rows, the coop
slot's line and the face on a coop save, then the creator, then the arrival. Each part
runs in its own guard, so an error in one stops none of the others. It gives the shared world the worn row's look at
its first tick, then at each change (`realm look <n>`). `sbo off` closes the creator, gives the
stage EVE her look back, leaves the stage, then stops the wear. On a coop save it also asks the game for EVE's own
suit in place of a character's item.

The native part exports `sbo_stage_enter`, `sbo_stage_leave`, `sbo_stage_state` and `sbo_stage_dress`. Lua loads
them from `StellarBladeOnline.dll`. Each answers one word: `on`, `entering`, `busy`, `missing`, `off`, `leaving`, `wait`
or `idle`. The enter runs only while SB's studio is idle. A leave answered `wait` is asked again at each tick. The
native part finishes it itself after `sbo off`. After a map change with the stage still entered, the native part calls
SB's leave, sets `SB.HLOD` back to 1, then counts the stage's scan effect out as SB's own finalizer does. While the map
loads it waits for the new world. A fault in the game calls turns the stage off for the run. When that happens while the
stage is entered, a notice asks the player to open and close the game menu: SB's own leave then gives the game view
back. At the first tick of a new Lua load, a stage still entered from the old load is left.

Log lines in `UE4SS.log` start with `[SBO][CH]`:

- `creator: Online arrival (<entry>)`, with the entry `session`, `lobby`, `realm`, `named` or `signin`
- `creator: waits: <reason>`, once for each new reason
- `creator: open on tab <n> with <id>`
- `creator: the server holds no character: filled with <id>`
- `creator: the server holds <id>: sbo-creator.txt takes it`
- `creator: the server holds <id>: <pick> was not sent yet, sent again`
- `creator: not opened from the Online page: <reason>`
- `stage: entered (<answer>)`, `stage: left`
- `stage eve: not dressed again: <answer>`
- `stage: the native part stopped while the stage was entered: open and close the game menu to leave it`
- `stage: fit mode on for <id>, her own suit <mesh>`, with `, in <mesh>` when an equipped suit stays on her,
  `, neck band <mesh>` for a row with a neck band and `, her skin on <n> EVE skin materials` for a row with skin,
  followed by ` and <n> suit mesh keys` when its map names suit meshes
- `stage: fit mode not on for <id>: <reason>`
- `stage: <mesh> fitted on <id> (move <ms> ms; <n> frames, <ms> ms after SB's write)`: the move's time, then how
  long the character stood on the bones of SB's mesh. `read by the poll` in place of the frames when the
  `ApplyMeshInfo` hook missed the dress
- `stage: <id> in her own outfit (<mesh> is her own suit)`
- `stage: <mesh> waited <ms> ms for its assets`: the background load of that suit's look on the character
- `stage: the cut of <mesh> not put on <id>: <cut> cannot be loaded`: the cut is late or not on this PC
- `stage: <mesh> not previewed as <character> in place of <id>: <asset> cannot be loaded`: the same for her assets
- `stage: no async load (<reason>): assets load in their frame`, once: the engine's background load cannot be called
- `<asset> loaded in <ms> ms: LoadAsset <ms>, find <ms>, registry <ms>`: a load in its frame that took over 16 ms
- `stage: rebuild hook on (the keep holds the studio)`, `stage: dress hook on (the keep holds the studio)`
- `stage: no rebuild hook yet: <reason>`, `stage: no dress hook yet: <reason>`, `stage: no rebuild hook in this map:
  <reason>`, `stage: no dress hook in this map: <reason>`
- `stage: <mesh> not moved off <id>: <reason>`, once for each mesh
- `stage: SB's <mesh> taken off <id>: she keeps her own outfit` (Hazel)
- `stage: SB's colour taken off <id>: her materials back` (Hazel), once
- `stage: SB's colour on <mesh> copied to <id>`
- `stage: the closet's look not shown on <id>: <reason>`, `stage: <id> not shown again after the closet's look:
  <reason>`
- `stage: MeshBody was shown by something else: hidden again`
- `stage: the follower is not tagged (<reason>): a Lua reload makes another`, `stage: the neck band is not tagged
  (<reason>): a Lua reload makes another`
- `stage: no neck band on <id>: <reason>`: the band's mesh is not on this PC, or its follower was not made
- `stage: the neck band of <id> left off: <reason>`, once for each fit mode
- `stage: <id>'s skin on <mesh>: slot <n> <EVE skin material> as <row's material>, ...`, at each write
- `stage: no skin on <id> for <EVE skin material>: <row's material> cannot be loaded`, once for each fit mode and
  material: the slot keeps the game's
- `stage: the skin of <id> left off: <reason>`, once for each fit mode: no skin until the next fit mode
- `stage: the follower of an earlier Lua load emptied, MeshBody shown`, `stage: the follower of an earlier Lua load
  not emptied: <reason>`
- `stage: fit mode not ended cleanly: <reason>`
- `stage: fit mode off: the stage or its follower went`
- `stage probe: on for 60 s: <event> hooked on the Blueprint, ...`. A hook on `SBStudioActor's own: it may stay
  silent`: the event has no native body, so a Blueprint that does not implement it never fires it
- `stage probe: no hook on <path>: <reason>`, `stage probe: <event> on <studio>: <arguments>`, `stage probe: MeshBody
  wears <mesh>`, `stage probe: done`

`sbo-link.log` gets `menu stage: left with SB's leave and SB.HLOD back to 1 after a map change (<n> this run)` for
each repair. A fault writes one `menu stage fault` line.
