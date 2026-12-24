// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Online save's shell (online/saves/shell.h): sbo-online.txt's parser and its refusals; the writer on a built
// SBSaveGame (the server's items with BetaCrystal added and an item removed, equips, quick and suit slots, the place,
// the template kept for empty sections, refusals of a slot naming an item not held, the skill menu's tutorials added as
// done); its whitelist and put; the pick of FUN_141cf3750 rebuilt. Then, when this machine has a backup of a save of
// the player's own (read only; skipped elsewhere), the same writer on its cleaned bytes.
#include "online/saves/shell.h"

#include <cassert>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <iterator>
#include <map>

namespace sh = sbo::online_shell;
namespace sc = sbo::shortcut;

namespace {
std::string i32(int32_t v) { return std::string(reinterpret_cast<const char *>(&v), 4); }
std::string f32(float v) { return std::string(reinterpret_cast<const char *>(&v), 4); }
std::string fs(const std::string &s) { return i32(int32_t(s.size() + 1)) + s + std::string(1, '\0'); }
const std::string kNone = fs("None");
std::string tag(const std::string &name, const std::string &type, const std::string &extra, const std::string &value) {
  return fs(name) + fs(type) + i32(int32_t(value.size())) + i32(0) + extra + std::string(1, '\0') + value;
}
std::string name_prop(const std::string &name, const std::string &v) { return tag(name, "NameProperty", "", fs(v)); }
std::string int_prop(const std::string &name, int32_t v) { return tag(name, "IntProperty", "", i32(v)); }
std::string bool_prop(const std::string &name, bool v) {
  return fs(name) + fs("BoolProperty") + i32(0) + i32(0) + std::string(1, v ? '\1' : '\0') + std::string(1, '\0');
}
std::string struct_prop(const std::string &name, const std::string &sname, const std::string &raw) {
  return tag(name, "StructProperty", fs(sname) + std::string(16, '\0'), raw);
}
// The tutorials and the hair salon as done, written from their parts as a released-game save holds a completed entry.
std::string done_entry(const std::string &alias) {
  return name_prop("AchievementAlias", alias) + tag("ProgressValue", "UInt32Property", "", i32(1)) +
         bool_prop("bCompleted", true) + bool_prop("bRecievedReward", false) + kNone;
}
const std::string kTutorials = struct_prop(
    "SBAchievement", "SBSaveGameData_Achievement",
    tag("AchievementList", "ArrayProperty", fs("StructProperty"),
        i32(6) + struct_prop("AchievementList", "SBSaveGameData_AchievementObject",
                             done_entry("Ach_UT_SkillUnlock_JustEvade_Complete") +
                                 done_entry("Ach_UT_SkillUnlock_Blink_Complete") +
                                 done_entry("Ach_UT_SkillUnlock_Repulse_Complete") +
                                 done_entry("Ach_Guide_AcqSkill_JustEvade1") +
                                 done_entry("Ach_LV_Quest_Sub_031_Complete_Maintain") +
                                 done_entry("Ach_Equip_OpenFinishHair"))) +
        kNone);
// A save with kTutorials before its closing None, as the shell adds it.
std::string with_tutorials(const std::string &save) {
  std::string b = save.substr(8, save.size() - 12);
  b.insert(b.size() - 4 - kNone.size(), kTutorials);
  return sc::wrap(b);
}
// The shell without its achievement list, which is kTutorials right before the closing None and the only one.
std::string without_tutorials(const std::string &save) {
  const std::string b = save.substr(8, save.size() - 12);
  sc::Body parts;
  assert(sc::body(b, parts) && parts.tags.size() >= 2);
  const sc::Tag &flags = parts.tags[parts.tags.size() - 2];
  assert(flags.name == "SBAchievement" && b.compare(flags.start, flags.end - flags.start, kTutorials) == 0);
  for (size_t i = 0; i + 2 < parts.tags.size(); ++i)
    assert(parts.tags[i].name != "SBAchievement");
  return sc::wrap(b.substr(0, flags.start) + b.substr(flags.end));
}
bool uncharged = false; // The Tumbler as SB saves an empty one: no ItemChargeCount, for its value is 0.
std::string inst(const std::string &alias, int32_t count, char guid, bool worn = false) {
  return struct_prop("SavedGuid", "Guid", std::string(16, guid)) +
         struct_prop("PocketGuid", "Guid", std::string(16, char(guid + 1))) + name_prop("ItemAlias", alias) +
         int_prop("StatLevel", 1) + (alias == "Recovery_HP_Potion" ? tag("ItemCount", "UInt32Property", "", i32(count)) // As the player's saves.
                                         : int_prop("ItemCount", count)) +
         (uncharged && alias == "Recovery_HP_Potion"
              ? std::string()
              : tag("ItemChargeCount", "UInt32Property", "", i32(alias == "Recovery_HP_Potion" ? 3 : count))) + // Pouch: 3.
         bool_prop("Equiped", worn) + kNone;
}
std::string element(const std::string &alias, int32_t count, char guid, bool worn = false) {
  return name_prop("ItemAlias", "None") + int_prop("ItemCount", 0) +
         struct_prop("ItemInstance", "SBItemInstance", inst(alias, count, guid, worn)) + kNone;
}
std::string inventory(const std::vector<std::string> &elements) {
  std::string all;
  for (const std::string &e : elements)
    all += e;
  const std::string inner = fs("Inventory") + fs("StructProperty") + i32(int32_t(all.size())) + i32(0) +
                            fs("SBInventoryItem") + std::string(16, '\0') + std::string(1, '\0');
  return tag("Inventory", "ArrayProperty", fs("StructProperty"), i32(int32_t(elements.size())) + inner + all);
}
std::string names(const std::string &name, const std::vector<std::string> &v) {
  std::string all = i32(int32_t(v.size()));
  for (const std::string &n : v)
    all += fs(n);
  return tag(name, "ArrayProperty", fs("NameProperty"), all);
}
std::string vec(const std::string &name, const std::string &type, float a, float b, float c) {
  return struct_prop(name, type, f32(a) + f32(b) + f32(c));
}
std::string gvas(const std::string &props) {
  return "GVAS" + i32(2) + i32(522) + std::string("\x04\0\x1a\0\x02\0", 6) + i32(0) + fs("++UE4+Release-4.26") +
         i32(3) + i32(1) + std::string(16, '\x11') + i32(7) + fs("/Script/SB.SBSaveGame") + props + kNone + i32(0);
}
// A template as the cleaned shortcut saves hold it: B07, a potion (worn in quick slot 0), a suit worn as equip 5, a
// hair worn as equip 8.
std::string template_save() {
  const std::string strings = tag("DataMap_FString", "MapProperty", fs("StrProperty") + fs("StrProperty"),
                                  i32(0) + i32(3) + fs("MapName") + fs("B07") + fs("CampAlias") +
                                      fs("SE_01_EnvS_064") + fs("TurntableSoundAlias") + fs("Turtable_Music_9"));
  const std::string equipment =
      tag("Equipment", "MapProperty", fs("IntProperty") + fs("StructProperty"),
          i32(0) + i32(2) + i32(5) + inst("BS_Green_Suit", 1, 'c', true) + i32(8) + inst("Hair_000", 1, 'e', true));
  const std::string player = name_prop("ActorDataAlias", "Player") + vec("ActorLocation", "Vector", 1, 2, 3) +
                             vec("ActorRotation", "Rotator", 0, 10, 0) + equipment +
                             names("ItemQuickSlotArray", {"Recovery_HP_Potion", "None", "None"}) +
                             names("BodySuitSlotArray", {"BS_Green_Suit", "None"}) +
                             name_prop("CampEnvSpawnAlias", "SE_01_EnvS_064") +
                             vec("CampInteractActorLocation", "Vector", 1, 2, 15) +
                             vec("CampInteractActorRotation", "Rotator", 0, 10, 0) + kNone;
  const std::string actors = tag("DataMap_SBActor", "MapProperty", fs("NameProperty") + fs("StructProperty"),
                                 i32(0) + i32(2) + fs("PlayerActor") + player + fs("Drone") +
                                     name_prop("ActorDataAlias", "Drone") + kNone);
  const std::string items =
      tag("DataMap_SBItem", "MapProperty", fs("NameProperty") + fs("StructProperty"),
          i32(0) + i32(1) + fs("Item") +
              inventory({element("Recovery_HP_Potion", 3, 'a'), element("BS_Green_Suit", 1, 'c', true),
                         element("Hair_000", 1, 'e', true)}) +
              int_prop("QuickSlotIndex", 0) + kNone);
  return sc::wrap(gvas(int_prop("Level", 7) + strings + actors + items));
}
std::string slurp(const std::string &path) {
  std::ifstream f(path, std::ios::binary);
  return f ? std::string(std::istreambuf_iterator<char>(f), {}) : std::string();
}

// What a written shell holds, read back through the writer's own walker.
struct Read {
  std::map<std::string, int32_t> counts; // Item -> ItemInstance.ItemCount.
  std::map<std::string, int32_t> charges; // Item -> ItemInstance.ItemChargeCount.
  std::map<std::string, bool> worn;      // Item -> ItemInstance.Equiped.
  std::map<std::string, std::string> saved; // Item -> SavedGuid.
  std::map<int32_t, std::string> equips;    // Type -> item; its SavedGuid in equip_guids.
  std::map<int32_t, std::string> equip_guids;
  std::vector<std::string> quick, suit;
  std::string map, camp, spawn;
  float loc[3] = {}, rot[3] = {}, camp_loc[3] = {};
};
std::string value_text(const std::string &b, const sc::Tag &t) {
  size_t v = t.value;
  std::string s;
  assert(sc::text(b, v, t.end, &s));
  return s;
}
void floats(const std::string &b, const sc::Tag &t, float *out) {
  assert(t.end - t.value == 12);
  std::memcpy(out, b.data() + t.value, 12);
}
std::vector<std::string> name_list(const std::string &b, const sc::Tag &t) {
  int32_t n = 0;
  assert(sc::get32(b, t.value, t.end, n));
  std::vector<std::string> out;
  for (size_t p = t.value + 4; int32_t(out.size()) < n;) {
    std::string s;
    assert(sc::text(b, p, t.end, &s));
    out.push_back(s);
  }
  return out;
}
void instance_fields(const std::string &b, size_t at, size_t end, std::string &alias, int32_t &count, bool &worn,
                     std::string &saved, int32_t *charge = nullptr) {
  for (sc::Tag t; sc::tag(b, at, end, t) && t.name != "None";) {
    if (t.name == "ItemAlias")
      alias = value_text(b, t);
    if (t.name == "ItemCount")
      std::memcpy(&count, b.data() + t.value, 4);
    if (t.name == "ItemChargeCount" && charge)
      std::memcpy(charge, b.data() + t.value, 4);
    if (t.name == "Equiped")
      worn = b[t.size_at + 8] != 0;
    if (t.name == "SavedGuid")
      saved = b.substr(t.value, 16);
  }
}
Read read_back(const std::string &save) {
  std::vector<std::string> ignored;
  sc::Items items;
  assert(sc::check(without_tutorials(save), items).empty());
  const std::string b = save.substr(8, save.size() - 12);
  sc::Body parts;
  assert(sc::body(b, parts));
  Read r;
  for (const sc::Tag &t : parts.tags) {
    if (t.name == "DataMap_FString") {
      size_t p = t.value + 8;
      std::string k, v;
      while (p < t.end) {
        assert(sc::text(b, p, t.end, &k) && sc::text(b, p, t.end, &v));
        if (k == "MapName")
          r.map = v;
        if (k == "CampAlias")
          r.camp = v;
      }
    }
    if (t.name == "DataMap_SBActor") {
      std::string out;
      assert(sh::remap(b, t.value, t.end, [&](const std::string &key, size_t at, size_t next, std::string &) {
        if (key != "PlayerActor")
          return false;
        for (sc::Tag x; sc::tag(b, at, next, x) && x.name != "None";) {
          if (x.name == "ActorLocation")
            floats(b, x, r.loc);
          if (x.name == "ActorRotation")
            floats(b, x, r.rot);
          if (x.name == "CampInteractActorLocation")
            floats(b, x, r.camp_loc);
          if (x.name == "CampEnvSpawnAlias")
            r.spawn = value_text(b, x);
          if (x.name == "ItemQuickSlotArray")
            r.quick = name_list(b, x);
          if (x.name == "BodySuitSlotArray")
            r.suit = name_list(b, x);
          if (x.name == "Equipment") {
            int32_t n = 0;
            assert(sc::get32(b, x.value + 4, x.end, n));
            size_t p = x.value + 8;
            for (int32_t i = 0; i < n; ++i) {
              int32_t type = 0;
              assert(sc::get32(b, p, x.end, type));
              const size_t e = sc::list_end(b, p + 4, x.end);
              assert(e);
              std::string alias, saved;
              int32_t count = 0;
              bool worn = false;
              instance_fields(b, p + 4, e, alias, count, worn, saved);
              assert(worn);
              r.equips[type] = alias;
              r.equip_guids[type] = saved;
              p = e;
            }
          }
        }
        return false;
      }, out));
    }
    if (t.name == "DataMap_SBItem") {
      std::string out;
      assert(sh::remap(b, t.value, t.end, [&](const std::string &, size_t at, size_t next, std::string &) {
        sc::Tag inv;
        assert(sh::find(b, at, next, "Inventory", inv));
        int32_t n = 0, size = 0;
        assert(sc::get32(b, inv.value, inv.end, n));
        size_t p = inv.value + 4;
        assert(sc::text(b, p, inv.end, nullptr) && sc::text(b, p, inv.end, nullptr));
        assert(sc::get32(b, p, inv.end, size));
        p += 8;
        assert(sc::text(b, p, inv.end, nullptr));
        p += 17;
        assert(p + size_t(size) == inv.end); // The inner tag's size follows the elements.
        for (int32_t i = 0; i < n; ++i) {
          const size_t e = sc::list_end(b, p, inv.end);
          sc::Tag ii;
          assert(e && sh::find(b, p, e, "ItemInstance", ii));
          std::string alias, saved;
          int32_t count = 0, charge = -1;
          bool worn = false;
          instance_fields(b, ii.value, ii.end, alias, count, worn, saved, &charge);
          assert(!r.counts.count(alias));
          r.counts[alias] = count;
          r.charges[alias] = charge;
          r.worn[alias] = worn;
          r.saved[alias] = saved;
          p = e;
        }
        return false;
      }, out));
    }
  }
  return r;
}
} // namespace

