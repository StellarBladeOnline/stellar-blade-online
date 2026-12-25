// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The native pose path's Windows side. sbo_tick runs on the game thread, called once per frame by the Lua loop; the
// worker thread (glue/steam.cpp) calls worker_poll and worker_stream. They share only atomics and a mutex the game
// thread never waits on (try_lock: a busy lock skips the hand-over until the next frame; only swaps happen under it,
// never allocations). Every engine access runs under SEH; the first fault latches the feature off for the run and is
// logged with its code, the DLL offset, the address and the part.
//
// The ghost (Phase 3b), one path whatever its source. Lua publishes EVE's capture (sbo-components.txt); the worker
// sends it as the wire table (game/table.h), and while the loopback runs, a recording is made or a friend is linked the
// game thread reads EVE every send interval (send_rate, within the byte budget) and encodes her pose as a keyframe or a
// delta against the last keyframe (game/codec.h, protocol 9) for the worker to send. All that is sent goes through
// wire_send: into the loopback's delay line (game/stream.h), into the recording (online/partner/record.h) and to the
// linked friend over Steam (Phase 4, glue/steam.cpp). All that is received comes back through wire_receive, from the
// delay line, a replayed recording or the friend: a table is checked and handed to Lua as sbo-remote.txt, Lua builds
// the ghost from it and names what it built in sbo-display.txt (in a match lobby each other member has a ghost slot of
// her own, slot k from 1 with sbo-remote-<k>.txt and sbo-display-<k>.txt); a pose (a keyframe, or a delta rebuilt
// on the held keyframe) is decoded with that table into the playback, whose pose for each frame the game thread
// writes into the ghost's leaders, and the main mesh's world transform into its mailbox for Lua to place it. With
// effect lines in her capture (protocol 6), her effects travel in the pose's six slots too, and the drawn slots go
// into the ghost's effect boxes; they have their own SEH latch, so a fault there turns effects off for the run and the
// ghost goes on.
//
// The Night Operation probe (Phase 6) is the worker's alone: on the nightop request it reads the rule manager and its
// neighbours through ReadProcessMemory (online/modes/nightop/probe.h) into nightop-probe.txt, never touching a game
// pointer itself.
//
// The shared fight (Phase 11, fight/enemies/engine.h) runs inside SB: a static job of ours that SB's logic thread runs
// once a turn, armed by sbo_tick on the game thread. Both run under the fight's own SEH latch, so after its first
// fault the ghost and the link go on. The job reaches the worker only through Mail (try_lock on the logic thread: it
// never waits, allocates or writes a file); the worker turns its lines into channel 2's text and its events into the
// log.
//
// The synced photo mode's pause (online/photo/photo_freeze.h) is the game thread's too: while the friend's photo mode
// asks for it (the link's photo line) or sbo freeze runs, sbo_tick holds a pause tag of ours in SB's set through SB's
// own pause-tag function, under its own SEH latch, and releases it on every way out, sbo off included.
//
// A pack ponytail in a photo mode pose (online/photo/pose_hair.h): SB lays cloth points it stored for EVE's own
// ponytail on whatever mesh is worn there. While the counts differ, sbo_tick holds SB's own bDisableClothSimulation
// bit on the player's ponytail, so it is drawn skinned. A detour on SB's pose pick and a hook on the component class's
// SetSkeletalMesh slot run the same step in SB's own frame. All of it goes back at sbo off.
//
// SB's HUD under the SBO lobby's screens: while Lua asks (hud hide on), sbo_tick puts our key "SBOLobby" into the
// HUD's set of hiding keys through SB's own keyed request, under its own SEH latch, and takes it out at hud hide off
// and at sbo off.
//
// The day/night cycle (world/daynight/sky.h, world/daynight/daynight.lua): every 100 ms, or in the frame SB changes
// its env array, sbo_tick reaches the world's WorldSettings through SB's player controller and writes the light of
// the shared clock's hour into SB's env array, from each element's own values, under its own SEH latch; SB's blend
// does the per-frame work. Lua's sky request picks the map's horizon and heading, a pinned hour or a hold; an off,
// sbo off and the first fault put SB's values back. sky_status() gives sbo-status.txt's sky line; the worker logs
// each change of state.
//
// The toxic storm's damage (world/weather/weather_game.inc, world/weather/weather.h): each frame sbo_tick runs the
// damage clock over the toxic amount, Lua's exposure, SB's theater, dialogue box, photo mode and pause tags. A due
// tick pushes one job on SB's logic list as the shared fight arms its own. In the logic turn the job starts SB's
// LV_FireZone_Damage at 1 % of max HP on EVE, under its own SEH latch.
//
// The SBO lobby arrival's black (online/lobby/arrival.lua): at Lua's loading lift, sbo_tick sets the lifetime of each
// LoadingScreenFadeAuto entry of tag Load to 0 in SB's UI manager (online/lobby/loading.h), under its own SEH latch, so
// SB's loading controller ends that black with its own end fade.
//
// Same-place enemies (stage 3a, game/pilot.h), the owner's read half: each frame sbo_tick takes the job's newest pair
// table (Mail, try_lock), and every 33 ms of clock, for the pairs this side owns while same_place is on or the pilot
// probe runs, reads each enemy (found by GUID through SB's two read-only lookups) and SB's show manager into one SBE
// message and the show lines, under its own SEH latch, pilot, whose first fault also asks the job to let every frozen
// copy go. The worker sends them to her while the shared fight runs on (SBE on channel 1, the lines on channel 2), puts
// them in a recording being made, and logs them to sbo-fight.log while the probe runs, with a stats line a second
// while same-place enemies run. The write half, under the same latch: her SBE and show lines (from her, or from a
// replayed recording) come to the game thread through the same lock, and each frame every copy this side draws is found
// again by its GUID and driven at the ghost's draw time (game/pilot.h's Driver): its movement component out of SB's
// manager, the speed override, the root moved, Velocity set, her Shows replayed through SB's Show handle API, as far as
// sbo fight pilot test lets it (all of it unless asked). Stage 3b moves pairs between the two sides: in the frame a
// pair becomes ours at a new epoch, its copy put back first, SB's force target points its AI at our EVE
// (game/pilot.h's Taker), only in net mode 0 with no logic task in flight; a refusal goes back to the job, which gives
// the pair back. The first fault stops all of it for the run and, when it was in this DLL, puts every copy back once.
// sbo fight pilot off turns it off on this side until the next start.
//
// The spawn filter (spawn_filter=on, the guest's own, on by default) swaps one pointer of the game's image, once a
// run: the Execute slot of SB's spawn request vtable, for a hook that refuses a request whose key the shared fight's
// engine lists as one the host lacks, so that enemy never appears in her game. The worker makes the swap when the gate
// first opens and swaps back at sbo off or after a fault in the hook, which has its own SEH latch.
//
// The mod's own quests (story/quests/own.h, Lily's signal): from Lua's first signal request (signal watch, once Lily's
// cheap gates hold) until sbo off, every 250 ms on a coop save, the game thread reads whether the quest unit holds
// the prologue and "On Time", Quest_Epic_11, Quest_Epic_12 and Quest_Sub_005, each of our quests' state, group and
// first task, and runs Lua's signal asks (an acquire by ID, or one fixed group's first task's Complete) under its own
// SEH latch; status() gives the signalquest line, and the worker logs each answer.
//
// The shared quests (Phase 12, game/quests/engine.h): every 250 ms sbo_tick runs the engine's pass on the game thread,
// where SB's quest manager runs, under their own SEH latch: it reads the quest unit and, on the guest, makes at most
// one step through SB's own quest functions. The worker's side (the Worker) takes her SBQ lines out of channel 2, hands
// the game thread the save-slot line its gate reads, starts and stops the side, and writes sbo-quests.log, the record
// beside the coop slot (through glue/steam.cpp's save folder) and sbo-quests-record.txt. A fault turns them off for
// the run; the ghost, the link and the shared fight go on.
//
// The shared world (game/objects/engine.h, game/objects/sync.h): once its gates first open (shared_world on, a friend
// linked, a coop save, no match lobby) the worker swaps three vtable slots of the game's image, the ChangeEnvState
// action's run, the SetEnvActive action's run and the linked env node's run, for hooks that read the node's change and
// push it into a ring before they run the game's function; the ZoneEvent action's slot holds the SBO lobby's hook,
// which does the same for its rows. Each frame sbo_tick drains the ring under the shared world's SEH latch and makes
// channel 2's SBW lines of what game/objects/rows.h allows; her lines wait in order until we are in game (lion_gate
// open), then go through SB's own functions with our player as caster. A watcher reads the AltesLab trap floor's end
// (kWatch) each pass in game and sends it when it turns, since no root marks it. The catch-up by zone asks the partner
// for a zone once we stood 2 s in game there; her changed doors of that zone come back, the host's state winning a
// conflict. A fault turns it off for the run and swaps the slots back; sbo off swaps them back too.
//
// The revive's guard: every 250 ms sbo_tick reads, under its own SEH latch, whether a respawn or a warp is in flight
// and our EVE's GUID, straight from two globals; status() puts them in the engine line for online/group/group.lua.
// Under the same latch it reads the area (the world's zone, when the logic's agrees) every 250 ms and the starts of
// SB's camp process at each frame (game/travel.h's Rests: the zone resets, ours counted apart). Every 250 ms in game,
// under a latch of its own, it reads our zone's type through SB's own ZoneTable row lookup when the client's zone
// changed. status() puts the type, the area and the rest counts in the engine line; the vitals carry the type. The
// worker logs each change. glue/tick/camps_game_shared.inc comes before online/group/warp_game.inc for camps_name.
//
// The follow's travel (game/travel.h): the worker hands over a camp's FName from Lua's travel request, or a place and a
// yaw from its travel spot request; the game thread calls SB's own fast travel to the camp, or SB's position warp to
// the place, once game/travel.h's guard passes, under its own SEH latch, and watches the warp block every 250 ms;
// status() puts the watch's state in the engine line for online/group/travel.lua. The worker logs each call.
//
// The camps this save has activated (game/camps.h): every 250 ms, once the client is in game and no warp, respawn or
// logic task is in flight, the game thread asks SB's own camp list for each travel type at most every 2 s, and reads
// the camp EVE respawns at, under its own SEH latch; camps_status() gives both as sbo-status.txt's activated line for
// online/group/travel.lua and world/maps/matrix13/level/travel.lua. A load drops the list until the next read.
//
// Matrix XIII's camp names (game/camp_text.h): every 250 ms, at the title and with sbo off too, the game thread adds
// its 12 entries to StringTable_UI once the table has loaded, and rewrites them on a language change, under its own SEH
// latch; camp_text_status() gives sbo-status.txt's camptext line, which world/maps/matrix13/level/travel.lua waits
// for.
// The Xion guard's 12 texts (online/modes/nightop/guard_text.h) are written on the game thread from Lua's guardtext
// request, under their own SEH latch. sbo off writes their Korean sources back.
//
// sbo fly and sbo slowmo (eve/debug_keys.h): the worker hands over which of SB's two developer gates Lua asked for
// (on a coop save; slow motion with no friend linked); every 250 ms the game thread sets each wanted gate's byte in
// SB's settings map and puts back the value from before once it is no longer wanted (an off, sbo off, the next Lua
// load), under its own SEH latch; the worker logs each change and says a refusal or a fault on screen. sbo fly's level
// flight swaps the two vtable slots of the player controller's input pass, once a run, for a hook that runs the pass
// and then sets the flight key again while EVE flies with none held (eve/debug_keys.h's Hold), under its own latch;
// the worker swaps them back at sbo off and after a fault.
//
// The Lion's rows, the Gardener's, the Tendril's, the Shock Bolt's, Matrix XIII's, the Night Operation shop's, Lily's
// signal's and the team shop's (rows/rows.h's batches, sbo lion, sbo gardener fight, sbo tendril fight, the shop's
// Shock Bolt, sbo mxiii, the shop, world/maps/matrix13/quest/on_time.lua and world/teamshop/shop.lua): the worker
// hands over the tables' addresses from Lua's lion rows, gardener rows, tendril rows, bolt rows, mxiii rows, shop
// rows, signal rows or teamshop rows request (those that batch writes, 0 for the others); the game thread adds that
// batch's rows through SB's own AddRow once the gate holds (net mode 0, no logic task in flight), under one SEH latch
// for all, reads them back through SB's lookups by ID and, once asked, reads the spawn manager's counter every 250 ms;
// status() gives it all in the lion, gardener, tendril, bolt, mxiii, shop, signal and teamshop lines, and the worker
// logs each answer. Right after the bolt rows batch's last row, in the same call, the Shock Bolt's two lists grow in
// place (rows/shock.h) under a latch of their own; status() gives the shock line, and the worker logs it once.
//
// The Night Operation shop in SB's own shop screen (online/modes/nightop/shop_ui.h, sbo nightop shop): the worker
// hands over Lua's nightshop open, open bolt or close; the next frame the game thread opens SB's shop screen on one of
// the shop rows batch's two ShopTable rows, or closes it, with the calls SB's vending machine node makes, under its own
// SEH latch, after sbo off too for a close; every 250 ms after the first ask it reads whether a shop screen is open
// and, inside the rows' gate, the bucket's Beta Seeds, for online/modes/nightop/shop.lua's wallet. Roxanne's Night
// Operation choices and Lily's signal choice (online/modes/nightop/roxanne.h): on Lua's roxanne on or off (or lily on
// or off), once the rows' gate holds, that choice list's entry in SB's select cache points at names of ours followed by
// the list's own (Roxanne's four test rows online/modes/nightop/roxanne.lua edited, then her two; Lily's borrowed row,
// then her eight) or back at the list's own, under a latch of its own for each list; status() gives them in the
// nightshop, roxanne and lily lines, and the worker logs each answer.
//
// The team shop in SB's own shop screen (world/teamshop/shop_ui.h, sbo teamshop): the worker hands over Lua's
// teamshop open; the next frame the game thread opens SB's shop screen on the teamshop rows batch's ShopTable row with
// the calls SB's vending machine node makes, under its own SEH latch. It reads nothing between asks and never closes
// the screen. status() gives the answer in the teamshopui line. The worker logs each one.
//
// sbo emote's native clips (game/anim.h): the worker hands over Lua's anim play (an id, one of EVE's clip paths, once
// or in a loop) or anim stop; the game thread takes our EVE as the player controller's pawn and plays the clip through
// SB's own custom animation call by path, or stops ours through SB's stop, under its own SEH latch, and reads her
// custom animation slot every 100 ms while ours plays to tell when it ends. A new Lua load and sbo off stop ours.
// status() puts the last play's id and state in the engine line for eve/emote.lua, and the worker logs each change. The
// bike's ride plays the same way, as a loop with her foot IK off. Before it the game thread looks the clip up without a
// load; the worker logs whether it was in memory.
//
// The bike (game/bike.h): the worker hands over Lua's bike load (the riding clip's path), bike free and bike gate on or
// off; the game thread asks SB's own streamable manager for the bike's mesh and that clip at priority 100, as SB loads
// EVE's custom animations. It keeps the handle, reads its loaded flag every 250 ms until the load completes, then finds
// each asset in memory before it says ready (SB completes a load that failed too). It releases the handle when an asset
// is not in memory once the flag is set, at bike free and at sbo off.
// The gate turns SB's gameplay actions off on the player controller
// with SB's own setter of its per-action map, keeps each one's state and puts it back at gate off, at a new Lua load and
// at sbo off, unless SB changed it during the ride. All of it runs under its own SEH latch; status() puts the
// preload's state and the gate's in the engine line for vehicles/bike/ride.lua. The worker logs each change with the
// load's time.
//
// Doro races' hold on EVE (online/modes/race/hold.h): the worker hands over Lua's race hold and race tick, on or off;
// each frame the game thread finds our EVE as sbo emote's clips do, keeps her movement component's four fields and her
// main mesh's tick option and sets them to the race's values while each is asked and no scene stands still (a theater,
// photo mode but the selfie's). It sets one the game wrote again back and counts it. It puts the kept values back on
// the same live object once the ask goes, at a new Lua load and at sbo off. All of it runs under its own SEH latch;
// status() puts race_hold=, race_tick= and race_retick= in the engine line for online/modes/race/drive.lua and
// doro.lua. The worker logs each change.
//
// The keep (game/keep.h): the worker adds the object paths Lua writes to sbo-keep.txt to the keep's list. Every 250 ms
// the game thread asks SB's own streamable manager for the paths added since its last look in one request, as the
// bike's preload asks. It keeps the handle for the game run. Once the handle's loaded flag is set it finds each path
// in memory. All of it runs under its own SEH latch; status() puts the counts in the engine line for core/keep.lua.
//
// SB's theater (game/theater.h): every 100 ms the game thread reads SB's theater manager, never made, the way SB's own
// widgets read it, under its own SEH latch. status() puts theater= in the engine line: none, the sequence that plays,
// '-' while its first take loads or its name is not read, fault after the first fault.
//
// sbo shortcut (game/shortcut.h): the worker hands over Lua's ask; the game thread reads the cut Load Shortcut menu's
// 16 paths through SB's own file manager, one a frame, under its own SEH latch, into entries the worker turns into log
// lines. It writes nothing and keeps no bytes. sbo shortcut load reads one of them the same way and keeps its bytes;
// the worker cleans them (game/shortcut_load.h) and glue/steam.cpp writes the result as a coop copy (game/twins.h).
//
// sbo devinfo (game/dev_panels.h): the worker hands over the developer panel Lua asked for (the quest debugger or the
// player info) or off; the next frame the game thread finds both through SB's UI manager, closes the one not wanted and
// opens the one asked with the game's own calls, under its own SEH latch, after sbo off too (sbo off asks off first);
// the worker logs each answer.
//
// The teleport screen's extra tabs (online/group/region_tabs.h): the worker swaps one pointer of the game's image once
// a run, the Region logic's vtable +0x30, for a hook that adds a record for each tab online/group/region_tabs.lua made,
// under its own SEH latch, on the game thread. It swaps back at sbo off and after a fault, and logs the first screen
// once.
//
// The class wheel (fight/classes/wheel/hold.h): while Lua asks it with a button and an SBO class is chosen, a detour on
// SB's FUN_141e34d00 takes the call that would open SB's grenade wheel. sbo_tool tells Lua, which opens the class wheel.
// The detour's own part and the grenade reads run under their own SEH latch on the game thread. Any doubt passes the
// call on. The detour goes out at sbo off, at a tool off and after a fault.
//
// Spectate (phase 3, fight/enemies/spectate.h): a player down in a shared boss fight watches the other member. Each
// frame in game sbo_tick reads our EVE's life, the death screen's state (HUDDead, found through SB's UI manager the
// way the death path reaches it) and, while our EVE is down, SB's MultiPlay rule row through SB's own lookup. With the
// job's facts (the pair table's spec) spectate decides. SB's death screen setter keeps the screen hidden while it
// watches, then gives it back once with SB's own value. The worker swaps HUDDead's press handler slot once a run for a
// filter on the game thread that swallows Left and Right while spectate holds or would enter, so no press starts the
// camp respawn; the WB Pump's button always passes. A leave, sbo off and a fault each give the screen back once; the
// worker swaps the slot back at sbo off and after a fault. All of it runs under its own SEH latches (the tick, the
// filter, the swap). status() gives the setting and the screen's state in the engine line. The fight= line carries
// spectate's state.
//
// The SBO lobby's Join (game/sbo.h): on Lua's sbo arm the worker swaps one pointer of the game's image once a run, the
// ZoneEvent action's vtable +0x88, for a hook on the game thread that counts the action whose alias is the recruiter's
// Join and always runs the game's function; the worker logs the first Join, swaps back at sbo off and puts the count
// in sbo-status.txt's sbo line. After sbo on, the coop saves' copies (game/rotation.h): each frame the game thread
// watches SB's save queue, under its own SEH latch, and once it falls to 0 reads SB's _Old.sav of each coop save SB
// just rewrote; the worker writes it into that slot's rotation folder, reads it back, then removes all but the 10
// newest there, never the open session's copies (game/sbo_record.h's record), and logs each copy. Lua's sbo enter runs
// the entry: the game thread checks the guards, reads the coop save before, asks SB for a full save and waits for its
// queue, reads the save after; the worker writes the session record and the two session copies between those steps.
// sbo warp makes SB's URL warp into a type-5 zone on the game thread, and the worker writes the record warping. While
// the record reads warping or arrived, the game thread watches SB's loader each frame, under its own SEH latch: at
// each type-5 arrival it resets EVE's effects and puts the match loadout on her with SB's own functions
// (online/lobby/preset.h), and the worker writes the record arrived; 60 s after a warp with no arrival, the sbo line
// reads late.
// sbo leave writes the record leaving; the game thread puts the session copy back over the coop save when it moved,
// sets T and asks SB's own reload of the slot, watches it for 60 s and sets T again when the load left another; the
// worker then closes the record. SB's own reload during a session is accepted the same way (sb running, then sb done).
// At the title (C1) the worker checks each record left open and the game thread restores the session copy when the
// slot still holds that save; after a load of a slot whose record is open (C2), the game thread sets T or the sbo line
// reads sb record. sbo off logs an open record and leaves it for C1: a job then running ends off with nothing
// written, and only C1 runs after it.
//
// sbo gift's inventory read (cutmenus/items.h) is the worker's alone: on Lua's items request it reads how many of one
// item our EVE carries through ReadProcessMemory, her GUID too, and status() puts the answer in the engine
// line for cutmenus/mailbox.lua.
//
// The fishing tournament's book read (online/modes/fishing/fishing.h) is the worker's alone too: on Lua's fishbook
// request it reads our EVE's fishing log book through ReadProcessMemory, her GUID too. status() puts the answer in the
// engine line's fish= for online/modes/fishing/game.lua. It never writes and calls no game function.
//
// The photo hunt's photo check (online/modes/photohunt/photohunt.h): on Lua's photohunt request the worker hands over
// 1 to 3 PhotoChallengeTable rows' FNames; each frame while they are armed the game thread, under its own SEH latch,
// reads SB's photo manager and, in selfie mode, finds the photo UI through SB's own finder. At each photo it takes
// (the shutter's byte +0x310 turning 3) it looks up each row with SB's getter, makes the row's lazy init once as SB's
// tick does (the part's only game write) and calls SB's own photo check. status() puts the answer in the engine
// line's photohunt= for online/modes/photohunt/game.lua. A new Lua session disarms it.
//
// The pad (ui/pad.h): once a run the worker finds every controller key name PadKeys reads, checks that Slate's
// application holds its message handler, then swaps the handler's three controller slots of the game's image (analog,
// button pressed, button released), all or none, for hooks on the game thread that record the key and run the game's
// function with the same arguments. sbo_pad then reads that record, so any controller the game reads drives the menu;
// XInput stays the source when a name, the handler or a slot refuses; it is the source again once sbo off gives the
// slots back.
// status() says which source runs (pad=slate or pad=xinput).
//
// The pause menu's Online and Shop tabs (ui/pause_tab.h): once a run the worker swaps the GameMenu logic's input slot
// of the game's image for a hook on the game thread. While SB's tab lock is off and Lua's pausetab is on, RB on the
// highest enabled tab (Settings) asks tab 9 (Online), LB on the lowest one asks tab 10 (Shop), RB on 9 asks 10 and LB
// on 10 asks 9: each becomes sbo_pad's event 12 in place of SB's move, so the ring reads Settings, Online, Shop,
// Equipment. sbo_pause_asked tells Lua which tab the last event asked. Every other action runs what the slot held
// before ours with the same arguments: SB's input or another mod's hook (ui/pause_tab.h's may_swap). Coop off and a
// fault of the hook give the slot back. sbo_pause_close closes the pause menu for the
// tab with SB's own close, the one SB's Back runs, so its menu-close save and the shown tab's deactivate run as in the
// game. sbo_pause_enter enters tab 9 and sbo_pause_enter_shop tab 10: each runs the shown page's deactivate as SB's
// tab change does, then writes its tab as the current one. sbo_pause_page reads the open menu's tab for Lua's poll.
// While tab 9 or 10 shows, the hook keeps every action but the shoulders and the pause key from SB, so SB's Back
// reaches only Lua. The exports run on the pinned build before sbo off, under the hook's latch.
//
// The game's tutorial and record popups during online play (online/session/options.h): once a run the worker swaps the
// save slots of SB's Tutorial and RecordPopup options, both or neither, for wrappers. Every 250 ms in game, while a
// peer is linked and Lua's popups is on, sbo_tick finds each option in SB's option registry under its own SEH latch,
// checks its vtable and turns an option that is On to Off through SB's SetValue, the player's On kept. The wrappers
// hand SB's settings save the kept value, so the settings file keeps the player's values. When the link ends, Lua asks
// popups off or coop goes off, the pass puts the kept value back; the slots go back once nothing is forced. An option
// the player turns on during online play stays on. A fault ends the force for the run: the pass then only puts the kept
// values back. A second fault stops it with the slots still ours while an option is forced.
//
// SB's own pauses in a Coop session (online/session/nopause.h): while a peer is linked, a save is loaded and Lua's
// nopause is on, sbo_tick puts a detour on SB's pause-tag function (FUN_1422b07b0) the way Windows hot-patches: a jump
// in the int3 bytes before it, then one 2-byte swap of its first instruction. The detour swallows the add of every tag
// but StellarCoopFreeze, SBOSanctionCard, PhotoMode, LoadingBarrierVolumeBlock, Movie and the Boss Challenge's and
// NIKKE stage's pause popups, so SB's menus do not stop the world; removes always reach SB. The swallowed tags make the
// status line's nopause_held=1. The detour's own step runs under its latch; SB's function never runs inside it. The
// original bytes go back when the link ends, Lua asks nopause off or sbo off, once no swallowed menu is held. A fault
// takes them back at once. Bytes that are not the pinned build's refuse it.
//
// The closet (closet/): sbo_padbits, sbo_levels, sbo_keys, sbo_nav, sbo_navpress (sbo_navdrop forgets its counts)
// and sbo_wheel hand Lua the pads' last poll, the keys held (GetAsyncKeyState), the Up and Down arrow presses and the
// mouse wheel's notches (closet/keys.h). For the presses and the wheel, closet/wheel_game.inc subclasses SB's game
// window (UnrealWindow) at the first call of sbo_navpress, sbo_clicks or sbo_wheel with it in front: our window
// procedure counts WM_KEYDOWN of VK_UP and VK_DOWN, WM_LBUTTONDOWN and WM_LBUTTONDBLCLK (sbo_clicks) and
// WM_MOUSEWHEEL and hands every message on. After sbo off nothing is subclassed. sbo_tick then gives the window's
// procedure back. No game memory is read or written. Lua's closet on or off (Command::closet) turns the pad's D-pad
// Left tap on or off (ui/pad.h's kCloset). sbo_equip_hold_off, _all, _camera and _pick set the closet's hold on SB's
// Equipment and Hair Salon input (closet/equip_hold.h): the first call swaps both logics' input slot for a hook on the
// game thread, which keeps an action from SB as the level says (all: every action but the pause key; camera: the
// triggers and Cancel; pick: Confirm and the triggers). Coop off and a fault of the hook give both slots back at the
// next sbo_tick, the level off.
// sbo_equip_sticks_on and _off set the stick hold of the closet camera mode: the first call swaps the Equipment
// logic's tick slot for a hook that writes SB's right stick floats 0 before SB's tick reads them; sbo off and its
// fault give the slot back the same way.
// sbo_pause_open_equip opens SB's pause menu on its
// Equipment page for the SBO menu's Closet row (closet/pause_open.h): SB's own request, the one SB's pause key makes,
// or SB's tab change when the menu is already open. It runs on the pinned build before sbo off, under its latch.
// sbo_phone and sbo_phone_close read SB's camp phone screen at a booth and run SB's own Cancel on it
// (online/session/phone.h), for the coop line on the pad. They run on the pinned build before sbo off, under their
// latch.
// sbo_closet_sb hands Lua SB's equipped suit, hair, earring and face accessory of our EVE (closet/sb_equip.h), one
// character a call, for the closet's presets: a read of SB's own map, never a write.
// sbo_gun_clip hands Lua the names of the clips EVE plays now (fight/gunmode/clip.h), one character a call, so gun mode
// shows her sword through a sword move: a read of her animation slots, never a write.
//
// The StellarBladeSetting guard (game/setting_guard.h, glue/tick/setting_guard_game.inc), shared and never turned off:
// sbo_tick writes two detours once on the pinned build, at a frame without SB's logic task. They stay for the run.
// They keep SB from writing an ItemTable alias SBO adds into its option file. Point A skips the Boss Challenge diary's
// copy of EVE's equipped items while she wears one. Point B skips the block's save while the diary holds one. The
// worker logs the install, each skipped write and a fault.
//
// The guard on SB's ending data (story/replay/ending_guard.h) goes in the same way and stays for the run. Its four
// detours skip SB's call while the save name is StellarBladeOnln. Its slot hook then keeps SB from the title after an
// ending; each frame of that hold is looked at until SB reloads the save or the hold ends in SB's title return.
//
// Her declared moves (realm wire 5, online/mmo/travel/declare_game.inc): while the realm is on, a detour on SB's warp
// start puts each warp SB accepted in an outbox. Each frame a rise of the world's camp process type to 2 puts a
// respawn there. The worker drains it into the realm session (glue/realm.h). The detour's bytes go back once the
// realm is off, at sbo off and after its fault.
//
// This file is one translation unit made of the parts in the module folders and glue/tick/, included below in this
// order: a part sees what the parts before it declare, and the game thread's parts share one anonymous namespace. Each
// part is named for the thread it runs on: *_game.inc for the game (or SB's logic) thread, *_worker.inc for our worker.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX // std::min and std::max in game/stream.h.
#include <windows.h>
#include <psapi.h> // K32GetProcessMemoryInfo, for the ghost bench (online/partner/bench_worker.inc) and the memory line.
#include <dxgi1_4.h> // IDXGIAdapter3::QueryVideoMemoryInfo for the memory line (game/proc_memory.h).
#undef small // rpcndr.h, under dxgi1_4.h, defines small as char; game/quests/sync.h has a function of that name.
#include <xinput.h>

