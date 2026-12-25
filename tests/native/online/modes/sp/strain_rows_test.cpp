// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SP's strain effects (online/modes/sp/strain_rows.h): every patched field of the 39 rows, a Flag of its own for
// each stat (a shared one would end the others), a life of at most 2.5 s for each that is given again and every patch
// used once.
#include "online/modes/sp/strain_rows.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <set>
#include <string>

using namespace sbo::lion;

namespace {
// The one patch of row r at offset at, or null.
const Patch *patch(const Row &r, size_t at) {
  const Patch *found = nullptr;
  for (size_t i = r.first; i < size_t(r.first) + r.count; ++i)
    if (kStrainsPatches[i].at == at) {
      assert(!found);
      found = &kStrainsPatches[i];
    }
  return found;
}
bool number(const Row &r, size_t at, Kind kind, float value) {
  const Patch *p = patch(r, at);
  return p && p->kind == kind && p->f == value;
}
bool text(const Row &r, size_t at, Kind kind, const char *value) {
  const Patch *p = patch(r, at);
  return p && p->kind == kind && !std::strcmp(p->text, value);
}
bool row(const Row &r, const char *name, const char *donor, uint32_t id, size_t count) {
  return r.table == Table::effect && !std::strcmp(r.name, name) && !std::strcmp(r.donor, donor) && r.id == id &&
         r.count == count;
}
constexpr size_t kFlag = 0x14, kAttribute = 0x50, kStat = 0x164, kValue = 0x174, kOverlap = 0x193, kLifeType = 0x198, kLifeTime = 0x19c,
                 kDelay = 0x1a0, kTargets = 0x428;
} // namespace

int main() {
  assert(!std::strcmp(kStrains.word, "strains") && kStrains.count == 39 && kStrainsRows == 39);
  const Row &frost = kStrainsRecipe[0], &hit = kStrainsRecipe[1], &rage = kStrainsRecipe[2], &hp = kStrainsRecipe[3],
            &shield = kStrainsRecipe[4], &range = kStrainsRecipe[5], &third = kStrainsRecipe[6];
  assert(row(frost, "SBOStrain_Frost", "T_Buff_CharacterMoveSpeedRate_StaticPercentRate", 9104001, 4));
  assert(number(frost, kValue, Kind::f32, -30) && number(frost, kLifeTime, Kind::f32, 2) &&
         number(frost, kOverlap, Kind::u8, 1)); // The template adds up: two hits would slow by half.
  assert(row(hit, "SBOStrain_FrostHit", "BlockShieldRegenWhenAttack", 9104002, 5));
  assert(text(hit, kTargets, Kind::names, frost.name) && number(hit, kLifeType, Kind::u8, 2) &&
         number(hit, kOverlap, Kind::u8, 1) && number(hit, kDelay, Kind::f32, 0) && !patch(hit, kStat));
  const char *const attack = "T_Buff_CharacterPhysicAttackPower_StaticPercentRate"; // Its value: +0.5.
  assert(row(rage, "SBOStrain_Rage", attack, 9104003, 2) && !patch(rage, kStat) && !patch(rage, kValue));
  assert(row(range, "SBOStrain_RageRange", attack, 9104007, 3) && number(range, kStat, Kind::u8, 31));
  assert(row(hp, "SBOStrain_GuardHP", "FinalHPDamageReduceRate090_Infinite", 9104004, 5));
  assert(row(shield, "SBOStrain_GuardShield", "FinalShieldDamageReduceRate090_Infinite", 9104005, 5));
  for (const Row *r : {&hp, &shield})
    assert(number(*r, kValue, Kind::f32, 60) && number(*r, kLifeType, Kind::u8, 2) &&
           number(*r, kOverlap, Kind::u8, 1));
  // A Splitter's copy keeps a third. It acts once: its template's LifeTime 0 stays.
  assert(row(third, "SBOStrain_Third", "HPPercentRateDamage70", 9104006, 2) &&
         number(third, kValue, Kind::f32, -66.667f));
  const Patch *attribute = patch(third, kAttribute);
  assert(attribute && attribute->kind == Kind::u8 && attribute->f == 0);
  std::set<std::string> flags;
  size_t next = 0;
  for (const Row &r : kStrainsRecipe) {
    assert(r.first == next);
    next += r.count;
    if (&r == &third)
      continue;
    if (&r > &third) { // A Revenant's strike: the row's number is its SP_Mob row's.
      const size_t n = size_t(&r - &third) + 1;
      char name[24];
      std::snprintf(name, sizeof name, "SBOStrain_Swing%02zu", n);
      assert(row(r, name, "M_Scarlet_CounterLinkStart", uint32_t(9104010 + n), 1));
      const Patch *skill = patch(r, 0x300);
      assert(skill && skill->kind == Kind::string && !std::strncmp(skill->text, "M_", 2));
      continue;
    }
    const Patch *life = patch(r, kLifeTime);
    assert(life && life->f > 0 && life->f <= 2.5f);
    if (const Patch *flag = patch(r, kFlag))
      assert(flag->kind == Kind::name && flags.insert(flag->text).second);
    else
      assert(&r == &hit); // No stat, so it ends nothing but itself.
  }
  assert(flags.size() == 5 && next == sizeof kStrainsPatches / sizeof kStrainsPatches[0]);
  std::puts("strain_rows_test ok");
}
