// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Online save's reload from the Online map (online/saves/play.h): one case for each guard in its order, the answer
// word both ways and the log lines.
#include "online/saves/play.h"

#include <cassert>
#include <cstdio>

namespace op = sbo::online_play;

int main() {
  op::Reads r;
  r.ready = true, r.online = true, r.slot = 0, r.flow = sbo::travel::kInGame, r.phase = sbo::travel::kPlaying;
  r.zone = 0x1234;
  assert(op::guard(r, 0x1234) == op::Why::none);
  // Each guard, the ones before it passing.
  const struct {
    void (*set)(op::Reads &);
    op::Why why;
  } kCases[] = {
      {[](op::Reads &x) { x.ready = false; }, op::Why::client},
      {[](op::Reads &x) { x.zone = 0x99; }, op::Why::zone},
      {[](op::Reads &x) { x.online = false; }, op::Why::online},
      {[](op::Reads &x) { x.slot = -1; }, op::Why::slot},
      {[](op::Reads &x) { x.slot = sbo::slot::kSlots; }, op::Why::slot},
      {[](op::Reads &x) { x.flow = 1; }, op::Why::flow},
      {[](op::Reads &x) { x.phase = 1; }, op::Why::phase},
      {[](op::Reads &x) { x.warp = 1; }, op::Why::warp},
      {[](op::Reads &x) { x.reload = 1; }, op::Why::reload},
      {[](op::Reads &x) { x.source_a = 1; }, op::Why::source},
      {[](op::Reads &x) { x.source_b = 1; }, op::Why::source},
  };
  for (const auto &c : kCases) {
    op::Reads x = r;
    c.set(x);
    assert(op::guard(x, 0x1234) == c.why);
  }
  assert(op::guard(r, 0) == op::Why::zone); // No zone asked: never the client's None.
  // The answer word, both ways.
  op::Answer a;
  a.asks = 7, a.why = op::Why::source;
  const op::Answer b = op::unpack(op::pack(a));
  assert(b.asks == 7 && b.why == op::Why::source);
  assert(op::describe(b) == "online play: reload refused source");
  a.why = op::Why::none;
  assert(op::describe(a) == "online play: SB's reload of StellarBladeOnln00.sav started");
  assert(std::string(op::why_word(op::Why::game)) == "game" && std::string(op::why_word(op::Why(200))) == "?");
  std::printf("online_play_test ok\n");
  return 0;
}
