// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Written by hand. mod/.../fight/classes/rows/list.lua lists the same rows for the read-back.
// The class tools' batch (kClassesRecipe): 5 TargetFilterTable rows, then the 45 EffectTable rows the tools of
// fight/classes/classes.lua need. A tool is one row put on EVE (core/effect.lua). She is the caster of every row it
// starts, so the damage counts as hers. Overseer's mending field is SB's own Item_Heal_Grenade 8000117 and has no row
// here. The batch needs no pak and nothing of Survival Protocol.
//
// Every template is a shipped row of build 26123051 or a row added earlier in this batch. What a shipped template
// holds for its own job is written over: flags, shows, delays, end conditions, end chains, its potion upgrade. The
// comment behind each patch names its field. No row writes bEnableSave (+0x3f1, 0 in every template), so none goes into a
// save. A stat a row changes for a time comes back at its end (bStatRestore +0x192).
// IDs 9101001 to 9101099 and 9101901 to 9101905 are free in both tables. An SB update that takes one refuses the batch
// (Why::id).
//
// Offsets read in Ghidra on build 26123051 from the property params: SBEffectTableProperty (FStructParams 0x146db3b10,
// 0x588 bytes) and SBSkillTargetFilterTableProperty (0x146db3b60, 0xb8 bytes). Enum values read there too:
// - stats (ESBActorStatType): MaxShieldRate 10, BetaGauge 14, PhysicAttackPowerRate 28, RangeAttackDamageReductionRate
//   56, FinalHPDamageReduceRate 71, TimeScale 104, MinimumHP 107, AdditiveJustActionTime 119;
// - calculation (ESBEffectCalculationType): Static 0, MaxHPRate 4, StaticPercent 7, HealMaxHPRate 12;
// - ActorState1 (ESBActorState, its entry at 0x145e27490): DisableTimeScale 36;
// - Overlap: Change 1, Unique 2 (a second one is refused while the first runs). LifeType: IndependentTime 2.
//
// How SB runs them (read on the same build):
// - 0x141bc8d40 starts an effect: the targets of ActiveTargetFilterAlias get the rows of ActiveTargetEffectAliasArray
//   with the effect's caster. A row whose filter names enemies holds no stat here, so it changes none of theirs.
// - 0x141c73660 picks a filter's targets. TargetType 9 (Target_LockOn) keeps only the actor at the caster's +0x630, the
//   one EVE is locked on to (0 with no lock), after the same distance, state and wall tests as TargetType Enemy. The
//   ...Lock rows are the scanner, the long shot and the stasis on that enemy. wheel/lock.h says when they are used.
// - 0x141bcd290 works out a stat's value. FinalHPDamageReduceRate takes its rate off the damage, held between -5 and 1:
//   the mark's -25 % adds a quarter. SB adds all rows of that stat up (0x141a64f60) and holds a boss at 90 to 100 %
//   while nothing may hurt it (the Raven Beast's and the Elder's flights, a phase change). The mark would let a quarter
//   through, so it ends once the stat reads 0.6 with its own -0.25 in it.
//   RangeAttackDamageReductionRate has no upper bound: above 1 in all a shot heals EVE. Her own rows add up: two MK2
//   gears 0.21 and 0.12, two MK2 exospines 0.15 and 0.17, 0.65 in all. The barrier's 0.3 makes 0.95. The story's
//   help after deaths comes on top (StoryEffect_ReduceRangeDamage1 to 3, 0.1 each, EffectVolumePropertyTable), so the
//   barrier ends once the sum is 1. Whether SB lets her wear two versions of one gear was not read.
// - 0x141bd18e0 reads the end conditions at each tick, before the life time. The second wind's says execChainEffect
//   itself (the condition's byte +0x44, JSON key ExecChainEffect, its params 0x145deef50): no shipped row sets the key
//   and its default was not read. Its heal comes only with that end, not when the 90 s run out.
// - 0x141bec940 gives an actor its speed: TimeScale times the pushes of slow areas (the slow fields, EVE's own slow).
//   With DisableTimeScale held (its slot +0xe0, 0x141ba45f0) the pushes do not count. TimeScale still does.
// - 0x141baf7a0 (a skill of EVE hits) runs 0x141bb5900, which starts the rows of ConditionChainSelfEffectAliasArray on
//   her: the ricochet and the surge. An effect's own hit does not come there, so a ricochet starts no other one.
// - 0x141bc5780 ticks an effect. One on a body runs on that body's clock (+0x27c4 of its state), see kStasisSpeed. One
//   that stands at a place (bUseCreateEffectPosition, the slow fields) runs on its own clock. AreaTimeScale slows the
//   filter's targets and, whatever the JSON says, every effect that stands at a place inside the area, itself
//   included, unless that row has bIgnoreTimeScale (its test at 0x141bc6627). The slow fields set it, or they would
//   last twice as long. bApplyProjectile slows every shot in the area, EVE's own too (0x141ad9690, kind 4, tests the
//   place only), so it is off. bApplyWorldObject is off. The action TimeScale (2) slows the whole world: never here.
#pragma once

