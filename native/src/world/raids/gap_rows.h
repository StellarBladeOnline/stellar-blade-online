// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Written by hand. mod/.../world/raids/zones/gap_rows.lua lists the same rows for the read-back.
// The gap rule's batch (kRaidgapRecipe; zones/gap.lua names the rows by ID): six EffectTable rows put on EVE while a
// raid zone boss above her escalation tier is up. Take: FinalHPDamageReduceRate -50 or -500 percent, so she loses x1.5
// or x6 HP (SB holds the rate between -5 and 1, 0x141bcd290). Melee and Range: -0.25 or -0.5 on her attack rates.
//
// The template T_Buff_CharacterPhysicAttackPower_StaticPercentRate (ID 9900106) is a shipped row of that shape in build
// 26123051's dump: StatType PhysicAttackPowerRate, Static, 0.5, bStatRestore, Overlap Change, LifeType IndependentTime
// for 30 s, target filter Self, no show, no chain, no state, Flag TestBuff. Each row writes over the flag, the value,
// the life time and, where its stat is another one, the stat and its calculation. A row lives 4 s and gives its stat
// back at its end, so nothing has to take it off.
//
// One Flag a stat: an effect that starts with Overlap Change ends every other running effect with the same row ID
// (+0x10) or the same Flag (+0x14), None left out (0x141ba7560). With one Flag for all, only the last of a gap's three
// rows would stay. The two rows of one stat share theirs, so a changed gap never adds both up.
//
// IDs 9103001 to 9103006 are free in the shipped table. An SB update that takes one refuses the batch (Why::id).
// Offsets read in Ghidra on build 26123051 from the property params of SBEffectTableProperty (FStructParams
// 0x146db3b10, 0x588 bytes). Enum values read there too:
// - stats (ESBActorStatType): PhysicAttackPowerRate 28, RangeAttackPowerRate 31, FinalHPDamageReduceRate 71;
// - calculation (ESBEffectCalculationType): Static 0, StaticPercent 7.
#pragma once

#include "rows/rows.h"

namespace sbo::lion {

constexpr Patch kRaidgapPatches[] = {
    // SBORaid_Take1
    {0x014, Kind::name, 0, "SBO_RaidGapTake"}, // Flag
    {0x164, Kind::u8, 71, nullptr},            // StatType
    {0x170, Kind::u8, 7, nullptr},             // StatCalculationType
    {0x174, Kind::f32, -50.0f, nullptr},       // CalculationValue
    {0x19c, Kind::f32, 4.0f, nullptr},         // LifeTime
    // SBORaid_Melee1
    {0x014, Kind::name, 0, "SBO_RaidGapMelee"}, // Flag
    {0x174, Kind::f32, -0.25f, nullptr},        // CalculationValue
    {0x19c, Kind::f32, 4.0f, nullptr},          // LifeTime
    // SBORaid_Range1
    {0x014, Kind::name, 0, "SBO_RaidGapRange"}, // Flag
    {0x164, Kind::u8, 31, nullptr},             // StatType
    {0x174, Kind::f32, -0.25f, nullptr},        // CalculationValue
    {0x19c, Kind::f32, 4.0f, nullptr},          // LifeTime
    // SBORaid_Take2
    {0x014, Kind::name, 0, "SBO_RaidGapTake"}, // Flag
    {0x164, Kind::u8, 71, nullptr},            // StatType
    {0x170, Kind::u8, 7, nullptr},             // StatCalculationType
    {0x174, Kind::f32, -500.0f, nullptr},      // CalculationValue
    {0x19c, Kind::f32, 4.0f, nullptr},         // LifeTime
    // SBORaid_Melee2
    {0x014, Kind::name, 0, "SBO_RaidGapMelee"}, // Flag
    {0x174, Kind::f32, -0.5f, nullptr},         // CalculationValue
    {0x19c, Kind::f32, 4.0f, nullptr},          // LifeTime
    // SBORaid_Range2
    {0x014, Kind::name, 0, "SBO_RaidGapRange"}, // Flag
    {0x164, Kind::u8, 31, nullptr},             // StatType
    {0x174, Kind::f32, -0.5f, nullptr},         // CalculationValue
    {0x19c, Kind::f32, 4.0f, nullptr},          // LifeTime
};
constexpr Row kRaidgapRecipe[] = {
    {Table::effect, "SBORaid_Take1", "T_Buff_CharacterPhysicAttackPower_StaticPercentRate", 9103001u, 0, 5},
    {Table::effect, "SBORaid_Melee1", "T_Buff_CharacterPhysicAttackPower_StaticPercentRate", 9103002u, 5, 3},
    {Table::effect, "SBORaid_Range1", "T_Buff_CharacterPhysicAttackPower_StaticPercentRate", 9103003u, 8, 4},
    {Table::effect, "SBORaid_Take2", "T_Buff_CharacterPhysicAttackPower_StaticPercentRate", 9103004u, 12, 5},
    {Table::effect, "SBORaid_Melee2", "T_Buff_CharacterPhysicAttackPower_StaticPercentRate", 9103005u, 17, 3},
    {Table::effect, "SBORaid_Range2", "T_Buff_CharacterPhysicAttackPower_StaticPercentRate", 9103006u, 20, 4},
};
constexpr size_t kRaidgapRows = sizeof kRaidgapRecipe / sizeof kRaidgapRecipe[0];
static_assert(kRaidgapRows < 256, "a row index fits a byte");
constexpr Batch kRaidgap{"raidgap", kRaidgapRecipe, kRaidgapRows, kRaidgapPatches};

} // namespace sbo::lion
