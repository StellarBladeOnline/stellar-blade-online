// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
#include "game/proc_memory.h"

#include <cassert>
#include <cstdio>
#include <cstring>

using namespace sbo::game;

int main() {
  char line[200];
  proc_memory_line(line, sizeof line, {13279, 12950, 2100, 32694, 9800, 9500});
  assert(std::strcmp(line, "memory: game 13279 MB working set, 12950 MB private; PC 2100 of 32694 MB free; video "
                           "9800 of 9500 MB") == 0);
  proc_memory_line(line, sizeof line, {5200, 5100, 20143, 32694, 0, 0}); // no DXGI adapter found
  assert(std::strstr(line, "video ? of ? MB"));
  std::puts("proc_memory_test ok");
}