#include "rows/rows.h"

namespace sbo::lion {

// Stasis: the speed the enemy keeps. Its row runs on the enemy's own clock, which the row itself slows: a life of 0.4
// lasts 4 s. Each life below is therefore the wanted seconds times this speed. Any other slow on the enemy would
// stretch it, so the row also holds DisableTimeScale. The first one or two frames still run at full speed, so the short
// lives lose some of their time, more at 30 fps than at 60. Not measured in the game yet.
constexpr float kStasisSpeed = 0.1f;

constexpr Patch kClassesPatches[] = {
    // SBOClass_Area600
    {0x024, Kind::f32, 600.0f, nullptr}, // FarDistance
    // SBOClass_One1500
    {0x015, Kind::u8, 0, nullptr},        // bMultipleTargets
    {0x024, Kind::f32, 1500.0f, nullptr}, // FarDistance
    // SBOClass_One4000
    {0x024, Kind::f32, 4000.0f, nullptr}, // FarDistance
    // SBOClass_Lock1500
    {0x014, Kind::u8, 9, nullptr}, // TargetType
    // SBOClass_Lock4000
    {0x014, Kind::u8, 9, nullptr}, // TargetType
    // SBOClass_HealPulse
    {0x174, Kind::f32, 35.0f, nullptr}, // CalculationValue
    {0x48c, Kind::name, 0, "None"},     // ExpansionFromAcquisitionAlias1
    {0x494, Kind::u8, 0, nullptr},      // ExpansionType1
    {0x498, Kind::string, 0, ""},       // ExpansionValue1
    // SBOClass_SecondWind
    {0x164, Kind::u8, 107, nullptr},    // StatType
    {0x170, Kind::u8, 4, nullptr},      // StatCalculationType
    {0x174, Kind::f32, 5.0f, nullptr},  // CalculationValue
    {0x192, Kind::u8, 1, nullptr},      // bStatRestore
    {0x198, Kind::u8, 2, nullptr},      // LifeType
    {0x19c, Kind::f32, 90.0f, nullptr}, // LifeTime
    {0x3a0, Kind::string, 0,
     "{\"checkActorStat\":\"ActorStatType_HP\",\"checkActorStatCompare\":\"LessOrEqual\","
     "\"CheckActorStatMaxRatePercent\":true,\"checkActorStatValue\":6,"
     "\"chainEffectAlias\":\"SBOClass_SecondWindHeal\",\"execChainEffect\":true}"}, // ConditionEnd1
    // SBOClass_SecondWindHeal
    {0x174, Kind::f32, 45.0f, nullptr}, // CalculationValue
    // SBOClass_Sentry
    {0x19c, Kind::f32, 12.0f, nullptr},            // LifeTime
    {0x1a4, Kind::f32, 1.0f, nullptr},             // LoopIntervalTime
    {0x1e4, Kind::name, 0, "SBOClass_One1500"},    // LoopTargetFilterAlias
    {0x1f0, Kind::names, 0, "SBOClass_SentryHit"}, // LoopTargetEffectAliasArray
    {0x250, Kind::string, 0, ""},                  // ActiveShowPath
    {0x290, Kind::names, 0, ""},                   // ChainEffectAliasArray
    {0x400, Kind::u8, 0, nullptr},                 // bIgnoreTimeScale
    // SBOClass_SentryHit
    {0x174, Kind::f32, -0.5f, nullptr}, // CalculationValue
    {0x1a0, Kind::f32, 0.0f, nullptr},  // StartDelayTime
    {0x404, Kind::name, 0, "None"},     // TargetDeadType
    // SBOClass_ShieldUp
    {0x174, Kind::f32, 0.5f, nullptr},              // CalculationValue
    {0x19c, Kind::f32, 15.0f, nullptr},             // LifeTime
    {0x1c0, Kind::names, 0, "SBOClass_ShieldFill"}, // ActiveTargetEffectAliasArray
    // SBOClass_ShieldFill
    {0x174, Kind::f32, 100.0f, nullptr}, // CalculationValue
    {0x19c, Kind::f32, 0.1f, nullptr},   // LifeTime
    {0x1a0, Kind::f32, 0.1f, nullptr},   // StartDelayTime
    // SBOClass_Brace
    {0x014, Kind::name, 0, "SBOClass_Brace"}, // Flag
    {0x174, Kind::f32, 35.0f, nullptr},       // CalculationValue
    {0x198, Kind::u8, 2, nullptr},            // LifeType
    {0x19c, Kind::f32, 8.0f, nullptr},        // LifeTime
    // SBOClass_Battery
    {0x014, Kind::name, 0, "None"},      // Flag
    {0x174, Kind::f32, 300.0f, nullptr}, // CalculationValue
    // SBOClass_Barrier
    {0x014, Kind::name, 0, "None"},     // Flag
    {0x174, Kind::f32, 0.3f, nullptr},  // CalculationValue
    {0x198, Kind::u8, 2, nullptr},      // LifeType
    {0x19c, Kind::f32, 10.0f, nullptr}, // LifeTime
    {0x24a, Kind::u8, 0, nullptr},      // bKeepPlayedShowWhenDeactive
    {0x250, Kind::string, 0, ""},       // ActiveShowPath
    {0x3a0, Kind::string, 0,
     "{\"checkActorStat\":\"ActorStatType_RangeAttackDamageReductionRate\",\"checkActorStatCompare\":"
     "\"GreaterOrEqual\",\"checkActorStatValue\":1}"}, // ConditionEnd1
    // SBOClass_Ricochet
    {0x19c, Kind::f32, 10.0f, nullptr},                                                    // LifeTime
    {0x1a0, Kind::f32, 0.0f, nullptr},                                                     // StartDelayTime
    {0x250, Kind::string, 0, "CH_P_EVE_01/Skill/P_Eve_Sword_Burst_MeleeCombatBuffAtk_FX"}, // ActiveShowPath
    {0x418, Kind::names, 0, "SBOClass_RicochetArea"}, // ConditionChainSelfEffectAliasArray
    // SBOClass_RicochetArea
    {0x164, Kind::u8, 0, nullptr},                   // StatType
    {0x174, Kind::f32, 0.0f, nullptr},               // CalculationValue
    {0x192, Kind::u8, 0, nullptr},                   // bStatRestore
    {0x193, Kind::u8, 2, nullptr},                   // Overlap
    {0x19c, Kind::f32, 0.4f, nullptr},               // LifeTime
    {0x1b8, Kind::name, 0, "SBOClass_Area600"},      // ActiveTargetFilterAlias
    {0x1c0, Kind::names, 0, "SBOClass_RicochetHit"}, // ActiveTargetEffectAliasArray
    {0x250, Kind::string, 0, ""},                    // ActiveShowPath
    // SBOClass_RicochetHit
    {0x174, Kind::f32, -0.35f, nullptr}, // CalculationValue
    // SBOClass_Shockwave
    {0x19c, Kind::f32, 0.1f, nullptr},                        // LifeTime
    {0x1c0, Kind::names, 0, "SBOClass_ShockwaveHit|HitStun"}, // ActiveTargetEffectAliasArray
    // SBOClass_ShockwaveHit
    {0x174, Kind::f32, -2.0f, nullptr}, // CalculationValue
    // SBOClass_Scan
    {0x1b8, Kind::name, 0, "SBOClass_One1500"}, // ActiveTargetFilterAlias
    {0x1c0, Kind::names, 0, "SBOClass_Mark"},   // ActiveTargetEffectAliasArray
    // SBOClass_Mark
    {0x164, Kind::u8, 71, nullptr},      // StatType
    {0x170, Kind::u8, 7, nullptr},       // StatCalculationType
    {0x174, Kind::f32, -25.0f, nullptr}, // CalculationValue
    {0x192, Kind::u8, 1, nullptr},       // bStatRestore
    {0x19c, Kind::f32, 10.0f, nullptr},  // LifeTime
    {0x3a0, Kind::string, 0,
     "{\"checkActorStat\":\"ActorStatType_FinalHPDamageReduceRate\",\"checkActorStatCompare\":\"GreaterOrEqual\","
     "\"checkActorStatValue\":0.6}"}, // ConditionEnd1
    // SBOClass_LongShot
    {0x1a0, Kind::f32, 1.0f, nullptr},               // StartDelayTime
    {0x1b8, Kind::name, 0, "SBOClass_One4000"},      // ActiveTargetFilterAlias
    {0x1c0, Kind::names, 0, "SBOClass_LongShotHit"}, // ActiveTargetEffectAliasArray
    // SBOClass_LongShotHit
    {0x174, Kind::f32, -3.0f, nullptr}, // CalculationValue
    // SBOClass_ScanLock
    {0x1b8, Kind::name, 0, "SBOClass_Lock1500"}, // ActiveTargetFilterAlias
    // SBOClass_LongShotLock
    {0x1b8, Kind::name, 0, "SBOClass_Lock4000"}, // ActiveTargetFilterAlias
    // SBOClass_Counter
    {0x174, Kind::f32, 0.1f, nullptr}, // CalculationValue
    {0x198, Kind::u8, 2, nullptr},     // LifeType
    {0x19c, Kind::f32, 8.0f, nullptr}, // LifeTime
    // SBOClass_Surge
    {0x164, Kind::u8, 28, nullptr},                // StatType
    {0x174, Kind::f32, 0.15f, nullptr},            // CalculationValue
    {0x418, Kind::names, 0, "SBOClass_SurgeHeal"}, // ConditionChainSelfEffectAliasArray
    // SBOClass_SurgeHeal
    {0x170, Kind::u8, 12, nullptr},    // StatCalculationType
    {0x174, Kind::f32, 1.5f, nullptr}, // CalculationValue
    {0x193, Kind::u8, 2, nullptr},     // Overlap
    {0x19c, Kind::f32, 0.2f, nullptr}, // LifeTime
    {0x250, Kind::string, 0, ""},      // ActiveShowPath
    // SBOClass_StasisA
    {0x1c0, Kind::names, 0, "SBOClass_StasisA1|SBOClass_StasisA2|SBOClass_StasisA3"}, // ActiveTargetEffectAliasArray
    // SBOClass_StasisB
    {0x1c0, Kind::names, 0, "SBOClass_StasisB1|SBOClass_StasisB2|SBOClass_StasisB3"}, // ActiveTargetEffectAliasArray
    // SBOClass_StasisC
    {0x1c0, Kind::names, 0, "SBOClass_StasisC1|SBOClass_StasisC2|SBOClass_StasisC3"}, // ActiveTargetEffectAliasArray
    // SBOClass_StasisALock
    {0x1b8, Kind::name, 0, "SBOClass_Lock1500"}, // ActiveTargetFilterAlias
    // SBOClass_StasisBLock
    {0x1b8, Kind::name, 0, "SBOClass_Lock1500"}, // ActiveTargetFilterAlias
    // SBOClass_StasisCLock
    {0x1b8, Kind::name, 0, "SBOClass_Lock1500"}, // ActiveTargetFilterAlias
    // SBOClass_StasisA1
    {0x014, Kind::name, 0, "SBOClass_Stasis"},                 // Flag
    {0x090, Kind::names, 0, "M_Common_PhaseChangeReady"},      // ConditionActive_CheckNoneEffectAliasArray
    {0x0e0, Kind::names, 0, "Animal|Normal1|Normal2|Normal3"}, // ConditionActive_CheckCharacterRankArray
    {0x164, Kind::u8, 104, nullptr},                           // StatType
    {0x170, Kind::u8, 0, nullptr},                             // StatCalculationType
    {0x174, Kind::f32, kStasisSpeed - 1.0f, nullptr},          // CalculationValue
    {0x198, Kind::u8, 2, nullptr},                             // LifeType
    {0x19c, Kind::f32, 4.0f * kStasisSpeed, nullptr},          // LifeTime
    {0x2c8, Kind::u8, 36, nullptr},                            // ActorState1
    // SBOClass_StasisA2
    {0x0e0, Kind::names, 0, "Elite"},                 // ConditionActive_CheckCharacterRankArray
    {0x19c, Kind::f32, 2.5f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_StasisA3
    {0x0e0, Kind::names, 0, "Boss"},                  // ConditionActive_CheckCharacterRankArray
    {0x19c, Kind::f32, 1.5f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_StasisB1
    {0x19c, Kind::f32, 3.0f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_StasisB2
    {0x19c, Kind::f32, 1.9f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_StasisB3
    {0x19c, Kind::f32, 1.1f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_StasisC1
    {0x19c, Kind::f32, 2.0f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_StasisC2
    {0x19c, Kind::f32, 1.3f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_StasisC3
    {0x19c, Kind::f32, 0.8f * kStasisSpeed, nullptr}, // LifeTime
    // SBOClass_Breaker
    {0x1c0, Kind::names, 0, "SBOClass_BreakerHit|SBOClass_BreakerBoss"}, // ActiveTargetEffectAliasArray
    // SBOClass_BreakerHit
    {0x0e0, Kind::names, 0, "Animal|Normal1|Normal2|Normal3|Elite"}, // ConditionActive_CheckCharacterRankArray
    {0x174, Kind::f32, -35.0f, nullptr},                             // CalculationValue
    // SBOClass_BreakerBoss
    {0x174, Kind::f32, -20.0f, nullptr}, // CalculationValue
    // SBOClass_SlowA
    {0x19c, Kind::f32, 8.0f, nullptr},                                          // LifeTime
    {0x250, Kind::string, 0, "CH_P_EVE_01/Skill/P_Eve_Sword_Beta_SlowTime_FX"}, // ActiveShowPath
    {0x300, Kind::string, 0,
     "{\"TargetFilterAlias\":\"Enemy_3DCircle\",\"FadeInTime\":0.2,\"FadeOutTime\":0.2,"
     "\"TimeScaleValue\":-50,\"bApplyProjectile\":false,\"bApplyWorldObject\":false}"}, // ActionValue1
    {0x400, Kind::u8, 1, nullptr},                                                      // bIgnoreTimeScale
    // SBOClass_SlowB
    {0x19c, Kind::f32, 6.0f, nullptr}, // LifeTime
    // SBOClass_SlowC
    {0x19c, Kind::f32, 4.0f, nullptr}, // LifeTime
};
constexpr Row kClassesRecipe[] = {
    {Table::filter, "SBOClass_Area600", "Item_P_GrenadeArea_Target", 9101901u, 0, 1},
    {Table::filter, "SBOClass_One1500", "SBOClass_Area600", 9101902u, 1, 2},
    {Table::filter, "SBOClass_One4000", "SBOClass_One1500", 9101903u, 3, 1},
    {Table::filter, "SBOClass_Lock1500", "SBOClass_One1500", 9101904u, 4, 1},
    {Table::filter, "SBOClass_Lock4000", "SBOClass_One4000", 9101905u, 5, 1},
    {Table::effect, "SBOClass_HealPulse", "Item_HP_Recovery", 9101001u, 6, 4},
    {Table::effect, "SBOClass_SecondWind", "CheckHP_ATL_A", 9101002u, 10, 7},
    {Table::effect, "SBOClass_SecondWindHeal", "SBOClass_HealPulse", 9101003u, 17, 1},
    {Table::effect, "SBOClass_Sentry", "Item_Heal_Grenade_Area", 9101011u, 18, 7},
    {Table::effect, "SBOClass_SentryHit", "Item_Trap_Grenade_Explode_Damage_Fixed", 9101012u, 25, 3},
    {Table::effect, "SBOClass_ShieldUp", "Item_Buff_Defensive_MaxShield", 9101021u, 28, 3},
    {Table::effect, "SBOClass_ShieldFill", "ShieldRecover_PC", 9101022u, 31, 3},
    {Table::effect, "SBOClass_Brace", "FinalHPDamageReduceRate030_Infinite", 9101023u, 34, 4},
    {Table::effect, "SBOClass_Battery", "Test_BetaGaugeFull", 9101031u, 38, 2},
    {Table::effect, "SBOClass_Barrier", "M_Cocoon_Barrier", 9101032u, 40, 7},
    {Table::effect, "SBOClass_Ricochet", "P_Eve_Buff_HPRecoverWhenAttack", 9101041u, 47, 4},
    {Table::effect, "SBOClass_RicochetArea", "Item_Buff_Defensive_MaxShield", 9101042u, 51, 8},
    {Table::effect, "SBOClass_RicochetHit", "SBOClass_SentryHit", 9101043u, 59, 1},
    {Table::effect, "SBOClass_Shockwave", "SBOClass_RicochetArea", 9101044u, 60, 2},
    {Table::effect, "SBOClass_ShockwaveHit", "SBOClass_SentryHit", 9101045u, 62, 1},
    {Table::effect, "SBOClass_Scan", "SBOClass_Shockwave", 9101051u, 63, 2},
    {Table::effect, "SBOClass_Mark", "T_WeakPointDamage", 9101052u, 65, 6},
    {Table::effect, "SBOClass_LongShot", "SBOClass_Scan", 9101053u, 71, 3},
    {Table::effect, "SBOClass_LongShotHit", "SBOClass_SentryHit", 9101054u, 74, 1},
    {Table::effect, "SBOClass_ScanLock", "SBOClass_Scan", 9101055u, 75, 1},
    {Table::effect, "SBOClass_LongShotLock", "SBOClass_LongShot", 9101056u, 76, 1},
    {Table::effect, "SBOClass_Counter", "StoryEffect_IncreaseJustTime1", 9101061u, 77, 3},
    {Table::effect, "SBOClass_Surge", "SBOClass_Ricochet", 9101062u, 80, 3},
    {Table::effect, "SBOClass_SurgeHeal", "P_Eve_Buff_HPRecoverWhenAttack_GainHP", 9101063u, 83, 5},
    {Table::effect, "SBOClass_StasisA", "SBOClass_Scan", 9101071u, 88, 1},
    {Table::effect, "SBOClass_StasisB", "SBOClass_StasisA", 9101072u, 89, 1},
    {Table::effect, "SBOClass_StasisC", "SBOClass_StasisA", 9101073u, 90, 1},
    {Table::effect, "SBOClass_StasisALock", "SBOClass_StasisA", 9101074u, 91, 1},
    {Table::effect, "SBOClass_StasisBLock", "SBOClass_StasisB", 9101075u, 92, 1},
    {Table::effect, "SBOClass_StasisCLock", "SBOClass_StasisC", 9101076u, 93, 1},
    {Table::effect, "SBOClass_StasisA1", "MinimumHP_5p", 9101081u, 94, 9},
    {Table::effect, "SBOClass_StasisA2", "SBOClass_StasisA1", 9101082u, 103, 2},
    {Table::effect, "SBOClass_StasisA3", "SBOClass_StasisA1", 9101083u, 105, 2},
    {Table::effect, "SBOClass_StasisB1", "SBOClass_StasisA1", 9101084u, 107, 1},
    {Table::effect, "SBOClass_StasisB2", "SBOClass_StasisA2", 9101085u, 108, 1},
    {Table::effect, "SBOClass_StasisB3", "SBOClass_StasisA3", 9101086u, 109, 1},
    {Table::effect, "SBOClass_StasisC1", "SBOClass_StasisA1", 9101087u, 110, 1},
    {Table::effect, "SBOClass_StasisC2", "SBOClass_StasisA2", 9101088u, 111, 1},
    {Table::effect, "SBOClass_StasisC3", "SBOClass_StasisA3", 9101089u, 112, 1},
    {Table::effect, "SBOClass_Breaker", "SBOClass_Shockwave", 9101091u, 113, 1},
    {Table::effect, "SBOClass_BreakerHit", "Item_P_GrenadeAreaEffect_Percentage", 9101092u, 114, 2},
    {Table::effect, "SBOClass_BreakerBoss", "Item_P_GrenadeAreaEffect_Percentage_Boss", 9101093u, 116, 1},
    {Table::effect, "SBOClass_SlowA", "TestTimeSlow", 9101094u, 117, 4},
    {Table::effect, "SBOClass_SlowB", "SBOClass_SlowA", 9101095u, 121, 1},
    {Table::effect, "SBOClass_SlowC", "SBOClass_SlowA", 9101096u, 122, 1},
};
constexpr size_t kClassesRows = sizeof kClassesRecipe / sizeof kClassesRecipe[0];
static_assert(kClassesRows < 256, "a row index fits a byte");
constexpr Batch kClasses{"classes", kClassesRecipe, kClassesRows, kClassesPatches};

} // namespace sbo::lion
