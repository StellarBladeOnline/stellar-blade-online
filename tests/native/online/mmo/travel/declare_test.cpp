// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/mmo/travel/declare.h: the outbox keeps the newest 8 and counts what it dropped, respawn_edge fires once on a
// rise to 2, the kind words and the warp record's target (a camp names none).
#include "online/mmo/travel/declare.h"

#include <cassert>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <thread>

using namespace sbo::mmo::travel;

int main() {
  // The outbox keeps 8 and drops the oldest: 10 pushed, the newest 8 taken in order, 2 counted as dropped.
  {
    Outbox box;
    for (int32_t i = 0; i < 10; ++i)
      box.push(Declare{kWarp, true, i, -i, 2 * i});
    uint32_t dropped = 0;
    const std::vector<Declare> got = box.take(dropped);
    assert(got.size() == 8 && dropped == 2 && got.front().x == 2 && got.back().x == 9 && got.back().z == 18);
    assert(box.take(dropped).empty() && dropped == 0);
    box.push(Declare{kRespawn, false, 0, 0, 0});
    const std::vector<Declare> one = box.take(dropped);
    assert(one.size() == 1 && one[0].what == kRespawn && !one[0].has_target && dropped == 0);
  }
  // Two threads push 500 each while the worker takes: every declaration is taken whole or counted as dropped, never
  // torn (x, y and z of one push agree).
  {
    Outbox box;
    std::atomic<bool> done{false};
    uint32_t taken = 0, lost = 0;
    std::thread reader([&] {
      for (;;) {
        const bool last = done.load();
        uint32_t dropped = 0;
        for (const Declare &d : box.take(dropped))
          assert(d.what == kWarp && d.has_target && d.y == -d.x && d.z == 2 * d.x), ++taken;
        lost += dropped;
        if (last)
          break;
      }
    });
    auto writer = [&box](int32_t from) {
      for (int32_t i = from; i < from + 500; ++i)
        box.push(Declare{kWarp, true, i, -i, 2 * i});
    };
    std::thread one(writer, 0), two(writer, 1000);
    one.join(), two.join();
    done = true;
    reader.join();
    uint32_t dropped = 0;
    taken += uint32_t(box.take(dropped).size()), lost += dropped;
    assert(taken + lost == 1000 && taken > 0);
  }
  // respawn_edge fires on 1 to 2 once: below 2 then 2 or more.
  {
    assert(respawn_edge(1, 2) && respawn_edge(0, 2) && respawn_edge(1, 3));
    assert(!respawn_edge(2, 2) && !respawn_edge(2, 1) && !respawn_edge(1, 1) && !respawn_edge(3, 2));
    int32_t before = 1, fired = 0;
    for (int32_t now : {1, 1, 2, 2, 2, 1, 1, 2, 2}) // Two camp processes of type 2: two edges.
      fired += respawn_edge(before, now), before = now;
    assert(fired == 2);
  }
  // The kind words, 1 to 5.
  assert(std::strcmp(what_word(kWarp), "warp") == 0 && std::strcmp(what_word(kLoad), "load") == 0 &&
         std::strcmp(what_word(kSp), "sp") == 0 && std::strcmp(what_word(0), "?") == 0 &&
         std::strcmp(what_word(6), "?") == 0);
  // The warp record (FUN_141cdfe70's second argument): a camp's FName at +0x1c names no place, so no target; else
  // the place at +0x54, rounded to whole cm. A place that is not finite gives no target.
  {
    uint8_t record[0x78] = {};
    const float place[3] = {-63228.4f, 151212.6f, -15800.5f};
    std::memcpy(record + 0x54, place, sizeof place);
    Declare d = from_record(record);
    assert(d.what == kWarp && d.has_target && d.x == -63228 && d.y == 151213 && d.z == -15801);
    const uint32_t camp = 0x1234;
    std::memcpy(record + 0x1c, &camp, 4);
    d = from_record(record);
    assert(d.what == kWarp && !d.has_target && d.x == 0 && d.y == 0 && d.z == 0);
    std::memset(record + 0x1c, 0, 4);
    const uint32_t number = 2; // The FName's number alone also names a camp.
    std::memcpy(record + 0x20, &number, 4);
    assert(!from_record(record).has_target);
    std::memset(record + 0x20, 0, 4);
    const float bad = std::nanf("");
    std::memcpy(record + 0x58, &bad, 4);
    assert(!from_record(record).has_target);
    // No camp and an all-zero place (a caller whose record was not read field by field): no target, never the world's
    // origin.
    std::memset(record, 0, sizeof record);
    d = from_record(record);
    assert(d.what == kWarp && !d.has_target && d.x == 0 && d.y == 0 && d.z == 0);
  }
  std::puts("mmo_travel_declare_test ok");
}
