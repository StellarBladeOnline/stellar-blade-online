// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SP's aggro order (online/modes/sp/aggro_rows.h): the effect row with its flag, its hold, its type filter, no stat
// change and the template's StatType left alone (without a stat the game never sends the flag), then the zone event row
// that puts it on every RL_Mob with EVE as the constructor.
#include "online/modes/sp/aggro_rows.h"

#include <cassert>
#include <cstdio>
#include <cstring>

using namespace sbo::lion;

namespace {
// The one patch of row r at offset at, or null.
const Patch *patch(const Row &r, size_t at) {
  const Patch *found = nullptr;
  for (size_t i = r.first; i < size_t(r.first) + r.count; ++i)
    if (kSpaggroPatches[i].at == at) {
      assert(!found);
      found = &kSpaggroPatches[i];
    }
  return found;
}
bool number(const Row &r, size_t at, Kind kind, float value) {
  const Patch *p = patch(r, at);
  return p && p->kind == kind && p->f == value;
}
bool name(const Row &r, size_t at, const char *text) {
  const Patch *p = patch(r, at);
  return p && p->kind == Kind::name && !std::strcmp(p->text, text);
}
} // namespace

int main() {
  assert(!std::strcmp(kSpaggro.word, "spaggro") && kSpaggro.count == 2 && kSpaggroRows == 2);
  assert(sizeof kSpaggroPatches / sizeof kSpaggroPatches[0] == 11);
  const Row &e = kSpaggroRecipe[0], &a = kSpaggroRecipe[1];
  assert(e.table == Table::effect && !std::strcmp(e.name, "RL_E_Aggro") && e.id == 9105001 && e.first == 0 &&
         e.count == 7 && !std::strcmp(e.donor, "T_Buff_CharacterPhysicAttackPower_StaticPercentRate"));
  assert(name(e, 0x014, "RL_E_Aggro") && number(e, 0x068, Kind::u8, 3) && number(e, 0x174, Kind::f32, 0) &&
         number(e, 0x192, Kind::u8, 0) && number(e, 0x19c, Kind::f32, 3) && number(e, 0x2c8, Kind::u8, 44) &&
         number(e, 0x401, Kind::u8, 1));
  assert(!patch(e, 0x164)); // StatType stays the template's PhysicAttackPowerRate.
  assert(a.table == Table::aeffect && !std::strcmp(a.name, "RL_AE_Aggro") && a.id == 9105001 && a.first == 7 &&
         a.count == 4 && !std::strcmp(a.donor, "AYL_01_E_ActorEff_009"));
  assert(name(a, 0x14, e.name) && number(a, 0x1c, Kind::u8, 1) && name(a, 0x20, "RL_Mob") &&
         number(a, 0x38, Kind::u8, 1));
  std::puts("aggro_rows_test ok");
}
