// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// game/proc_memory.h: the 60 s memory line of the native tick. The game's own memory, the PC's free RAM and the game's
// video memory, in MB. Added after the hard lock of 15 December (13.3 GB at the kill), whose log had no memory figure.
// A figure the system did not give is 0 and prints as "?".
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstdio>

namespace sbo::game {

struct ProcMemory {
  uint64_t working_set_mb = 0, private_mb = 0;  // K32GetProcessMemoryInfo
  uint64_t ram_free_mb = 0, ram_total_mb = 0;    // GlobalMemoryStatusEx
  uint64_t vram_used_mb = 0, vram_budget_mb = 0; // IDXGIAdapter3::QueryVideoMemoryInfo, local segment
};

inline void proc_memory_line(char *out, size_t size, const ProcMemory &m) {
  char f[6][24];
  const uint64_t v[6] = {m.working_set_mb, m.private_mb, m.ram_free_mb, m.ram_total_mb, m.vram_used_mb,
                         m.vram_budget_mb};
  for (int i = 0; i < 6; ++i) {
    if (v[i])
      std::snprintf(f[i], sizeof f[i], "%llu", static_cast<unsigned long long>(v[i]));
    else
      std::snprintf(f[i], sizeof f[i], "?");
  }
  std::snprintf(out, size, "memory: game %s MB working set, %s MB private; PC %s of %s MB free; video %s of %s MB",
                f[0], f[1], f[2], f[3], f[4], f[5]);
}

} // namespace sbo::game