#include <intrin.h>

#include <array>
#include <atomic>
#include <cstddef>
#include <cstdio>
#include <cstring>
#include <ctime>
#include <limits>
#include <memory>
#include <mutex>
#include <string>
#include <vector>

#include "fight/enemies/worker.h"
#include "fight/enemies/push.h"
#include "game/camp_text.h"
#include "game/camps.h"
#include "game/anim.h"
#include "game/bike.h"
#include "game/frametime.h"
#include "game/keep.h"
#include "game/theater.h"
#include "eve/debug_keys.h"
#include "game/dev_panels.h"
#include "cutmenus/items.h"
#include "online/modes/fishing/fishing.h"
#include "online/lobby/loading.h"
#include "game/memory.h"
#include "game/proc_memory.h"
#include "online/session/nopause.h"
#include "online/session/options.h"
#include "online/entry/newest.h"
#include "online/entry/title.h"
#include "ui/pad.h"
#include "ui/pause_tab.h"
#include "online/photo/photo_freeze.h"
#include "online/photo/pose_hair.h"
#include "online/lobby/preset.h"
#include "online/group/region_tabs.h"
#include "game/sbo.h"
#include "world/daynight/sky.h"
#include "world/weather/weather.h"
#include "online/mmo/world.h" // The SBO relay's weather lines (glue/tick/weather_worker_shared.inc).
#include "online/mmo/acts/acts.h"   // The realm sender's Watch (online/mmo/acts/acts_game.inc).
#include "online/mmo/acts/outfit.h" // Her outfit's walk and watch.
#include "online/mmo/bodies/clips_table.h" // clip_id, show_id, show_row.
#include "online/mmo/bodies/display.h"     // The realm bodies' game part (online/mmo/bodies/bodies_game.inc).
#include "online/mmo/bodies/footstep.h"    // Her footstep set's sounds on audible bodies.
#include "online/mmo/bodies/notify.h"
#include "online/mmo/bodies/replay.h"
#include "online/mmo/bodies/rules.h"
#include "online/mmo/bodies/serial.h"     // A realm object's serial kept as 0 (issue #231).
#include "online/mmo/bodies/showkeys.h"    // The shows' sound, Niagara and trail keys.
#include "online/mmo/bodies/smooth.h"
#include "game/travel.h"
#include "glue/tick.h"
#include "link/protocol.h"
#include "rows/rows.h"
#include "fight/bosses/lion_rows.h"
#include "eve/bolt_rows.h"
#include "online/modes/nightop/shop_rows.h"
#include "world/maps/matrix13/mxiii_rows.h"
#include "world/maps/matrix13/signal_rows.h"
#include "online/lobby/halls_rows.h"
#include "world/teamshop/teamshop_rows.h"
#include "fight/gunmode/clip.h"
#include "fight/gunmode/nikke_rows.h"
#include "world/maps/sboxion/sboxion_rows.h"
#include "online/modes/sp/sp_rows.h"
#include "online/entry/map/map_rows.h"
#include "fight/tiers/traits_rows.h"
#include "world/maps/outlands/outlands_rows.h"
#include "characters/characters_rows.h"
#include "fight/classes/classes_rows.h"
#include "world/raids/gap_rows.h"
#include "rows/shock.h"
#include "online/modes/nightop/guard_text.h"
#include "online/modes/nightop/probe.h"
#include "online/modes/nightop/roxanne.h"
#include "online/modes/nightop/shop_ui.h"
#include "world/residents/salon.h"
#include "world/teamshop/shop_ui.h"
#include "world/maps/sboxion/sboxion.h"
#include "world/maps/outlands/outlands.h"
#include "online/saves/play.h"
#include "online/modes/sp/run.h"
#include "online/modes/sp/text.h"
#include "online/modes/sp/show.h"
#include "fight/tiers/beat.h"
#include "fight/tiers/tiers.h"
#include "fight/tiers/remix/remix.h"
#include "fight/scaling/scaling.h"
#include "fight/classes/burst/burst.h"
#include "fight/classes/wheel/grenade.h"
#include "fight/classes/wheel/hold.h"
#include "fight/classes/wheel/lock.h"
#include "world/raids/beat.h"
#include "world/raids/raid.h"
#include "world/markers/markers.h"
#include "world/mapmarks/mapmarks.h"
#include "story/escalation/ending.h"
#include "story/escalation/missions.h"
#include "story/escalation/route.h"
#include "online/modes/photohunt/photohunt.h"
#include "online/presence/discord.h"
#include "closet/keys.h"
#include "closet/equip_hold.h"
#include "closet/pause_open.h"
#include "fight/classes/skills_open.h"
#include "online/session/phone.h"
#include "closet/sb_equip.h"
#include "characters/cut.h"
#include "characters/dlc.h"
#include "characters/probe.h"
#include "characters/stage.h"
#include "characters/text.h"
#include "game/codec.h"
#include "game/events.h"
#include "game/partner/engine.h"
#include "online/partner/record.h"
#include "online/partner/drone.h"
#include "online/partner/sound.h"
#include "online/partner/bench.h"
#include "game/stream.h"
#include "game/quests/engine.h"
#include "story/quests/own.h"
#include "story/replay/ending_guard.h"
#include "story/replay/quest.h"
#include "game/rotation.h"
#include "game/sbo_record.h"
#include "game/setting_guard.h"
#include "game/shortcut.h"
#include "game/shortcut_load.h"
#include "game/slot.h"
#include "game/story/engine.h"
#include "story/together/hold.h"
#include "game/objects/engine.h"

