// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SB's Hair Salon page at Kasim (world/residents/salon.h), checked on the build machine (no Windows): the answer codes
// Lua reads, the plan for each state of the game and the numbers of build 26123051.
#include "world/residents/salon.h"

#include <cassert>
#include <cstdio>

using namespace sbo::salon;

int main() {
  // The codes sbo_salon_open hands Lua as its result count (world/residents/salon.lua's WORDS).
  static_assert(int(Open::opened) == 1 && int(Open::shown) == 2 && int(Open::locked) == 3 && int(Open::off) == 4);
  static_assert(kSalonType == 220 && kMenuType == 0x51 && kPending == 0xc0);
  // plan(playing, salon, menu, pending). In game with nothing open: SB's page is asked for.
  Plan p = plan(true, false, false, 0);
  assert(p.ask && p.answer == Open::opened);
  // Open already: a second press asks nothing.
  p = plan(true, true, false, 0);
  assert(!p.ask && p.answer == Open::shown);
  // The pause menu open, one of the manager's requests waiting, not playing (a map change, the title): nothing.
  p = plan(true, false, true, 0);
  assert(!p.ask && p.answer == Open::locked);
  for (int32_t pending = 1; pending <= 3; ++pending) {
    p = plan(true, false, false, pending);
    assert(!p.ask && p.answer == Open::locked);
  }
  p = plan(false, false, false, 0);
  assert(!p.ask && p.answer == Open::locked);
  std::puts("world_residents_salon_test ok");
  return 0;
}
