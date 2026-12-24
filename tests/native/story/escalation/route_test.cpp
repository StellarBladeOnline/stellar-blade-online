// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The end of SB's endless route search (story/escalation/route.h) on a model of FUN_141c64ce0's loop: the missions'
// graph never ends without the guard and ends with it, a goal that waits on the stack is still found by its shortest
// route, a loop with two ways round ends too, and every graph that ends by itself gives the same route. Also the bytes
// of the call, the pad and off.
#include "story/escalation/route.h"

#include <cstdio>
#include <map>
#include <vector>

using namespace sbo::escalation::route;

namespace {
int failed = 0;
#define CHECK(x) ((x) ? void() : (void)(++failed, std::printf("line %d: %s\n", __LINE__, #x)))

using Place = uint64_t;
struct Row {
  bool camp; // type 2, else a gate to to
  Place from, to;
};
struct Graph {
  std::vector<Row> rows; // the open ones
  std::vector<Place> camps;
};
struct Result {
  bool ended = false;
  uint32_t rounds = 0;
  Cut cut = Cut::none;
  std::map<Place, std::vector<Place>> paths;
};
bool has(const std::vector<Place> &v, Place p) {
  for (const Place x : v)
    if (x == p)
      return true;
  return false;
}
// SB's loop: the last entry popped, its path kept when it is the first or a shorter one, then every row in order. A
// gate is refused when its end already pushed a gate. A camp is refused when it already pushed a camp.
Result search(const Graph &g, Place start, bool guard, uint32_t limit) {
  struct Item {
    Place at;
    std::vector<Place> path;
  };
  Result r;
  std::vector<Item> stack{{start, {}}};
  std::vector<Place> gated, camped;
  uint32_t count = 0;
  while (!stack.empty()) {
    if (++r.rounds > limit)
      return r;
    Item item = stack.back();
    stack.pop_back();
    if (guard) {
      Entry e{item.at, item.at, 0, int32_t(item.path.size())};
      if (const Cut cut = step(e, count); cut != Cut::none)
        r.cut = r.cut == Cut::none ? cut : r.cut;
      CHECK(e.world == e.area);
      item.at = e.world;
    }
    const auto known = r.paths.find(item.at);
    if (known == r.paths.end() || item.path.size() < known->second.size())
      r.paths[item.at] = item.path;
    std::vector<Place> next = item.path;
    next.push_back(item.at);
    for (const Row &row : g.rows) {
      if (row.from != item.at)
        continue;
      if (!row.camp) {
        if (has(gated, row.to))
          continue;
        stack.push_back({row.to, next});
        gated.push_back(item.at);
        continue;
      }
      bool pushed = false;
      for (const Place c : g.camps)
        if (c != item.at && !has(camped, c)) {
          stack.push_back({c, next});
          pushed = true;
        }
      if (pushed)
        camped.push_back(item.at);
    }
  }
  r.ended = true;
  return r;
}
constexpr Place kXion = 1, kWasteland = 2, kGoal = 9;
constexpr uint32_t kLong = 20000;

void endless() {
  // The mission saves: two camps, the gate from the Wasteland to Xion open, none out of Xion.
  const Graph g{{{true, kXion, 0}, {true, kWasteland, 0}, {false, kWasteland, kXion}}, {kXion, kWasteland}};
  CHECK(!search(g, kXion, false, kLong).ended);
  const Result r = search(g, kXion, true, kLong);
  CHECK(r.ended && r.cut == Cut::steps && r.rounds == uint32_t(kSteps) + 2 && !r.paths.count(kGoal));
  // The same with the goal behind another gate of the Wasteland: every round trip leaves it waiting on the stack.
  const Graph found{{{true, kXion, 0}, {true, kWasteland, 0}, {false, kWasteland, kGoal}, {false, kWasteland, kXion}},
                    {kXion, kWasteland}};
  CHECK(!search(found, kXion, false, kLong).ended);
  const Result f = search(found, kXion, true, kLong);
  CHECK(f.ended && f.paths.count(kGoal) && (f.paths.at(kGoal) == std::vector<Place>{kXion, kWasteland}));
  // Two gates back to Xion: 2 to the 32 ways under the step limit alone.
  const Graph twice{{{true, kXion, 0}, {false, kWasteland, kXion}, {false, kWasteland, kXion}}, {kXion, kWasteland}};
  const Result t = search(twice, kXion, true, kLong);
  CHECK(t.ended && t.rounds < 2 * kRounds);
}
// Random graphs of the table's size, a fixed seed.
void random_graphs() {
  uint32_t seed = 26123051, most = 0;
  int ends = 0, loops = 0;
  const auto draw = [&seed](uint32_t n) { return (seed = seed * 1664525 + 1013904223) / 65536 % n; };
  for (int i = 0; i < 3000; ++i) {
    Graph g;
    for (Place p = 1; p <= 8; ++p)
      if (draw(4) == 0)
        g.camps.push_back(p), g.rows.push_back({true, p, 0});
    for (uint32_t n = draw(15); n; --n)
      g.rows.push_back({false, 1 + draw(9), 1 + draw(9)});
    const Result bare = search(g, 1, false, kRounds), with = search(g, 1, true, kLong * 10);
    CHECK(with.ended);
    if (bare.ended) {
      ++ends, most = bare.rounds > most ? bare.rounds : most;
      CHECK(with.cut == Cut::none && with.paths == bare.paths && with.rounds == bare.rounds);
    } else {
      ++loops;
      CHECK(with.cut != Cut::none);
    }
  }
  CHECK(ends > 100 && loops > 50);
  std::printf("%d graphs end by themselves in at most %u rounds, %d only with the guard\n", ends, most, loops);
}
void limits() {
  uint32_t rounds = 7;
  Entry e{5, 6, 1, 0};
  CHECK(step(e, rounds) == Cut::none && rounds == 1); // A start begins the count anew.
  e.steps = kSteps;
  CHECK(step(e, rounds) == Cut::none && e.world == 5 && e.area == 6 && rounds == 2);
  e.steps = kSteps + 1;
  CHECK(step(e, rounds) == Cut::steps && e.world == kNowhere && e.area == kNowhere && e.path == 1);
  CHECK(e.steps == kSteps + 1); // The path and its count stay SB's: it copies and frees them.
  e = {5, 6, 1, 1}, rounds = kRounds;
  CHECK(step(e, rounds) == Cut::rounds && e.world == kNowhere);
  e = {5, 6, 1, 0};
  CHECK(step(e, rounds) == Cut::none && rounds == 1);
  CHECK(std::strstr(cut_line(Cut::steps), "64 steps") && kSteps == 64);
  CHECK(std::strstr(cut_line(Cut::rounds), "4096 rounds") && kRounds == 4096);
}
// Where the call in the 8 bytes of kBlock goes.
uint64_t target(bool patched) {
  const uint64_t word = block_of(patched);
  uint8_t b[8];
  std::memcpy(b, &word, 8);
  CHECK(b[kCall - kBlock] == 0xe8 && b[0] == 0 && b[1] == 0 && b[7] == 0x48);
  int32_t rel;
  std::memcpy(&rel, b + kRelAt, 4);
  return kCall + 5 + int64_t(rel);
}
void bytes() {
  CHECK(kBlock == 0x141c65230 && kRelAt == 3);
  CHECK(target(false) == kFind && target(true) == kPad);
  uint8_t mine[kFarJump], pad[kFarJump];
  jump(mine, 0x1122334455667788);
  const uint8_t want[kFarJump] = {0x48, 0xb8, 0x88, 0x77, 0x66, 0x55, 0x44, 0x33, 0x22, 0x11, 0xff, 0xe0};
  CHECK(!std::memcmp(mine, want, kFarJump));
  std::memset(pad, 0xcc, kFarJump);
  CHECK(pad_ready(pad, mine) && pad_ready(mine, mine));
  pad[11] = 0x90;
  CHECK(!pad_ready(pad, mine));
}
void off() {
  CHECK(patch(false, false, false, false) == Patch::write);
  CHECK(patch(false, false, false, true) == Patch::keep);
  CHECK(patch(true, false, false, true) == Patch::restore); // sbo off
  CHECK(patch(true, false, false, false) == Patch::keep);
  CHECK(patch(false, true, false, true) == Patch::restore); // a fault
  CHECK(patch(false, false, true, false) == Patch::keep);   // refused
}
} // namespace

int main() {
  endless();
  random_graphs();
  limits();
  bytes();
  off();
  std::puts(failed ? "route_test FAILED" : "route_test ok");
  return failed != 0;
}
