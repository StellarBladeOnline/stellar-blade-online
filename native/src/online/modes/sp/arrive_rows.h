// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Written by hand. mod/.../online/modes/sp/rows/arrive.lua lists the same rows for the read-back.
// The arrivals of Survival Protocol's enemies (batch kArrive): five EffectTable rows, one for each class with a
// digging-out show of its own. SP's main.lua (rlArriveBody) gives one by GUID to the body it is about to show. The row
// plays the show and holds the AI and all damage for 1.1 s, then runs out by itself. So no enemy can stay blocked. A
// batch of its own: a refused one leaves SP's runs alone.
//
// The template is the shipped row M_Common_WarpStart (5000055), read in the table dump of build 26123051: target Self,
// ActorState1 to 4 BlockAI, NoDamageNoHit, NotTPSAutoTargeted and NotTPSMagnet, LifeType IndependentTime, no stat, no
// Flag, Overlap Unique, no show. The game ships M_BodyBag_SummonedByProjectile (5041011), a row that plays a spawn show
// on a monster through ActiveShowPath the same way, with the path in the same form.
//
// The shows are the game's own, read from its assets: Antlion 1.4 s, Hydra 2.05 s, LesserLurker 1.73 s, Lurkers 1.87 s
// with their hit at 0.55 s. bKeepPlayedShowWhenDeactive lets a show run on after the row, so the enemy may attack
// before the last part of it. shortcut: the 1.1 s are calculated from the shows' keys, not seen in game; change LifeTime
// here and RL_ARRIVE_ROW_S in main.lua together after the first film.
//
// IDs 9106001 to 9106005 are free in the shipped table and in every batch of SBO. An SB update that takes one refuses
// the batch (Why::id). Offsets read in Ghidra on build 26123051 from the property params of SBEffectTableProperty
// (FStructParams 0x146db3b10): Flag 0x145dfae18, ConditionActive_ActorType1 0x145dfa928, LifeTime 0x145df88b8,
// ActiveShowPath 0x145df9ac0. bKeepPlayedShowWhenDeactive's setter 0x1426cb540 writes the byte +0x24a. ESBActorType
// Monster is 3.
#pragma once

#include "rows/rows.h"

namespace sbo::lion {

constexpr Patch kArrivePatches[] = {
    // SBOArrive_Antlion
    {0x014, Kind::name, 0, "SBOArrive"}, // Flag
    {0x068, Kind::u8, 3, nullptr},       // ConditionActive_ActorType1
    {0x19c, Kind::f32, 1.1f, nullptr},   // LifeTime
    {0x24a, Kind::u8, 1, nullptr},       // bKeepPlayedShowWhenDeactive
    {0x250, Kind::string, 0, "CH_M_NA_11_Antlion/Basic/M_Antlion_SpawnShow_01"}, // ActiveShowPath
    // SBOArrive_Hydra
    {0x014, Kind::name, 0, "SBOArrive"}, // Flag
    {0x068, Kind::u8, 3, nullptr},       // ConditionActive_ActorType1
    {0x19c, Kind::f32, 1.1f, nullptr},   // LifeTime
    {0x24a, Kind::u8, 1, nullptr},       // bKeepPlayedShowWhenDeactive
    {0x250, Kind::string, 0, "CH_M_NA_09_Hydra/Basic/M_HydraB_SpawnShow_01"}, // ActiveShowPath
    // SBOArrive_LesserLurker
    {0x014, Kind::name, 0, "SBOArrive"}, // Flag
    {0x068, Kind::u8, 3, nullptr},       // ConditionActive_ActorType1
    {0x19c, Kind::f32, 1.1f, nullptr},   // LifeTime
    {0x24a, Kind::u8, 1, nullptr},       // bKeepPlayedShowWhenDeactive
    {0x250, Kind::string, 0, "CH_M_NA_47_LesserLurker/Basic/M_LesserLurker_SpawnShow_01"}, // ActiveShowPath
    // SBOArrive_LurkerA
    {0x014, Kind::name, 0, "SBOArrive"}, // Flag
    {0x068, Kind::u8, 3, nullptr},       // ConditionActive_ActorType1
    {0x19c, Kind::f32, 1.1f, nullptr},   // LifeTime
    {0x24a, Kind::u8, 1, nullptr},       // bKeepPlayedShowWhenDeactive
    {0x250, Kind::string, 0, "CH_M_NA_45_Lurker/Skill/M_LurkerA_SuddenlyAppear"}, // ActiveShowPath
    // SBOArrive_LurkerB
    {0x014, Kind::name, 0, "SBOArrive"}, // Flag
    {0x068, Kind::u8, 3, nullptr},       // ConditionActive_ActorType1
    {0x19c, Kind::f32, 1.1f, nullptr},   // LifeTime
    {0x24a, Kind::u8, 1, nullptr},       // bKeepPlayedShowWhenDeactive
    {0x250, Kind::string, 0, "CH_M_NA_45_Lurker/Skill/M_LurkerB_SuddenlyAppear"}, // ActiveShowPath
};
constexpr Row kArriveRecipe[] = {
    {Table::effect, "SBOArrive_Antlion", "M_Common_WarpStart", 9106001u, 0, 5},
    {Table::effect, "SBOArrive_Hydra", "M_Common_WarpStart", 9106002u, 5, 5},
    {Table::effect, "SBOArrive_LesserLurker", "M_Common_WarpStart", 9106003u, 10, 5},
    {Table::effect, "SBOArrive_LurkerA", "M_Common_WarpStart", 9106004u, 15, 5},
    {Table::effect, "SBOArrive_LurkerB", "M_Common_WarpStart", 9106005u, 20, 5},
};
constexpr size_t kArriveRows = sizeof kArriveRecipe / sizeof kArriveRecipe[0];
constexpr Batch kArrive{"arrive", kArriveRecipe, kArriveRows, kArrivePatches};

} // namespace sbo::lion
