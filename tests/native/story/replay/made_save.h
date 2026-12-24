// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// A save of the game written from its parts, for replay_test.cpp and ask_test.cpp. No save of a player is in here.
#pragma once

#include <cstdint>
#include <string>
#include <vector>

#include "game/twins.h" // crc32()

namespace {
std::string i32(int32_t v) { return std::string(reinterpret_cast<const char *>(&v), 4); }
std::string f3(float a, float b, float c) {
  const float v[3] = {a, b, c};
  return std::string(reinterpret_cast<const char *>(v), 12);
}
std::string fs(const std::string &s) { return i32(int32_t(s.size() + 1)) + s + std::string(1, '\0'); }
const std::string kNone = fs("None"), kGuid(16, '\0'), kNo(1, '\0');
// A tag: name, type, the value's size, index 0, the type's extra, no GUID, the value.
std::string tag(const std::string &name, const std::string &type, const std::string &extra, const std::string &value) {
  return fs(name) + fs(type) + i32(int32_t(value.size())) + i32(0) + extra + kNo + value;
}
std::string name_prop(const std::string &name, const std::string &v) { return tag(name, "NameProperty", "", fs(v)); }
std::string raw(const std::string &name, const std::string &sname, const std::string &value) {
  return tag(name, "StructProperty", fs(sname) + kGuid, value);
}
std::string names_map(const std::string &name, const std::string &value_type, int count, const std::string &entries) {
  return tag(name, "MapProperty", fs("NameProperty") + fs(value_type), i32(0) + i32(count) + entries);
}
std::string element(const std::string &alias, const std::string &instance) {
  return name_prop("ItemAlias", alias) + tag("ItemCount", "IntProperty", "", i32(1)) +
         raw("ItemInstance", "SBItemInstance", name_prop("ItemAlias", instance) + kNone) + kNone;
}
std::string inventory(const std::vector<std::string> &elements) {
  std::string all;
  for (const std::string &e : elements)
    all += e;
  return tag("Inventory", "ArrayProperty", fs("StructProperty"),
             i32(int32_t(elements.size())) + raw("Inventory", "SBInventoryItem", all));
}
std::string obtained(const std::vector<std::string> &names) {
  std::string all = i32(0) + i32(int32_t(names.size()));
  for (const std::string &n : names)
    all += fs(n);
  return tag("ItemOtaineSet", "SetProperty", fs("NameProperty"), all);
}
std::string gvas(const std::string &props, const std::string &cls = "/Script/SB.SBSaveGame") {
  return "GVAS" + i32(2) + i32(522) + std::string("\x04\0\x1a\0\x02\0", 6) + i32(0) + fs("++UE4+Release-4.26") +
         i32(3) + i32(1) + std::string(16, '\x11') + i32(7) + fs(cls) + props + kNone + i32(0);
}
std::string wrap(const std::string &body) {
  const uint32_t crc = sbo::twins::crc32(body.data(), body.size());
  return std::string("EVAS\x01\0\0\0", 8) + body + i32(int32_t(crc));
}

// A save's properties in the order the game writes them.
std::string actors(const std::string &at, const std::string &turn, const std::string &camp_at,
                   const std::string &camp_turn, const std::string &camp) {
  const std::string worn =
      names_map("Equipment", "StructProperty", 1, fs("0") + name_prop("ItemAlias", "BS_56") + kNone);
  return names_map(
      "DataMap_SBActor", "StructProperty", 2,
      fs("OtherActor") + raw("ActorLocation", "Vector", f3(1, 2, 3)) + name_prop("CampEnvSpawnAlias", "Other_Camp") +
          kNone + fs("PlayerActor") + raw("ActorLocation", "Vector", at) + raw("ActorRotation", "Rotator", turn) +
          tag("SPLevel", "IntProperty", "", i32(60)) + worn + name_prop("CampEnvSpawnAlias", camp) +
          raw("CampInteractActorLocation", "Vector", camp_at) + raw("CampInteractActorRotation", "Rotator", camp_turn) +
          name_prop("LastFullCampEnvSpawnAlias", "WLA_40_EnvS_024") + kNone);
}
std::string strings(const std::string &map, const std::string &camp) {
  return names_map("DataMap_FString", "StrProperty", 3,
                   fs("MapName") + fs(map) + fs("CampAlias") + fs(camp) + fs("TurntableSoundAlias") + fs("Music_1"));
}
std::string items(const std::vector<std::string> &elements, const std::vector<std::string> &held) {
  return names_map("DataMap_SBItem", "StructProperty", 1,
                   fs("Item") + inventory(elements) + obtained(held) +
                       tag("HealItemSlotIndex", "IntProperty", "", i32(2)) + kNone);
}
const std::string kGear = element("None", "Gear_HighHpDamageAdditiveRate_Common"),
                  kPotion = element("None", "HP_Potion");
const std::string kStart = tag("NewGameCreateTime", "Int64Property", "", i32(5) + i32(0));
const std::string kOldActors = actors(f3(9, 8, 7), f3(0, -10, 0), f3(6, 5, 4), f3(0, 20, 0), "WLA_40_EnvS_024");
const std::string kSkills = names_map("DataMap_SBAcquisitionSkill", "NameProperty", 1, fs("Skill_01") + fs("On"));
const std::string kOldItems =
    items({kGear, element("None", "EQ_Item_IED"), kPotion, element("eq_ded_item_craneaccesskey", "None")},
          {"HP_Potion", "EQ_DED_Item_CraneAccessKey", "EQ_Item_IED", "BS_56"});
// The New Game+ snapshot of an earlier playthrough names a key item.
const std::string kSnapshot = raw("NewGamePlusBaseData", "SBSaveGameData_NewGamePlusBaseInfo",
                                  name_prop("ItemAlias", "EQ_DED_Item_CraneAccessKey") + kNone);
std::string quests(const std::string &held) {
  return names_map("DataMap_SBQuest", "StructProperty", 1, fs("Quest") + name_prop("Q", held) + kNone);
}
const std::string kQuests = quests("Quest_Epic_02");
const std::string kZones =
    names_map("DataMap_SBEnv", "StructProperty", 1, fs("Env") + name_prop("ItemAlias", "EQ_Item_IED") + kNone);
const std::string kFlags = raw("SBAchievement", "SBSaveGameData_Achievement",
                               name_prop("AchievementAlias", "DED_Opener_KillCharacter") + kNone);
const std::string kSteps =
    raw("GamePlayProgressRecordData", "SBSaveGameData_PlayRecordData", name_prop("R", "Step") + kNone);
const std::string kSnapOn =
    tag("bEnableSnapShot", "BoolProperty", std::string(1, '\1'), "") + name_prop("SnapShotZoneAlias", "Zone_WLA_40");
const std::string kOldStrings = strings("E03", "WLA_40_EnvS_024");
// All of it: a save in the middle of the story.
std::string story(const std::string &held_items, const std::string &skills) {
  return wrap(gvas(kStart + kSnapOn + kOldActors + kQuests + kZones + held_items + skills + kFlags + kOldStrings +
                   kSteps + kSnapshot));
}
const std::string kSource = story(kOldItems, kSkills);
} // namespace