int main() {
  // 1. The parser.
  sh::Data d;
  const std::string sample = "sbo-online 1\r\n# from GET /v1/me/online\nmap E04\ncamp Xion_10_EnvS_060\n"
                             "at -4898.648 7474.126 689.19 150.967\n\nitem BetaCrystal 1000\nitem Hair_000 1\n"
                             "item BS_Green_Suit 1\nitem BS_Attacker 1\nequip 5 BS_Attacker\nequip 8 Hair_000\n"
                             "quick 1 BetaCrystal\nsuit 0 BS_Attacker\nsuit 1 BS_Green_Suit\nend\n";
  assert(sh::parse(sample, d).empty());
  assert(d.map == "E04" && d.camp == "Xion_10_EnvS_060" && d.at && d.x == -4898.648f && d.yaw == 150.967f);
  assert(d.items.size() == 4 && d.items[0].first == "BetaCrystal" && d.items[0].second == 1000);
  assert(d.equips.size() == 2 && d.equips[0].first == 5 && d.quick.size() == 1 && d.suit.size() == 2);
  auto refused = [](const std::string &text, const char *words) {
    sh::Data x;
    const std::string why = sh::parse(text, x);
    if (why.find(words) == std::string::npos) {
      std::fprintf(stderr, "parse of [%s]: [%s], wanted [%s]\n", text.c_str(), why.c_str(), words);
      assert(false);
    }
  };
  refused("", "empty");
  refused("sbo-online 2\nend\n", "first line");
  refused("sbo-online 1\nitem A 1\n", "no end line");
  refused("sbo-online 1\nend\nitem A 1\n", "after end");
  refused("sbo-online 1\nitem A 1\nitem a 2\nend\n", "given twice");
  refused("sbo-online 1\nitem A 0\nend\n", "not a record");
  refused("sbo-online 1\nitem A 1000000000\nend\n", "not a record");
  refused("sbo-online 1\nitem A -1\nend\n", "not a record");
  refused("sbo-online 1\nitem A.b 1\nend\n", "not a record");
  refused("sbo-online 1\nitem " + std::string(65, 'a') + " 1\nend\n", "not a record");
  refused("sbo-online 1\nequip 64 A\nend\n", "not a record");
  refused("sbo-online 1\nquick 16 A\nend\n", "not a record");
  refused("sbo-online 1\nsuit 0 A\nsuit 0 B\nend\n", "given twice");
  refused("sbo-online 1\nmap A\nmap B\nend\n", "given twice");
  refused("sbo-online 1\nat 1 2 nan 0\nend\n", "four numbers");
  refused("sbo-online 1\nat 1 2 3e8 0\nend\n", "four numbers");
  refused("sbo-online 1\nat 1 2 3 400\nend\n", "four numbers");
  refused("sbo-online 1\nat 1 2 3\nend\n", "not a record");
  refused("sbo-online 1\nfly away\nend\n", "not a record");
  refused("sbo-online 1\nitem A 3 4\nend\n", "charge is not 0 to its count");
  refused("sbo-online 1\nitem A 3 -1\nend\n", "charge is not 0 to its count");
  refused("sbo-online 1\nitem A 3 1 1\nend\n", "not a record");
  refused(std::string(sh::kMaxInput + 1, '#'), "256 KB");
  assert(sh::parse("sbo-online 1\nend", d).empty() && d.items.empty() && !d.at);

  // 2. The writer on the template.
  const std::string tmpl = template_save();
  std::string save;
  sh::Done done;
  assert(sh::parse(sample, d).empty());
  std::string why = sh::write(tmpl, d, save, done);
  if (!why.empty())
    std::fprintf(stderr, "%s\n", why.c_str());
  assert(why.empty() && sbo::twins::game_save(save));
  Read r = read_back(save);
  // The potion is gone (not the server's), BetaCrystal and BS_Attacker added, the rest kept with the server's count.
  assert(r.counts.size() == 4 && !r.counts.count("Recovery_HP_Potion") && r.counts["BetaCrystal"] == 1000 &&
         r.counts["Hair_000"] == 1 && r.counts["BS_Attacker"] == 1);
  // ItemChargeCount: a new entry charged to its count (copied from a suit charged 1), a kept one keeps its own.
  assert(r.charges["BetaCrystal"] == 1000 && r.charges["BS_Attacker"] == 1 && r.charges["Hair_000"] == 1);
  assert(done.items == 4 && done.added == 2 && done.removed == 1 && done.equips == 2);
  assert(r.worn["BS_Attacker"] && r.worn["Hair_000"] && !r.worn["BS_Green_Suit"] && !r.worn["BetaCrystal"]);
  assert(r.equips.size() == 2 && r.equips[5] == "BS_Attacker" && r.equips[8] == "Hair_000");
  assert(r.equip_guids[5] == r.saved["BS_Attacker"] && r.equip_guids[8] == r.saved["Hair_000"]);
  assert(r.saved["Hair_000"] == std::string(16, 'e')); // A kept instance keeps its GUID.
  assert(r.saved["BetaCrystal"] != r.saved["BS_Attacker"] && r.saved["BetaCrystal"] != std::string(16, 'a'));
  assert((r.quick == std::vector<std::string>{"None", "BetaCrystal", "None"}));
  assert((r.suit == std::vector<std::string>{"BS_Attacker", "BS_Green_Suit"}));
  assert(r.map == "E04" && r.camp == "Xion_10_EnvS_060" && r.spawn == "Xion_10_EnvS_060");
  assert(r.loc[0] == -4898.648f && r.loc[2] == 689.19f && r.rot[1] == 150.967f && r.camp_loc[1] == 7474.126f);
  // The same input writes the same bytes.
  std::string again;
  assert(sh::write(tmpl, d, again, done).empty() && again == save);
  // Everything else kept: the drone's entry, the other string, the level.
  assert(save.find(fs("Turtable_Music_9")) != std::string::npos && save.find(fs("Drone")) != std::string::npos);

  // The snapshot's two tags dropped: with bEnableSnapShot 1 SB's load would take SnapShotZoneAlias as the zone, not
  // the camp's env row. Everything else as written from the template without them.
  {
    const std::string bare = save; // The sample written from the plain template, above.
    std::string b = tmpl.substr(8, tmpl.size() - 12);
    const std::string level = int_prop("Level", 7);
    const size_t at = b.find(level);
    assert(at != std::string::npos);
    b.insert(at, bool_prop("bEnableSnapShot", true) + name_prop("SnapShotZoneAlias", "Zone_Xion_10"));
    const std::string snap = sc::wrap(b);
    std::string out;
    assert(sh::write(snap, d, out, done).empty() && out == bare);
    assert(out.find(fs("bEnableSnapShot")) == std::string::npos && out.find(fs("Zone_Xion_10")) == std::string::npos);
  }
  // An empty server state: the template as it is, byte for byte, with the tutorials' achievement list added.
  assert(sh::parse("sbo-online 1\nend\n", d).empty());
  assert(sh::write(tmpl, d, save, done).empty() && save == with_tutorials(tmpl) && done.items == 3 && done.equips == 2);
  assert(sh::tutorials_done() == kTutorials);
  // Items only: the template's slots naming items not held are cleared; its equips on held items stay.
  // A kept item gets the server's count (a UInt32Property ItemCount here).
  assert(sh::parse("sbo-online 1\nitem Hair_000 1\nitem Recovery_HP_Potion 9\nend\n", d).empty());
  assert(sh::write(tmpl, d, save, done).empty());
  r = read_back(save);
  assert(r.charges["Recovery_HP_Potion"] == 3); // Its pouch charge kept, under the new count.
  assert(r.counts.size() == 2 && r.counts["Recovery_HP_Potion"] == 9 && r.equips.size() == 1 &&
         r.equips[8] == "Hair_000" && r.worn["Hair_000"]);
  assert((r.quick == std::vector<std::string>{"Recovery_HP_Potion", "None", "None"}) && r.suit[0] == "None" &&
         done.cleared == 2);
  assert(r.map == "B07" && r.loc[0] == 1); // No place given: the template's.
  // A new character: the server names no equip, its items are the open SB cosmetics (online/entry/shell.lua's item
  // lines for the answer's "open"). B07 1's one worn outfit piece is equip 5 BS_Green_Suit, an open cosmetic (ItemTable
  // Id 2000020, ApplyEquipType NanoSuit): it stays worn with its suit slot. The hair, not open here, is cleared.
  assert(sh::parse("sbo-online 1\nitem BS_Green_Suit 1\nitem BS_07 1\nend\n", d).empty());
  assert(sh::write(tmpl, d, save, done).empty());
  r = read_back(save);
  assert(r.equips.size() == 1 && r.equips[5] == "BS_Green_Suit" && r.worn["BS_Green_Suit"] && !r.counts.count("Hair_000"));
  assert(r.suit[0] == "BS_Green_Suit" && r.quick[0] == "None" && done.cleared == 2);
  // A server row that names a hair and no suit (a suit PUT lost before she quit, or a row saved before the open
  // cosmetics): the template's suit, held, stays worn beside the server's hair (her decision 1: no empty outfit).
  assert(sh::parse("sbo-online 1\nitem BS_Green_Suit 1\nitem Hair_000 1\nitem Hair_001 1\nequip 8 Hair_001\nend\n", d)
             .empty());
  assert(sh::write(tmpl, d, save, done).empty());
  r = read_back(save);
  assert(r.equips.size() == 2 && r.equips[5] == "BS_Green_Suit" && r.equips[8] == "Hair_001");
  assert(r.worn["BS_Green_Suit"] && r.worn["Hair_001"] && !r.worn["Hair_000"] && done.equips == 2);
  assert(r.equip_guids[5] == r.saved["BS_Green_Suit"]);
  // Only the suit comes back: a server row naming equip 10 keeps the template's suit, never its hair (a piece she took
  // off is no row on the server). A suit she does not hold stays cleared.
  assert(sh::parse("sbo-online 1\nitem BS_Green_Suit 1\nitem Hair_000 1\nitem Ear_01 1\nequip 10 Ear_01\nend\n", d)
             .empty());
  assert(sh::write(tmpl, d, save, done).empty());
  r = read_back(save);
  assert(r.equips.size() == 2 && r.equips[5] == "BS_Green_Suit" && r.equips[10] == "Ear_01" && !r.worn["Hair_000"]);
  assert(sh::parse("sbo-online 1\nitem Hair_001 1\nequip 8 Hair_001\nend\n", d).empty());
  assert(sh::write(tmpl, d, save, done).empty());
  r = read_back(save);
  assert(r.equips.size() == 1 && r.equips[8] == "Hair_001");
  // A count under the kept charge: the charge held to it, as SB's removes hold ItemChargeCount <= ItemCount.
  assert(sh::parse("sbo-online 1\nitem Recovery_HP_Potion 2\nend\n", d).empty());
  assert(sh::write(tmpl, d, save, done).empty());
  r = read_back(save);
  assert(r.counts["Recovery_HP_Potion"] == 2 && r.charges["Recovery_HP_Potion"] == 2);
  // A slot naming an item not held, a slot past the array, a gear SB makes achievements from: refused.
  assert(sh::parse("sbo-online 1\nitem A 1\nequip 5 B\nend\n", d).empty());
  assert(sh::write(tmpl, d, save, done).find("not one of the items") != std::string::npos && save.empty());
  assert(sh::parse("sbo-online 1\nitem A 1\nquick 3 A\nend\n", d).empty());
  assert(sh::write(tmpl, d, save, done).find("has 3 slots") != std::string::npos && save.empty());
  // A gear SB makes achievements from: it and the slot naming it skipped with a word in the log, the rest written.
  assert(sh::parse("sbo-online 1\nitem gear_highhpdamageadditiverate_common 1\nitem Hair_000 1\n"
                   "equip 9 Gear_HighHpDamageAdditiveRate_Common\nequip 8 Hair_000\nend\n",
                   d)
             .empty());
  why = sh::write(tmpl, d, save, done);
  assert(why.empty() && sbo::twins::game_save(save));
  r = read_back(save);
  assert(r.counts.size() == 1 && r.counts["Hair_000"] == 1 && r.equips.size() == 1 && r.equips[8] == "Hair_000");
  assert((done.skipped == std::vector<std::string>{"item gear_highhpdamageadditiverate_common",
                                                    "equip Gear_HighHpDamageAdditiveRate_Common"}));
  assert(sh::written_line(done, d, save.size()).find("2 skipped (SB makes achievements from it): item gear_") !=
         std::string::npos);
  // A dropped gear given a charge: one skipped entry for its item line, none for its charge.
  assert(sh::parse("sbo-online 1\nitem Gear_HighHpDamageAdditiveRate_Common 3 2\nitem Hair_000 1\nend\n", d).empty());
  why = sh::write(tmpl, d, save, done);
  assert(why.empty() && sbo::twins::game_save(save));
  assert((done.skipped == std::vector<std::string>{"item Gear_HighHpDamageAdditiveRate_Common"}));
  // Only dropped gears sent: the server's sections still stand, so an empty inventory with no equips, quick or
  // suit slots, never the template's.
  assert(sh::parse("sbo-online 1\nitem Gear_HighHpDamageAdditiveRate_Common 1\n"
                   "equip 9 Gear_HighHpDamageAdditiveRate_Common\nquick 0 Gear_HighHpDamageAdditiveRate_Common\n"
                   "suit 0 Gear_HighHpDamageAdditiveRate_Common\nend\n",
                   d)
             .empty());
  why = sh::write(tmpl, d, save, done);
  assert(why.empty() && sbo::twins::game_save(save));
  r = read_back(save);
  assert(r.counts.empty() && r.equips.empty() && done.items == 0 && done.equips == 0);
  assert((r.quick == std::vector<std::string>{"None", "None", "None"}) && r.suit[0] == "None");
  assert(done.skipped.size() == 4);
  // Only dropped equip, quick and suit lines beside the template's items: no slots and no equip of the template's but
  // its held suit (no empty outfit).
  assert(sh::parse("sbo-online 1\nitem Hair_000 1\nitem Recovery_HP_Potion 1\nitem BS_Green_Suit 1\n"
                   "equip 9 Gear_HighHpDamageAdditiveRate_Common\nquick 0 Gear_HighHpDamageAdditiveRate_Common\n"
                   "suit 0 Gear_HighHpDamageAdditiveRate_Common\nend\n",
                   d)
             .empty());
  assert(sh::write(tmpl, d, save, done).empty());
  r = read_back(save);
  assert(r.counts.size() == 3 && r.equips.size() == 1 && r.equips[5] == "BS_Green_Suit" && done.equips == 1);
  assert((r.quick == std::vector<std::string>{"None", "None", "None"}) && r.suit[0] == "None");
  // The server's charge: a new pouch item and a kept one charged as it says, never above the count.
  assert(sh::parse("sbo-online 1\nitem Recovery_HP_Potion 9 5\nitem Grenade_A 4 2\nitem Hair_000 1\nend\n", d)
             .empty());
  assert(d.charges.size() == 2 && d.charges[1].first == "Grenade_A" && d.charges[1].second == 2);
  assert(sh::write(tmpl, d, save, done).empty());
  r = read_back(save);
  assert(r.counts["Recovery_HP_Potion"] == 9 && r.charges["Recovery_HP_Potion"] == 5);
  assert(r.counts["Grenade_A"] == 4 && r.charges["Grenade_A"] == 2 && r.charges["Hair_000"] == 1);
  // B07 1's empty Tumbler has no charge field: it gets the server's charge, and so does an item copied from it. Without
  // a charge given the kept one stays empty and a copied one gets its count.
  uncharged = true;
  const std::string empty = template_save();
  uncharged = false;
  assert(sh::parse("sbo-online 1\nitem Recovery_HP_Potion 6 6\nitem Grenade_A 4 2\nitem BS_01 1\nend\n", d).empty());
  assert(sh::write(empty, d, save, done).empty());
  r = read_back(save);
  assert(r.counts["Recovery_HP_Potion"] == 6 && r.charges["Recovery_HP_Potion"] == 6);
  assert(r.counts["Grenade_A"] == 4 && r.charges["Grenade_A"] == 2 && r.charges["BS_01"] == 1);
  assert(sh::parse("sbo-online 1\nitem Recovery_HP_Potion 6\nitem BS_01 1\nend\n", d).empty());
  assert(sh::write(empty, d, save, done).empty());
  r = read_back(save);
  assert(r.counts["Recovery_HP_Potion"] == 6 && r.charges["Recovery_HP_Potion"] == -1 && r.charges["BS_01"] == 1);
  // A template that is not a save.
  assert(!sh::write("EVAS", d, save, done).empty());
  std::string bad = tmpl;
  bad[20] ^= 1;
  assert(sh::write(bad, d, save, done).find("game's own check") != std::string::npos);

  // 3. The whitelist and the put.
  assert(sh::writable("StellarBladeOnln00.sav") && sh::writable("StellarBladeOnln00.sav.coop-tmp"));
  for (const char *other : {"StellarBladeSave00.sav", "StellarBladeCoop00.sav", "StellarBladeOnln01.sav",
                            "StellarCoopSaves.txt", "stellarbladeonln00.sav"})
    assert(!sh::writable(other));
  assert(!sbo::twins::writable("StellarBladeOnln00.sav")); // Never on the coop copies' list.
  struct Fs {
    std::map<std::string, std::string> files;
    bool fail_rename = false, corrupt = false;
    bool write(const std::string &n, const std::string &b) { return files[n] = b, true; }
    bool rename(const std::string &a, const std::string &n) {
      if (fail_rename)
        return false;
      files[n] = corrupt ? "x" : files[a];
      files.erase(a);
      return true;
    }
    void remove(const std::string &n) { files.erase(n); }
    bool read(const std::string &n, std::string &out, size_t) {
      if (!files.count(n))
        return false;
      out = files[n];
      return true;
    }
  } disk;
  assert(sh::put(disk, "bytes").empty() && disk.files.size() == 1 && disk.files["StellarBladeOnln00.sav"] == "bytes");
  disk.fail_rename = true;
  assert(sh::put(disk, "new").find("could not be written") != std::string::npos);
  assert(disk.files.size() == 1 && disk.files["StellarBladeOnln00.sav"] == "bytes"); // The temp file removed.
  disk.fail_rename = false;
  disk.corrupt = true;
  assert(sh::put(disk, "new").find("read back") != std::string::npos);

  // 4. FUN_141cf3750's pick: the entry with the greatest larger time, the first on a tie, its slot; -1 when empty.
  struct E {
    int64_t a, b;
    int32_t slot;
  };
  auto pick = [](std::vector<E> v) {
    return sh::newest(int32_t(v.size()), [&](int32_t i, int64_t &a, int64_t &b, int32_t &slot) {
      a = v[size_t(i)].a;
      b = v[size_t(i)].b;
      slot = v[size_t(i)].slot;
    });
  };
  assert(pick({}) == -1);
  assert(pick({{5, 1, 3}}) == 3);
  assert(pick({{5, 1, 0}, {1, 9, 4}, {7, 2, 2}}) == 4);
  assert(pick({{5, 1, 0}, {1, 5, 4}}) == 0); // A tie keeps the first.
  assert(pick({{1, 2, 1}, {3, 0, 2}, {0, 3, 0}}) == 2);

  // 5. Offline: a backup of one of the player's own saves (read only), cleaned as a template, then written.
  const char *home = std::getenv("HOME");
  const std::string own = slurp(std::string(home ? home : "") +
                                "/StellarBlade-save-backups/20261112T190559Z/SaveGames/76561198052721313/"
                                "StellarBladeCoop01.sav");
  if (own.empty()) {
    std::printf("shell_test: no backup save here, the offline part skipped\n");
  } else {
    std::string clean;
    sc::Cleaned cleaned;
    assert(sc::build(own.substr(8, own.size() - 12), clean, cleaned).empty());
    assert(sh::parse(sample, d).empty());
    why = sh::write(clean, d, save, done);
    if (!why.empty())
      std::fprintf(stderr, "%s\n", why.c_str());
    assert(why.empty());
    if (const char *out = std::getenv("SHELL_TEST_OUT")) { // For tools/save_read.py dump by hand.
      std::ofstream f(out, std::ios::binary);
      f << save;
    }
    r = read_back(save);
    assert(r.counts.size() == 4 && r.counts["BetaCrystal"] == 1000 && r.charges["BetaCrystal"] == 1000 &&
           r.equips[5] == "BS_Attacker");
    assert(r.map == "E04" && r.camp == "Xion_10_EnvS_060" && r.suit[0] == "BS_Attacker");
    std::printf("shell_test: a real save's template: %s\n", sh::written_line(done, d, save.size()).c_str());
  }
  std::printf("shell_test ok\n");
  return 0;
}
