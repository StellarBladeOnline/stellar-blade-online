// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// sbo character probe live's line (characters/probe.h) on the build machine: the batch's first EquipmentTable row;
// a row whose vtable and +0x20 entry are the static reads rebased says same twice; another vtable or entry says
// differs; no row from SB's lookup, or a failed read, says unread.
#include "characters/probe.h"
#include <cassert>
#include <cstdio>
#include <cstring>
#include <map>
#include <string>
using namespace sbo::charprobe;
int main() {
  assert(std::string(first_row()) == "SBOChar_tachy");
  const uint64_t base = 0x7ff600000000, row = 0x2000000;
  const uint64_t vtable = base + (kRowVtable - sbo::game::kImageBase), init = base + (kRowInit - sbo::game::kImageBase);
  std::map<uint64_t, uint64_t> memory{{row, vtable}, {vtable + 0x20, init}};
  bool fail = false;
  auto read = [&](uint64_t at, void *out, size_t n) {
    auto it = memory.find(at);
    if (fail || n != 8 || it == memory.end())
      return false;
    std::memcpy(out, &it->second, 8);
    return true;
  };
  std::string s = line(base, "SBOChar_tachy", row, read);
  char want[400];
  std::snprintf(want, sizeof want,
                "characters probe live: EquipmentTable row SBOChar_tachy at 0x2000000: vtable 0x%llx, static "
                "0x145de13f8 rebased 0x%llx, same; its +0x20 0x%llx, static 0x140e333c0 rebased 0x%llx, same",
                static_cast<unsigned long long>(vtable), static_cast<unsigned long long>(vtable),
                static_cast<unsigned long long>(init), static_cast<unsigned long long>(init));
  assert(s == want);
  memory[vtable + 0x20] = init + 0x10;
  s = line(base, "SBOChar_tachy", row, read);
  assert(s.find(", same; its +0x20") != std::string::npos && s.size() > 8 && s.compare(s.size() - 9, 9, ", differs") == 0);
  memory[row] = vtable + 8;
  memory[vtable + 8 + 0x20] = init;
  s = line(base, "SBOChar_tachy", row, read);
  assert(s.find(", differs; its +0x20") != std::string::npos && s.compare(s.size() - 6, 6, ", same") == 0);
  assert(line(base, "SBOChar_tachy", 0, read) ==
         "characters probe live: EquipmentTable row SBOChar_tachy unread (SB's lookup found none)");
  fail = true;
  assert(line(base, "SBOChar_tachy", row, read) ==
         "characters probe live: EquipmentTable row SBOChar_tachy unread (a read failed)");
  std::puts("characters_probe_test: ok");
}
