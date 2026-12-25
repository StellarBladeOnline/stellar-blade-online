// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Where each story mission starts, one row per mission. replay.h writes a row's map, camp and place into a save.
// quest.h asks the game for its quest. A mission without a row has no start: replay.h's build() refuses it and Lua
// reads it in starts_line().
// tests/native/story/replay/: replay_test.cpp, ask_test.cpp and quest_test.cpp use the rows.
#pragma once

#include <atomic>
#include <cstdint>
#include <string>

namespace sbo::replay {

constexpr int kMissions = 15; // In story/escalation/missions.h's order, as its kMissions.
constexpr int kFinales = 13;  // The first of the story's three ends.
// What the story has given EVE by a mission. replay.h writes it into the start when the character lacks it. The hub is
// written from the character's own record, so it does not stay with her.
enum Mode : unsigned { kRifle = 1, kBurst = 2, kTachy = 4, kDoubleJump = 8 };
// The quest a start holds already, with the story's earlier steps behind it. replay.h's running() writes it. Each step
// is a task group <name>_M01, _M02 and so on with one task <group>_T01.
struct Written {
  const char *name = nullptr; // Its QuestTable row, null for none.
  int steps = 0, now = 0;     // How many steps it has. The one she is at: those before it are done.
};
struct Start {
  int mission;            // 1 to kMissions.
  const char *map, *camp; // The save's MapName, the level of a WorldTable row. Its camp, a ZoneEnvSpawnTable row.
  float place[3], yaw;    // Where EVE stands (cm) and her yaw (degrees).
  const char *zone;       // The start of the name of each zone in which the quest is asked for. Null: never asked for,
                          // the mission's own zone gives it or the start holds it (written).
  uint32_t quest;         // Its ID in QuestTable.
  unsigned modes = 0;     // The Mode bits it needs.
  Written written = {};   // The same quest, when the start holds it.
  // AchievementTable rows the start holds as done, null for none. Never a trophy or a kill.
  const char *marks[3] = {};
  const char *env = nullptr; // An object of Zone_Nest_10 (ZoneEnvSpawnTable, states Off and On) the start holds at On.
  bool hidden = false;       // The start holds Quest_Epic_Hidden as complete.
};
inline constexpr Start kStarts[] = {
    // Eidos 7. The camp and the place are those a first-run save holds there: CampEnvSpawnAlias DED10_EnvS_158, and the
    // location and yaw kept for DED10_Camp_00, the landing spot. Every zone that starts with Zone_DED, so Eidos 9's
    // Zone_DED40 too. Quest_Epic_02.
    {1, "F02", "DED10_EnvS_158", {44642.76171875f, -88091.546875f, 15031.5390625f}, 78.22325897216797f, "Zone_DED", 15},
    // Eidos 7, where she leaves the monorail. The camp DED20_EnvS_166 is the save point there. The place and yaw are
    // those of its TargetCamp DED20_Camp_01_SV2 in F02_LD_Respawn, the spawn point of SB's own jump EP02_Shoppingmall
    // (record Quest_Epic_02_66). Mission 1's quest, asked for only there.
    {2, "F02", "DED20_EnvS_166", {32409.0f, -18635.0f, 20721.0f}, 84.37499237060547f, "Zone_DED20", 15},
    // Mission 2's start. A later one, past the Corrupter, needs play records that no save of a start holds. So she
    // fights the Corrupter again on the way to Gigas.
    {3, "F02", "DED20_EnvS_166", {32409.0f, -18635.0f, 20721.0f}, 84.37499237060547f, "Zone_DED20", 15},
    // Wasteland, in the gate where the story brings her in from Xion. The place and yaw are those of SB's own warp
    // (EventZoneWarpTable Xion_10_E_ZoneWarp_001, TeleportPoint_XionToWLA in E03_Area01_A_LD_Load). The camp
    // WLA_10_EnvS_179 is the save point 336 m further on. She stands inside the box of WLA_10_ZTrigger_006. That
    // trigger plays MV_WLA10_Intro and ends the first step of Quest_Epic_04 (QuestTable 17, QuestTaskGroupTable
    // Quest_Epic_04_M01 to M03). The start holds the quest at that step: asked for, it would come after the scene.
    // The way back to Xion, WLA_10_ZTrigger_001 with WLA_10_E_ZoneWarp_001, is 22 m behind her. It has no condition
    // and story.escalation's way home does not catch it, so she must look away from it. By now the story has given
    // her the rifle.
    {4,
     "E03_WasteLand_P",
     "WLA_10_EnvS_179",
     {14879.522f, -18157.926f, 3179.7744f},
     99.76053f,
     nullptr,
     17,
     kRifle,
     {"Quest_Epic_04", 3, 1}},
    // Great Desert, before the tunnel into Matrix 11. The camp WLB_40_EnvS_002 is the save point there. The place and
    // yaw are those of ME01_Camp_00 in E05_LD_Respawn. Quest_Epic_06 begins here: its first step M01 is entering
    // Zone_ME_01. The way there has no condition (ZoneTriggerTable WLB_40_ZTrigger_002, EventZoneWarpTable
    // WLB_40_E_ZoneWarp_001). By now the story has given her the rifle.
    {5,
     "E05_GreatDesert_P",
     "WLB_40_EnvS_002",
     {11690.321f, 33577.133f, -19140.055f},
     -90.00012f,
     "Zone_WLB_40",
     19,
     kRifle},
    // Matrix 11, before the lift to the Juggernaut. The camp ME_05_EnvS_057 is the save point there. The place and
    // yaw are those of its TargetCamp ME04_Camp_02_SV in Matrix_XI_LD_Respawn, 53 m before ME_05_ZTrigger_017.
    // Quest_Epic_06 is at its second step, as in mission 7. By now the story has given her rifle and burst.
    {6,
     "Matrix_XI",
     "ME_05_EnvS_057",
     {70419.875f, -76059.49f, 1625.8279f},
     20.077414f,
     nullptr,
     19,
     kRifle | kBurst,
     {"Quest_Epic_06", 3, 2}},
    // Matrix 11, behind the sewer. The camp ME_06_EnvS_021 is the save point there. The place and yaw are those of
    // its TargetCamp ME06_Camp_02_SV in Matrix_XI_LD_Respawn. Quest_Epic_06 is at its second step of three here
    // (QuestTable 19, QuestTaskGroupTable Quest_Epic_06_M01 to M03): she entered Matrix 11 and has not reached
    // ME_06_ZTrigger_024, where Tachy appears. The game starts a quest at its first step only, so the start holds it.
    // By now the story has given her rifle and burst.
    {7,
     "Matrix_XI",
     "ME_06_EnvS_021",
     {104730.0f, -106800.0f, -26303.0f},
     -67.49995f,
     nullptr,
     19,
     kRifle | kBurst,
     {"Quest_Epic_06", 3, 2}},
    // Great Desert, at the Tetrapod. The camp WLB_10_EnvS_050 is the save point there. The place and yaw are those of
    // TeleportPoint_WLBTetrapod in E05_LD_Respawn, inside the box of WLB_10_ZTrigger_010. That trigger plays
    // Dialogue_WLB10_FirstEnter while WLB_10_EnvS_104 is in its first state A (WLB_10_Condition_027). The scene gives
    // Quest_Epic_08 (ZoneEventTable WLB_10_E_Theater_007, EventQuestTable WLB_10_E_Quest_004). By now the story has
    // given her all four modes. The lab Zone_AYL_01 blocks the sword, so she needs the rifle there.
    {8,
     "E05_GreatDesert_P",
     "WLB_10_EnvS_050",
     {41404.06f, -19094.875f, -19952.912f},
     -34.81776f,
     nullptr,
     21,
     kRifle | kBurst | kTachy | kDoubleJump},
    // Eidos 9, where the story brings her. The camp DED40_EnvS_124 is the first save point there, 466 m further on.
    // The place and yaw are those of DEDA_Camp_00 in F01_LD_Respawn. Entering Zone_DED40 gives Quest_Epic_Hidden
    // (ZoneTable EnterEvents DED40_E_Quest_001). From here to mission 12 she has all four modes, as in mission 8.
    {9,
     "F01",
     "DED40_EnvS_124",
     {-3117.2117f, -55964.516f, 16234.297f},
     -208.4742f,
     nullptr,
     30,
     kRifle | kBurst | kTachy | kDoubleJump},
    // Spire 4, the way in: where the story puts her when she comes from Eidos 9 (EventZoneWarpTable
    // DED40_E_ZoneWarp_001, SE01_Camp_00). The camp SE_01_EnvS_049 is the save point there. Its TargetCamp
    // SE01_Camp_01_SV has the same place and yaw in B07_LD_Respawn. Zone_SE_01's trigger MV_SE01_Intro gives
    // Quest_Epic_10 (EventQuestTable SE_01_E_Quest_001) and plays the arrival.
    {10,
     "B07",
     "SE_01_EnvS_049",
     {13640.34375f, -25483.515625f, 4870.05810546875f},
     177.1876983642578f,
     nullptr,
     23,
     kRifle | kBurst | kTachy | kDoubleJump},
    // Spire 4, at the cargo lift. The camp SE_07_EnvS_076 is the save point there. The place and yaw are those of its
    // TargetCamp SE07_Camp_01_SV in B07_LD_Respawn. SB's repair of a save whose camp is SE_06_EnvS_071 (0x1421eb870)
    // uses this camp, place and yaw too, in whole numbers. Quest_Epic_10 again, whose giver is back in Zone_SE_01.
    {11,
     "B07",
     "SE_07_EnvS_076",
     {259685.5f, -216768.4375f, 2150.571044921875f},
     -137.81241f,
     "Zone_SE_07",
     23,
     kRifle | kBurst | kTachy | kDoubleJump},
    // Wasteland, where the story lands her after Xion. The place and yaw are those of WLA10_Camp_04_SV in
    // E03_LD_Respawn. The camp WLA_10_EnvS_179 is the save point 341 m away. The triggers of the first steps of
    // Quest_Epic_12 (QuestTable 25), WLA_10_ZTrigger_017, 018 and 016, lie 112 m, 171 m and 213 m ahead. The mark is
    // AchievementTable 900116. With it 211 of the Wasteland's ordinary enemies stay away, as in the story
    // (EventSpawnTable CheckAchievements). Ach_LV_Quest_Epic_011_Clear (1030) stays out: it opens the warp of
    // the next mission (WLA_10_E_ZoneWarp_002). She stands inside the box of the landing scene's trigger
    // WLA_10_ZTrigger_013. Entering it completes 900017 and with it 1030. Here the enter does not count: the trigger
    // asks for Quest_Epic_11 (WLA_10_ConditionGroup_008, WLA_10_Condition_059), which the start must not hold. The
    // game's 0x141fd72f0 (a touch of a zone trigger) raises the enter only when 0x141ff77a0 (run the trigger) returned
    // 1. That returns 0 when the condition group fails. 0x141c85e60 (the QuestState condition) fails for a quest she
    // does not hold.
    {12,
     "E03_WasteLand_P",
     "WLA_10_EnvS_179",
     {-42510.914f, -14641.882f, -2682.1282f},
     -172.68597f,
     "Zone_WLA_10",
     25,
     kRifle | kBurst | kTachy | kDoubleJump,
     {},
     {"Complete_Quest_Quest_Epic_11"}},
    // The three finales: the Nest (WorldTable 18), 96 m before the last door, Nest_10_ZTrigger_014. The place and yaw
    // are those of Nest30_Camp_01 in C05_LD_Respawn. The camp Nest_10_EnvS_001 is the save point at the entry, the
    // Nest's only one that is on at first. Quest_Epic_13 (QuestTable 26, one step) is entering that door. No event of
    // the Nest gives it, so the start holds it. By now the story has given her all four modes.
    // The door goes straight to a fight the save says was begun: EVE entered it before (AchievementTable 1060) and
    // Nest_10_EnvS_013 (missions 13 and 14, Nest_10_E_Theater_020) or Nest_10_EnvS_012 (mission 15, _019) is On. A row
    // holds that mark and one of the two, never both: with the mark alone the door does nothing. Which end mission 13
    // or 14 takes follows Quest_Epic_Hidden (30) and its mark 1061: 13 holds both, 14 neither.
    // The last mark is AchievementTable 1071. SB writes the New Game+ data when it completes, so done at the load it
    // keeps that write away (ending_guard.h is the second lock). Never a row's: the marks SB takes an ending or its
    // boss from (1068 to 1070, 10140, 10143, 10144, 900144, 900145).
    {13,
     "C05",
     "Nest_10_EnvS_001",
     {-39754.336f, 58147.543f, -1260.944f},
     -115.51726f,
     nullptr,
     26,
     kRifle | kBurst | kTachy | kDoubleJump,
     {"Quest_Epic_13", 1, 1},
     {"Ach_LV_NestBossBattleRoom_FirstEntering", "Ach_LV_Quest_Epic_Hidden_Clear", "Ach_Ending_VolatilityAchievement"},
     "Nest_10_EnvS_013",
     true},
    {14,
     "C05",
     "Nest_10_EnvS_001",
     {-39754.336f, 58147.543f, -1260.944f},
     -115.51726f,
     nullptr,
     26,
     kRifle | kBurst | kTachy | kDoubleJump,
     {"Quest_Epic_13", 1, 1},
     {"Ach_LV_NestBossBattleRoom_FirstEntering", "Ach_Ending_VolatilityAchievement"},
     "Nest_10_EnvS_013"},
    {15,
     "C05",
     "Nest_10_EnvS_001",
     {-39754.336f, 58147.543f, -1260.944f},
     -115.51726f,
     nullptr,
     26,
     kRifle | kBurst | kTachy | kDoubleJump,
     {"Quest_Epic_13", 1, 1},
     {"Ach_LV_NestBossBattleRoom_FirstEntering", "Ach_Ending_VolatilityAchievement"},
     "Nest_10_EnvS_012"},
};
// Mission 1's row: the replay save's own (sbo replay eidos7).
inline constexpr const Start &kEidos7 = kStarts[0];

// The row of a mission, or null: it has no start.
constexpr const Start *start_of(int mission) {
  for (const Start &s : kStarts)
    if (s.mission == mission)
      return &s;
  return nullptr;
}
// Whether a mission may be written into the Online save: a finale only while its guard is in (guarded:
// story/replay/ending_guard.h's four points and the ending screen's slot).
constexpr bool allowed(int mission, bool guarded) { return guarded || mission < kFinales; }
// sbo-status.txt's mission_starts= line, for Lua: a digit for each mission, 1 with a row that may start, else 0.
inline std::string starts_line(bool guarded) {
  std::string line = "mission_starts=";
  for (int mission = 1; mission <= kMissions; ++mission)
    line += start_of(mission) && allowed(mission, guarded) ? '1' : '0';
  return line;
}

// The mission whose start is the save in play, 0 for none: the worker's word for the game thread (replay_game.inc). The
// worker writes it before each replay_allow().
inline std::atomic<int> mission_in_play{0};

} // namespace sbo::replay