#include "glue/tick/pose_game_shared.inc"
// After pose_game_shared.inc (base, objects, fault_filter, Live) and before pose_game.inc, which drains its rings.
#include "online/partner/sound_game.inc"
// The map's hash Lua last sent (online/mmo/hash.lua, through the realm map request): the pose header's map field.
namespace sbo::pose {
std::atomic<uint32_t> map_hash_now{0};
void set_map_hash(uint32_t hash) { map_hash_now.store(hash, std::memory_order_relaxed); }
} // namespace sbo::pose
#include "online/partner/pose_game.inc"
#include "online/partner/bench_game.inc" // After pose_game.inc: its current_part and raise_max; its game_tick calls it.
#include "glue/tick/fight_game_shared.inc"
#include "fight/enemies/fight_game.inc"
#include "glue/tick/freeze_game_shared.inc"
#include "online/photo/freeze_game.inc"
#include "online/session/options_game.inc"
#include "glue/tick/nopause_game_shared.inc"
#include "online/session/nopause_game.inc" // After freeze_game_shared.inc: its freeze_name and MakeName.
#include "online/lobby/hud_game.inc" // After freeze_game_shared.inc: its MakeName.
// After pose_game_shared.inc (clock_us): the shared clock the sky and weather parts read.
#include "glue/tick/clock_shared.inc"
#include "glue/tick/weather_worker_shared.inc" // The weather's overrides, which the sky part reads.
#include "world/daynight/sky_game.inc" // After freeze_game_shared.inc: its controller reach.
#include "online/lobby/loading_game.inc"
#include "glue/tick/quests_game_shared.inc"
#include "story/quests/quests_game.inc"
#include "glue/tick/camps_game_shared.inc" // Before warp_game.inc: its camps_name.
#include "online/group/warp_game.inc"
#include "glue/tick/pilot_game_shared.inc"
#include "fight/enemies/pilot_game.inc"
#include "online/group/travel_game.inc"
#include "online/group/camps_game.inc"
#include "rows/rows_game.inc"
#include "fight/enemies/spectate_game.inc" // After rows_game.inc and pilot_game.inc: its lion_gate, pilot_stream.
// After rows_game.inc, fight_game_shared.inc and pilot_game_shared.inc: lion_gate, game_function and kFindCharacter.
#include "online/partner/drone_game.inc"
// After drone_game.inc, fight_game_shared.inc and freeze_game_shared.inc: ghost_calls_ok, game_function and MakeName.
#include "online/partner/play_game.inc"
// After pilot_game.inc and rows_game.inc: pilot_table and lion_gate (freeze_game_shared.inc's FreezeGame too).
#include "fight/enemies/push_game.inc"
#include "glue/tick/debug_game_shared.inc" // Before nightop_game.inc, which takes its UI calls and ui_reads.
#include "eve/debug_game.inc"
#include "ui/pause_tab_game.inc" // After debug_game_shared.inc: its UI calls and ui_reads.
#include "closet/pause_open_game.inc" // After the pause tab's part: pause_tab_menu, ui_reads.
#include "fight/classes/skills_open_game.inc" // The same: pause_tab_menu, ui_reads.
#include "online/session/phone_game.inc" // After debug_game_shared.inc: its FindUi and ui_reads.
#include "characters/stage_game.inc" // After freeze_game_shared.inc: its MakeName.
#include "online/entry/title_game.inc" // After fight_game_shared.inc: its game_function and fault_filter.
#include "online/modes/nightop/nightop_game.inc"
#include "world/teamshop/teamshop_game.inc" // After debug_game_shared.inc and rows_game.inc: its UI calls and names.
#include "world/residents/salon_game.inc"   // After debug_game_shared.inc: its UI calls and ui_reads.
// After debug_game_shared.inc and fight_game_shared.inc: its UI finder and game_function.
#include "online/modes/photohunt/photohunt_game.inc"
#include "glue/tick/anim_game_shared.inc"
#include "eve/anim_game.inc"
#include "fight/gunmode/clip_game.inc" // After anim_game_shared.inc and freeze_game_shared.inc: anim_read, kController.
// After anim_game_shared.inc, freeze_game_shared.inc and rows_game.inc: their calls and GMalloc.
#include "glue/tick/bike_game_shared.inc"
#include "glue/tick/keep_game.inc" // After bike_game_shared.inc: its async load, names and finds.
#include "glue/tick/theater_game.inc" // After fight_game_shared.inc: its game_function.
#include "vehicles/bike/bike_game.inc"
#include "online/modes/race/hold.h"
// After anim_game_shared.inc, eve/anim_game.inc, freeze_game_shared.inc and theater_game.inc: its controller reach and
// the theater's last read.
#include "online/modes/race/hold_game.inc"
#include "glue/tick/camp_text_game_shared.inc"
// After anim_game_shared.inc and freeze_game_shared.inc: their FStringArg and MakeName.
#include "world/maps/matrix13/camp_text_game.inc"
#include "online/modes/nightop/guard_text_game.inc" // After camp_text_game_shared.inc: its calls and camp_text_view.
#include "glue/tick/shortcut_game_shared.inc"
#include "online/saves/shortcut_game.inc"
#include "online/saves/shell.h"
#include "online/saves/pick.h"
#include "online/saves/pick_game.inc" // After shortcut_game.inc: fault_filter, at and base.
#include "glue/tick/world_game_shared.inc" // Before sbo_game_shared.inc: its world_game and world_event_root.
#include "world/objects/world_game.inc" // After rows_game.inc, freeze_game_shared.inc and shortcut_game_shared.inc.
#include "glue/tick/story_game_shared.inc"
// After world_game_shared.inc and quests_game_shared.inc: their Game, in-game read and quests.
#include "story/together/story_game.inc"
// After rows_game.inc, theater_game.inc, freeze_game_shared.inc and nopause_game_shared.inc: lion_gate, the theater's
// last read and the pause reads.
#include "story/replay/replay_game.inc"
#include "glue/tick/sbo_game_shared.inc"
#include "online/lobby/sbo_game.inc"
#include "online/lobby/cycle_game.inc" // After sbo_game.inc: its sbo_global and DifficultyOf.
// After fight_game_shared.inc, pilot_game_shared.inc and theater_game.inc: its game_function, FindFsb and the
// theater's last read.
#include "world/maps/sboxion/warp_game.inc"
#include "world/maps/outlands/warp_game.inc" // Likewise.
#include "online/saves/play_game.inc" // Likewise. Also after freeze_game_shared.inc: its pause tag and MakeName.
#include "online/modes/sp/run_game.inc" // Likewise. Also after anim_game_shared.inc: its FStringArg.
// After camp_text_game_shared.inc, freeze_game_shared.inc and rows_game.inc: their calls, MakeName and sp1_job.
#include "online/modes/sp/text_game.inc"
// After pilot_game_shared.inc, rows_game.inc and fight_game_shared.inc: pilot::fname, lion_gate and game_function.
#include "online/modes/sp/show_game.inc"
#include "characters/text_game.inc" // After camp_text_game_shared.inc: its calls and camp_text_view.
// After fight_game_shared.inc and theater_game.inc: its job calls, JobVtable and the theater's last read.
#include "fight/tiers/tiers_game.inc"
#include "fight/tiers/remix/remix_game.inc" // After tiers_game.inc: its group, hold, loads and latch.
#include "world/raids/raid_game.inc"
#include "fight/scaling/scaling_game.inc" // Likewise.
#include "world/markers/markers_game.inc" // Likewise.
#include "world/mapmarks/mapmarks_game.inc" // Likewise. Also after rows_game.inc: its MapFind.
#include "glue/tick/worker.inc"
#include "online/partner/bench_worker.inc" // After worker.inc: its dir, read_file, capture and sent_table.
#include "glue/tick/saves_worker_shared.inc"
#include "online/saves/saves_worker.inc"
#include "online/entry/entry_worker.inc" // After worker.inc: its rpm and pinned.
#include "online/presence/presence_worker.inc" // After worker.inc: its dir, read_file, say and session_text.
#include "glue/tick/fight_worker_shared.inc"
#include "online/saves/pick_worker.inc" // After fight_worker_shared.inc: its fault_where.
#include "story/escalation/ending_game.inc" // Likewise.
#include "story/escalation/route_game.inc"  // Likewise.
#include "story/replay/replay_worker.inc"    // Likewise. Also after replay_game.inc.
// After theater_game.inc, freeze_game_shared.inc, anim_game_shared.inc and fight_worker_shared.inc: the theater's
// last read, the controller reach, anim_live's way and swap_slot.
#include "online/mmo/acts/acts_game.inc"
#include "online/mmo/bodies/notify_game.inc" // After fight_worker_shared.inc: its swap_slot and slot_value.
#include "online/mmo/travel/declare_game.inc" // After fight_worker_shared.inc: its fault_where.
#include "glue/tick/setting_guard_game.inc" // After rows_game.inc, worker.inc, fight_worker_shared.inc.
#include "story/replay/ending_guard_game.inc" // After setting_guard_game.inc: its GuardPoint and guard_point.
#include "online/photo/pose_hair_game.inc" // After setting_guard_game.inc: its byte write and trampoline.
// After acts_game.inc, notify_game.inc, pose_game_shared.inc and worker.inc: acts_name, the gate, clock_us and read_file.
#include "online/mmo/bodies/bodies_game.inc"
#include "fight/enemies/fight_worker.inc"
#include "fight/enemies/spectate_worker.inc" // After fight_worker_shared.inc: its swap_slot, slot_value and Filter.
// After fight_worker_shared.inc and freeze_game_shared.inc: swap_slot, slot_value, Filter and story_scene.
#include "online/partner/sound_worker.inc"
#include "online/group/region_tabs_worker.inc"
#include "ui/pause_tab_worker.inc" // After pause_tab_game.inc: its hook and flags.
#include "closet/equip_hold_game.inc" // After the pause tab's part and fight_worker_shared.inc: swap_slot, Filter.
#include "closet/sb_equip_game.inc"    // After fight_game_shared.inc: its fault_filter.
#include "characters/dlc_game.inc" // After freeze_game_shared.inc and fight_game_shared.inc: MakeName, fault_filter.
#include "characters/probe_game.inc" // Likewise, after worker.inc and dlc_game.inc: rpm and its Stream.
#include "characters/cut_game.inc" // After bike_game_shared.inc and fight_game_shared.inc: bike_name, fault_filter.
#include "glue/tick/sbo_worker_shared.inc"
#include "online/lobby/sbo_worker.inc"
#include "online/modes/nightop/nightop_worker.inc"
#include "world/teamshop/teamshop_worker.inc"
#include "world/maps/sboxion/warp_worker.inc" // After saves_worker_shared.inc: its saves_now.
#include "world/maps/outlands/warp_worker.inc" // Likewise.
#include "online/saves/play_worker.inc"      // Likewise. Also after fight_worker_shared.inc: its fault_where.
#include "online/modes/sp/run_worker.inc"      // Likewise.
#include "fight/tiers/tiers_worker.inc"         // After fight_worker_shared.inc: its fault_where.
#include "fight/scaling/scaling_worker.inc"     // Likewise.
#include "world/raids/raid_worker.inc"
#include "world/markers/markers_worker.inc" // After fight_worker_shared.inc: its fault_where.
#include "world/mapmarks/mapmarks_worker.inc" // Likewise. Also its swap_slot.
#include "online/group/travel_worker.inc"
#include "online/saves/shortcut_worker.inc"
#include "cutmenus/items_worker.inc"
#include "online/modes/fishing/fishing_worker.inc"
#include "online/modes/photohunt/photohunt_worker.inc"
#include "glue/tick/quests_worker_shared.inc"
#include "story/quests/quests_worker.inc"
#include "story/escalation/missions_game.inc" // After ending_game.inc and quests_worker_shared.inc: their last reads.
#include "glue/tick/world_worker_shared.inc"
// After sbo_worker_shared.inc and quests_worker_shared.inc: the shared slot, the slot line.
#include "world/objects/world_worker.inc"
#include "story/together/story_worker.inc" // After world_worker_shared.inc: its hex, its outbox and slot verdict.
#include "online/photo/freeze_worker.inc"
#include "online/photo/pose_hair_worker.inc" // After pose_hair_game.inc and fight_worker_shared.inc.
#include "eve/debug_worker.inc"
#include "eve/anim_worker.inc"
#include "vehicles/bike/bike_worker.inc"
#include "fight/gunmode/life_worker.inc"
#include "online/modes/race/hold_worker.inc" // After eve/anim_worker.inc and fight_worker_shared.inc: its fault_where.
#include "online/lobby/hud_worker.inc" // After fight_worker_shared.inc: its fault_where.
#include "online/lobby/loading_worker.inc" // Likewise.
#include "world/daynight/sky_worker.inc" // Likewise.
#include "characters/text_worker.inc" // Likewise.
#include "characters/cut_worker.inc" // Likewise. Before stage_worker.inc, whose pass calls it.
#include "characters/stage_worker.inc" // Likewise.
#include "online/entry/title_worker.inc" // Likewise.
#include "world/weather/weather_worker.inc" // After worker.inc and the shared clock: its say and now_ms.
#include "world/weather/weather_game.inc" // After weather_worker.inc and theater_game.inc: their handover fields.
#include "online/session/options_worker.inc" // After options_game.inc and world_worker_shared.inc: its flags and hex.
#include "online/session/nopause_worker.inc" // After nopause_game.inc and fight_worker_shared.inc.
#include "glue/tick/status.inc"
#include "ui/pad_game.inc"
#include "ui/pad_worker.inc" // After pad_game.inc: its hooks and pad_keys.
#include "closet/wheel_game.inc"
#include "fight/classes/wheel_game.inc" // After pad_game.inc: its pad, pad_focus and game_in_front.
#include "fight/classes/burst/burst_game.inc" // After wheel_game.inc: its tool_world and tool_eve.
#include "fight/classes/wheel_worker.inc"


