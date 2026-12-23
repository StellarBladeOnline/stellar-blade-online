// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Online save (the shell slot): StellarBladeOnln00.sav, rewritten from the SBO server's data at each connection.
// The game never uploads it: the server is the source of truth and the next connection writes it again.
//
// The input: sbo-online.txt beside sbo-request.txt, which Lua writes from the server's GET /v1/me/online answer.
// Its format is defined here and nowhere else (parse()). One record a line, words split on spaces, '#' lines and blank
// lines skipped, '\r' dropped:
//   sbo-online 1                       the first line, always
//   map <MapName>                      DataMap_FString's MapName (SB's map, E04 for SB's Xion)
//   camp <CampAlias>                   DataMap_FString's CampAlias and PlayerActor's CampEnvSpawnAlias
//   at <x> <y> <z> <yaw>               PlayerActor's ActorLocation, ActorRotation's yaw, CampInteractActor* the same
//   item <alias> <count> [<charge>]    one inventory entry, count 1 to 999999999 (BetaCrystal is an item); charge,
//                                      0 to count, is its ItemChargeCount (the pouch's charged part), when given
//   equip <type> <alias>               PlayerActor's Equipment entry: the game's own equip type number (its key in the
//                                      saved map, 0 to 63), the item, which must be one of the items
//   quick <index> <alias>              ItemQuickSlotArray[index], an item
//   suit <index> <alias>               BodySuitSlotArray[index], an item
//   end                                the last line: a file cut short is refused
// Names are 1 to 64 characters of [A-Za-z0-9_]. A name or index given twice is refused. A section with no line keeps
// the template's (a first connection with an empty server state gets the template as it is); a template equip, quick
// or suit entry whose item is not in the new inventory is cleared. Given equips with no suit (equip type 5) keep the
// template's suit when its item is held, so EVE never stands in no suit. An item SB makes achievements from (one of
// game/shortcut_load.h's six dropped gears) is skipped with the slots naming it, so the rest is still written. A
// section whose every line is skipped stays the server's (empty), never the template's. shortcut: no line says "no
// equips at all": an account that unequips everything keeps the template's equips; add an "equip none" word when the
// server needs it.
//
// The template: one of sbo shortcut load's developer saves, cleaned (game/shortcut_load.h: no SBAchievement, none of
// the six gears). write() edits its GVAS body and wraps it as the game's writer does (shortcut::wrap: EVAS, 1, three
// zero bytes, the body, CRC-32 0x1428e15e0's zlib CRC). A new inventory entry is a copy of the template's first entry
// with its ItemInstance's ItemAlias, ItemCount, ItemChargeCount, SavedGuid and PocketGuid replaced (new GUIDs made
// from the alias). A top-level bEnableSnapShot or SnapShotZoneAlias is dropped, so the camp picks the zone of the load.
// After the check, an achievement list is added that holds only the tutorials that wait for a skill already learned
// and the hair salon's menu button as done (kTutorialsDone), so a new character with the template's skills is not
// locked in the tutorial that teaches them.
// shortcut: one instance per item with ItemCount = count; gear held twice becomes one instance of count 2. Upgrade when
// the server keeps instances.
//
// The save layout is the one tools/save_read.py dump shows on the player's own saves (read only): DataMap_FString a map
// of FStrings; DataMap_SBActor[PlayerActor] a property list with ActorLocation (Vector), ActorRotation (Rotator:
// pitch, yaw, roll), Equipment (a map of int to an item instance), ItemQuickSlotArray and BodySuitSlotArray (arrays of
// names), CampEnvSpawnAlias (a name), CampInteractActorLocation and CampInteractActorRotation; DataMap_SBItem[Item]'s
// Inventory, an array of {ItemAlias, ItemCount, ItemInstance {SavedGuid, PocketGuid, ItemAlias, ..., ItemCount, ...,
// Equiped, ...}}. No Windows types.
#pragma once

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <functional>
#include <iterator>
#include <set>
#include <string>
#include <utility>
#include <vector>

#include "game/shortcut_load.h" // Tag, tag(), body(), wrap(), check(), same_name()
#include "game/twins.h"         // fstring(), game_save(), crc32()

