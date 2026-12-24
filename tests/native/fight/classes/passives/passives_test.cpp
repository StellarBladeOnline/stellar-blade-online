// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// fight/classes/passives/passives.h over a made-up game memory: each trigger counted once, no event from a first pass,
// another EVE, a pause or a torn list, the enemies near her, the bosses' HP and shield, the ring and the status line.
#include "fight/classes/passives/passives.h"

#include <cassert>
#include <cmath>
#include <cstring>
#include <string>
#include <vector>

using namespace sbo::class_passives;
namespace fight = sbo::fight;

namespace {
constexpr uint64_t kArena = 0x20000000, kBlocks = kArena + 0x100, kWorld = kArena + 0x1000, kManager = kArena + 0x1800,
                   kArray = kArena + 0x1c00, kLogic = kArena + 0x2000, kElements = kArena + 0x4000,
                   kLists = kArena + 0x8000, kEffectsAt = kArena + 0x10000, kActors = kArena + 0x40000,
                   kLogicActors = kArena + 0x140000, kEnd = kArena + 0x180000;
constexpr uint64_t kBase = kBlocks - (sbo::game::kGlobalsBlock - sbo::game::kImageBase);
constexpr int32_t kKilled = 9101301, kStruck = 9101303, kPotion = 8000056;

// EVE in slot 0, any number of enemies behind her, each with its FSBActor and its logic actor.
struct World {
  std::vector<uint8_t> memory = std::vector<uint8_t>(kEnd - kArena);
  uint64_t bad = 0;      // An address whose read fails.
  size_t reads = 0;
  int actors = 0;
  uint64_t now = 10000;
  Reader reader;
  std::vector<int> events;

  template <class T> void put(uint64_t at, T value) {
    assert(at >= kArena && at + sizeof value <= kEnd);
    std::memcpy(&memory[at - kArena], &value, sizeof value);
  }
  bool read(uint64_t at, void *out, size_t n) {
    ++reads;
    if (at < kArena || at + n > kEnd || (bad >= at && bad < at + n))
      return false;
    std::memcpy(out, &memory[at - kArena], n);
    return true;
  }
  static uint64_t fsb(int i) { return kActors + 0x4000 * uint64_t(i); }
  static uint64_t la(int i) { return kLogicActors + 0x800 * uint64_t(i); }

  World() {
    put(kBlocks + 8, kWorld), put(kBlocks + 0x18, kLogic);
    put(kWorld + 0xc8, kManager);
    put(kManager + 0x28, kArray), put(kManager + 0x30, int32_t(1)), put(kManager + 0x3c, int32_t(0));
    put(kLogic + 0x170, kElements);
    actor(1, 0, 100, 100, 5, 20);
    put(kArray, fsb(0)), put(fsb(0) + 0x49a, uint8_t(1)), put(la(0) + 0xbc, uint8_t(1));
  }
  // One actor x cm from EVE. Its GUID is 100 + its number.
  int actor(uint8_t type, float x, float hp, float most, float shield = 0, float shield_most = 0) {
    const int i = actors++;
    put(kElements + 0x18 * uint64_t(i), uint32_t(100 + i)), put(kElements + 0x18 * uint64_t(i) + 8, la(i));
    put(kLogic + 0x178, int32_t(actors));
    put(la(i) + 0x20, uint32_t(100 + i)), put(la(i) + 0x60, fsb(i));
    put(la(i) + 0x170, kLists + 0x400 * uint64_t(i));
    put(fsb(i) + 0x368, type), put(fsb(i) + 0x2600, int32_t(1)), put(fsb(i) + 0x26a8, uint8_t(1));
    put(fsb(i) + 0x4cc, x);
    stats(i, hp, most, shield, shield_most);
    return i;
  }
  void stats(int i, float hp, float most, float shield = 0, float shield_most = 0) {
    put(fsb(i) + 0x11c, hp), put(fsb(i) + 0x120, most), put(fsb(i) + 0x134, shield), put(fsb(i) + 0x138, shield_most);
  }
  // EVE's running effects: each at place `at` of the pool, with its ID and its seconds.
  struct Effect {
    int at;
    int32_t id;
    float seconds;
  };
  void effects(const std::vector<Effect> &list) {
    for (size_t i = 0; i < list.size(); ++i) {
      const uint64_t e = kEffectsAt + 0x200 * uint64_t(list[i].at);
      put(kLists + 8 * i, e), put(e + 0x104, list[i].id), put(e + 0x110, list[i].seconds);
    }
    put(la(0) + 0x178, int32_t(list.size()));
  }
  // One pass ms later; the events it raised.
  std::vector<int> pass(uint64_t ms = 40) {
    now += ms;
    events.clear();
    reader.pass(now, kBase, [this](uint64_t at, void *out, size_t n) { return read(at, out, n); },
                [this](int event) { events.push_back(event); });
    return events;
  }
  std::string line() const { return reader.line(State::on, now); }
};
using V = std::vector<int>;
bool has(const std::string &text, const char *part) { return text.find(part) != std::string::npos; }
} // namespace