// Called by Lua for each pad event it takes (package.loadlib(dll, "sbo_pad")), in lua_CFunction's shape, the Lua state
// ignored. The DLL links no Lua, so the event is the result count: Lua passes 17 arguments and gets that many of them
// back, 0 for none or ui/pad.h's event 1 to 17, so this never returns more than 17. Event 12 is the SBO tabs' (RB or LB
// at an end of the pause menu's ring, pause_tab_game.inc's hook; sbo_pause_asked names the tab), posted before the
// pads' next one; event 13 is D-pad Left held 300 ms (the emote wheel); event 14 is D-pad Left tapped (ui/pad.h's
// kCloset), made only while Lua asks closet on; event 15 is D-pad Left pressed with LB held (ui/pad.h's kChat, the chat
// box); events 16 and 17 are LT and RT pulled (kSubLeft, kSubRight: Mix and Match's region). Polls the pads at
// most once per 8 ms, so Lua can take several events in one frame. Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_pad(void *) noexcept {
  using namespace sbo::pose;
  const uint64_t now = GetTickCount64();
  if (now >= pad_next_poll) {
    pad_next_poll = now + kPadPollMs;
    poll_pad(now);
  }
  if (const int32_t t = pause_tab_asked.exchange(0)) {
    pause_tab_target = t;
    pad.post(sbo::Pad::kPauseTab);
  }
  const int event = pad.next();
  return event >= 0 && event <= 17 ? event : 0;
}

