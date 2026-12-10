// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// story/together/hold.h: the shared quests' pause hold on the host. SB's world pause holds her step. So does an SB
// menu held while the world runs on (no_pause), which sets no world pause.
#include "story/together/hold.h"

#include <cassert>
#include <cstdio>
#include <cstring>

using sbo::together::pause_hold;

int main() {
  const char *paused = "the game paused (a menu or photo mode)";
  assert(pause_hold(true, false, false) == nullptr);
  assert(std::strcmp(pause_hold(true, true, false), paused) == 0);
  assert(std::strcmp(pause_hold(true, false, true), paused) == 0); // A held SB menu with the world running.
  assert(std::strcmp(pause_hold(true, true, true), paused) == 0);
  assert(std::strcmp(pause_hold(false, false, true), "out of game") == 0);
  assert(std::strcmp(pause_hold(false, false, false), "out of game") == 0);
  std::puts("story/together hold_test ok");
  return 0;
}
