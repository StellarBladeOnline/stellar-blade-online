// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The story missions' states (story/escalation/missions.h) against fake memory laid out like the pinned build: an empty
// map, each state of a quest, the kill achievements, quests that are no mission, the three finales on a coop save and on
// the Online save, free slots skipped through the allocation bits (inline, then on the heap past 128 slots), nothing
// read on the player's own saves, on SB's logic thread or before the world or the manager exist, and damaged memory
// ending in unread.
#include "story/escalation/missions.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <map>
#include <string>
#include <utility>
#include <vector>

using namespace sbo::quest;
using sbo::escalation::Kind;
using sbo::escalation::kMission;
using sbo::escalation::missions;
using sbo::escalation::missions_line;
using sbo::escalation::wanted;

namespace {
constexpr uint64_t kBase = 0x7ff600000000, kManager = 0x10000, kWorld = 0x18000, kUnit = 0x20000, kHeapBits = 0x22000,
                   kElements = 0x100000, kQuests = 0x200000;
uint64_t at_image(uint64_t address) { return kBase + (address - kImageBase); }

struct Game {
  std::map<uint64_t, std::vector<uint8_t>> regions;
  uint32_t me = 7;
  int units = 0;

  void map(uint64_t at, size_t n) { regions[at].assign(n, 0); }
  uint8_t *at(uint64_t a, size_t n) {
    auto r = regions.upper_bound(a);
    if (r == regions.begin())
      return nullptr;
    --r;
    return a + n <= r->first + r->second.size() ? r->second.data() + (a - r->first) : nullptr;
  }
  template <class T> void put(uint64_t a, T v) { std::memcpy(at(a, sizeof v), &v, sizeof v); }
  bool read(uint64_t a, void *out, size_t n) {
    const uint8_t *p = at(a, n);
    if (p)
      std::memcpy(out, p, n);
    return p;
  }
  uint32_t thread() { return me; }
  uint64_t unit(uint64_t manager) {
    ++units;
    assert(manager == kManager);
    return kUnit;
  }
  std::string line(int ending = 0, Kind kind = Kind::coop, int kills = 0) {
    return missions_line(missions(*this, kBase, kind, ending, kills));
  }
};
uint64_t quest_at(size_t slot) { return kQuests + 0x100 * slot; }

// The globals and a unit whose map holds one quest for each {ID, state}, in slot order.
Game game(const std::vector<std::pair<int32_t, int32_t>> &held) {
  Game g;
  g.map(at_image(kLogicThread), 4);
  g.map(at_image(kWorldGlobal), 8);
  g.put(at_image(kWorldGlobal), kWorld);
  g.map(at_image(kManagerGlobal), 8);
  g.put(at_image(kManagerGlobal), kManager);
  g.map(kUnit, kUnitRead);
  g.put<uint32_t>(kUnit + kOwner, 0x51);
  g.put<int32_t>(kUnit + kMapNum, int32_t(held.size()));
  g.put<int32_t>(kUnit + kMapNumBits, int32_t(held.size()));
  if (held.empty()) // A map that never held a quest has no elements.
    return g;
  g.map(kElements, kElement * held.size());
  g.put(kUnit + kMapData, kElements);
  std::vector<uint32_t> bits((held.size() + 31) / 32);
  for (size_t s = 0; s < held.size(); ++s) {
    g.put(kElements + kElement * s, held[s].first);
    g.put(kElements + kElement * s + 8, quest_at(s));
    bits[s / 32] |= 1u << (s % 32);
    g.map(quest_at(s), kQuestRead);
    g.put(quest_at(s), at_image(kQuestVtable));
    g.put(quest_at(s) + kQuestState, held[s].second);
  }
  const bool heap = held.size() > size_t(kInlineBits);
  if (heap) {
    g.map(kHeapBits, 4 * bits.size());
    g.put(kUnit + kMapBitsHeap, kHeapBits);
  }
  std::memcpy(g.at(heap ? kHeapBits : kUnit + kMapBits, 4 * bits.size()), bits.data(), 4 * bits.size());
  return g;
}
} // namespace