// The class wheel's button (fight/classes/wheel/hold.h's Answer; Lua passes 5 each frame): 1 or 2 once when a hold on the
// pad or the keyboard asks for the wheel, 3 while the button stays down, 4 once when it was released, 5 once when the
// window or the poll was lost, else 0. The detour takes a hold only while this is polled. Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_tool(void *) noexcept {
  using namespace sbo::pose;
  return tool_hold.poll(GetTickCount64(), game_in_front(),
                        sbo::class_wheel::held(tool_hold.device(), tool_pad_down(), tool_key_down()));
}
// The metres to the enemy EVE is locked on to, rounded up (fight/classes/wheel/lock.h; Lua passes 60): 0 for none, for a
// dead one and for one farther than 60 m. Read on the game thread when a tool is used, under the class wheel's latch.
extern "C" __declspec(dllexport) int sbo_tool_lock(void *) noexcept { return sbo::pose::tool_lock(); }
// The Burst buttons (fight/classes/burst/burst.h; Lua passes 4 each frame while one of them is the class's): 1 to 4 once
// when the skill on that button started, else 0. Reads the game on the game thread under its own latch.
extern "C" __declspec(dllexport) int sbo_tool_burst(void *) noexcept { return sbo::pose::burst_poll(); }

// The emote wheel's reads while it is open, each in lua_CFunction's shape with the Lua state ignored, its answer the
// result count of the arguments Lua passes. They read the pads' last poll (sbo_pad's) and the keyboard, never the
// game's memory. Never throw, never wait.
// sbo_stick (Lua passes 73): the right stick's 5 degree sector, ui/pad.h's stick_sector (0 in its dead zone, 1 to 72
// clockwise from up); 73 when no window of SB's is in front. Also 73 after each change of focus until the next fresh
// D-pad press (ui/pad.h's PadFocus::cancels).
extern "C" __declspec(dllexport) int sbo_stick(void *) noexcept {
  using namespace sbo::pose;
  if (pad_focus.cancels(1) || !game_in_front())
    return 73;
  return pad.sector();
}
// sbo_held (Lua passes 4): ui/pad.h's dpad_held, 1 while D-pad Left is held alone, 3 while D-pad Right is, 4 while
// both are (a wheel open closes and plays nothing), 0 when neither. 2 when no window of SB's is in front. Also 2 after
// each change of focus until the next fresh D-pad press: the holds are forgotten, so a wheel held across it closes and
// plays nothing.
extern "C" __declspec(dllexport) int sbo_held(void *) noexcept {
  using namespace sbo::pose;
  if (pad_focus.cancels(0) || !game_in_front())
    return 2;
  return sbo::dpad_held(pad.held());
}
// sbo_fkey (Lua passes 13): the lowest of F1 to F12 held now (GetAsyncKeyState), 1 to 12, or 0; 13 when no window of
// SB's is in front. UE4SS's binds see a key's press only: this is how the wheel sees its key's release.
extern "C" __declspec(dllexport) int sbo_fkey(void *) noexcept {
  using namespace sbo::pose;
  if (!game_in_front())
    return 13;
  for (int k = 0; k < 12; ++k)
    if (GetAsyncKeyState(VK_F1 + k) & 0x8000)
      return k + 1;
  return 0;
}

// The closet's reads (closet/), in the same shape: the pads' last poll (sbo_pad's), the keyboard and the mouse, never
// the game's memory. Never throw, never wait.
// sbo_padbits (Lua passes 16): 1 + closet/keys.h's pad_bits of the buttons held (1 X, 2 L3, 4 R3, 8 Back); 1 when no
// window of SB's is in front.
extern "C" __declspec(dllexport) int sbo_padbits(void *) noexcept {
  using namespace sbo::pose;
  return 1 + (game_in_front() ? sbo::closet::pad_bits(pad.held()) : 0);
}
// sbo_levels (Lua passes 390): one of six levels a call, in turn: closet/keys.h's pad_level, 1 + 65 * which + the
// level (which 0 the right stick's x, 1 its y, 2 the left trigger, 3 the right one, 4 the left stick's x, 5 its y), so
// each answer says which it is and six calls give all six. A stick axis's level is 0 to 64 (32 at rest), a trigger's 0
// to 64 (0 at rest); at rest when no window of SB's is in front. Called by Lua on the game thread only.
extern "C" __declspec(dllexport) int sbo_levels(void *) noexcept {
  using namespace sbo::pose;
  static int which = 0;
  const int answer = sbo::closet::pad_level(game_in_front() ? pad.read() : sbo::PadState{}, which);
  which = (which + 1) % 6;
  return answer;
}
// sbo_keys (Lua passes 1024): 1 + closet/keys.h's held_keys bits of the keys held now (GetAsyncKeyState): 1 right
// mouse, 2 middle mouse, 4 Shift, 8 I, 16 J, 32 K, 64 L, 128 U, 256 O, 512 left mouse; 1 when no window of SB's is in
// front. The closet camera's held keys and drags: UE4SS's binds see a key's press only.
static_assert(sbo::closet::kHeldKeys[0] == VK_RBUTTON && sbo::closet::kHeldKeys[1] == VK_MBUTTON &&
              sbo::closet::kHeldKeys[2] == VK_SHIFT && sbo::closet::kHeldKeys[9] == VK_LBUTTON);
extern "C" __declspec(dllexport) int sbo_keys(void *) noexcept {
  using namespace sbo::pose;
  // GetAsyncKeyState reads the physical buttons: with the buttons swapped, the right (logical) one is VK_LBUTTON and
  // the left one VK_RBUTTON.
  const bool swapped = GetSystemMetrics(SM_SWAPBUTTON) != 0;
  return sbo::closet::held_keys(game_in_front(), [swapped](int vk) {
    if (swapped && (vk == VK_RBUTTON || vk == VK_LBUTTON))
      vk = vk == VK_RBUTTON ? VK_LBUTTON : VK_RBUTTON;
    return (GetAsyncKeyState(vk) & 0x8000) != 0;
  });
}

// sbo_nav (Lua passes 16): closet/keys.h's nav_keys of the keys held now (GetAsyncKeyState): 1 + 1 up, + 2 down,
// + 4 left, + 8 right; 1 when no window of SB's is in front. The closet menu's repeat of a held key.
static_assert(sbo::closet::kNavUp[0] == VK_UP && sbo::closet::kNavDown[0] == VK_DOWN &&
              sbo::closet::kNavLeft[0] == VK_LEFT && sbo::closet::kNavRight[0] == VK_RIGHT);
extern "C" __declspec(dllexport) int sbo_nav(void *) noexcept {
  using namespace sbo::pose;
  return sbo::closet::nav_keys(game_in_front(), [](int vk) { return (GetAsyncKeyState(vk) & 0x8000) != 0; });
}

