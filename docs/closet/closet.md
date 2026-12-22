# Stellar Closet

Stellar Closet is an outfit system for EVE. EVE wears pieces in slots: base body, skin suit, underwear, stockings, top,
pants, shoes, gloves, belt, coat, cape, jewellery and body hardware. Pieces from different outfits can be worn
together. A full-body outfit overrides the body slots. It leaves the head, the hair and the weapon alone.

## Console words

| Word | Does |
| --- | --- |
| `sbo closet` or `sbo closet status` | What is worn: pieces, the outfit on the body, how many meshes were added |
| `sbo closet wear <fit>[:<Slot>,...] ...` | Wears pieces of one or more outfits by fit map. A fit alone wears the outfit as its pack shows it by default |
| `sbo closet off` | Gives EVE her own look back |
| `sbo closet fits` | Lists the fit maps and the slots of their pieces |
| `sbo closet menu` | Opens the pause menu on its Equipment page, as the SBO menu's Closet row does. See [The Equipment page](#the-equipment-page) |
| `sbo closet thumbs [redo] [<fit>]` | Makes a picture of each piece of every installed outfit with a fit map (or of one fit) for our rows and tiles: the ones not cached yet, or all of them again with `redo`. The Make preview pictures row runs it without `redo`. See [Preview pictures](#preview-pictures) |
| `sbo closet probe <1-8\|off>` | Runs one in-game test of the game's widget parts (1-5), of the reads for the camera and fit (6), of the live read of the stock hair tables (7) or of the reads for the remaining head rows (8). It writes `probe:` PASS/FAIL lines to UE4SS.log. `off` ends it |
| `sbo closet body <auto\|shoes\|first\|<fit>>` | Sets the body rule of the next wears until the next Lua load: `auto` (the default, below), `shoes` (the outfit that supplies the shoes, else the first), `first` (the first outfit) or a fit id with skin, which forces that body |
| `sbo closet skin <fit> <slot> on\|off` | Shows or hides one material slot (a number) of that outfit's mesh now, on every LOD, for trying a setup in game. The next wear clears it |
| `sbo closet colour <role> <on\|off\|swatch\|r g b>` | Turns one role of the colour palette (`primary`, `secondary`, `accent` or `glow`) on or off (its colour kept), or on with a swatch's colour or with R G B in 0-255. See [Colours](#colours) |
| `sbo closet colour off` | Turns every role off, forgets their colours and deletes `sbo-closet-colour.txt` |
| `sbo closet shape <morph> <0-100>` | Sets one body shape value (a morph target name of the worn meshes) in percent, in steps of 10. `0` takes it off. See [Body shape](#body-shape) |
| `sbo closet shape off` | Sets every body shape value back to 0 and deletes `sbo-closet-shape.txt` |
| `sbo closet rescan` | Reads every installed CNS-format pack again (none taken from the index) and answers how many packs, reused packs, outfits and failed packs it found. See [Importing CNS-format packs](cns-import.md#the-pack-catalogue) |
| `sbo closet option <fit> variant <n>` | Sets the variant a pack outfit wears (1 is the pack's first). See [Outfit options](#outfit-options) |
| `sbo closet option <fit> toggle <slot> on\|off` | Shows or hides the piece on one material slot (a number) of a pack outfit in the variant it wears. See [Outfit options](#outfit-options) |
| `sbo closet preset save [name]` | Keeps the closet's whole look as a new preset. See [Presets and favourites](#presets-and-favourites) |
| `sbo closet preset wear\|overwrite\|delete <n>` | Wears preset n, gives it the look now or deletes it |
| `sbo closet preset rename <n> [name]` | Names preset n. No name gives it "Preset n" again |
| `sbo closet favourite <fit>` | Marks an outfit as a favourite, or takes the mark off |

For example, `sbo closet wear AiK_CH27_14595:Chest,Legs AiK_CH46_xSH_14462:Shoes` wears Ocean Maid's top and
stockings with Kunoichi Shadow's boots.

One outfit goes on EVE's body mesh with its own skin. Each other outfit goes on one added mesh that follows her pose
and shows only its chosen pieces. A friend's ghost pays one part per added outfit, however many of its pieces are worn.

The body is the outfit picked with the slot `BaseBody` (`<fit>:BaseBody`, any fit with skin): it shows that outfit's
skin and is never switched. Without a pick the `auto` rule puts the outfit that supplies the shoes on the body, so its
shoes sit on the feet they were shaped for, else the first outfit. A skin slot all of whose regions worn pieces cover
is hidden. When a covered region's skin slot on that body also shows other regions (Ocean Maid has one skin slot for
the whole body), the rule takes the look's outfit whose skin hides the most covered regions instead (Kunoichi
Shadow's arms and hands are slots of their own). Ties go to the shoes' outfit, then to the first. The plan names the
switched body and the covered regions whose skin still shows. Fingernails and Toenails pieces are hidden under a piece
of another outfit that covers the hands or feet. `sbo-closet.txt` keeps the picks only: the switch is computed
again at each wear.

A material override stays on her body mesh when the mesh changes. So each wear first takes every override off her body
and then sets only those the look needs (a variant's materials, then the colour layer's instances). A friend's ghost
gets the first 16 overrides, which are then the look's own. `sbo closet off` puts back only the overrides her own
suit had. A dynamic material instance she wore (CNS colours, for one) comes back as a new instance of its parent with
her values. After a Lua load it comes back as its parent only.

Once a second the mix is checked. Tachy Mode's suit (`CH_P_EVE_10`) pauses it, with the added meshes hidden, until
Tachy Mode ends. Any other look the game puts on for 2 s, after a map load or a game reset, gets the mix again. So
does an outfit CNS puts on. That body mesh becomes her own look, which `sbo closet off` gives back. This check
never takes a closet mesh as her own look. The next wear or off does, when SB equipped that suit over the look in the
same open menu. The closet's own wears and previews never count as a change. After `sbo closet off` nothing is watched
until the next wear. A hidden section the game shows again is hidden again. Her own look and the worn words are kept
in `sbo-closet.txt`. In the closet's files each byte of an outfit id outside letters, digits, `_`, `.` and `-` is
written as `%XX`, so a pack's UniqueFitID with a space, a colon or an accented letter reads back the same.
`sbo closet off` and `sbo off` give her own look back and clear the file. At the next Lua load or game start, once EVE
is in the world, the closet gives her own look back and wears the kept words again. A wear or preview before that (on a
loading screen or with the game paused) gives her own look back first and drops the kept words. Words
it can no longer wear (an outfit pack removed) are dropped with one log line. Her own look stays.
Before the first piece of the kept look goes on, the closet writes `sbo-closet-restoring.txt`. It deletes the file 20 s
after the look is on. A launch that finds the file keeps SB's own look and drops the kept words: the last restore never
held, so a pack that crashes the game while it goes on cannot crash every launch. A head piece that is still not in
after five restarts of the restore is left out. The rest of the look stays worn.

`sbo closet wear` and a wear from the Equipment page refuse while SBO itself holds EVE's body or her rig: while she
rides the bike, with the Doro look on (`sbo race look`), with the rifle out in gun mode, while an emote plays or while a
[`sbo wear`](../eve/eve.md#cut-hairs-and-suits-sbo-wear) suit is on. `sbo closet off` still works then. `sbo wear`
refuses a suit the other way round while a closet look is on EVE or waits to be worn again after a Lua load. So the
closet and `sbo wear` never set her body mesh against each other. A `sbo wear` hair stays on with a closet look,
since the closet never sets her hair component.

## Packs

The closet reads the outfit packs in the CNS JSON format (`*.dekcns.json`) that the player installed under `~mods`. It
reads them in place: [Importing CNS-format packs](cns-import.md). No DekCNS code is opened, copied, called or hooked.
It reads no other pack format.

## How it works

The files in `mod/StellarBladeOnline/Scripts/closet/` are pure Lua, except `dress.lua`, `thumbs.lua`, `colour.lua`,
`shape.lua`, `light.lua`, `selftest.lua` and `tone.lua`, which make engine calls.

| File | Holds |
| --- | --- |
| `slots.lua` | The slot list: each slot's layer, kind, menu region and glyph, the ten body regions, the apply order |
| `json.lua` | A JSON decoder for packs: comments, trailing commas, a BOM, `\u` escapes. It never raises |
| `cns_import.lua` | Reads a `*.dekcns.json` pack into items, with piece hints from its material toggle names |
| `packs.lua` | The pack catalogue: every installed `*.dekcns.json` pack from the DLL's `sbo-cns-packs.txt`, by `UniqueFitID`, read in steps from the first closet tick, the load check at each later load. `sbo closet rescan` reads them all again |
| `cache/index.lua` | `closet-index.txt`: each pack's outfits across game sessions, by path, size and time |
| `timer.lua` | The closet pass's timer: a pass over 8 ms logs `closet pass:` with its parts, once per cause |
| `dress.lua` | `sbo closet wear`: the plan from fit maps, the mix on EVE, the once-a-second watchdog, her own look kept and given back |
| `fits.lua` | Fit maps: which material slots of a CNS full outfit make each piece and which show the skin (Ocean Maid, Kunoichi Shadow). Each outfit's own picture (its pack's `OutfitImage`) |
| `thumbs.lua` | `sbo closet thumbs`: the capture rig (one picture a frame) and the picture cache's folders, files and stamps |
| `colour.lua` | `sbo closet colour`: the palette, each slot's role, the swatches and the dynamic material instances on the worn pieces |
| `shape.lua` | `sbo closet shape`: the morph names of the worn meshes, the Shape page's rows and the morph values on EVE's body and the added pieces |
| `light.lua` | The light channels, shadow and custom depth of an added mesh, copied from her body. On the engine's default channel it draws black in SB's menu studio |
| `selftest.lua` | `sbo closet selftest`: the stress test. It wears varied looks one after another, reads each back from the engine and logs one PASS, FAIL or SKIP line a check in `UE4SS.log`. Her own look goes back at the end |
| `tone.lua` | `sbo closet tone`: one log of EVE's skin as drawn on the player pawn and in the menu studio, to compare her head with her body. It names each mesh, its lighting channels, its materials and their parameter values. It changes nothing |
| `options.lua` | `sbo closet option`: each pack outfit's variant and, per variant, its piece toggles, colours, finishes, numbers and shape keys, kept in `sbo-closet-options.txt`; those values on the worn outfit |
| `presets.lua` | `sbo closet preset` and `sbo closet favourite`: the presets and the favourite outfits, kept in `sbo-closet-presets.txt` |
| `look.lua` | Online looks: the SBO server's look form, its checks and each Online character's own look in `sbo-closet-online.txt`, the offline look kept aside in `sbo-closet-offline.txt`. See [Online looks](#online-looks) |
| `suits.lua` | The game's own suits: the NanoSuit rows `head/stock.lua` reads, as Full outfit items under Original. A `_VarN` colour version is a variant of its base suit |

The files in `mod/StellarBladeOnline/Scripts/closet/head/` make the head pieces. `head/wear.lua` makes engine calls.
`head/stock.lua` reaches the game only through its reader's env.

| File | Holds |
| --- | --- |
| `head/stock.lua` | The stock hairs and ponytails: the game's three tables read live as pack-shaped items, their salon colours and colour controls |
| `head/cut.lua` | The two cut hairs (Nyaaa, Mecha Rabbit), their paths read in the game's asset data |
| `head/wear.lua` | The dress's head part: the Hair and Ponytail fits on EVE's own head components, the ponytail rule, field 6 of `sbo-closet.txt`, its own watchdog |
| `head/made.lua` | The components the closet makes for Glasses, Headwear and Mask: made, put on the head socket or master-posed to her body, destroyed, an earlier Lua load's swept |

The files in `mod/StellarBladeOnline/Scripts/closet/equip/` put the closet on the pause menu's Equipment page.
`rows.lua` and `page_model.lua` are pure Lua. The others make engine calls.

| File | Holds |
| --- | --- |
| `equip/rows.lua` | Our rows for SB's Nano Suit and Earring lists and our tiles for its Hair Salon grid, with their text, the filter applied to our rows only |
| `equip/list.lua` | Our rows in SB's Nano Suit and Earring lists: copies of SB's row object with DataIndex -1 after SB's rows, added again once after SB rebuilds the list. A row reads its icon only once it is drawn or one page from the last drawn row; until then it shows its slot's glyph. One entry widget of the list is walked, a few milliseconds a frame, for the game's grade stars and the row's picture. The other entries are read at the places that walk found |
| `equip/salon.lua` | Our hair tiles in SB's Hair Salon grid after SB's styles, with an inert index past SB's own |
| `equip/studio.lua` | The studio EVE on the Equipment page (`BP_Studio_GameMenu_C`), dressed with the closet's look through a dress and head part of its own. Under a worn `sbo character` row it dresses the characters module's follower (`M.character_stage_body`) in place of `Mesh_Body`. When the look goes off, the characters module shows what is under it itself (`M.character_stage_off`). Otherwise a follower that was empty before the look, or that the characters module emptied under it, is empty after it. No file, no watchdog |
| `equip/buttons.lua` | Our Exterior icons Head, Torso, Arms, Hips, Legs and Body under SB's seven, each shown only when its region has pieces |
| `equip/region_list.lua` | A region's page or the Custom sort: our own instance of SB's list widget in SB's list box, each slot's None row then its pieces. Icons are read from the first drawn row to two pages on, again at each scroll |
| `equip/hints.lua` | A line of the game's key hints above its hint bar: the studio camera's keys and the closet's sort |
| `equip/toast.lua` | The game's short message made invisible while a page of ours opens over it |
| `equip/detail.lua` | Our row's or tile's name in SB's detail panel. SB's text goes back when the cursor leaves |
| `equip/widget.lua` | The widget reads the Equipment page's files share: a named widget by its property, the Images of a widget's tree, the widget at a place (child indices from the tree's root) |
| `equip/icons.lua` | The icons of our rows and tiles: a preview picture or a glyph imported once as a texture |
| `equip/page_model.lua` | The closet's pages: Colour and options, a preset's page, the name page, the Yes/No pages, the Shape page and a region page's rows |
| `equip/page.lua` | The page's controller: hover, select and wear on our rows and tiles, the favourite key, the Colour key, the page stack, the native hold, camera mode and preview pictures |
| `equip/camera.lua` | The studio camera and lights: zoom, yaw, pan and height on SB's studio actor, the light presets, kept in `sbo-closet-studio.txt` |

The files in `mod/StellarBladeOnline/Scripts/closet/ui/` are the closet's data model, its glyphs and the parts probe.

| File | Holds |
| --- | --- |
| `ui/model.lua` | What the rows list: each region's slots, each slot's tiles (the None tile first), the outfits, presets and options rows and the choice edits |
| `ui/probe.lua` | `sbo closet probe` |
| `ui/icons/` | The glyph PNGs (see [Glyphs](#glyphs)) |

`wiring.lua` builds `dress.lua` as `M.closet`, `options.lua` as `M.closet_options`, `presets.lua` as
`M.closet_presets`, `colour.lua` as `M.closet_colour`, `shape.lua` as `M.closet_shape`, `thumbs.lua` as
`M.closet_thumbs` and `commands.lua`. It builds `head/wear.lua` as the dress's head part (the options layer gets it
too) and merges the stock hairs of `head/stock.lua` and the stock suits of `suits.lua` into each pack scan. It builds
the studio, the list, the salon, the Exterior icons and the region list in `new`. Its build step `equip`, which
`main/ui.lua` runs with the native part loaded, builds `equip/page.lua` as `M.closet_equip` with the studio camera.
`M.closet_open` is the SBO menu's Closet row. `main/frame.lua` runs the restore at the first tick. Each frame it runs
the dress, head, options, page (list, salon, studio), colour, shape, probe and thumbs ticks, each under a guard of its
own. `sbo off` stops them. For its refusals the module reads `eve`, `fight.gunmode` and `online.modes.race` through
their exports (`uses` in `wiring.lua`).

## The Equipment page

All of the closet is on Stellar Blade's pause menu, on its Equipment page (tab 1). The SBO menu's Online tab has a
Closet row under the STELLAR CLOSET header: it closes the SBO menu and opens the pause menu on the Equipment page.
`sbo closet menu` does the same. When the game does not open its pause menu then, a notice says to open it: Stellar
Closet is on its Equipment tab. With the Closet module off the SBO menu has no Closet row.

The closet is display only. It never writes the game's equipment, inventory or save. The look goes on EVE through
`sbo-closet.txt` as `sbo closet wear` does. The game's own rows and their order stay the game's. Our rows always
come after the game's rows: the game equips by the selected index into its own list, so our rows never change what
the game equips. A native hold keeps the game's Confirm (and on a closet page its Cancel) away from our rows.

### Rows in the game's lists

The Nano Suit list (the suit's Exterior button) gets these rows after the game's suits:

- Colour and options: opens the Colour and options page of the suit row selected last, else of the worn suit.
- Sort: Custom (in the game's own sort modes) or Sort: Default (in the Stock sort): steps the closet's sort, the way
  in and out for the mouse.
- The custom outfits of the installed packs, then the game's own suits the player does not own, marked "(preview
  only)". Such a suit is shown for preview only: it is never added to the inventory.
- Make preview pictures, Clear preview pictures and Reset Stellar Closet, last.

The list's sort is the game's own control (Triangle on a pad, the game's sort key on the keyboard). After the game's
own sort modes come two of the closet's:

- Custom: only the custom outfits, in the closet's own list over the game's list (the game's list and its order stay
  as the game has them, so no Confirm or click of the game's reaches a game item). Its last row, Sort: Stock, steps
  on too. Back returns to the game's list.
- Stock: the game's own suits and the game's suits the player does not own (preview only).

A Custom sort with no row (no custom outfit installed, a search with no match) says "No custom outfits to show."
(`closet.equip.no_custom` in every `ui/text/` file). An empty Favorites page says "No favourites yet.". A page with no
row draws the game's item layout (`InfoDetail`), so the game's Equipped badge of its last row does not show.

The next sort press returns to the game's own sort. A line above the game's hint bar names the closet's sort. Without
the native hold of the sort key (an older DLL) each sort of the game's steps the closet's sort.

In the first 2 s after Custom opens (`EquipPage.TOP_SETTLE`) the closet does not trust a counted sort press alone: a
press once came there with no key pressed. A press steps the sort then when the F key or the pad's Triangle (Y) came
with it, within 0.25 s (`EquipPage.DROP`). It is the same with rows and without. A key tap shorter than the key bind's
poll sends no word, so its press is dropped. A press and its word more than 0.25 s apart do nothing either. The log says
the first dropped press of each cause with its time: `equip: a sort press 1.20 s after the closet's sort opened was
dropped: no key word came within 0.25 s`.

The sort key on the game's own sort is no input the closet counts. When the game's sort index moves, the closet reads
the list in full for half a second. The detail panel, the stars and the selection then follow the row the game selects.
The first time the log says `SB's sort (SortIndex 0 to 1) with no input`. The game's sort label belongs to its pause
menu. In a menu opened again the closet finds the label by its name (`Text_Sort`, `Text_Sort_ar`), so a list that opens
on Custom says Custom.

The Earring list gets the pack earrings after the game's earrings. A row of ours shows its preview picture, else the
outfit's own picture from its pack, else the slot's glyph. The game's detail panel shows our row's name.

The row under the cursor shows on the studio EVE at once: our row with the worn look, a game row without the closet's
piece of that list (the game's piece under the kept head pieces and colours). A suit of the game's that the closet put
on the studio is never taken for the game's own worn suit, also after the menu closed on that studio. On a new studio
that same suit is the game's own. While a `sbo character` row is worn, the studio shows that character in her own
outfit. Our rows then go on her at her own height, on the body the
characters module draws over her. Under a character whose head is part of her body (Hazel) our rows do not go on the
studio. The game's suits are the characters module's to show there (see
[Suits on the worn character](../characters/characters.md#suits-on-the-worn-character)). Select (A on a pad, Enter or
Space, a click) on our row wears it at once, with no question. A real equip of the game drops only that list's closet
choice: an equipped suit drops the custom suit, the head pieces and colours stay. A rebuild of the list, a sort (Y)
or a list switch (LB, RB) is no equip. Favourite (R3 on a pad, G on the keyboard: the game's own Favorite keys) marks a
custom outfit as a favourite or takes the mark off. A click on its Favorite hint does the same. F stays the game's
sort key on the Nano Suit list.

With a custom suit worn, the Nano Suit list opens on the Custom sort with the cursor on the worn suit. The game's list
has no row for a pack suit. After the player changes the list's sort, it no longer opens this way. It does so again
after the pause menu closes or shows another tab. The Custom sort always opens on the worn suit when one is worn.

The Colour key (D-pad Right on a pad, the Right arrow on the keyboard) opens a page for the row under the cursor: the
Colour and options page on an outfit of ours, Global colours alone on a game suit, a preset's page on a preset. The
Colour and options row and a click on the Colour & options hint are the mouse's ways to the same page. The left
stick's left and right open nothing.

On the Earring list the Colour key and a click on the Colour & options hint open the Colour and options page of our
pack earrings and of our stock earring rows. The game's own earring rows have no options page.

### The Hair Salon

The game's Hair slot opens the game's own Hair Salon page, not a list. Our hairs go there as extra tiles after the
game's own styles: the pack hairs, the pack ponytails and the game's own hairs the player does not own. They get
tiles only in the Hair Salon opened from the Equipment page, never in a hair salon in the world. The tile under the
cursor shows on the studio. Select on our tile wears it through the closet. No salon function of the game (Apply,
purchase, dye) is ever called on our tiles. The game's own hairs, dyes and Apply keep working. Applying a game hair
drops the closet's hair choice, as an equipped suit drops the custom suit.

Every hair tile, ours or the game's, opens the Colour and options page of its hair: Y on a pad, F on the keyboard, a
right click on the tile or a click on the Colour & options hint. A game tile opens the stock hair fit of its alias.
The page reads the hair's parts first (see [Head pieces](#head-pieces)).

### Exterior icons and region pages

Our Exterior icons Head, Torso, Arms, Hips, Legs and Body sit under the game's Exterior section, two to a row as the
game's own, before the Comrades title, in the game's style with our glyphs. Each shows only when its region has
wearable pieces. Select on an icon (A, Enter, Space) or one click opens its region's page in the game's suit-list
style: our own list in the game's list box, below the tab strip. Each slot starts with its None row ("Glasses:
None"), then its pieces. Head has no hair: hairs live in the Hair Salon. Head lists the earrings with the glasses
under Accessories, the stock ones too, so a character who owns no earring or face decoration still reaches them.
The game opens no Earring or Face Decorations list for such a character. Select on either of those game icons (A,
Enter, Space or a click) that leaves the game's list closed for 1 s (`EquipPage.SB_NONE`) opens the Head page on
Accessories by the Head icon's own route: the focus goes to our Head icon, then the page opens at the next read, 0.1 s
(`EquipPage.TICK`) after the press at the soonest. A Select in between is spent. The game opens its list inside the
press (Ghidra: `FUN_141dc0110` calls the state change `FUN_141db5360`). In a game log it showed 13 to 59 ms after a
click. A click whose icon reads its hover only within the next 0.5 s starts the wait too, counted from the click. A
second press keeps the first deadline. Another game icon, an icon of ours hovered or focused, or another page ends the
wait. When the game's list opens in that time, the game's list keeps the keys.
From the Face Decorations icon the page opens on
the worn Glasses row, else on the first one ("Glasses: None"), selected and scrolled into view
(`EquipPage.SB_NONE_ROW`). From the Earring icon it opens on the row the Head icon opens on (the first worn row:
"Earring L: None" with no earring worn).
The game answers such a press with its short message "No items available to equip.". A refused press shows it and opens
no list (Ghidra: `FUN_141dbfbf0`, return 2), so a new message shortens the wait to 0.25 s
after the press (`EquipPage.SB_REFUSED`).
Not to nothing: the game shows the same message type for every icon it refuses, in combat and in Tachy or Fusion mode
too, so the message may be an earlier press's. A list that opens shows before the 0.25 s are over and ends the wait.
`equip/toast.lua` makes that message invisible. It looks for it in each pass from the press on, over our page too, until
it hid one, the game's list shows or 1 s went by. With no press on those icons it does nothing. A message it hid for an
earlier press proves nothing: the 1 s rule holds then.
The message's class comes from the game's own UI definition of logic type 0x78 (`SBUIDefinitionData`), found by a walk
over the objects in the first pass after the press, alone in it (about 2 ms in two game logs). Its `WidgetPath` is a
soft object path, not a soft class path (Ghidra: record `0x145f2ec48`, kind 0x10). The game appends `_C` to its text
when that is missing and loads the class (`FUN_1422b6ad0`), so the closet does the same without the load. That the
stored text has no `_C` is inferred. The log says it. A walk that found nothing is made again at a later press, 3
times in a row at most (`Toast.TRIES`). Only a message on top of the screen gets opacity 0. It stays in place, so the
game still closes it by itself. The log tells the cases apart, once a press, each after "equip: SB's short message: ":
`class not in memory: <path>`, `no widget on top (<n> nested)`, `<n> widget(s) hidden <ms> ms after the press`, then
the opacity 0.3 s later.
Our rows are objects of the game's row class. Before any game list opened, the page took that class from the game's
list. On an empty slot the game's list holds only its blank padding entries, so our rows were blanks: the game's
padding took them off and the page drew no row. Now the class skips the blanks. With no game row it is the game's
row class by name (`List.ROW_CLASS`, the class of the game's row asset
`/Game/Art/UI/Data/Equip/BP_EquipInvenData.BP_EquipInvenData_C`, which the game loads only when it adds a row; a miss
loads its Blueprint once a Lua load, then looks again; a failed lookup is not tried again for `List.ROW_WAIT` s; the
log says "SB's list holds no SB row" once). In a world the closet asks that class async after the key icons and
keeps it in memory with one row of it in the root set (`List.hold_row_class`), so the page's open takes it from that
row with no load and no search. A class still loading (the AsyncLoading or NeedLoad flag) makes no row. The native `/Script/SB.SBGameMenuEquipInvenData`
of the earlier fix is the game's row data struct, not a class: a row made from it crashed the game. A row class must
be a class (`List.is_class`). A struct, a default object or a freed object makes no row: the log says "is no class"
once and the page shows no rows.
The selected row shows in the detail panel (the game's stat and skill lines hide). Select on a piece or None wears it.
A left click selects the row under the pointer (see [How the lists take input](#how-the-lists-take-input)).
The page counts each press of the left mouse
button itself (one a click), so a short click right after the page opens selects its row too. UE4SS's mouse bind can
miss a press shorter than its poll. Until the page sets the list's scroll offset itself, a click reads the rows from the
offset the open left: the top of the list while its first drawn row is the first row, the open's row is one of the
whole rows at the top and no key, wheel notch or click moved the selection. A page that opens scrolled to its row (Face
Decorations) reads the rows from the page's first offset at once while that offset is a whole row, the first drawn row
is on it and the selection is still the open's. At the list's end the offset can stop on a part of a row: a click then
waits a tick or two for the page to read it back. A click made while the page does not know the list's view yet is
held for up to 0.6 s. It acts once the page reads its offset back, only if that offset is a whole row on the first row
drawn at the click with the same selection and the same number of rows drawn. A click made while no row is drawn
(the refill after the open's jump) and the page's offset is a whole row is held the same way, only once the page read
the list drawn at that offset. It acts once that offset is read back with the first drawn row on it. A scroll, a part row, another click or
key, a closed page or the end of the hold drops it. The log says why.
The page hides the game's grade stars on our rows, in its ticks and in the frames between them. Each open makes a new
list with new entries. A tick that reads icons hides no stars. So the frames do, for up to 4 ms each
(`RegionList.BUDGET`), until 0.5 s (`RegionList.STARS`) after the last rows put in, scroll or redraw. A frame that hid
stars reads no icon. One that loads or wears a piece hides none. The entries are made and drawn in the same frame, so
the stars can still show for one frame after an open. On the last rows it can be a few frames (inferred). The log
gives the entries, the frames and the time from the open once. In the game's own lists the closet also checks which
row each drawn entry holds, on each read after input. A mark or a new picture makes the closet redraw the list. The
game then draws its entries again with other rows, so the next read that finds entries drawn checks all of them, with
input or not. The log says the first time a redraw moved a row's stars: `our redraw gave drawn entries other rows`. A
counted click that lands off the list pans the view. A counted click on the list under no row acts on nothing. A click
counted while no pass read the count is dropped. The log says each one. Back (B, Esc, Backspace, a right click on the
list) closes the page, the game's list and grid come back and the focus goes back to the icon. A right click over EVE
turns the view. Back on an icon is the game's own Back.

A region page of pieces has two sorts, Default and Favorites: Triangle on a pad, F on the keyboard or a click on its
Sort hint steps them. The game's sort label names the sort. R3, G or a click on the Favorite hint marks the piece under
the cursor as a favourite or takes the mark off. The game's own favourite mark shows on its row.

On the Body page the Colour key (D-pad Right, the Right arrow), the Shape row or a click on the Shape hint opens the
Shape page: one slider per body shape value (see [Body shape](#body-shape)). On a pack piece the Colour key opens the
piece's Colour and options page instead. Back on the Shape page returns to the Body page.

### How the lists take input

The closet's lists take input the way the game's own lists do (Test-all, 2026-12-20, the game's Exospine list). This
holds on every region page (the Head page too), the Custom list, the Presets list, Mix and Match and our rows in the
game's lists:

- The mouse wheel over the list scrolls its view only, one whole row a notch (the game's list scrolls about half a
  row). The selection, the detail panel and the look stay. Nothing is worn. The view stays where the wheel left it
  until the selection moves. Off the list the wheel zooms the camera as before. Over the list the game's own zoom is
  kept off (see below).
- Hover is not the selection. The game's own lists draw a thin outline. Our region lists take no hover at all.
- One left click selects the row: the detail panel, the hints and the row's selected style follow. Nothing is worn.
  A click held until the list's view is known selects in the same way.
- A double click on a row wears it at once. Enter or Space on the selected row wears it. A double click is the one
  Windows reports: it wears the row its first press selected (see below). A double click on a hint acts once, as one
  click. A third click starts a new pair.
- Up and Down move the selection and wear nothing. On a pad the D-pad and the stick move it, Confirm wears it.
- The game's page keys, 1 and 3 or L2 and R2 (LT and RT), page every list (see "The page keys" below).
- A wear still sends the Online look as before. Select on the worn row takes it off, as before.
- With an outfit of the closet worn, a double click, Enter, Space or the pad's Confirm on the row the game itself has
  equipped takes the closet's outfit off, each time. One click does not. With nothing of the closet's worn over that
  list the row is the game's alone (see "The game's own equipped row" below).

EVE shows the worn look only: a selected row puts no preview of its look on her, a comrade shows its closet choice
(controller's ruling, `EquipPage.PREVIEW = false`). Setting `EquipPage.PREVIEW` to true in `equip/page.lua` turns the
preview of the selected row back on. The Hair Salon's tiles stay as they were: the tile under the cursor shows on EVE
and a click on it wears it. The game's own rows in its lists stay the game's.

The selected row's assets still go into memory after it rests 0.12 s (`EquipPage.HOVER_WEAR`): the studio warm asks
them through the game's async `LoadAsset`. The closet holds none of them. The engine may free them again while the row
stays selected. So Select (Enter, Space, a double click, the pad's Confirm) checks each one again
(`studio.warmed(fit, true)`). A freed one is asked async again first and the row is worn at a later pass. The frame of
the wear checks once more. The closet keeps no hold of its own on a worn piece either: it stays set on EVE's
components while it is worn (in the game test `SB.Earring_010` stayed on for 75 s with no load). Whether that alone
keeps it from the engine's collector was not read in Ghidra. Game test of
`8d4f40acc`: Enter on Black Rectangle (`SB.Earring_010`) 1.5 s after its warm found it in memory loaded its mesh, AnimBP
and physics asset on the game thread (172 ms).

#### The game's own equipped row

The closet learns that the game equipped a suit from the list: the row with the game's badge is another one than at the
last read. The game's equip (`FUN_141dcbd40`, build 26123051) gives no such change when the pressed row is the one it has
equipped already. What it does then depends on the slot:

| Slot | A press on the row the game has equipped |
| --- | --- |
| Nano Suit, Drone, Lily, Adam: the default suit | Nothing (a message). |
| The same slots, another suit, the default not owned | Nothing. |
| The same slots, another suit, the default owned | The game puts the default suit on. |
| Glasses, Earrings | The game takes the piece off. |

So the closet takes its own outfit off itself on such a press (`pace.take_own` in `equip/page.lua`). A press on a row the
game has not equipped stays with the game's equip and the badge rule: it acts once.

- Enter, Space and the pad's Confirm: while an outfit of the closet is worn over the selected equipped row, the native
  hold keeps Confirm from the game (level 3, as on our own rows). The game's piece stays on. This holds
  on the Nano Suit, Glasses, Earrings and comrades' lists. The hold stays at level 1 for 0.25 s (`EquipPage.DROP`) after
  that press, as the game may read the same press after the closet.
- A double click on the Nano Suit or a comrade's list takes the closet's outfit off too. The native hold does not see the
  mouse: a list click reaches the game through the list's own listeners. `FUN_141dc0f20` is the mouse's shared way to the
  game's equip. Its callers are the list's two listeners (`0x141df123b` in `FUN_141df1220`, `0x141df12e9` in
  `FUN_141df12c0`) and a second entry of each (`0x141df1267`, `0x141df1325`). The equip's one other caller is the Confirm
  handler (`0x141db7164` in `FUN_141db7110`). A player who owns the default suit and has another one equipped gets the default
  suit from the game on that double click, as with no closet. Only a native change can keep it.
- One click never takes the closet's outfit off, also when it makes the game equip its row (below).
- Mix and Match pieces on EVE's body count as the closet's outfit on the Nano Suit list: such a press takes them off, as
  the first pick of a game suit does. Head pieces and hair stay.
- A double click on the equipped Glasses or Earrings row: the game takes its piece off, the closet's stays on. The next
  double click equips the game's piece again and takes the closet's off. Never both off in one press. The closet may read
  a double click before or after the game acts on it. Both orders give the same result.
- The Hair Salon has other code (`FUN_141e28e30` equips the tile's hair) and stays as it was: the game's Apply takes the
  closet's hair off once the game's badge shows on a tile.

One click of the mouse can make the game equip. `FUN_141dc89d0` binds two listeners to the list. The double click
(`ESBUMGWidgetListView_OnDoubleClicked`, value `0xf`) runs `FUN_141df1220`, which always equips. The mouse press
(`ESBUMGWidgetListView_OnPressed`, value `0x11`) runs `FUN_141df12c0`. It equips only when the list's last two focus
changes gave the same row: `+0x3c8` and `+0x3cc` of `WB_Equip_Inven`, compared at `0x141df12c8` and written by
`FUN_141dc9560` at `ListFocusChanged`. That is the first list after a start: its selected suit has no E yet, the closet
gives that list its focus twice, so one click equips it (in a game test 2 of 2 starts). That the second focus is what
makes the two rows equal is inferred. A second possible cause is the list's start state, also inferred: `FUN_141dc89d0`
writes -1 to `+0x3c8` and `+0x3cc`, so the two are equal before any focus change. No test told the two apart. The closet
reads the new badge about 0.1 s after the click and judges it once the clicks of that pass are read (`pace.settle_new`):

- After one click (within 1 s, or in the first three list reads after it) the closet's outfit stays worn. The new
  badge is the one later equips are compared with. On a comrade's list the new badge goes off as the first one did. On
  the Nano Suit list EVE in the world wears the game's suit then. For 2 s after such a click (`Dress.SOON`) the closet
  reads her body in each pass and puts its outfit on again at the first wrong read, once. After that the check is once
  a second and needs two wrong reads, as before. Such clicks never count as something outside that fights the closet's
  outfit. The log gives the time from the click ("a kept click: the mix again 40 ms after it") or says that nothing
  changed.
- After a double click, Enter, Space or Confirm on the game's row the outfit comes off, also when the first click of the
  double click made the game equip already. A click on the bar's Equip hint counts as Enter.
- A double click counts only when its first press was on a row of the game's in that list. One on the Nano Suit tile, on
  a hint, on a row of ours or off the rows leaves the next click one click. So does the change to another list.
- The game's equip on a comrade's list can be read while the closet fills that list again. The same rules hold then. A
  badge that comes back with the fill, or a new one with no press of the player's before it, is no equip there.
- With no click of the player's (a preset of the game, another menu) it comes off as before.
- Glasses and Earrings: the first press of a double click can put the game's piece on and the second one takes it off
  again. The closet waits for three list reads after a double click there. Its own piece stays on when the game's went.

The hint bar reads Equip on the equipped row while an outfit of the closet is worn over it (`pace.sb_equip`). The game's
own type comes back when that outfit comes off and when the menu closes. When the selected row is no longer the equipped
one (the game took its piece off, the player switched the list), the bar is left as the game wrote it. On Glasses and
Earrings the bar's Equip holds for Enter, Space and the pad's Confirm only: a double click takes the game's piece off
there. On a comrade's
list the game's badge is off while the closet's outfit is worn. On EVE's lists the game's E stays on its row: the badge
is the flag `Equiped` of the game's list item. The closet writes it on the comrades' lists and in the salon only.

After a start the game's own equipped row can show no E until the game equips it once. The game compares two things. The
list's flag looks for the item's own instance id among the equipped items (`FUN_141dc9810`, the flag set at
`0x141dca0a7`). The detail panel compares the item's table id (`0x141dc6f61`). So the panel can read Equipped while the
row has no E. That the two ids differ after a start is inferred from the missing E. No test has read them. Why they
would differ is not known.

The game's window asks Windows for double-click messages. Ghidra (build 26123051): `FUN_142be9d20` writes the class
style 8 (`CS_DBLCLKS`) at `0x142bea0c9` into the class named `L"UnrealWindow"` (`0x145fcb070`) and registers it with
`RegisterClassW` at `0x142bea0de`. The class's window procedure `0x142bed180` runs `FUN_142bed1e0`, which hands the
message `0x203` (`WM_LBUTTONDBLCLK`) on to Slate's `FUN_142bf2870` with the button's down and up. So Windows applies
its own double-click time and place. The second press of a double click comes as `WM_LBUTTONDBLCLK`, not as a
press. The closet's window procedure (`native/src/closet/wheel_game.inc`) counts that message apart from the presses.
`sbo_clicks` hands both counts to Lua (`M.left_clicks()`: the presses, then the double clicks). In the game's lists each
double click comes after the presses of its read, as the second press on the row under the pointer: on the row the
press before it selected it wears that row.

In the game's lists the hover alone does not name the clicked row. In the game test of `ec0cc68b4` 4 of 22 double clicks
wore nothing: no drawn entry ever read `IsHovered`, while the game had selected the clicked row. `IsHovered` is a bit
that the entry's mouse enter sets, not a test of the pointer's place. From Ghidra (build 26123051), a mouse move that
Slate makes itself while a button is held skips that enter (`0x142cdbc1f`) and still stores the row as seen
(`0x142cea240`). That this happened in the 4 misses is inferred, not shown.

So a press there is judged by three signs (`List.pressed` in `equip/list.lua`). A row not selected yet selects itself on
the mouse button's down (`FUN_143cd2e80`). The pointer's place must be able to hold that row: `RegionList.ROWS` and the
first drawn entry give one row, or two neighbours, as the list can rest on a part of a row. An entry that reads hovered
must be the same row. If two signs name different rows, nothing is worn. Nothing is worn under the last row, on the scrollbar
or off the rows either. Near the game's blank entries at the end of a short list, the last row counts only when
it reads hovered or the press moved the selection onto it. A double click acts at once, with no wait, on the row of its
first press (`pace.sb_click` in `equip/page.lua`). The pointer must be less than 8 units (`Cam.DRAG`) from that press. A
key, a pad button, a wheel notch, Back, a right click or another list or page between the two ends the pair. A row of
the game's stays the game's.

The place does not count in one case: the press moved the selection onto the row that reads hovered. `RegionList.ROWS`
is measured on 16:9 screenshots. Where the game draws the list on a 21:9 or 16:10 screen is not known. If it is
elsewhere, a double click still wears a row that its first press selects and hovers. A double click on the row selected
before, or one with no hover, then acts on nothing.

Each refused double click logs one line: the cause, the pointer, the drawn entries, the row by place, the hovered row and
the game's selected row. The click that brings the game's window to the front logs `nothing read` in their place.

Two limits are left:

- In every list that can scroll (9 items or more, also at its top) the 10 units between two rows cannot be told from the
  rows. A double click there, with no hover and the selection unchanged, wears the selected row beside it. It takes that
  row off when it is worn. The exact place needs the part of a row that is scrolled away, which no function of the list
  gives to Lua. From Ghidra (build 26123051), the list's table view (`UListViewBase` `+0x208`) holds its scroll offset
  in rows as a double at `+0x418`. The DLL would have to read it.
- A row that was selected before the press wears nothing with no hover read where the pointer may be on no row: the cut
  ninth row at the bottom edge and the lower part of the last row before the game's blanks.

Who zooms on the wheel, from Ghidra (build 26123051): the game's Equipment tick runs `FUN_141dbe790`. With one of the
game's lists open (state `+0x1e8` is 2) and no pad read it hands the wheel axis (`+0x420` of the input singleton) to
`FUN_1422aa6f0`. That adds the notch times the studio's `CameraSplineMoveFactor` (`+0x2f0`) to `TargetSplineProgress`
(`+0x810`). The game's own list keeps the wheel from that axis. The closet's list takes no mouse hit, so a notch over
the Custom list scrolled it and zoomed the view too. While the pointer is over the Custom list the closet sets
`CameraSplineMoveFactor` to 0 and puts the game's value back when the pointer leaves the list, the list closes, the
camera mode starts or the game reads a pad (`self.list_wheel` in `equip/camera.lua`). A region page opened from the
Exterior grid (the Head page) needs none of this: the game's list is closed there and the state is not 2. Opened over
one of the game's open lists it could zoom in the same way, so it is covered too.

On a region page (the Custom list too) the left clicks come from that count. A double click acts on the row its first
press picked (`pace.second_press` in `equip/page.lua`). The row under the pointer is not read again: the first press
moves the selection and the list's scroll offset is not known for the next passes, so that read found no row and a fast
double click only selected (game test of `96b1a9e22`). It wears nothing in these cases, with one log line:

- The first press picked no row: no row under the pointer, a hint, or the click that brought the game's window to the
  front.
- A page change, Back, a key, a pad button or a wheel notch came between the two presses, or the game moved the
  selection itself.
- One read holds a double click and a press on another row than the press before it: the count gives no order, so the
  double click may be either row's. It wears the later row only when the press before was already
  `EquipPage.PAIR_MAX` (1 s) old at the read before the last one. The time of the read itself does not count: a hitch
  holds clicks back for one read.

A first press the list still holds (its view not known yet, `RegionList.HOLD`) keeps its double click: the row is worn
once the list gives it. When the list drops the held press nothing is worn.

Two presses Windows did not join (each `WM_LBUTTONDOWN`) are two single clicks and wear nothing. On the closet's other
pages a double click is no press, so two quick clicks never press Delete and then Yes at one place. The Hair Salon
ignores it. While the count reads, a click of UE4SS's left mouse bind does nothing on these lists, so one press acts
once. The bind can come a few hundredths of a second after the count. It is dropped for `EquipPage.CLICK_SAME` (0.5 s)
after a counted press in the framing of Make preview too, where the count is not read: Cancel or Take picture may then
be under the pointer. With an older DLL that counts nothing the bind's clicks act. The bind sees no message: there two
clicks on the same row within `EquipPage.CLICK_SAME` (0.5 s) are a double click. A click before Back never pairs with
one after it.

### The closet's pages

The closet's pages show in the game's settings style on the Equipment page, over the game's list (hidden while they
show). The studio EVE stays visible. Up and down walk the rows, left and right change a value, Select runs a row,
Back (B, Esc, a right click) closes the page and goes back one level. A click on a row works too. Each page opened
from another goes on a stack: Back closes one page at a time, the game's list comes back with its selection once the
last one closes.

- Colour and options: Global colours first (see [Colours](#colours)), then the outfit's options (see
  [Outfit options](#outfit-options)) for an outfit that has some. The outfit shows on the studio while it is edited.
  On a game suit or an outfit with no options the page has Global colours only.
- A preset's page: Load, Overwrite with current look, Rename and Delete. Rename opens the name page. Overwrite and
  Delete ask with a Yes/No page.
- The name page: 12 places, each a rolling value of A to Z, a to z, 0 to 9, space and `-`, then Save. It starts from
  the preset's name, cut to 12. Left and right change a place, up and down move between places. Save names the preset.
- Yes/No pages: Reset Stellar Closet ("Every closet piece and colour comes off EVE"), Clear preview pictures and a
  preset's Delete. Yes runs it, No or Back does nothing.

Reset Stellar Closet runs `sbo closet off`: every closet piece leaves EVE and `sbo-closet.txt` is cleared. It sets
every colour role back to Off (`sbo-closet-colour.txt` is deleted), sets every body shape value back to 0
(`sbo-closet-shape.txt` is deleted), gives every pack outfit its pack's options back (`sbo-closet-options.txt` is
deleted) and puts the studio camera and lights back to the game's. A notice says it is done. Presets stay.

A pause menu that closes, a tab change, `sbo ui reset`, `sbo ui off` or `sbo off` closes every closet page, drops
the native hold and shows the game's list again. `sbo off` also takes our rows, tiles and icons out of the game's
widgets. The kept look stays on EVE.

The closet's keys (J, L, I, K, U, O, C, Backspace, V, P, G, Shift+U and Shift+O) are bound when the mod loads, for
every player, since UE4SS cannot take a bind back. They act only while the Equipment page shows. On that page the
closet takes only the arrow keys, Space, Enter, Esc and G of the navigation keys, never W, A, S, D, Z or Q.

### Hints and clicks

Our hints sit in the game's own hint style at the bottom right, beside the game's hint bar. Our hints and the game's
bar take at most two rows, with the same gap between every two hints. Each hint is measured a frame after it is drawn,
then the line is laid out again with the measured widths. When the full labels need a third row, Colour & options
reads Customize. A result message (`<preset> saved`, `Preview picture saved for <name>.`) takes its hint's place for
2 s: it hides the hints it covers and adds no row. On the keyboard a one-key hint shows the game's square key icon
(`KeyIcon_KeyBoard_<key>`). A hint of several keys shows their names with no icon. The icon of `/` is
`KeyIcon_KeyBoard_Slash`, the texture of the row `Default_StandardKeyboard_Slash` in the game's
`UIKeyImageAssetTable`. That name comes from an FModel export of an unknown game build and is not confirmed in game yet
(the log line `key icons preloaded: 14 of 14` would confirm it). The icons and the pad glyphs come into memory through
the async load after a world start. A hint never loads one itself: without its icon a key shows as text and a pad action
keeps the game's glyph (the missing `/` icon had frozen the menu for 88 ms).

On the game's stats page (View Stats) none of our hints shows. Our keys, pad buttons and clicks do nothing there: each
one is the game's. The closet knows the page by the type of the game's hint bar (`EquipStatViewer`). The hints come back
when Back returns to the list or the grid. The page cannot open over a closet page or the Custom list. Its two ways in
(`FUN_141db73a0`, `0x141db6070`) are handlers of the game's input dispatcher. The native hold keeps every action from it
there. In a game test 3 of 3 clicks on the View Stats hint and 2 of 2 presses of R did nothing on the Custom list.

A hint of the game's bar that does nothing is not drawn (`pace.sb_dead` in `equip/page.lua`). The bar shows on the Custom
list and in Make preview over a game list. The other closet pages and the camera mode hide the whole bar. The bar's hints
on the Custom list:

| The game's hint | On the Custom list | Drawn |
| --- | --- | --- |
| Favorite | G, R3 or a click on it marks the row | With a row |
| Zoom, Rotate | Read in the game's tick (`FUN_141dbe790`), which the hold does not reach | Always |
| View Stats | Nothing: the hold keeps the action from the game | Never |
| Equip, Unequip | Space, Enter, Confirm or a click on it wears the row or takes it off | With a row |
| Back | Esc or B leaves the list | Always |

With no row (an empty list, a search that matches nothing) and in Make preview Favorite and Equip do nothing, so they
are not drawn either. In Make preview the game's Back is not drawn too: a click on it did nothing. Our Cancel beside it
does what Esc and B do there. On the game's own lists Favorite is not drawn on a row of ours that is no custom outfit: G
marks custom outfits only. A click on the Equip hint there wears our selected row or takes it off, as Enter. A click on
Favorite marks our custom outfit, as G. On the game's row both hints are the game's.

The hints come back when the game's own list has the input again: Back, a sort step, a closed
menu, `sbo off`. The game sets each hint's own visibility every frame (`FUN_141dbe210` queues a Refresh, `FUN_1425157f0` runs it). So the
closet collapses the hint's content and takes the hint's padding in the bar off. The hints right of it close the gap. The
closet finds a hint by its action's pad key (`InputAction1`): Square for View Stats. One log line names the hint found
and its padding, another says that a bar has none. The hints are read again every 0.5 s (`List.QUIET`).

The game also draws a hint for its two page keys (the triggers, 1 and 3) beside the list. The closet never hides it:
the keys page our lists too.

### The page keys

1 or L2 goes a page up, 3 or R2 a page down:

| List | What a press does |
| --- | --- |
| The game's own lists, on its rows and on ours | The game pages its list. It moves the selection by the rows that fit the view, stops at the first and the last row and scrolls that row into view |
| The Custom list and the region pages (Head, Weapons, Presets) | The closet scrolls its list's view by 8 rows (`RegionList.ROWS.full`), at most to the first or the last page. The selection stays, as with the wheel |
| Mix and Match | The region before or the next one, wrapping |

A list of the closet's that fits its page does not move and makes no sound. In Camera/Lighting, Make preview, a closet
page over the list (a Yes/No question, Colour and options), the search box and the game's stats page the closet does
nothing with these keys. A held key pages once. On a region page the triggers no longer zoom: the right stick does (up
zooms in).

How a press arrives (Ghidra, build 26123051):

- On a row of ours in the game's list the native hold (level 3) used to keep the triggers from the game, so nothing
  paged. The hold now lets them through in the Equipment logic. The Hair Salon still keeps them, as they are its dyes.
  The game's page jump is `FUN_1424dfbf0` (UI messages 0x14 and 0x15): the step comes from `FUN_142531160`, the move from
  `FUN_142531880`. It works on the ListView's items, so our rows count as any other.
- The Custom list lies over the game's open list (state 2 of the Equipment logic). The native hold keeps the triggers
  from the game there and counts them for the closet.
- A region page lies over the game's grid (state 1). The game registers its two trigger actions only as a list opens
  (`FUN_141db6090`, taken off by `FUN_141db6680`), so on the grid they reach nothing. The closet counts the keys 1 and 3
  from the messages of the game's window (`page_key` in `native/src/closet/equip_hold.h`) and takes the triggers from its
  own pad read. A page key moved to another key in the game's settings is not read on a region page.
- On the game's own list that count pages nothing. It tells the closet that there was input, so the closet reads the
  moved selection and its hold follows it.
- A press that comes both ways counts once (`PagePresses` for the keys, `pace.page_press` for the pad).

A hint with a mouse way is clickable. One left click acts: the game gives a hint its hover a frame after the click, so
a click that finds no hint hovered waits 0.3 s for one. The clickable hints:

| Hint | Where | Pad and keyboard | Click |
| --- | --- | --- | --- |
| Favorite | A custom outfit row of the Nano Suit list, a piece of a region page | R3, G | Marks the piece or takes the mark off |
| Sort | A region page of pieces | Triangle, F | Steps Default and Favorites |
| Colour & options | An outfit row, an earring row of ours, a hair tile, a pack piece of a region page | D-pad Right, the Right arrow (Y, F in the Hair Salon) | Opens its Colour and options page |
| Shape | The Body page off a pack piece | D-pad Right, the Right arrow | Opens the Shape page |
| Save preset | The Exterior grid | View, N | Saves the look as a new preset |
| Make preview | A row or tile of ours | View held, P | Starts Make preview |
| Take picture, Cancel | Make preview | A, Enter; B, Esc | Takes the picture; leaves Make preview |
| Camera/Lighting | Where the studio camera works | L3, C | Turns Camera/Lighting on |
| Light | Camera/Lighting | D-pad Right, V | The next light preset |
| Brightness | Camera/Lighting | Square held with LT or RT, Shift+U or Shift+O | A left click brighter, a right click darker |
| Reset | Camera/Lighting | R3, Backspace | Resets the camera |
| Leave | Camera/Lighting | B, C, Esc | Leaves Camera/Lighting |

### Glyphs

The closet draws its own glyphs: white line art, 41 tile glyphs for the 73 slots (`slots.lua` names each slot's), the
None glyph and 9 small glyphs (Original, Custom, the camera modes, the light presets). The sources are SVG files in
`tools/closet_icons/svg/`. `python3 -I tools/closet_icons/render.py` renders them with headless Edge or Chrome to
`assets/sbo/SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline/Scripts/closet/ui/icons/<name>.png` (256 px, the small glyphs 64 px). The PNGs are in Git LFS
and listed in `assets/manifest.json` (write a rendered PNG's new sha256 and size there: `tests/tools/assets_test.py`
checks them); `tools/install.py` ships them in the mod folder. An Exterior icon shows its region's glyph (`head.png`, `torso.png`, `arms.png`, `hips.png`, `legs.png`,
`body.png`). Render again after a change to an SVG; `tests/tools/closet_icons_test.py` checks each PNG against its SVG.

`equip/icons.lua` imports each glyph or picture it shows once with the engine's `ImportFileAsTexture2D` and gives a
row the texture's object path as its icon. A hidden image in the root set holds each texture, so the engine does not
free it. A texture that reads invalid is imported again.

One import is one block of the game's thread, about 12 ms: the engine reads the file, decodes the PNG and copies its
pixels in the call. In one game test an import took 72 ms. Which part took the time is not known. An import over 16 ms
(`Icons.SLOW_IMPORT`) logs one line with its file and its parts: the engine's call, the hidden image that holds the
texture, the rest. The mod cannot split the engine's call. So the pictures are imported before a page needs them. On
the title screen the closet imports one picture a frame (`preload_next`), from the merged catalogue with the game's own
pieces: the glyphs of the region pages' slots, the game's own earrings and glasses, the hairs, the packs' head pieces,
then the rest by id. It takes the framed squares only (see below), 96 at most (`Icons.PRELOAD`). The game's own
earrings and glasses come first, so a player with many framed hair packs keeps them.

A picture of 256 x 256 holds 256 KB of graphics memory. The preload's squares and glyphs hold 34 MB at most. That is the
preload's share only. The pictures a page loads later come on top, 256 KB each, with no limit. A Lua reload keeps the old
set in memory until the game closes and imports its own again.

At a first launch the game's own pieces are not known at the title screen: `closet-stock.txt` is not there yet. The
closet reads them in the first world. So the first title screen preloads the glyphs and the packs' pictures only. The
log says so once. The preload stays open until it ran over a catalogue that holds the game's own pieces: at the next
title screen of the same launch, or at the title screen of the next launch. Until then the Head page loads its pictures
through the queue below. The closet never preloads in a world: an import is a slow frame while the player is in control.

A region page's row (the Head page, the Body page, the Custom list) never imports its picture itself. When the picture
is not in memory (over the limit, a short title screen, a first launch, a Lua reload in a world, a new picture) the row
shows its glyph and keeps its place. The picture waits in a queue. One pass imports one waiting picture, on a pass whose
other parts took under 2 ms, or after 30 busy passes. The next pass puts it on the drawn rows. The list is not filled
again for it. A page that opens puts its pictures in front of the queue. The pictures of a page the player left come
after them.

A glyph that is not in memory waits in the same way, before every picture. Its rows show the game's Nano Suit icon until
then. Once the waiting glyphs are in, every row reads its icon again. The game's own lists and the Hair Salon still
import a missing glyph as they fill their rows. Only a region page reads its rows again once the glyphs are in. On those
lists a glyph that waits would leave the Nano Suit icon on its rows until the whole list is filled again.

### Preview pictures

A row or tile of ours shows the first of these that loads: the outfit's whole picture from the cache below, the
outfit's own picture from its pack (`Image` in `fits.lua`, used only when it loads as a texture), the slot's glyph.

Make preview takes a picture of a row or tile of ours from the studio camera: P on the keyboard, View held on a pad
or a click on the Make preview hint. A square guide opens centred on her head (the Head page, the Hair Salon) or on
her body (the other lists). It is projected from her bones on the studio's body mesh: Bip001-Head and Bip001-Neck for a
head, Bip001-Head and Bip001-L-Foot for her body. A head is framed at least 28 cm high. The camera keys, the sticks
and the mouse still move the view under the guide. Take picture (A, Enter or a click on its hint) saves what the guide
frames. Cancel (B, Esc or a click on its hint) leaves without a picture. On a preset row the picture shows the one whole
outfit worn now. The Make preview hint then reads `Preview picture saved for <name>.` or why it failed for 2 s (the
reason in UE4SS.log). The row shows the new picture at once.

`sbo closet thumbs` makes the 256x256 pictures of every piece in game. It runs in the game world only, out of combat,
with the SBO menu closed and no cutscene. It does not start while one runs. The Make preview pictures row (Select, A or
a click) starts the same run while the game is paused on the Equipment page. Our rows are filled again when it ends.
Clear preview pictures asks with a Yes/No page, then deletes every picture:

- A capture rig stands 50 m above EVE: a `SceneCapture2D` that draws only its list with the game's final colours. The
  list holds one skeletal mesh, turned as EVE is, with every material section hidden on every LOD but the piece's.
  LOD 0 is forced and the textures are streamed in for 1 s before the outfit's first picture.
- One step a frame: an outfit's mesh, then for each picture its sections, then the capture framed on the piece's region
  (two bones of the mesh: head, torso, arms, hands, hips, legs, feet or the whole body) and its PNG written with
  `ExportRenderTarget`. When the export did not make the outfit's folder, the closet makes it and writes the picture
  again.
- The pictures go to `Mods\StellarBladeOnline\closet-thumbs\<fit>\<slot>.png`, the whole outfit (as its pack shows it)
  as `full.png`. A fit id with characters a folder name may not hold gets those characters turned into `_` and 8 hex
  digits of a hash.
- `<fit>\stamp.txt` names the fit's mesh, skin slots and pieces once all its pictures are there. A fit whose stamp
  changed (its pack's mesh, its fit map) is captured again. `redo` captures every picture again.
- UE4SS.log gets one line an outfit (`closet thumbs: AiK_CH27_14595 12/12`) and the count at the end. A mesh that does
  not load skips its outfit with one line.
- It waits while the SBO menu is open, the game is paused off the Equipment page or shows a screen, EVE is not in the
  world, in a cutscene or in combat. It ends with the rig removed when it is done, at `sbo off` and at a map change.
  The rig's path is kept in `sbo-closet-thumbs.txt`, so the next Lua load removes a rig a reload left.

The pictures show the creators' assets. They stay on the player's PC: they are never shipped and never committed
(`.gitignore` lists `mod/StellarBladeOnline/closet-thumbs/`). `tools/install.py` leaves that folder out of the install
and the release zip. The framing values are starting values, to tune in game.

### The studio camera

The studio camera works on the game's Equipment page: the Exterior grid, the game's lists, the Custom list and a
region page (the game's studio moves its zoom and yaw only on a list; pan and lights work on all of them). It moves
the game's own studio camera. On a closet page over a region page and in the Hair Salon its keys do nothing (one log
line).

- Keyboard and mouse, at any time on those lists: J and L turn 10 degrees, U and O zoom, I and K raise and lower 5 cm.
  Shift with I or K held raises, Shift with J or L held pans (20 cm/s). A right drag turns, a middle drag pans.
  Backspace resets the camera. On a closet page (outside Camera/Lighting) Backspace is Back.
- Camera/Lighting (the camera mode): L3 on a pad, C on the keyboard or a click on its hint turns it on. L3, C, B,
  Esc or a click on the Leave hint leaves it. A closet page over a region page and the Hair Salon leave it too. Its
  hints show its keys (see [Hints and clicks](#hints-and-clicks)): pad glyphs while the game reads a pad, else the
  keys. The game's hint bar is hidden while it is on: the native hold keeps every game action away then. Our hints
  take its row, two rows in all. In Camera/Lighting:
  - Pad: the right stick turns (left and right) and zooms (up zooms in). LT held with the right stick pans and raises
    (20 cm/s at full). LT and RT alone zoom nothing: LT is the pan key. Square held with LT or RT steps the light's
    intensity. Square held with the right stick moves the light around her, with LT held too. D-pad Right takes the
    next light preset in place of the Colour key. R3 resets the camera in place of the favourite.
  - Keyboard: Shift with I, J, K or L pans and raises. Shift+U and Shift+O step the intensity. The Left and Right
    arrows move the light around her. Page Up and Page Down raise and lower it. V takes the next light preset.
    Backspace resets the camera.
  - Mouse: the wheel zooms. Shift with a right drag moves the light. A click on the Light, Brightness or Reset hint
    does what its keys do (a right click on Brightness makes it darker).

  The left stick keeps walking the game's list. A native stick hold keeps the game's own right stick turn and zoom
  still.

Out of camera mode the game's own rotate and zoom on the right stick keep working: the closet's steps go from the
studio's live values. Pan and height move the studio's camera carrier (the components tagged `Spline_Root`) up to
40 cm either way from where it stood when camera mode started. A reset puts zoom and yaw back to 0 and the carrier
back there, then nudges the zoom for 0.1 s so the studio camera moves back. Leaving the page puts the carrier back.

The closet's own tiles (Presets, Head, Mix and Match, Weapons), the Presets and Weapons pages and the Mix and Match grid
hold her whole body in view. The Head page and each Mix and Match region frame their part of her. Closing a page goes
back to the whole body. The game plays a camera sequence of its own when its list frame opens or closes. While one of
these views holds, the studio's `SequenceResourceDataAsset` is the empty default of its class, so no sequence starts.
The game's asset goes back when the view is released: a tile of the game, the game's own list, the menu closed or
`sbo off`. The turning weapon of the Weapons page shows once the camera is still, after 1 s at most.

### Preview lighting

The studio's own four lights hang on EVE's hair and light only her head. A preset adds the old closet's point lights
close around her (in the studio camera's frame, so they follow its turn: a key in front, a fill at her side, rims
behind her) and dims the studio's hair lights so ours light her whole body. V, D-pad Right in Camera/Lighting or a
click on its Light hint takes the next one:

| Preset | Our lights | The studio's hair lights |
| --- | --- | --- |
| Game (the default) | None | Their own |
| Studio | A white key, a fill and a back rim | 0.3 times as bright, white |
| Warm | A warm key and fill | 0.3 times as bright, warm |
| Cool | A cool key and fill | 0.3 times as bright, cool |
| Rim | Two strong back lights and a weak key | The two rim lights as they are, the others 0.3 times |

Shift+O and Shift+U step the intensity of both up and down by 0.25, from x0.25 to x2. On a pad Square held with LT
or RT steps it in Camera/Lighting. A left or right click on the Brightness hint steps it there too. The light set in
Camera/Lighting stays on every closet page, list and row: no page changes it. The preset and the intensity are saved in
`sbo-closet-studio.txt` at each change and survive a restart. Leaving the page, another tab, a map change or `sbo off`
takes our lights off and gives the studio its own lights back. The preset goes on again at the next visit. Reset Stellar
Closet sets Game at x1 again. The values are starting values, to tune in game.

### Colours

One palette colours every worn piece, whatever pack it comes from. It has four roles:

| Role | What it colours | Parameter |
| --- | --- | --- |
| Primary | Main garments: tops, bottoms, bras, underwear, jackets, capes, hats, skin suits, full outfits | `Base Color Tint` |
| Secondary | Gloves, sleeves, shoes, legwear, belts, garters, thigh straps, harnesses, armbands, masks | `Base Color Tint` |
| Accent | Jewellery, piercings, rings, collars, glasses, hair accessories | `Base Color Tint` |
| Glow | Body glows (`Dermal`) | `EmissiveColor` |

A material slot takes the role of the closet slot its piece sits in (`Colour.SLOTS` in `colour.lua` lists all 73).
Her skin, tattoos, makeup, hair, face, eyes, nails and the weapon have no role. Each role is Off (the pack's own
colours) or On with its own colour: linear R, G and B, each 0 to 1.

The Global colours section on top of the Colour and options page has one row for each role. The row shows On or Off.
Left, right, Select or a click on the row turns it on or off. While a role is on, three slider rows follow it: Red,
Green and Blue, in 0-255 (the settings menu's own slider, `WB_Setting_Slider_Slot`). Left and right step a slider. A
click on its bar sets it there. A role turned on for the first time starts at 226 226 226 (the White swatch), which
keeps the look. A role turned off keeps its colour for the next time it is on. A colour change shows on the studio
and on EVE at once. It is saved at once in `sbo-closet-colour.txt`, apart from the look. The palette survives a restart.
The file holds one word for each role with a colour (`primary=on:0.515,0.007,0.021`). A word of the earlier swatch file
(`primary=crimson`) reads as that swatch's colour, on. `sbo closet colour <role> <swatch>` still takes the 14 swatch
names: White, Black, Charcoal, Silver, Gold, Crimson, Wine, Rose, Violet, Navy, Azure, Teal, Emerald and Sand.

On each shown material slot of a worn piece that a set role reaches, the closet makes a dynamic material instance
(it reuses one the game put there) and sets the role's parameter. `Base Color Tint` multiplies the piece's base
colour texture: the truest colour comes on a piece whose texture is white. A glow keeps its brightness and takes the
role's hue. A piece whose glow is off keeps it off. The glow of a piece in another role's slot (a jacket's, a
watch's) keeps the pack's colour. A piece whose material has no such parameter keeps its look. A slot with a colour
control of its pack outfit belongs to the outfit's options (see [Outfit options](#outfit-options)): the palette never
paints it.
The palette goes on again after every wear and mix again, in the same frame. A role set back to Off
gives each slot its own material back. Nothing changes while Tachy Mode pauses the mix. `sbo off` and
`sbo closet off` give EVE her own materials back. Reset Stellar Closet sets every role back to Off.

### Outfit options

The Colour key (D-pad Right on a pad, the Right arrow on the keyboard) on an outfit's row of the Nano Suit list, or
the Colour and options row, opens the outfit's Colour and options page: Global colours, then the outfit's options. The
studio shows the outfit while it is edited, worn or not. The option values apply to the outfit wherever it is worn.
An outfit with one variant and no toggle, colour, finish, number or shape key in its pack has Global colours only.

The page lists the outfit's name as a header row, then Variant when the pack has two variants or more, then a row
per section, each followed by its pieces. A piece is a material toggle of the pack. Its section is the slot of the
hand fit's piece on its material slot when there is one, else the slot its piece hint guesses from its name, else a
word of `Model.SECTION_WORDS` in its name, else Other. Sections follow the slot order, Other last. A follower
(`ControlledBy`) has no row: it takes its leader's value. A second toggle on one material slot has no row either.
The outfit's name and each section are header rows on the page.

- Variant shows the variant's name (`OutfitNames`), else its number of the count. Left and right step through the
  variants. A variant whose mesh does not load is skipped and logged once. The variant's mesh goes on with its
  `Materials` (an empty path keeps the mesh's own), then its `Parameters` (scalar, colour and texture values on the
  slot's dynamic material instance) and its `HiddenMats`. An asset that does not load is left out and logged once.
  `PonyPhysics` is not applied yet.
- A section row shows how many of its pieces show (`2/3`). Left, right, Select or a click turns every piece of the
  section off when all show, else on.
- A piece row shows On or Off. Left and right turn it. On a piece without controls, Select or a click turns it too.
- On a piece with controls (a colour, finish or number of the pack on its material slot or a follower's slot),
  Select or a click opens its controls as rows right below it. Select again closes them. Each row says its kind (Finish, Colour or Number), then the pack's `DisplayName` when
  that differs from the piece's name ("Colour: Bolero colour", or "Colour" alone under a piece named as the control).
  The rows are:
  - Finish (`TextureOptions`): the option's name (`OptionNames`). Left and right step through the options whose
    texture loads. A texture that does not load is left out and logged once.
  - Colour (`VectorControls`): Pack colour, a swatch's name or `R G B` in 0-255. Left and right step through Pack
    colour, the 14 swatches of `colour.lua` (with the pack's alpha) and Custom. Custom adds a row per channel its `Sliders` show (R, G and B when left out), in 0-255. Left and right
    step a channel by 1/20 of its `Min`..`Max` range (0..1 when left out).
  - Number (`ScalarControls`): the value with the decimals of its step. Left and right step it by the pack's `Step`,
    else 1/20 of its range (0..1 when left out), within `Min` and `Max`.
- The controls on a material slot that no piece has close the Other section, always shown.
- The Shape section lists the outfit's shape keys (`ShapeKeys`), each in its range and step as a number is.
- The last row, Reset this outfit, gives every value of the outfit its pack value back with Select or a click.

A pack value outside its range (an HDR glow above its `Max`) stays as it is until it is moved: a step puts it in the
range. A follower (`ControlledBy`) of a colour, finish, number or shape key has no row and takes its leader's value.
A colour channel, a number and a shape key show on the settings menu's slider row (`WB_Setting_Slider_Slot`), whose bar
shows the value's place in its range. A click on the bar sets the value at that place.

Back (B, Esc, a right click) closes the page. The game's list comes back as it was.

On a worn pack outfit the options layer writes every colour, number, finish and shape key it has, the pack value or
the kept one, so no value another mod set stays on screen. Colours, numbers and finishes go on the material slot's
dynamic instance (`SetVectorParameterValue`, `SetScalarParameterValue`, `SetTextureParameterValue`), after the
variant's `Parameters`. Shape keys go on the outfit's mesh with `SetMorphTarget` (`ShapeKeyName`, else `DisplayName`;
0 takes the curve off). They go on again in the same frame after each wear, map load, cutscene, rest and revive.
They are read back once a second, as the body shape is, so they come back after gun mode rebuilds her body. Only a
key that reads 0 for a value away from 0 counts as gone.
They also go on again after each change. A slot with a pack colour control belongs to the options layer: the Global
colours palette never paints it. `sbo off` takes the shape keys off.

Each change is saved at once in `sbo-closet-options.txt` per outfit and variant, apart from the look: only values
that differ from the pack's are kept. On a worn outfit a toggle change
shows on her at the next frame on the meshes she wears; a variant change puts the look on again. The toggles go into
every plan of the dress, so a wear, a map load, a cutscene or the watchdog's mix again keeps them. A kept value for an
outfit, variant or material slot that is no longer installed is ignored and logged once after each pack scan.

### Presets and favourites

The Presets button, first on the Exterior page, opens the Presets page in the game's suit-list style: Save current
look, then one row per preset. The row under the cursor shows its look on the studio.

- Save current look (pad A, Enter, Space or a left click) keeps the closet's whole look as preset n, the first free
  number, then opens the name page. With no name it shows as "Preset n". `sbo closet preset rename <n> <name>`
  names a preset too.
- A preset row shows its look on the studio. A, Enter, Space or a left click opens its page: Load, Overwrite with
  current look, Rename and Delete. B, Esc or a right click goes back. A preset with a piece whose pack is gone shows
  "Missing pieces": Load wears the rest. A preset with none of its pieces left does not wear.

A preset holds every closet choice (whole outfit, region pieces, head pieces, pack earrings), each worn piece's
variant and option values, the four global colours and every Body Shape value. Load sets each of them, then wears
the choices. A failed wear puts every layer back.

A preset is a snapshot of how EVE looks. It holds SB's own suit, hair, earring and face accessory too, in each slot
with no closet choice, as the closet's stock piece of the same row. Load shows them through the closet: SB's save is
never written.
- An earring or face accessory slot SB leaves empty stays empty at Load: the closet hides what SB has equipped there
  then. Another closet choice in that slot, sbo closet off and sbo off show SB's piece again.
- An SB row the closet has no stock piece for yet is kept as its row. Load wears it once the closet knows it. Until
  then SB's own stays in that slot. The log says so.
- SB's ponytail is kept as shown: long, short or none, unless the preset has a ponytail of the closet's.
- An empty suit or hair slot is kept as its row only. No closet piece shows nothing there, so Load leaves SB's own.
- On an outfit's row R3 (pad), G (keyboard) or a click on the Favorite hint marks the outfit as a favourite or takes
  the mark off.
- On the Exterior grid View (pad), N (keyboard) or a click on the Save preset hint saves the look as a new preset. Its
  hint then reads `<preset> saved` for 2 s.

Presets and favourites are kept in `sbo-closet-presets.txt`.

### Body shape

A pack's meshes can carry morph targets: the FitBase family, Muse and UPS, Minervha and Ayane's body and outfit
pairs declare them. The closet reads the morph target names of each worn mesh once per mesh path. The Shape page
(the Colour key or the Shape row on the Body region page) lists one slider per name that EVE's body mesh has or that
two worn meshes share. The slider shows its value from 0 to 100% in steps of 10. Left and right change it by 10. The
Body page has no Shape row while there is no such name. Neither fit map of today (Ocean Maid, Kunoichi Shadow) has morph targets: their looks show no shape row.
A mesh without morph targets cannot be refitted at run time.

A name EVE's body has goes on her body with `SetMorphTarget`. Every added piece whose mesh has the same name follows
it: the engine adds the body's morphs to each follower by name. A name her body lacks goes on each added piece that
has it. A value of 0 takes the name off. The shape goes on again in the same frame after every wear
and mix again. It also goes on again when a value changes. Once a second the closet reads its names back with
`GetMorphTarget`. Gun mode rebuilds her body by putting another body mesh on and hers back in one frame, which empties
the morph curves. A name that reads 0 is gone and puts the whole shape on again. So does a name that reads the value
of the pack's shape key on that piece: after the rebuild the options layer writes it back first. A name that reads
any other value is left alone: another mod wrote it last. A name that reads 0 three times in a row is written by
another writer (LilyOutfit's AnimBP writes BraidRun each frame): it is no row until the next Lua load. Face curves
(names that start with jaw, mouth, eye, brow, nose, tongue or lip) are never rows. A look that drops a name takes it
off. Her own look (`sbo closet off`, the None tile on the last piece) and `sbo off` take the closet's names off her
body. A morph set by another mod stays. Nothing changes while Tachy Mode pauses the mix.

A shape change shows on the studio and on EVE at once. It is saved at once in `sbo-closet-shape.txt`, apart from the
look. The shape survives a restart. Reset Stellar Closet sets every value back to 0.

### Head pieces

Hairs and ponytails go in the game's Hair Salon as tiles of ours (see [The Hair Salon](#the-hair-salon)): the pack
hairs and ponytails, then the game's own hairs the player does not own. The Head region page lists the other head
slots (face, eyes, glasses, headwear, mask) with None first: None leaves the game's own piece on her head. A head
pick never takes the worn suit off. A whole outfit keeps the worn head pieces. Head pieces are display only: her
equipment and the saves are never read or written. The closet swaps every piece itself.

- Stock pieces come from the game's own tables (`ItemTable`, `EquipmentTable`, `EquipmentMaterialTable`), read live
  at the first pack scan. Every hair row of the Hair category whose equipment row and mesh exist is listed: a row
  left out is logged once with why. Their ids are `SB.<ItemTable row>` (`SB.Hair_003`). The ponytails are
  `SB.Ponytail_Long`, `SB.Ponytail_Short` and `SB.Ponytail_None` (the No ponytail tile, never locked: it has nothing
  to load). A pack item whose id starts with `SB.` is refused, with a log line each scan.
- Two hairs the game ships without a table row are added by hand, their paths read in the game's asset data: Nyaaa
  (`SB.Hair_024`, `EVE_HR_14`) and Mecha Rabbit (`SB.Hair_025`, `EVE_HR_15`). Each has one variant (the mesh's own
  materials), no colour controls and no rotation. The stock ponytail rule below applies to them.
- A failed read is logged once. It leaves the stock rows out and keeps the two cut hairs. The read is made again at
  the next map load.

The ponytail rule: one ponytail shows at a time. A stock hair brings its own: `SB.Ponytail_Short` when the game's
ponytail is the short mesh (the game's ponytail length option), else `SB.Ponytail_Long`. A stock hair whose row hides
the ponytail hides it. A picked ponytail wins over the hair's own. A pack hair hides the game's ponytail: the detail of
a pack ponytail says that pack hairs usually carry their own. No ponytail hides it. The ponytail's cloth collision is
the hair's or ponytail's `PonyPhysics`, else the one the game names from her body mesh.

Colour: a stock hair's variants are its salon colours (the variations of its material group). Its options (set with
`sbo closet option`: the Equipment page has no options page for a hair yet) are the Variant and, for each material whose
parent chain reaches `MA_CH_Hair`, Root colour and Tip colour (Dye colour too where the instance sets one) with R, G and
B sliders. Other masters (the Nikke hair, a hairpin) get no colour row. A stock ponytail worn with a stock hair that has
colour controls follows the hair's variant and colours. Under a stock hair with no colour controls (the two cut hairs
among them) or a pack hair the ponytail keeps its own variant and values.
A pack hair or ponytail has the options of its pack as a pack outfit does. The colour palette never paints a hair.

A hair's Colour and options page has a Parts section: the pack's own toggles, else one toggle per material slot of
its mesh, named `Part N (<slot name>)` (`Part N` for a slot with no name). A part turned off is hidden by its material
slot on EVE and on the studio, on a closet hair and on the game's own hair (through the stock hair fit that wears its
mesh, once a second). The hair's colour controls stay rows of Other. Taking the hair off and `sbo off` show every
part again.

On EVE the Hair piece goes on her own `SBHair` component: its mesh, its AnimBP class, its physics asset (a cut hair's
own, else the mesh's own, else the one the game names after the mesh, as the game does), its variant's materials and a
stock row's rotation. The ponytail goes on `SBPonytail`. `SBPonytailShort` is hidden while the closet holds the
ponytail. The game's own pieces on these three components are read before the first change.
A wear finds the assets of the pieces it puts on only: a piece that stays on (the ponytail when the glasses change)
finds none. The Equipment page's preview asks a piece's assets async before it wears it. For a ponytail fit and a
stock hair that brings its ponytail that includes the collision the game names from the studio body's mesh. A
physics asset named after a mesh with none of its own waits up to 1 s. A switch (off) ends that wait once the mesh
this preview asked is in and the named asset has no package in memory. It stays off because the game's loader does
not prove such an asset missing at that moment. The named asset is then found once it is in, never loaded on the game
thread. An asset
step of 10 ms or more (a load on the game thread) is logged with its path, once more when it is slow again.

Once a second, unless the game is paused or shows one of its screens, the head part checks its pieces. A component
the game changed for 2 s (the Hair Salon, photo mode, a map load with a new EVE) gets the game's new look as the one to
give back and gets the closet's piece again. When something outside undoes every re-wear 5 times within 15 s, the
closet leaves her hair until the next wear, with one log line. `sbo closet off` and `sbo off` give the game's own
pieces back.

`sbo-closet.txt` has a sixth field for the head: EVE's path, then one entry per component,
`|<name>;<mark>;<mesh>;<anim>;<physics>;<slot>=<material>,...;<visible 1|0>;<cloth>;<pitch>,<yaw>,<roll>`. It holds
the game's own pieces with a mark: `+` when the closet wears a piece there, `-` when it hides it, nothing when it
leaves it. The dress writes the line before each wear and again after a head wear that went on, so the marks are the
worn ones. At the next Lua load, once the catalogue is read, only a marked component is looked at. A `+` one still
showing a head piece's mesh or material, or a `-` one still hidden, gets the game's own pieces back. A salon change
the closet never wore over stays. When the kept look is worn again, a head piece whose pack is gone or whose mesh does
not load is left out and logged: the suit and the rest of the look are worn and kept. A look of gone head pieces only
leaves the file for a later Lua load. When the head part refuses five tries in a row, the look is worn without its
head pieces.

Presets keep the worn head pieces with their variants and values. A preset head piece whose pack is gone is left
out and logged: the preset still wears. A preset from an older file with no head piece leaves the worn ones on.
`sbo closet thumbs` makes no picture of a head piece. A head piece has no body shape.

## Online looks

Online shows only SBO's curated pieces besides SB's stock suits and head pieces. A curated piece is listed (rows,
tiles, region pages) only while its mesh loads, so the curated rows show once the curated pak is installed. A list
never loads a curated mesh: it reads the closet's cached answer. In a world the closet asks the curated meshes not
known yet async, then checks each with no load on the game thread (`closet/ui/model.lua`'s warm, after the key
icons). Until then those pieces are not listed. When the warm finds one, the counts and an open page's rows are read
again (`m.rev`).

The closet's Online check (`online` in `closet/wiring.lua`) opens no file. It follows `M.online()`'s rule over the slot
line the 250 ms pass read last (`core/link.lua`'s `saves()`), the title's Online flow and the realm. The slot line
moves between closet passes only, so each part of a pass has the same answer. A flip reaches the closet within one
250 ms pass. A pass that could not read `sbo-status.txt` keeps the last answer. After a Lua load the kept look is worn
again only once that line was read, so an Online reload never puts the offline look back by mistake. A status text with
no slot line (`missing=<export>` or `stopped=fault <code>`: the native part is off) counts as offline when this Lua load
has read no slot line yet. After one was read, its answer stays. With no slot line 5 s after a world came the log says
once `sbo-status.txt has no slot line: the closet takes the game as offline`, or `sbo-status.txt not read yet 5 s after
the world came: the kept look waits`.

Each Online character keeps its own closet look. The SBO server keeps it too (`PUT /v1/me/look`). A look there is a body
and its pieces by slot:
`{"body":"SBO_Eve","pieces":{"Chest":"CI_Tee"}}`. The body is one of these:

- a curated entry with `Base` (`SBO_Eve`);
- a stock suit, `SB.<ItemTable row>` (`suits.lua`). A colour variant past the first is `SB.<the variant's row>`
  (`SB.BS_05_Var2_E`). The variant is held in the look line and in memory, never in `sbo-closet-options.txt`. Before
  an Online look wears the suit, the options layer holds that variant (`hold_variant`) for this Lua load only. Off
  Online each pass gives every held suit back its variant from `sbo-closet-options.txt`. A switch to another Online
  character does the same before her look or her own look goes on. A failed preset wear puts a held variant back as
  held. A reload or a crash finds
  only that file, so the offline variant is the one from before the session. The select-screen studio wears the
  variant on its own EVE alone: no variant is chosen for EVE herself. A variant the player picks while Online
  (the Colour and options page, `sbo closet option`, a reset) is kept in the file as offline;
- left out when the closet wears no suit or body: SB's own suit stays and only the head pieces go on.

Each piece is a curated parts entry of one piece under its `Slot`, or a stock head piece (`head/stock.lua`) under
the closet's own slot word: `Hair`, `Ponytail`, `EarringL` or `Glasses`. The fixed stock ids are `SB.Ponytail_Long`,
`SB.Ponytail_Short`, `SB.Ponytail_None`, `SB.EarringL_None` and `SB.Glasses_None`. A look with no body has at least one
piece. The body's underwear (its `Defaults`) is never in a look: the closet puts it on while no piece takes its slot.
The look keeps a stock suit's colour variant only. A stock hair's colour is not in the look.

While Online, `sbo-closet-online.txt` holds one line per character: its id, a tab, then the look in the words of
`sbo closet wear`. The id is the server's character id, the one `GET /v1/me/characters` gives each slot. The
select-screen branch's Play hands it over once the server has selected the slot. It is not the model id of
online.mmo's `chr=` line, since two slots may wear the same model. A line with a bad id or bad words is skipped. The log says so once. When the Online
character changes, the closet puts that character's look on once a world shows and the catalogue is in. While SBO's
own state holds her body (the bike, Doro, the rifle, an emote, a `sbo wear` suit) it tries again each pass. A
character with no line gets her own look back. A kept look with an `SB.` id waits until the stock items are read. Each
later change of the worn look is kept under the character, a variant picked on the Colour and options page too. No closet look clears the line. Any other look that is no
Online look (a CNS piece, a hand fit) leaves the line as it was. Off Online the file is not touched: `sbo-closet.txt` stays the closet's store. Going
Online never replaces the offline look line or a suit's offline variant: see
[The offline look while Online](#the-offline-look-while-online) and the stock suit above.

Four exports serve the Online screens (the select-screen branch):

| Export | What it does |
| --- | --- |
| `M.closet_online_look()` | The worn Online look: curated, stock or both. Else nil and a word: `none` when the closet wears nothing (the line goes: the sender PUTs null only then), `other` for anything else (off Online, a CNS piece, a hand fit, a piece under another slot, an empty catalogue, stock items not read yet: the line stays). It also answers `other` while a wear is due: after a switch until the kept look is on (or her own look is back), after a same-id keep until it goes on. A switch the next pass has not seen yet counts too. The look she wears then is not this character's yet |
| `M.closet_wear_look(id, look)` | Keeps `look` under the character `id` (nil clears it) and answers true. When `id` is the current Online character the look goes on at the next pass, as at a switch: once a world shows and the catalogue is in, tried again each pass while SBO's own state holds her body. While the stock items are not read a look with an `SB.` id is kept after the shape checks alone: its wear waits for the stock and checks the rest then (a look that fails them gives her own look back, logged). Off Online it answers false and `offline` |
| `M.closet_studio_look(look)` | Dresses the menu studio's EVE (`BP_Studio_GameMenu_C`) in `look`, stock pieces too. A look with no body keeps her own suit and puts the head pieces on. nil gives her SB's look back. It answers as the studio does: false and `no studio` when none stands |
| `M.closet_online_character(id)` | Makes `id` the played Online character (the select-screen branch's Play). True, or false and `bad_request` for a bad id |

`M.closet_wear_look` and `M.closet_studio_look` refuse a look with `false` and the server's word: `bad_request` (not
a table of pieces, a key besides body and pieces, no body and no piece, or a character, body, slot or piece id off the
rule `^[0-9A-Za-z_.-]{1,128}$`, an `SB.` id off `^SB\.[0-9A-Za-z_.-]{1,125}$`), `unknown_body`, `unknown_piece`
(also an `SB.` id the closet has no stock item for), `wrong_slot` (a piece under another slot than its `Slot`, an `SB.` piece under a slot word besides the four head ones),
`not_on_body` (the piece's `OnlyOn` does not list the body, a stock suit or no body included) or `overlap` (a slot two
pieces take through `Occupies`). The closet's own word `stock_unread` refuses a look with an `SB.` id while the stock
items are not read: no live read in a world has ended well yet. `closet-stock.txt` merged with the packs counts as read
until a live read fails. `M.closet_wear_look` keeps such a look all the same (above).
`M.closet_studio_look` also refuses a stock suit variant whose mesh does not load with `false` and
`closet: <suit> variant <n>: its mesh does not load`.
With the closet module off each of the four answers nothing.

### The offline look while Online

Three files hold looks:

| File | Look |
| --- | --- |
| `sbo-closet.txt` | The look worn now, Online or offline. The next Lua load or game start wears it again. Its fields also give her own look back |
| `sbo-closet-online.txt` | Each Online character's look (above) |
| `sbo-closet-offline.txt` | EVE's offline look while she is Online: the line `sbo-closet.txt` held before |

The closet's first write of `sbo-closet.txt` while Online (a wear, an off, the restore's own) first copies its line
into `sbo-closet-offline.txt`. With no offline look the copy is an empty line. An `sbo-closet-offline.txt` already
there is never replaced: it is the first offline look, even after a Lua reload or a crash while Online. The log says
`offline look set aside in sbo-closet-offline.txt` once.

Offline again, the line goes back into `sbo-closet.txt`, `sbo-closet-offline.txt` is removed and the log says
`offline look back from sbo-closet-offline.txt`. This happens at one of two times:

- At the restore's read of a Lua load or game start that is offline. The restore then wears the line as usual.
- After Online in the same Lua load, once a world shows and the catalogue is in. Then the closet wears the line again.
  With no offline look she gets her own look back. While SBO's own state holds her body it tries again each pass. A
  look that does not go on gives her own look back. The line stays in `sbo-closet.txt` for the next restore.

The put-back also removes the restore's crash guard (`sbo-closet-restoring.txt`) when it names another look than the
line put back. That guard is an Online restore's, left by a crash within 20 s. So the next restore never drops the
offline look for the Online look's crash. A guard that names the offline look itself stays.

A file that cannot be read (any error but a missing file) is never written over. While Online the write is refused.
Offline the line is not put back and that restore wears no look. The log says so once. The same holds when Online
ends in that Lua load: the put-back at the tick waits for the file. Each later offline write of
`sbo-closet.txt` in that Lua load is then refused while `sbo-closet-offline.txt` cannot be read: its older line would
come back over the newer look at the next load. The log says why once. Once it reads, the write puts the older line
back first. The newer look then goes over it and stays.

A `sbo-closet-offline.txt` still there after the put-back removed it (the removal failed) is said once in the log:
`sbo-closet-offline.txt not removed`. Each offline write tries to remove it again and is refused while it stays. So it
never brings its older line back over a look worn offline since then. A player who never goes Online never gets
`sbo-closet-offline.txt`.

## Coop sessions

The ghost's capture (`online/partner/capture.lua`) reads every skeletal mesh component on EVE. Pieces on EVE show on
the friend's ghost up to the native part's limit of 32 parts (`kMaxParts`, `native/src/game/core.h`). A mod mesh shows
on the ghost only when `link.mod_assets()` lists it: the assets the installed CNS packs declare (`sbo-cns.txt`, from
the native scan in `native/src/link/pak_list.h`) and those of a mod both players have.

## The parts probe

`sbo closet probe <n>` tests Stellar Blade's own widget parts (1-5) and the reads
for its camera and fit maps (6). Run one test at a time in the game world, out of combat, with the Steam link (the
kit needs it). Each check writes `probe: PASS <n> <check>` or `probe: FAIL <n> <check>: <why>` to UE4SS.log. The first FAIL ends the test. Each test
ends with `probe: END <n> <passed>/<total>`. `NOTE` lines say what to do or what was seen.

| Test | What it shows | What to do |
| --- | --- | --- |
| 1 | The hair salon's grid filled with 8 data objects: the tiles, a selection, a GC | Click tiles for 10 s at the end |
| 2 | One grid slot alone: icon, name, focus glow, equipped and locked marks | Nothing |
| 3 | 9 pause-menu tab buttons: labels, the focus walked along them | Move the mouse over the tabs for 10 s at the end |
| 4 | The NanoSuit detail panel in its three craft states | Nothing |
| 5 | Focus and input with the parts on screen, then a map change | Press Esc when asked, then fast travel |
| 6 | Reads for the camera and fit work: EVE's bones, the camera's FOV, mesh slot names, LODs, skin parameters | Nothing |
| 7 | The live read of the stock hair tables for the head pieces | Nothing |

A test ends by itself after 30 s (test 5: 90 s, test 6: 300 s). `sbo closet probe off` ends it at once. While a test
holds the input (the mouse windows of tests 1, 3 and 5), `sbo ui reset` gives it back and ends the test. In test 5 the
game gets its keys back before the fast travel. Tests 1-5 touch only their own widgets. Test 6 reads EVE and loads
meshes. Test 7 reads the tables and loads the hair materials. No test writes to EVE, the closet's look or a save.

Test 6 logs one line per check:

- `PASS 6 bones: <n> bones; head=<i> neck=<i> spine=<i> upperarm_l=<i> ...`: the index of the first bone whose name
  holds each part (`-` when none). `NOTE 6 bones <first>-<last>:` lines list every bone name, 40 to a line.
- `PASS 6 fov:` the local player's `AspectRatioAxisConstraint`, the camera's `GetFOVAngle()` and the kit's UI
  viewport.
- `NOTE 6 slots: <path> <index>=<slot name> ...` for each of the four body-only meshes and the game suits' meshes
  (`Probe.MESHES`, one load a frame), then `PASS 6 slots: <n> meshes, <k> not found`.
- `PASS 6 lods:` for each fit-mapped outfit (Ocean Maid, Kunoichi Shadow), its LOD count and the size of each
  LOD1+ `LODMaterialMap`.
- `PASS 6 skin: <fit> <slot> <material> tex=<names> vec=<names>; ...` for each skin slot of the fit on EVE's body,
  or `no closet fit on the body (<mesh>)`.

A read that raises logs `SKIP 6 <check>: not verified: <why>` and the test goes on. A SKIP does not count as passed.

Test 7 runs the stock read (`head/stock.lua`'s `Stock.build`) once and logs
`probe: PASS 7 stock: <n> hairs, <m> ponytails`, or `probe: FAIL 7 stock: <why>` when the read fails. The two cut
hairs are always there, so 2 hairs or fewer fail too (`no stock hair row read`). It passed in game on 27 Nov 2026 with
25 hairs and 3 ponytails.

## Tests

The Lua tests are in `tests/lua/closet/`. All but `off_test.lua` and `closet_test.lua` run their named checks through
`run.lua`, with the assertions of `helpers.lua`.

- `off_test.lua` checks that a failure of this module at load turns this module off alone.
- `closet_test.lua` checks `sbo closet`: its status line, the use line and `sbo closet thumbs`.
- `wiring_test.lua` runs `wiring.lua` over stub parts: `sbo off` stops each part under a guard of its own. The dress
  refuses while SBO's own state holds EVE's body, read through its modules' exports. It checks the Equipment page's
  gates, the pack catalogue read at the page's first show, the list and salon pace, the Closet row and that no
  `closet_menu` or `closet_tab` export is left.
- `native_test.lua` runs `native.lua` over a fake DLL: the pad, key, arrow and click reads, the holds, the open on
  Equipment and the read of SB's equipped items. Each export gets the count of arguments the native part expects. An
  older DLL without an export gives nil and one log line.
- `slots_test.lua` checks the slot list: unique ids, the apply order by layer, each slot's kind and menu, the
  ghost-part rule, the adult menu, the menu lists, the left and right pairs and each slot's glyph PNG.
- `fits_test.lua` checks the fit maps: each names every material slot of its mesh once, in known slots and regions;
  the lookups.
- `json_test.lua` runs the JSON decoder: values, escapes, errors by line, a BOM, comments and trailing commas; no
  raise on bad text.
- `cns_import_test.lua` runs the CNS-format import on samples written from the format's docs: the slot of each
  `FitMeshType`, the variants, `UserConfigs`, the piece hints, bad entries, `CnsImport.should_read` and the merge of
  packs by `UniqueFitID`.
- `packs_test.lua` runs the pack catalogue: the DLL's `sbo-cns-packs.txt`, the read of each pack, the stamp cache,
  the log said once and the catalogue by `UniqueFitID`; a sidecar beside its pack, one Vortex left in the folder of
  an older load order prefix (three capitals and a dash only; the newest of several), and the closet's own.
- `dress_test.lua` runs `sbo closet wear` over fake UE4SS objects: the plan, the mix on EVE, her own look kept and
  given back, the watchdog, the body rule, the copy of the ghost's resolve and skeleton guard; the refusals; a
  CNSRepacked body's materials and textures said once.
- `colour_test.lua` runs the colour layer on a fake dress and fake components: every slot's role, the swatches, a
  role on and off with its channels, instances only where a set role reaches, the parameter names, the palette put on
  again after a wear, Off giving the materials back, the palette file and `sbo closet colour`.
- `shape_test.lua` runs the shape layer on a fake dress and fake components and meshes: the morph
  names read once per mesh path, the rows the rule allows, the steps from 0 to 100, the values on the body and on the
  pieces for the names the body lacks, the shape put on again after a wear, her own look, the shape file, `sbo off`
  and `sbo closet shape`.
- `options_test.lua` runs the options layer on a fake dress: followers, values per outfit and variant
  kept only when they differ from the pack, gone values said once, the tick, reset and off, an Online look's held
  variant that never reaches the file (through a switch and back offline). On fake components it
  checks the colours (swatches and Custom channels), a value above its range, the steps, the finishes and a missing
  texture, the numbers, the shape keys and the values written again after a new look. With the shape layer on the
  same component and the same name it checks that nothing is written again after the first paint. It runs
  `sbo closet option` too.
- `presets_test.lua` runs the presets over the real options layer and a fake dress: a save and a
  wear of the outfit, its variant and its values, the numbers after a delete, a rename, a preset of a gone outfit,
  the favourites, the file read back and `sbo closet preset` and `sbo closet favourite`.
- `thumbs_test.lua` runs `sbo closet thumbs` on a fake game: the queue, one capture a frame, the
  sections, the rig's settings and its removal on each end path, the refusals, the SBO menu's wait and the framing.
- `model_test.lua` checks the closet's data model: the regions, the rows, the tiles and the choice edits.
- `equip/` holds the Equipment page's tests, over the fake widgets of `equip/fakes.lua`: `rows_test.lua` (our rows
  and the filter), `list_test.lua` (our rows in the game's lists, added once after a rebuild, a freed list never read),
  `salon_test.lua` (our Hair Salon tiles), `studio_test.lua` (the studio EVE's look), `buttons_test.lua` (the Exterior
  icons), `region_list_test.lua` (a region's page), `icons_test.lua` (the imported icons), `page_test.lua` (hover,
  select, wear, the favourite and Colour keys, the page stack, the native hold, camera mode and preview pictures, each
  on the pad and on the keyboard and mouse), `page_model_test.lua` (the Colour and options page, the preset, name,
  Yes/No and Shape pages) and `camera_test.lua` (the studio camera and lights).
- The HUD entry's test moved with the entry to `tests/lua/ui/kit/menu_hud_test.lua`: the SBO menu owns the entry now.
- `probe_test.lua` runs `sbo closet probe` over a fake kit and fake widgets: the runner, its console words and the
  tests of the game's parts.
- `pin_test.lua` runs the hairpin band (`pin.lua`) over fake UE4SS objects: a worn body with no `SC_HairACC` socket
  takes the pin on the socket's bone, a body with the socket leaves it, the give-back, a socket that does not read and
  a pin left on the bone by a reload.
- `suits_test.lua` runs the game's own suits (`suits.lua`): each NanoSuit row as a Full outfit fit under Original, the
  colour versions as variants of their base, a variant's mesh, rows on one alias and a step that raises.
- `head/stock_test.lua` runs the stock read on fake tables and materials: the rows, a missing or raising table, a
  material row with no index, the cut hairs, the build with a failed read, the colour controls on hair materials only,
  a colour from a parent, the stock ponytails, a hair that hides the ponytail and rows left out.
- `head/wear_test.lua` runs the head part on a fake EVE: a stock hair and its ponytail in its colour, a pack hair's
  AnimBP, cloth collision and hidden ponytails, No ponytail, off, field 6 and the restore (after two wears, a salon hair
  with nothing worn), the watchdog's re-wear after 2 s, the fight limit, a new EVE, `parts`, `rewear`, a refusal,
  the hair physics rule; the made Glasses, Headwear and Mask pieces: worn, one per slot, taken off, swept at the
  next load, made again on a new EVE.
- `head/made_test.lua` runs `head/made.lua` on a fake EVE: the head socket and its rotation, the master pose for a
  piece on the body's skeleton, a component that is not made, the destroy and the sweep.

`tests/tools/closet_icons_test.py` checks each glyph PNG against its SVG: its size, RGBA and the SVG's style. The
native tests `tests/native/closet/keys_test.cpp` and `tests/native/closet/packs_test.cpp` check the closet's reads as
the DLL hands them to Lua (`closet/keys.h`) and the CNS pack list (`closet/packs.h`). `equip_hold_test.cpp` checks the
native hold on the game's Equipment and Hair Salon input (`closet/equip_hold.h`). `pause_open_test.cpp` checks the
pause menu's open on its Equipment page for the Closet row (`closet/pause_open.h`).
