// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// unit()'s cases are story.replay's copy of story.quests' (own_test.cpp).
// The replay save's quest (story/replay/quest.h): unit() against fake memory laid out like the pinned build. Then when
// the quest is asked for: once for each stay in the world, after the conditions held for a second. Never without the
// replay save, outside the area, in a scene, in a pause, or with the quest held or not readable.
#include "story/replay/quest.h"

#include <cassert>
#include <cstdio>
#include <map>
#include <utility>
#include <vector>

using namespace sbo::quest;
namespace rp = sbo::replay;
using rp::Held;

namespace {
constexpr uint64_t kBase = 0x7ff600000000;
uint64_t at_image(uint64_t address) { return kBase + (address - kImageBase); }
constexpr uint64_t kUnit = 0x20000, kElements = 0x21000, kHeapBits = 0x22000;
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
    assert(manager == 0x10000);
    return kUnit;
  }
};
// The globals and a unit of owner 0x51 whose ID map holds ids, every slot used.
Game game(const std::vector<int32_t> &ids) {
  Game g;
  g.map(at_image(kLogicThread), 4);
  g.map(at_image(kWorldGlobal), 8);
  g.put(at_image(kWorldGlobal), uint64_t(0x18000));
  g.map(at_image(kManagerGlobal), 8);
  g.put(at_image(kManagerGlobal), uint64_t(0x10000));
  g.map(kUnit, kUnitRead);
  g.put<uint32_t>(kUnit + kOwner, 0x51);
  g.map(kElements, kElement * (ids.size() + 1));
  g.put(kUnit + kMapData, kElements);
  g.put<int32_t>(kUnit + kMapNum, int32_t(ids.size()));
  g.put<int32_t>(kUnit + kMapNumBits, int32_t(ids.size()));
  for (size_t s = 0; s < ids.size(); ++s)
    g.put(kElements + kElement * s, ids[s]);
  std::memset(g.at(kUnit + kMapBits, 16), 0xff, 16);
  return g;
}
} // namespace

