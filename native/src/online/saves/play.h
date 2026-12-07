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
//
// Two more asks go the same way. "saves online back <zone>" (Back on the Online map's list) calls SB's return to the
// title 0x141cda420 (client, 1, -1.0f) behind the same guard, as SB's game menu's Quit to Title 0x141f08320 calls it
// (DL 1, XMM2 from 0x146750838). That caller first runs 0x141cf4080 with its popup's byte, a UI flag the call makes no
// use of: not copied. 0x141cda420 clears the pending load (+0x868 = -1, +0x86c = 0), unloads the zone (0x141cdb310),
// sets the target game step 3 and fades out. StartLobby 0x141cca410 then rebuilds the title's slot list
// 0x141cd7310 (client) only when +0x5640 is 0. It sets the flow +0xa00 to 1. The list it builds names the files of
// the save name read then: StellarBladeOnln. Once the name is back (online/saves/request.h's pass), the "list" ask
// calls 0x141cd7310 (client) again at the title, under StartLobby's own condition, so Continue and Load Game see her
// own saves. 0x141cd7310 empties the list (+0xa08) and reads each save file again. Read in Ghidra on build 26123051.
#pragma once

#include <cstdint>
#include <iterator>
#include <string>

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
enum class Why : uint8_t {
  none, off, build, fault, client, online, slot, flow, phase, warp, reload, zone, source, game, title, load, kept
};
inline const char *why_word(Why w) {
  static const char *const kWords[] = {"none",  "off",   "build", "fault",  "client", "online",
                                       "slot",  "flow",  "phase", "warp",   "reload", "zone",
                                       "source", "game", "title", "load",   "kept"};
  static_assert(std::size(kWords) == size_t(Why::kept) + 1);
  return size_t(w) < std::size(kWords) ? kWords[size_t(w)] : "?";
}

// What the game thread asks: SB's reload of the shell, SB's return to the title, or the title's slot list read again.
enum class Op : uint8_t { reload, title, list };
constexpr uint64_t kReturn = 0x141cda420;    // SB's return to the title (client, bool fade, float time).
constexpr uint64_t kSlotList = 0x141cd7310;  // SB's slot list read from the save files (client).
constexpr uint64_t kLoadMode = 0x86c;        // int32: the title's pending load, 0 for none (game/slot.h's kLoadMode).
constexpr uint64_t kListKept = 0x5640;       // int32: StartLobby reads the slot list again only when it is 0.
constexpr int32_t kTitleFlow = 1;            // +0xa00 at the title: StartLobby sets it.
constexpr float kReturnTime = -1.0f;         // 0x146750838, the game menu's value.

// What the game thread read in the frame of the call (the client's offsets as sboxion.h names them).
struct Reads {
  bool ready = false, online = false;
  int32_t slot = -1, flow = 0, phase = 0, load = 0, kept = 0;
  uint8_t warp = 0, reload = 0, source_a = 0, source_b = 0;
  uint64_t zone = 0;
};
// The first guard that fails, or Why::none. asked: the zone's FName from the request (index, number 0).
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
  return Why::none;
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

// A request as the worker hands it over: its number, what it asks, the zone's FName and whether the save name read
// StellarBladeOnln at the ask.
struct Ask {
  uint32_t asks = 0;
  Op op = Op::reload;
  bool online = false;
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