namespace sbo::online_shell {

using shortcut::Tag;

constexpr char kInput[] = "sbo-online.txt"; // Beside sbo-request.txt.
constexpr char kVersion[] = "sbo-online 1";
constexpr size_t kMaxInput = 256 << 10, kMaxNames = 64, kMaxItems = 4096;
constexpr int32_t kMaxCount = 999999999, kMaxType = 63, kMaxIndex = 15;
// ESBEquipType_NanoSuit, the suit's equip type: the enum entry at 0x145e2cfc0 holds 5 and the name at 0x145e46358
// (ESBEquipType's table at 0x145e2cf70, read in Ghidra on build 26123051).
constexpr int32_t kSuitType = 5;
constexpr float kMaxCoord = 1e7f;
constexpr char kShell[] = "StellarBladeOnln00.sav", kTemp[] = ".coop-tmp";

// The tutorials and the hair salon, done: story/replay/replay.h's kTutorialsDone, kOnlineOpen and
// tutorials_done(true), copied for online.saves in the same order (here one list, kTutorialsDone), so Eidos 7's start
// (replay.h's build with online) keeps the list as it is. A new character keeps the template's learned skills
// (DataMap_SBAcquisitionSkill). SB's UITutorialTable has three chains, UT_SkillUnlock_JustEvade_0, _Blink_0 and
// _Repulse_0. Each starts only while its StartConditionGroup (ConditionGroupTable CG_UT_SkillUnlock_*) finds the
// chain's CompleteAchievementAlias, one of the first three, not completed (an ActorAchievement condition with
// ESBEQ_NOT); Repulse's also needs Blink's completed. JustEvade's and Blink's chains wait for a skill to be learned
// (CompleteWidgetEventName JustEvade1, FlashBehindAttack1), so a skill the template already holds locks the chain in
// Eidos 7; Repulse's would start once Blink's is completed. Each of the three
// AchievementTable rows has EventType None and CompleteValue 1, and moves no other achievement and no trophy on
// completion. Read in the UITutorialTable, ConditionGroupTable, ConditionTable and AchievementTable of build
// 26123051's base paks (pakchunk0), 2026-12-18. Ach_Guide_AcqSkill_JustEvade1 ends the first camp's guide in
// Zone_DED10 (DED10_ZTrigger_093 turns EVE back to the camp and DED10_E_Seq_035 asks for upgrades until then;
// DED10_ZTrigger_094 still turns her back until her first rest on the camp's chair); it completes only with learning
// Perfect Dodge. Ach_LV_Quest_Sub_031_Complete_Maintain shows the equipment menu's hair button
// (WB_Equip_LookButton7's UnlockAchievement), which opens the hair salon; Ach_Equip_OpenFinishHair is its one-time
// unlock flash. None of the three moves another achievement or a trophy or gives a reward. Read in ZoneTriggerTable,
// ConditionGroupTable, AchievementTable, WB_Equip_MainTab and SB-Win64-Shipping.exe 0x141dd16c0, 2026-12-18.
constexpr const char *kTutorialsDone[] = {"Ach_UT_SkillUnlock_JustEvade_Complete", "Ach_UT_SkillUnlock_Blink_Complete",
                                          "Ach_UT_SkillUnlock_Repulse_Complete",   "Ach_Guide_AcqSkill_JustEvade1",
                                          "Ach_LV_Quest_Sub_031_Complete_Maintain", "Ach_Equip_OpenFinishHair"};
// SBAchievement with kTutorialsDone and nothing else, each entry as the game writes a completed one (a released-game
// save read with tools/save_read.py): the struct SBSaveGameData_Achievement, whose AchievementList is an array of
// SBSaveGameData_AchievementObject {AchievementAlias, ProgressValue 1, bCompleted true, bRecievedReward false}.
inline std::string tutorials_done() {
  auto tag = [](const char *name, const char *type, const std::string &extra, const std::string &value) {
    return twins::fstring(name) + twins::fstring(type) + shortcut::i32(int32_t(value.size())) + shortcut::i32(0) +
           extra + '\0' + value;
  };
  const std::string guid(16, '\0'), none = twins::fstring("None");
  std::string list;
  for (const char *alias : kTutorialsDone)
    list += tag("AchievementAlias", "NameProperty", "", twins::fstring(alias)) +
            tag("ProgressValue", "UInt32Property", "", shortcut::i32(1)) +
            tag("bCompleted", "BoolProperty", std::string(1, '\1'), "") +
            tag("bRecievedReward", "BoolProperty", std::string(1, '\0'), "") + none;
  const std::string array =
      shortcut::i32(int32_t(std::size(kTutorialsDone))) +
      tag("AchievementList", "StructProperty", twins::fstring("SBSaveGameData_AchievementObject") + guid, list);
  return tag("SBAchievement", "StructProperty", twins::fstring("SBSaveGameData_Achievement") + guid,
             tag("AchievementList", "ArrayProperty", twins::fstring("StructProperty"), array) + none);
}

// The Online save's own write whitelist: the shell and its temporary file, never a Save or Coop name.
inline bool writable(const std::string &name) { return name == kShell || name == std::string(kShell) + kTemp; }

struct Data {
  std::string map, camp;
  bool at = false;
  float x = 0, y = 0, z = 0, yaw = 0;
  std::vector<std::pair<std::string, int32_t>> items;
  std::vector<std::pair<std::string, int32_t>> charges; // (item, its charge) for the items given one.
  std::vector<std::pair<int32_t, std::string>> equips, quick, suit;
};

inline std::string lower(std::string s) {
  for (char &c : s)
    if (c >= 'A' && c <= 'Z')
      c = char(c - 'A' + 'a');
  return s;
}
inline bool name_ok(const std::string &s) {
  if (s.empty() || s.size() > kMaxNames)
    return false;
  for (char c : s)
    if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_'))
      return false;
  return true;
}
inline bool int_ok(const std::string &s, int32_t lo, int32_t hi, int32_t &out) {
  if (s.empty() || s.size() > 10 || s.find_first_not_of("0123456789") != std::string::npos)
    return false;
  const long long v = std::strtoll(s.c_str(), nullptr, 10);
  if (v < lo || v > hi)
    return false;
  out = int32_t(v);
  return true;
}
inline bool float_ok(const std::string &s, float limit, float &out) {
  if (s.empty() || s.size() > 32)
    return false;
  char *end = nullptr;
  out = std::strtof(s.c_str(), &end);
  return end == s.c_str() + s.size() && std::isfinite(out) && std::fabs(out) <= limit;
}

// sbo-online.txt's records into out: empty, or why the file is refused (out then holds what was read so far).
inline std::string parse(const std::string &text, Data &out) {
  out = Data();
  if (text.size() > kMaxInput)
    return "the file is over 256 KB";
  std::set<std::string> seen; // "item <alias>", "equip <type>", "quick <i>", "suit <i>", "map", "camp", "at".
  bool first = true, ended = false;
  int line_no = 0;
  for (size_t at = 0, end; at < text.size(); at = end + 1) {
    end = text.find('\n', at);
    if (end == std::string::npos)
      end = text.size();
    std::string line = text.substr(at, end - at);
    ++line_no;
    if (!line.empty() && line.back() == '\r')
      line.pop_back();
    std::vector<std::string> w;
    for (size_t a = 0, b; a < line.size(); a = b + 1) {
      b = line.find(' ', a);
      if (b == std::string::npos)
        b = line.size();
      if (b > a)
        w.push_back(line.substr(a, b - a));
    }
    const std::string where = "line " + std::to_string(line_no) + ": ";
    if (first) {
      if (line != kVersion)
        return where + "the first line is not \"" + kVersion + "\"";
      first = false;
      continue;
    }
    if (w.empty() || w[0][0] == '#')
      continue;
    if (ended)
      return where + "a record after end";
    const std::string &k = w[0];
    int32_t n = 0;
    auto once = [&](const std::string &key) { return seen.insert(key).second; };
    if (k == "end" && w.size() == 1) {
      ended = true;
    } else if ((k == "map" || k == "camp") && w.size() == 2 && name_ok(w[1])) {
      if (!once(k))
        return where + k + " given twice";
      (k == "map" ? out.map : out.camp) = w[1];
    } else if (k == "at" && w.size() == 5) {
      if (!once(k))
        return where + "at given twice";
      if (!float_ok(w[1], kMaxCoord, out.x) || !float_ok(w[2], kMaxCoord, out.y) ||
          !float_ok(w[3], kMaxCoord, out.z) || !float_ok(w[4], 360.0f, out.yaw))
        return where + "at needs four numbers (x y z within 1e7, yaw within 360)";
      out.at = true;
    } else if (k == "item" && (w.size() == 3 || w.size() == 4) && name_ok(w[1]) && int_ok(w[2], 1, kMaxCount, n)) {
      int32_t charge = 0;
      if (w.size() == 4 && !int_ok(w[3], 0, n, charge))
        return where + "item " + w[1] + "'s charge is not 0 to its count";
      if (!once("item " + lower(w[1])))
        return where + "item " + w[1] + " given twice";
      if (out.items.size() >= kMaxItems)
        return where + "over 4096 items";
      out.items.emplace_back(w[1], n);
      if (w.size() == 4)
        out.charges.emplace_back(w[1], charge);
    } else if ((k == "equip" || k == "quick" || k == "suit") && w.size() == 3 && name_ok(w[2]) &&
               int_ok(w[1], 0, k == "equip" ? kMaxType : kMaxIndex, n)) {
      if (!once(k + " " + std::to_string(n)))
        return where + k + " " + w[1] + " given twice";
      (k == "equip" ? out.equips : k == "quick" ? out.quick : out.suit).emplace_back(n, w[2]);
    } else {
      return where + "not a record: " + line.substr(0, 80);
    }
  }
  if (first)
    return "the file is empty";
  if (!ended)
    return "no end line: the file is cut short";
  return {};
}

// ---- GVAS editing, on top of game/shortcut_load.h's tag walker ----
inline std::string i32(int32_t v) { return shortcut::i32(v); }
inline std::string f32(float v) { return std::string(reinterpret_cast<const char *>(&v), 4); }
// A property list at b[at, end) copied, each tag offered to edit first (true: it appended the tag's new bytes to out).
using Edit = std::function<bool(const Tag &, std::string &)>;
inline bool relist(const std::string &b, size_t at, size_t end, const Edit &edit, std::string &out) {
  out.clear();
  for (Tag t;;) {
    if (!shortcut::tag(b, at, end, t))
      return false;
    if (t.name == "None" || !edit(t, out))
      out += b.substr(t.start, t.end - t.start);
    if (t.name == "None")
      return true;
  }
}
// A map of FString keys to property lists (DataMap_SBActor, DataMap_SBItem) at [v, e): each entry offered to edit
// (key, its list's [at, next), the new list) first.
using EditEntry = std::function<bool(const std::string &, size_t, size_t, std::string &)>;
inline bool remap(const std::string &b, size_t v, size_t e, const EditEntry &edit, std::string &out) {
  int32_t removed = 0, count = 0;
  if (!shortcut::get32(b, v, e, removed) || removed || !shortcut::get32(b, v + 4, e, count) || count < 0)
    return false;
  out = b.substr(v, 8);
  size_t at = v + 8;
  for (int32_t i = 0; i < count; ++i) {
    const size_t key_at = at;
    std::string key, value;
    if (!shortcut::text(b, at, e, &key))
      return false;
    const size_t next = shortcut::list_end(b, at, e);
    if (!next)
      return false;
    out += b.substr(key_at, at - key_at);
    out += edit(key, at, next, value) ? value : b.substr(at, next - at);
    at = next;
  }
  return at == e;
}
// A Guid made from a name: 16 bytes of FNV-1a, two seeds.
inline std::string guid(const std::string &name, uint32_t salt) {
  std::string g;
  for (uint64_t seed : {0xcbf29ce484222325ull, 0x84222325cbf29ce4ull}) {
    uint64_t h = seed ^ salt;
    for (char c : name)
      h = (h ^ uint8_t(c)) * 0x100000001b3ull;
    g += std::string(reinterpret_cast<const char *>(&h), 8);
  }
  return g;
}
// The first tag named name in the list at [at, end), or false.
inline bool find(const std::string &b, size_t at, size_t end, const char *name, Tag &out) {
  for (Tag t; shortcut::tag(b, at, end, t) && t.name != "None";)
    if (t.name == name) {
      out = t;
      return true;
    }
  return false;
}
// The item an inventory element or an item instance names: ItemInstance's ItemAlias, else its own ItemAlias.
inline std::string item_of(const std::string &b, size_t at, size_t end) {
  Tag t, inner;
  std::string alias;
  if (find(b, at, end, "ItemInstance", t) && t.type == "StructProperty" &&
      find(b, t.value, t.end, "ItemAlias", inner) && inner.type == "NameProperty") {
    size_t v = inner.value;
    if (shortcut::text(b, v, inner.end, &alias) && alias != "None")
      return alias;
  }
  if (find(b, at, end, "ItemAlias", inner) && inner.type == "NameProperty") {
    size_t v = inner.value;
    if (shortcut::text(b, v, inner.end, &alias) && alias != "None")
      return alias;
  }
  return {};
}
// An item instance's list [at, end) with the fields given set: alias (empty: kept), count (< 0: kept), charge (< 0:
// not given) and equiped. Both Guids are made from the alias when it changes. Empty on a parse failure.
// SB leaves a field of value 0 out of a save, so B07 1's Tumbler (Recovery_HP_Potion, uncharged) has no ItemChargeCount:
// it is put behind ItemCount then, else the count was given and the Tumbler stayed empty (seen in game on 2026-12-22).
inline std::string instance(const std::string &b, size_t at, size_t end, const std::string &alias, int32_t count,
                            int32_t charge, bool equiped) {
  std::string out;
  bool charged = false;
  size_t next = at;
  for (Tag t; shortcut::tag(b, next, end, t) && t.name != "None";)
    charged = charged || t.name == "ItemChargeCount";
  const bool ok = relist(b, at, end, [&](const Tag &t, std::string &o) {
    if (t.name == "ItemAlias" && t.type == "NameProperty" && !alias.empty()) {
      o += shortcut::retag(b, t, twins::fstring(alias));
    } else if (t.name == "ItemCount" && (t.type == "IntProperty" || t.type == "UInt32Property") && count >= 0 &&
               t.end - t.value == 4) { // The player's saves hold a UInt32Property here.
      o += shortcut::retag(b, t, i32(count));
      if (const int32_t n = charge >= 0 ? std::min(charge, count) : alias.empty() ? 0 : count; !charged && n)
        o += twins::fstring("ItemChargeCount") + twins::fstring("UInt32Property") + i32(4) + i32(0) + '\0' + i32(n);
    } else if (t.name == "ItemChargeCount" && (t.type == "IntProperty" || t.type == "UInt32Property") &&
               count >= 0 && t.end - t.value == 4) {
      // FSBItemInstance (struct params 0x146db7ad0, 0x150 bytes): ItemCount UInt32 at +0x34 is the held total,
      // ItemChargeCount UInt32 at +0x38 the part of it charged (the pouch: HP_Potion 101 held, 3 charged in her saves).
      // SB's removes (by GUID 0x141bdf9b0, by alias 0x141bdfb10) lower ItemCount and keep ItemChargeCount <= ItemCount.
      // The server's charge when it gives one (the item line's fourth word, 0 to count). Else a kept entry keeps its
      // charge, held to the new count. A new entry gets charge = count, as her saves hold for every item without a
      // pouch limit (BetaCrystal 23221/23221). A pouch item (potion, grenade) is charged by the server's word: its
      // maximum is not a field of the save.
      uint32_t kept = 0;
      std::memcpy(&kept, b.data() + t.value, 4);
      o += shortcut::retag(b, t, i32(charge >= 0 ? std::min(charge, count)
                                     : alias.empty() ? int32_t(std::min<uint32_t>(kept, uint32_t(count)))
                                                     : count));
    } else if (t.name == "Equiped" && t.type == "BoolProperty") {
      std::string bytes = b.substr(t.start, t.end - t.start);
      bytes[t.size_at + 8 - t.start] = equiped ? '\x01' : '\0'; // The bool's value byte, after the size and index.
      o += bytes;
    } else if ((t.name == "SavedGuid" || t.name == "PocketGuid") && t.inner == "Guid" && !alias.empty() &&
               t.end - t.value == 16) {
      o += shortcut::retag(b, t, guid(lower(alias), t.name == "SavedGuid" ? 1 : 2));
    } else {
      return false;
    }
    return true;
  }, out);
  return ok ? out : std::string();
}

// What write() did, for the log.
struct Done {
  size_t items = 0, added = 0, removed = 0, equips = 0, cleared = 0;
  bool place = false;
  // The server's items SB makes achievements from (left out), then the slots naming them.
  std::vector<std::string> skipped;
};

// The template's PlayerActor Equipment as (type, item), read only.
inline bool template_equips(const std::string &b, const Tag &actors, std::vector<std::pair<int32_t, std::string>> &out) {
  std::string ignored;
  return remap(b, actors.value, actors.end, [&](const std::string &key, size_t at, size_t next, std::string &) {
    Tag eq;
    if (key != "PlayerActor" || !find(b, at, next, "Equipment", eq) || eq.type != "MapProperty")
      return false;
    int32_t count = 0;
    size_t p = eq.value + 4;
    if (!shortcut::get32(b, p, eq.end, count))
      return false;
    p += 4;
    for (int32_t i = 0; i < count; ++i) {
      int32_t type = 0;
      if (!shortcut::get32(b, p, eq.end, type))
        return false;
      const size_t next_entry = shortcut::list_end(b, p + 4, eq.end);
      if (!next_entry)
        return false;
      out.emplace_back(type, item_of(b, p + 4, next_entry));
      p = next_entry;
    }
    return false;
  }, ignored);
}

// The shell: the cleaned template save (EVAS) with given written into it, into save. Empty, or why not (save then
// empty).
inline std::string write(const std::string &tmpl, const Data &given, std::string &save, Done &done) {
  save.clear();
  done = Done();
  // A dropped gear (game/shortcut_load.h's kDropped) fails the shell's check: it and the slots naming it are left
  // out, each said once in done.skipped. Its charge goes with its item line, uncounted. The rest is written.
  // A section the server sent stays the server's when the drop empties it: no fall back to the template's.
  const bool sent_items = !given.items.empty(), sent_equips = !given.equips.empty();
  Data d = given;
  auto drop = [&](auto &list, auto name_of, const std::string &what) {
    list.erase(std::remove_if(list.begin(), list.end(), [&](const auto &e) {
                 if (!shortcut::dropped(name_of(e)))
                   return false;
                 done.skipped.push_back(what + name_of(e));
                 return true;
               }),
               list.end());
  };
  drop(d.items, [](const std::pair<std::string, int32_t> &e) { return e.first; }, "item ");
  // A charge belongs to its item line, already counted: dropped with it, never said a second time.
  d.charges.erase(std::remove_if(d.charges.begin(), d.charges.end(),
                                 [](const std::pair<std::string, int32_t> &e) { return shortcut::dropped(e.first); }),
                  d.charges.end());
  for (auto *slots : {&d.equips, &d.quick, &d.suit})
    drop(*slots, [](const std::pair<int32_t, std::string> &e) { return e.second; },
         slots == &d.equips ? "equip " : slots == &d.quick ? "quick " : "suit ");
  if (!twins::game_save(tmpl))
    return "the template fails the game's own check";
  const std::string b = tmpl.substr(8, tmpl.size() - 12);
  shortcut::Body parts;
  if (!shortcut::body(b, parts) || parts.cls != shortcut::kClass || parts.end + 4 != b.size())
    return "the template does not parse as an SBSaveGame";
  const Tag *strings = nullptr, *actors = nullptr, *items = nullptr;
  for (const Tag &t : parts.tags) {
    if (t.name == "DataMap_FString" && t.type == "MapProperty" && t.value_type == "StrProperty")
      strings = &t;
    if (t.name == "DataMap_SBActor" && t.type == "MapProperty" && t.value_type == "StructProperty")
      actors = &t;
    if (t.name == "DataMap_SBItem" && t.type == "MapProperty" && t.value_type == "StructProperty")
      items = &t;
  }
  if (!strings || !actors || !items)
    return "the template lacks DataMap_FString, DataMap_SBActor or DataMap_SBItem";

  // 1. The inventory's item list: the server's, or the template's.
  std::vector<std::pair<int32_t, std::string>> template_eq;
  if (!template_equips(b, *actors, template_eq))
    return "the template's DataMap_SBActor does not parse";
  std::set<std::string> held; // Lower case.
  for (const auto &item : d.items)
    held.insert(lower(item.first));
  // 2. Equips, quick and suit slots: given ones must name a held item; the template's are cleared when not held.
  std::string why;
  auto settle = [&](const std::vector<std::pair<int32_t, std::string>> &given, const char *what,
                    std::vector<std::pair<int32_t, std::string>> &out) {
    out.clear();
    for (const auto &g : given) {
      if (sent_items && !held.count(lower(g.second))) {
        if (why.empty())
          why = std::string(what) + " " + std::to_string(g.first) + " names " + g.second +
                ", which is not one of the items";
      } else {
        out.push_back(g);
      }
    }
  };
  std::vector<std::pair<int32_t, std::string>> equips, quick, suit;
  settle(d.equips, "equip", equips);
  settle(d.quick, "quick", quick);
  settle(d.suit, "suit", suit);
  if (!why.empty())
    return why;
  if (!sent_equips) {
    for (const auto &e : template_eq) {
      if (!sent_items || held.count(lower(e.second)))
        equips.push_back(e);
      else
        ++done.cleared;
    }
  } else if (std::none_of(equips.begin(), equips.end(), [](const auto &e) { return e.first == kSuitType; })) {
    // No empty outfit (her decision 1 of 2026-12-08): a server row with no suit keeps the template's suit when held.
    // The suit only: a piece she took off is no row on the server, so a kept hair or accessory could never come off.
    for (const auto &e : template_eq)
      if (e.first == kSuitType && (!sent_items || held.count(lower(e.second))))
        equips.push_back(e);
  }
  std::set<std::string> worn; // Lower case.
  for (const auto &e : equips)
    worn.insert(lower(e.second));

  // 3. DataMap_SBItem[Item].Inventory rebuilt; each worn item's instance list kept for Equipment.
  std::vector<std::pair<std::string, std::string>> instances; // (lower alias, instance list)
  std::string item_value;
  const bool items_ok = remap(b, items->value, items->end, [&](const std::string &key, size_t at, size_t next,
                                                               std::string &out) {
    if (key != "Item")
      return false;
    return relist(b, at, next, [&](const Tag &t, std::string &o) {
      if (t.name != "Inventory" || t.type != "ArrayProperty" || t.inner != "StructProperty")
        return false;
      int32_t count = 0, size = 0;
      size_t p = t.value + 4;
      std::string word;
      if (!shortcut::get32(b, t.value, t.end, count) || count < 1 || !shortcut::text(b, p, t.end, nullptr) ||
          !shortcut::text(b, p, t.end, &word) || word != "StructProperty")
        return why = "its Inventory is empty or does not parse", false;
      const size_t size_at = p;
      if (!shortcut::get32(b, p, t.end, size))
        return false;
      p += 8;
      if (!shortcut::text(b, p, t.end, nullptr) || (p += 16) >= t.end)
        return false;
      p += 1 + (b[p] ? 16 : 0);
      std::string head = b.substr(t.value + 4, p - t.value - 4), list;
      std::vector<std::pair<size_t, size_t>> elems;
      for (int32_t i = 0; i < count; ++i) {
        const size_t next_elem = shortcut::list_end(b, p, t.end);
        if (!next_elem)
          return why = "an Inventory entry does not parse", false;
        elems.emplace_back(p, next_elem);
        p = next_elem;
      }
      int32_t left = 0;
      // One element: the template's [s, e) with its instance set (alias empty: kept).
      auto put = [&](size_t s, size_t e, const std::string &alias, int32_t n, const std::string &item) {
        std::string el;
        const bool ok = relist(b, s, e, [&](const Tag &x, std::string &eo) {
          if (x.name != "ItemInstance" || x.type != "StructProperty")
            return false;
          int32_t charge = -1;
          for (const auto &c : d.charges)
            if (lower(c.first) == lower(item))
              charge = c.second;
          const std::string v = instance(b, x.value, x.end, alias, n, charge, worn.count(lower(item)) > 0);
          if (v.empty())
            return false;
          eo += shortcut::retag(b, x, v);
          instances.emplace_back(lower(item), v);
          return true;
        }, el);
        if (ok) {
          list += el;
          ++left;
        }
        return ok;
      };
      std::set<std::string> placed;
      for (const auto &[s, e] : elems) {
        const std::string item = item_of(b, s, e);
        const std::string key = lower(item);
        if (sent_items && (!held.count(key) || placed.count(key))) {
          ++done.removed;
          continue;
        }
        int32_t n = -1;
        for (const auto &it : d.items)
          if (lower(it.first) == key)
            n = it.second;
        if (!put(s, e, "", n, item))
          return why = "an Inventory entry's ItemInstance does not parse", false;
        placed.insert(key);
      }
      for (const auto &it : d.items)
        if (!placed.count(lower(it.first))) {
          if (!put(elems[0].first, elems[0].second, it.first, it.second, it.first))
            return why = "the first Inventory entry cannot be copied", false;
          placed.insert(lower(it.first));
          ++done.added;
        }
      done.items = size_t(left);
      const int32_t n = int32_t(list.size());
      std::memcpy(&head[size_at - t.value - 4], &n, 4);
      o += shortcut::retag(b, t, i32(left) + head + list);
      return true;
    }, out);
  }, item_value);
  if (!items_ok || !why.empty())
    return why.empty() ? "its DataMap_SBItem does not parse" : why;
  auto instance_of = [&](const std::string &item) -> const std::string * {
    for (const auto &i : instances)
      if (i.first == lower(item))
        return &i.second;
    return nullptr;
  };

  // 4. DataMap_SBActor[PlayerActor]: place, Equipment, quick and suit slots.
  auto names = [&](const Tag &t, const std::vector<std::pair<int32_t, std::string>> &given, bool sent, std::string &o) {
    int32_t count = 0;
    if (!shortcut::get32(b, t.value, t.end, count) || count < 0 || count > 64)
      return false;
    std::vector<std::string> slots;
    for (size_t p = t.value + 4; int32_t(slots.size()) < count;) {
      std::string s;
      if (!shortcut::text(b, p, t.end, &s))
        return false;
      slots.push_back(s);
    }
    for (std::string &s : slots)
      if (sent || (s != "None" && sent_items && !held.count(lower(s)))) {
        done.cleared += !sent;
        s = "None";
      }
    for (const auto &g : given) {
      if (g.first >= count)
        return why = t.name + " has " + std::to_string(count) + " slots, not " + std::to_string(g.first + 1), false;
      slots[size_t(g.first)] = g.second;
    }
    std::string v = i32(count);
    for (const std::string &s : slots)
      v += twins::fstring(s);
    o += shortcut::retag(b, t, v);
    return true;
  };
  auto vector3 = [&](const Tag &t, std::string &o, float a, float c, float e) {
    if (t.end - t.value != 12)
      return false;
    o += shortcut::retag(b, t, f32(a) + f32(c) + f32(e));
    return true;
  };
  bool player = false;
  std::string actor_value;
  const bool actors_ok = remap(b, actors->value, actors->end, [&](const std::string &key, size_t at, size_t next,
                                                                  std::string &out) {
    if (key != "PlayerActor")
      return false;
    player = true;
    return relist(b, at, next, [&](const Tag &t, std::string &o) {
      if (d.at && (t.name == "ActorLocation" || t.name == "CampInteractActorLocation") && t.inner == "Vector")
        return vector3(t, o, d.x, d.y, d.z);
      if (d.at && (t.name == "ActorRotation" || t.name == "CampInteractActorRotation") && t.inner == "Rotator")
        return vector3(t, o, 0, d.yaw, 0); // Pitch, yaw, roll: SB's saves hold 0 pitch and roll there.
      if (!d.camp.empty() && t.name == "CampEnvSpawnAlias" && t.type == "NameProperty") {
        o += shortcut::retag(b, t, twins::fstring(d.camp));
        return true;
      }
      if (t.name == "ItemQuickSlotArray" && t.inner == "NameProperty")
        return names(t, quick, !given.quick.empty(), o);
      if (t.name == "BodySuitSlotArray" && t.inner == "NameProperty")
        return names(t, suit, !given.suit.empty(), o);
      if (t.name == "Equipment" && t.type == "MapProperty") {
        std::string v = i32(0) + i32(int32_t(equips.size()));
        for (const auto &e : equips) {
          const std::string *inst = instance_of(e.second);
          if (!inst) // Template mode (no items given) keeps every item, so a worn one is always there.
            return why = "equip " + e.second + " has no inventory instance", false;
          v += i32(e.first) + *inst;
        }
        done.equips = equips.size();
        o += shortcut::retag(b, t, v);
        return true;
      }
      return false;
    }, out);
  }, actor_value);
  if (!actors_ok || !player || !why.empty())
    return !why.empty() ? why : player ? "its DataMap_SBActor does not parse" : "it has no PlayerActor";

  // 5. DataMap_FString: MapName and CampAlias.
  std::string strings_value = b.substr(strings->value, 8);
  {
    int32_t removed = 0, count = 0;
    size_t p = strings->value + 8;
    if (!shortcut::get32(b, strings->value, strings->end, removed) || removed ||
        !shortcut::get32(b, strings->value + 4, strings->end, count) || count < 0)
      return "its DataMap_FString does not parse";
    for (int32_t i = 0; i < count; ++i) {
      const size_t from = p;
      std::string k;
      if (!shortcut::text(b, p, strings->end, &k))
        return "its DataMap_FString does not parse";
      const size_t value_at = p;
      if (!shortcut::text(b, p, strings->end, nullptr))
        return "its DataMap_FString does not parse";
      strings_value += b.substr(from, value_at - from);
      if (k == "MapName" && !d.map.empty())
        strings_value += twins::fstring(d.map);
      else if (k == "CampAlias" && !d.camp.empty())
        strings_value += twins::fstring(d.camp);
      else
        strings_value += b.substr(value_at, p - value_at);
    }
    if (p != strings->end)
      return "its DataMap_FString does not parse";
  }
  done.place = d.at || !d.map.empty() || !d.camp.empty();

  // 6. The body again, the three maps replaced, the snapshot's two tags dropped, then the game's wrap and the
  // cleaned-save check. The load 0x141cd8230 takes the zone from the camp's env row (PlayerActor's CampEnvSpawnAlias,
  // parsed to client +0xcc) unless the loaded save's bEnableSnapShot (USBSaveGame +0x8c, SetBitFunc 0x142676c10) is 1:
  // then SnapShotZoneAlias (+0x90) wins (0x141cd8639). The class constructor 0x14263c350 sets both to 0, so with the
  // tags gone the camp alone names the zone.
  std::string gvas = b.substr(0, parts.first);
  for (const Tag &t : parts.tags)
    gvas += t.name == "bEnableSnapShot" || t.name == "SnapShotZoneAlias" ? std::string()
            : &t == strings ? shortcut::retag(b, t, strings_value)
            : &t == actors ? shortcut::retag(b, t, actor_value)
            : &t == items  ? shortcut::retag(b, t, item_value)
                           : b.substr(t.start, t.end - t.start);
  gvas += b.substr(parts.end);
  std::string built = shortcut::wrap(gvas);
  shortcut::Items left;
  if (const std::string bad = shortcut::check(built, left); !bad.empty())
    return "the shell fails its check: " + bad;

  // 7. The tutorials and the hair salon as done (kTutorialsDone), an achievement list before the closing None. It comes
  // after the check, which refuses any SBAchievement: the six fix-up passes of game/shortcut_load.h read none of these
  // entries.
  shortcut::Body checked;
  if (!shortcut::body(gvas, checked))
    return "the shell fails its check: its GVAS body does not parse";
  gvas.insert(checked.tags.back().start, tutorials_done());
  save = shortcut::wrap(gvas);
  return {};
}

// The log's line for a written shell.
inline std::string written_line(const Done &done, const Data &d, size_t bytes) {
  return "online shell written: " + std::to_string(done.items) + " items (" + std::to_string(done.added) +
         " added, " + std::to_string(done.removed) + " removed), " + std::to_string(done.equips) + " equips, " +
         std::to_string(done.cleared) + " template slots cleared, place " +
         (done.place ? (d.map.empty() ? std::string("template map") : d.map) + " " +
                           (d.camp.empty() ? std::string("template camp") : d.camp)
                     : std::string("the template's")) +
         ", " + std::to_string(bytes) + " bytes" +
         (done.skipped.empty() ? std::string()
                               : ", " + std::to_string(done.skipped.size()) +
                                     " skipped (SB makes achievements from it): " + [&] {
                                       std::string s;
                                       for (const std::string &x : done.skipped)
                                         s += (s.empty() ? "" : ", ") + x;
                                       return s;
                                     }());
}

// The shell written through its own whitelist: beside as .coop-tmp, renamed over, read back byte for byte. Fs is
// game/twins.h's file functions (write, rename, remove, read). Empty, or why not.
template <class Fs> std::string put(Fs &fs, const std::string &bytes) {
  const std::string temp = std::string(kShell) + kTemp;
  if (!writable(kShell) || !writable(temp))
    return "the shell's name is not on its whitelist";
  if (!fs.write(temp, bytes) || !fs.rename(temp, kShell)) {
    fs.remove(temp);
    return "the shell could not be written";
  }
  std::string back;
  if (!fs.read(kShell, back, twins::kMaxSave) || back != bytes)
    return "the shell did not read back the same";
  return {};
}

// FUN_141cf3750's pick, as SB computes it (read in Ghidra, build 26123051): the client's slot list (+0xa08 entries of
// 0xa8 bytes, +0xa10 count), the entry whose larger of +0x50 and +0x58 (two times) is the greatest, the first on a tie;
// its slot (+0x48); -1 for an empty list. entry(i, a, b, slot) reads entry i's two times and slot. The detour
// (online/saves/pick_game.inc) answers with this when no Online load is pending.
// online/entry/newest.h has its own copy of this pick (entry::newest): change both together.
template <class Entry> int32_t newest(int32_t count, Entry &&entry) {
  if (count == 0)
    return -1;
  int32_t best = 0;
  int64_t best_time = 0, a = 0, c = 0;
  int32_t slot = 0;
  entry(0, a, c, slot);
  best_time = c <= a ? a : c;
  for (int32_t i = 1; i < count; ++i) {
    entry(i, a, c, slot);
    const int64_t t = c <= a ? a : c;
    if (best_time < t) {
      best = i;
      best_time = t;
    }
  }
  entry(best, a, c, slot);
  return slot;
}

} // namespace sbo::online_shell
