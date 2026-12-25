// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The replay save (story/replay/replay.h) on built saves: the story blocks and the snapshot pair left out, the
// achievement list made the skill menu's tutorials' alone, the two key items out of Inventory and ItemOtaineSet, map,
// camp and place set, every size and count fixed and the rest byte for byte. The expected save is written here from its
// parts, not with the header's code. Eidos 7's two saves also keep the size and the checksum they had before their
// start came from starts.h. Another row gives its own map, camp and place. A mission without a row gives nothing. A row
// with modes adds their marks, the skills she lacks and the rifle's bullets. A row past its quest's first step holds
// the quest with every step in its order. The finales hold their marks, one object of the Nest and mission 13 a
// finished quest too. Nothing else changes. Then each refusal with its word, and the read-back
// check on results with one wrong byte. No save of a player is in here.
#include "story/replay/replay.h"

#include <cassert>
#include <cmath>
#include <cstdio>
#include <set>

#include "made_save.h"

namespace rp = sbo::replay;

namespace {
std::string word(const std::string &save) {
  std::string out = "left over";
  rp::Done done;
  const std::string before = save;
  const rp::Refusal *why = rp::build(&rp::kEidos7, save, out, done);
  assert(save == before && out.empty() == (why != nullptr));
  return why ? why->word : "";
}
std::string word_of(const std::string &props) { return word(wrap(gvas(props))); }
// The achievement list a replay save holds: the skill menu's three tutorials and the first camp's guide done, as a
// released-game save holds a completed entry. A start on the Online save adds the hair salon's two (kOnline).
std::string done_entry(const std::string &alias) {
  return name_prop("AchievementAlias", alias) + tag("ProgressValue", "UInt32Property", "", i32(1)) +
         tag("bCompleted", "BoolProperty", std::string(1, '\1'), "") + tag("bRecievedReward", "BoolProperty", kNo, "") +
         kNone;
}
std::string done_list(int32_t count, const std::string &entries) {
  return raw("SBAchievement", "SBSaveGameData_Achievement",
             tag("AchievementList", "ArrayProperty", fs("StructProperty"),
                 i32(count) + raw("AchievementList", "SBSaveGameData_AchievementObject", entries)) +
                 kNone);
}
const std::string kDone = done_entry("Ach_UT_SkillUnlock_JustEvade_Complete") +
                          done_entry("Ach_UT_SkillUnlock_Blink_Complete") +
                          done_entry("Ach_UT_SkillUnlock_Repulse_Complete") +
                          done_entry("Ach_Guide_AcqSkill_JustEvade1");
const std::string kTutorials = done_list(4, kDone);
const std::string kOnline = done_list(6, kDone + done_entry("Ach_LV_Quest_Sub_031_Complete_Maintain") +
                                             done_entry("Ach_Equip_OpenFinishHair"));
// kSource as the replay save of a start, written from its parts.
const std::vector<std::string> kObtained{"HP_Potion", "BS_56"};
const std::string kItems = items({kGear, kPotion}, kObtained);
std::string replayed(const std::string &map, const std::string &camp, const std::string &place, const std::string &turn,
                     const std::string &list, const std::string &held_items = kItems,
                     const std::string &skills = kSkills, const std::string &quest = "") {
  return wrap(gvas(kStart + actors(place, turn, place, turn, camp) + quest + held_items + skills + list +
                   strings(map, camp) + kSnapshot));
}
// The quest a start holds, as a released-game save holds a running one: its steps S_M01 and on, those before `now`
// done.
std::string structs(const std::string &name, const std::string &of, int32_t count, const std::string &all) {
  return tag(name, "ArrayProperty", fs("StructProperty"), i32(count) + raw(name, of, all));
}
std::string whole(const std::string &name, int32_t n) { return tag(name, "IntProperty", "", i32(n)); }
std::string held_quest(const std::string &quest, int steps, int now, const std::string &complete = "") {
  const std::string no_map = i32(0) + i32(0), names = fs("NameProperty"), numbers = fs("IntProperty");
  std::string all;
  for (int n = 1; n <= steps; ++n) {
    const std::string step = quest + "_M0" + std::to_string(n), state = n < now ? "Complete" : "Progress";
    const std::string task =
        name_prop("TaskAlias", step + "_T01") + whole("CurrentValue", n < now ? 1 : 0) +
        tag("TaskState", "ByteProperty", fs("ESBQuestTaskState"), fs("ESBQuestTaskState_" + state)) +
        whole("CompleteOrder", -1) + tag("CustomIntMap", "MapProperty", names + numbers, no_map) +
        tag("CustomFloatMap", "MapProperty", names + fs("FloatProperty"), no_map) +
        tag("ChildTaskAliasList", "ArrayProperty", names, i32(0)) + kNone;
    all += name_prop("TaskGroupAlias", step) +
           tag("TaskGroupState", "ByteProperty", fs("ESBQuestTaskGroupState"),
               fs("TaskGroup_" + (n > now ? "None" : state))) +
           tag("TaskValueMap", "MapProperty", numbers + numbers, no_map);
    if (n > now)
      all += structs("TaskInfoList", "SBSaveGameData_QuestTaskInfo", 0, "") +
             names_map("AllChildTaskList", "StructProperty", 0, "");
    else
      all += structs("TaskInfoList", "SBSaveGameData_QuestTaskInfo", 1,
                     structs("TaskList", "SBSaveGameData_QuestTask", 1, task) + kNone) +
             names_map("AllChildTaskList", "StructProperty", 1, fs(step + "_T01") + task);
    all += whole("PathIndex", 0) + whole("PathNodeIndex", 0) + kNone;
  }
  const int64_t ticks = 639334944000000000;
  const std::string entry =
      name_prop("QuestAlias", quest) + whole("QuestState", 1) +
      structs("QuestTaskGroupList", "SBSaveGameData_QuestTaskGroup", steps, all) + whole("PathIndex", 0) +
      whole("PathNodeIndex", 0) +
      tag("LastUpdateTimestamp", "Int64Property", "", std::string(reinterpret_cast<const char *>(&ticks), 8)) + kNone;
  return names_map("DataMap_SBQuest", "StructProperty", 1,
                   fs("Quest") + structs("ProgressQuestList", "SBSaveGameData_QuestObject", 1, entry) +
                       structs("CompleteQuestList", "SBSaveGameData_QuestObject", !complete.empty(), complete) +
                       structs("FailedQuestList", "SBSaveGameData_QuestObject", 0, "") +
                       tag("TrackingQuestAliases", "ArrayProperty", names, i32(1) + fs(quest)) + kNone);
}
// Quest_Epic_Hidden as a released-game save holds it once complete: 8 steps, the second with 3 tasks to count, the
// fourth with 6.
std::string hidden_done() {
  const std::string no_map = i32(0) + i32(0), names = fs("NameProperty"), numbers = fs("IntProperty");
  const auto task = [&](const std::string &alias, int32_t value, int32_t order, int32_t count,
                        const std::string &children) {
    return name_prop("TaskAlias", alias) + whole("CurrentValue", value) +
           tag("TaskState", "ByteProperty", fs("ESBQuestTaskState"), fs("ESBQuestTaskState_Complete")) +
           whole("CompleteOrder", order) + tag("CustomIntMap", "MapProperty", names + numbers, no_map) +
           tag("CustomFloatMap", "MapProperty", names + fs("FloatProperty"), no_map) +
           tag("ChildTaskAliasList", "ArrayProperty", names, i32(count) + children) + kNone;
  };
  std::string all;
  for (int n = 1; n <= 8; ++n) {
    const std::string step = "Quest_Epic_Hidden_M0" + std::to_string(n), top = step + "_T01";
    const int32_t count = n == 2 ? 3 : n == 4 ? 6 : 0;
    std::string aliases, children;
    for (int32_t c = 1; c <= count; ++c) {
      const std::string child = top + "_" + std::to_string(c);
      aliases += fs(child);
      children += fs(child) + task(child, 1, c, 0, "");
    }
    const std::string parent = task(top, count ? count : 1, -1, count, aliases);
    all += name_prop("TaskGroupAlias", step) +
           tag("TaskGroupState", "ByteProperty", fs("ESBQuestTaskGroupState"), fs("TaskGroup_Complete")) +
           tag("TaskValueMap", "MapProperty", numbers + numbers, no_map) +
           structs("TaskInfoList", "SBSaveGameData_QuestTaskInfo", 1,
                   structs("TaskList", "SBSaveGameData_QuestTask", 1, parent) + kNone) +
           names_map("AllChildTaskList", "StructProperty", count + 1, children + fs(top) + parent) +
           whole("PathIndex", 0) + whole("PathNodeIndex", 0) + kNone;
  }
  const int64_t ticks = 639334944000000000;
  return name_prop("QuestAlias", "Quest_Epic_Hidden") + whole("QuestState", 3) +
         structs("QuestTaskGroupList", "SBSaveGameData_QuestTaskGroup", 8, all) + whole("PathIndex", 0) +
         whole("PathNodeIndex", 0) +
         tag("LastUpdateTimestamp", "Int64Property", "", std::string(reinterpret_cast<const char *>(&ticks), 8)) +
         kNone;
}
// The zone states a finale's start holds: Zone_Nest_10 with that one object at On.
std::string nest(const std::string &object) {
  const std::string zero = f3(0, 0, 0), yes(1, '\1'), on = fs("ESBObject_Enable"), of = fs("ESBObjectState");
  const auto flag = [](const std::string &name, const std::string &v) { return tag(name, "BoolProperty", v, ""); };
  const auto buffer = [](const std::string &name, const std::string &type) {
    return tag(name, "MapProperty", fs("ByteProperty") + fs(type), i32(0) + i32(0));
  };
  std::string states;
  for (const char *state : {"Off", "On"})
    states += name_prop("StateTagName", state) + flag("bDropedReward", kNo) + whole("CurrentProgressValue", 0) + kNone;
  const std::string entry =
      name_prop("EnvStateSlotTag", "On") + tag("EnvActivate", "ByteProperty", of, on) +
      tag("EnvActiveState", "ByteProperty", fs("ESBZoneEnvActiveState"), fs("ESBENV_State_None")) +
      name_prop("EnvAlias", object) + buffer("StringBufferData", "StrProperty") +
      buffer("VectorBufferData", "StructProperty") + buffer("FloatBufferData", "FloatProperty") +
      buffer("IntBufferData", "IntProperty") + buffer("BoolBufferData", "BoolProperty") +
      tag("SaveType", "ByteProperty", fs("ESBZoneObjectSaveType"), fs("ESBZoneObjSaveType_Save")) +
      structs("StateInfoList", "SBSaveGameData_ZoneEnvStateInfo", 2, states) +
      structs("EnvProgressInfo", "SBSaveGameData_ZoneEnvProgressInfo", 0, "") + whole("CurrentTriggerCount", 0) +
      raw("ActorLocation", "Vector", zero) + raw("ActorRotation", "Rotator", zero) +
      raw("QuestMarkerLocation", "Vector", zero) +
      raw("InteractData", "SBSaveGameData_InteractInfo",
          flag("bInteracted", kNo) + names_map("CustomDataMap", "IntProperty", 0, "") + kNone) +
      raw("PhysMainObject", "SBSaveGameData_ZoneEnvChildObjInfo",
          name_prop("ObjectName", "None") +
              tag("ObjectType", "ByteProperty", fs("ESBZoneEnvChildObjectType"), fs("ESBZoneEnvChildObjType_None")) +
              raw("Location", "Vector", zero) + raw("Rotation", "Rotator", zero) + kNone) +
      kNone;
  std::string zone = flag("bDirty", yes) + flag("bZoneReset", yes) + name_prop("ZoneAlias", "Zone_Nest_10") +
                     tag("ZoneObjectState", "ByteProperty", of, on) +
                     structs("ZoneEnvStorageList", "SBSaveGameData_ZoneEnvStorage", 1, entry);
  for (const char *none : {"Npc", "Trigger", "EventItem", "EventActor"})
    zone += structs(std::string("Zone") + none + "StorageList", std::string("SBSaveGameData_Zone") + none + "Storage",
                    0, "");
  zone += structs("WorldObjectStorageMap", "SBSaveGameData_WorldObjectStorage", 0, "") + kNone;
  return names_map("DataMap_SBEnv", "StructProperty", 1,
                   fs("Env") + structs("WorldContainerList", "SBSaveGameData_WorldContainer", 0, "") +
                       structs("ZoneContainerList", "SBSaveGameData_ZoneContainer", 1, zone) + kNone);
}
// The skill map as a save of the game holds it: a list of names.
std::string learned(const std::vector<std::string> &skills) {
  std::string all;
  for (const std::string &s : skills)
    all += name_prop("AcquisitionSkillAlias", s) + kNone;
  return names_map(
      "DataMap_SBAcquisitionSkill", "StructProperty", 1,
      fs("AcquisitionSkill") +
          tag("AcquisitionSkillList", "ArrayProperty", fs("StructProperty"),
              i32(int32_t(skills.size())) + raw("AcquisitionSkillList", "SBSaveGameData_AcquisitionSkillObject", all)) +
          tag("SkillSlotMap", "MapProperty", fs("ByteProperty") + fs("UInt32Property"), i32(0) + i32(0)) + kNone);
}
// What a mode gives, from the tables: its mark, "" for none, and its skills.
struct Gives {
  unsigned mode;
  std::string mark;
  std::vector<std::string> skills;
};
const std::vector<Gives> kGives = {
    {rp::kRifle, "OpenMode_TPS", {"P_Eve_ModeOpen_TPS"}},
    {rp::kBurst, "OpenMode_Burst", {"P_Eve_ModeOpen_Burst"}},
    {rp::kTachy,
     "OpenMode_Tachy",
     {"P_Eve_ModeOpen_Tachy", "TachyMode1", "TachyMode_LightAttack1", "TachyMode_StrongAttack1",
      "TachyMode_DashAttack1", "TachyMode_Air_LightAttack1", "TachyMode_Air_StrongAttack1", "TachyMode_ChainStab1",
      "TachyMode_ScrewAttack1", "TachyMode_Guard1", "TachyMode_Evade1"}},
    {rp::kDoubleJump, "", {"DoubleJump1"}}};
// The Online save's list with the marks of the modes.
std::string online_list(unsigned modes, const std::vector<std::string> &marks = {}) {
  int32_t count = 6;
  std::string all =
      kDone + done_entry("Ach_LV_Quest_Sub_031_Complete_Maintain") + done_entry("Ach_Equip_OpenFinishHair");
  for (const Gives &g : kGives)
    if (modes & g.mode && !g.mark.empty())
      all += done_entry(g.mark), ++count;
  for (const std::string &mark : marks)
    all += done_entry(mark), ++count;
  return done_list(count, all);
}
std::string with_skills(std::vector<std::string> skills, unsigned modes) {
  for (const Gives &g : kGives)
    if (modes & g.mode)
      skills.insert(skills.end(), g.skills.begin(), g.skills.end());
  return learned(skills);
}
// An inventory element of the rifle's bullets. charge < 0: no ItemChargeCount, as SB leaves a field of value 0 out.
std::string number(const std::string &name, int32_t n) { return tag(name, "UInt32Property", "", i32(n)); }
std::string bullets(int32_t count, int32_t charge, const std::string &alias = "Bullet_Normal") {
  return name_prop("ItemAlias", "None") + tag("ItemCount", "IntProperty", "", i32(0)) +
         raw("ItemInstance", "SBItemInstance",
             raw("SavedGuid", "Guid", "sbo rifle saved.") + raw("PocketGuid", "Guid", "sbo rifle pocket") +
                 name_prop("ItemAlias", alias) + number("StatLevel", 1) + number("ItemCount", count) +
                 (charge < 0 ? "" : number("ItemChargeCount", charge)) + tag("Equiped", "BoolProperty", kNo, "") +
                 kNone) +
         kNone;
}
// A save's size and its last four bytes, the game's checksum over the whole body.
bool sums(const std::string &save, size_t size, uint32_t crc) {
  return save.size() == size && !save.compare(size - 4, 4, i32(int32_t(crc)));
}
} // namespace

