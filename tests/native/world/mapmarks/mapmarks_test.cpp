// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SB's map in SBO Xion (world/mapmarks/mapmarks.h) against fake memory laid out like the pinned build: the marks' words,
// SB's row given to SBO Xion's world and put back, nothing written when anything is not as expected, and ours in the
// page's array for the one tick that rebuilds the icons, and the box of SB's map volume.
#include "world/mapmarks/mapmarks.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <map>
#include <string>
#include <vector>

using namespace sbo::mapmarks;

namespace {
constexpr uint64_t kBase = 0x7ff600000000, kHolder = 0x10000, kRegistry = 0x20000, kList = 0x30000, kTable = 0x40000,
                   kRowAt = 0x50000, kPage = 0x60000, kOtherTable = 0x70000, kWorld = 0x80000, kLevel = 0x90000,
                   kActor = 0xa0000, kBox = 0xb0000;
constexpr int32_t kNone = 3; // Never 0 by chance: the code must read it.
uint64_t image(uint64_t address) { return kBase + (address - sbo::game::kImageBase); }

struct Game {
  std::map<uint64_t, std::vector<uint8_t>> regions;
  std::map<std::string, uint64_t> names{{"Xion", 101}, {"Xion_Ground", 102}};
  bool indexed = true, has_row = true, volume = true;
  int writes = 0;
  std::vector<std::vector<uint64_t>> added;