// sbo_navpress (Lua passes 290): closet/wheel_game.inc's nav_press_read, 2 + the Up arrow presses + 17 * the Down
// arrow presses since the last call (each 0 to 16, the rest kept); 1 when no window of SB's is in front, after sbo off
// or while its game window could not be subclassed. The closet's Equipment page walks its rows by them: UE4SS's binds
// miss a press shorter than their poll. Called by Lua on the game thread only. Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_navpress(void *) noexcept {
  using namespace sbo::pose;
  return nav_press_read(game_in_front());
}

// sbo_clicks (Lua passes 290): closet/wheel_game.inc's click_read, 2 + the left mouse button's presses + 17 * its
// double clicks since the last call (each 0 to 16, the rest kept); 1 when no window of SB's is in front, after sbo
// off or while its game window could not be subclassed. The closet's pages press the row under the mouse by them:
// UE4SS's left mouse bind ran no click there in the game check after e8b46507 (as it misses an arrow press shorter
// than its poll). The closet's lists wear a row on its double click. Called by Lua on the game thread only. Never
// throws, never waits.
extern "C" __declspec(dllexport) int sbo_clicks(void *) noexcept {
  using namespace sbo::pose;
  return click_read(game_in_front());
}

// sbo_navdrop (Lua passes 1): closet/wheel_game.inc's nav_press_drop, every Up and Down arrow press and left click
// counted so far forgotten; answers 1. A closet page opening drops the presses made on SB's list before it. Called by
// Lua on the game thread only. Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_navdrop(void *) noexcept {
  sbo::pose::nav_press_drop();
  return 1;
}

// sbo_sp_show (Lua passes 127): online/modes/sp/show_game.inc's spshow_read, the next byte of the SP show events'
// lines (ASCII, each line ends with 10), 0 when none waits. Survival Protocol's Lua drains them each frame
// (online/modes/sp/legacy/host.lua). Each call is also its ask for the senders (online/modes/sp/show.h's Ask). Called
// by Lua on the game thread only. Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_sp_show(void *) noexcept { return sbo::pose::spshow_read(); }

// sbo_wheel (Lua passes 130): closet/wheel_game.inc's wheel_read, 65 + the wheel's whole notches since the last call
// (up positive, -64 to 64); 65 when no window of SB's is in front, after sbo off or while its game window could not
// be subclassed. The closet camera's zoom. Called by Lua on the game thread only. Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_wheel(void *) noexcept {
  using namespace sbo::pose;
  return wheel_read(game_in_front());
}

// Called by Lua on the game thread while its closet page shows in SB's Equipment page or Hair Salon
// (package.loadlib(dll, "sbo_equip_hold_off"), "_all", "_camera", "_pick"), in lua_CFunction's shape, the Lua state
// ignored. One export a level, as the DLL links no Lua and cannot read its arguments: each sets closet/equip_hold.h's
// Hold. The answer is the result count: Lua passes 2 arguments and gets back 1 when the level is set, 2 when the hold
// is off (not the pinned build, sbo off, a slot that held another value, or after the hook's fault). Never throws,
// never waits.
extern "C" __declspec(dllexport) int sbo_equip_hold_off(void *) noexcept {
  return sbo::pose::equip_hold_set(sbo::equip_hold::Hold::off);
}
extern "C" __declspec(dllexport) int sbo_equip_hold_all(void *) noexcept {
  return sbo::pose::equip_hold_set(sbo::equip_hold::Hold::all);
}
extern "C" __declspec(dllexport) int sbo_equip_hold_camera(void *) noexcept {
  return sbo::pose::equip_hold_set(sbo::equip_hold::Hold::camera);
}
extern "C" __declspec(dllexport) int sbo_equip_hold_pick(void *) noexcept {
  return sbo::pose::equip_hold_set(sbo::equip_hold::Hold::pick);
}
// The top hold (closet/equip_hold.h's keeps_top: SB's UI_FaceButton_Top kept and counted while the closet's own sort is
// on), called by Lua on the game thread like the levels: sbo_equip_top_on and _off (Lua passes 2: 1 set, 2 off) and
// sbo_equip_top_read (Lua passes 18: 2 + the kept presses since the last read, 0 to 16, the rest kept; 1 off). Never
// throws, never waits.
extern "C" __declspec(dllexport) int sbo_equip_top_on(void *) noexcept { return sbo::pose::equip_top_set(true); }
extern "C" __declspec(dllexport) int sbo_equip_top_off(void *) noexcept { return sbo::pose::equip_top_set(false); }
extern "C" __declspec(dllexport) int sbo_equip_top_read(void *) noexcept { return sbo::pose::equip_top_read(); }
// The page presses (closet/equip_hold.h's PagePresses: SB's L2 and R2 kept by a hold level, the keys 1 and 3 from the
// game window's messages too, a press once), read by Lua like sbo_equip_top_read: Lua passes 290, back
// 2 + up + 17 * down (0 to 16 each, the rest kept); 1 off. Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_equip_page_read(void *) noexcept { return sbo::pose::equip_page_read(); }
// The stick hold (closet/equip_hold.h's pauses_sticks: SB's right stick rotate and zoom paused in the closet camera
// mode), called by Lua on the game thread like the levels: sbo_equip_sticks_on and _off (Lua passes 2: 1 set, 2 off).
// Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_equip_sticks_on(void *) noexcept { return sbo::pose::equip_sticks_set(true); }
extern "C" __declspec(dllexport) int sbo_equip_sticks_off(void *) noexcept {
  return sbo::pose::equip_sticks_set(false);
}
// SB's list close for Back on the closet's Custom list (closet/equip_hold.h's close_verdict), called by Lua on the game
// thread like the levels: sbo_equip_list_close (Lua passes 2: 1 asked, SB's next Equipment tick closes its list in
// state 2; 2 off). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_equip_list_close(void *) noexcept { return sbo::pose::equip_close_ask(); }
// Called by Lua on the game thread when the pause menu's Online tab closes the pause menu (package.loadlib(dll,
// "sbo_pause_close")), in lua_CFunction's shape, the Lua state ignored. The DLL links no Lua, so the answer is the
// result count, ui/pause_tab.h's Close: Lua passes 3 arguments and gets back 1 when SB's own close ran, 2 when SB has
// no pause menu open, 3 when the tab is off (not the pinned build, or after its fault). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_pause_close(void *) noexcept {
  using namespace sbo::pose;
  return static_cast<int>(game_pinned ? pause_tab_close() : sbo::pause_tab::Close::off);
}
// Called by Lua on the game thread to show its Online page in the pause menu (package.loadlib(dll,
// "sbo_pause_enter")), in lua_CFunction's shape, the Lua state ignored. The answer is the result count,
// ui/pause_tab.h's Enter: Lua passes 5 arguments and gets back 1 when the shown page's deactivate ran and tab 9 was
// written, 2 when tab 9 already shows, 3 when SB has no pause menu open, 4 while SB's tab lock is on, 5 when the tab is
// off (not the pinned build, sbo off, or after its fault). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_pause_enter(void *) noexcept {
  using namespace sbo::pose;
  return static_cast<int>(game_pinned && !blocked ? pause_tab_enter(sbo::pause_tab::kPage)
                                                  : sbo::pause_tab::Enter::off);
}
// Called by Lua on the game thread to show its Shop page in the pause menu (package.loadlib(dll,
// "sbo_pause_enter_shop")): sbo_pause_enter's answers for tab 10, out of 5 arguments. Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_pause_enter_shop(void *) noexcept {
  using namespace sbo::pose;
  return static_cast<int>(game_pinned && !blocked ? pause_tab_enter(sbo::pause_tab::kShop)
                                                  : sbo::pause_tab::Enter::off);
}
// Called by Lua on the game thread when sbo_pad hands it event 12 (package.loadlib(dll, "sbo_pause_asked")), in
// lua_CFunction's shape, the Lua state ignored. Lua passes 10 arguments and gets back the tab the last open asked for,
// 9 (Online) or 10 (Shop), or 0 before any open, off the pinned build or after sbo off. Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_pause_asked(void *) noexcept {
  using namespace sbo::pose;
  return game_pinned && !blocked ? pause_tab_target.load() : 0;
}
// Called by Lua on the game thread each frame its Online page shows (package.loadlib(dll, "sbo_pause_page")), in
// lua_CFunction's shape, the Lua state ignored. Lua passes 13 arguments and gets back the open pause menu's tab, 1 to 10
// (9: the Online page, 10: the Shop page), or ui/pause_tab.h's Tab: 11 for another number, 12 when SB has no pause menu
// open, 13 when the tab is off (not the pinned build, sbo off, or after its fault). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_pause_page(void *) noexcept {
  using namespace sbo::pose;
  return game_pinned && !blocked ? pause_tab_tab() : static_cast<int>(sbo::pause_tab::Tab::off);
}

// Called by Lua on the game thread when the SBO menu's Closet row asks for the pause menu's Equipment page
// (package.loadlib(dll, "sbo_pause_open_equip")), in lua_CFunction's shape, the Lua state ignored. The answer is the
// result count, closet/pause_open.h's Open: Lua passes 4 arguments and gets back 1 when SB took the request to open
// the menu on Equipment (it opens at the UI manager's next tick), 2 when the menu was already open (now on Equipment),
// 3 when nothing changed (SB's tab lock, not playing, a request waiting, or SB's refusal in a cutscene or photo mode),
// 4 when the part is off (not the pinned build, sbo off, or after its fault). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_pause_open_equip(void *) noexcept {
  using namespace sbo::pose;
  return static_cast<int>(game_pinned && !blocked ? pause_open_equip() : sbo::pause_open::Open::off);
}

// Called by Lua on the game thread when Back on the class tree screen goes back to SB's Skills page
// (package.loadlib(dll, "sbo_class_open_skills")), in lua_CFunction's shape, the Lua state ignored. The answer is the
// result count, fight/classes/skills_open.h's Open, as sbo_pause_open_equip's: 1 SB took the request to open the menu
// on Skills, 2 the menu was already open (now on Skills), 3 nothing changed, 4 the part is off. Never throws, never
// waits.
extern "C" __declspec(dllexport) int sbo_class_open_skills(void *) noexcept {
  using namespace sbo::pose;
  return static_cast<int>(game_pinned && !blocked ? class_open_skills() : sbo::skills_open::Open::off);
}

// Called by Lua on the game thread at the press at Kasim in SBO Xion (package.loadlib(dll, "sbo_salon_open")), in
// lua_CFunction's shape, the Lua state ignored. The answer is the result count, world/residents/salon.h's Open: Lua
// passes 4 arguments and gets back 1 when SB's Hair Salon page opened, 2 when it was open, 3 when nothing changed (not
// playing, the pause menu open, a request waiting, SB's refusal), 4 when the part is off (not the pinned build, sbo
// off, or after its fault). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_salon_open(void *) noexcept {
  using namespace sbo::pose;
  return static_cast<int>(game_pinned && !blocked ? salon_open() : sbo::salon::Open::off);
}

