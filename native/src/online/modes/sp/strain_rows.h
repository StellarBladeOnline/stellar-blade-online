// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Written by hand. mod/.../online/modes/sp/rows/strains.lua lists the same rows for the read-back.
// The effects of Survival Protocol's strains (batch kStrains): 39 EffectTable rows. Third and the Swings act once. The others are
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
// - Swing02 to Swing33: once on a Revenant that has just come. EffectAction_UseSkill starts the close attack of its kind
//   (0x141bc8d40 case 0x45 calls FSBActorLogicObject::UseSkill 0x141ba3600). The number is that of its SP_Mob row: charId
//   1779000000 plus it. SP_Mob 00 and 01 (the spitter and the one that blows up) have no close attack and no row.
//
// The templates are shipped rows of build 26123051, read in its table dump. T_Buff_CharacterMoveSpeedRate_
// StaticPercentRate (9900092): MoveSpeedRate, StaticPercentRate (percent of the stat as it is), bStatRestore, Overlap
// Overlap. BlockShieldRegenWhenAttack (2002101): HitTarget chain, Infinite, Unique, 0.1 s start delay, no stat.
// T_Buff_CharacterPhysicAttackPower_StaticPercentRate (9900106): see world/raids/gap_rows.h.
// FinalHPDamageReduceRate090_Infinite (1000303) and FinalShieldDamageReduceRate090_Infinite (1001103): StaticPercent
// 90, Infinite, Unique, bStatRestore. HPPercentRateDamage70 (1000209): HP, StaticPercentRate -70, no bStatRestore,
// Overlap Overlap, IndependentTime, LifeTime 0, no Flag. M_Scarlet_CounterLinkStart (5961071): UseSkill, IndependentTime
// 0.1 s, target filter Self, no Flag, no stat. All skills named here are in the shipped SkillTable.
//
// One Flag a stat: an effect that starts with Overlap Change ends every running effect with the same row ID or the
// same Flag (0x141ba7560). So a renewal takes the place of the one before it and the rows never end each other.
//
// IDs 9104001 to 9104007 and 9104012 to 9104043 are free in the shipped table. An SB update that takes one refuses the batch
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
    // SBOStrain_Swing02 to SBOStrain_Swing33: ActionValue1
    {0x300, Kind::string, 0, "M_Antlion_PawAttack_1"},
    {0x300, Kind::string, 0, "M_Skulling_S01_VerticalSwing"},
    {0x300, Kind::string, 0, "M_ClriketB_TraceAttackRight_2"},
    {0x300, Kind::string, 0, "M_GrubDash_HeadAttack_1"},
    {0x300, Kind::string, 0, "M_ClriketB_TraceAttackRight_3"},
    {0x300, Kind::string, 0, "M_HedgeBoarB_Smash"},
    {0x300, Kind::string, 0, "M_BotRange_SwingTail"},
    {0x300, Kind::string, 0, "M_LabMutant_Swing"},
    {0x300, Kind::string, 0, "M_SkullGunner_S05_ArmSwing"},
    {0x300, Kind::string, 0, "M_StatueA_SlashDouble"},
    {0x300, Kind::string, 0, "M_GorillaB_S19_RightBlow"},
    {0x300, Kind::string, 0, "M_ClriketBChain_SmashRun_1"},
    {0x300, Kind::string, 0, "M_BotAnimal_SlashLeft"},
    {0x300, Kind::string, 0, "M_ClriketCFear_SwingLeft_1"},
    {0x300, Kind::string, 0, "M_SkullSword_S01_Slash"},
    {0x300, Kind::string, 0, "M_SkullSpear_S01_Swing"},
    {0x300, Kind::string, 0, "M_HunchbackA_Swing"},
    {0x300, Kind::string, 0, "M_StatueB_SlashDouble"},
    {0x300, Kind::string, 0, "M_ClriketCGrab_SwingLeft_1"},
    {0x300, Kind::string, 0, "M_Hydra_PokeAttack_1"},
    {0x300, Kind::string, 0, "M_LesserBehemoth_ScratchLeft"},
    {0x300, Kind::string, 0, "M_BotCommon_Slash"},
    {0x300, Kind::string, 0, "M_HunchbackB_Swing"},
    {0x300, Kind::string, 0, "M_Behemoth_ScratchLeft"},
    {0x300, Kind::string, 0, "M_LesserLurker_Swing"},
    {0x300, Kind::string, 0, "M_LurkerA_SuddenlyAppear"},
    {0x300, Kind::string, 0, "M_LurkerB_SuddenlyAppear"},
    {0x300, Kind::string, 0, "M_SkullHammer_S01_VerticalSmash"},
    {0x300, Kind::string, 0, "M_Hydra_PokeAttack_1"},
    {0x300, Kind::string, 0, "M_LesserLurker_Swing"},
    {0x300, Kind::string, 0, "M_BotAttacker_Swing"},
    {0x300, Kind::string, 0, "M_BotDefense_Swing"},
};
constexpr Row kStrainsRecipe[] = {
    {Table::effect, "SBOStrain_Frost", "T_Buff_CharacterMoveSpeedRate_StaticPercentRate", 9104001u, 0, 4},
    {Table::effect, "SBOStrain_FrostHit", "BlockShieldRegenWhenAttack", 9104002u, 4, 5},
    {Table::effect, "SBOStrain_Rage", "T_Buff_CharacterPhysicAttackPower_StaticPercentRate", 9104003u, 9, 2},
    {Table::effect, "SBOStrain_GuardHP", "FinalHPDamageReduceRate090_Infinite", 9104004u, 11, 5},
    {Table::effect, "SBOStrain_GuardShield", "FinalShieldDamageReduceRate090_Infinite", 9104005u, 16, 5},
    {Table::effect, "SBOStrain_RageRange", "T_Buff_CharacterPhysicAttackPower_StaticPercentRate", 9104007u, 21, 3},
    {Table::effect, "SBOStrain_Third", "HPPercentRateDamage70", 9104006u, 24, 2},
    {Table::effect, "SBOStrain_Swing02", "M_Scarlet_CounterLinkStart", 9104012u, 26, 1},
    {Table::effect, "SBOStrain_Swing03", "M_Scarlet_CounterLinkStart", 9104013u, 27, 1},
    {Table::effect, "SBOStrain_Swing04", "M_Scarlet_CounterLinkStart", 9104014u, 28, 1},
    {Table::effect, "SBOStrain_Swing05", "M_Scarlet_CounterLinkStart", 9104015u, 29, 1},
    {Table::effect, "SBOStrain_Swing06", "M_Scarlet_CounterLinkStart", 9104016u, 30, 1},
    {Table::effect, "SBOStrain_Swing07", "M_Scarlet_CounterLinkStart", 9104017u, 31, 1},
    {Table::effect, "SBOStrain_Swing08", "M_Scarlet_CounterLinkStart", 9104018u, 32, 1},
    {Table::effect, "SBOStrain_Swing09", "M_Scarlet_CounterLinkStart", 9104019u, 33, 1},
    {Table::effect, "SBOStrain_Swing10", "M_Scarlet_CounterLinkStart", 9104020u, 34, 1},
    {Table::effect, "SBOStrain_Swing11", "M_Scarlet_CounterLinkStart", 9104021u, 35, 1},
    {Table::effect, "SBOStrain_Swing12", "M_Scarlet_CounterLinkStart", 9104022u, 36, 1},
    {Table::effect, "SBOStrain_Swing13", "M_Scarlet_CounterLinkStart", 9104023u, 37, 1},
    {Table::effect, "SBOStrain_Swing14", "M_Scarlet_CounterLinkStart", 9104024u, 38, 1},
    {Table::effect, "SBOStrain_Swing15", "M_Scarlet_CounterLinkStart", 9104025u, 39, 1},
    {Table::effect, "SBOStrain_Swing16", "M_Scarlet_CounterLinkStart", 9104026u, 40, 1},
    {Table::effect, "SBOStrain_Swing17", "M_Scarlet_CounterLinkStart", 9104027u, 41, 1},
    {Table::effect, "SBOStrain_Swing18", "M_Scarlet_CounterLinkStart", 9104028u, 42, 1},
    {Table::effect, "SBOStrain_Swing19", "M_Scarlet_CounterLinkStart", 9104029u, 43, 1},
    {Table::effect, "SBOStrain_Swing20", "M_Scarlet_CounterLinkStart", 9104030u, 44, 1},
    {Table::effect, "SBOStrain_Swing21", "M_Scarlet_CounterLinkStart", 9104031u, 45, 1},
    {Table::effect, "SBOStrain_Swing22", "M_Scarlet_CounterLinkStart", 9104032u, 46, 1},
    {Table::effect, "SBOStrain_Swing23", "M_Scarlet_CounterLinkStart", 9104033u, 47, 1},
    {Table::effect, "SBOStrain_Swing24", "M_Scarlet_CounterLinkStart", 9104034u, 48, 1},
    {Table::effect, "SBOStrain_Swing25", "M_Scarlet_CounterLinkStart", 9104035u, 49, 1},
    {Table::effect, "SBOStrain_Swing26", "M_Scarlet_CounterLinkStart", 9104036u, 50, 1},
    {Table::effect, "SBOStrain_Swing27", "M_Scarlet_CounterLinkStart", 9104037u, 51, 1},
    {Table::effect, "SBOStrain_Swing28", "M_Scarlet_CounterLinkStart", 9104038u, 52, 1},
    {Table::effect, "SBOStrain_Swing29", "M_Scarlet_CounterLinkStart", 9104039u, 53, 1},
    {Table::effect, "SBOStrain_Swing30", "M_Scarlet_CounterLinkStart", 9104040u, 54, 1},
    {Table::effect, "SBOStrain_Swing31", "M_Scarlet_CounterLinkStart", 9104041u, 55, 1},
    {Table::effect, "SBOStrain_Swing32", "M_Scarlet_CounterLinkStart", 9104042u, 56, 1},
    {Table::effect, "SBOStrain_Swing33", "M_Scarlet_CounterLinkStart", 9104043u, 57, 1},
};
constexpr size_t kStrainsRows = sizeof kStrainsRecipe / sizeof kStrainsRecipe[0];
constexpr Batch kStrains{"strains", kStrainsRecipe, kStrainsRows, kStrainsPatches};

} // namespace sbo::lion