  void map(uint64_t at, size_t n) { regions[at].assign(n, 0); }
  uint8_t *at(uint64_t a, size_t n) {
    auto r = regions.upper_bound(a);
    if (r == regions.begin())
      return nullptr;
    --r;
    return a + n <= r->first + r->second.size() ? r->second.data() + (a - r->first) : nullptr;
  }
  template <class T> void put(uint64_t a, T v) { std::memcpy(at(a, sizeof v), &v, sizeof v); }
  template <class T> T get(uint64_t a) {
    T v;
    std::memcpy(&v, at(a, sizeof v), sizeof v);
    return v;
  }
  bool read(uint64_t a, void *out, size_t n) {
    const uint8_t *p = at(a, n);
    if (p)
      std::memcpy(out, p, n);
    return p;
  }
  void write(uint64_t a, const void *in, size_t n) { ++writes, std::memcpy(at(a, n), in, n); }
  uint64_t name(const char *text) { return names.emplace(text, 200 + names.size()).first->second; }
  uint64_t object(uint64_t weak) { return get<uint64_t>(weak); }
  uint64_t row(uint64_t table, uint64_t n) { return has_row && table == kTable && n == 102 ? kRowAt : 0; }
  bool column(uint64_t table, uint64_t n) { return indexed && table == kTable && n == name("WorldAlias"); }
  uint64_t pair(uint64_t map, uint64_t n) {
    return map == kLevel + kVolumes && n == name("Xion_Ground") && volume ? kLevel + 0x500 : 0;
  }
  void index(uint64_t table, uint64_t row, uint64_t value, uint64_t column) {
    added.push_back({table, row, value, column});
  }
};

Game game() {
  Game g;
  g.map(image(sbo::quest::kNoneName), 4);
  g.put(image(sbo::quest::kNoneName), kNone);
  g.map(image(sbo::fight::kTables), 8);
  g.put(image(sbo::fight::kTables), kHolder);
  g.map(kHolder, 0x28);
  g.put(kHolder + sbo::fight::kTablesAt, kRegistry);
  g.map(kRegistry, 0x18);
  g.put(kRegistry + kTableList, kList);
  g.put(kRegistry + kTableCount, int32_t(3));
  g.map(kList, kTableElement * 3);
  for (int32_t i = 0; i < 3; ++i) // A freed element that still has the number, another table, the map's.
    g.put(kList + kTableElement * uint64_t(i), i == 1 ? int32_t(0x36) : kWorldMap),
        g.put(kList + kTableElement * uint64_t(i) + kTableWeak, i == 0 ? uint64_t(0) : i == 1 ? kOtherTable : kTable);
  g.map(kTable, 8);
  g.put(kTable, image(sbo::lion::kTableVtable));
  g.map(kRowAt, 0x90);
  g.put(kRowAt + kAlias, uint64_t(101));
  g.put(kRowAt + kPrevious, uint64_t(77));
  g.put(kRowAt + kNext, uint64_t(78));
  g.map(kPage, 0x210);
  g.map(image(sbo::travel::kRegistryAt), 8);
  g.put(image(sbo::travel::kRegistryAt), kHolder + 0x1000);
  g.map(kHolder + 0x1000, 0x60);
  g.put(kHolder + 0x1000 + kRegistryWorld, kWorld);
  g.map(kWorld, 0x30);
  g.put(kWorld + kWorldPlaces, kLevel);
  g.map(kLevel, 0x520);
  g.put(kLevel + 0x500 + kVolumeActor, kActor);
  g.map(kActor, 0x2e8);
  g.put(kActor + kVolumeBox, kBox);
  g.map(kBox, 0x220);
  g.put(kBox + kBoxPlace, kTheirBox);
  return g;
}

void words() {
  Marks m;
  assert(parse("adam:-12935:19215:180 raid_eidos7:1:2:-3", m) && m.size() == 2);
  assert(m[0].id == "adam" && m[0].at[0] == -12935 && m[0].at[2] == 180 && m[1].id == "raid_eidos7" && m[1].at[2] == -3);
  assert(!m[0].followed && parse("adam:1:2:3:1 lily:4:5:6", m) && m.size() == 2 && m[0].followed && !m[1].followed);
  for (const char *bad : {"", " ", "adam", "adam:1:2", "adam:1:2:3:4", "adam:1:2:3:0", "adam:1:2:3:1:1", "adam:1:2:3 ", "adam:1:2:x", ":1:2:3", "Adam:1:2:3",
                          "a-b:1:2:3", "adam:1:2:3  aria:1:2:3", "abcdefghijklmnopqrstuvwxy:1:2:3", "adam:1.5:2:3"})
    assert(!parse(bad, m) && m.size() == 2);
  std::string many = "a:1:2:3";
  for (size_t i = 1; i < kMaxMarks; ++i)
    many += " a:1:2:3";
  assert(parse(many, m) && m.size() == kMaxMarks && !parse(many + " a:1:2:3", m));
}

void row() {
  Game g = game();
  Held held;
  assert(!take(g, kBase, held) && held.row == kRowAt && held.alias == 101 && held.previous == 77 && held.next == 78);
  assert(g.get<uint64_t>(kRowAt + kAlias) == g.name("SBO_Xion"));
  assert(g.get<uint64_t>(kRowAt + kPrevious) == uint64_t(kNone) && g.get<uint64_t>(kRowAt + kNext) == uint64_t(kNone));
  assert(g.added.size() == 1);
  assert((g.added[0] == std::vector<uint64_t>{kTable, 102, g.name("SBO_Xion"), g.name("WorldAlias")}));
  give_back(g, held);
  assert(g.get<uint64_t>(kRowAt + kAlias) == 101 && g.get<uint64_t>(kRowAt + kPrevious) == 77 &&
         g.get<uint64_t>(kRowAt + kNext) == 78 && !held.row);
  g.writes = 0;
  give_back(g, held);
  assert(!g.writes);
  // The next arrival takes it again.
  assert(!take(g, kBase, held) && held.alias == 101);
}

void refused() {
  const auto why = [](auto change) {
    Game g = game();
    change(g);
    Held held;
    const char *const w = take(g, kBase, held);
    assert(w && !held.row && !g.writes && g.added.empty());
    return std::string(w);
  };
  assert(why([](Game &g) { g.put(image(sbo::fight::kTables), uint64_t(0)); }) == "registry");
  assert(why([](Game &g) { g.put(kRegistry + kTableCount, kMaxTables + 1); }) == "registry");
  assert(why([](Game &g) { g.put(kTable, uint64_t(1)); }) == "table");
  assert(why([](Game &g) { g.put(kRegistry + kTableCount, int32_t(2)); }) == "table");
  assert(why([](Game &g) { g.has_row = false; }) == "row");
  assert(why([](Game &g) { g.put(kRowAt + kAlias, uint64_t(55)); }) == "alias");
  assert(why([](Game &g) { g.indexed = false; }) == "index");
}

// The volume's box reaches the lower level while the map is SBO's, and no other field of it is written.
void box() {
  Game g = game();
  const auto height = [&g] { return g.get<Box>(kBox + kBoxPlace).scale[2]; };
  stretch(g, kBase, true);
  assert(height() == kOurHeight && g.writes == 1);
  Box rest = g.get<Box>(kBox + kBoxPlace);
  rest.scale[2] = kTheirBox.scale[2];
  assert(!std::memcmp(&rest, &kTheirBox, sizeof rest));
  // EVE's feet on the lower level (Z -1107) and on its low terrace (-1195) are inside it, SB's top still is.
  assert(kTheirBox.at[2] - 100 * kOurHeight < -1275 && kTheirBox.at[2] - 100 * kTheirBox.scale[2] == -1100);
  stretch(g, kBase, true);
  assert(g.writes == 1); // Once.
  stretch(g, kBase, false);
  assert(height() == 16 && g.writes == 2);
  stretch(g, kBase, false);
  assert(g.writes == 2);
  // Not loaded yet, or not the volume of SB's Xion: nothing is written.
  g.volume = false;
  stretch(g, kBase, true);
  g.volume = true;
  Box other = kTheirBox;
  other.at[0] += 1;
  g.put(kBox + kBoxPlace, other);
  stretch(g, kBase, true);
  g.put(kActor + kVolumeBox, uint64_t(0));
  stretch(g, kBase, true);
  g.put(image(sbo::travel::kRegistryAt), uint64_t(0));
  stretch(g, kBase, true);
  assert(g.writes == 2);
}

void page() {
  Game g = game();
  Entries e;
  Marks m;
  assert(parse("adam:1:2:3 lily:4:5:6:1", m));
  e.make(m, 900, [&g](const char *text) { return g.name(text); });
  assert(e.list.size() == 2 && e.list[1].at[1] == 5 && e.list[0].tag == 900 && e.list[0].type == 10);
  assert(std::u16string(e.list[1].title.data) == u"UI_SBO_Map_lily" && e.list[1].title.num == 16);
  // Each has a target of its own, so SB takes no other out of its list. SB is told which one is followed.
  assert(e.list[0].target == g.name("SBO_adam") && e.list[1].target == g.name("SBO_lily"));
  assert(!e.list[0].tracked && e.list[1].tracked);
  // Nothing to rebuild: the page is left alone.
  assert(!before(g, kPage, e.list, false) && !g.writes);
  // New marks while the map is open: the page is asked to rebuild, with ours.
  assert(before(g, kPage, e.list, true) && g.get<uint8_t>(kPage + kRebuild) == 1);
  assert(g.get<uint64_t>(kPage + kGiven) == reinterpret_cast<uint64_t>(e.list.data()));
  assert(g.get<int32_t>(kPage + kGivenCount) == 2 && g.get<int32_t>(kPage + kGivenMax) == 2);
  after(g, kPage);
  assert(!g.get<uint64_t>(kPage + kGiven) && !g.get<int32_t>(kPage + kGivenCount) && !g.get<int32_t>(kPage + kGivenMax));
  // SB's own rebuild takes ours too.
  assert(before(g, kPage, e.list, false));
  after(g, kPage);
  // An array SB filled is SB's.
  g.put(kPage + kGiven, uint64_t(0x1234));
  assert(!before(g, kPage, e.list, true) && g.get<uint64_t>(kPage + kGiven) == 0x1234);
}
} // namespace

int main() {
  words();
  row();
  refused();
  box();
  page();
  assert(status_line("on", true, 7, 2) == "mapmarks=on open=1 marks=7 built=2");
  std::puts("mapmarks_test ok");
}