// Called by Lua on the game thread each 250 ms pass near a camp phone booth (package.loadlib(dll, "sbo_phone")), in
// lua_CFunction's shape, the Lua state ignored. The answer is the result count, online/session/phone.h's State: Lua
// passes 5 arguments and gets back 1 with no phone screen open, 2 open, 3 closing, 4 busy, 5 off (not the pinned
// build, sbo off, or after its fault). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_phone(void *) noexcept {
  using namespace sbo::pose;
  return static_cast<int>(game_pinned && !blocked ? phone_state() : sbo::phone::State::off);
}
// Called by Lua on the game thread at R2 or menu_key while the phone screen shows (package.loadlib(dll,
// "sbo_phone_close")). The answer is the result count, online/session/phone.h's Close: Lua passes 3 arguments and gets
// back 1 when SB's Cancel ran, 2 when the screen was not open, 3 when the part is off. Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_phone_close(void *) noexcept {
  using namespace sbo::pose;
  return static_cast<int>(game_pinned && !blocked ? phone_close() : sbo::phone::Close::off);
}

// Called by Lua on the game thread when the closet takes a preset (package.loadlib(dll, "sbo_closet_sb")), in
// lua_CFunction's shape, the Lua state ignored. The answer is the result count: Lua passes 129 arguments and gets back
// 1 + the next character of closet/sb_equip.h's text (2 to 128), 1 at its end (the next call reads a new text), 0
// when the part is off (not the pinned build, sbo off, or after its fault). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_closet_sb(void *) noexcept {
  using namespace sbo::pose;
  return game_pinned && !blocked ? sb_equip_next() : 0;
}

// Called by Lua on the game thread each frame while gun mode's rifle is out (package.loadlib(dll, "sbo_gun_clip")), in
// lua_CFunction's shape, the Lua state ignored. The answer is the result count: Lua passes 129 arguments and gets back
// fight/gunmode/clip.h's Stream: 1 for the same clips as before, else 1 + the next character of the new text (2 to 128)
// and 1 at its end; 0 when the part is off (not the pinned build, sbo off, or after its fault). Never throws, never
// waits.
extern "C" __declspec(dllexport) int sbo_gun_clip(void *) noexcept {
  using namespace sbo::pose;
  return game_pinned && !blocked ? gun_clip_next(GetTickCount64()) : 0;
}

// Called by Lua on the game thread for sbo character's pick and greyed entries (package.loadlib(dll,
// "sbo_char_items"), characters/sb.lua), in lua_CFunction's shape, the Lua state ignored. Lua passes 129 arguments and
// gets back 1 + the next character of characters/dlc.h's text (2 to 128), 1 at its end (the next call reads a new
// text), 0 when the part is off (not the pinned build, sbo off, or after its fault). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_char_items(void *) noexcept {
  using namespace sbo::pose;
  return game_pinned && !blocked ? chdlc_next() : 0;
}

// Called by Lua on the game thread for sbo character probe live (package.loadlib(dll, "sbo_char_probe"),
// characters/sb.lua), in lua_CFunction's shape, the Lua state ignored, as sbo_char_items: 1 + the next character of
// characters/probe.h's line, 1 at its end, 0 when the part is off. Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_char_probe(void *) noexcept {
  using namespace sbo::pose;
  return game_pinned && !blocked ? chprobe_next() : 0;
}

// The characters' cut swap (characters/cut_game.inc), each called by Lua on the game thread (package.loadlib(dll,
// "sbo_char_cut_on") and "sbo_char_cut_off") in lua_CFunction's shape, the Lua state ignored: Lua's wish, written at
// the next sbo_tick. 1 back. Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_char_cut_on(void *) noexcept { return sbo::pose::cut_set(true); }
extern "C" __declspec(dllexport) int sbo_char_cut_off(void *) noexcept { return sbo::pose::cut_set(false); }
// The count of the cut swap's reads of sbo-character-slots.txt (characters/cut_worker.inc), called by Lua on the game
// thread (package.loadlib(dll, "sbo_char_slots_read"), characters/wiring.lua) in lua_CFunction's shape, the Lua state
// ignored: Lua passes 64 arguments and gets back 1 + the count modulo 63. A Lily row picked over an EVE suit asks SB's
// equip again only after two reads (characters/front.lua). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_char_slots_read(void *) noexcept { return sbo::pose::cut_reads_count(); }

// SB's Esc-menu stage for the character creator (characters/stage.h), each called by Lua on the game thread
// (package.loadlib(dll, "sbo_stage_enter") and so on) in lua_CFunction's shape, the Lua state ignored. Lua passes 8
// arguments and gets back characters/stage.h's Answer as the result count. Off on another build and after the stage's
// fault. Never throw, never wait.
// sbo_stage_enter: SB's enter wrapper once the DLL's own lookup found the studio at state 2; on, entering, busy,
// missing, or off (also after sbo off).
extern "C" __declspec(dllexport) int sbo_stage_enter(void *) noexcept {
  using namespace sbo::pose;
  return int(game_pinned ? stage_call(StageOp::enter) : sbo::stage::Answer::off);
}
// sbo_stage_leave: SB's leave wrapper once the view switch is done; leaving, wait, idle, or off. After sbo off too.
extern "C" __declspec(dllexport) int sbo_stage_leave(void *) noexcept {
  using namespace sbo::pose;
  return int(game_pinned ? stage_call(StageOp::leave) : sbo::stage::Answer::off);
}
// sbo_stage_state: idle, entering, on, leaving, missing, or off.
extern "C" __declspec(dllexport) int sbo_stage_state(void *) noexcept {
  using namespace sbo::pose;
  return int(game_pinned ? stage_call(StageOp::state) : sbo::stage::Answer::off);
}
// sbo_stage_dress: SB's dressing of the stage EVE (FUN_141cab890) again while our entry is on; else the state's answer.
extern "C" __declspec(dllexport) int sbo_stage_dress(void *) noexcept {
  using namespace sbo::pose;
  return int(game_pinned ? stage_call(StageOp::dress) : sbo::stage::Answer::off);
}

