// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/mmo/announce.h: the ann= line of an empty board and of two records by id, a resend that changes nothing, an
// end by a lower to_ms, the prune at to_ms, the cap of 8 that drops the one that ends first, the level words.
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
  assert(!std::strcmp(level_word(0), "info") && !std::strcmp(level_word(1), "warn") &&
         !std::strcmp(level_word(2), "urgent") && !std::strcmp(level_word(3), "?"));
  std::puts("mmo_announce_test ok");
}
