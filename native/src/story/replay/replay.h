// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The place, map and camp edits are story.replay's copy of online.saves' (steps 4 to 6 of online/saves/shell.h's
// write), made as edits of byte ranges.
//
// The replay save: a copy of the player's own coop save with its story state left out and EVE at a mission's start
// (starts.h), so the area plays as on a first run. build() takes the row and the save's bytes and gives the new save's
// bytes or one refusal. It reads and writes no file and never changes its input.
//
// Left out, each a top-level property of the save object (USBSaveGame): the zones (DataMap_SBEnv), the quests
// (DataMap_SBQuest) and the step records (GamePlayProgressRecordData). bEnableSnapShot and SnapShotZoneAlias go too:
// the load 0x141cd8230 takes the zone from the camp's row unless the save's byte +0x8c (bEnableSnapShot) is 1, then
// from +0x90 (SnapShotZoneAlias).
// Two key items go from DataMap_SBItem's Inventory and ItemOtaineSet, since conditions of the area's zones test them.
// The achievement list with the story flags (SBAchievement) is replaced by one that holds only the tutorials as done
// that wait for a skill already learned (kTutorialsDone), and added when the save has none. A mission's start on the
// Online save adds the hair salon's menu button (kOnlineOpen).
//
// Added for a row with modes (starts.h): their marks to that list (kModeMarks), their skills to
// DataMap_SBAcquisitionSkill (kModeSkills) and, for the rifle, its bullets to the Inventory (bullets()). A row with
// written gets a DataMap_SBQuest with that quest alone, or beside the finished Quest_Epic_Hidden (running()). A row's
// marks go to the achievement list as done. A row with env gets a DataMap_SBEnv with that object alone (zone_state()).
//
// Set from the row: DataMap_FString's MapName and CampAlias, and five fields of DataMap_SBActor's PlayerActor.
// 0x141cf03d0 puts EVE where that struct's ActorLocation (+0x10) and ActorRotation (+0x1c) say and gives her its
// CampEnvSpawnAlias (+0xc8), CampInteractActorLocation (+0xd0) and CampInteractActorRotation (+0xdc).
//
// All addresses and offsets: Ghidra, build 26123051, 2026-12-14. No Windows types.
#pragma once

#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <iterator>
#include <string>
#include <utility>
#include <vector>

#include "game/shortcut_load.h" // Tag, tag(), text(), get32(), body(), element_items(), holds(), same_name(), wrap()
#include "game/twins.h"         // fstring(), game_save()
#include "story/replay/starts.h"

