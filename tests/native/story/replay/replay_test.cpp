// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The replay save (story/replay/replay.h) on built saves: the story blocks and the snapshot pair left out, the
// achievement list made the skill menu's tutorials' alone, the two key items out of Inventory and ItemOtaineSet, map,
// camp and place set, every size and count fixed and the rest byte for byte. The expected save is written here from its
// parts, not with the header's code. Then each refusal with its word, and the read-back check on results with one wrong
// byte. No save of a player is in here.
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
  const rp::Refusal *why = rp::build(save, out, done);
  assert(save == before && out.empty() == (why != nullptr));
  return why ? why->word : "";
}
std::string word_of(const std::string &props) { return word(wrap(gvas(props))); }
// The achievement list a replay save holds: the skill menu's three tutorials and the first camp's guide done, as a
// released-game save holds a completed entry. Eidos 7's start on the Online save adds the hair salon's two (kOnline).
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
} // namespace

int main() {
  // The whole of it, against a save written from its parts.
  const std::string &source = kSource;
  const std::string landing = f3(44642.76171875f, -88091.546875f, 15031.5390625f), turn = f3(0, 78.22325897216797f, 0);
  const std::string expected = wrap(gvas(kStart + actors(landing, turn, landing, turn, "DED10_EnvS_158") +
                                         items({kGear, kPotion}, {"HP_Potion", "BS_56"}) + kSkills + kTutorials +
                                         strings("F02", "DED10_EnvS_158") + kSnapshot));
  std::string out;
  rp::Done done;
  const std::string before = source;
  assert(!rp::build(source, out, done) && source == before);
  assert(out == expected);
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
  assert(!rp::build(out, twice, done) && twice == out && done.left_out.empty() && done.items.empty());

  assert(rp::tutorials_done() == kTutorials && rp::tutorials_done(true) == kOnline);
  // Eidos 7's start on the Online save: the same save with the hair salon's entries in the list, and only there.
  {
    std::string online, again;
    assert(!rp::build(source, online, done, true) && online.size() == out.size() + kOnline.size() - kTutorials.size());
    assert(online.find(kOnline) != std::string::npos && out.find(kOnline) == std::string::npos);
    assert(!rp::build(online, again, done, true) && again == online && done.left_out.empty());
    // A coop replay of it drops the salon's entries again.
    assert(!rp::build(online, again, done) && again == out);
  }

  // Every refusal, each with its own word.
  const std::string good = kOldActors + kOldItems + kOldStrings;
  assert(word_of(good).empty());
  // A save with no achievement list gets the tutorials' before its closing None.
  assert(!rp::build(wrap(gvas(good)), out, done) && out.size() > kTutorials.size() &&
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
    assert(!rp::build(wrap(gvas(nested(deep))), read, done) && done.items.size() == 1);
  }
  assert(word_of(nested(5)) == "items" && word_of(nested(8000)) == "items");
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
