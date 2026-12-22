// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SBO's targets in SB's quest target list (world/markers/markers.h) against fake memory laid out like the pinned build:
// ours put in beside SB's own, put back after a rebuild, moved, taken out, SB told only on a change, the tracking set
// asked to show through its own binding, and damaged memory ending with nothing written.
#include "world/markers/markers.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <map>
#include <string>
#include <vector>

using namespace sbo::markers;

namespace {
constexpr uint64_t kBase = 0x7ff600000000, kManager = 0x10000, kData = 0x20000, kBound = 0x30000, kOther = 0x31000,
                   kOurs = 0x32000, kSet = 0x40000;
uint64_t at_image(uint64_t address) { return kBase + (address - sbo::game::kImageBase); }

struct Game {
  std::map<uint64_t, std::vector<uint8_t>> regions;
  int adds = 0, tells = 0;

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
  void write(uint64_t a, const void *in, size_t n) { std::memcpy(at(a, n), in, n); }
  void move(uint64_t to, uint64_t from, size_t n) {
    assert(at(to, n) && at(from, n));
    std::memmove(at(to, n), at(from, n), n);
  }
  void add(uint64_t tracker, const Entry &e) {
    assert(tracker == kManager + kTracker && reinterpret_cast<uintptr_t>(&e) % 16 == 0);
    ++adds;
    const int32_t n = count();
    std::memcpy(at(kData + kEntry * uint64_t(n), kEntry), &e, kEntry);
    put(kManager + kList + 8, n + 1);
  }
  void tell(uint64_t delegates) {
    assert(delegates == kManager + kBindings);
    ++tells;
  }
  int32_t count() { return get<int32_t>(kManager + kList + 8); }
  // An entry of SB's own quest.
  void sb(int32_t name) {
    const int32_t n = count();
    put(kData + kEntry * uint64_t(n), name);
    put(kData + kEntry * uint64_t(n) + 0x3c, 1);
    put(kManager + kList + 8, n + 1);
  }
  int32_t name(int32_t i, int half = 0) { return get<int32_t>(kData + kEntry * uint64_t(i) + 4 * uint64_t(half)); }
};

Game game() {
  Game g;
  g.map(at_image(sbo::quest::kManagerGlobal), 8);
  g.put(at_image(sbo::quest::kManagerGlobal), kManager);
  g.map(at_image(sbo::quest::kNoneName), 4);
  g.put(at_image(sbo::quest::kNoneName), int32_t(3)); // Never 0 by chance: the code must read it.
  g.map(kManager, 0x1b8);
  g.map(kData, kEntry * 16);
  g.put(kManager + kList, kData);
  g.put(kManager + kWorldName, int32_t(501));
  g.put(kManager + kZoneName, int32_t(502));
  g.map(kBound, 0x20);
  g.put(kManager + kBindings, kBound);
  g.put(kManager + kBindings + 8, int32_t(2));
  g.put(kBound, kOther);
  g.put(kBound + 0x10, kOurs);
  g.map(kOther, 0x30);
  g.put(kOther + kMethod, at_image(0x141ee1a20));
  g.map(kOurs, 0x30);
  g.put(kOurs + kMethod, at_image(kRefresh));
  g.put(kOurs + kObject, kSet);
  g.map(kSet, 0x200);
  return g;
}
} // namespace