int main() {
  constexpr Kind coop = Kind::coop, online = Kind::online;
  static_assert(sbo::escalation::kMissions == 15);
  static_assert(wanted(14, coop) && wanted(30, coop) && wanted(14, online) && wanted(30, online));
  static_assert(!wanted(0, coop) && !wanted(16, coop) && !wanted(24, coop) && !wanted(0, online) && !wanted(24, online));
  static_assert(!wanted(26, coop) && !wanted(27, coop) && !wanted(28, coop) && !wanted(29, coop));
  static_assert(wanted(26, online) && wanted(27, online) && wanted(28, online) && wanted(29, online));
  const std::string none = "missions=000000000000000", unread = "missions=-";
  assert(game({}).line() == none);
  // Held and not done, then done: complete and reward taken. The ID says the place, not the slot.
  for (int32_t state : {-1, 0, 1, 2, 5})
    assert(game({{17, state}}).line() == "missions=000100000000000");
  for (int32_t state : {3, 4})
    assert(game({{17, state}}).line() == "missions=000200000000000");
  assert(game({{25, 4}, {21, 1}, {19, 3}}).line() == "missions=000011210002000");
  // Missions 1 and 2 end at a kill: Quest_Epic_01 done is not Abaddon dead, the achievement is.
  for (int32_t state : {1, 4})
    assert(game({{14, state}}).line() == "missions=100000000000000");
  assert(game({{14, 4}}).line(0, coop, 0b001) == "missions=200000000000000");
  // Quest_Epic_02 holds missions 1 (a replay save starts there) to 3; each ends on its own.
  assert(game({{15, 1}}).line() == "missions=111000000000000");
  assert(game({{14, 4}, {15, 1}}).line(0, coop, 0b011) == "missions=221000000000000");
  assert(game({{15, 4}}).line(0, coop, 0b010) == "missions=122000000000000");
  // Quest_Epic_10 holds missions 10 (the second Belial fight) and 11; Quest_Epic_Hidden is mission 9.
  assert(game({{30, 4}, {23, 1}}).line(0, coop, 0b100) == "missions=000000002210000");
  assert(game({{23, 4}}).line() == "missions=000000000120000");
  // Quest_Epic_06 holds missions 5 (the Stalker), 6 (the Juggernaut) and 7 (Tachy, the quest's own end).
  assert(game({{19, 1}}).line(0, coop, 0b01000) == "missions=000021100000000");
  assert(game({{19, 1}}).line(0, coop, 0b11000) == "missions=000022100000000");
  assert(game({{19, 4}}).line() == "missions=000011200000000");
  // A kill without its quest held counts for nothing: the set of the last save may outlive a load.
  assert(game({}).line(0, coop, 0b11111) == none);
  // On a coop save the three finales are the ending's, unread when it or the kills are.
  assert(game({}).line(1) == "missions=000000000000222" && game({}).line(-1) == unread);
  assert(game({{14, 1}}).line(0, coop, -1) == unread);
  // Quests that are no mission change nothing: the talks Quest_Epic_03, 05, 07 and 09 (16, 18, 20, 22), Burning Xion
  // (24), Quest_Sub_019 (164) and, on a coop save, Quest_Epic_13 (26) and the finales' own quests (27 to 29).
  assert(game({{7, 3}, {13, 3}, {16, 3}, {18, 4}, {20, 4}, {22, 3}}).line() == none);
  assert(game({{24, 4}, {26, 4}, {27, 4}, {28, 4}, {29, 4}, {164, 3}}).line() == none);
  // On the Online save each finale is held with Quest_Epic_13 and done by its own quest only.
  assert(game({}).line(0, online) == none);
  for (int32_t state : {1, 3, 4}) // Quest_Epic_13's own end is no finale's.
    assert(game({{26, state}}).line(0, online) == "missions=000000000000111");
  assert(game({{26, 3}, {27, 1}}).line(0, online) == "missions=000000000000111");
  for (int32_t state : {3, 4}) {
    assert(game({{26, 4}, {27, state}}).line(0, online) == "missions=000000000000211");
    assert(game({{26, 4}, {28, state}}).line(0, online) == "missions=000000000000121");
    assert(game({{26, 4}, {29, state}}).line(0, online) == "missions=000000000000112");
  }
  assert(game({{28, 1}}).line(0, online) == "missions=000000000000010");
  // The story's end says nothing there, read or not. The kills still count.
  for (int ending : {-1, 0, 1}) {
    assert(game({}).line(ending, online) == none);
    assert(game({{26, 4}, {28, 3}}).line(ending, online) == "missions=000000000000121");
  }
  assert(game({{26, 1}}).line(0, online, -1) == unread);
  // Missions 1 to 12 read the same on both.
  for (Kind kind : {coop, online})
    assert(game({{14, 4}, {15, 1}, {17, 3}, {19, 1}, {23, 1}, {25, 4}, {30, 4}}).line(0, kind, 0b01111) ==
           "missions=221221102212000");
  // A finale's quest that cannot be read: unread on the Online save, never looked at on a coop save.
  for (int32_t id : {26, 27, 28, 29}) {
    Game g = game({{17, 4}, {id, 1}});
    g.regions.erase(quest_at(1));
    assert(g.line(0, online) == unread && g.line(1) == "missions=000200000000222");
  }
  // A whole story.
  {
    std::vector<std::pair<int32_t, int32_t>> all;
    for (int32_t id = 14; id <= 30; ++id)
      all.push_back({id, 4});
    assert(game(all).line(1, coop, 0b11111) == "missions=222222222222222");
  }
  // A free slot keeps its old key and a pointer to freed memory: the bits say so, inline and on the heap.
  {
    Game g = game({{17, 4}, {19, 4}, {21, 1}});
    g.regions.erase(quest_at(1));
    g.put<uint32_t>(kUnit + kMapBits, 0b101);
    assert(g.line() == "missions=000200010000000");
    std::vector<std::pair<int32_t, int32_t>> many(130, {200, 3});
    many[128] = {17, 3}, many[129] = {19, 3};
    g = game(many);
    assert(g.line() == "missions=000211200000000");
    g.put<uint32_t>(kHeapBits + 16, 0b10);
    assert(g.line() == "missions=000011200000000");
  }
  // On the player's own saves and before the world or the manager exist the unit's getter is never called.
  {
    Game g = game({{14, 3}});
    assert(g.line(0, Kind::none) == unread);
    g.put<uint32_t>(at_image(kLogicThread), g.me);
    assert(g.line() == unread);
    g.put<uint32_t>(at_image(kLogicThread), 0);
    for (uint64_t global : {kWorldGlobal, kManagerGlobal}) {
      Game h = g;
      h.put(at_image(global), uint64_t(0));
      assert(h.line() == unread && h.units == 0);
    }
    assert(g.units == 0 && g.line() == "missions=100000000000000" && g.units == 1);
    g.put<uint32_t>(at_image(kLogicThread), g.me + 1); // The logic task runs on its own thread.
    assert(g.line() == "missions=100000000000000");
  }
  // A unit with no owner, bad counts or pointers, a held mission that is no quest object or has no known state: unread,
  // never "not held".
  {
    const Game good = game({{14, 3}});
    Game g = good;
    g.put<uint32_t>(kUnit + kOwner, 0);
    assert(g.line() == unread);
    for (size_t count : {kMapNum, kMapNumBits})
      for (int32_t n : {-1, kMaxSlots + 1}) {
        g = good, g.put(kUnit + count, n);
        assert(g.line() == unread);
      }
    for (uint64_t p : {uint64_t(0), uint64_t(0x200004), uint64_t(0x900000)}) {
      g = good, g.put(kUnit + kMapData, p);
      assert(g.line() == unread);
      g = good, g.put(kElements + 8, p);
      assert(g.line() == unread);
    }
    g = good, g.put(kUnit + kMapBitsHeap, uint64_t(0x900000));
    assert(g.line() == unread);
    g = good, g.put(quest_at(0), at_image(kGroupVtable));
    assert(g.line() == unread);
    for (int32_t state : {-2, 6, 1 << 20}) {
      g = good, g.put(quest_at(0) + kQuestState, state);
      assert(g.line() == unread);
    }
  }
  // The IDs are the story's in the table the shared quests were built from.
  const char *names[][2] = {{"Quest_Epic_01", "Quest_Epic_02"}, {"Quest_Epic_02", ""}, {"Quest_Epic_02", ""},
                            {"Quest_Epic_04", ""}, {"Quest_Epic_06", ""}, {"Quest_Epic_06", ""}, {"Quest_Epic_06", ""},
                            {"Quest_Epic_08", ""},
                            {"Quest_Epic_Hidden", ""}, {"Quest_Epic_10", ""}, {"Quest_Epic_10", ""},
                            {"Quest_Epic_12", ""}, {"Quest_Epic_14_1", "Quest_Epic_13"},
                            {"Quest_Epic_14_2", "Quest_Epic_13"}, {"Quest_Epic_14_3", "Quest_Epic_13"}};
  for (int i = 0; i < sbo::escalation::kMissions; ++i) {
    const int32_t ids[2] = {kMission[i].quest, kMission[i].also};
    for (int k = 0; k < 2; ++k)
      assert(ids[k] ? row(ids[k]) && std::string(row(ids[k])->alias) == names[i][k] : !*names[i][k]);
  }
  // Read on a coop save and on the Online save (the server's run takes its mission done there), never on her own saves.
  using sbo::escalation::read_kind;
  assert(read_kind("slot=coop index=0 marker=none saves=coop") == Kind::coop);
  assert(read_kind("slot=online index=0 marker=? saves=online") == Kind::online);
  for (const char *other : {"slot=main index=0 marker=none saves=main", "slot=none index=0 marker=none saves=online",
                            "slot=unknown index=? marker=? saves=?", "slot=onlinex", "slot=online", ""})
    assert(read_kind(other) == Kind::none);
  std::puts("missions_test ok");
}
