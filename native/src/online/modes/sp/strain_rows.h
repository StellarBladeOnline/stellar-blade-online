// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Written by hand. mod/.../online/modes/sp/rows/strains.lua lists the same rows for the read-back.
// The effects of Survival Protocol's strains (batch kStrains): seven EffectTable rows. Third acts once. The others are
// short and given again by SP's main.lua (rlStrainEach) while their source lives. So nothing has to take one off. A
// batch of its own: a refused one leaves SP's runs alone.
//
// - Frost: on EVE from a Rusher's hit. MoveSpeedRate -30 percent for 2 s, EVE's own movement only.
// - FrostHit: on a Rusher. Its ConditionChainType HitTarget starts Frost on whom its hit lands. 0x141baf7a0 runs the
//   chain only at the hit result 1 (0x141bb5900 compares row +0x414 with it).
// - Rage and RageRange: on a Brute at half health. +0.5 on its melee and its ranged attack rate.
// - GuardHP and GuardShield: on the enemies a Juggernaut protects. 60 percent less HP and shield damage.
// - Third: once on a Splitter's copy. StaticPercentRate takes the value times the HP at that moment times 0.01
//   (0x141bcf496 to 0x141bcf4ac), so a third is left. The template is Physic. 0x141bc6af0 refuses a row with an
//   attribute while the target takes no hit, so this one has none.
//
// The templates are shipped rows of build 26123051, read in its table dump. T_Buff_CharacterMoveSpeedRate_
// StaticPercentRate (9900092): MoveSpeedRate, StaticPercentRate (percent of the stat as it is), bStatRestore, Overlap
// Overlap. BlockShieldRegenWhenAttack (2002101): HitTarget chain, Infinite, Unique, 0.1 s start delay, no stat.
// T_Buff_CharacterPhysicAttackPower_StaticPercentRate (9900106): see world/raids/gap_rows.h.
// FinalHPDamageReduceRate090_Infinite (1000303) and FinalShieldDamageReduceRate090_Infinite (1001103): StaticPercent
// 90, Infinite, Unique, bStatRestore. HPPercentRateDamage70 (1000209): HP, StaticPercentRate -70, no bStatRestore,
// Overlap Overlap, IndependentTime, LifeTime 0, no Flag.
//
// One Flag a stat: an effect that starts with Overlap Change ends every running effect with the same row ID or the
// same Flag (0x141ba7560). So a renewal takes the place of the one before it and the rows never end each other.
//
// IDs 9104001 to 9104007 are free in the shipped table. An SB update that takes one refuses the batch
// (Why::id). Offsets read in Ghidra on build 26123051 from the property params of SBEffectTableProperty
// (FStructParams 0x146db3b10, 0x588 bytes). Enum values: ESBActorStatType RangeAttackPowerRate 31, ESBEffectOverlap
// Change 1, ESBEffectLifeType IndependentTime 2, EffectAttributeType None 0.
#pragma once

#include "rows/rows.h"

namespace sbo::lion {

constexpr Patch kStrainsPatches[] = {
    // SBOStrain_Frost
    {0x014, Kind::name, 0, "SBOStrainFrost"}, // Flag
    {0x174, Kind::f32, -30.0f, nullptr},      // CalculationValue
    {0x193, Kind::u8, 1, nullptr},            // Overlap
    {0x19c, Kind::f32, 2.0f, nullptr},        // LifeTime
    // SBOStrain_FrostHit
    {0x193, Kind::u8, 1, nullptr},             // Overlap
    {0x198, Kind::u8, 2, nullptr},             // LifeType
    {0x19c, Kind::f32, 2.5f, nullptr},         // LifeTime
    {0x1a0, Kind::f32, 0.0f, nullptr},         // StartDelayTime
    {0x428, Kind::names, 0, "SBOStrain_Frost"}, // ConditionChainTargetEffectAliasArray
    // SBOStrain_Rage
    {0x014, Kind::name, 0, "SBOStrainRage"}, // Flag
    {0x19c, Kind::f32, 2.5f, nullptr},       // LifeTime
    // SBOStrain_GuardHP
    {0x014, Kind::name, 0, "SBOStrainGuardHP"}, // Flag
    {0x174, Kind::f32, 60.0f, nullptr},         // CalculationValue
    {0x193, Kind::u8, 1, nullptr},              // Overlap
    {0x198, Kind::u8, 2, nullptr},              // LifeType
    {0x19c, Kind::f32, 2.5f, nullptr},          // LifeTime
    // SBOStrain_GuardShield
    {0x014, Kind::name, 0, "SBOStrainGuardShield"}, // Flag
    {0x174, Kind::f32, 60.0f, nullptr},             // CalculationValue
    {0x193, Kind::u8, 1, nullptr},                  // Overlap
    {0x198, Kind::u8, 2, nullptr},                  // LifeType
    {0x19c, Kind::f32, 2.5f, nullptr},              // LifeTime
    // SBOStrain_RageRange
    {0x014, Kind::name, 0, "SBOStrainRageRange"}, // Flag
    {0x164, Kind::u8, 31, nullptr},               // StatType
    {0x19c, Kind::f32, 2.5f, nullptr},            // LifeTime
    // SBOStrain_Third
    {0x050, Kind::u8, 0, nullptr},         // EffectAttributeType
    {0x174, Kind::f32, -66.667f, nullptr}, // CalculationValue
};
constexpr Row kStrainsRecipe[] = {
    {Table::effect, "SBOStrain_Frost", "T_Buff_CharacterMoveSpeedRate_StaticPercentRate", 9104001u, 0, 4},
    {Table::effect, "SBOStrain_FrostHit", "BlockShieldRegenWhenAttack", 9104002u, 4, 5},
    {Table::effect, "SBOStrain_Rage", "T_Buff_CharacterPhysicAttackPower_StaticPercentRate", 9104003u, 9, 2},
    {Table::effect, "SBOStrain_GuardHP", "FinalHPDamageReduceRate090_Infinite", 9104004u, 11, 5},
    {Table::effect, "SBOStrain_GuardShield", "FinalShieldDamageReduceRate090_Infinite", 9104005u, 16, 5},
    {Table::effect, "SBOStrain_RageRange", "T_Buff_CharacterPhysicAttackPower_StaticPercentRate", 9104007u, 21, 3},
    {Table::effect, "SBOStrain_Third", "HPPercentRateDamage70", 9104006u, 24, 2},
};
constexpr size_t kStrainsRows = sizeof kStrainsRecipe / sizeof kStrainsRecipe[0];
constexpr Batch kStrains{"strains", kStrainsRecipe, kStrainsRows, kStrainsPatches};

} // namespace sbo::lion
