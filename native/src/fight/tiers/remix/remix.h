// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// World tiers' enemy remixes: from Dusk on a spawn row's enemy is sometimes made as a later-game enemy of the same
// body class and rank. remix_game.inc changes the character ID SB passes to NewActor. This file decides which ID.
// Pure: no Windows type, no game call. tests/native/fight/tiers/remix/remix_test.cpp checks it.
//
// The facts (build 26123051, read in Ghidra):
// - SpawnRequest::Execute 0x141c11ce0 (SpawnRequest vtable 0x145c15e98, slot +8) finds the spawn row by name
//   (0x141c11d0c), takes CharacterAlias[SpawnIndex] (row +0x20) and its CharacterTable row (0x141c11d79). It reads the
//   character ID once (0x141c11dd6: MOV R14D,[R14+0x10]) and passes it in EDX (0x141c11e2e) to NewActor 0x141ad24d0
//   at the call 0x141c11e66. The stack arguments there: +0x30 the row's Id (EventSpawnId), +0x38 the request's
//   SpawnIndex as a byte (SIL), +0x40 the row's +0x14 field. R8 is the request's place (+0xc). After the call Execute
//   reads neither the alias nor R14D again (R14D is reset at 0x141c11e73). Everything SB hangs on the row (patrol
//   path, AI group, rewards, respawn, death events) is found again by EventSpawnId and SpawnIndex.
// - The 16 bytes from 0x141c11e60 hold the whole call: 28 44 88 7c 24 20 e8 65 06 ec ff 4c 8b e0 48 85. The call's
//   rel32 is bytes 7 to 10. Before Execute, 0x141c11821 to 0x141c1182f are 15 int3 bytes after the RET at 0x141c11820
//   (48 83 c4 20 41 5e c3 from 0x141c1181a), before the function at 0x141c11830. Nothing refers to 0x141c11821.
// - The spawn row (EventSpawnTable, struct params 0x145e044e0 to 0x145e04778, offset at param +0x24): Id +0x10,
//   SpawnPointName +0x14 (FName), SpawnType +0x30 (a byte of ESBZoneSpawnType: ESBSpawn_EnterZone 0, ZoneEvent 1,
//   QuestEvent 2, enum params 0x146d349b0), Zone +0x34 (FName), bSpawnToActive +0x4a (Spawn 0x141caa350 reads it at
//   0x141caaeee: 0 parks the actor), EventOnSpawning +0x60 (count +0x68), SpawnShow +0xa0 (FString, count +0xa8),
//   TagName +0xd4 (FName), AIGroupAlias +0xe0 (FName), SpawnEffectList +0x1b8 (count +0x1c0). EventOnDead, EventOnBattle,
//   EventFirstTimeOnBattle and ConditionsTrigger: fight/tiers/tiers.h's row_of.
// - An FName is None when its first word is the None index SB keeps at 0x147017b00 and its number is 0 (Execute's own
//   test at 0x141c11d50).
// - 0x1422925c0(unused, spawn point FName, formation index, out place, out rotation) finds a spawn point by name
//   (0x1425ba630) in the registry at [0x1470373c8] +0x58 +0x28 and writes its place (0x14258eb60). It returns 1 when it
//   found one, 0 without the registry or the point. SB's zone spawn 0x141ad2fa0 calls it at 0x141ad3a49.
//
// The tables of build 26123051 (CharacterTable, CharacterAppearanceTable, EventSpawnTable; not in Ghidra, read from the
// build's base paks for facts_remix.md and read again for this file): each list below says what it holds.
#pragma once

#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <iterator>
#include <string>

#include "fight/tiers/tiers.h" // Rng, spawn_rng, row_of, kTiers

