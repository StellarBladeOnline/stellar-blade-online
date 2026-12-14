// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The replay save (story/replay/replay.h) on built saves: the story blocks and the snapshot pair left out, the two key
// items out of Inventory and ItemOtaineSet, map, camp and place set, every size and count fixed and the rest byte for
// byte. The expected save is written here from its parts, not with the header's code. Then each refusal with its word,
// and the read-back check on results with one wrong byte. No save of a player is in here.
#include "story/replay/replay.h"

#include <cassert>
#include <cstdio>
#include <set>

namespace rp = sbo::replay;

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
const std::string kQuests =
    names_map("DataMap_SBQuest", "StructProperty", 1, fs("Quest") + name_prop("Q", "Quest_Epic_02") + kNone);
const std::string kZones =
    names_map("DataMap_SBEnv", "StructProperty", 1, fs("Env") + name_prop("ItemAlias", "EQ_Item_IED") + kNone);
const std::string kFlags = raw("SBAchievement", "SBSaveGameData_Achievement",
                               name_prop("AchievementAlias", "DED_Opener_KillCharacter") + kNone);
const std::string kSteps =
    raw("GamePlayProgressRecordData", "SBSaveGameData_PlayRecordData", name_prop("R", "Step") + kNone);
const std::string kSnapOn =
    tag("bEnableSnapShot", "BoolProperty", std::string(1, '\1'), "") + name_prop("SnapShotZoneAlias", "Zone_WLA_40");
const std::string kOldStrings = strings("E03", "WLA_40_EnvS_024");

std::string word(const std::string &save) {
  std::string out = "left over";
  rp::Done done;
  const std::string before = save;
  const rp::Refusal *why = rp::build(save, out, done);
  assert(save == before && out.empty() == (why != nullptr));
  return why ? why->word : "";
}
std::string word_of(const std::string &props) { return word(wrap(gvas(props))); }
} // namespace

int main() {
  // The whole of it, against a save written from its parts.
  const std::string source = wrap(gvas(kStart + kSnapOn + kOldActors + kQuests + kZones + kOldItems + kSkills + kFlags +
                                       kOldStrings + kSteps + kSnapshot));
  const std::string landing = f3(44642.76171875f, -88091.546875f, 15031.5390625f), turn = f3(0, 78.22325897216797f, 0);
  const std::string expected = wrap(gvas(kStart + actors(landing, turn, landing, turn, "DED10_EnvS_158") +
                                         items({kGear, kPotion}, {"HP_Potion", "BS_56"}) + kSkills +
                                         strings("F02", "DED10_EnvS_158") + kSnapshot));
  std::string out;
  rp::Done done;
  const std::string before = source;
  assert(!rp::build(source, out, done) && source == before);
  assert(out == expected);
  assert(done.left_out.size() == 6 && done.left_out[2].first == "DataMap_SBQuest" &&
         done.left_out[2].second == kQuests.size());
  assert((done.items == std::vector<std::string>{"EQ_Item_IED", "eq_ded_item_craneaccesskey",
                                                 "EQ_DED_Item_CraneAccessKey", "EQ_Item_IED"}));
  const std::string line = rp::built_line(done, out.size());
  assert(line.find("left out bEnableSnapShot (") != std::string::npos &&
         line.find(" 4 key item entries") != std::string::npos);
  // A replay save goes through again unchanged.
  std::string twice;
  assert(!rp::build(out, twice, done) && twice == out && done.left_out.empty() && done.items.empty());

  // Every refusal, each with its own word.
  const std::string good = kOldActors + kOldItems + kOldStrings;
  assert(word_of(good).empty());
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
  // A key item named elsewhere: worn, and in a pickup left in the world, whatever the case. A longer name is another
  // item.
  assert(word_of(good + name_prop("ItemAlias", "eq_item_ied")) == "named");
  assert(word_of(good + name_prop("ItemAlias", "EQ_Item_IED2")).empty());
  std::set<std::string> words;
  for (const rp::Refusal *r : {&rp::kHeader, &rp::kChecksum, &rp::kTags, &rp::kClass, &rp::kTwice, &rp::kNoMap,
                               &rp::kNoPlayer, &rp::kNoItems, &rp::kNamed, &rp::kResult})
    assert(words.insert(r->word).second && *r->text);

  // The read-back check: the right result passes. One other byte anywhere, a missing edit or a byte more fails.
  rp::Edits edits;
  assert(!rp::plan(body, edits, done));
  const std::string made = rp::splice(body, edits);
  assert(made == expected.substr(8, expected.size() - 12) && rp::proven(body, edits, made));
  for (size_t at = 0; at < made.size(); ++at) {
    std::string other = made;
    other[at] ^= 1;
    assert(!rp::proven(body, edits, other));
  }
  assert(!rp::proven(body, edits, made + "x") && !rp::proven(body, edits, made.substr(0, made.size() - 1)));
  for (size_t i = 0; i < edits.size(); ++i) {
    rp::Edits fewer = edits;
    fewer.erase(fewer.begin() + long(i));
    assert(!rp::proven(body, fewer, rp::splice(body, fewer)));
  }
  std::printf("replay_test: ok\n");
}
