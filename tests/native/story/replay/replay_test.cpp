// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The replay save (story/replay/replay.h) on built saves: the story blocks and the snapshot pair left out, the
// achievement list made the skill menu's tutorials' alone, the two key items out of Inventory and ItemOtaineSet, map,
// camp and place set, every size and count fixed and the rest byte for byte. The expected save is written here from its
// parts, not with the header's code. Eidos 7's two saves also keep the size and the checksum they had before their
// start came from starts.h. Another row gives its own map, camp and place. A mission without a row gives nothing. Then
// each refusal with its word, and the read-back check on results with one wrong byte. No save of a player is in here.
#include "story/replay/replay.h"

#include <cassert>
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
std::string replayed(const std::string &map, const std::string &camp, const std::string &place, const std::string &turn,
                     const std::string &list) {
  return wrap(gvas(kStart + actors(place, turn, place, turn, camp) + items({kGear, kPotion}, {"HP_Potion", "BS_56"}) +
                   kSkills + list + strings(map, camp) + kSnapshot));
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
  assert(rp::starts_line() == "mission_starts=111000000110000"); // The rows as Lua reads them.
  std::string none = "left over";
  assert(rp::build(nullptr, source, none, done, true) == &rp::kNoStart && none.empty());
  // Another row's map, camp and place, also over a save that holds Eidos 7's.
  constexpr rp::Start kOther{12, "E03_Made_P", "WLA_10_EnvS_001", {-1.5f, 20.25f, -300.0f}, -71.75f, "Zone_WLA_10", 25};
  for (const std::string &from : {source, expected}) {
    std::string other;
    assert(!rp::build(&kOther, from, other, done, true));
    assert(other == replayed("E03_Made_P", "WLA_10_EnvS_001", f3(-1.5f, 20.25f, -300), f3(0, -71.75f, 0), kOnline));
  }

  // Each mission's start on the Online save: its row's map, camp, place and yaw, the salon's entries and no quest.
  struct Begins {
    int mission;
    const char *map, *camp;
    float x, y, z, yaw;
  };
  for (const Begins &b : {Begins{2, "F02", "DED20_EnvS_166", 32409, -18635, 20721, 84.37499f},
                          Begins{3, "F02", "DED20_EnvS_166", 32409, -18635, 20721, 84.37499f},
                          Begins{10, "B07", "SE_01_EnvS_049", 13640.344f, -25483.516f, 4870.058f, 177.1877f},
                          Begins{11, "B07", "SE_07_EnvS_076", 259685.5f, -216768.44f, 2150.571f, -137.81241f}}) {
    std::string online, again;
    assert(!rp::build(rp::start_of(b.mission), source, online, done, true));
    assert(online == replayed(b.map, b.camp, f3(b.x, b.y, b.z), f3(0, b.yaw, 0), kOnline));
    assert(!rp::build(rp::start_of(b.mission), online, again, done, true) && again == online && done.left_out.empty());
  }

  // Every refusal, each with its own word.
  const std::string good = kOldActors + kOldItems + kOldStrings;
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
                               &rp::kNoMap, &rp::kNoPlayer, &rp::kNoItems, &rp::kNamed, &rp::kResult})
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