int main() {
  { // Each trigger's own effect, counted once over the passes that see it.
    const std::pair<int32_t, int> triggers[] = {
        {4100071, kParry}, {4100070, kDodge}, {9101301, kKill},    {9101303, kHit},  {9101305, kHurt},
        {8000056, kPotionUsed}, {8000055, kSip}, {8000057, kTumbler}, {9101003, kWind}, {9101315, kElite}};
    for (const auto &[id, event] : triggers) {
      World w;
      assert(w.pass().empty());
      w.effects({{0, 1234, 9.0f}, {1, id, 0.02f}});
      assert(w.pass() == V{event});
      for (float t = 0.06f; t < 0.5f; t += 0.04f) {
        w.effects({{0, 1234, 9.0f}, {1, id, t}});
        assert(w.pass().empty());
      }
      w.effects({{0, 1234, 9.0f}});
      assert(w.pass().empty());
    }
    assert(kParry == 5 && kDodge == 6 && kKill == 7 && kHit == 8 && kHurt == 9 && kBroken == 10 && kPotionUsed == 11 &&
           kSip == 12 && kTumbler == 13 && kWind == 14 && kBossShare == 15 && kBossBroken == 16 && kElite == 17);
  }
  { // The pool gives an ended effect's place to the next one: less time on it, or another ID, is a new one.
    World w;
    w.pass();
    w.effects({{3, kKilled, 0.3f}});
    assert(w.pass() == V{kKill});
    w.effects({{3, kKilled, 0.01f}});
    assert(w.pass() == V{kKill});
    w.effects({{3, kStruck, 0.2f}});
    assert(w.pass() == V{kHit});
    w.effects({{3, kStruck, 0.2f}}); // SB stands still: the same time again is no new one.
    assert(w.pass().empty());
    // Three kills in one blow. The list moves up when one before them ends.
    w.effects({{3, kStruck, 0.25f}, {4, kKilled, 0}, {5, kKilled, 0}, {6, kKilled, 0}});
    assert((w.pass() == V{kKill, kKill, kKill}));
    w.effects({{4, kKilled, 0.04f}, {5, kKilled, 0.04f}, {6, kKilled, 0.04f}});
    assert(w.pass().empty());
  }
  { // The first pass only takes the list, and so does the first of another EVE or after a pause.
    World w;
    w.effects({{0, kKilled, 0.1f}});
    assert(w.pass().empty());
    w.effects({{0, kKilled, 0.1f}, {1, kKilled, 0}});
    assert(w.pass(1501).empty());
    w.effects({{0, kKilled, 0.1f}, {1, kKilled, 0.1f}, {2, kKilled, 0}});
    assert(w.pass(1500) == V{kKill});
    const int other = w.actor(1, 0, 100, 100, 0, 20);
    w.put(kArray, World::fsb(other)), w.put(World::fsb(other) + 0x49a, uint8_t(1));
    w.put(World::la(0) + 0xbc, uint8_t(0)), w.put(World::la(other) + 0xbc, uint8_t(1));
    w.put(kLists + 0x400 * uint64_t(other), kEffectsAt + 0x200 * 9), w.put(World::la(other) + 0x178, int32_t(1));
    w.put(kEffectsAt + 0x200 * 9 + 0x104, kKilled);
    assert(w.pass().empty()); // Her shield is 0 and the last EVE's was not: no broken shield either.
    assert(has(w.line(), "shield=0/20 ")); // Nothing of the last EVE's is shown for her.
  }
  { // A list that cannot be read, or that SB changes meanwhile, counts for nothing. The next pass goes on.
    World w;
    w.effects({{0, 9101300, 5}});
    w.pass();
    const std::string before = w.line();
    assert(has(before, "rows=9101300 "));
    w.effects({{0, 9101300, 5}, {1, kKilled, 0}});
    w.put(World::la(0) + 0x178, int32_t(129));
    assert(w.pass().empty() && w.line() == before);
    w.put(World::la(0) + 0x178, int32_t(-1));
    assert(w.pass().empty() && w.line() == before);
    w.put(World::la(0) + 0x178, int32_t(2)), w.put(kLists + 8, uint64_t(0x33));
    assert(w.pass().empty() && w.line() == before);
    w.put(kLists + 8, kEffectsAt + 0x200), w.bad = kEffectsAt + 0x200 + 0x104;
    assert(w.pass().empty() && w.line() == before);
    w.bad = 0;
    // The list as it moves up: read once with the ended one still in it, gone when it is read again.
    w.now += 40;
    size_t lists = 0;
    w.reader.pass(w.now, kBase, [&](uint64_t at, void *out, size_t n) {
      const bool ok = w.read(at, out, n);
      if (at == kLists && ++lists == 1)
        w.put(kLists, kEffectsAt + 0x200 * 7);
      return ok;
    }, [](int) { assert(false); });
    assert(lists == 2);
    w.effects({{0, 9101300, 5}, {1, kKilled, 0}});
    assert(w.pass() == V{kKill});
    // Unread for more than a second: the line says so.
    w.bad = World::la(0) + 0x178;
    w.pass(1000);
    assert(has(w.line(), "passive=on"));
    w.pass(40);
    assert(w.line() == "passive=unread");
  }
  { // EVE's shield: from above 0 to 0 once. 0 to 0 never, nor with no shield at all.
    World w;
    w.pass();
    w.stats(0, 100, 100, 0.5f, 20);
    assert(w.pass().empty());
    w.stats(0, 100, 100, 0, 20);
    assert(w.pass() == V{kBroken});
    assert(w.pass().empty());
    w.stats(0, 100, 100, 20, 20);
    assert(w.pass().empty());
    w.stats(0, 100, 100, 0, 0);
    assert(w.pass().empty());
  }
  { // The game's own rows that hold her back: those of the list alone, in order, each once, "-" for none.
    World w;
    w.effects({{0, 4100001, 1}, {1, 3000317, 1}, {2, 2003000, 0.1f}, {3, 9101300, 5}, {4, 2003000, 0.2f},
               {5, 1234, 1}});
    w.pass();
    assert(has(w.line(), " rows=9101300 ") && has(w.line(), " state=2003000,4100001"));
    assert(!has(w.line(), "3000317") && !has(w.line(), "1234"));
    std::vector<World::Effect> all;
    std::string ids;
    for (const int32_t id : {10001,   2002500, 2003000, 2006001, 3000300, 3000301, 3000302, 3000303, 3000304, 3000318,
                             3000319, 3000321, 3000322, 3000326, 3000327, 3000502, 3000503, 3000506, 3000507, 4100001,
                             5901088, 5901089}) {
      all.insert(all.begin(), {int(all.size()), id, 1.0f});
      ids += (ids.empty() ? "" : ",") + std::to_string(id);
    }
    w.effects(all), w.pass();
    assert(w.line().substr(w.line().find(" state=")) == " state=" + ids);
    w.effects({{0, 9101300, 5}}), w.pass();
    assert(has(w.line(), " state=-"));
  }
  { // The enemies near her: 15 m to their side in tenths of a metre, rounded up, nearest first, 12 at most, a b behind
    // a boss. A dead one, a hidden one, a friend and a free slot of the map are none. They are read every 250 ms.
    World w;
    w.actor(3, 1500, 10, 10);
    w.actor(4, 1590, 10, 10);
    w.put(World::fsb(2) + 0x328, 100.0f), w.put(World::fsb(2) + 0x32c, 90.0f); // The smaller radius is taken off.
    w.actor(3, 1501, 10, 10);
    const int dead = w.actor(3, 100, 10, 10), hidden = w.actor(3, 100, 10, 10), freed = w.actor(3, 100, 10, 10);
    w.put(World::fsb(dead) + 0x2600, int32_t(3)), w.put(World::fsb(hidden) + 0x26a8, uint8_t(0));
    w.put(World::la(freed) + 0x20, uint32_t(0));
    w.actor(2, 100, 10, 10);
    w.actor(3, 201, 10, 10);
    w.pass();
    assert(w.line() == "passive=on shield=5/20 rows=- near=21,150b,150 state=-");
    w.put(World::fsb(freed) + 0x4cc, 100.0f), w.put(World::la(freed) + 0x20, uint32_t(100 + freed));
    w.stats(0, 100, 100, 7.1f, 20);
    w.pass(249);
    assert(has(w.line(), "shield=5/20 ") && has(w.line(), "near=21,150b,150 "));
    w.pass(1);
    assert(w.line() == "passive=on shield=8/20 rows=- near=10,21,150b,150 state=-");
    for (int i = 0; i < 12; ++i)
      w.actor(3, 900, 10, 10);
    w.pass(250);
    assert(has(w.line(), " near=10,21,90,90,90,90,90,90,90,90,90,90"));
    assert(!has(w.line(), "150") && !has(w.line(), "90,90,90,90,90,90,90,90,90,90,90"));
    // The map's list unread: the last ones stay. Then no enemy at all.
    w.bad = kElements;
    w.pass(250);
    assert(has(w.line(), " near=10,21,90"));
    w.bad = 0, w.put(kLogic + 0x178, int32_t(1));
    w.pass(250);
    assert(has(w.line(), " near=-"));
    // 7.81 m are 79 tenths. A boss on top of her is 1, never 0.
    World close;
    close.actor(3, 781, 10, 10), close.actor(3, 780, 10, 10), close.actor(4, 20, 10, 10);
    close.put(World::fsb(3) + 0x328, 100.0f), close.put(World::fsb(3) + 0x32c, 100.0f);
    close.pass();
    assert(has(close.line(), " near=1b,78,79"));
  }
  { // A boss loses 5 % of its max HP: once in 10 s, for all bosses. HP it gets back starts the count again.
    World w;
    const int boss = w.actor(4, 5000, 1000, 1000);
    assert(w.pass(250).empty());
    w.stats(boss, 951, 1000);
    assert(w.pass(250).empty());
    w.stats(boss, 950, 1000);
    assert(w.pass(250) == V{kBossShare});
    w.stats(boss, 800, 1000);
    assert(w.pass(9750).empty()); // Too long between two passes for EVE's own triggers, not for a boss.
    assert(w.pass(250) == V{kBossShare}); // What it lost meanwhile counts once the 10 s are over.
    w.stats(boss, 1000, 1000);
    assert(w.pass(10000).empty());
    w.stats(boss, 960, 1000);
    assert(w.pass(250).empty());
    const int second = w.actor(4, 1000, 100, 100);
    assert(w.pass(250).empty());
    w.stats(second, 95, 100), w.stats(boss, 950, 1000);
    assert(w.pass(250) == V{kBossShare});
    // Unseen for more than 30 s, or farther than 60 m: a new one.
    w.stats(second, 95, 100), w.stats(boss, 950, 1000);
    w.pass(10000);
    w.put(World::fsb(boss) + 0x4cc, 6100.0f), w.put(World::fsb(second) + 0x4cc, 6100.0f);
    w.stats(second, 50, 100), w.stats(boss, 500, 1000);
    assert(w.pass(250).empty());
    w.put(World::fsb(boss) + 0x4cc, 1000.0f);
    assert(w.pass(30001).empty());
    // HP a boss gets back, as with its next phase, is lost again from there.
    World up;
    const int phases = up.actor(4, 1000, 500, 1000);
    up.pass(250), up.stats(phases, 1000, 1000);
    assert(up.pass(250).empty());
    up.stats(phases, 950, 1000);
    assert(up.pass(250) == V{kBossShare});
    // A normal enemy is no boss.
    World n;
    const int normal = n.actor(3, 100, 100, 100);
    n.pass(250), n.stats(normal, 10, 100);
    assert(n.pass(250).empty());
  }
  { // A boss's shield: above 0, then 0, each time it breaks.
    World w;
    const int boss = w.actor(4, 1000, 100, 100, 30, 50);
    w.pass(250), w.stats(boss, 100, 100, 0, 50);
    assert(w.pass(250) == V{kBossBroken});
    assert(w.pass(250).empty());
    w.stats(boss, 100, 100, 50, 50);
    assert(w.pass(250).empty());
    w.stats(boss, 100, 100, 0, 50);
    assert(w.pass(250) == V{kBossBroken});
    // Eight at once: the ninth waits until one is forgotten.
    World m;
    for (int i = 0; i < 9; ++i)
      m.actor(4, 1000, 100, 100, 30, 50);
    m.pass(250), m.stats(8, 100, 100, 0, 50), m.stats(9, 100, 100, 0, 50);
    assert(m.pass(250) == V{kBossBroken});
    // Another boss that has a GUID seen before, as on the next map, is a new one: its HP and shield are no loss.
    World next;
    const int before = next.actor(4, 1000, 1000, 1000, 30, 50), after = next.actor(4, 1000, 100, 100);
    next.put(kLogic + 0x178, int32_t(after)); // Only the first of them is in the map.
    next.pass(250), next.put(World::la(before) + 0x60, World::fsb(after));
    assert(next.pass(250).empty());
    next.stats(after, 95, 100);
    assert(next.pass(250) == V{kBossShare});
  }
  { // The rows on EVE: ours only, sorted, each once, without the markers and what a trigger gives.
    World w;
    w.effects({{0, 9101302, 5}, {1, 9101002, 5}, {2, 9101302, 1}, {3, kKilled, 1}, {4, kStruck, 1}, {5, 9101305, 1},
               {6, 9101315, 1}, {7, 9101306, 1}, {8, 9101307, 1}, {9, 9101308, 1}, {10, 9101309, 1}, {11, 9101310, 1},
               {12, 9100999, 1}, {13, 9102000, 1}, {14, kPotion, 1}});
    w.pass();
    assert(has(w.line(), " rows=9101002,9101302,9101310 "));
    // Her logic actor is kept while it is hers, else looked for once a second. The other passes only find EVE: 5 reads.
    w.put(World::la(0) + 0xbc, uint8_t(0));
    w.pass(1000);
    const size_t looked = w.reads;
    w.pass(999);
    assert(w.reads - looked == 5);
    w.put(World::la(0) + 0xbc, uint8_t(1));
    w.pass(1);
    assert(has(w.line(), " rows=9101002,"));
    // No EVE: said at once.
    w.put(kArray, uint64_t(0));
    w.pass();
    assert(w.line() == "passive=unread" && w.reader.line(State::idle, w.now) == "passive=-" &&
           w.reader.line(State::off, w.now) == "passive=off");
  }
  { // The ring: in order, the oldest dropped when it is full, empty after a clear.
    Events ring;
    assert(ring.take() == 0);
    ring.put(kKill), ring.put(kHit);
    assert(ring.take() == kKill && ring.take() == kHit && ring.take() == 0);
    for (int i = 0; i < 40; ++i)
      ring.put(i + 1);
    for (int i = 8; i < 40; ++i)
      assert(ring.take() == i + 1);
    assert(ring.take() == 0);
    ring.put(kKill), ring.clear();
    assert(ring.take() == 0);
    ring.put(kHurt);
    assert(ring.take() == kHurt && ring.take() == 0);
  }
  return 0;
}