namespace sbo::fight::tiers::remix {

constexpr uint64_t kCall = 0x141c11e66; // SpawnRequest::Execute's CALL NewActor (FUN_141c11ce0 + 0x186)
constexpr uint64_t kBlock = kCall & ~uint64_t(0xf); // 0x141c11e60, the 16-byte block that holds the whole call
constexpr size_t kCallAt = size_t(kCall - kBlock), kCallSize = 5;
// The call's rel32 to the int3 pad 0x141c11821 (0x141c11821 - 0x141c11e6b), and that pad.
constexpr int32_t kPadRel = -0x64a;
constexpr uint64_t kPad = kCall + kCallSize + kPadRel;
constexpr size_t kPadFree = 15, kFarJump = 12; // int3 bytes there; the far jump's size
constexpr uint8_t kOldBlock[16] = {0x28, 0x44, 0x88, 0x7c, 0x24, 0x20, 0xe8, 0x65,
                                   0x06, 0xec, 0xff, 0x4c, 0x8b, 0xe0, 0x48, 0x85};
// The 7 bytes before the pad: add rsp,0x20; pop r14; ret (0x141c1181a to 0x141c11820).
constexpr uint8_t kBeforePad[7] = {0x48, 0x83, 0xc4, 0x20, 0x41, 0x5e, 0xc3};
constexpr uint64_t kSpawnPlace = 0x1422925c0; // the spawn point's place by its name (above)

// The row block the hook reads, from the row's start.
constexpr size_t kRowRead = 0x1c4;
constexpr size_t kSpawnPoint = 0x14, kSpawnType = 0x30, kZone = 0x34, kSpawnToActive = 0x4a, kOnSpawning = 0x68,
                 kShowCount = 0xa8, kTag = 0xd4, kAiGroup = 0xe0, kEffectCount = 0x1c0;
constexpr uint8_t kEnterZone = 0;
static_assert(kRowRead >= tiers::kRowRead);

// By difficulty tier (0 none, 1 Dawn to 6 Extinction), our own numbers (Schizo, 15 December: remixes must be seen from
// the first remix tier and ramp up by tier). Dawn keeps the game's own enemies.
// kChance: how many of 1000 eligible spawns become a remix. kTypes: guest bodies per area and rank. kBodyCap: guest
// bodies per area over its three ranks. kElite: how many of 1000 remixes take a guest one rank higher.
constexpr uint32_t kChance[kTiers + 1] = {0, 0, 250, 350, 450, 550, 700};
constexpr uint32_t kTypes[kTiers + 1] = {0, 0, 2, 2, 3, 3, 4};
constexpr uint32_t kBodyCap[kTiers + 1] = {0, 0, 3, 4, 5, 6, 8};
constexpr uint32_t kElite[kTiers + 1] = {0, 0, 0, 0, 100, 200, 300};
constexpr uint32_t kMaxTypes = 4;
constexpr uint8_t kFromTier = 2; // Dusk
// Salts: the remix draws apart from the tier roll (the same seed and spawn key) and from each other.
constexpr uint32_t kRollSalt = 0x52454d58, kPickSalt = 0x5049434b, kSlotSalt = 0x534c4f54, kEliteSalt = 0x454c4954;
constexpr float kBossCm = 5000.f; // design 2.4: nothing is remixed within 50 m of a boss's spawn point

// A body that may be replaced or come as a remix. area: the story order of its area (facts_remix.md 5.2): 0 Eidos 7,
// 1 Altess Levoire, 2 Wasteland, 3 Matrix 11, 4 Great Desert, 5 Abyss Levoire and the night areas (DEDN, WLAN, UMEN:
// our choice, by their stats), 6 Spire 4, 7 Eidos 9 (DEDA). rank: CharacterTable Rank Normal1 to Normal3. hp:
// CharacterTable MaxHP. model: its RefAppearance (CharacterAppearanceTable row).
struct Body {
  uint32_t id;
  uint8_t area, rank;
  uint32_t hp;
  const char *model;
  const char *name; // its CharacterTable row name
};
// The originals a remix may replace: the CharacterTable rows of rank Normal1 to Normal3 and ActorType Monster whose
// appearance has the movement capsule of class A (55 cm radius, 65 cm half height: facts_remix.md 5.1), in the areas
// above. Left out: the start-pose and story variants (Sitting, LieDown, Stanby, UnderGround, Locked, RangeOnly, _Seq)
// and the generic, NIKKE, test and training rows.
constexpr Body kOriginals[] = {
    {15040001, 0, 2, 6500, "M_StatueA", "DED_M_StatueA_01"},
    {15040002, 0, 2, 12500, "M_StatueA", "DED_M_StatueA_02"},
    {15040101, 0, 3, 11500, "M_StatueB", "DED_M_StatueB_01"},
    {15040201, 0, 1, 3360, "M_StatueC", "DED_M_StatueC_01"},
    {25016001, 3, 3, 22000, "M_SkullHammer", "UME_M_SkullHammer_01"},
    {25016103, 3, 3, 22000, "M_SkullHammer", "UME_M_SkullHammerAlone_01"},
    {25016104, 3, 3, 22000, "M_SkullHammer", "UME_M_SkullHammerAlone_02"},
    {25017001, 3, 2, 12500, "M_SkullSword", "UME_M_SkullSword_01"},
    {25017301, 3, 2, 12500, "M_SkullSword", "UME_M_SkullSwordAlone_01"},
    {25018001, 3, 2, 10000, "M_SkullSpear", "UME_M_SkullSpear_01"},
    {25018301, 3, 2, 10000, "M_SkullSpear", "UME_M_SkullSpearAlone_01"},
    {25019001, 3, 1, 5040, "M_SkullGunner", "UME_M_SkullGunner_01"},
    {25019301, 3, 1, 5040, "M_SkullGunner", "UME_M_SkullGunnerAlone_01"},
    {35030101, 6, 2, 28700, "M_LumpWhite", "SE_M_LumpWhite_01"},
    {45030201, 2, 2, 8500, "M_LumpB", "WLA_M_LumpB_01"},
    {45034001, 2, 2, 8500, "M_SunFlower", "WLA_M_SunFlower_01"},
    {45035001, 2, 1, 4900, "M_LabMutant", "WLA_M_LabMutant_01"},
    {45037001, 2, 2, 8500, "M_HunchbackA", "WLA_M_HunchbackA_01"},
    {45037101, 2, 3, 15000, "M_HunchbackB", "WLA_M_HunchbackB_01"},
    {45044001, 2, 2, 8500, "M_HedgeBoarA", "WLA_M_HedgeBoarA_01"},
    {45044101, 2, 2, 12750, "M_HedgeBoarB", "WLA_M_HedgeBoarB_01"},
    {45048001, 2, 2, 6800, "M_DroidTurret", "WLA_M_DroidTurret_01"},
    {45048002, 2, 2, 6800, "M_DroidTurret", "WLA_M_DroidTurret_02"},
    {45049001, 2, 3, 15000, "M_DroidOld", "WLA_M_DroidOld_01"},
    {45051001, 2, 2, 8500, "M_Beholder", "WLA_M_Beholder_01"},
    {55035001, 4, 1, 8400, "M_LabMutant", "WLB_M_LabMutant_01"},
    {55037001, 4, 2, 15660, "M_HunchbackA", "WLB_M_HunchbackA_01"},
    {55037101, 4, 3, 26010, "M_HunchbackB", "WLB_M_HunchbackB_01"},
    {55045001, 4, 1, 8400, "M_LurkerA", "WLB_M_LurkerA_01"},
    {55045201, 4, 2, 15660, "M_LurkerB", "WLB_M_LurkerB_01"},
    {55048001, 4, 2, 12528, "M_DroidTurret", "WLB_M_DroidTurret_01"},
    {55049001, 4, 3, 26010, "M_DroidOld", "WLB_M_DroidOld_01"},
    {55099001, 4, 1, 6720, "M_StatueD", "WLB_M_StatueD_01"},
    {85035001, 1, 1, 4390, "M_LabMutant", "ATL_M_LabMutant_01"},
    {85035002, 1, 1, 4390, "M_LabMutant", "ATL_M_LabMutant_02"},
    {85037001, 1, 2, 8260, "M_HunchbackA", "ATL_M_HunchbackA_01"},
    {85037101, 1, 3, 11860, "M_HunchbackB", "ATL_M_HunchbackB_01"},
    {105040001, 5, 2, 9360, "M_StatueA", "DEDN_M_StatueA_01"},
    {105040101, 5, 3, 24760, "M_StatueB", "DEDN_M_StatueB_01"},
    {115035001, 5, 1, 6340, "M_LabMutant", "AYL_M_LabMutant_01"},
    {115035002, 5, 1, 6340, "M_LabMutant", "AYL_M_LabMutant_02"},
    {115035003, 5, 1, 6340, "M_LabMutant", "AYL_M_LabMutant_03"},
    {115035004, 5, 1, 6340, "M_LabMutant", "AYL_M_LabMutant_04"},
    {115037001, 5, 2, 12210, "M_HunchbackA", "AYL_M_HunchbackA_01"},
    {115037101, 5, 3, 17940, "M_HunchbackB", "AYL_M_HunchbackB_01"},
    {115037102, 5, 3, 17940, "M_HunchbackB", "AYL_M_HunchbackB_02"},
    {125040201, 7, 1, 8640, "M_StatueC", "DEDA_M_StatueC_01"},
    {135016001, 5, 3, 24800, "M_SkullHammer", "UMEN_M_SkullHammer_01"},
    {135018001, 5, 2, 16510, "M_SkullSpear", "UMEN_M_SkullSpear_01"},
    {135019001, 5, 1, 8550, "M_SkullGunner", "UMEN_M_SkullGunner_01"},
    {145035001, 5, 1, 8370, "M_LabMutant", "WLAN_M_LabMutant_01"},
    {145037001, 5, 2, 15440, "M_HunchbackA", "WLAN_M_HunchbackA_01"},
    {145037101, 5, 3, 30300, "M_HunchbackB", "WLAN_M_HunchbackB_01"},
    {145044001, 5, 2, 8190, "M_HedgeBoarA", "WLAN_M_HedgeBoarA_01"},
    {145044101, 5, 2, 9360, "M_HedgeBoarB", "WLAN_M_HedgeBoarB_01"},
};
// The remixes: facts_remix.md 5.2's class A bodies of each area, one row each. Held back until a game test shows they
// walk: the DroidTurrets, SunFlower and Beholder. path: the blueprint class SB makes the body from (the appearance
// row's CharacterAssetPath), as an object path for SB's async load.
struct Guest {
  Body body;
  const char *path;
};
constexpr Guest kGuests[] = {
    {{15040201, 0, 1, 3360, "M_StatueC", "DED_M_StatueC_01"},
     "/Game/Art/Character/Monster/CH_M_NA_40/BluePrints/CH_M_NA_40_Type_C_Blueprint.CH_M_NA_40_Type_C_Blueprint_C"},
    {{15040001, 0, 2, 6500, "M_StatueA", "DED_M_StatueA_01"},
     "/Game/Art/Character/Monster/CH_M_NA_40/BluePrints/CH_M_NA_40_Blueprint.CH_M_NA_40_Blueprint_C"},
    {{15040101, 0, 3, 11500, "M_StatueB", "DED_M_StatueB_01"},
     "/Game/Art/Character/Monster/CH_M_NA_40/BluePrints/CH_M_NA_40_Type_B_Blueprint.CH_M_NA_40_Type_B_Blueprint_C"},
    {{85035001, 1, 1, 4390, "M_LabMutant", "ATL_M_LabMutant_01"},
     "/Game/Art/Character/Monster/CH_M_NA_35/Blueprints/CH_M_NA_35_Blueprint.CH_M_NA_35_Blueprint_C"},
    {{85037001, 1, 2, 8260, "M_HunchbackA", "ATL_M_HunchbackA_01"},
     "/Game/Art/Character/Monster/CH_M_NA_37/Blueprints/CH_M_NA_37_Blueprint.CH_M_NA_37_Blueprint_C"},
    {{85037101, 1, 3, 11860, "M_HunchbackB", "ATL_M_HunchbackB_01"},
     "/Game/Art/Character/Monster/CH_M_NA_37/Blueprints/CH_M_NA_37_Type_B_Blueprint.CH_M_NA_37_Type_B_Blueprint_C"},
    {{45035001, 2, 1, 4900, "M_LabMutant", "WLA_M_LabMutant_01"},
     "/Game/Art/Character/Monster/CH_M_NA_35/Blueprints/CH_M_NA_35_Blueprint.CH_M_NA_35_Blueprint_C"},
    {{45044001, 2, 2, 8500, "M_HedgeBoarA", "WLA_M_HedgeBoarA_01"},
     "/Game/Art/Character/Monster/CH_M_NA_44/Blueprints/CH_M_NA_44_Blueprint.CH_M_NA_44_Blueprint_C"},
    {{45044101, 2, 2, 12750, "M_HedgeBoarB", "WLA_M_HedgeBoarB_01"},
     "/Game/Art/Character/Monster/CH_M_NA_44/Blueprints/CH_M_NA_44_Type_B_Blueprint.CH_M_NA_44_Type_B_Blueprint_C"},
    {{45037001, 2, 2, 8500, "M_HunchbackA", "WLA_M_HunchbackA_01"},
     "/Game/Art/Character/Monster/CH_M_NA_37/Blueprints/CH_M_NA_37_Blueprint.CH_M_NA_37_Blueprint_C"},
    {{45030201, 2, 2, 8500, "M_LumpB", "WLA_M_LumpB_01"},
     "/Game/Art/Character/Monster/CH_M_NA_30/BluePrints/CH_M_NA_30_TypeB_Blueprint.CH_M_NA_30_TypeB_Blueprint_C"},
    {{45037101, 2, 3, 15000, "M_HunchbackB", "WLA_M_HunchbackB_01"},
     "/Game/Art/Character/Monster/CH_M_NA_37/Blueprints/CH_M_NA_37_Type_B_Blueprint.CH_M_NA_37_Type_B_Blueprint_C"},
    {{45049001, 2, 3, 15000, "M_DroidOld", "WLA_M_DroidOld_01"},
     "/Game/Art/Character/Monster/CH_M_NA_49/Blueprints/CH_M_NA_49_Blueprint.CH_M_NA_49_Blueprint_C"},
    {{25019001, 3, 1, 5040, "M_SkullGunner", "UME_M_SkullGunner_01"},
     "/Game/Art/Character/Monster/CH_M_NA_19/BluePrints/CH_M_NA_19_Blueprint.CH_M_NA_19_Blueprint_C"},
    {{25017001, 3, 2, 12500, "M_SkullSword", "UME_M_SkullSword_01"},
     "/Game/Art/Character/Monster/CH_M_NA_17/BluePrints/CH_M_NA_17_Blueprint.CH_M_NA_17_Blueprint_C"},
    {{25018001, 3, 2, 10000, "M_SkullSpear", "UME_M_SkullSpear_01"},
     "/Game/Art/Character/Monster/CH_M_NA_18/BluePrints/CH_M_NA_18_Blueprint.CH_M_NA_18_Blueprint_C"},
    {{25016001, 3, 3, 22000, "M_SkullHammer", "UME_M_SkullHammer_01"},
     "/Game/Art/Character/Monster/CH_M_NA_16/BluePrints/CH_M_NA_16_Blueprint.CH_M_NA_16_Blueprint_C"},
    {{55045001, 4, 1, 8400, "M_LurkerA", "WLB_M_LurkerA_01"},
     "/Game/Art/Character/Monster/CH_M_NA_45/Blueprints/CH_M_NA_45_Blueprint.CH_M_NA_45_Blueprint_C"},
    {{55099001, 4, 1, 6720, "M_StatueD", "WLB_M_StatueD_01"},
     "/Game/Art/Character/Monster/CH_M_NA_40/BluePrints/CH_M_NA_40_Type_D_Blueprint.CH_M_NA_40_Type_D_Blueprint_C"},
    {{55045201, 4, 2, 15660, "M_LurkerB", "WLB_M_LurkerB_01"},
     "/Game/Art/Character/Monster/CH_M_NA_45/Blueprints/CH_M_NA_45_Type_B_Blueprint.CH_M_NA_45_Type_B_Blueprint_C"},
    {{55049001, 4, 3, 26010, "M_DroidOld", "WLB_M_DroidOld_01"},
     "/Game/Art/Character/Monster/CH_M_NA_49/Blueprints/CH_M_NA_49_Blueprint.CH_M_NA_49_Blueprint_C"},
    {{115035001, 5, 1, 6340, "M_LabMutant", "AYL_M_LabMutant_01"},
     "/Game/Art/Character/Monster/CH_M_NA_35/Blueprints/CH_M_NA_35_Blueprint.CH_M_NA_35_Blueprint_C"},
    {{115037101, 5, 3, 17940, "M_HunchbackB", "AYL_M_HunchbackB_01"},
     "/Game/Art/Character/Monster/CH_M_NA_37/Blueprints/CH_M_NA_37_Type_B_Blueprint.CH_M_NA_37_Type_B_Blueprint_C"},
    {{35030101, 6, 2, 28700, "M_LumpWhite", "SE_M_LumpWhite_01"},
     "/Game/Art/Character/Monster/CH_M_NA_30/BluePrints/CH_M_NA_30_Var1_Blueprint.CH_M_NA_30_Var1_Blueprint_C"},
};
constexpr size_t kGuestCount = sizeof kGuests / sizeof kGuests[0];
static_assert(kGuestCount <= 32); // one bit each in the warm masks

// facts_remix.md's Check, rule 9: EnterZone rows that ZoneEventTable also spawns by event (DED30_E_CharS_015 and _017,
// by DED30_ZoneE_010 and _011) and a quest's kill target (ME_04_E_CharS_058, Quest_Epic_06_094). Their EventSpawnIds.
constexpr uint32_t kDenied[] = {1130024015, 1130024017, 1204024058};
// The EventSpawnIds of the story's BossMonster rows in Public zones (EventSpawnTable rows whose CharacterAlias is a
// CharacterTable row of ActorType BossMonster; test, NIKKE and Boss Challenge zones left out). Design 2.4: no remix
// within kBossCm of their spawn points.
constexpr uint32_t kBossRows[] = {
    1020024018,                                                     // DesertedCity01
    1110024003, 1120024015, 1130024027,                             // DED10, DED20, DED30
    1203024018, 1205024017, 1206024001,                             // ME_03, ME_05, ME_06
    1304024001, 1306024001, 1308024004, 1310024001,                 // SE_04, SE_06, SE_08, SE_10
    1410024156, 1410024252, 1440024073, 1440024076, 1440024098,     // WLA_10, WLA_40
    1520024022, 1530024002, 1550024001,                             // WLB_20, WLB_30, WLB_50
    1621024001, 1710024026, 1710024077,                             // Xion_21, SD_10
    1810024003, 1810024004, 1810024006, 1810024007,                 // Nest_10
    1903024014, 2140024055, 2206024002,                             // ATL_03, DED40, AYL_06
    2410024076, 2410024077, 2410024078, 2410024079, 2410024080,     // WLAN_10
    2410024081, 2410024082, 2410024083, 2410024084,
};

// The blueprint family of each model: the CH_M_NA_<nn> of its class path (kGuests' paths), for the models without a
// guest path facts_remix.md 5.1's numbers (Lump 30, SunFlower 34, DroidTurret 48, Beholder 51). 0: not known.
struct Family {
  const char *model;
  uint8_t family;
};
constexpr Family kFamilies[] = {
    {"M_SkullHammer", 16}, {"M_SkullSword", 17}, {"M_SkullSpear", 18}, {"M_SkullGunner", 19},
    {"M_LumpB", 30},       {"M_LumpWhite", 30},  {"M_SunFlower", 34},  {"M_LabMutant", 35},
    {"M_HunchbackA", 37},  {"M_HunchbackB", 37}, {"M_StatueA", 40},    {"M_StatueB", 40},
    {"M_StatueC", 40},     {"M_StatueD", 40},    {"M_HedgeBoarA", 44}, {"M_HedgeBoarB", 44},
    {"M_LurkerA", 45},     {"M_LurkerB", 45},    {"M_DroidTurret", 48}, {"M_DroidOld", 49},
    {"M_Beholder", 51},
};
constexpr bool same_text(const char *a, const char *b) {
  while (*a && *a == *b)
    ++a, ++b;
  return *a == *b;
}
constexpr uint8_t family_of(const char *model) {
  for (const Family &f : kFamilies)
    if (same_text(f.model, model))
      return f.family;
  return 0;
}
// Per area, made at compile time (the hook draws on every spawn): the families of its own originals (one bit each) and
// how many originals it has of each rank.
constexpr uint8_t kAreas = 8;
struct AreaFacts {
  uint64_t local[kAreas] = {};
  uint32_t ranks[kAreas][4] = {};
  uint8_t guest_family[kGuestCount] = {};
};
constexpr AreaFacts area_facts() {
  AreaFacts a{};
  for (const Body &b : kOriginals)
    if (b.area < kAreas && b.rank <= 3)
      a.local[b.area] |= uint64_t(1) << family_of(b.model), ++a.ranks[b.area][b.rank];
  for (size_t i = 0; i < kGuestCount; ++i)
    a.guest_family[i] = family_of(kGuests[i].body.model);
  return a;
}
constexpr AreaFacts kAreaFacts = area_facts();
inline uint64_t local_families(uint8_t area) { return area < kAreas ? kAreaFacts.local[area] : 0; }

inline const Body *original(uint32_t id) {
  for (const Body &b : kOriginals)
    if (b.id == id)
      return &b;
  return nullptr;
}
inline bool denied(uint32_t spawn_id) {
  for (const uint32_t d : kDenied)
    if (d == spawn_id)
      return true;
  return false;
}

// The guests an area and rank may get, in the seed's order: of that rank, from a later area, of a family the area does
// not have (15 December: SE_M_LumpWhite_01 for WLA_M_LumpB_01 is the same family, so the player saw nothing), one per
// family. The first is a guest stronger than the area's strongest original of that rank, so every original fits one.
// Returns the count.
inline uint32_t pool_of(uint32_t seed, uint8_t area, uint8_t rank, int out[kGuestCount]) {
  const uint64_t local = local_families(area);
  int all[kGuestCount];
  uint32_t n = 0, top = 0;
  for (const Body &b : kOriginals)
    if (b.area == area && b.rank == rank && b.hp > top)
      top = b.hp;
  for (size_t i = 0; i < kGuestCount; ++i) {
    const Body &b = kGuests[i].body;
    if (b.rank == rank && b.area > area && !(local >> kAreaFacts.guest_family[i] & 1))
      all[n++] = int(i);
  }
  Rng r = spawn_rng(seed ^ kPickSalt, area, rank);
  for (uint32_t i = n; i > 1; --i) { // Fisher-Yates
    const uint32_t j = r.below(i);
    const int t = all[i - 1];
    all[i - 1] = all[j], all[j] = t;
  }
  for (uint32_t i = 0; i < n; ++i)
    if (kGuests[size_t(all[i])].body.hp > top) {
      const int t = all[i];
      for (uint32_t k = i; k > 0; --k)
        all[k] = all[k - 1];
      all[0] = t;
      break;
    }
  uint64_t taken = 0;
  uint32_t m = 0;
  for (uint32_t i = 0; i < n; ++i) {
    const uint8_t f = kAreaFacts.guest_family[all[i]];
    if (!(taken >> f & 1))
      taken |= uint64_t(1) << f, out[m++] = all[i];
  }
  return m;
}
// The guest bodies of one area and rank at a tier: the first kTypes[tier] of pool_of, the area's three ranks together
// under kBodyCap[tier]. The rank with the most originals in the area takes its slots first. A higher tier only adds
// slots. The same on every game with that seed.
struct Slots {
  int g[kMaxTypes];
  uint32_t n = 0;
};
inline Slots slots(uint32_t seed, uint8_t area, uint8_t rank, uint8_t tier) {
  Slots out;
  if (tier < kFromTier || tier > kTiers || rank < 1 || rank > 3)
    return out;
  if (area >= kAreas)
    return out;
  const uint32_t *count = kAreaFacts.ranks[area];
  uint8_t order[3] = {2, 3, 1}; // ties: Normal2, the most common rank, first
  for (int i = 1; i < 3; ++i)
    for (int k = i; k > 0 && count[order[k]] > count[order[k - 1]]; --k) {
      const uint8_t t = order[k];
      order[k] = order[k - 1], order[k - 1] = t;
    }
  uint32_t left = kBodyCap[tier];
  for (const uint8_t r : order) {
    int pool[kGuestCount];
    const uint32_t n = pool_of(seed, area, r, pool), take = std::min({kTypes[tier], n, left});
    left -= take;
    if (r == rank) {
      for (uint32_t i = 0; i < take; ++i)
        out.g[i] = pool[i];
      out.n = take;
      return out;
    }
  }
  return out;
}
// The bodies one original of an area and rank may become at a tier: its rank's slots, from the elite tiers on also the
// next rank's. One bit per guest.
inline uint32_t area_wants(uint32_t seed, uint8_t tier, uint8_t area, uint8_t rank) {
  uint32_t want = 0;
  for (const uint8_t r : {rank, uint8_t(rank + 1)}) {
    if (r != rank && (tier > kTiers || kElite[tier] == 0))
      continue;
    const Slots s = slots(seed, area, r, tier);
    for (uint32_t i = 0; i < s.n; ++i)
      want |= 1u << s.g[i];
  }
  return want;
}
// A slot of s stronger than o, drawn by rng; -1 for none.
inline int fit_of(const Slots &s, const Body &o, Rng &rng) {
  int fit[kMaxTypes];
  uint32_t n = 0;
  for (uint32_t i = 0; i < s.n; ++i)
    if (kGuests[size_t(s.g[i])].body.hp > o.hp)
      fit[n++] = s.g[i];
  return n ? fit[rng.below(n)] : -1;
}

// choose()'s rules that need no seed and no tier: a spawn id, not denied, a character on kOriginals.
inline bool may_remix(uint32_t character, uint32_t spawn_id) {
  return spawn_id != 0 && !denied(spawn_id) && original(character);
}

// The remix of one spawn: the guest index, or -1 to keep SB's enemy. Only from the seed, the difficulty tier, the
// character and the spawn key, so every game with that seed picks the same body for that spawn (a guest's copy and a
// respawn too). The share roll, then the elite roll (a slot one rank higher), then a slot stronger than the original.
// An elite with no stronger slot takes its own rank's.
inline int choose(uint32_t seed, uint8_t tier, uint32_t character, uint32_t spawn_id, uint32_t spawn_index) {
  if (tier < kFromTier || tier > kTiers || !may_remix(character, spawn_id))
    return -1;
  const Body *o = original(character);
  Rng roll = spawn_rng(seed ^ kRollSalt, spawn_id, spawn_index);
  if (roll.below(1000) >= kChance[tier])
    return -1;
  Rng pick = spawn_rng(seed ^ kSlotSalt, spawn_id, spawn_index);
  Rng elite = spawn_rng(seed ^ kEliteSalt, spawn_id, spawn_index);
  if (o->rank < 3 && elite.below(1000) < kElite[tier]) {
    const int g = fit_of(slots(seed, o->area, uint8_t(o->rank + 1), tier), *o, pick);
    if (g >= 0)
      return g;
  }
  return fit_of(slots(seed, o->area, o->rank, tier), *o, pick);
}

// The spawn row's own rules, on the block the hook read (kRowRead bytes; nullptr for no row): no story event
// (tiers.h's row_of), no event, effect, show or tag at the spawn, a plain zone-entry spawn that starts active and no
// AI group (version 1: a group of mixed bodies is not known). none: SB's None index (0x147017b00).
inline bool row_ok(const uint8_t *block, uint32_t none) {
  if (!block || row_of(block).scripted)
    return false;
  const auto is_none = [&](size_t at) { return game::get<uint32_t>(block, at) == none && !game::get<uint32_t>(block, at + 4); };
  return block[kSpawnType] == kEnterZone && block[kSpawnToActive] != 0 && game::get<int32_t>(block, kOnSpawning) == 0 &&
         game::get<int32_t>(block, kShowCount) <= 1 && game::get<int32_t>(block, kEffectCount) == 0 && is_none(kTag) &&
         is_none(kAiGroup);
}

// One boss row as the hook found it: whether SB found its spawn point (then at is its place, cm).
struct Boss {
  bool found = false;
  float at[3] = {};
};
// Design 2.4: a spawn within kBossCm of a boss's spawn point is no remix. A boss whose point SB has not registered is
// passed over: SB's zone spawn 0x141ad2fa0 places a row through that registry (0x1422925c0) before it queues it. Until
// 15 December an unregistered boss of the spawn's own zone held every spawn of that zone back. Raven's two points in
// Zone_WLA_10 never registered at the Hidden Path camp, so that zone made no remix.
inline bool near_boss(const float at[3], const Boss *bosses, size_t n) {
  for (size_t i = 0; i < n; ++i) {
    const Boss &b = bosses[i];
    if (!b.found)
      continue;
    const float dx = at[0] - b.at[0], dy = at[1] - b.at[1], dz = at[2] - b.at[2];
    if (dx * dx + dy * dy + dz * dz <= kBossCm * kBossCm)
      return true;
  }
  return false;
}

// A spawn the hook saw before the map's tier was fixed (15 December: the patch went in only with the tiers group, about
// 5.5 s after the save loaded, so the hook saw 36 of Zone_WLA_10's 162 actors). Recorded only once it passed
// may_remix(), row_ok(), the Public zone and near_boss(), which need no seed and no tier.
struct Seen {
  uint32_t chr, id;
  uint8_t index;
};
constexpr size_t kRing = 256; // Spawns recorded per load at most; Zone_WLA_10 has 151 eligible actors.
// The bodies the recorded spawns ask for once the seed and the tier are fixed: every slot body of their areas and ranks
// (area_wants), also when none of them rolled, so the bodies load before the respawns need them. One bit per guest.
inline uint32_t wants_of(uint32_t seed, uint8_t tier, const Seen *ring, size_t n) {
  uint32_t want = 0;
  for (size_t i = 0; i < n; ++i)
    if (const Body *o = may_remix(ring[i].chr, ring[i].id) ? original(ring[i].chr) : nullptr)
      want |= area_wants(seed, tier, o->area, o->rank);
  return want;
}
// Whether the patch is wanted, before the holds, sbo off, a fault and a refusal. heard: the tiers module sent the
// native part a line this run. group: the tiers group is on. fixed: the map's tier was fixed since the load (fixed
// while the group was on). Before the fix the hook records; after it the patch stays only from Dusk on.
inline bool wanted(bool heard, bool remix_switch, bool group, bool fixed, uint8_t tier) {
  return remix_switch && (group ? tier >= kFromTier : heard && !fixed);
}
// The hook's word: the seed (bits 0-31), the tier (32-39), live (kLiveBit), or record alone (kRecordBit).
constexpr unsigned kLiveBit = 40, kRecordBit = 41;
inline uint64_t word_of(bool live, bool record, uint32_t seed, uint8_t tier) {
  return live ? uint64_t(seed) | uint64_t(tier) << 32 | uint64_t(1) << kLiveBit
         : record ? uint64_t(1) << kRecordBit
                  : 0;
}

// The 16 bytes of kBlock with the call to NewActor (patched false) or to the pad (true).
inline void block_of(uint8_t out[16], bool patched) {
  std::memcpy(out, kOldBlock, 16);
  if (patched)
    std::memcpy(out + kCallAt + 1, &kPadRel, 4);
}
// The pad before a write: int3 bytes alone, or our jump (mine) from an earlier write in this run.
inline bool pad_ready(const uint8_t *at, const uint8_t *mine) {
  bool free = true;
  for (size_t i = 0; i < kFarJump; ++i)
    free = free && at[i] == 0xcc;
  return free || std::memcmp(at, mine, kFarJump) == 0;
}
// mov rax, imm64; jmp rax: the pad's jump to our wrapper.
inline void jump(uint8_t *out, uint64_t target) {
  const uint8_t head[2] = {0x48, 0xb8}, tail[2] = {0xff, 0xe0};
  std::memcpy(out, head, 2);
  std::memcpy(out + 2, &target, 8);
  std::memcpy(out + 10, tail, 2);
}

// fight.tiers' copy of game/travel.h's Rests offsets (build 26123051, read in Ghidra): SB's camp process start
// FUN_141ca7040 copies a camp request to world +0x1a0 (kCampFlag, a byte it sets to 1) with its type at +0x1c4
// (travel::kRespawn: 1 InteractWithResetZone, 2 OnlyResetZone). Type 0, the camp arrival, clears +0x1a0 in the same
// call. The process FUN_141ca8270 resets the zone in state 0xb and clears +0x1a0 at the end of state 0xe
// (FUN_14bb4ae50 writes the low dword of 0x1492e9150 ^ 0xb22b41f6, which is 0).
constexpr uint64_t kCampFlag = 0x1a0;
// A camp rest: on from a camp request with a zone reset until both its flag and the camp's theater are gone. The chair
// theater (Interaction_Camp_Chair, then Interaction_Camp_Chair_End) plays the whole reset, and the respawn's spawns may
// run after state 0xe while Interaction_Camp_Chair_End still plays.
struct CampRest {
  bool on = false;
  void step(uint8_t flag, int32_t type, bool theater) {
    if (flag && (type == 1 || type == 2))
      on = true;
    else if (!flag && !theater)
      on = false;
  }
};

// Design 2.4: no remix in SB's net mode, a cutscene or photo mode. World tiers' hold names only its first reason, so a
// cutscene or photo mode while EVE stands in a zone that is not Public reads as zone: theater and photo come in apart.
// A camp rest's theater is no cutscene: its zone reset respawns the camp's enemies, which remix like any spawn.
inline bool held(Hold h, bool theater, bool photo, bool camp) {
  const bool cutscene = !camp && (theater || h == Hold::theater);
  return cutscene || photo || h == Hold::net || h == Hold::photo;
}

// What the game thread does with the patch this frame: in while wanted, out after sbo off, a fault or a refusal.
enum class Patch : uint8_t { keep, write, restore };
inline Patch patch(bool want, bool blocked, bool faulted, bool refused, bool patched) {
  const bool on = want && !blocked && !faulted && !refused;
  return on == patched ? Patch::keep : on ? Patch::write : Patch::restore;
}

// The set bits of a mask (the bodies asked or ready). C++17: no std::popcount.
inline uint32_t bits(uint32_t mask) {
  uint32_t n = 0;
  for (; mask; mask &= mask - 1)
    ++n;
  return n;
}
// The warm's memory cap: the guest bodies asked (kept in memory) stay under the map's tier's kBodyCap. At the cap the
// warm lets go of one asked body the map does not want (left from the last map) before it asks a new one: the bit to
// let go, or -1 to wait. kMayAsk: there is room.
constexpr int kMayAsk = -2;
inline int room(uint32_t asked, uint32_t want, uint8_t tier) {
  if (bits(asked) < kBodyCap[tier > kTiers ? 0 : tier])
    return kMayAsk;
  const uint32_t stale = asked & ~want;
  for (int i = 0; i < 32; ++i)
    if (stale >> i & 1)
      return i;
  return -1;
}
// At a map load, the asked bodies to let go: those the last map did not use, and those that failed to load (so the new
// map asks for them again and they hold no place under the cap).
inline uint32_t let_go_of(uint32_t asked, uint32_t used, uint32_t failed) { return asked & (~used | failed); }
// A frame longer than this at the first make of a guest is logged (the 50 ms rule; the anims and effects SB loads at
// the first make are not measured: facts_remix.md 4.5).
constexpr uint64_t kGapMs = 50;

// The logic actors in the actor map: the set allocation bits of its first slots.
inline uint32_t present(const uint32_t *words, int32_t slots) {
  uint32_t n = 0;
  for (int32_t i = 0; i < slots; ++i)
    n += words[i / 32] >> (i % 32) & 1;
  return n;
}
// Where the hook's spawns stop since the map load, for the tiers line (15 December: Zone_WLA_10 drew about 6 remixes a
// load on paper and the game made 0): seen by the hook with the remix on, drawn by choose(), then dropped by the row
// rules, by the zone (not Public) and by a boss point. Drawn minus the three drops reach rc or rs. Then the spawns
// recorded before the map's tier was fixed (Seen).
enum Gate : size_t { kGateCalls, kGateDrawn, kGateRow, kGateZone, kGateBoss, kGatePre, kGateCount };
inline std::string gate_words(const uint32_t gates[kGateCount]) {
  std::string out = " rg=";
  for (size_t i = 0; i < kGateCount; ++i)
    out += (i ? "/" : "") + std::to_string(gates[i]);
  return out;
}
// The remix words of the tiers line: " rx=<state> rt=<the map's tier> rs=<swaps> rc=<swaps before the body's class was
// in memory> rr=<classes in memory>/<classes asked>".
inline std::string status_words(const char *state, uint8_t tier, uint32_t swaps, uint32_t cold, uint32_t ready,
                                uint32_t asked) {
  return std::string(" rx=") + state + " rt=" + std::to_string(tier) + " rs=" + std::to_string(swaps) +
         " rc=" + std::to_string(cold) + " rr=" + std::to_string(ready) + '/' + std::to_string(asked);
}

} // namespace sbo::fight::tiers::remix
