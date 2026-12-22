// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Outlands' copy of world/maps/sboxion/sboxion.h's way in (its enter guard, its answer word, its status line and its
// log line): outlands owns it; a fix here does not reach SBO Xion's. The way out is left out: the staff word warps
// back to SBO Xion through the same request.
// Outlands' warp (sbo outlands, world/maps/outlands/outlands.lua), the native half, free of Windows: the guards over
// the reads the game thread makes in the frame of the call, the answer word, sbo-status.txt's outlandswarp line and the
// log lines. world/maps/outlands/warp_game.inc makes the reads and the call on the game thread under its own SEH latch,
// warp_worker.inc takes Lua's request. tests/native/world/maps/outlands/outlands_test.cpp checks this file on the build
// machine.
//
// The way in is SB's URL warp 0x141cdfa50 (client, &URL, 0, &zone, &point, 1, 1, 0), as SBO Xion calls it: the point is
// None and the game thread writes the arrival location and rotation into the warp block right after the call. SB's
// arrival 0x141cde9b0 keeps the asked zone with no SBZoneVolume at the place only when its row's type is 5 (the
// compare at 0x141cdeb20).
// Two changes from SBO Xion's guard. Online only: the request passes on the Online save alone, never on a coop save
// (Coop stays the story coop) nor on the player's own saves. SBO's own zones: SBO Xion's guard refuses from any zone of
// type 3, 5 or 6, so it never leaves SBO Xion (type 5) by a warp. This guard takes a current zone of those types when
// its row's ID (+0x10) is one of SBO's own world zones (kOwnZones): SBO Xion's and Outlands' two. A warp inside
// Outlands and the staff's way back to SBO Xion go through it too.
//
// Addresses and offsets are for Stellar Blade's Steam build 26123051. Those shared with the SBO lobby and SBO Xion come
// from game/sbo.h, game/travel.h, game/slot.h and game/types.h; the ones below are this module's own.
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <iterator>
#include <string>

#include "game/slot.h"   // kSlots, Saves
#include "game/travel.h" // kInGame, kPlaying

