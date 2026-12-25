// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SP's bosses that only the story ends (online/modes/sp/bosses/phase.h) on the build machine: the row each boss gets,
// its floor again after each raise, one row a second, the bodies by GUID and FSBActor, the hold, the status line.
#include "online/modes/sp/bosses/phase.h"

#include <cassert>
#include <cstdio>
#include <string>
#include <vector>

using namespace sbo::spboss;

namespace {
constexpr int32_t k60 = 1001307, k5 = 1001318; // Two rows inside the floor rows' range.
struct Fight {
  Body body;
  std::vector<int32_t> on;
  float max = 1000, hp = 1000, floor = 0;
  float x = 0;
  uint64_t now = 10000;
  explicit Fight(int32_t char_id) { body.guid = 7, body.fsb = 0x1000, body.char_id = char_id; }
  Put turn(uint64_t ms = 1000) {
    now += ms;
    Look l;
    l.hp = hp, l.floor = floor, l.max_hp = max, l.pos[0] = x;
    l.ids = on.data(), l.count = int32_t(on.size());
    return body.next(l, now);
  }
  int32_t row(uint64_t ms = 1000) { return turn(ms).row; }
};
} // namespace

int main() {
  { // Raven: her floor row once more at the first look, her phase row once at 60 %.
    Fight f(kRaven);
    f.on = {k60}, f.floor = 600;
    const Put first = f.turn();
    assert(first.row == k60 && std::string(first.why) == "floor after the raise");
    assert(!f.row());
    f.hp = 601;
    assert(!f.row());
    f.hp = 600;
    const Put p = f.turn();
    assert(p.row == 5053001 && std::string(p.why) == "held at its floor");
    f.on = {k60, 5053001};
    assert(!f.row() && !f.row());
  }
  { // Scarlet: the start of the change, then her phase 2's 5 % floor.
    Fight f(kScarlet);
    f.on = {k60}, f.floor = 600, f.hp = 600;
    assert(f.row() == k60 && f.row() == 5961992);
    f.on = {k60, 5961992};
    assert(!f.row()); // Under way.
    f.on = {k60, 5961001};
    assert(!f.row()); // Phase 2 began, the floor before it is not gone yet.
    f.on = {k5, 5961001}, f.floor = 50, f.hp = 50;
    assert(f.row() == kFloorDispel);
    f.on = {5961001}, f.floor = 0;
    assert(!f.row());
  }
  { // The two Royal Guards, each on its own second.
    Body found[2];
    for (uint32_t i = 0; i < 2; ++i)
      found[i].guid = 20 + i, found[i].fsb = 0x2000 + i, found[i].char_id = kRoyalGuard;
    Bodies b;
    b.set(found, 2);
    assert(b.count == 2);
    const int32_t immortal[] = {kImmortal};
    Look l;
    l.hp = 1, l.max_hp = 1000, l.ids = immortal, l.count = 1;
    for (size_t i = 0; i < 2; ++i) {
      const Put p = b.list[i].next(l, 5000);
      assert(p.row == kImmortalEnd && std::string(p.why) == "held at 1 HP");
    }
    l.count = 0;
    assert(!b.list[0].next(l, 9000).row); // Not immortal: the next hit kills.
    l.hp = 2, l.count = 1;
    assert(!b.list[0].next(l, 9000).row && !b.list[0].next(Look{}, 9000).row);
  }
  { // Belial ends his own floor. A wave enemy's ID gets nothing, whatever holds it.
    Fight f(kBelial);
    f.on = {1001322}, f.floor = 5, f.hp = 5;
    assert(f.row() == 1001322 && !f.row() && !f.row());
    Fight w(985040110);
    w.on = {k60, kImmortal}, w.floor = 600, w.hp = 1;
    assert(!w.row() && !w.row() && !boss(985040110));
  }
  { // Mann, then his last HP.
    Fight f(kMann);
    f.on = {k60}, f.floor = 450, f.hp = 450;
    assert(f.row() == k60 && f.row() == 5901018);
    f.on = {5901018, kImmortal}, f.floor = 0, f.hp = 1;
    assert(f.row() == kImmortalEnd);
  }
  { // Providence: only the 30 % floor.
    Fight f(kProvidence);
    f.on = {k60}, f.floor = 310, f.hp = 310;
    assert(f.row() == k60 && !f.row());
    f.floor = 300, f.hp = 300;
    assert(f.row() == kFloorDispel);
  }
  { // Unidentified: phase 3 at 40 %, not at the 41 % of its flight.
    Fight f(kUnidentified);
    f.on = {k60, 5042001}, f.floor = 410, f.hp = 410;
    assert(f.row() == k60 && !f.row());
    f.floor = 400, f.hp = 400;
    assert(f.row() == 5042002);
    // Its orbs: moved more than 20 m from where it fired.
    Fight o(kUnidentified);
    assert(!o.row());
    o.x = 3000;
    assert(!o.row()); // No orbs out: it may go where it wants.
    o.on = {kOrbsOut};
    assert(!o.row());
    o.x = 5100;
    const Put p = o.turn();
    assert(p.row == kOrbsShot && std::string(p.why) == "away from its orbs");
    // Fired in its story arena: it did not move, it is more than 150 m from its spawn place.
    for (const float x : {14900.0f, 15100.0f}) {
      Fight s(kUnidentified);
      s.x = x, s.on = {kOrbsOut};
      assert(s.row() == (x > 15000 ? kOrbsShot : 0));
      s.on = {};
      assert(!s.row());
    }
    const float home[2] = {}, near[2] = {14900, 0}, far[2] = {0, -15100};
    assert(!strayed(near, home) && strayed(far, home));
  }
  { // The floor again at each growth of MaxHP, once. Not when it falls.
    Fight f(kRaven);
    f.on = {k60}, f.floor = 600;
    assert(f.row(0) == k60 && !f.row(0));
    f.max = 2000, f.hp = 2000;
    assert(f.row(0) == k60 && !f.row(0));
    f.max = 1500;
    assert(!f.row(0));
    f.max = 2000;
    assert(!f.row(0));
  }
  { // guest_kills=confirmed holds a guest's copy at 1 HP with no floor row: not SB's floor.
    Fight f(kRaven);
    f.floor = 1, f.hp = 1;
    assert(!f.row() && !f.row());
  }
  { // At most one phase row each 1000 ms, should SB refuse it.
    Fight f(kRaven);
    f.on = {k60}, f.floor = 600, f.hp = 600;
    assert(f.row() == k60 && f.row(1) == 5053001 && !f.row(999) && f.row(1) == 5053001);
  }
  { // The bodies: kept by GUID and FSBActor, the absent ones forgotten, eight at most.
    Body a;
    a.guid = 1, a.fsb = 0x10, a.char_id = kRaven;
    Bodies b;
    b.set(&a, 1);
    b.list[0].max_hp = 500;
    b.set(&a, 1);
    assert(b.count == 1 && b.list[0].max_hp == 500);
    a.fsb = 0x20; // A new FSBActor.
    b.set(&a, 1);
    assert(b.list[0].max_hp == 0);
    b.list[0].max_hp = 500;
    b.set(&a, 0);
    assert(b.count == 0);
    b.set(&a, 1);
    assert(b.list[0].max_hp == 0);
    Body many[10];
    for (uint32_t i = 0; i < 10; ++i)
      many[i].guid = i + 1;
    b.set(many, 10);
    assert(b.count == kMaxBodies);
  }
  { // Armed only in a live run: the trip arrived, the run byte set, no fault of SP's run.
    assert(hold(false, true, 1, 0, false, false) == Hold::none);
    assert(hold(true, true, 1, 0, false, false) == Hold::run && hold(false, false, 1, 0, false, false) == Hold::run);
    assert(hold(false, true, 0, 0, false, false) == Hold::run);
    assert(hold(false, true, 1, 3, false, false) == Hold::net);
    assert(hold(false, true, 1, 0, true, true) == Hold::theater && hold(false, true, 1, 0, false, true) == Hold::photo);
  }
  { // The status line. No keep=, which core/keep.lua reads anywhere in the file.
    assert(status_line(nullptr, false, Hold::none, 2, 5) == "spboss=on hold=none bodies=2 rows=5");
    assert(status_line(nullptr, false, Hold::run, 0, 5) == "spboss=off hold=norun bodies=0 rows=5");
    assert(status_line(nullptr, true, Hold::none, 0, 0) == "spboss=off hold=off bodies=0 rows=0");
    assert(status_line("noturn", false, Hold::none, 1, 0) == "spboss=fault hold=noturn bodies=1 rows=0");
    for (int h = 0; h <= int(Hold::photo); ++h)
      assert(status_line(nullptr, false, Hold(h), 0, 0).find("keep=") == std::string::npos);
  }
  std::puts("bosses_test: ok");
  return 0;
}
