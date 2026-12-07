// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Written by hand: three rows need no generator and no data file.
// The Online map's batch (kOnlinemapRecipe; online/entry/map/data.lua lists the same rows for the read-back) holds one
// WorldTable row, one type-5 ZoneTable row and one ZoneEnvSpawnTable row, so a load of the Online shell whose camp
// names the env row lands on /Game/SBO_Online/Online_Studio, the persistent level of the zSBO_Online pak (SB's menu
// studio and its light volume, nothing else). That pak is built outside the repository.
//
// How SB picks the level of a load (read in Ghidra on build 26123051): the save parse 0x141cd98a0 puts PlayerActor's
// CampEnvSpawnAlias at client +0xcc. The load 0x141cd8230 looks it up in ZoneEnvSpawnTable (0x141a9b420 at
// 0x141cd8600, LEA of +0xcc at 0x141cd85f9) and takes ZoneList[0] (row +0x20, count +0x28) as the zone. The zone row
// (0x141a9c8c0, ZoneTable) gives WorldAlias +0x14 to client +0x60 (0x141cd8b83). 0x141c9e440 compares that world
// row's UMapPath +0x18 with the loaded map and starts the level change when they differ (0x141cd8c08). The save's
// bEnableSnapShot (USBSaveGame +0x8c, its SetBitFunc 0x142676c10) would take SnapShotZoneAlias (+0x90) instead
// (0x141cd8639). The class constructor 0x14263c350 clears both. online/saves/shell.h drops the two tags from the shell.
//
// The world row SBO_Online is a copy of CombatTestMapMk2 (1003: only UMapPath and FileSuffix) with UMapPath naming the
// pak's level. The zone row Zone_SBO_Online is a copy of Zone_NK_Boss_Scarlet (3191: type 5 BossChallenge,
// StartPointAlias None, AdditiveDesignLevel empty) with WorldAlias naming the world row, ZoneType 5 written again as a
// guard (SB queues no save in it; the arrival keeps a type-5 zone with no zone volume in the level) and
// StartPointAlias the pak's spawn point SBO_OnlineStudio. The env row SBO_Online_Arrival, the shell's camp, is a copy
// of TrainTest_EnvS_104 (110032104: a plain marker with no EnvBPPath, no Interaction, no EnvAlias, InitStateTag None,
// SaveType None) with ZoneList the zone row and EnvActorName its own name, as every shipped row has; SaveType None is
// written again as a guard: nothing goes into a save. The world row comes first, then the zone, then the env row, so no
// row names one not in yet.
//
// IDs World 7132, Zone 1000132 and Env 4000000001, free on build 26123051 (WorldTable 50 rows, highest ID 7000;
// ZoneTable 199 rows, highest 999992; ZoneEnvSpawnTable 4430 rows, highest 3305032001; the pak JSON of the build).
// The hall lobbies hold 7121-7125 and keep 7126-7130, SBO Xion 7131. An SB update that takes an ID refuses the batch
// (Why::id). No name ends in _<digits>. Offsets read in Ghidra on build 26123051 from the property params:
// SBWorldTableProperty (FStructParams 0x146db3890, 0x30 bytes) Id +0x10, UMapPath +0x18 (FString), FileSuffix +0x28;
// SBZoneTableProperty (0x146db3840, 0x150 bytes) Id +0x10, WorldAlias +0x14, ZoneType +0x25 (byte enum),
// StartPointAlias +0x30 (FString); SBZoneEnvSpawnTableProperty (0x146db2d00, 0x508 bytes) Id +0x10, ZoneList +0x20
// (TArray<FName>), EnvActorName +0x30, SaveType +0x6c (byte enum).
#pragma once

#include "rows/rows.h"

namespace sbo::lion {

constexpr Patch kOnlinemapPatches[] = {
    {0x18, Kind::string, 0, "/Game/SBO_Online/Online_Studio.Online_Studio"}, // UMapPath (SBO_Online)
    // Zone_SBO_Online
    {0x14, Kind::name, 0, "SBO_Online"}, // WorldAlias
    {0x25, Kind::u8, 5, nullptr}, // ZoneType Zone_BossChallenge, the donor's
    {0x30, Kind::string, 0, "SBO_OnlineStudio"}, // StartPointAlias
    // SBO_Online_Arrival
    {0x20, Kind::names, 0, "Zone_SBO_Online"}, // ZoneList
    {0x30, Kind::name, 0, "SBO_Online_Arrival"}, // EnvActorName
    {0x6c, Kind::u8, 0, nullptr}, // SaveType None, the donor's
};
constexpr Row kOnlinemapRecipe[] = {
    {Table::world, "SBO_Online", "CombatTestMapMk2", 7132u, 0, 1},
    {Table::zone, "Zone_SBO_Online", "Zone_NK_Boss_Scarlet", 1000132u, 1, 3},
    {Table::env, "SBO_Online_Arrival", "TrainTest_EnvS_104", 4000000001u, 4, 3},
};
constexpr size_t kOnlinemapRows = sizeof kOnlinemapRecipe / sizeof kOnlinemapRecipe[0];
static_assert(kOnlinemapRows < 256, "a row index fits a byte");
constexpr Batch kOnlinemap{"onlinemap", kOnlinemapRecipe, kOnlinemapRows, kOnlinemapPatches};

} // namespace sbo::lion
