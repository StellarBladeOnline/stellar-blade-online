// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Written by hand: three rows need no generator and no data file.
// Outlands' batch (kOutlandsRecipe; world/maps/outlands/data.lua lists the same rows for the read-back) holds one
// WorldTable row and two type-5 ZoneTable rows, so SB's URL warp reaches /Game/SBO_World/Outlands_P, the persistent
// level of the zSBO_Outlands test pak: the Online world map of the Wasteland, Exile's Road and the Great Desert. That
// pak is built outside the repository and never shipped with the mod.
//
// The world row SBO_Outlands is a copy of CombatTestMapMk2 (1003, SBO Xion's donor: only UMapPath and FileSuffix
// exist) with UMapPath naming the test pak's level. The zone rows are copies of SB's open-world play zones, which give
// EVE P_Eve_ExtraSprint on enter (EnterZoneEffects at +0xb8, EnterZoneEffectTargetType Player at +0xb0, both kept):
// Zone_SBO_Outlands_WL of Zone_WLA_10 (1410, the Wasteland part) and Zone_SBO_Outlands_GD of Zone_WLB_10 (1510, the
// Great Desert part). Both donors are Zone_Public with no StartPointAlias, no LoadLevels, no TransitZone, no
// AdditiveDesignLevel and bRestoreLevelWhenLeave true, the value SBO Xion's donor Zone_NK_Boss_Scarlet holds too, so it
// is not patched. Their events are SB's (Zone_WLA_10: four EnterEvents, among them the character spawn
// WLA_10_E_CharS_264, plus the ActiveEvents WLA_10_E_ActorEff_030; Zone_WLB_10: nine EnterEvents): the copies get empty
// EnterEvents and ActiveEvents (LeaveEvents, DeactiveEvents and ZoneSpawnEvents are empty in both donors already) and
// NpcTransitType None in place of TargetEnemy, as SBO Xion's donor holds. Each copy gets WorldAlias SBO_Outlands and
// ZoneType 5, Zone_BossChallenge: SB keeps an asked zone of that type at the arrival with no SBZoneVolume at the place,
// refuses its own zone warp there and queues no save (world/maps/outlands/outlands.h). The world row comes first, so a
// zone never names a world row that is not in yet. SB's world rows WasteLandA and WasteLandB and their zones are not
// touched.
//
// IDs World 7133, Zone 1000133 and 1000134. All three are free on build 26123051 (WorldTable 50 rows, highest ID 7000;
// ZoneTable 199 rows, highest ID 999992; the tables of the paks read on 16 December 2026). SBO holds 7121-7125, 7131,
// 7132 and 1000121-1000125, 1000131, 1000132. An SB update that takes an ID refuses the batch (Why::id). No name ends
// in _<digits>: the warp sends FName number 0.
// Offsets read in Ghidra on build 26123051: SBWorldTableProperty's UMapPath at +0x18 (as world/maps/sboxion's and the
// hall lobbies' rows); SBZoneTableProperty (FStructParams 0x146db3840, size 0x150, its 45 property records from
// 0x145e011e0) WorldAlias +0x14 (FName), ZoneType +0x25 (byte), NpcTransitType +0x26 (byte; ESBZoneNpcTransitType's
// enumerators at 0x145e29380: ESBZoneObjectTransitType_None 0, _TargetEnemy 1), EnterEvents +0x60 and ActiveEvents
// +0x80 (TArray<FName>).
#pragma once

#include "rows/rows.h"

namespace sbo::lion {

constexpr Patch kOutlandsPatches[] = {
    {0x18, Kind::string, 0, "/Game/SBO_World/Outlands_P.Outlands_P"}, // UMapPath (SBO_Outlands)
    // Zone_SBO_Outlands_WL
    {0x14, Kind::name, 0, "SBO_Outlands"}, // WorldAlias
    {0x25, Kind::u8, 5, nullptr},          // ZoneType Zone_BossChallenge
    {0x26, Kind::u8, 0, nullptr},          // NpcTransitType None
    {0x60, Kind::names, 0, ""},            // EnterEvents: none
    {0x80, Kind::names, 0, ""},            // ActiveEvents: none
    // Zone_SBO_Outlands_GD
    {0x14, Kind::name, 0, "SBO_Outlands"}, // WorldAlias
    {0x25, Kind::u8, 5, nullptr},          // ZoneType Zone_BossChallenge
    {0x26, Kind::u8, 0, nullptr},          // NpcTransitType None
    {0x60, Kind::names, 0, ""},            // EnterEvents: none
    {0x80, Kind::names, 0, ""},            // ActiveEvents: none
};
constexpr Row kOutlandsRecipe[] = {
    {Table::world, "SBO_Outlands", "CombatTestMapMk2", 7133u, 0, 1},
    {Table::zone, "Zone_SBO_Outlands_WL", "Zone_WLA_10", 1000133u, 1, 5},
    {Table::zone, "Zone_SBO_Outlands_GD", "Zone_WLB_10", 1000134u, 6, 5},
};
constexpr size_t kOutlandsRows = sizeof kOutlandsRecipe / sizeof kOutlandsRecipe[0];
static_assert(kOutlandsRows < 256, "a row index fits a byte");
constexpr Batch kOutlands{"outlands", kOutlandsRecipe, kOutlandsRows, kOutlandsPatches};

} // namespace sbo::lion