namespace sbo::replay {

using shortcut::Tag;

constexpr const char *kLeftOut[] = {"DataMap_SBEnv", "DataMap_SBQuest", "GamePlayProgressRecordData",
                                    "bEnableSnapShot", "SnapShotZoneAlias"};
// The skill menu's tutorials, done. SB's UITutorialTable has three chains, UT_SkillUnlock_JustEvade_0, _Blink_0 and
// _Repulse_0. Each starts only while its StartConditionGroup (ConditionGroupTable CG_UT_SkillUnlock_*) finds the
// chain's CompleteAchievementAlias, one of these three, not completed (an ActorAchievement condition with ESBEQ_NOT);
// Repulse's also needs Blink's completed. JustEvade's and Blink's chains wait for a skill to be learned
// (CompleteWidgetEventName JustEvade1, FlashBehindAttack1) before the row that completes them (JustEvade_4,
// Training_0). The replay keeps the learned skills (DataMap_SBAcquisitionSkill), so that skill is already learned and
// the chain never ends. Repulse's starts once Blink's is completed, so it is marked done too. Each of the three
// AchievementTable rows has EventType None and CompleteValue 1, and moves no other achievement and no trophy on
// completion. Read in the UITutorialTable, ConditionGroupTable, ConditionTable and AchievementTable of build
// 26123051's base paks (pakchunk0), 2026-12-18. online/saves/shell.h has its own copy of this list.
// The first camp's guide in Zone_DED10 waits the same way on Ach_Guide_AcqSkill_JustEvade1, which completes only with
// Acquire_Skill_JustEvade1, learning Perfect Dodge. Without it, ZoneTriggerTable DED10_ZTrigger_093
// (DED10_ConditionGroup_010: NOT Ach_Guide_AcqSkill_JustEvade1) turns EVE back to the camp (ZoneEventTable
// DED10_E_Seq_043), DED10_E_Seq_035 asks for upgrades (DED10_ConditionGroup_011: NOT Ach_Guide_AcqSkill_JustEvade1)
// and DED10_ZTrigger_095 (DED10_ConditionGroup_014: the chair's DED10_EnvS_098 NotFirst and
// Ach_Guide_AcqSkill_JustEvade1) never ends the guide. With it, DED10_ZTrigger_094 (DED10_ConditionGroup_025: the chair
// not NotFirst OR NOT Ach_Guide_AcqSkill_JustEvade1, DED10_E_Seq_042) still turns EVE back until her first rest on the
// camp's chair, the story's scene; DED10_ZTrigger_095 then ends the guide. Its AchievementTable row moves no other
// achievement and no trophy (its CompleteUIRequestGroup Guide_Skill_JustEvade is a guide popup on completion).
// Acquire_Skill_JustEvade1 stays out: it moves Trophy_Acquire_AllSkill. Read in ZoneTriggerTable, ZoneEventTable,
// ConditionGroupTable, ConditionTable and AchievementTable of the same paks, 2026-12-18.
constexpr const char *kTutorialsDone[] = {"Ach_UT_SkillUnlock_JustEvade_Complete", "Ach_UT_SkillUnlock_Blink_Complete",
                                          "Ach_UT_SkillUnlock_Repulse_Complete", "Ach_Guide_AcqSkill_JustEvade1"};
// The hair salon from the start, on the Online save only: the equipment menu's hair button (WB_Equip_MainTab's
// WB_Equip_LookButton7) shows once its UnlockAchievement Ach_LV_Quest_Sub_031_Complete_Maintain is completed
// (0x141dd16c0 looks it up through 0x141a34130) and opens the salon (0x141dbfbf0, 0x141fcb080 "GameMenuToHairSalon").
// Ach_Equip_OpenFinishHair is its PresentationAchievement, the one-time unlock flash, done too. Neither
// AchievementTable row moves another achievement or a trophy or gives a reward; Quest_Sub_031's reward hangs on the
// quest, which stays open. Read in AchievementTable, WB_Equip_MainTab and SB-Win64-Shipping.exe of build 26123051,
// 2026-12-18.
constexpr const char *kOnlineOpen[] = {"Ach_LV_Quest_Sub_031_Complete_Maintain", "Ach_Equip_OpenFinishHair"};
// What a row's modes add. The marks are AchievementTable's OpenMode_TPS (3001), OpenMode_Burst (3000) and
// OpenMode_Tachy (3002). The skills are the CompleteAcquisitionSkillArray of each row. An entry written as done was
// not seen to give its skills, so both are written. With OpenMode_TPS the zones drop bullets and the camps sell them
// (ConditionTable TPSMode_Opened). With OpenMode_Burst SB's repair of a loaded save opens a door in ME_03
// (0x1421e8e20). It looks only at zones the save lists, so it does nothing here. The double jump gets its skill alone:
// its mark Ach_SkillUnlock_DoubleJump (3007) has the guide window Guide_DoubleJumpSkill_Unlock. No zone reads that
// mark. None of the marks moves another achievement or a trophy. Read in the exported AchievementTable,
// AcquisitionSkillTable and ConditionTable, 2026-12-22.
struct Lent {
  unsigned mode;
  const char *name;
};
constexpr Lent kModeMarks[] = {{kRifle, "OpenMode_TPS"}, {kBurst, "OpenMode_Burst"}, {kTachy, "OpenMode_Tachy"}};
constexpr Lent kModeSkills[] = {{kRifle, "P_Eve_ModeOpen_TPS"},
                                {kBurst, "P_Eve_ModeOpen_Burst"},
                                {kTachy, "P_Eve_ModeOpen_Tachy"},
                                {kTachy, "TachyMode1"},
                                {kTachy, "TachyMode_LightAttack1"},
                                {kTachy, "TachyMode_StrongAttack1"},
                                {kTachy, "TachyMode_DashAttack1"},
                                {kTachy, "TachyMode_Air_LightAttack1"},
                                {kTachy, "TachyMode_Air_StrongAttack1"},
                                {kTachy, "TachyMode_ChainStab1"},
                                {kTachy, "TachyMode_ScrewAttack1"},
                                {kTachy, "TachyMode_Guard1"},
                                {kTachy, "TachyMode_Evade1"},
                                {kDoubleJump, "DoubleJump1"}};
// The rifle's bullets (ItemTable 30) and how many a start gives: the most a new character carries, CharacterTable
// Player's StackBullet1, which the row names for both its amount and its charge.
constexpr char kBullets[] = "Bullet_Normal";
constexpr int32_t kBulletCount = 30;

// A property as a save holds it: name, type, the value's size, index 0, the type's own words, no GUID, the value.
inline std::string property(const char *name, const char *type, const std::string &extra, const std::string &value) {
  return twins::fstring(name) + twins::fstring(type) + shortcut::i32(int32_t(value.size())) + shortcut::i32(0) + extra +
         '\0' + value;
}
// SBAchievement with kTutorialsDone and nothing else (then kOnlineOpen when online, then the marks of the start's
// modes and its marks), each entry as the game writes a completed one (a released-game save read with
// tools/save_read.py): the struct SBSaveGameData_Achievement, whose AchievementList is an array of
// SBSaveGameData_AchievementObject {AchievementAlias, ProgressValue 1, bCompleted true, bRecievedReward false}.
inline std::string tutorials_done(bool online = false, const Start *start = nullptr) {
  const auto &tag = property;
  const std::string guid(16, '\0'), none = twins::fstring("None");
  std::string list;
  std::vector<const char *> aliases(std::begin(kTutorialsDone), std::end(kTutorialsDone));
  if (online)
    aliases.insert(aliases.end(), std::begin(kOnlineOpen), std::end(kOnlineOpen));
  for (const Lent &m : kModeMarks)
    if (start && start->modes & m.mode)
      aliases.push_back(m.name);
  if (start)
    for (const char *mark : start->marks)
      if (mark)
        aliases.push_back(mark);
  for (const char *alias : aliases)
    list += tag("AchievementAlias", "NameProperty", "", twins::fstring(alias)) +
            tag("ProgressValue", "UInt32Property", "", shortcut::i32(1)) +
            tag("bCompleted", "BoolProperty", std::string(1, '\1'), "") +
            tag("bRecievedReward", "BoolProperty", std::string(1, '\0'), "") + none;
  const std::string array =
      shortcut::i32(int32_t(aliases.size())) +
      tag("AchievementList", "StructProperty", twins::fstring("SBSaveGameData_AchievementObject") + guid, list);
  return tag("SBAchievement", "StructProperty", twins::fstring("SBSaveGameData_Achievement") + guid,
             tag("AchievementList", "ArrayProperty", twins::fstring("StructProperty"), array) + none);
}
// The properties of the quests and zones below, by type: a name, a number, a flag, an enum's value (of: the enum) and
// an array of structs (of: the struct).
inline std::string name_of(const char *field, const std::string &v) {
  return property(field, "NameProperty", "", twins::fstring(v));
}
inline std::string number_of(const char *field, int32_t v) {
  return property(field, "IntProperty", "", shortcut::i32(v));
}
inline std::string flag_of(const char *field, bool v) {
  return property(field, "BoolProperty", std::string(1, v ? '\1' : '\0'), "");
}
inline std::string state_of(const char *field, const char *of, const char *v) {
  return property(field, "ByteProperty", twins::fstring(of), twins::fstring(v));
}
inline std::string struct_of(const char *field, const char *of, const std::string &v) {
  return property(field, "StructProperty", twins::fstring(of) + std::string(16, '\0'), v);
}
inline std::string list_of(const char *field, const char *of, int32_t count = 0, const std::string &all = "") {
  return property(field, "ArrayProperty", twins::fstring("StructProperty"),
                  shortcut::i32(count) + struct_of(field, of, all));
}
inline std::string map_of(const char *field, const char *key, const char *value, int32_t count = 0,
                          const std::string &all = "") {
  return property(field, "MapProperty", twins::fstring(key) + twins::fstring(value),
                  shortcut::i32(0) + shortcut::i32(count) + all);
}
// A quest's task. order: when a child was done among its parent's, -1 for a parent. children: how many it has, named
// <alias>_1 and on.
inline std::string quest_task(const std::string &alias, int32_t value, bool done, int32_t order = -1,
                              int32_t children = 0) {
  std::string names;
  for (int n = 1; n <= children; ++n)
    names += twins::fstring(alias + "_" + std::to_string(n));
  return name_of("TaskAlias", alias) + number_of("CurrentValue", value) +
         state_of("TaskState", "ESBQuestTaskState",
                  done ? "ESBQuestTaskState_Complete" : "ESBQuestTaskState_Progress") +
         number_of("CompleteOrder", order) + map_of("CustomIntMap", "NameProperty", "IntProperty") +
         map_of("CustomFloatMap", "NameProperty", "FloatProperty") +
         property("ChildTaskAliasList", "ArrayProperty", twins::fstring("NameProperty"),
                  shortcut::i32(children) + names) +
         twins::fstring("None");
}
// Step n of a quest, the task group <quest>_M0n with its task _T01: done, open (the one she is at) or neither, without
// tasks then. children: the tasks a done step's task counts, all done. The struct lists them before it.
inline std::string quest_step(const std::string &quest, int n, bool done, bool open, int32_t children = 0) {
  const std::string none = twins::fstring("None"), step = quest + (n < 10 ? "_M0" : "_M") + std::to_string(n),
                    alias = step + "_T01",
                    task = quest_task(alias, children ? children : int32_t(done), done, -1, children);
  std::string all;
  for (int i = 1; i <= children; ++i) {
    const std::string child = alias + "_" + std::to_string(i);
    all += twins::fstring(child) + quest_task(child, 1, true, i);
  }
  const bool tasks = done || open;
  if (tasks)
    all += twins::fstring(alias) + task;
  return name_of("TaskGroupAlias", step) +
         state_of("TaskGroupState", "ESBQuestTaskGroupState",
                  done   ? "TaskGroup_Complete"
                  : open ? "TaskGroup_Progress"
                         : "TaskGroup_None") +
         map_of("TaskValueMap", "IntProperty", "IntProperty") +
         list_of("TaskInfoList", "SBSaveGameData_QuestTaskInfo", tasks,
                 tasks ? list_of("TaskList", "SBSaveGameData_QuestTask", 1, task) + none : "") +
         map_of("AllChildTaskList", "NameProperty", "StructProperty", tasks ? children + 1 : 0, all) +
         number_of("PathIndex", 0) + number_of("PathNodeIndex", 0) + none;
}
// A quest with its steps. state: 1 running, 3 complete.
inline std::string quest_entry(const char *quest, int32_t state, int32_t count, const std::string &steps) {
  // When it last changed, in ticks of 100 ns since year 1: 2026-12-22. It only sorts the journal.
  constexpr int64_t kTicks = 639334944000000000;
  return name_of("QuestAlias", quest) + number_of("QuestState", state) +
         list_of("QuestTaskGroupList", "SBSaveGameData_QuestTaskGroup", count, steps) + number_of("PathIndex", 0) +
         number_of("PathNodeIndex", 0) +
         property("LastUpdateTimestamp", "Int64Property", "",
                  std::string(reinterpret_cast<const char *>(&kTicks), sizeof kTicks)) +
         twins::fstring("None");
}
// Quest_Epic_Hidden as a save holds it once complete (Coop00's NewGamePlusBaseData, read with tools/save_read.py): all
// its 8 steps done. Those of step 2 (3) and step 4 (6) count children (QuestTaskTable).
inline std::string hidden_quest() {
  constexpr int32_t kChildren[8] = {0, 3, 0, 6};
  std::string steps;
  for (int n = 1; n <= 8; ++n)
    steps += quest_step("Quest_Epic_Hidden", n, true, false, kChildren[n - 1]);
  return quest_entry("Quest_Epic_Hidden", 3, 8, steps);
}
// DataMap_SBQuest with one running quest, as the game saves one: every step in its order, those before the row's done,
// that one running, the later ones without tasks. The names and values are those of a released-game save (read with
// tools/save_read.py): Quest_Epic_08 at M01 with M02 still to come, Quest_Sub_029 with M01 done and M02 running. The
// load 0x141c5c400 takes the quest and follows it when TrackingQuestAliases names it. 0x141c58ca0 makes exactly the
// steps listed and goes on at the first with the state 1 (TaskGroup_Progress). 0x141c6aaa0 makes exactly the tasks
// listed. Neither complains about a missing one, so the quest would hang then. hidden: with hidden_quest() in
// CompleteQuestList, which the same load takes entry by entry.
// shortcut: PathIndex and PathNodeIndex are 0, the path's start. When the marker leads her back in the game, write the
// node near her place.
inline std::string running(const Written &quest, bool hidden = false) {
  std::string steps;
  for (int n = 1; n <= quest.steps; ++n)
    steps += quest_step(quest.name, n, n < quest.now, n == quest.now);
  return map_of("DataMap_SBQuest", "NameProperty", "StructProperty", 1,
                twins::fstring("Quest") +
                    list_of("ProgressQuestList", "SBSaveGameData_QuestObject", 1,
                            quest_entry(quest.name, 1, quest.steps, steps)) +
                    list_of("CompleteQuestList", "SBSaveGameData_QuestObject", hidden, hidden ? hidden_quest() : "") +
                    list_of("FailedQuestList", "SBSaveGameData_QuestObject") +
                    property("TrackingQuestAliases", "ArrayProperty", twins::fstring("NameProperty"),
                             shortcut::i32(1) + twins::fstring(quest.name)) +
                    twins::fstring("None"));
}
// DataMap_SBEnv with one object of Zone_Nest_10 at On and nothing else. The entry's names and values are those of a
// released-game save, which holds a zone with one object too (Zone_DED40 with Xion_10_EnvS_042). The load 0x141d217a0
// touches the listed zones only and copies an entry whole (0x141d11eb0) without the table's values, so both states are
// listed. bZoneReset makes the first enter clear what does not stay (0x141d16b80: the save types 2 and 4). These two
// objects have type 1, ESBZoneObjSaveType_Save.
inline std::string zone_state(const char *env) {
  const std::string none = twins::fstring("None"), zero(12, '\0');
  constexpr char kObject[] = "ESBObjectState", kEnable[] = "ESBObject_Enable";
  std::string states;
  for (const char *state : {"Off", "On"})
    states += name_of("StateTagName", state) + flag_of("bDropedReward", false) + number_of("CurrentProgressValue", 0) +
              none;
  const std::string object =
      name_of("EnvStateSlotTag", "On") + state_of("EnvActivate", kObject, kEnable) +
      state_of("EnvActiveState", "ESBZoneEnvActiveState", "ESBENV_State_None") + name_of("EnvAlias", env) +
      map_of("StringBufferData", "ByteProperty", "StrProperty") +
      map_of("VectorBufferData", "ByteProperty", "StructProperty") +
      map_of("FloatBufferData", "ByteProperty", "FloatProperty") +
      map_of("IntBufferData", "ByteProperty", "IntProperty") +
      map_of("BoolBufferData", "ByteProperty", "BoolProperty") +
      state_of("SaveType", "ESBZoneObjectSaveType", "ESBZoneObjSaveType_Save") +
      list_of("StateInfoList", "SBSaveGameData_ZoneEnvStateInfo", 2, states) +
      list_of("EnvProgressInfo", "SBSaveGameData_ZoneEnvProgressInfo") + number_of("CurrentTriggerCount", 0) +
      struct_of("ActorLocation", "Vector", zero) + struct_of("ActorRotation", "Rotator", zero) +
      struct_of("QuestMarkerLocation", "Vector", zero) +
      struct_of("InteractData", "SBSaveGameData_InteractInfo",
                flag_of("bInteracted", false) + map_of("CustomDataMap", "NameProperty", "IntProperty") + none) +
      struct_of("PhysMainObject", "SBSaveGameData_ZoneEnvChildObjInfo",
                name_of("ObjectName", "None") +
                    state_of("ObjectType", "ESBZoneEnvChildObjectType", "ESBZoneEnvChildObjType_None") +
                    struct_of("Location", "Vector", zero) + struct_of("Rotation", "Rotator", zero) + none) +
      none;
  const std::string zone = flag_of("bDirty", true) + flag_of("bZoneReset", true) +
                           name_of("ZoneAlias", "Zone_Nest_10") + state_of("ZoneObjectState", kObject, kEnable) +
                           list_of("ZoneEnvStorageList", "SBSaveGameData_ZoneEnvStorage", 1, object) +
                           list_of("ZoneNpcStorageList", "SBSaveGameData_ZoneNpcStorage") +
                           list_of("ZoneTriggerStorageList", "SBSaveGameData_ZoneTriggerStorage") +
                           list_of("ZoneEventItemStorageList", "SBSaveGameData_ZoneEventItemStorage") +
                           list_of("ZoneEventActorStorageList", "SBSaveGameData_ZoneEventActorStorage") +
                           list_of("WorldObjectStorageMap", "SBSaveGameData_WorldObjectStorage") + none;
  return map_of("DataMap_SBEnv", "NameProperty", "StructProperty", 1,
                twins::fstring("Env") + list_of("WorldContainerList", "SBSaveGameData_WorldContainer") +
                    list_of("ZoneContainerList", "SBSaveGameData_ZoneContainer", 1, zone) + none);
}
constexpr const char *kKeyItems[] = {"EQ_DED_Item_CraneAccessKey", "EQ_Item_IED"};
// The New Game+ snapshot, a copy of an earlier playthrough's inventory and zones: the one property that may still name
// a key item. The load copies it aside (0x141cd98a0: save +0x6a0 to client +0x1c8). The body of 0x141cf52e0, which puts
// the save into the world, reads neither. The New Game+ setup 0x141cfa010 reads it.
constexpr char kSnapshot[] = "NewGamePlusBaseData";

// Why no replay save was made: a word for code and the log, and what it means.
struct Refusal {
  const char *word, *text;
};
inline constexpr Refusal kNoStart{"start", "the mission has no start yet"};
inline constexpr Refusal kHeader{"header",
                                 "it is not a save of the game (no EVAS header, version 1, with a GVAS body)"};
inline constexpr Refusal kChecksum{"checksum", "its checksum is wrong, so the file is damaged"};
inline constexpr Refusal kTags{"tags", "its properties do not parse to the end"};
inline constexpr Refusal kClass{"class", "it is not an SBSaveGame"};
inline constexpr Refusal kTwice{"twice", "it holds a property twice that a save holds once"};
inline constexpr Refusal kNoMap{"map", "it has no DataMap_FString with a MapName and a CampAlias"};
inline constexpr Refusal kNoPlayer{"player", "it has no PlayerActor with a place and a camp"};
inline constexpr Refusal kNoItems{"items", "it has no DataMap_SBItem with an inventory that parses"};
inline constexpr Refusal kNoSkills{"skills", "it has no DataMap_SBAcquisitionSkill with a skill list that parses"};
inline constexpr Refusal kNamed{"named", "it still names a key item of the area outside the inventory"};
inline constexpr Refusal kResult{"result", "the replay save does not read back as it should"};

// What build() left out, for the log: each property with its bytes, and the key items' names once per place.
struct Done {
  std::vector<std::pair<std::string, size_t>> left_out;
  std::vector<std::string> items;
};

// The body's bytes [at, end) replaced by bytes.
struct Edit {
  size_t at = 0, end = 0;
  std::string bytes;
};
using Edits = std::vector<Edit>;

inline bool key_item(const std::string &item) {
  for (const char *k : kKeyItems)
    if (shortcut::same_name(item, k))
      return true;
  return false;
}
inline std::string vec(float a, float b, float c) {
  const float v[3] = {a, b, c};
  return std::string(reinterpret_cast<const char *>(v), sizeof v);
}
// The int32 size at size_at follows what the edits from first on add and take away.
inline void resize(const std::string &b, Edits &edits, size_t first, size_t size_at) {
  int32_t size = 0;
  std::memcpy(&size, b.data() + size_at, 4);
  for (size_t i = first; i < edits.size(); ++i)
    size += int32_t(edits[i].bytes.size()) - int32_t(edits[i].end - edits[i].at);
  edits.push_back({size_at, size_at + 4, shortcut::i32(size)});
}
// A set's or a map's head at t's value: nothing to remove first, then its count. False when cut.
inline bool head(const std::string &b, const Tag &t, int32_t &count) {
  int32_t removed = 0;
  return shortcut::get32(b, t.value, t.end, removed) && !removed && shortcut::get32(b, t.value + 4, t.end, count) &&
         count >= 0;
}
// Every property of every entry of a map of names to structs, through each(key, property). False when the map does not
// parse or each() says so.
template <class Each> bool entries(const std::string &b, const Tag &map, Each &&each) {
  int32_t count = 0;
  if (map.type != "MapProperty" || map.value_type != "StructProperty" || !head(b, map, count))
    return false;
  size_t at = map.value + 8;
  for (int32_t i = 0; i < count; ++i) {
    std::string key;
    if (!shortcut::text(b, at, map.end, &key))
      return false;
    for (Tag t;;) {
      if (!shortcut::tag(b, at, map.end, t))
        return false;
      if (t.name == "None")
        break;
      if (!each(key, t))
        return false;
    }
  }
  return at == map.end;
}

// DataMap_FString: MapName and CampAlias.
inline bool edit_map(const Start &start, const std::string &b, const Tag &map, Edits &edits) {
  const size_t first = edits.size();
  int32_t count = 0;
  if (map.type != "MapProperty" || map.value_type != "StrProperty" || !head(b, map, count))
    return false;
  int names = 0, camps = 0;
  size_t at = map.value + 8;
  for (int32_t i = 0; i < count; ++i) {
    std::string key;
    if (!shortcut::text(b, at, map.end, &key))
      return false;
    const size_t value = at;
    if (!shortcut::text(b, at, map.end, nullptr))
      return false;
    if (key == "MapName")
      ++names, edits.push_back({value, at, twins::fstring(start.map)});
    else if (key == "CampAlias")
      ++camps, edits.push_back({value, at, twins::fstring(start.camp)});
  }
  resize(b, edits, first, map.size_at);
  return at == map.end && names == 1 && camps == 1;
}
// DataMap_SBActor: PlayerActor's place and camp.
inline bool edit_player(const Start &start, const std::string &b, const Tag &map, Edits &edits) {
  const size_t first = edits.size();
  const std::string place = vec(start.place[0], start.place[1], start.place[2]);
  const std::string turn = vec(0, start.yaw, 0); // Pitch, yaw, roll.
  constexpr const char *kFields[] = {"ActorLocation", "CampInteractActorLocation", "ActorRotation",
                                     "CampInteractActorRotation", "CampEnvSpawnAlias"};
  int seen[5] = {};
  if (!entries(b, map, [&](const std::string &key, const Tag &t) {
        if (key != "PlayerActor")
          return true;
        for (int i = 0; i < 5; ++i) {
          if (t.name != kFields[i])
            continue;
          ++seen[i];
          if (i == 4) {
            if (t.type != "NameProperty")
              return false;
            const size_t from = edits.size();
            edits.push_back({t.value, t.end, twins::fstring(start.camp)});
            resize(b, edits, from, t.size_at);
          } else {
            if (t.inner != (i < 2 ? "Vector" : "Rotator") || t.end - t.value != 12)
              return false;
            edits.push_back({t.value, t.end, i < 2 ? place : turn});
          }
        }
        return true;
      }))
    return false;
  resize(b, edits, first, map.size_at);
  return std::all_of(seen, seen + 5, [](int n) { return n == 1; });
}
// An inventory element with the rifle's bullets. It is written whole, not copied from another one: SB leaves a field of
// value 0 out of a save, so the other one may lack ItemChargeCount. ItemCount is what she holds, ItemChargeCount what
// the rifle can shoot. Both are 30 in a mission save after a rest at a camp. The two Guids only have to be the
// element's own.
inline std::string bullets() {
  const std::string none = twins::fstring("None"), guid = twins::fstring("Guid") + std::string(16, '\0');
  auto number = [](const char *name, int32_t n) { return property(name, "UInt32Property", "", shortcut::i32(n)); };
  return property("ItemAlias", "NameProperty", "", none) + property("ItemCount", "IntProperty", "", shortcut::i32(0)) +
         property("ItemInstance", "StructProperty", twins::fstring("SBItemInstance") + std::string(16, '\0'),
                  property("SavedGuid", "StructProperty", guid, "sbo rifle saved.") +
                      property("PocketGuid", "StructProperty", guid, "sbo rifle pocket") +
                      property("ItemAlias", "NameProperty", "", twins::fstring(kBullets)) + number("StatLevel", 1) +
                      number("ItemCount", kBulletCount) + number("ItemChargeCount", kBulletCount) +
                      property("Equiped", "BoolProperty", std::string(1, '\0'), "") + none) +
         none;
}
// What the rifle can shoot of an inventory element that parses: its ItemChargeCount, 0 without the field, -1 when the
// element is not the rifle's bullets.
inline int32_t charge_of(const std::string &b, size_t at, size_t end) {
  int32_t charge = 0;
  bool mine = false;
  for (Tag t; shortcut::tag(b, at, end, t) && t.name != "None";) {
    size_t in = t.value;
    for (Tag i; t.name == "ItemInstance" && shortcut::tag(b, in, t.end, i) && i.name != "None";) {
      std::string item;
      size_t v = i.value;
      if (i.name == "ItemAlias" && shortcut::text(b, v, i.end, &item))
        mine = shortcut::same_name(item, kBullets);
      else if (i.name == "ItemChargeCount")
        shortcut::get32(b, i.value, i.end, charge);
    }
  }
  return mine ? charge : -1;
}
// DataMap_SBItem: the key items out of every Inventory and ItemOtaineSet. rifle: the rifle's bullets in the Inventory,
// in place of hers when they are fewer.
inline bool edit_items(const std::string &b, const Tag &map, Edits &edits, Done &done, bool rifle) {
  const size_t first = edits.size();
  int inventories = 0;
  if (!entries(b, map, [&](const std::string &, const Tag &t) {
        const size_t from = edits.size();
        int32_t count = 0, left = 0;
        if (t.name == "Inventory" && t.type == "ArrayProperty" && t.inner == "StructProperty") {
          Tag list; // The elements' own tag: their name, StructProperty, their size, their struct.
          size_t at = t.value + 4;
          if (!shortcut::get32(b, t.value, t.end, count) || count < 0 || !shortcut::tag(b, at, t.end, list) ||
              list.type != "StructProperty" || list.end != t.end)
            return false;
          ++inventories;
          at = list.value;
          left = count;
          bool loaded = !rifle;
          for (int32_t i = 0; i < count; ++i) {
            const size_t next = shortcut::list_end(b, at, t.end);
            if (!next)
              return false;
            std::vector<std::string> names;
            if (!shortcut::element_items(b, at, next, names))
              return false;
            const auto hit = std::find_if(names.begin(), names.end(), key_item);
            if (hit != names.end()) {
              done.items.push_back(*hit);
              edits.push_back({at, next, {}});
              --left;
            } else if (const int32_t charge = rifle ? charge_of(b, at, next) : -1; charge >= kBulletCount) {
              loaded = true;
            } else if (charge >= 0) {
              edits.push_back({at, next, {}});
              --left;
            }
            at = next;
          }
          if (at != t.end)
            return false;
          if (!loaded)
            edits.push_back({at, at, bullets()}), ++left;
          resize(b, edits, from, list.size_at);
          edits.push_back({t.value, t.value + 4, shortcut::i32(left)});
        } else if (t.name == "ItemOtaineSet" && t.type == "SetProperty" && t.inner == "NameProperty") {
          if (!head(b, t, count))
            return false;
          left = count;
          size_t at = t.value + 8;
          for (int32_t i = 0; i < count; ++i) {
            const size_t start = at;
            std::string item;
            if (!shortcut::text(b, at, t.end, &item))
              return false;
            if (key_item(item)) {
              done.items.push_back(item);
              edits.push_back({start, at, {}});
              --left;
            }
          }
          if (at != t.end)
            return false;
          edits.push_back({t.value + 4, t.value + 8, shortcut::i32(left)});
        } else {
          return true;
        }
        resize(b, edits, from, t.size_at);
        return true;
      }))
    return false;
  resize(b, edits, first, map.size_at);
  return inventories > 0;
}

// DataMap_SBAcquisitionSkill: the skills of the start's modes that she has not learned, at the end of her list.
inline bool edit_skills(const Start &start, const std::string &b, const Tag &map, Edits &edits) {
  const size_t first = edits.size();
  int lists = 0;
  if (!entries(b, map, [&](const std::string &, const Tag &t) {
        if (t.name != "AcquisitionSkillList")
          return true;
        int32_t count = 0;
        Tag list; // The elements' own tag, as an Inventory's.
        size_t at = t.value + 4;
        if (t.type != "ArrayProperty" || t.inner != "StructProperty" || !shortcut::get32(b, t.value, t.end, count) ||
            count < 0 || !shortcut::tag(b, at, t.end, list) || list.type != "StructProperty" || list.end != t.end)
          return false;
        ++lists;
        at = list.value;
        std::vector<std::string> learned;
        for (int32_t i = 0; i < count; ++i) {
          for (Tag alias; alias.name != "None";) {
            if (!shortcut::tag(b, at, t.end, alias))
              return false;
            size_t v = alias.value;
            if (alias.name == "AcquisitionSkillAlias" && !shortcut::text(b, v, alias.end, &learned.emplace_back()))
              return false;
          }
        }
        if (at != t.end)
          return false;
        std::string added;
        for (const Lent &s : kModeSkills) {
          const auto same = [&](const std::string &have) { return shortcut::same_name(have, s.name); };
          if (!(start.modes & s.mode) || std::any_of(learned.begin(), learned.end(), same))
            continue;
          ++count;
          added +=
              property("AcquisitionSkillAlias", "NameProperty", "", twins::fstring(s.name)) + twins::fstring("None");
        }
        const size_t from = edits.size();
        edits.push_back({at, at, added});
        resize(b, edits, from, list.size_at);
        edits.push_back({t.value, t.value + 4, shortcut::i32(count)});
        resize(b, edits, from, t.size_at);
        return true;
      }))
    return false;
  resize(b, edits, first, map.size_at);
  return lists == 1;
}

// The edits that make a GVAS body a replay's at that start, in order, or the refusal. A replay's own body gives edits
// that change nothing, which proven() uses. online: the start on the Online save (tutorials_done(true)).
inline const Refusal *plan(const Start &start, const std::string &b, Edits &edits, Done &done, bool online = false) {
  edits.clear();
  done = Done();
  shortcut::Body parts;
  if (!shortcut::body(b, parts) || parts.end + 4 != b.size())
    return &kTags;
  if (parts.cls != shortcut::kClass)
    return &kClass;
  const Tag *map = nullptr, *player = nullptr, *items = nullptr, *flags = nullptr, *skills = nullptr, *quests = nullptr,
            *zones = nullptr;
  for (const Tag &t : parts.tags) {
    const bool ours = (start.written.name && t.name == "DataMap_SBQuest") || (start.env && t.name == "DataMap_SBEnv");
    if (!ours && std::any_of(std::begin(kLeftOut), std::end(kLeftOut), [&](const char *n) { return t.name == n; })) {
      done.left_out.emplace_back(t.name, t.end - t.start);
      edits.push_back({t.start, t.end, {}});
    }
    const Tag **slot = t.name == "DataMap_FString"              ? &map
                       : t.name == "DataMap_SBActor"            ? &player
                       : t.name == "DataMap_SBItem"             ? &items
                       : t.name == "DataMap_SBAcquisitionSkill" ? &skills
                       : t.name == "SBAchievement"              ? &flags
                       : t.name == "DataMap_SBQuest"            ? &quests
                       : t.name == "DataMap_SBEnv"              ? &zones
                                                                : nullptr;
    if (slot && *slot)
      return &kTwice;
    if (slot)
      *slot = &t;
  }
  // A property of the start's own, in place of the save's, or before the closing None when it has none. One that
  // already is the start's stays, so a replay save plans no change.
  const auto own = [&](const Tag *t, const std::string &made) {
    if (!t)
      edits.push_back({parts.tags.back().start, parts.tags.back().start, made});
    else if (b.compare(t->start, t->end - t->start, made)) {
      done.left_out.emplace_back(t->name, t->end - t->start);
      edits.push_back({t->start, t->end, made});
    }
  };
  own(flags, tutorials_done(online, &start));
  if (start.written.name)
    own(quests, running(start.written, start.hidden));
  if (start.env)
    own(zones, zone_state(start.env));
  if (!map || !edit_map(start, b, *map, edits))
    return &kNoMap;
  if (!player || !edit_player(start, b, *player, edits))
    return &kNoPlayer;
  if (!items || !edit_items(b, *items, edits, done, start.modes & kRifle))
    return &kNoItems;
  if (start.modes && (!skills || !edit_skills(start, b, *skills, edits)))
    return &kNoSkills;
  // Stable: two properties put before the closing None keep their order.
  std::stable_sort(edits.begin(), edits.end(), [](const Edit &a, const Edit &c) { return a.at < c.at; });
  return nullptr;
}
inline std::string splice(const std::string &b, const Edits &edits) {
  std::string out;
  out.reserve(b.size());
  size_t from = 0;
  for (const Edit &e : edits) {
    out.append(b, from, e.at - from).append(e.bytes);
    from = e.end;
  }
  return out.append(b, from, std::string::npos);
}
// Whether made is b with these edits and nothing else: every byte between two edits is b's. Then made is parsed from
// its start and planned again: it must need no change, so nothing left out is there and every field is set.
inline bool proven(const Start &start, const std::string &b, const Edits &edits, const std::string &made,
                   bool online = false) {
  size_t from = 0, at = 0;
  for (const Edit &e : edits) {
    const size_t same = e.at - from;
    if (made.compare(at, same, b, from, same) || made.compare(at + same, e.bytes.size(), e.bytes))
      return false;
    at += same + e.bytes.size();
    from = e.end;
  }
  if (made.compare(at, std::string::npos, b, from, std::string::npos))
    return false;
  Edits again;
  Done none;
  if (plan(start, made, again, none, online))
    return false;
  return std::none_of(again.begin(), again.end(),
                      [&](const Edit &e) { return made.compare(e.at, e.end - e.at, e.bytes) != 0; });
}
// Whether a property other than the New Game+ snapshot names a key item anywhere.
inline bool names_key_item(const std::string &b) {
  shortcut::Body parts;
  shortcut::body(b, parts);
  for (const Tag &t : parts.tags)
    if (t.name != kSnapshot)
      for (const char *item : kKeyItems)
        if (shortcut::holds(b.substr(t.start, t.end - t.start), item))
          return true;
  return false;
}

// start: the mission's row, null when it has none. save: the bytes of a coop save as the game wrote them. Null with out
// the replay save, wrapped as the game wraps its own, or the refusal with out empty. done is what was left out.
// online: the start on the Online save.
inline const Refusal *build(const Start *start, const std::string &save, std::string &out, Done &done,
                            bool online = false) {
  out.clear();
  done = Done();
  if (!start)
    return &kNoStart;
  if (save.size() < 16 || save.compare(0, 4, "EVAS") || save[4] != 1 || save.compare(8, 4, "GVAS"))
    return &kHeader;
  if (!twins::game_save(save))
    return &kChecksum;
  const std::string b = save.substr(8, save.size() - 12);
  Edits edits;
  if (const Refusal *why = plan(*start, b, edits, done, online))
    return why;
  const std::string made = splice(b, edits);
  if (!proven(*start, b, edits, made, online))
    return &kResult;
  if (names_key_item(made))
    return &kNamed;
  std::string built = shortcut::wrap(made);
  if (!twins::game_save(built))
    return &kResult;
  out = std::move(built);
  return nullptr;
}

// The log's line for a built replay save.
inline std::string built_line(const Done &done, size_t bytes) {
  std::string line = "replay save of Eidos 7 built: " + std::to_string(bytes) + " bytes, left out";
  for (const auto &[name, size] : done.left_out)
    line += " " + name + " (" + std::to_string(size) + " bytes),";
  return line + " " + std::to_string(done.items.size()) + " key item entries";
}

} // namespace sbo::replay
