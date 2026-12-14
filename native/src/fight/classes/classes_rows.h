// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Written by hand. mod/.../fight/classes/rows/list.lua lists the same rows for the read-back.
// The class tools' batch (kClassesRecipe): 6 TargetFilterTable rows, then 94 EffectTable rows, then the 11 rows of the
// Burst skills. The tools of fight/classes/classes.lua need the first 45 effects (9101001 to 9101096). The other 49
// (9101101 to 9101194) and Area900 are the class trees': fight/classes/progress/nodes.lua puts them in place of a
// tool's row or starts them with it. A tool is one row put on EVE (core/effect.lua). She is the caster of every row it
// starts, so the damage counts as hers. Overseer's mending field is SB's own Item_Heal_Grenade 8000117 and has no row
// here. The batch needs no pak and nothing of Survival Protocol.
//
// The Burst skills' rows: an effect (9101195), a hit result (9102201), 4 steps (9102101 to 9102104) and 5 skills
// (9102001 to 9102005). SBOClass_Burst1 to 4 are one skill each for the four Burst buttons: the cast of EVE's own
// MeleeCombatBuff and its end, with no blow and no buff. The class tool's effect is not in them. SBOClass_VitalStrike
// is her FinishAttack at 600 % without her upgrades. Its blow takes MeleeCombatBuff's hit result, since FinishAttack's
// carries two of those. VitalHit heals EVE through VitalHeal, which is Unique: a blow into five enemies heals once. A
// miss heals nothing, as 0x141c00f80 (a hit result applied) returns at once with no target. FinishAttack's own last
// two steps end the chain. No row here writes a skill's CoolTime (+0x124) or UseEnergyAmount (+0x130): both are for
// Lua to write into the live rows, so the read-back does not check them.
//
// Every template is a shipped row of build 26123051 or a row added earlier in this batch. What a shipped template
// holds for its own job is written over: flags, shows, delays, end conditions, end chains, its potion upgrade. The
// comment behind each patch names its field. No row writes bEnableSave (+0x3f1, 0 in every template), so none goes into a
// save. A stat a row changes for a time comes back at its end (bStatRestore +0x192).
// IDs 9101001 to 9101199 and 9101901 to 9101906 are free in both tables, 9102001 to 9102299 in the other three. An SB
// update that takes one refuses the batch (Why::id).
//
// Offsets read in Ghidra on build 26123051 from the property params: SBEffectTableProperty (FStructParams 0x146db3b10,
// 0x588 bytes), SBSkillTargetFilterTableProperty (0x146db3b60, 0xb8 bytes), SBSkillTableProperty (0x146db3c50, 0x308
// bytes), SBSkillActiveStepTableProperty (0x146db3c00, 0x390 bytes) and SBSkillResultTableProperty (0x146db2530, 0x4b0
// bytes). Enum values read there too:
// - stats (ESBActorStatType): MaxShieldRate 10, BetaGauge 14, PhysicAttackPowerRate 28, RangeAttackDamageReductionRate
//   56, FinalHPDamageReduceRate 71, TimeScale 104, MinimumHP 107, AdditiveJustActionTime 119;
// - calculation (ESBEffectCalculationType): Static 0, MaxHPRate 4, StaticPercent 7, HealMaxHPRate 12;
// - ActorState1 (ESBActorState, its entry at 0x145e27490): DisableTimeScale 36;
// - Overlap: Change 1, Unique 2 (a second one is refused while the first runs). LifeType: IndependentTime 2;
// - ExpansionType1 (ESBSkillExpansionType, its entry at 0x145e2d120): JustActionTime 0, as in a row with no upgrade.
//
// How SB runs them (read on the same build):
// - 0x141bc8d40 starts an effect: the targets of ActiveTargetFilterAlias get the rows of ActiveTargetEffectAliasArray
//   with the effect's caster. A row whose filter names enemies holds no stat here, so it changes none of theirs. It
//   starts nothing while StartDelayTime is left (effect +0x128, which 0x141bc5780 takes down), its show included: the
//   after glow's potion shows with its heal.
// - 0x141bc6af0 refuses a Unique row while that same row runs. Two of its versions (Brace and Brace2) would both run,
//   so a tool is not used again while its effect runs. With Overlap 0 an OverlapCount (+0x194) under 1 sets no limit: a
//   second heal or after glow ends no other one. Two counter windows would add up.
// - 0x141c73660 picks a filter's targets. TargetType 9 (Target_LockOn) keeps only the actor at the caster's +0x630, the
//   one EVE is locked on to (0 with no lock), after the same distance, state and wall tests as TargetType Enemy. The
//   ...Lock rows are the scanner, the long shot and the stasis on that enemy. wheel/lock.h says when they are used.
//   Each tree row that replaces the scanner's or the long shot's has one too.
// - 0x141bcd290 picks an effect's targets and works out what its row takes from or adds to a stat of theirs. The
//   target's FinalHPDamageReduceRate takes its rate off HP damage, held between -5 and 1: the mark's -25 % adds a
//   quarter. SB adds all rows of that stat up (0x141a64f60) and holds a boss at 90 to 100 % while nothing may hurt it
//   (the Raven Beast's and the Elder's flights, a phase change). The mark would let a quarter through, so it ends
//   once the stat reads 0.6 with its own -0.25 in it. Mark3 takes -0.35 and ends at 0.5: the same 85 % of the enemy's
//   own.
//   RangeAttackDamageReductionRate has no upper bound: above 1 in all a shot heals EVE. Her own rows add up: two MK2
//   gears 0.21 and 0.12, two MK2 exospines 0.15 and 0.17, 0.65 in all. The barrier's 0.3 makes 0.95. The story's
//   help after deaths comes on top (StoryEffect_ReduceRangeDamage1 to 3, 0.1 each, EffectVolumePropertyTable), so the
//   barrier ends once the sum is 1. Whether SB lets her wear two versions of one gear was not read.
// - 0x141bd18e0 reads the end conditions at each tick, before the life time. The second wind's says execChainEffect
//   itself (the condition's byte +0x44, JSON key ExecChainEffect, its params 0x145deef50): no shipped row sets the key
//   and its default was not read. Its heal comes only with that end, not when its time runs out.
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
    // SBOClass_Area900
    {0x024, Kind::f32, 900.0f, nullptr}, // FarDistance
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
    // The class trees' rows (fight/classes/progress/nodes.lua). Each copies a row above.
    // SBOClass_HealSome
    {0x174, Kind::f32, 10.0f, nullptr}, // CalculationValue
    // SBOClass_ShieldSome
    {0x174, Kind::f32, 40.0f, nullptr}, // CalculationValue
    // SBOClass_BetaSome
    {0x174, Kind::f32, 100.0f, nullptr}, // CalculationValue
    // SBOClass_HealPulse2
    {0x174, Kind::f32, 45.0f, nullptr}, // CalculationValue
    // SBOClass_AfterGlow
    {0x174, Kind::f32, 15.0f, nullptr}, // CalculationValue
    {0x1a0, Kind::f32, 5.0f, nullptr},  // StartDelayTime
    // SBOClass_SecondWind2
    {0x19c, Kind::f32, 120.0f, nullptr}, // LifeTime
    // SBOClass_SecondWindHeal3
    {0x174, Kind::f32, 60.0f, nullptr}, // CalculationValue
    // SBOClass_SecondWind3
    {0x3a0, Kind::string, 0,
     "{\"checkActorStat\":\"ActorStatType_HP\",\"checkActorStatCompare\":\"LessOrEqual\","
     "\"CheckActorStatMaxRatePercent\":true,\"checkActorStatValue\":6,"
     "\"chainEffectAlias\":\"SBOClass_SecondWindHeal3\",\"execChainEffect\":true}"}, // ConditionEnd1
    // SBOClass_SecondWindHeal4
    {0x1c0, Kind::names, 0, "SBOClass_Brace"}, // ActiveTargetEffectAliasArray
    // SBOClass_SecondWind4
    {0x3a0, Kind::string, 0,
     "{\"checkActorStat\":\"ActorStatType_HP\",\"checkActorStatCompare\":\"LessOrEqual\","
     "\"CheckActorStatMaxRatePercent\":true,\"checkActorStatValue\":6,"
     "\"chainEffectAlias\":\"SBOClass_SecondWindHeal4\",\"execChainEffect\":true}"}, // ConditionEnd1
    // SBOClass_Sentry2
    {0x19c, Kind::f32, 16.0f, nullptr}, // LifeTime
    // SBOClass_SentryHit3
    {0x174, Kind::f32, -0.7f, nullptr}, // CalculationValue
    // SBOClass_Sentry3
    {0x1f0, Kind::names, 0, "SBOClass_SentryHit3"}, // LoopTargetEffectAliasArray
    // SBOClass_Sentry4
    {0x1a4, Kind::f32, 0.7f, nullptr}, // LoopIntervalTime
    // SBOClass_ShieldUp2
    {0x19c, Kind::f32, 20.0f, nullptr}, // LifeTime
    // SBOClass_ShieldUp3
    {0x174, Kind::f32, 0.75f, nullptr}, // CalculationValue
    // SBOClass_Brace2
    {0x19c, Kind::f32, 10.0f, nullptr}, // LifeTime
    // SBOClass_Brace3
    {0x174, Kind::f32, 45.0f, nullptr}, // CalculationValue
    // SBOClass_Battery2
    {0x174, Kind::f32, 400.0f, nullptr}, // CalculationValue
    // SBOClass_Barrier2
    {0x19c, Kind::f32, 14.0f, nullptr}, // LifeTime
    // SBOClass_Cover
    {0x014, Kind::name, 0, "SBOClass_Cover"}, // Flag
    {0x174, Kind::f32, 15.0f, nullptr},       // CalculationValue
    {0x19c, Kind::f32, 14.0f, nullptr},       // LifeTime
    // SBOClass_Ricochet2
    {0x19c, Kind::f32, 14.0f, nullptr}, // LifeTime
    // SBOClass_RicochetArea3
    {0x1c0, Kind::names, 0, "SBOClass_SentryHit"}, // ActiveTargetEffectAliasArray
    // SBOClass_Ricochet3
    {0x418, Kind::names, 0, "SBOClass_RicochetArea3"}, // ConditionChainSelfEffectAliasArray
    // SBOClass_ShockHit2
    {0x174, Kind::f32, -2.6f, nullptr}, // CalculationValue
    // SBOClass_Shock2
    {0x1c0, Kind::names, 0, "SBOClass_ShockHit2|HitStun"}, // ActiveTargetEffectAliasArray
    // SBOClass_Shock3
    {0x1b8, Kind::name, 0, "SBOClass_Area900"}, // ActiveTargetFilterAlias
    // SBOClass_AttackUp
    {0x174, Kind::f32, 0.1f, nullptr}, // CalculationValue
    {0x250, Kind::string, 0, ""},      // ActiveShowPath
    {0x418, Kind::names, 0, ""},       // ConditionChainSelfEffectAliasArray
    // SBOClass_Mark2
    {0x19c, Kind::f32, 14.0f, nullptr}, // LifeTime
    // SBOClass_Scan2
    {0x1c0, Kind::names, 0, "SBOClass_Mark2"}, // ActiveTargetEffectAliasArray
    // SBOClass_Mark3
    {0x174, Kind::f32, -35.0f, nullptr}, // CalculationValue
    {0x3a0, Kind::string, 0,
     "{\"checkActorStat\":\"ActorStatType_FinalHPDamageReduceRate\",\"checkActorStatCompare\":\"GreaterOrEqual\","
     "\"checkActorStatValue\":0.5}"}, // ConditionEnd1
    // SBOClass_Scan3
    {0x1c0, Kind::names, 0, "SBOClass_Mark3"}, // ActiveTargetEffectAliasArray
    // SBOClass_ShotHit2
    {0x174, Kind::f32, -4.0f, nullptr}, // CalculationValue
    // SBOClass_Shot2
    {0x1c0, Kind::names, 0, "SBOClass_ShotHit2"}, // ActiveTargetEffectAliasArray
    // SBOClass_Shot3
    {0x1a0, Kind::f32, 0.4f, nullptr}, // StartDelayTime
    // SBOClass_Counter2
    {0x19c, Kind::f32, 11.0f, nullptr}, // LifeTime
    // SBOClass_Counter3
    {0x174, Kind::f32, 0.14f, nullptr}, // CalculationValue
    // SBOClass_Surge2
    {0x19c, Kind::f32, 13.0f, nullptr}, // LifeTime
    // SBOClass_Surge3
    {0x174, Kind::f32, 0.25f, nullptr}, // CalculationValue
    // SBOClass_SurgeHeal4
    {0x174, Kind::f32, 2.0f, nullptr}, // CalculationValue
    // SBOClass_Surge4
    {0x418, Kind::names, 0, "SBOClass_SurgeHeal4"}, // ConditionChainSelfEffectAliasArray
    // SBOClass_BreakerHit2
    {0x174, Kind::f32, -45.0f, nullptr}, // CalculationValue
    // SBOClass_BreakerBoss2
    {0x174, Kind::f32, -25.0f, nullptr}, // CalculationValue
    // SBOClass_Breaker2
    {0x1c0, Kind::names, 0, "SBOClass_BreakerHit2|SBOClass_BreakerBoss2"}, // ActiveTargetEffectAliasArray
    // SBOClass_Breaker3
    {0x1c0, Kind::names, 0, "SBOClass_BreakerHit2|SBOClass_BreakerBoss2|HitStun"}, // ActiveTargetEffectAliasArray
    // SBOClass_Scan2Lock
    {0x1b8, Kind::name, 0, "SBOClass_Lock1500"}, // ActiveTargetFilterAlias
    // SBOClass_Scan3Lock
    {0x1b8, Kind::name, 0, "SBOClass_Lock1500"}, // ActiveTargetFilterAlias
    // SBOClass_Shot2Lock
    {0x1b8, Kind::name, 0, "SBOClass_Lock4000"}, // ActiveTargetFilterAlias
    // SBOClass_Shot3Lock
    {0x1b8, Kind::name, 0, "SBOClass_Lock4000"}, // ActiveTargetFilterAlias
    // The Burst skills' rows.
    // SBOClass_VitalHeal
    {0x174, Kind::f32, 15.0f, nullptr}, // CalculationValue
    // SBOClass_VitalHit
    {0x018, Kind::string, 0, "[{\"Alias\":\"SBOClass_VitalHeal\"}]"}, // ResultSelfCommonEffect
    // SBOClass_BurstCast
    {0x018, Kind::f32, 0.7f, nullptr},              // Duration
    {0x034, Kind::name, 0, "SBOClass_BurstFinish"}, // NextStepAlias
    // SBOClass_BurstFinish
    {0x110, Kind::string, 0,
     "[{\"Alias\":\"UseSkill_Step\", \"Time\":0.3}, {\"Alias\":\"BlockMove_Step\", \"Time\":0.3}, "
     "{\"Alias\":\"BlockSkill_Step\", \"Time\":0.3}]"}, // StartSelfEffect
    // SBOClass_VitalCast
    {0x034, Kind::name, 0, "SBOClass_VitalBlow"}, // NextStepAlias
    // SBOClass_VitalBlow
    {0x0cc, Kind::name, 0, "SBOClass_VitalHit"}, // SkillResultAlias
    // SBOClass_Burst1
    {0x058, Kind::names, 0, ""},                  // AchievementTags
    {0x100, Kind::name, 0, "SBOClass_BurstCast"}, // FirstSkillActiveAlias
    {0x17c, Kind::name, 0, "None"},               // AcquisitionSkillAlias
    // SBOClass_Burst2
    {0x058, Kind::names, 0, ""},                  // AchievementTags
    {0x100, Kind::name, 0, "SBOClass_BurstCast"}, // FirstSkillActiveAlias
    {0x17c, Kind::name, 0, "None"},               // AcquisitionSkillAlias
    // SBOClass_Burst3
    {0x058, Kind::names, 0, ""},                  // AchievementTags
    {0x100, Kind::name, 0, "SBOClass_BurstCast"}, // FirstSkillActiveAlias
    {0x17c, Kind::name, 0, "None"},               // AcquisitionSkillAlias
    // SBOClass_Burst4
    {0x058, Kind::names, 0, ""},                  // AchievementTags
    {0x100, Kind::name, 0, "SBOClass_BurstCast"}, // FirstSkillActiveAlias
    {0x17c, Kind::name, 0, "None"},               // AcquisitionSkillAlias
    // SBOClass_VitalStrike
    {0x058, Kind::names, 0, ""},                  // AchievementTags
    {0x100, Kind::name, 0, "SBOClass_VitalCast"}, // FirstSkillActiveAlias
    {0x17c, Kind::name, 0, "None"},               // AcquisitionSkillAlias
    {0x140, Kind::f32, 6.0f, nullptr},            // AttackDamageRate
    {0x144, Kind::f32, 6.0f, nullptr},            // ShieldAttackDamageRate
    {0x18c, Kind::name, 0, "None"},               // ExpansionFromAcquisitionAlias1
    {0x194, Kind::u8, 0, nullptr},                // ExpansionType1
    {0x198, Kind::string, 0, ""},                 // ExpansionValue1
};
constexpr Row kClassesRecipe[] = {
    {Table::filter, "SBOClass_Area600", "Item_P_GrenadeArea_Target", 9101901u, 0, 1},
    {Table::filter, "SBOClass_One1500", "SBOClass_Area600", 9101902u, 1, 2},
    {Table::filter, "SBOClass_One4000", "SBOClass_One1500", 9101903u, 3, 1},
    {Table::filter, "SBOClass_Lock1500", "SBOClass_One1500", 9101904u, 4, 1},
    {Table::filter, "SBOClass_Lock4000", "SBOClass_One4000", 9101905u, 5, 1},
    {Table::filter, "SBOClass_Area900", "SBOClass_Area600", 9101906u, 6, 1},
    {Table::effect, "SBOClass_HealPulse", "Item_HP_Recovery", 9101001u, 7, 4},
    {Table::effect, "SBOClass_SecondWind", "CheckHP_ATL_A", 9101002u, 11, 7},
    {Table::effect, "SBOClass_SecondWindHeal", "SBOClass_HealPulse", 9101003u, 18, 1},
    {Table::effect, "SBOClass_Sentry", "Item_Heal_Grenade_Area", 9101011u, 19, 7},
    {Table::effect, "SBOClass_SentryHit", "Item_Trap_Grenade_Explode_Damage_Fixed", 9101012u, 26, 3},
    {Table::effect, "SBOClass_ShieldUp", "Item_Buff_Defensive_MaxShield", 9101021u, 29, 3},
    {Table::effect, "SBOClass_ShieldFill", "ShieldRecover_PC", 9101022u, 32, 3},
    {Table::effect, "SBOClass_Brace", "FinalHPDamageReduceRate030_Infinite", 9101023u, 35, 4},
    {Table::effect, "SBOClass_Battery", "Test_BetaGaugeFull", 9101031u, 39, 2},
    {Table::effect, "SBOClass_Barrier", "M_Cocoon_Barrier", 9101032u, 41, 7},
    {Table::effect, "SBOClass_Ricochet", "P_Eve_Buff_HPRecoverWhenAttack", 9101041u, 48, 4},
    {Table::effect, "SBOClass_RicochetArea", "Item_Buff_Defensive_MaxShield", 9101042u, 52, 8},
    {Table::effect, "SBOClass_RicochetHit", "SBOClass_SentryHit", 9101043u, 60, 1},
    {Table::effect, "SBOClass_Shockwave", "SBOClass_RicochetArea", 9101044u, 61, 2},
    {Table::effect, "SBOClass_ShockwaveHit", "SBOClass_SentryHit", 9101045u, 63, 1},
    {Table::effect, "SBOClass_Scan", "SBOClass_Shockwave", 9101051u, 64, 2},
    {Table::effect, "SBOClass_Mark", "T_WeakPointDamage", 9101052u, 66, 6},
    {Table::effect, "SBOClass_LongShot", "SBOClass_Scan", 9101053u, 72, 3},
    {Table::effect, "SBOClass_LongShotHit", "SBOClass_SentryHit", 9101054u, 75, 1},
    {Table::effect, "SBOClass_ScanLock", "SBOClass_Scan", 9101055u, 76, 1},
    {Table::effect, "SBOClass_LongShotLock", "SBOClass_LongShot", 9101056u, 77, 1},
    {Table::effect, "SBOClass_Counter", "StoryEffect_IncreaseJustTime1", 9101061u, 78, 3},
    {Table::effect, "SBOClass_Surge", "SBOClass_Ricochet", 9101062u, 81, 3},
    {Table::effect, "SBOClass_SurgeHeal", "P_Eve_Buff_HPRecoverWhenAttack_GainHP", 9101063u, 84, 5},
    {Table::effect, "SBOClass_StasisA", "SBOClass_Scan", 9101071u, 89, 1},
    {Table::effect, "SBOClass_StasisB", "SBOClass_StasisA", 9101072u, 90, 1},
    {Table::effect, "SBOClass_StasisC", "SBOClass_StasisA", 9101073u, 91, 1},
    {Table::effect, "SBOClass_StasisALock", "SBOClass_StasisA", 9101074u, 92, 1},
    {Table::effect, "SBOClass_StasisBLock", "SBOClass_StasisB", 9101075u, 93, 1},
    {Table::effect, "SBOClass_StasisCLock", "SBOClass_StasisC", 9101076u, 94, 1},
    {Table::effect, "SBOClass_StasisA1", "MinimumHP_5p", 9101081u, 95, 9},
    {Table::effect, "SBOClass_StasisA2", "SBOClass_StasisA1", 9101082u, 104, 2},
    {Table::effect, "SBOClass_StasisA3", "SBOClass_StasisA1", 9101083u, 106, 2},
    {Table::effect, "SBOClass_StasisB1", "SBOClass_StasisA1", 9101084u, 108, 1},
    {Table::effect, "SBOClass_StasisB2", "SBOClass_StasisA2", 9101085u, 109, 1},
    {Table::effect, "SBOClass_StasisB3", "SBOClass_StasisA3", 9101086u, 110, 1},
    {Table::effect, "SBOClass_StasisC1", "SBOClass_StasisA1", 9101087u, 111, 1},
    {Table::effect, "SBOClass_StasisC2", "SBOClass_StasisA2", 9101088u, 112, 1},
    {Table::effect, "SBOClass_StasisC3", "SBOClass_StasisA3", 9101089u, 113, 1},
    {Table::effect, "SBOClass_Breaker", "SBOClass_Shockwave", 9101091u, 114, 1},
    {Table::effect, "SBOClass_BreakerHit", "Item_P_GrenadeAreaEffect_Percentage", 9101092u, 115, 2},
    {Table::effect, "SBOClass_BreakerBoss", "Item_P_GrenadeAreaEffect_Percentage_Boss", 9101093u, 117, 1},
    {Table::effect, "SBOClass_SlowA", "TestTimeSlow", 9101094u, 118, 4},
    {Table::effect, "SBOClass_SlowB", "SBOClass_SlowA", 9101095u, 122, 1},
    {Table::effect, "SBOClass_SlowC", "SBOClass_SlowA", 9101096u, 123, 1},
    {Table::effect, "SBOClass_HealSome", "SBOClass_HealPulse", 9101101u, 124, 1},
    {Table::effect, "SBOClass_ShieldSome", "SBOClass_ShieldFill", 9101102u, 125, 1},
    {Table::effect, "SBOClass_BetaSome", "SBOClass_Battery", 9101103u, 126, 1},
    {Table::effect, "SBOClass_HealPulse2", "SBOClass_HealPulse", 9101111u, 127, 1},
    {Table::effect, "SBOClass_AfterGlow", "SBOClass_HealPulse", 9101112u, 128, 2},
    {Table::effect, "SBOClass_SecondWind2", "SBOClass_SecondWind", 9101113u, 130, 1},
    {Table::effect, "SBOClass_SecondWindHeal3", "SBOClass_SecondWindHeal", 9101114u, 131, 1},
    {Table::effect, "SBOClass_SecondWind3", "SBOClass_SecondWind2", 9101115u, 132, 1},
    {Table::effect, "SBOClass_SecondWindHeal4", "SBOClass_SecondWindHeal3", 9101116u, 133, 1},
    {Table::effect, "SBOClass_SecondWind4", "SBOClass_SecondWind2", 9101117u, 134, 1},
    {Table::effect, "SBOClass_Sentry2", "SBOClass_Sentry", 9101121u, 135, 1},
    {Table::effect, "SBOClass_SentryHit3", "SBOClass_SentryHit", 9101122u, 136, 1},
    {Table::effect, "SBOClass_Sentry3", "SBOClass_Sentry2", 9101123u, 137, 1},
    {Table::effect, "SBOClass_Sentry4", "SBOClass_Sentry3", 9101124u, 138, 1},
    {Table::effect, "SBOClass_ShieldUp2", "SBOClass_ShieldUp", 9101131u, 139, 1},
    {Table::effect, "SBOClass_ShieldUp3", "SBOClass_ShieldUp2", 9101132u, 140, 1},
    {Table::effect, "SBOClass_Brace2", "SBOClass_Brace", 9101133u, 141, 1},
    {Table::effect, "SBOClass_Brace3", "SBOClass_Brace2", 9101134u, 142, 1},
    {Table::effect, "SBOClass_Battery2", "SBOClass_Battery", 9101141u, 143, 1},
    {Table::effect, "SBOClass_Barrier2", "SBOClass_Barrier", 9101142u, 144, 1},
    {Table::effect, "SBOClass_Cover", "SBOClass_Brace", 9101143u, 145, 3},
    {Table::effect, "SBOClass_Ricochet2", "SBOClass_Ricochet", 9101151u, 148, 1},
    {Table::effect, "SBOClass_RicochetArea3", "SBOClass_RicochetArea", 9101153u, 149, 1},
    {Table::effect, "SBOClass_Ricochet3", "SBOClass_Ricochet2", 9101154u, 150, 1},
    {Table::effect, "SBOClass_ShockHit2", "SBOClass_ShockwaveHit", 9101155u, 151, 1},
    {Table::effect, "SBOClass_Shock2", "SBOClass_Shockwave", 9101156u, 152, 1},
    {Table::effect, "SBOClass_Shock3", "SBOClass_Shock2", 9101157u, 153, 1},
    {Table::effect, "SBOClass_AttackUp", "SBOClass_Surge", 9101158u, 154, 3},
    {Table::effect, "SBOClass_Mark2", "SBOClass_Mark", 9101161u, 157, 1},
    {Table::effect, "SBOClass_Scan2", "SBOClass_Scan", 9101162u, 158, 1},
    {Table::effect, "SBOClass_Mark3", "SBOClass_Mark2", 9101163u, 159, 2},
    {Table::effect, "SBOClass_Scan3", "SBOClass_Scan2", 9101164u, 161, 1},
    {Table::effect, "SBOClass_ShotHit2", "SBOClass_LongShotHit", 9101165u, 162, 1},
    {Table::effect, "SBOClass_Shot2", "SBOClass_LongShot", 9101166u, 163, 1},
    {Table::effect, "SBOClass_Shot3", "SBOClass_Shot2", 9101167u, 164, 1},
    {Table::effect, "SBOClass_Counter2", "SBOClass_Counter", 9101171u, 165, 1},
    {Table::effect, "SBOClass_Counter3", "SBOClass_Counter2", 9101172u, 166, 1},
    {Table::effect, "SBOClass_Surge2", "SBOClass_Surge", 9101173u, 167, 1},
    {Table::effect, "SBOClass_Surge3", "SBOClass_Surge2", 9101174u, 168, 1},
    {Table::effect, "SBOClass_SurgeHeal4", "SBOClass_SurgeHeal", 9101175u, 169, 1},
    {Table::effect, "SBOClass_Surge4", "SBOClass_Surge3", 9101176u, 170, 1},
    {Table::effect, "SBOClass_BreakerHit2", "SBOClass_BreakerHit", 9101181u, 171, 1},
    {Table::effect, "SBOClass_BreakerBoss2", "SBOClass_BreakerBoss", 9101182u, 172, 1},
    {Table::effect, "SBOClass_Breaker2", "SBOClass_Breaker", 9101183u, 173, 1},
    {Table::effect, "SBOClass_Breaker3", "SBOClass_Breaker2", 9101184u, 174, 1},
    {Table::effect, "SBOClass_Scan2Lock", "SBOClass_Scan2", 9101191u, 175, 1},
    {Table::effect, "SBOClass_Scan3Lock", "SBOClass_Scan3", 9101192u, 176, 1},
    {Table::effect, "SBOClass_Shot2Lock", "SBOClass_Shot2", 9101193u, 177, 1},
    {Table::effect, "SBOClass_Shot3Lock", "SBOClass_Shot3", 9101194u, 178, 1},
    {Table::effect, "SBOClass_VitalHeal", "SBOClass_SurgeHeal", 9101195u, 179, 1},
    {Table::result, "SBOClass_VitalHit", "P_Eve_Sword_Burst_MeleeCombatBuff1_1_Hit1", 9102201u, 180, 1},
    {Table::step, "SBOClass_BurstCast", "P_Eve_Sword_Burst_MeleeCombatBuff1_1_Cast1", 9102101u, 181, 2},
    {Table::step, "SBOClass_BurstFinish", "P_Eve_Sword_Burst_MeleeCombatBuff1_1_Finish1", 9102102u, 183, 1},
    {Table::step, "SBOClass_VitalCast", "P_Eve_Sword_Burst_FinishAttack1_1_Cast1", 9102103u, 184, 1},
    {Table::step, "SBOClass_VitalBlow", "P_Eve_Sword_Burst_FinishAttack1_1_Hit1", 9102104u, 185, 1},
    {Table::skill, "SBOClass_Burst1", "P_Eve_Sword_Burst_MeleeCombatBuff1_1", 9102001u, 186, 3},
    {Table::skill, "SBOClass_Burst2", "P_Eve_Sword_Burst_MeleeCombatBuff1_1", 9102002u, 189, 3},
    {Table::skill, "SBOClass_Burst3", "P_Eve_Sword_Burst_MeleeCombatBuff1_1", 9102003u, 192, 3},
    {Table::skill, "SBOClass_Burst4", "P_Eve_Sword_Burst_MeleeCombatBuff1_1", 9102004u, 195, 3},
    {Table::skill, "SBOClass_VitalStrike", "P_Eve_Sword_Burst_FinishAttack1_1", 9102005u, 198, 8},
};
constexpr size_t kClassesRows = sizeof kClassesRecipe / sizeof kClassesRecipe[0];
static_assert(kClassesRows < 256, "a row index fits a byte");
constexpr Batch kClasses{"classes", kClassesRecipe, kClassesRows, kClassesPatches};

} // namespace sbo::lion
