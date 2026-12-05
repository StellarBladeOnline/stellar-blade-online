// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// The Online save's pick (online/saves/pick.h): the hold and its release, the detour wanted through the load and in a
// world while the save name reads StellarBladeOnln, the title guard only at the title, coop off, the lines said once;
// the guard's rewrite of the title's load request.
#include "online/saves/pick.h"

#include <cassert>
#include <cstdio>

namespace op = coop::online_pick;

namespace {
bool has(const std::vector<std::string> &lines, const char *words) {
  for (const std::string &l : lines)
    if (l.find(words) != std::string::npos)
      return true;
  return false;
}
} // namespace

int main() {
  op::Pick p;
  op::Seen s;
  op::Wants w;
  s.pinned = true;
  s.title = true;
  // Nothing held, the player's own saves: nothing wanted, nothing said.
  assert(p.pass(s, w).empty() && !w.pick && !w.guard);
  // A hold refused off the pinned build or after coop off.
  s.pinned = false;
  assert(p.hold(true, s, "another build").find("refused: another build") != std::string::npos && !p.held());
  s.pinned = true;
  // The shell written, the name switched: held, armed, the title guarded.
  s.online = true;
  assert(p.hold(true, s, "").find("online pick held") != std::string::npos && p.held());
  std::vector<std::string> lines = p.pass(s, w);
  assert(w.pick && w.guard && has(lines, "armed") && has(lines, "guards the title"));
  assert(p.pass(s, w).empty()); // Each change said once.
  // Continue: the loading screen, then a world. The detour stays (the load's FUN_141cd98a0 and FUN_141c21d10 in a
  // zone of type 5 call the pick on the stale list); the guard stops.
  s.title = false;
  lines = p.pass(s, w);
  assert(w.pick && !w.guard && has(lines, "stops guarding"));
  s.world = true;
  assert(p.pass(s, w).empty() && w.pick && !w.guard);
  // The game thread's counts, each said when it changes.
  s.answered = 3;
  s.redirected = 1;
  lines = p.pass(s, w);
  assert(has(lines, "answered slot 0, StellarBladeOnln00.sav (3 calls)") && has(lines, "(1 times)"));
  assert(p.pass(s, w).empty());
  // "saves online off" while the name reads Onln: the pick stays.
  assert(p.hold(false, s, "").find("stays") != std::string::npos && p.pass(s, w).empty() && w.pick);
  // Back at the title (the name still Onln): guarded again.
  s.world = false;
  s.title = true;
  assert(has(p.pass(s, w), "guards the title") && w.guard);
  // A refusal and a fault: said once each.
  s.refused = true;
  s.fault = "online pick fault 0xc0000005 in SB+0x1: the detour and the title guard stop for this run";
  lines = p.pass(s, w);
  assert(lines.size() == 2 && has(lines, "refused for this run") && has(lines, "fault 0xc0000005"));
  assert(p.pass(s, w).empty());
  // coop off: everything released, said once.
  s.blocked = true;
  lines = p.pass(s, w);
  assert(!w.pick && !w.guard && has(lines, "released: coop off") && has(lines, "stops guarding") && !p.held());
  assert(p.pass(s, w).empty());

  // A hold before the switch reads back, then "saves online off" with the player's own saves: released.
  op::Pick q;
  op::Seen t;
  t.pinned = true;
  t.title = true;
  assert(q.hold(true, t, "").find("held") != std::string::npos);
  q.pass(t, w);
  assert(w.pick && !w.guard); // Held, the name not Onln: the detour, no guard.
  assert(q.hold(false, t, "").find("released") != std::string::npos);
  assert(q.pass(t, w).size() == 1 && !w.pick);

  // The guard's rewrite of client +0x86c, +0x868 and +0x870.
  int32_t mode = 2, slot = 0;
  uint8_t ng = 0;
  assert(!op::guard(mode, slot, ng) && mode == 2 && slot == 0); // Continue on the shell: left.
  slot = 3;
  assert(op::guard(mode, slot, ng) && mode == 2 && slot == 0); // Load Game of slot 3: slot 0.
  mode = 1, slot = 2, ng = 1;
  assert(op::guard(mode, slot, ng) && mode == 2 && slot == 0 && ng == 0); // New Game+: a load of slot 0.
  for (int32_t m : {0, 3}) {
    mode = m, slot = 4, ng = 1;
    assert(!op::guard(mode, slot, ng) && mode == m && slot == 4 && ng == 1); // None, test maps: left.
  }
  std::printf("pick_test ok\n");
  return 0;
}