namespace sbo::outlands {

// The warp block's arrival location (three floats: X, Y, Z) and rotation (three floats: pitch, yaw, roll) as client
// offsets. 0x141cdfa50 zeroes both, SB's zone warp 0x141cdfe70 fills both from its record, 0x141cde9b0 reads both.
constexpr size_t kWarpLocation = 0xa4c, kWarpRotation = 0xa58;
// The global SB's code compares an FName's index with to tell None (0x14bb73480, 0x141d01910): the point's FName the
// warp gets is this index with number 0.
constexpr uint64_t kNoneName = 0x147017b00;
// The worker reads EVE's life state for the status line's life= this often, once a warp was taken.
constexpr uint64_t kLifeMs = 250;
// A zone row of type 5, Zone_BossChallenge: the only type SB keeps as the arrival's zone with no SBZoneVolume at the
// place (0x141cde9b0 compares row +0x25 with 5 at 0x141cdeb20). SB's in-game save 0x141ce8050 queues nothing in such
// a zone.
constexpr uint8_t kBossChallenge = 5;
// A zone row's ID (SBZoneTableProperty's Id, a uint32 at +0x10: its property record 0x145e02d20 on build 26123051).
constexpr size_t kZoneId = 0x10;
// SBO's own world zones a warp may start from although their type is 5: Zone_SBO_Xion (world/maps/sboxion's row),
// Zone_SBO_Outlands_WL and Zone_SBO_Outlands_GD (outlands_rows.h).
constexpr uint32_t kOwnZones[] = {1000131u, 1000133u, 1000134u};
inline bool own_zone(uint32_t id) {
  for (uint32_t z : kOwnZones)
    if (z == id)
      return true;
  return false;
}

enum class Verb : uint8_t { none, enter };
inline const char *verb_word(Verb v) {
  static const char *const kWords[] = {"none", "enter"};
  return size_t(v) < std::size(kWords) ? kWords[size_t(v)] : "?";
}

// Why a request did nothing. off: sbo off. build: not the pinned build. fault: this part's latch. client: the client,
// the world, the tables or the names are not made yet. online: the game is not on the Online save. slot: no entered
// slot. flow, phase: not in game, not playing. warp, camp, reload: a warp is written, the death screen's camp request
// waits, SB's reload runs. nosave: client +0x100 is not 0. logic: our EVE is not in the world's actor map. theater: a
// cutscene or talk plays, or its read stopped. photo: SB's photo mode is active. inzone: the current zone is of type
// 3, 5 or 6 and none of SBO's own. bc: a Boss Challenge byte is set. zone: the asked zone has no row. type: the asked
// zone's row is not of type 5. world: that zone's world has no row. game: SB's call returned 0.
enum class Why : uint8_t {
  none, off, build, fault, client, online, slot, flow, phase, warp, camp, reload, nosave, logic, theater, photo,
  inzone, bc, zone, type, world, game
};
inline const char *why_word(Why w) {
  static const char *const kWords[] = {"none",  "off",    "build",  "fault",  "client",  "online", "slot",  "flow",
                                       "phase", "warp",   "camp",   "reload", "nosave",  "logic",  "theater",
                                       "photo", "inzone", "bc",     "zone",   "type",    "world",  "game"};
  static_assert(std::size(kWords) == size_t(Why::game) + 1);
  return size_t(w) < std::size(kWords) ? kWords[size_t(w)] : "?";
}

// What the game thread read in the frame of the call, as SBO Xion's guard reads it (world/maps/sboxion/sboxion.h),
// with online in place of coop (the worker's saves_now() at the ask is the Online save) and zone_id, the current
// zone's row +0x10 (0 with no row).
struct Reads {
  bool ready = false, online = false, logic = false, theater = false, photo = false;
  int32_t slot = -1, flow = 0, phase = 0, no_save = 0;
  uint8_t warp = 0, camp = 0, reload = 0, bc = 0, bc_preset = 0, zone_type = 0;
  uint32_t zone_id = 0;
  uint64_t zone = 0;
};
// What the enter step found of the asked zone: its row, that row's type and its world's row.
struct Target {
  bool zone_found = false, world_found = false;
  uint8_t zone_type = 0;
};

// The first guard of sbo outlands that fails, or Why::none. outlands_test.cpp holds one case for each guard.
inline Why enter_guard(const Reads &r, const Target &t) {
  if (!r.ready)
    return Why::client;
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
  if (r.camp)
    return Why::camp;
  if (r.reload)
    return Why::reload;
  if (r.no_save)
    return Why::nosave;
  if (!r.logic)
    return Why::logic;
  if (r.theater)
    return Why::theater;
  if (r.photo)
    return Why::photo;
  if ((r.zone_type == 3 || r.zone_type == 5 || r.zone_type == 6) && !own_zone(r.zone_id))
    return Why::inzone;
  if (r.bc || r.bc_preset)
    return Why::bc;
  if (!t.zone_found)
    return Why::zone;
  if (t.zone_type != kBossChallenge)
    return Why::type;
  if (!t.world_found)
    return Why::world;
  return Why::none;
}

// A request as the worker hands it to the game thread: its number, its verb, the zone's FName (index, number 0),
// whether the saves are the Online save, the place in whole centimetres and the yaw in whole degrees.
struct Ask {
  uint32_t asks = 0;
  Verb verb = Verb::none;
  bool online = false;
  uint64_t zone = 0;
  int32_t at[4] = {};
};
// The answer to the last request handled, one word for the worker: asks 32-63, verb 8-15, why 0-7.
struct Answer {
  uint32_t asks = 0;
  Verb verb = Verb::none;
  Why why = Why::none;
};
inline uint64_t pack(const Answer &a) { return uint64_t(a.asks) << 32 | uint64_t(a.verb) << 8 | uint64_t(a.why); }
inline Answer unpack(uint64_t w) {
  Answer a;
  a.asks = uint32_t(w >> 32), a.verb = Verb(w >> 8 & 0xff), a.why = Why(w & 0xff);
  return a;
}

// Whether a warp of this module was taken this game run: an accepted enter says yes, every other answer keeps was.
// The life read of the status line runs from then on (a map change ends no game run).
inline bool warped(bool was, const Answer &a) { return was || (a.asks && a.verb == Verb::enter && a.why == Why::none); }

// sbo-status.txt's outlandswarp line (world/maps/outlands/outlands.lua and recover.lua read it):
//   outlandswarp=off                                  (never asked this game run)
//   outlandswarp=entered asks=<a>[ life=<n>]          (the warp is written)
//   outlandswarp=refused asks=<a> verb=enter why=<word>[ life=<n>]
//   outlandswarp=fault asks=<a>[ life=<n>] where=<text, maybe with spaces>
// asks: the requests answered, so Lua tells a new answer from an old one. life: EVE's life state (FSBActor +0x2600,
// through game/types.h's fight::vitals), given as 0 or more only once warped() says yes and the read worked.
inline std::string status_line(uint64_t word, bool faulted, const std::string &where, int32_t life = -1) {
  const Answer a = unpack(word);
  const std::string asks = " asks=" + std::to_string(a.asks);
  const std::string alive = life >= 0 ? " life=" + std::to_string(life) : std::string();
  if (faulted)
    return "outlandswarp=fault" + asks + alive + " where=" + where;
  if (!a.asks)
    return "outlandswarp=off";
  if (a.why != Why::none)
    return "outlandswarp=refused" + asks + " verb=" + verb_word(a.verb) + " why=" + why_word(a.why) + alive;
  return "outlandswarp=entered" + asks + alive;
}

// What the step read of SB's save manager for the log: its queue's count (+0x50) and the time of SB's last save
// (+0x60).
struct Saves {
  uint32_t queue = 0;
  uint64_t last = 0;
};
// The log line for an answer (sbo-link.log and, through Lua, UE4SS.log).
inline std::string describe(const Answer &a, const Ask &ask, const Target &t, const Saves &s) {
  const std::string head = std::string("outlands ") + verb_word(a.verb) + ": ";
  if (a.why != Why::none && a.why != Why::game)
    return head + "refused " + why_word(a.why);
  char text[240];
  std::snprintf(text, sizeof text, "zone row found, type %u, world row found, call %d, to (%d, %d, %d) yaw %d, "
                                   "queue %u, last save %llu",
                unsigned(t.zone_type), a.why == Why::none ? 1 : 0, ask.at[0], ask.at[1], ask.at[2], ask.at[3],
                s.queue, static_cast<unsigned long long>(s.last));
  return head + text;
}

} // namespace sbo::outlands
