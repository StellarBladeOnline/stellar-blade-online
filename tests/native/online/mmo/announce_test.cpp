// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/mmo/announce.h: the ann= line of an empty board and of two records by id, a resend that changes nothing, an
// end by a lower to_ms, the prune at to_ms, the cap of 8 that drops the one that ends first, the level words. A new
// session's replay: kReplayMs after its welcome, one held at its open and not sent again goes, one sent again or new
// stays; no sweep before the welcome; over the cap, one not sent again goes before a live one that ends first.
#include "online/mmo/announce.h"

#include <cassert>
#include <cstdio>
#include <cstring>

using namespace sbo::mmo;

int main() {
  Announces b;
  assert(b.line() == "ann=-" && b.live().empty());
  // Taken 2 first, then 1: the line goes by id.
  b.take({2, 2, 1000, 121000, "\xc3\xa9"});
  b.take({1, 1, 1000, 61000, "Hi"});
  assert(b.line() == "ann=1,1,1000,61000,4869 2,2,1000,121000,c3a9");
  // The relay sends a live one again after each first hello: nothing changes.
  b.take({1, 1, 1000, 61000, "Hi"});
  assert(b.line() == "ann=1,1,1000,61000,4869 2,2,1000,121000,c3a9" && b.live().size() == 2);
  // The same id with a later to_ms replaces it.
  b.take({1, 0, 1000, 62000, "Ho"});
  assert(b.line() == "ann=1,0,1000,62000,486f 2,2,1000,121000,c3a9");
  // The same id with a lower to_ms is its end.
  b.take({1, 1, 1000, 5000, "Hi"});
  assert(b.line() == "ann=2,2,1000,121000,c3a9");
  // prune erases every to_ms at or before the clock.
  b.prune(120999);
  assert(b.live().size() == 1);
  b.prune(121000);
  assert(b.line() == "ann=-");
  // Over 8 the one that ends first goes.
  for (uint32_t id = 1; id <= 9; ++id)
    b.take({id, 0, 0, uint64_t(id) * 10000, "x"});
  assert(b.live().size() == kMaxAnnounces && kMaxAnnounces == 8 && b.live().front().id == 2 && b.live().back().id == 9);
  // Ties on to_ms: the lowest id goes.
  Announces t;
  for (uint32_t id = 9; id >= 1; --id)
    t.take({id, 0, 0, 50000, "x"});
  assert(t.live().size() == 8 && t.live().front().id == 2);
  // A new session: 1, 2 and 3 held at its open. The replay sends 2 again and a new 4. 1 and 3 ended while no session
  // heard it: they go kReplayMs after the welcome, not before.
  Announces r;
  r.take({1, 0, 0, 900000, "a"});
  r.take({2, 0, 0, 900000, "b"});
  r.take({3, 2, 0, 900000, "c"});
  r.opened();
  r.sweep(1000000); // No welcome yet: nothing goes.
  assert(r.live().size() == 3);
  r.welcomed(5000);
  r.take({2, 0, 0, 900000, "b"});
  r.take({4, 1, 0, 900000, "d"});
  r.sweep(5000 + kReplayMs - 1);
  assert(r.live().size() == 4);
  r.sweep(5000 + kReplayMs);
  assert(r.line() == "ann=2,0,0,900000,62 4,1,0,900000,64");
  // The sweep runs once a welcome: later sessions' takes stay.
  r.take({5, 0, 0, 900000, "e"});
  r.sweep(1000000);
  assert(r.live().size() == 3);
  // An end that comes in the new session counts as sent: it erases as before.
  r.opened();
  r.welcomed(0);
  r.take({2, 0, 0, 1000, "b"});
  r.sweep(kReplayMs);
  assert(r.line() == "ann=-");
  // Over the cap during a replay: 1 ended unheard (the latest end); 2 to 9 are live and 9 ends first. 1 goes, not 9.
  Announces c;
  c.take({1, 0, 0, 990000, "x"});
  for (uint32_t id = 2; id <= 8; ++id)
    c.take({id, 0, 0, 500000, "x"});
  c.opened();
  c.welcomed(0);
  for (uint32_t id = 2; id <= 8; ++id)
    c.take({id, 0, 0, 500000, "x"});
  c.take({9, 0, 0, 100000, "x"});
  assert(c.live().size() == kMaxAnnounces && c.live().front().id == 2 && c.live().back().id == 9);
  assert(!std::strcmp(level_word(0), "info") && !std::strcmp(level_word(1), "warn") &&
         !std::strcmp(level_word(2), "urgent") && !std::strcmp(level_word(3), "?"));
  std::puts("mmo_announce_test ok");
}
