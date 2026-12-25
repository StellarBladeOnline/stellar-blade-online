// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Written by hand. mod/.../online/modes/sp/rows/aggro.lua lists the same rows for the read-back.
// Survival Protocol's aggro order (batch kSpaggro): one EffectTable row with SB's own bAggroToConstructorActor and the
// EventActorEffectTable row that puts it on every actor tagged RL_Mob, with EVE as its constructor. SP's main.lua fires
// RL_AE_Aggro through a zone event of kind 2 (rlAggroOrder). A batch of its own, so a refused one leaves SP's runs alone.
//
// What the flag does (read in Ghidra on build 26123051): 0x141c3b6d0, called by the effect's apply job, tests row
// +0x401. For a hostile pair it sets the enemy's target to the constructor and holds it (0x141a385e0). It then queues
// the job that puts EVE on the enemy's list and starts its battle mode (0x141afd300). ToTarget Tag takes every actor
// with the tag, however far (0x141c9e690), and ToCaster Player is this game's own EVE.
//
// TRAP: StatType (+0x164) must stay non-zero. 0x141bcd290 sends the apply message that carries the flag only inside its
// StatType test, so a row without a stat never sets a target. The template's PhysicAttackPowerRate with the value 0
// carries it and changes no stat. Shipped rows do the same with the stat Stamina and the value 0.
//
// The template T_Buff_CharacterPhysicAttackPower_StaticPercentRate (ID 9900106) is described in
// world/raids/gap_rows.h. The Flag is this row's own: Overlap Change ends every running effect with the same row ID or
// Flag (0x141ba7560), so an order ends only the order before it. ConditionActive_ActorType1 is compared with the type
// of the effect's target (0x141bd0810): Monster leaves SP's boss rows (BossMonster) out.
// WLA_M_RoyalGuardFemale_01 is of type Monster, so the Royal Guards take the order too.
//
// ID 9105001 is free in both shipped tables. An SB update that takes it refuses the batch (Why::id). SP then keeps its
// older pushes. Offsets of the EffectTable row read from the property params of SBEffectTableProperty (FStructParams
// 0x146db3b10), those of the other row in 0x141c9e690. Enum values: ESBActorState KeepDetectTarget 44, ESBActorType
// Monster 3, ESBZoneEventActorTarget Tag 1, ESBZoneEventActorCaster Player 1.
#pragma once

#include "rows/rows.h"

namespace sbo::lion {

constexpr Patch kSpaggroPatches[] = {
    // RL_E_Aggro
    {0x014, Kind::name, 0, "RL_E_Aggro"}, // Flag
    {0x068, Kind::u8, 3, nullptr},        // ConditionActive_ActorType1
    {0x174, Kind::f32, 0.0f, nullptr},    // CalculationValue
    {0x192, Kind::u8, 0, nullptr},        // bStatRestore
    {0x19c, Kind::f32, 3.0f, nullptr},    // LifeTime
    {0x2c8, Kind::u8, 44, nullptr},       // ActorState1
    {0x401, Kind::u8, 1, nullptr},        // bAggroToConstructorActor
    // RL_AE_Aggro
    {0x14, Kind::name, 0, "RL_E_Aggro"}, // ActorEffectAlias
    {0x1c, Kind::u8, 1, nullptr},        // ToTarget
    {0x20, Kind::name, 0, "RL_Mob"},     // TargetTagName
    {0x38, Kind::u8, 1, nullptr},        // ToCaster
};
constexpr Row kSpaggroRecipe[] = {
    {Table::effect, "RL_E_Aggro", "T_Buff_CharacterPhysicAttackPower_StaticPercentRate", 9105001u, 0, 7},
    {Table::aeffect, "RL_AE_Aggro", "AYL_01_E_ActorEff_009", 9105001u, 7, 4},
};
constexpr size_t kSpaggroRows = sizeof kSpaggroRecipe / sizeof kSpaggroRecipe[0];
constexpr Batch kSpaggro{"spaggro", kSpaggroRecipe, kSpaggroRows, kSpaggroPatches};

} // namespace sbo::lion