int main() {
  constexpr uint32_t kQuest = rp::kEidos7.quest;
  static_assert(kQuest == 15); // Quest_Epic_02.
  {
    Game g = game({});
    const rp::Unit u = rp::unit(g, kBase, kQuest);
    assert(u.held == Held::none && u.manager == 0x10000 && u.owner == 0x51);
    g = game({14, 16, 150});
    assert(rp::unit(g, kBase, kQuest).held == Held::none);
    g = game({14, 15});
    assert(rp::unit(g, kBase, kQuest).held == Held::held);
    assert(rp::unit(g, kBase, kQuest).first);
    g.put<uint32_t>(kUnit + kMapBits, 1); // A free slot keeps its old key.
    assert(rp::unit(g, kBase, kQuest).held == Held::none && rp::unit(g, kBase, kQuest).first);
    g.put<uint32_t>(kUnit + kMapBits, 2);
    assert(rp::unit(g, kBase, kQuest).held == Held::held && !rp::unit(g, kBase, kQuest).first);
    g = game({14, 17}); // Another row's quest: held for that row alone.
    assert(rp::unit(g, kBase, kQuest).held == Held::none && rp::unit(g, kBase, 17).held == Held::held);
  }
  { // Unread. The unit's getter is not called on SB's logic thread or before the world and the manager exist.
    for (uint64_t global : {kWorldGlobal, kManagerGlobal}) {
      Game g = game({});
      g.put(at_image(global), uint64_t(0));
      assert(rp::unit(g, kBase, kQuest).held == Held::unread && !g.units);
    }
    Game g = game({});
    g.put<uint32_t>(at_image(kLogicThread), 7);
    assert(rp::unit(g, kBase, kQuest).held == Held::unread && !g.units);
    g.put<uint32_t>(at_image(kLogicThread), 8);
    assert(rp::unit(g, kBase, kQuest).held == Held::none);
    g.put<uint32_t>(kUnit + kOwner, 0); // Cleared: no save put into it.
    assert(rp::unit(g, kBase, kQuest).held == Held::unread);
    g = game({1, 2});
    g.put<int32_t>(kUnit + kMapNum, -1);
    assert(rp::unit(g, kBase, kQuest).held == Held::unread);
    g = game({1, 2});
    g.put(kUnit + kMapData, uint64_t(0x900000)); // Nothing is mapped there.
    assert(rp::unit(g, kBase, kQuest).held == Held::unread);
  }
  { // Over 128 slots, the bits are on the heap.
    std::vector<int32_t> many(130, 1000);
    many[129] = 15;
    Game g = game(many);
    assert(rp::unit(g, kBase, kQuest).held == Held::unread); // Inline bits cannot cover them.
    g.map(kHeapBits, 20);
    g.put(kUnit + kMapBitsHeap, kHeapBits);
    assert(rp::unit(g, kBase, kQuest).held == Held::none);
    g.put<uint32_t>(kHeapBits + 16, 2);
    assert(rp::unit(g, kBase, kQuest).held == Held::held);
  }

  const rp::Start &eidos7 = rp::kEidos7;
  assert(rp::in_area(eidos7, "Zone_DED10") && rp::in_area(eidos7, "Zone_DED30") &&
         !rp::in_area(eidos7, "Zone_SD_10") && !rp::in_area(eidos7, ""));
  // Missions 2 and 3: mission 1's quest. Asked for in the zone they start in and in no other.
  for (int mission : {2, 3}) {
    const rp::Start &mall = *rp::start_of(mission);
    assert(mall.quest == 15 && rp::in_area(mall, "Zone_DED20") && !rp::in_area(mall, "Zone_DED10") &&
           !rp::in_area(mall, "Zone_DED30") && !rp::in_area(mall, "Zone_DED40"));
  }
  // Mission 4: the start holds Quest_Epic_04 (17) at its first step. Asked for nowhere.
  const rp::Start &gate = *rp::start_of(4);
  assert(gate.quest == 17 && gate.written.now == 1 && !rp::in_area(gate, "Zone_WLA_10") &&
         !rp::in_area(gate, "Zone_ATL_01"));
  // Mission 5: asked for before the tunnel. Not again in Matrix 11, where the quest already counts its steps.
  const rp::Start &tunnel = *rp::start_of(5);
  assert(tunnel.quest == 19 && rp::in_area(tunnel, "Zone_WLB_40") && !rp::in_area(tunnel, "Zone_WLB_10") &&
         !rp::in_area(tunnel, "Zone_ME_01"));
  // Mission 11: the same quest as mission 10. Asked for in the zone it starts in and in no other.
  const rp::Start &lift = *rp::start_of(11);
  assert(lift.quest == 23 && rp::in_area(lift, "Zone_SE_07") && !rp::in_area(lift, "Zone_SE_01") &&
         !rp::in_area(lift, "Zone_SE_06") && !rp::in_area(lift, "Zone_SE_08") && !rp::in_area(lift, "Zone_DED10"));
  // Mission 9 plays in Zone_DED40, a zone of mission 1's name too. Its zone gives Quest_Epic_Hidden (30) by itself, so
  // its row names no zone to ask in.
  const rp::Start &eidos9 = *rp::start_of(9);
  assert(eidos9.quest == 30 && rp::in_area(eidos7, "Zone_DED40") && !rp::in_area(eidos9, "Zone_DED40") &&
         !rp::in_area(eidos9, ""));

  // Mission 12: Quest_Epic_12 (25), asked for in the Wasteland where it plays. Not in the lab or the desert.
  const rp::Start &last = *rp::start_of(12);
  assert(last.quest == 25 && rp::in_area(last, "Zone_WLA_10") && !rp::in_area(last, "Zone_WLB_10") &&
         !rp::in_area(last, "Zone_ATL_01"));

  // Missions 6 and 7: the start holds Quest_Epic_06 (19) at its second step. Asked for nowhere.
  for (const int mission : {6, 7}) {
    const rp::Start &matrix = *rp::start_of(mission);
    assert(matrix.quest == 19 && matrix.written.now == 2);
    for (const char *zone : {"Zone_ME_01", "Zone_ME_05", "Zone_ME_06"})
      assert(!rp::in_area(matrix, zone));
  }
  // Mission 8: the scene at the Tetrapod gives Quest_Epic_08 (21). Asked for in none of its zones.
  const rp::Start &tetrapod = *rp::start_of(8);
  assert(tetrapod.quest == 21 && !rp::in_area(tetrapod, "Zone_WLB_10") && !rp::in_area(tetrapod, "Zone_AYL_01"));

  // Mission 10: Spire 4 gives Quest_Epic_10 (23) by itself. Asked for in none of its zones.
  const rp::Start &spire4 = *rp::start_of(10);
  assert(spire4.quest == 23 && !rp::in_area(spire4, "Zone_SE_01") && !rp::in_area(spire4, "Zone_SE_07") &&
         !rp::in_area(spire4, ""));

  // Missions 13 to 15: the start holds Quest_Epic_13 (26) at its one step. Asked for nowhere.
  for (const int mission : {13, 14, 15}) {
    const rp::Start &nest = *rp::start_of(mission);
    assert(nest.quest == 26 && nest.written.steps == 1 && nest.written.now == 1 && !rp::in_area(nest, "Zone_Nest_10"));
  }

  const rp::Now good{true, true, true, false, false, Held::none, false, false};
  { // A quest the start holds is there from the first read on: held, never asked for.
    rp::Asker a;
    rp::Now written = good;
    written.area = false, written.held = Held::held;
    for (uint64_t now = 0; now < 5000; now += 250)
      assert(!a.step(written, now) && a.state() == rp::Quest::held);
  }
  // Every 250 ms from `from` on, n passes: the pass that asked, or -1.
  const auto passes = [](rp::Asker &a, const rp::Now &n, uint64_t from, int count) {
    int asked = -1;
    for (int k = 0; k < count; ++k)
      if (a.step(n, from + 250 * uint64_t(k))) {
        assert(asked < 0);
        asked = k;
      }
    return asked;
  };
  { // Once: after a second, then never again in this stay, taken or refused.
    for (bool taken : {true, false}) {
      rp::Asker a;
      assert(passes(a, good, 0, 5) == 4);
      a.answered(taken);
      assert(passes(a, good, 1250, 40) == -1);
      assert(a.state() == (taken ? rp::Quest::asked : rp::Quest::refused));
    }
  }
  { // None, however long.
    std::vector<rp::Now> never(8, good);
    never[0].save = false;
    never[1].playing = false;
    never[2].area = false;
    never[3].scene = true;
    never[4].paused = true;
    never[5].held = Held::held;
    never[6].held = Held::unread;
    never[7] = rp::Now();
    for (const rp::Now &n : never) {
      rp::Asker a;
      assert(passes(a, n, 1000, 100) == -1);
      assert(a.state() == (!n.save || !n.playing       ? rp::Quest::off
                           : n.held == Held::held ? rp::Quest::held
                                                  : rp::Quest::wait));
    }
  }
  { // A row that names no zone: in its own zone nothing is ever asked for. It waits until its quest is held.
    rp::Asker a;
    rp::Now given = good;
    given.area = rp::in_area(eidos9, "Zone_DED40");
    assert(passes(a, given, 0, 400) == -1 && a.state() == rp::Quest::wait);
    given.held = Held::held;
    assert(passes(a, given, 100000, 4) == -1 && a.state() == rp::Quest::held);
  }
  { // The story's first quest is held: another save beside the old mark. Never asked, and not a replay save.
    rp::Asker a;
    rp::Now other = good, unread = good;
    other.first = true, unread.held = Held::unread;
    assert(passes(a, unread, 0, 10) == -1 && !a.replay());
    assert(passes(a, other, 2500, 40) == -1 && a.state() == rp::Quest::other && !a.replay());
    assert(passes(a, unread, 12500, 4) == -1 && a.state() == rp::Quest::other && !a.replay());
    rp::Asker b; // A new game before its first quest counts as one until then.
    assert(passes(b, good, 0, 3) == -1 && b.replay() && passes(b, unread, 750, 1) == -1 && b.replay());
    assert(passes(b, other, 1000, 40) == -1 && !b.replay());
    rp::Now out = good;
    out.save = false;
    passes(b, good, 11000, 1);
    assert(b.replay() && passes(b, out, 11250, 1) == -1 && !b.replay());
  }
  { // In a session: read, never asked. A second after its end it is.
    rp::Asker a;
    rp::Now session = good;
    session.session = true;
    assert(passes(a, session, 0, 40) == -1 && a.replay() && a.state() == rp::Quest::wait);
    assert(passes(a, good, 10000, 5) == 4);
  }
  { // A scene within the second starts the second again.
    rp::Asker a;
    rp::Now scene = good;
    scene.scene = true;
    assert(passes(a, good, 0, 4) == -1 && passes(a, scene, 1000, 1) == -1 && passes(a, good, 1250, 5) == 4);
    a.answered(true);
    rp::Now held = good;
    held.held = Held::held;
    assert(passes(a, held, 3000, 1) == -1 && a.state() == rp::Quest::held);
    // The title or a load ends the stay. A save made after the ask holds the quest. One made before does not.
    rp::Now out = good;
    out.playing = false;
    assert(passes(a, out, 4000, 1) == -1 && a.state() == rp::Quest::off);
    rp::Asker again = a;
    assert(passes(a, held, 5000, 40) == -1 && passes(again, good, 5000, 5) == 4);
  }
  std::printf("quest_test: ok\n");
}