// The Online flow's loading screen (online/entry/title.h), each called by Lua on the game thread
// (package.loadlib(dll, "sbo_title_loading_quiet") and so on) in lua_CFunction's shape, the Lua state ignored. Lua
// passes 8 arguments and gets back online/entry/title.h's Answer as the result count. Off on another build and after
// the loading part's fault. Never throw, never wait.
// sbo_title_loading_quiet: the game tips of each tag-Load black's widget stopped; on, missing, or off (also after
// sbo off).
extern "C" __declspec(dllexport) int sbo_title_loading_quiet(void *) noexcept {
  using namespace sbo::pose;
  return int(game_pinned && !blocked ? title_call(TitleOp::quiet) : sbo::title::Answer::off);
}
// sbo_title_loading_lift: the tips given back, then each tag-Load black ends at SB's next tick; on, idle, or off.
// After sbo off too.
extern "C" __declspec(dllexport) int sbo_title_loading_lift(void *) noexcept {
  using namespace sbo::pose;
  return int(game_pinned ? title_call(TitleOp::lift) : sbo::title::Answer::off);
}
// Called by Lua once per frame (package.loadlib(dll, "sbo_tick")), in lua_CFunction's shape: the Lua state is
// ignored and nothing is returned to Lua. Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_tick(void *) noexcept {
  using namespace sbo::pose;
  LARGE_INTEGER entry;
  QueryPerformanceCounter(&entry);
  { // Frame time: the spacing of these calls, no game memory read.
    static LARGE_INTEGER last{};
    // shortcut: a gap under 1 ms is a second Lua loop's call in the same frame (after a hot reload), not a frame;
    // read SB's frame counter here if a game ever runs over 1000 fps.
    const uint64_t gap = last.QuadPart ? micros_between(last, entry) : 0;
    last = entry;
    if (gap >= 1000 && frame_m.try_lock()) {
      const uint32_t us = gap > 0xFFFFFFFFull ? 0xFFFFFFFFu : uint32_t(gap);
      frame_minute.add(us);
      frame_bench.add(us);
      frame_m.unlock();
    }
  }
  if (blocked) // The closet's subclass of the game window, given back once after sbo off.
    wheel_give_back();
  clock_step(); // The world clock's offset slewed toward Steam's (glue/tick/clock_shared.inc): no game memory.
  equip_hold_tick(); // The closet's hold: its slots back once after sbo off or its fault.
  if (engine_on && !blocked)
    guarded_tick();
  // Her drone for the capture, its own latch: a look each second while her capture is live, none after sbo off or its
  // first fault.
  if (game_pinned && !drone_faulted && !blocked)
    drone_tick();
  // Her sounds and world effects on the ghosts, each latch checked inside: none after sbo off.
  if (game_pinned && engine_on && !blocked)
    play_tick();
  // Its own latch: a ghost fault leaves the shared fight running, and the reverse. Once more after off: the arm rule
  // then forgets its last arm, so the next on arms at once.
  const bool fight_on = fight_engine.on();
  if ((fight_on || fight_ticked) && !blocked)
    guarded_arm();
  fight_ticked = fight_on;
  // The photo pause's own latch, after sbo off too: its tag is released then, and nothing more is called.
  if (game_pinned && !freeze_faulted)
    guarded_freeze();
  // A pack ponytail in a photo mode pose, its own latch: a look each frame. After sbo off or its fault only until SB's
  // bit and both hooks are back.
  if (game_pinned && (pose_hair_patched || (!blocked && !pose_hair_faulted && !pose_hair_refused)))
    pose_hair_tick();
  // SB's HUD under the SBO lobby's screens, its own latch: a call only on a change, after sbo off too, to show it.
  if (game_pinned && !hud_faulted)
    hud_tick();
  // The SBO lobby arrival's black lifted, its own latch: one write an ask, after sbo off too.
  if (game_pinned && !loading_faulted)
    loading_tick();
  // The day/night cycle, its own latch: a pass each 100 ms or when SB changed its env array; after sbo off only while
  // that array holds our values.
  if (game_pinned && !sky_faulted && (!blocked || sky_holding()))
    sky_tick();
  // The toxic storm's damage, its own latch: the clock each frame and a job on SB's logic list when a tick is due.
  // After sbo off it only says so. A queued job then does nothing.
  if (game_pinned && !toxic_faulted)
    weather_tick();
  // SB's theater for the status line, its own latch: a read each 100 ms, none after sbo off or its first fault.
  if (game_pinned && !theater_faulted && !blocked)
    theater_tick(clock_us() / 1000);
  // The game's tutorial and record popups, their own latch: a pass each 250 ms; after sbo off or a first fault only
  // while an option is forced, to put the player's value back; none after a second fault.
  if (game_pinned && options_run.runs(blocked, options_holding()))
    options_tick();
  // SB's own pauses in a Coop session, their own latch: the detour written while the worker wants it, taken out once
  // it does not, after sbo off and a fault too (online/session/nopause_game.inc).
  if (game_pinned && (nopause_patched || (nopause_want && !blocked && !nopause_faulted && !nopause_refused)))
    nopause_tick();
  // Same-place enemies' capture and drive, their own latch too; after sbo off while a drawn copy is held, to put it
  // back.
  if (game_pinned && !pilot_faulted && (!blocked || driver.holding()))
    guarded_pilot();
  // Spectate's death screen hold, its own latch: a step each frame in game; after sbo off only while its hold is on
  // the screen, to give it back once; after a fault one release, then nothing.
  if (game_pinned && (!blocked || spectate_holding()))
    spectate_tick(clock_us() / 1000);
  // SB's menu stage, its own latch: a pass each 100 ms while the DLL holds it (the repair after a map change); after
  // sbo off only while it holds it, to send SB's leave once the view switch is done.
  if (game_pinned && !stage_faulted && (!blocked || stage_holding()))
    stage_tick();
  // Enemies we run out of a shown ghost, their own latch: a pass each frame while collide is on, none after sbo off or
  // their first fault.
  if (game_pinned && !push_faulted && !blocked)
    push_tick();
  // The shared quests' own latch: a pass each 250 ms, none after sbo off or their first fault.
  if (game_pinned && !quest_faulted && !blocked)
    quest_tick();
  // The shared world, its own latch: a pass each frame (the hooks' ring drained, her lines applied), none after sbo
  // off or its first fault.
  if (game_pinned && !world_faulted && !blocked)
    world_tick();
  // Story together, its own latch: a pass each frame (her lines, her copy, our theater while we host), none after sbo
  // off or its first fault. Then each frame, while her copy is still paused or her skip blocked, a try to give it back
  // (none after a fault in SB's code); the lines it says are handed over.
  if (game_pinned && !story_faulted && !blocked)
    story_tick();
  else if (game_pinned)
    story_undo();
  // The mod's own quests, their own latch: a pass each 250 ms, none after sbo off or its first fault.
  if (game_pinned && !own_faulted && !blocked)
    own_tick();
  // The replay save's quest, its own latch: a pass each 250 ms, no read without a replay save in play, none after sbo
  // off or its first fault.
  if (game_pinned && !replay_faulted && !blocked)
    replay_tick();
  // The revive's guard, its own latch: a read each 250 ms, none after sbo off or its first fault.
  if (game_pinned && !warp_faulted && !blocked)
    warp_tick();
  // The follow's travel, its own latch: a new ask each frame, the watch each 250 ms; none after sbo off or a fault.
  if (game_pinned && !travel_faulted && !blocked)
    travel_tick();
  // The activated camps' read, its own latch: a check each 250 ms, none after sbo off or its first fault.
  if (game_pinned && !camps_faulted && !blocked)
    camps_tick();
  // Matrix XIII's camp names, their own latch: a check each 250 ms, at the title too, none after their first fault.
  if (game_pinned && !camp_text_faulted)
    camp_text_tick();
  // SB's input device byte, its own latch: a read each 250 ms, at the title too, none after its first fault.
  if (game_pinned && !uidev_faulted)
    uidev_tick();
  // The New Game+ count and difficulty, their own latch: a read each second in game, none after sbo off or its fault.
  if (game_pinned && !cycle_faulted && !blocked)
    cycle_tick();
  // Whether the story is finished on this save, its own latch: a read each second in game, none after sbo off or its
  // fault.
  if (game_pinned && !ending_faulted && !blocked)
    ending_tick();
  // The story missions' states, their own latch: a read each second in game, none after sbo off or its fault.
  if (game_pinned && !missions_faulted && !blocked)
    missions_tick();
  // The end of SB's endless route search, its own latch: its call turned to our hook, after sbo off too, turned back
  // after its first fault (story/escalation/route_game.inc).
  if (game_pinned)
    route_tick();
  // The Xion guard's texts, their own latch: each frame, after sbo off too, to write his Korean sources back.
  if (game_pinned && !guard_faulted)
    guard_text_tick();
  // The rows of every batch, their own latch: an ask waits for the gate; after sbo off a waiting one is refused, no
  // call made.
  if (game_pinned && !lion_faulted)
    lion_tick();
  // SB's developer gates, their own latch: a pass each 250 ms while one is wanted, after sbo off while one is ours.
  if (game_pinned && !debug_faulted && (!blocked || debug_holding))
    debug_tick();
  // The bike's preload and SB's actions while she rides, their own latch: the asks each frame, the loaded flag each
  // 250 ms while it loads; after sbo off only to put the actions back and release the preload. After the latch or once
  // nothing is held, a gate word the worker's lock held back is still handed over (our own copy, no game call).
  if (game_pinned && !bike_faulted && (!blocked || bike_holding()))
    bike_tick();
  else if (game_pinned && bike_gate_pending)
    bike_publish();
  // Doro races' hold on EVE, its own latch: each frame while Lua asks it or something is kept; after sbo off only to
  // put the kept values back.
  if (game_pinned && !race_faulted && (!blocked || race_holding_now))
    race_tick();
  // The keep, its own latch: a look each 250 ms (new paths asked, loaded batches found); none after sbo off or its
  // first fault. The handles stay held.
  if (game_pinned && !keep_faulted && !blocked)
    keep_tick(GetTickCount64());
  // sbo emote's native clips, their own latch: an ask each frame, the watch each 100 ms while ours plays; after sbo
  // off only to stop ours.
  if (game_pinned && !anim_faulted)
    anim_tick();
  // sbo shortcut's list, its own latch: a file a frame while a list is under way, a load's one file first; none after
  // sbo off or a fault.
  if (game_pinned && !shortcut_faulted && !blocked)
    shortcut_tick();
  // The Online save's pick detour and title guard, their own latch: the detour written while the worker wants it, taken
  // out once it does not, after sbo off too; the guard each frame while wanted (online/saves/pick_game.inc).
  if (game_pinned && (!pick_refused || pick_guard))
    pick_tick();
  // The coop saves' copies before each of SB's saves (sbo on), their own latch: the save queue read each frame; none
  // after sbo off or a fault.
  if (game_pinned && !sbo_faulted && !blocked && sbo_copies)
    sbo_copy_tick();
  // The SBO entry's, warp's and return's game steps (C1's too), their own latch: one each frame while a step waits;
  // none after a fault. After sbo off only C1's run; any other job is handed back to the worker unread.
  if (game_pinned && !sbo_step_faulted)
    sbo_step_tick();
  // The SBO arrival watch and the match loadout, their own latch: each frame while the record reads warping or arrived,
  // C2's load edge each frame; none after sbo off or a fault.
  if (game_pinned && !sbo_arrival_faulted && !blocked)
    sbo_arrival_tick();
  // SB's developer panels, their own latch: an ask taken each frame, after sbo off too (only off is asked then).
  if (game_pinned && !devinfo_faulted)
    devinfo_tick();
  // The Night Operation shop's screen, Roxanne's choices and Lily's signal choice, each its own latch: an ask taken
  // each frame, after sbo off too (only a close or an off is taken then), and their reads every 250 ms before it.
  if (game_pinned && !nightshop_faulted)
    nightshop_tick();
  if (game_pinned && !roxanne_side.faulted)
    swap_tick(roxanne_side);
  if (game_pinned && !lily_side.faulted)
    swap_tick(lily_side);
  // The team shop's screen, its own latch: an open ask taken each frame (the worker takes none after sbo off).
  if (game_pinned && !teamshop_faulted)
    teamshop_tick();
  // SBO Xion's warp and way out, their own latch: a request taken each frame, its guards and SB's call in that frame;
  // none after sbo off or its first fault.
  if (game_pinned && !sboxion_faulted && !blocked)
    sboxion_tick();
  // Outlands' warp, its own latch: a request taken each frame, its guards and SB's call in that frame; none after sbo
  // off or its first fault.
  if (game_pinned && !outlands_faulted && !blocked)
    outlands_tick();
  // The Online save's reload from the Online map, its own latch: a request taken each frame, its guards and SB's call in
  // that frame, a staff kick's return held over frames until its guard passes; after sbo off only a request not taken
  // yet (the title's slot list) or a kick, which it ends with no call; none after its first fault.
  if (game_pinned && !oplay_faulted && (!blocked || oplay_waiting()))
    oplay_tick();
  // SP's run (save, SB's stage entry, the way back), its own latch: a request taken each frame, then its status reads
  // and the watch of the trip; none after sbo off or its first fault.
  if (game_pinned && !sprun_faulted && !blocked)
    sprun_tick();
  // SP's show events (online/modes/sp/show_game.inc), their own latch: SB's two senders of NotifyShowEvent put in
  // while SP's host asks (sbo_sp_show at each of its frames), given back once it stopped, after sbo off and after the
  // latch's fault, each at a frame with no SB logic task in flight.
  if (game_pinned)
    spshow_tick();
  // SP's text keys, their own latch: a check each 250 ms once SP's first rows batch was taken, at the title too; none
  // after sbo off or their first fault.
  if (game_pinned && !sptext_faulted && !blocked && sp1_job.taken)
    sptext_tick();
  // The characters' item names, their own latch: a check each 250 ms once the characters rows batch was taken, at the
  // title too; none after sbo off or their first fault.
  if (game_pinned && !chartext_faulted && !blocked && characters_job.taken)
    chartext_tick();
  // World tiers, their own latch: each frame the hold read and the job's arm while Lua has them on; none after sbo off
  // or their first fault (the job then ends at its next turn).
  if (game_pinned && !tiers_faulted && !blocked)
    tiers_tick();
  // World tiers' enemy remixes, their own latch: each frame the map's tier fixed and Execute's call to NewActor turned
  // to our hook while they are on, turned back after sbo off, world tiers' latch or their own first fault.
  if (game_pinned)
    remix_tick();
  // Raid bosses, their own latch: each frame the guards read and the job's arm while a boss is asked, up or owes a
  // despawn. After sbo off only until the job's last run despawned our bosses; none after their first fault (a job
  // already pushed makes that last run).
  if (game_pinned && !raid_faulted && (!blocked || raid_wants))
    raid_tick();
  // Enemy scaling, its own latch: each frame the hold read and the job's arm while Lua has it on; none after sbo off
  // or its first fault (the job then ends at its next turn).
  if (game_pinned && !scaling_faulted && !blocked)
    scaling_tick();
  // SBO's targets in SB's quest target list, their own latch: a look each frame while Lua wants some or some are in it;
  // after sbo off only until they are out, none after their first fault.
  if (game_pinned && !markers_faulted)
    markers_tick();
  // SB's map in SBO Xion, its own latch: a look each frame while Lua wants marks on it or SB's row is SBO Xion's; after
  // sbo off only until the row is back, none after its first fault.
  if (game_pinned && !mapmarks_faulted)
    mapmarks_tick();
  // The class wheel, its own latch: the detour in while Lua asks it, then the grenades each 250 ms; after sbo off or its
  // first fault only to take the detour out (fight/classes/wheel_game.inc).
  if (game_pinned)
    tool_tick();
  // The photo hunt's photo check, its own latch: a new arm taken each frame, then SB's check of the armed rows at each
  // selfie photo; none after sbo off or its first fault.
  if (game_pinned && !photohunt_faulted && !blocked)
    photohunt_tick();
  // The realm sender, its own latch: a pass each frame while the realm is on or its probe runs; after sbo off and
  // after its fault only to give the show slot back.
  if (game_pinned && (realm_hooked || (!realm_faulted && !blocked && (realm_want || realm_probe))))
    realm_tick();
  // Her declared moves (realm wire 5), their own latch: the detour on SB's warp start written while the realm is on,
  // its bytes back once not wanted, after sbo off and after its fault too; the respawn edge each frame while wanted.
  if (game_pinned && (declare_patched || (!declare_faulted && !declare_refused && !blocked && declare_want)))
    declare_tick();
  // The characters' cut swap, its own latch: the detour on SB's SetMeshInfo written while Lua wants it, its bytes back
  // once it does not, after sbo off and after its fault too.
  if (game_pinned && (cut_patched || (!cut_faulted && !cut_refused && !blocked && cut_want)))
    cut_tick();
  // The StellarBladeSetting guard, shared: its detours written once, after sbo off too (setting_guard_game.inc).
  if (game_pinned && !guard_done)
    guard_install();
  // The guard on SB's ending data, the same way (story/replay/ending_guard_game.inc).
  if (game_pinned && !finale_done)
    finale_install();
  if (finale_at)
    finale_hold_tick();
  // The realm's bodies, their own latch: each frame until sbo off or their fault, then once to hide the bodies and
  // give the notify slots back.
  if (game_pinned && !realm_bodies_done)
    bodies_tick();
  LARGE_INTEGER left;
  QueryPerformanceCounter(&left);
  sbo_tick_us = micros_between(entry, left); // The next gap line's "that tick took".
  return 0;
}
