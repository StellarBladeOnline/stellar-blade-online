// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online.saves' copy of world/maps/sboxion/sboxion.h's way out (its leave guard, its answer word and SB's reload call),
// cut to the reads the Online map can meet, for "saves online play <zone FName index>": once the worker wrote the
// chosen character's shell over StellarBladeOnln00.sav (online/saves/request.h), the game thread reloads that file
// with SB's in-game reload, so EVE comes back from the Online map with the character's state in SB's Xion.
// online/saves/play_game.inc makes the reads and the call on the game thread under its own latch, play_worker.inc
// takes the request and logs the answer. tests/native/online/saves/play_test.cpp checks this file. Free of Windows.
//
// SB's in-game reload 0x141cf2610 (client, 0, 0, T, 0, 0), T the difficulty 0x141cf41e0 gives the client's alias
// (+0x8c, as SB's own 0x141ce85d3 passes it): it returns 0 for flow (+0xa00) 1 or an entered slot (+0x54) below 0.
// Else it clears the reload block (0x141cbba80 on +0x2f98: +0x2f98 to +0x2f9f, so +0x2f9d is 0 and the load
// 0x141cd8230 takes no zone from +0x2fa8), sets +0x2f9c and +0x2f9e to 1, the slot's file name at +0x2fc8, +0x2f98 to
// 1, +0x2fe8 to T and +0x86c to 2, then fades through 0x141ce4a80. The load then parses the file again (0x141cd98a0),
// so the zone comes from the shell's camp. It has no zone test: the request carries Zone_SBO_Online's FName and the
// guard compares it with the client's zone (+0x68). Read in Ghidra on build 26123051. The client is the global
// 0x1470373f8 (FUN_141a987d0's).
// The way home from a mission (online/entry/flow.lua's home()) asks "saves online hub <zone index> <number>": the same
// with the zone she stands in. Most of SB's zone names end in _<digits> (Zone_WLA_10): SB's 0x142953420 takes them off
// the name and keeps 1 more in the FName's number, so both halves are compared. The guard refuses the reload while
// SB's theater plays, so no film is cut in the frames after Lua's own check. Read in Ghidra on build 26123051.
// The worker asks the same guard (worker_reads) before it writes the save file: a reload the game thread would refuse
// leaves the file and what the mod knows of it as they were.
//
// Two more asks go the same way. "saves online back <zone>" (Back on the Online map's list) calls SB's return to the
// title 0x141cda420 (client, 1, -1.0f) behind the same guard, as SB's game menu calls it: the Settings slot's action
// 0x141fb0320 at 0x141fb07a4, RCX the client of 0x141a987d0, DL 1, XMM2 from 0x146750838. (0x141f08320, which this
// comment named before, is the Yes of a NIKKE coupon box popup; it makes the same call.) 0x141cda420 has no zone test.
// It clears the pending load (+0x868 = -1, +0x86c = 0), unloads the zone (0x141cdb310), sets the target game step 3
// and fades out. StartLobby 0x141cca410 then rebuilds the title's slot list
// 0x141cd7310 (client) only when +0x5640 is 0. It sets the flow +0xa00 to 1. The list it builds names the files of
// the save name read then: StellarBladeOnln. Once the name is back (online/saves/request.h's pass), the "list" ask
// calls 0x141cd7310 (client) again at the title, under StartLobby's own condition, so Continue and Load Game see her
// own saves. 0x141cd7310 empties the list (+0xa08) and reads each save file again. Read in Ghidra on build 26123051.
//
// The kick's return (Op::kick): when a sanction card comes (online/mmo/join.h's take_title: bye kicked or a 403
// banned with its card, realm wire 8) glue/steam.cpp asks the kick hold, only on the Online save. The game thread holds
// the ask (play_game.inc) until the first frame where SB's game menu would offer Quit to Title. For bye kicked it then
// pauses the game with a pause tag of its own (the card hold below) and the card shows. Its button makes the same call
// 0x141cda420 (client, 1, -1.0f) from any zone. A realm join refused for a ban asks the return alone (Ask::card false):
// no pause, no card in the world; online.notices shows that card at the title. A reload, Back or list request waits
// while a kick is held (takes), so no SB reload or return starts under the card's pause. The hold ends
// with no call at the title (flow 1, read as soon as the client is made) or once the worker's last pass read another
// save name than StellarBladeOnln. SB opens that menu through 0x141fcaa50 (the UI manager at client +0x48). It refuses
// while the manager's +0xc0 holds a waiting request, while its +0xa0 object's +0x28 holds a screen SB shows (cleared
// when it ends), while photo mode is on (0x147037440 +0x38, the selfie camera too) and while SB's may-pause check
// 0x141cd5e20 (client, 0) is false: the player actor's +0x27c8 set, the world's +0x354 above 0, EVE in Coma or Dead
// (+0x2600 2 or 3), client +0xa18, +0xb60 (the death screen's camp request) or +0xa20 (a warp) set, a boss challenge's
// screen open. With its own screen 0x51 already in the manager's list (0x141fc93f0 over +0x10/+0x18) it skips the queue
// and may-pause tests. The kick keeps them: with the game menu open it calls only where may-pause says yes. 0x141fcaa50
// tests no other screen of that list, so neither does the kick: a camp menu, a shop or the inventory open stops it only
// where may-pause says no there (not measured in game yet). The kick adds the guard's in-game reads (flow, phase, warp,
// reload) and the theater (game/theater.h: a cutscene). 0x141cd5e20 calls the getters of the world 0x1470373d0, the
// tables 0x1470373b0 and the client 0x1470373f8, which allocate while their global is null: it runs only once all three
// are set. It finds the player actor (client +0x58) through 0x141aae0d0 and calls its +0x10 object's slot +0x80, so it
// runs last, once every other kick guard passes (asks_may_pause). A wait longer than kKickWaitMs gives up with a log
// line. At the title the Online save's name goes back through request.h's pass, as after Back. Read in Ghidra on build
// 26123051.
//
// The card hold. Once the kick's guard passes, the game thread adds its tag kCardTag to SB's pause-tag function
// 0x1422b07b0 (bool add, const FName *tag, bool notify), as SB's game menu does with GameMenu (its logic start
// 0x141d8fdd0 adds it at 0x141d8fdf6, its end 0x141d90ee0 removes it at 0x141d91031). The function keeps a set of tag
// names at the registry's +0x1e8 (the registry from 0x141a98bc0; count +0x1f0, free +0x21c); the first tag added pauses
// through the player controller (0x142321ee0, its virtual +0xae0 with true), removing the last one unpauses. With no
// registry or no controller it does nothing: the hold waits then. The hold is shown: Lua dims the screen with SB's
// loading fade (USBBlueprintLibrary::LoadingScreenFadeAuto, its FGuid sent back with "saves online dim") and shows the
// card on SB's popup. The card's Return to title ("saves online kick") or kCardSafetyMs with no press ends the card:
// the tag goes out of SB's set and the dim's entry gets lifetime 0, so SB's loading controller ends it with its own end
// fade. While the tag cannot go out (no registry or no controller) it is tried again each frame and nothing else runs.
// In the frame it is out the kick guard runs again and, when it passes, SB's return 0x141cda420. A guard that waits
// then holds the return alone, with its own kKickWaitMs from the card's end. sbo off and the part's first fault remove
// the tag and end the dim with no return. SB's may-pause check 0x141cd5e20 reads no pause tag: the card's own pause
// does not hold the guard. Read in Ghidra on build 26123051.
//
// The dim's entry: LoadingScreenFadeAuto's impl 0x14c91ad10 appends it to the UI manager's auto list (the manager
// +0x3b0, count +0x3b8, 0x40 bytes each: the FGuid at +0, a ready byte at +0x10, the lifetime in s as a float at
// +0x14). The loading controller's tick 0x1424ea330 counts the lifetime down once ready and, below 0, runs its end fade
// 0x1424ea8f0 and drops the entry. The UI manager is the global 0x1470375a8 (its getter 0x1421343b0, which makes one
// when it is null, is never called here). online.saves' copy of online/lobby/loading.h's auto list facts. Read in
// Ghidra on build 26123051.
#pragma once