int main() {
  // The whole of it, against a save written from its parts.
  const std::string &source = kSource;
  const std::string landing = f3(44642.76171875f, -88091.546875f, 15031.5390625f), turn = f3(0, 78.22325897216797f, 0);
  const std::string expected = replayed("F02", "DED10_EnvS_158", landing, turn, kTutorials);
  std::string out;
  rp::Done done;
  const std::string before = source;
  assert(!rp::build(&rp::kEidos7, source, out, done) && source == before);
  assert(out == expected && sums(out, 3758, 0xa4db7e05));
  assert(done.left_out.size() == 6 && done.left_out[2].first == "DataMap_SBQuest" &&
         done.left_out[2].second == kQuests.size());
  assert(done.left_out.back().first == "SBAchievement" && done.left_out.back().second == kFlags.size());
  assert((done.items == std::vector<std::string>{"EQ_Item_IED", "eq_ded_item_craneaccesskey",
                                                 "EQ_DED_Item_CraneAccessKey", "EQ_Item_IED"}));
  const std::string line = rp::built_line(done, out.size());
  assert(line.find("left out bEnableSnapShot (") != std::string::npos &&
         line.find(" 4 key item entries") != std::string::npos);
  // A replay save goes through again unchanged.
  std::string twice;
  assert(!rp::build(&rp::kEidos7, out, twice, done) && twice == out && done.left_out.empty() && done.items.empty());

  assert(rp::tutorials_done() == kTutorials && rp::tutorials_done(true) == kOnline);
  // Eidos 7's start on the Online save: the same save with the hair salon's entries in the list, and only there.
  {
    std::string online, again;
    assert(!rp::build(&rp::kEidos7, source, online, done, true) && sums(online, 4220, 0x6b945990));
    assert(online == replayed("F02", "DED10_EnvS_158", landing, turn, kOnline));
    assert(!rp::build(&rp::kEidos7, online, again, done, true) && again == online && done.left_out.empty());
    // A coop replay of it drops the salon's entries again.
    assert(!rp::build(&rp::kEidos7, online, again, done) && again == out);
  }

  // The rows: each mission once, 1 to 15. No row, no save.
  assert(rp::start_of(1) == &rp::kEidos7);
  for (const rp::Start &s : rp::kStarts)
    assert(s.mission >= 1 && s.mission <= 15 && rp::start_of(s.mission) == &s);
  for (int mission : {-1, 0, 16})
    assert(!rp::start_of(mission));
  // The rows as Lua reads them: the finales only while the guard on SB's ending data is in.
  assert(rp::starts_line(true) == "mission_starts=111111111111111");
  assert(rp::starts_line(false) == "mission_starts=111111111111000");
  std::string none = "left over";
  assert(rp::build(nullptr, source, none, done, true) == &rp::kNoStart && none.empty());
  // Another row's map, camp and place, also over a save that holds Eidos 7's.
  constexpr rp::Start kOther{12, "E03_Made_P", "WLA_10_EnvS_001", {-1.5f, 20.25f, -300.0f}, -71.75f, "Zone_WLA_10", 25};
  for (const std::string &from : {source, expected}) {
    std::string other;
    assert(!rp::build(&kOther, from, other, done, true));
    assert(other == replayed("E03_Made_P", "WLA_10_EnvS_001", f3(-1.5f, 20.25f, -300), f3(0, -71.75f, 0), kOnline));
  }

  // The modes of a row, each alone and all of them. A skill she has, in any case, is not written twice.
  const std::string mode_place = f3(1, 2, 3), mode_turn = f3(0, 4, 0);
  const auto armed = [&](unsigned modes, const std::string &from, const std::string &items_then,
                         const std::string &skills_then) {
    const rp::Start start{5, "E05_Made_P", "Camp_1", {1, 2, 3}, 4, nullptr, 19, modes};
    std::string with, again;
    assert(!rp::build(&start, from, with, done, true));
    assert(with ==
           replayed("E05_Made_P", "Camp_1", mode_place, mode_turn, online_list(modes), items_then, skills_then));
    assert(!rp::build(&start, with, again, done, true) && again == with && done.left_out.empty() && done.items.empty());
  };
  const std::string kLoaded = items({kGear, kPotion, bullets(30, 30)}, kObtained);
  for (unsigned modes = 0; modes < 16; ++modes)
    armed(modes, story(kOldItems, learned({"JustEvade1", "Blaze1"})), modes & rp::kRifle ? kLoaded : kItems,
          with_skills({"JustEvade1", "Blaze1"}, modes));
  armed(rp::kRifle, story(kOldItems, learned({})), kLoaded, learned({"P_Eve_ModeOpen_TPS"}));
  armed(rp::kRifle | rp::kDoubleJump, story(kOldItems, learned({"doublejump1", "Blaze1", "P_Eve_ModeOpen_TPS"})),
        kLoaded, learned({"doublejump1", "Blaze1", "P_Eve_ModeOpen_TPS"}));
  // Bullets she holds stay when they are enough. Fewer, or without a charge field, give way to the start's.
  for (const auto &[held, then] :
       std::vector<std::pair<std::string, std::string>>{{bullets(60, 60), bullets(60, 60)},
                                                        {bullets(30, 30), bullets(30, 30)},
                                                        {bullets(60, 4), bullets(30, 30)},
                                                        {bullets(60, -1), bullets(30, 30)},
                                                        {bullets(4, 4, "bullet_normal"), bullets(30, 30)}}) {
    const std::string from = story(items({kGear, held}, kObtained), learned({"P_Eve_ModeOpen_TPS"}));
    armed(rp::kRifle, from, items({kGear, then}, kObtained), learned({"P_Eve_ModeOpen_TPS"}));
    armed(rp::kBurst, from, items({kGear, held}, kObtained), with_skills({"P_Eve_ModeOpen_TPS"}, rp::kBurst));
  }
  armed(rp::kRifle, story(items({bullets(9, 9, "Bullet_Missile"), kPotion}, kObtained), learned({"Blaze1"})),
        items({bullets(9, 9, "Bullet_Missile"), kPotion, bullets(30, 30)}, kObtained), with_skills({"Blaze1"}, 1));

  // A quest the start holds: every step of it, at the first, a middle and the last one. It takes the place of the
  // save's quests. A save with no quests and no achievements gets both before its closing None.
  for (int now = 1; now <= 3; ++now) {
    const rp::Start start{7, "XI_Made", "Camp_1", {1, 2, 3}, 4, nullptr, 19, 0, {"Quest_Made", 3, now}};
    std::string with, again;
    assert(!rp::build(&start, source, with, done, true));
    assert(with == replayed("XI_Made", "Camp_1", mode_place, mode_turn, kOnline, kItems, kSkills,
                            held_quest("Quest_Made", 3, now)));
    assert(!rp::build(&start, with, again, done, true) && again == with && done.left_out.empty());
    assert(!rp::build(&start, wrap(gvas(kOldActors + kOldItems + kOldStrings)), with, done, true));
    const std::string tail = kOnline + held_quest("Quest_Made", 3, now) + kNone + i32(0);
    assert(with.compare(with.size() - 4 - tail.size(), tail.size(), tail) == 0);
    assert(!rp::build(&start, with, again, done, true) && again == with && done.left_out.empty());
    assert(rp::build(&start, wrap(gvas(kOldActors + kQuests + kQuests + kOldItems + kOldStrings)), with, done, true) ==
           &rp::kTwice);
  }
  // A row asks for its quest, or the mission gives it, or the start holds it. Never two of them.
  for (const rp::Start &s : rp::kStarts)
    assert(!s.written.name || (!s.zone && s.written.now >= 1 && s.written.now <= s.written.steps));

  // A row's marks come last in the done list. None is a trophy, a kill, one SB takes an ending or its boss from, or
  // the one that opens the next mission's warp. A finale holds the ending write's mark, so SB never starts that write.
  // It holds the door's mark and one object of its fight, since the door does nothing with one of the two alone. Only
  // mission 13 holds the finished quest and that quest's mark.
  const std::set<std::string> never{"Ach_LV_Quest_Epic_011_Clear", "Ach_Ending_KillElder",     "Ach_Ending_KillLily",
                                    "Ach_Ending_SaveLily",         "Nest_Elder_KillCharacter", "Nest_Ending",
                                    "Nest_Providence_KillCharacter"};
  for (const rp::Start &s : rp::kStarts) {
    std::set<std::string> marks;
    for (const char *m : s.marks) {
      const std::string mark = m ? m : "";
      assert(mark.rfind("Trophy_", 0) && mark.rfind("Kill_", 0) && !never.count(mark));
      marks.insert(mark);
    }
    const bool finale = s.mission >= 13;
    assert(marks.count("Ach_Ending_VolatilityAchievement") == finale);
    assert(marks.count("Ach_LV_NestBossBattleRoom_FirstEntering") == finale && !!s.env == finale);
    assert(marks.count("Ach_LV_Quest_Epic_Hidden_Clear") == s.hidden && s.hidden == (s.mission == 13));
    assert(!s.hidden || s.written.name);
  }

  // Mission 4 looks away from the way back to Xion: the middle of WLA_10_ZTrigger_001 in E03_Area01_A_LD_Visible.
  const rp::Start &gate = *rp::start_of(4);
  const float faces = gate.yaw * 3.14159265f / 180;
  assert((15897.69f - gate.place[0]) * std::cos(faces) + (-20248.13f - gate.place[1]) * std::sin(faces) < 0);

  // Mission 12 stands inside WLA_10_ZTrigger_013. With Quest_Epic_11 held, the game would open the next mission's warp.
  assert(!rp::start_of(12)->written.name);

  // Each mission's start on the Online save: its row's map, camp, place, yaw and modes, the salon's entries. No quest
  // but the one its row holds.
  struct Begins {
    int mission;
    const char *map, *camp;
    float x, y, z, yaw;
    unsigned modes = 0;
    std::string quest = "";
    std::vector<std::string> marks = {};
  };
  const std::string door = "Ach_LV_NestBossBattleRoom_FirstEntering", write = "Ach_Ending_VolatilityAchievement";
  const unsigned all_modes = rp::kRifle | rp::kBurst | rp::kTachy | rp::kDoubleJump;
  const auto finale = [&](int mission, const std::string &quest, const std::string &object,
                          const std::vector<std::string> &marks) {
    return Begins{mission, "C05", "Nest_10_EnvS_001", -39754.336f, 58147.543f, -1260.944f, -115.51726f,
                  all_modes, held_quest("Quest_Epic_13", 1, 1, quest) + nest(object), marks};
  };
  const std::string saved = story(kOldItems, learned({"JustEvade1"}));
  for (const Begins &b :
       {Begins{2, "F02", "DED20_EnvS_166", 32409, -18635, 20721, 84.37499f},
        Begins{3, "F02", "DED20_EnvS_166", 32409, -18635, 20721, 84.37499f},
        Begins{4, "E03_WasteLand_P", "WLA_10_EnvS_179", 14879.522f, -18157.926f, 3179.7744f, 99.76053f, rp::kRifle,
               held_quest("Quest_Epic_04", 3, 1)},
        Begins{5, "E05_GreatDesert_P", "WLB_40_EnvS_002", 11690.321f, 33577.133f, -19140.055f, -90.00012f, rp::kRifle},
        Begins{6, "Matrix_XI", "ME_05_EnvS_057", 70419.875f, -76059.49f, 1625.8279f, 20.077414f,
               rp::kRifle | rp::kBurst, held_quest("Quest_Epic_06", 3, 2)},
        Begins{7, "Matrix_XI", "ME_06_EnvS_021", 104730, -106800, -26303, -67.49995f, rp::kRifle | rp::kBurst,
               held_quest("Quest_Epic_06", 3, 2)},
        Begins{8, "E05_GreatDesert_P", "WLB_10_EnvS_050", 41404.06f, -19094.875f, -19952.912f, -34.81776f,
               rp::kRifle | rp::kBurst | rp::kTachy | rp::kDoubleJump},
        Begins{9, "F01", "DED40_EnvS_124", -3117.2117f, -55964.516f, 16234.297f, -208.4742f, all_modes},
        Begins{10, "B07", "SE_01_EnvS_049", 13640.344f, -25483.516f, 4870.058f, 177.1877f, all_modes},
        Begins{11, "B07", "SE_07_EnvS_076", 259685.5f, -216768.44f, 2150.571f, -137.81241f, all_modes},
        Begins{12, "E03_WasteLand_P", "WLA_10_EnvS_179", -42510.914f, -14641.882f, -2682.1282f, -172.68597f,
               all_modes, "", {"Complete_Quest_Quest_Epic_11"}},
        finale(13, hidden_done(), "Nest_10_EnvS_013", {door, "Ach_LV_Quest_Epic_Hidden_Clear", write}),
        finale(14, "", "Nest_10_EnvS_013", {door, write}), finale(15, "", "Nest_10_EnvS_012", {door, write})}) {
    std::string online, again;
    assert(!rp::build(rp::start_of(b.mission), saved, online, done, true));
    assert(online == replayed(b.map, b.camp, f3(b.x, b.y, b.z), f3(0, b.yaw, 0), online_list(b.modes, b.marks),
                              b.modes & rp::kRifle ? kLoaded : kItems, with_skills({"JustEvade1"}, b.modes), b.quest));
    assert(!rp::build(rp::start_of(b.mission), online, again, done, true) && again == online && done.left_out.empty());
  }
  // A finale over a save without quests, zones and achievements, as the character's own shell: its three properties
  // come before the closing None, in this order. A save with its zones twice gives nothing.
  {
    std::string with, again;
    const std::string shell = kOldActors + kOldItems + learned({"JustEvade1"}) + kOldStrings;
    assert(!rp::build(rp::start_of(14), wrap(gvas(shell)), with, done, true));
    const std::string tail = online_list(all_modes, {door, write}) + held_quest("Quest_Epic_13", 1, 1) +
                             nest("Nest_10_EnvS_013") + kNone + i32(0);
    assert(with.compare(with.size() - 4 - tail.size(), tail.size(), tail) == 0);
    assert(!rp::build(rp::start_of(14), with, again, done, true) && again == with && done.left_out.empty());
    assert(rp::build(rp::start_of(14), wrap(gvas(shell + kZones + kZones)), with, done, true) == &rp::kTwice);
  }

  // Every refusal, each with its own word.
  const std::string good = kOldActors + kOldItems + kOldStrings;
  // Modes need a skill list to write into. Without modes it is not looked at.
  const auto no_skills = [&](const std::string &skills) {
    const rp::Start start{5, "E05_Made_P", "Camp_1", {1, 2, 3}, 4, nullptr, 19, rp::kBurst};
    std::string left = "left over";
    assert(word_of(good + skills).empty());
    return rp::build(&start, wrap(gvas(good + skills)), left, done, true) == &rp::kNoSkills && left.empty();
  };
  std::string more = learned({"Blaze1"});
  // This list says one skill more than it holds.
  more[more.find(fs("ArrayProperty")) + fs("ArrayProperty").size() + 8 + fs("StructProperty").size() + 1] = 2;
  assert(no_skills("") && no_skills(kSkills) && no_skills(more) && !no_skills(learned({"Blaze1"})));
  assert(word_of(good + kSkills + kSkills) == "twice");
  assert(word_of(good).empty());
  // A save with no achievement list gets the tutorials' before its closing None.
  assert(!rp::build(&rp::kEidos7, wrap(gvas(good)), out, done) && out.size() > kTutorials.size() &&
         out.compare(out.size() - 4 - kNone.size() - 4 - kTutorials.size(), kTutorials.size(), kTutorials) == 0);
  assert(word_of(good + kFlags + kFlags) == "twice");
  assert(word("") == "header" && word("EVAS") == "header" && word(gvas(good)) == "header");
  std::string bad = source;
  bad[4] = 2;
  assert(word(bad) == "header");
  for (size_t at : {size_t(8 + 30), source.size() / 2, source.size() - 1}) {
    bad = source;
    bad[at] ^= 1;
    assert(word(bad) == "checksum");
  }
  for (size_t cut = 16; cut < source.size(); cut += 5)
    assert(word(source.substr(0, cut)) == "checksum");
  // Cut or lengthened behind a right checksum: the properties do not end where the body does.
  const std::string body = source.substr(8, source.size() - 12);
  for (size_t cut = 8; cut < body.size(); cut += 5)
    assert(word(wrap(body.substr(0, cut))) == "tags");
  assert(word(wrap(body + "x")) == "tags");
  assert(word(wrap(gvas(good, "/Script/SB.XXSaveGame"))) == "class");
  assert(word_of(good + kOldItems) == "twice" && word_of(good + kOldActors) == "twice" &&
         word_of(good + kOldStrings) == "twice");
  assert(word_of(kOldActors + kOldItems) == "map");
  assert(word_of(kOldActors + kOldItems + names_map("DataMap_FString", "StrProperty", 1, fs("MapName") + fs("E03"))) ==
         "map");
  assert(word_of(kOldActors + kOldItems + names_map("DataMap_FString", "StrProperty", 4, fs("MapName") + fs("E03"))) ==
         "map");
  assert(word_of(kOldItems + kOldStrings) == "player");
  assert(word_of(kOldItems + kOldStrings +
                 names_map("DataMap_SBActor", "StructProperty", 1,
                           fs("PlayerActor") + raw("ActorLocation", "Vector", f3(1, 2, 3)) + kNone)) == "player");
  assert(word_of(kOldItems + kOldStrings + actors("short", f3(0, 0, 0), f3(0, 0, 0), f3(0, 0, 0), "C")) == "player");
  assert(word_of(kOldActors + kOldStrings) == "items");
  assert(word_of(kOldActors + kOldStrings + names_map("DataMap_SBItem", "StructProperty", 1, fs("Item") + kNone)) ==
         "items");
  std::string lying = gvas(good);
  const size_t count = lying.find(fs("SetProperty")) + fs("SetProperty").size() + 8 + fs("NameProperty").size() + 1 + 4;
  assert(lying[count] == 4);
  lying[count] = 5; // ItemOtaineSet says one name more than it holds.
  assert(word(wrap(lying)) == "items");
  // ItemInstances nested as no game writes them: a few are read, thousands are refused and never overflow the stack.
  const auto nested = [](int deep) {
    std::string e = name_prop("ItemAlias", "EQ_Item_IED") + kNone;
    for (int i = 0; i < deep; ++i)
      e = raw("ItemInstance", "SBItemInstance", e) + kNone;
    return kOldActors + kOldStrings + items({e}, {});
  };
  for (int deep : {0, 1, 4}) {
    std::string read;
    assert(!rp::build(&rp::kEidos7, wrap(gvas(nested(deep))), read, done) && done.items.size() == 1);
  }
  assert(word_of(nested(5)) == "items" && word_of(nested(8000)) == "items");
  // A key item named elsewhere: worn, and in a pickup left in the world, whatever the case. A longer name is another
  // item.
  assert(word_of(good + name_prop("ItemAlias", "eq_item_ied")) == "named");
  assert(word_of(good + name_prop("ItemAlias", "EQ_Item_IED2")).empty());
  std::set<std::string> words;
  for (const rp::Refusal *r : {&rp::kNoStart, &rp::kHeader, &rp::kChecksum, &rp::kTags, &rp::kClass, &rp::kTwice,
                               &rp::kNoMap, &rp::kNoPlayer, &rp::kNoItems, &rp::kNoSkills, &rp::kNamed, &rp::kResult})
    assert(words.insert(r->word).second && *r->text);

  // The read-back check: the right result passes. One other byte anywhere, a missing edit or a byte more fails.
  rp::Edits edits;
  assert(!rp::plan(rp::kEidos7, body, edits, done));
  const std::string made = rp::splice(body, edits);
  assert(made == expected.substr(8, expected.size() - 12) && rp::proven(rp::kEidos7, body, edits, made));
  for (size_t at = 0; at < made.size(); ++at) {
    std::string other = made;
    other[at] ^= 1;
    assert(!rp::proven(rp::kEidos7, body, edits, other));
  }
  assert(!rp::proven(rp::kEidos7, body, edits, made + "x") &&
         !rp::proven(rp::kEidos7, body, edits, made.substr(0, made.size() - 1)));
  for (size_t i = 0; i < edits.size(); ++i) {
    rp::Edits fewer = edits;
    fewer.erase(fewer.begin() + long(i));
    assert(!rp::proven(rp::kEidos7, body, fewer, rp::splice(body, fewer)));
  }
  std::printf("replay_test: ok\n");
}
