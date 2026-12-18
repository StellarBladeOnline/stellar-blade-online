// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Outlands' guard, answer word, status line and log line (world/maps/outlands/outlands.h). Each guard has one case:
// reads that pass every guard, with the one field of that guard changed, give that guard's word. Then SBO's own zones,
// the warped flag and the status line's life word.
#include "world/maps/outlands/outlands.h"

#include <cassert>
#include <cstdio>

using namespace sbo::outlands;

namespace {
// EVE on the Online save, in game and playing, in SBO Xion (type 5, its row's ID 1000131), nothing under way.
Reads in_xion() {
  Reads r;
  r.ready = r.online = r.logic = true;
  r.slot = 0, r.flow = sbo::travel::kInGame, r.phase = sbo::travel::kPlaying;
  r.zone = 0x777, r.zone_type = 5, r.zone_id = 1000131;
  return r;
}
Target found() {
  Target t;
  t.zone_found = t.world_found = true, t.zone_type = 5;
  return t;
}
template <class Change> Why enter_with(Change change) {
  Reads r = in_xion();
  Target t = found();
  change(r, t);
  return enter_guard(r, t);
}
} // namespace

int main() {
  // sbo outlands: every guard passes, then each guard alone.
  assert(enter_guard(in_xion(), found()) == Why::none);
  assert(enter_with([](Reads &r, Target &) { r.ready = false; }) == Why::client);
  assert(enter_with([](Reads &r, Target &) { r.online = false; }) == Why::online); // A coop save or the player's own.
  assert(enter_with([](Reads &r, Target &) { r.slot = -1; }) == Why::slot);
  assert(enter_with([](Reads &r, Target &) { r.slot = sbo::slot::kSlots; }) == Why::slot);
  assert(enter_with([](Reads &r, Target &) { r.flow = 1; }) == Why::flow);
  assert(enter_with([](Reads &r, Target &) { r.phase = 0xd; }) == Why::phase);
  assert(enter_with([](Reads &r, Target &) { r.warp = 1; }) == Why::warp);
  assert(enter_with([](Reads &r, Target &) { r.camp = 1; }) == Why::camp);
  assert(enter_with([](Reads &r, Target &) { r.reload = 1; }) == Why::reload);
  assert(enter_with([](Reads &r, Target &) { r.no_save = 2; }) == Why::nosave);
  assert(enter_with([](Reads &r, Target &) { r.logic = false; }) == Why::logic);
  assert(enter_with([](Reads &r, Target &) { r.theater = true; }) == Why::theater);
  assert(enter_with([](Reads &r, Target &) { r.photo = true; }) == Why::photo);
  assert(enter_with([](Reads &r, Target &) { r.bc = 1; }) == Why::bc);
  assert(enter_with([](Reads &r, Target &) { r.bc_preset = 1; }) == Why::bc);
  assert(enter_with([](Reads &, Target &t) { t.zone_found = false; }) == Why::zone);
  assert(enter_with([](Reads &, Target &t) { t.zone_type = 1; }) == Why::type);
  assert(enter_with([](Reads &, Target &t) { t.world_found = false; }) == Why::world);

  // SBO's own zones: a current zone of type 3, 5 or 6 passes only with SBO Xion's or Outlands' row ID. Any other
  // zone of those types (an SB Boss Challenge, a hall, the Online map, SB's NIKKE stages) is refused, as SBO Xion's
  // guard refuses them; every other type passes whatever its ID.
  for (uint32_t id : {1000131u, 1000133u, 1000134u})
    for (uint8_t type : {uint8_t(3), uint8_t(5), uint8_t(6)})
      assert(enter_with([id, type](Reads &r, Target &) { r.zone_type = type, r.zone_id = id; }) == Why::none);
  for (uint32_t id : {0u, 1410u, 1000121u, 1000132u, 1000135u, 3191u})
    for (uint8_t type : {uint8_t(3), uint8_t(5), uint8_t(6)})
      assert(enter_with([id, type](Reads &r, Target &) { r.zone_type = type, r.zone_id = id; }) == Why::inzone);
  for (uint8_t type : {uint8_t(0), uint8_t(1), uint8_t(2), uint8_t(4)})
    assert(enter_with([type](Reads &r, Target &) { r.zone_type = type, r.zone_id = 1410; }) == Why::none);

  // The answer word round-trips.
  Answer a;
  a.asks = 0xfffffffe, a.verb = Verb::enter, a.why = Why::game;
  const Answer b = unpack(pack(a));
  assert(b.asks == a.asks && b.verb == Verb::enter && b.why == Why::game);

  // The status line: off until a request, then the last answer; the fault with where.
  assert(status_line(0, false, "") == "outlandswarp=off");
  a = Answer(), a.asks = 3, a.verb = Verb::enter;
  assert(status_line(pack(a), false, "") == "outlandswarp=entered asks=3");
  a.asks = 4, a.why = Why::online;
  assert(status_line(pack(a), false, "") == "outlandswarp=refused asks=4 verb=enter why=online");
  assert(status_line(pack(a), true, "x y") == "outlandswarp=fault asks=4 where=x y");

  // Warped by the answers: an accepted enter says yes. Yes then stays; nothing else says yes.
  Answer w;
  assert(!warped(false, w) && warped(true, w)); // No request yet.
  w.asks = 1, w.verb = Verb::enter;
  assert(warped(false, w));
  w.why = Why::photo;
  assert(!warped(false, w) && warped(true, w)); // A refused enter.
  w.why = Why::game;
  assert(!warped(false, w)); // SB's warp returned 0.

  // The life word: on the entered, refused and fault forms when it read (0 or more), before where=. Never on off.
  assert(status_line(0, false, "", 1) == "outlandswarp=off");
  a = Answer(), a.asks = 3, a.verb = Verb::enter;
  assert(status_line(pack(a), false, "", 1) == "outlandswarp=entered asks=3 life=1");
  assert(status_line(pack(a), false, "", 3) == "outlandswarp=entered asks=3 life=3");
  assert(status_line(pack(a), false, "", -1) == "outlandswarp=entered asks=3");
  a.asks = 4, a.why = Why::camp;
  assert(status_line(pack(a), false, "", 3) == "outlandswarp=refused asks=4 verb=enter why=camp life=3");
  assert(status_line(pack(a), true, "x y", 1) == "outlandswarp=fault asks=4 life=1 where=x y");

  // The log lines.
  Ask ask;
  ask.at[0] = 13150, ask.at[1] = 12276, ask.at[2] = 113, ask.at[3] = -10;
  Saves s;
  s.queue = 0, s.last = 638990000000000000ull;
  a = Answer(), a.asks = 1, a.verb = Verb::enter;
  assert(describe(a, ask, found(), s) == "outlands enter: zone row found, type 5, world row found, call 1, to (13150, "
                                         "12276, 113) yaw -10, queue 0, last save 638990000000000000");
  a.why = Why::game;
  assert(describe(a, ask, found(), s) == "outlands enter: zone row found, type 5, world row found, call 0, to (13150, "
                                         "12276, 113) yaw -10, queue 0, last save 638990000000000000");
  a.why = Why::inzone;
  assert(describe(a, ask, Target(), s) == "outlands enter: refused inzone");

  std::puts("outlands_test: ok");
  return 0;
}
