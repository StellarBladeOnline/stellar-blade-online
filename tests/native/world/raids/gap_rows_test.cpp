// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The gap rule's rows (world/raids/gap_rows.h) as the game would hold them: what the shipped template holds, then each
// row's patches. The three rows of a gap have three different Flags, none of them None or the template's TestBuff, or
// the game would end all but the last (0x141ba7560). The rows of one stat share theirs. Each stat, calculation, value
// and life time is the design's.
#include "world/raids/gap_rows.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <string>

using namespace sbo::lion;

namespace {
// The fields read here (offsets: gap_rows.h), with what the shipped template holds (build 26123051's dump).
struct Held {
  std::string flag = "TestBuff";
  int stat = 28, calc = 0;
  float value = 0.5f, life = 30;
};
Held held(const Row &r) {
  assert(r.table == Table::effect && !std::strcmp(r.donor, "T_Buff_CharacterPhysicAttackPower_StaticPercentRate"));
  Held h;
  for (size_t i = r.first; i < size_t(r.first) + r.count; ++i) {
    const Patch &p = kRaidgapPatches[i];
    const Held before = h;
    switch (p.at) {
    case 0x014: assert(p.kind == Kind::name); h.flag = p.text; break;
    case 0x164: assert(p.kind == Kind::u8); h.stat = int(p.f); break;
    case 0x170: assert(p.kind == Kind::u8); h.calc = int(p.f); break;
    case 0x174: assert(p.kind == Kind::f32); h.value = p.f; break;
    case 0x19c: assert(p.kind == Kind::f32); h.life = p.f; break;
    default: assert(!"a field no row of the gap rule may write");
    }
    // Each patch changes something, so reading it back proves it landed (zones/gap_rows.lua).
    assert(h.flag != before.flag || h.stat != before.stat || h.calc != before.calc || h.value != before.value ||
           h.life != before.life);
  }
  return h;
}
} // namespace

int main() {
  assert(kRaidgapRows == 6 && !std::strcmp(kRaidgap.word, "raidgap") && kRaidgap.count == 6);
  const struct {
    const char *name;
    int stat, calc;
    float value;
  } kWant[6] = {{"SBORaid_Take1", 71, 7, -50},    {"SBORaid_Melee1", 28, 0, -0.25f}, {"SBORaid_Range1", 31, 0, -0.25f},
                {"SBORaid_Take2", 71, 7, -500},   {"SBORaid_Melee2", 28, 0, -0.5f},  {"SBORaid_Range2", 31, 0, -0.5f}};
  Held h[6];
  size_t patches = 0;
  for (size_t i = 0; i < 6; ++i) {
    const Row &r = kRaidgapRecipe[i];
    h[i] = held(r);
    assert(r.first == patches); // Every patch belongs to one row.
    patches += r.count;
    assert(r.id == 9103001 + i && !std::strcmp(r.name, kWant[i].name));
    assert(h[i].stat == kWant[i].stat && h[i].calc == kWant[i].calc && h[i].value == kWant[i].value && h[i].life == 4);
    assert(h[i].flag != "None" && h[i].flag != "TestBuff" && !h[i].flag.empty());
  }
  assert(patches == sizeof kRaidgapPatches / sizeof kRaidgapPatches[0]);
  for (size_t gap = 0; gap < 6; gap += 3)
    assert(h[gap].flag != h[gap + 1].flag && h[gap].flag != h[gap + 2].flag && h[gap + 1].flag != h[gap + 2].flag);
  for (size_t i = 0; i < 3; ++i)
    assert(h[i].flag == h[i + 3].flag && h[i].stat == h[i + 3].stat);
  std::puts("gap_rows_test ok");
}