#include <cstdint>
#include <cstring>
#include <iterator>
#include <string>

#include "game/sbo.h"    // The client's zone and the reload's other sources
#include "game/slot.h"   // kSlots
#include "game/travel.h" // kInGame, kPlaying

namespace sbo::online_play {

// Why a request did nothing. off: sbo off. build: not the pinned build. fault: this part's latch. client: the client,
// the world or the names are not made. online: the save name does not read StellarBladeOnln. slot: no entered slot.
// flow, phase: not in game, not playing. warp: a warp is written (+0xa20). reload: SB's reload runs (+0x2f9c). zone:
// the client is in another zone than the asked one. source: the reload would take another source than the slot's
// file (+0x3fc8 or +0x2f9f set). game: SB's call returned 0.
// title: the flow is not the title's (+0xa00 not 1). load: a load is asked at the title (+0x86c). kept: SB kept its
// list at StartLobby (+0x5640 not 0), so it holds no Onln files.
// The kick's: at_title: the flow is the title's already. menu: SB's UI manager holds a waiting request (+0xc0). screen:
// SB shows a queued screen (+0xa0 -> +0x28). photo: photo mode is on. cutscene: the theater plays (the reload's too).
// pause: SB's may-pause check 0x141cd5e20 says no.
enum class Why : uint8_t {
  none, off, build, fault, client, online, slot, flow, phase, warp, reload, zone, source, game, title, load, kept,
  at_title, menu, screen, photo, cutscene, pause
};
inline const char *why_word(Why w) {
  static const char *const kWords[] = {"none",  "off",    "build",  "fault",    "client",   "online",
                                       "slot",  "flow",   "phase",  "warp",     "reload",   "zone",
                                       "source", "game",  "title",  "load",     "kept",     "at_title",
                                       "menu",  "screen", "photo",  "cutscene", "pause"};
  static_assert(std::size(kWords) == size_t(Why::pause) + 1);
  return size_t(w) < std::size(kWords) ? kWords[size_t(w)] : "?";
}

// What the game thread asks: SB's reload of the shell, SB's return to the title, the title's slot list read again, or
// the kick's return to the title.
enum class Op : uint8_t { reload, title, list, kick };
constexpr uint64_t kReturn = 0x141cda420;    // SB's return to the title (client, bool fade, float time).
constexpr uint64_t kSlotList = 0x141cd7310;  // SB's slot list read from the save files (client).
constexpr uint64_t kLoadMode = 0x86c;        // int32: the title's pending load, 0 for none (game/slot.h's kLoadMode).
constexpr uint64_t kListKept = 0x5640;       // int32: StartLobby reads the slot list again only when it is 0.
constexpr int32_t kTitleFlow = 1;            // +0xa00 at the title: StartLobby sets it.
constexpr float kReturnTime = -1.0f;         // 0x146750838, the game menu's value.
constexpr uint64_t kMayPause = 0x141cd5e20;  // SB's may-pause check (client, flag 0): bool, what 0x141fcaa50 asks.
constexpr uint64_t kUi = 0x48;               // Client +0x48: SB's UI manager, 0x141fcaa50's first argument.
constexpr uint64_t kUiAsked = 0xc0;          // int32 in the UI manager: a waiting request, 0 for none.
constexpr uint64_t kUiQueue = 0xa0;          // The UI manager's screen queue, run by its tick 0x141fc9660.
constexpr uint64_t kUiShown = 0x28;          // In that queue: the screen it shows, 0 for none.
constexpr uint64_t kKickWaitMs = 300000;     // The kick's return gives up after this long waiting.
constexpr uint64_t kCardSafetyMs = 120000;   // The card shown this long with no press: the return runs anyway.
constexpr wchar_t kCardTag[] = L"SBOSanctionCard"; // The card hold's pause tag, an FName of its own.
constexpr uint64_t kUiManager = 0x1470375a8; // The UI manager's global (0x1421343b0's).
constexpr size_t kAutoList = 0x3b0, kAutoCount = 0x3b8, kEntry = 0x40, kLife = 0x14; // Its auto list (see above).
constexpr int kMaxEntries = 64; // More means the count is not the list's: nothing touched.

// What the game thread read in the frame of the call (the client's offsets as sboxion.h names them).
struct Reads {
  bool ready = false, online = false;
  bool menu = false, screen = false, photo = false, may_pause = false; // The kick's.
  bool cutscene = false; // The kick's and the reload's.
  bool ended = false;    // The reload's: Ask's ended.
  int32_t slot = -1, flow = 0, phase = 0, load = 0, kept = 0;
  uint8_t warp = 0, reload = 0, source_a = 0, source_b = 0;
  uint64_t zone = 0;
};
// The first guard that fails, or Why::none. asked: the zone's FName from the request (index | number << 32).
inline Why guard(const Reads &r, uint64_t asked) {
  if (!r.ready)
    return Why::client;
  if (!asked || r.zone != asked)
    return Why::zone;
  if (!r.online)
    return Why::online;
  if (r.slot < 0 || r.slot >= slot::kSlots)
    return Why::slot;
  if (r.flow != travel::kInGame)
    return Why::flow;
  if (r.phase != travel::kPlaying)
    return Why::phase;
  if (r.warp)
    return Why::warp;
  if (r.reload)
    return Why::reload;
  if (r.source_a || r.source_b)
    return Why::source;
  if (r.cutscene && !r.ended) // The reload's only: the way home from a mission never cuts a film (story/escalation/).
    return Why::cutscene;
  return Why::none;
}
// That guard's reads on the worker, as play_game.inc's oplay_reload makes them on the game thread. read(address, out, n):
// false when the memory is unreadable; ready is false then. The theater is the caller's.
template <class Read> Reads worker_reads(uint64_t base, Read &&read, bool online) {
  Reads r;
  r.online = online;
  bool ok = true;
  const auto global = [&](uint64_t where) {
    uint64_t p = 0;
    ok = ok && read(base + (where - game::kImageBase), &p, sizeof p) && game::plausible(p);
    return p;
  };
  const uint64_t client = global(travel::kClientAt); // 0x1470373f8: the client.
  global(travel::kWorldAt), global(slot::kNames);    // 0x1470373d0 and 0x147037400: the world and the names.
  const auto field = [&](uint64_t offset, auto &out) { ok = ok && read(client + offset, &out, sizeof out); };
  field(slot::kEntered, r.slot);        // +0x54: the slot the game entered.
  field(travel::kFlow, r.flow);         // +0xa00: 2 in game.
  field(travel::kPhase, r.phase);       // +0xb9c: 0xe playing.
  field(travel::kWarp, r.warp);         // +0xa20: a warp is written.
  field(slot::kReloading, r.reload);    // +0x2f9c: SB's in-game reload under way.
  field(lobby::kNoReturnA, r.source_a); // +0x3fc8 and +0x2f9f: the reload's other sources.
  field(lobby::kNoReturnB, r.source_b);
  field(lobby::kZone, r.zone); // +0x68: the current zone's FName.
  r.ready = ok;
  return r;
}
// The list's guard: at the title (flow 1), with no load asked there, no reload under way and a list SB read at
// StartLobby.
inline Why list_guard(const Reads &r) {
  if (!r.ready)
    return Why::client;
  if (r.flow != kTitleFlow)
    return Why::title;
  if (r.load)
    return Why::load;
  if (r.reload)
    return Why::reload;
  if (r.kept)
    return Why::kept;
  return Why::none;
}

// The kick's guard: the Online save, not at the title yet, the UI reads made, in game and playing, no warp or reload,
// then what SB's game menu checks before it opens. No zone test. The two answers that end the hold come before every
// answer that waits: online needs no read, the flow is read as soon as the client is made.
inline Why kick_guard(const Reads &r) {
  if (!r.online)
    return Why::online;
  if (r.flow == kTitleFlow)
    return Why::at_title;
  if (!r.ready)
    return Why::client;
  if (r.flow != travel::kInGame)
    return Why::flow;
  if (r.phase != travel::kPlaying)
    return Why::phase;
  if (r.warp)
    return Why::warp;
  if (r.reload)
    return Why::reload;
  if (r.menu)
    return Why::menu;
  if (r.screen)
    return Why::screen;
  if (r.photo)
    return Why::photo;
  if (r.cutscene)
    return Why::cutscene;
  if (!r.may_pause)
    return Why::pause;
  return Why::none;
}
// Whether the game thread asks SB's may-pause check 0x141cd5e20 in this frame: only once every other kick guard
// passes. It looks up the player actor and calls into it, so never in a load, an unload, a warp or a reload.
inline bool asks_may_pause(Reads r) {
  r.may_pause = true;
  return kick_guard(r) == Why::none;
}
// Whether the kick's guard answer is a state the game leaves by itself: the game thread holds the ask.
inline bool waits(Why w) {
  return w == Why::client || w == Why::flow || w == Why::phase || w == Why::warp || w == Why::reload ||
         w == Why::menu || w == Why::screen || w == Why::photo || w == Why::cutscene || w == Why::pause;
}
// Whether the kick's hold, taken at since_ms, ends at now_ms with this guard answer.
inline bool kick_done(Why w, uint64_t since_ms, uint64_t now_ms) {
  return !waits(w) || now_ms - since_ms >= kKickWaitMs;
}

// The card hold's stage, for Lua's okick= line: none, wait (the guard holds the ask), shown (paused, the card shows).
enum class Hold : uint8_t { none, wait, shown };
inline const char *hold_word(Hold h) { return h == Hold::wait ? "wait" : h == Hold::shown ? "shown" : "none"; }
// Whether the shown card ends at now_ms: its button pressed, or kCardSafetyMs since it showed at shown_ms.
inline bool hold_ends(bool pressed, uint64_t shown_ms, uint64_t now_ms) {
  return pressed || now_ms - shown_ms >= kCardSafetyMs;
}

// A held kick on the game thread (play_game.inc keeps one). since: when its wait started, the kick taken, then the
// card's end, so the return after the card gets its own kKickWaitMs. shown: when the card showed, 0 while it does not.
// tag: the card's pause tag is in SB's set. done: the card ended, or the kick has none, so the return runs alone.
struct Held {
  uint64_t since = 0, shown = 0;
  bool tag = false, done = false;
};
// A kick taken at now_ms. card false: a realm join refused for a ban, whose card shows at the title with no pause.
inline Held taken(bool card, uint64_t now_ms) {
  Held h;
  h.since = now_ms, h.done = !card;
  return h;
}
// One frame of the held kick h. g: hold(online) runs the kick's guard and adds the card's tag once it passes
// (Why::none once the tag is in SB's set); call(online) runs the guard and SB's return; release() takes the tag out of
// SB's set and ends the dim (false while SB's tag registry or the player controller is not made: the tag stays in).
// The tag goes out before anything else and is tried again each frame until it is out, so it never stays in SB's set
// after the hold. off: sbo off, which ends the card with no return. pressed: the card's button for this kick. true:
// held to the next frame. false: the hold ends with why.
template <class G> bool step(Held &h, G &g, bool off, bool online, bool pressed, uint64_t now_ms, Why &why) {
  if (h.shown && (off || hold_ends(pressed, h.shown, now_ms)))
    h.shown = 0, h.done = true, h.since = now_ms;
  if (h.tag && !h.shown) {
    if (!g.release()) {
      why = off ? Why::off : Why::client;
      return true;
    }
    h.tag = false;
  }
  if (off) {
    why = Why::off;
    return false;
  }
  if (h.shown) {
    why = Why::none;
    return true;
  }
  if (h.done) {
    why = g.call(online);
  } else {
    why = g.hold(online);
    if (why == Why::none) {
      h.shown = now_ms ? now_ms : 1, h.tag = true;
      return true;
    }
  }
  return why != Why::none && !kick_done(why, h.since, now_ms);
}
// The okick= stage of the hold h, held to the next frame or not (goes).
inline Hold stage(bool goes, const Held &h) { return !goes ? Hold::none : h.shown ? Hold::shown : Hold::wait; }
// Whether the card's end is made once more after the part's fault: the tag in SB's set, or a fault that may have come
// inside its add (named: the card's FName was made; not done: the card's stage was not over). Removing a tag SB's set
// does not hold changes nothing there (0x1422b07b0).
inline bool fault_releases(const Held &h, bool named) { return h.tag || (named && !h.done); }
// Whether the game thread takes the reload, Back or list request asked (taken: the last it took). None while a kick is
// held, so no SB reload or return starts under the card's pause: the request runs once the hold ends.
inline bool takes(uint32_t asked, uint32_t taken_last, bool kick_held) { return asked != taken_last && !kick_held; }
// The dim's entry of FGuid guid among the n of the auto list at list gets lifetime 0: how many did, or -1 (nothing
// touched) for an n out of range.
inline int end_dim(uint8_t *list, int n, const uint32_t (&guid)[4]) {
  if (n < 0 || n > kMaxEntries)
    return -1;
  int ended = 0;
  for (int i = 0; i < n; ++i) {
    uint8_t *entry = list + size_t(i) * kEntry;
    if (std::memcmp(entry, guid, sizeof guid) != 0)
      continue;
    const float zero = 0.0f;
    std::memcpy(entry + kLife, &zero, sizeof zero);
    ++ended;
  }
  return ended;
}

// A request as the worker hands it over: its number, what it asks, the zone's FName and whether the save name read
// StellarBladeOnln at the ask. card (Op::kick): the card shows under the hold (bye kicked); false for the return alone.
// ended (Op::reload): SB's ending screen is over and held (story.replay's, through glue/steam.cpp). Its film stays
// paused in the theater, so a cutscene does not stop that reload.
struct Ask {
  uint32_t asks = 0;
  Op op = Op::reload;
  bool online = false, card = false, ended = false;
  uint64_t zone = 0;
};
// The answer to the last request handled, one word: asks 32-63, op 8-15, why 0-7.
struct Answer {
  uint32_t asks = 0;
  Op op = Op::reload;
  Why why = Why::none;
};
inline uint64_t pack(const Answer &a) { return uint64_t(a.asks) << 32 | uint64_t(a.op) << 8 | uint64_t(a.why); }
inline Answer unpack(uint64_t w) {
  Answer a;
  a.asks = uint32_t(w >> 32), a.op = Op((w >> 8) & 0xff), a.why = Why(w & 0xff);
  return a;
}
// The log line for an answer.
inline std::string describe(const Answer &a) {
  if (a.op == Op::kick)
    return a.why == Why::none ? "online kick: SB's return to the title started"
           : waits(a.why)     ? "online kick: no return to the title after " + std::to_string(kKickWaitMs / 1000) +
                                " s: " + why_word(a.why)
                              : std::string("online kick: no return to the title: ") + why_word(a.why);
  if (a.op == Op::title)
    return a.why == Why::none ? "online back: SB's return to the title started"
                              : std::string("online back: return refused ") + why_word(a.why);
  if (a.op == Op::list)
    return a.why == Why::none ? "online home: SB read the title's slot list again from her own saves"
                              : std::string("online home: slot list not read again: ") + why_word(a.why);
  return a.why == Why::none ? "online play: SB's reload of StellarBladeOnln00.sav started"
                            : std::string("online play: reload refused ") + why_word(a.why);
}

} // namespace sbo::online_play