int main() {
  static_assert(sizeof(Entry) >= kEntry);
  Marks two;
  assert(parse("0:-12935:19215:50 1:-12220:18501:44", two) && two.size() == 2);
  assert(two[0].type == 0 && two[0].at[0] == -12935.f && two[0].at[1] == 19215.f && two[1].type == 1);
  Marks bad;
  for (const char *t : {"", " ", "0", "0:1:2", "3:1:2:3", "0:1:2:3 ", "0:1:2:3  1:1:2:3", "0:1:2:3x", "-1:1:2:3",
                        "0:1:2:3 1:1:2:3 1:1:2:3 1:1:2:3 1:1:2:3 1:1:2:3 1:1:2:3 1:1:2:3 1:1:2:3"})
    assert(!parse(t, bad) && bad.empty());

  Game g = game();
  g.sb(90), g.sb(91);
  Step s = step(g, kBase, two, false);
  assert(s.read && s.changed && s.all == 4 && g.adds == 2 && g.tells == 1 && !s.shown);
  assert(g.name(0) == 90 && g.name(1) == 91 && g.name(2) == 3 && g.name(2, 1) == number(0, two[0]) &&
         g.name(3, 1) == number(1, two[1]));
  assert(g.name(2, 2) == 3 && g.name(2, 3) == number(0, two[0])); // The second name too.
  const uint64_t e = kData + kEntry * 2;
  assert(g.get<float>(e + 0x10) == -12935.f && g.get<int32_t>(e + 0x30) == 0 && g.get<int32_t>(e + 0x34) == 1 &&
         g.get<int32_t>(e + 0x3c) == 3 && g.get<uint8_t>(e + 0x44) == 1 && g.get<int32_t>(e + 0x6c) == 501 &&
         g.get<int32_t>(e + 0x74) == 502 && g.get<int32_t>(e + 0x7c) == 3);
  assert(g.get<uint8_t>(kSet + kUpdated) == 0);

  s = step(g, kBase, two, false); // Nothing to do: SB is not told again.
  assert(s.read && !s.changed && s.all == 4 && g.adds == 2 && g.tells == 1);

  s = step(g, kBase, two, true); // The show, through the set's own binding only.
  assert(s.shown && g.get<uint8_t>(kSet + kUpdated) == 1 && g.get<uint8_t>(kSet + kFlags) == 0);

  g.put(kManager + kList + 8, int32_t(2)); // SB's rebuild drops ours: back at the next look.
  s = step(g, kBase, two, false);
  assert(s.changed && s.all == 4 && g.adds == 4 && g.tells == 2);

  g.sb(92); // One of SB's after ours stays when ours go.
  // SB's tracking set reads the place and the type of a name once: another target in the same slot is another name.
  Marks one{two[1]};
  assert(number(0, one[0]) != number(0, two[0]));
  s = step(g, kBase, one, false);
  assert(s.changed && s.all == 4 && g.name(0) == 90 && g.name(1) == 91 && g.name(2) == 92 &&
         g.name(3, 1) == number(0, one[0]) && g.get<int32_t>(kData + kEntry * 3 + 0x30) == 1);
  const int32_t before = g.name(3, 1);
  one[0].at[2] += 100; // Moved.
  s = step(g, kBase, one, false);
  assert(s.changed && s.all == 4 && g.get<float>(kData + kEntry * 3 + 0x18) == 144.f && g.name(3, 1) != before);
  one[0].type = 0; // The side quest becomes the main one.
  const int32_t side = g.name(3, 1);
  s = step(g, kBase, one, false);
  assert(s.changed && s.all == 4 && g.name(3, 1) != side && g.get<int32_t>(kData + kEntry * 3 + 0x30) == 0);
  for (size_t k = 0; k < kMaxMarks; ++k) // Every number is one of ours, and says its slot.
    assert(number(k, one[0]) >= kFirst && number(k, one[0]) - kFirst < kNumbers &&
           size_t(number(k, one[0]) - kFirst) % kMaxMarks == k);
  s = step(g, kBase, {}, false);
  assert(s.changed && s.all == 3 && g.name(2) == 92);
  const int tells = g.tells;
  s = step(g, kBase, {}, false);
  assert(!s.changed && g.tells == tells);

  g.put(kBound + 0x10, uint64_t(0)); // The HUD is not there yet: the show waits.
  s = step(g, kBase, two, true);
  assert(s.read && !s.shown && s.set == 0 && status_line("on", true, s.all, s.set) == "markers=on held=1 all=5 set=-");
  g.put(kBound + 0x10, kOurs);
  g.put(kSet + kFlags + 3, uint8_t(1));
  s = step(g, kBase, two, false);
  assert(status_line("on", true, s.all, s.set) == "markers=on held=1 all=5 set=00110");

  for (int32_t n : {-1, kMaxEntries + 1}) { // Damaged: nothing written, SB not told.
    Game d = game();
    d.put(kManager + kList + 8, n);
    assert(!step(d, kBase, two, true).read && d.adds == 0 && d.tells == 0 && d.get<uint8_t>(kSet + kUpdated) == 0);
  }
  Game d = game();
  d.put(at_image(sbo::quest::kManagerGlobal), uint64_t(0)); // No manager yet.
  assert(!step(d, kBase, two, true).read && d.adds == 0);
  std::puts("markers_test: ok");
}
