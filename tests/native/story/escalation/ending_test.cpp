// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The story-finished read (story/escalation/ending.h) against a fake memory image laid out like the pinned build: an
// empty set, the achievement at a bucket's head, down its chain and absent, with the hash inline and on the heap; and
// hostile memory ending in unread, never in a hang: a chain that loops, an index past the array, a size that is no
// power of two, 0 or too big, an inline hash of more than one bucket, a bad count or pointer, unreadable memory.
#include "story/escalation/ending.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <map>
#include <vector>

using namespace sbo::escalation;

namespace {
constexpr uint64_t kBox = 0x100000, kData = 0x110000, kHash = 0x120000;

struct Image {
  std::map<uint64_t, std::vector<uint8_t>> regions;
  template <class T> void put(uint64_t at, T v) {
    auto r = --regions.upper_bound(at);
    assert(at >= r->first && at + sizeof v <= r->first + r->second.size());
    std::memcpy(r->second.data() + (at - r->first), &v, sizeof v);
  }
  bool read(uint64_t at, void *out, size_t n) const {
    auto r = regions.upper_bound(at);
    if (r == regions.begin())
      return false;
    --r;
    if (at + n > r->first + r->second.size())
      return false;
    std::memcpy(out, r->second.data() + (at - r->first), n);
    return true;
  }
  int done(int32_t id = kNestEnding, uint64_t container = kBox) const {
    return completed(container, id, [this](uint64_t at, void *out, size_t n) { return read(at, out, n); });
  }
};

// The container with ids in its set, each chained into its bucket the newest first, as the game's adds leave it.
Image image(const std::vector<int32_t> &ids, int32_t size) {
  Image m;
  m.regions[kBox].assign(0x100, 0);
  m.regions[kData].assign(ids.size() * 0x28 + 0x28, 0);
  m.regions[kHash].assign(size_t(size) * 4, 0);
  std::vector<int32_t> heads(size_t(size), -1);
  for (size_t i = 0; i < ids.size(); ++i) {
    int32_t &head = heads[size_t(uint32_t(ids[i]) & uint32_t(size - 1))];
    m.put(kData + i * 0x28, ids[i]);
    m.put(kData + i * 0x28 + 0x20, head);
    head = int32_t(i);
  }
  m.put(kBox + 0x58, kData);
  m.put(kBox + 0x60, int32_t(ids.size()));
  m.put(kBox + 0xa0, size);
  if (size == 1) {
    m.put(kBox + 0x90, heads[0]);
  } else {
    m.put(kBox + 0x98, kHash);
    for (size_t i = 0; i < heads.size(); ++i)
      m.put(kHash + i * 4, heads[i]);
  }
  return m;
}
} // namespace

int main() {
  static_assert(kNestEnding == 10144 && kContainer == 0x2670);
  static_assert(kKillCount == 5 && kKills[0] == 900124 && kKills[1] == 900125 && kKills[2] == 900138 &&
                kKills[3] == 900130 && kKills[4] == 900131);
  // The kill achievements as bits, each found on its own; one unread makes all unread.
  {
    const auto kill = [](const Image &m) {
      return kills(kBox, [&m](uint64_t at, void *out, size_t n) { return m.read(at, out, n); });
    };
    assert(kill(image({}, 1)) == 0 && kill(image({900138, 10144}, 4)) == 0b100);
    assert(kill(image({900124, 900125, 900138}, 8)) == 0b111 && kill(image({900130, 900131}, 4)) == 0b11000 && kill(image({900125}, 1)) == 0b010);
    Image m = image({900124, 5}, 4);
    m.put(kBox + 0xa0, int32_t(3));
    assert(kill(m) == -1);
  }
  // Empty: never made, or every element freed again.
  assert(image({}, 1).done() == 0);
  Image m = image({10144, 1}, 4);
  m.put(kBox + 0x8c, int32_t(2));
  assert(m.done() == 0);
  // The same container filled later (the game refills it after a load): 0, then 1 at the next read.
  m = image({}, 1);
  assert(m.done() == 0);
  m.put(kData, kNestEnding);
  m.put(kData + 0x20, int32_t(-1));
  m.put(kBox + 0x60, int32_t(1));
  m.put(kBox + 0x90, int32_t(0));
  assert(m.done() == 1);
  // The hash inline: found at the end of the chain, at its head, and absent.
  assert(image({10144, 5, 6}, 1).done() == 1 && image({5, 6, 10144}, 1).done() == 1);
  assert(image({5, 6}, 1).done() == 0);
  // The hash on the heap: 10144, 10148 and 4 share a bucket of 4.
  m = image({10144, 10148, 4, 7, 9}, 4);
  assert(m.done() == 1 && m.done(4) == 1 && m.done(7) == 1);
  assert(m.done(8) == 0 && m.done(10) == 0);
  // A chain that loops, and one that leaves the array.
  m = image({10148, 4, 7}, 4);
  assert(m.done() == 0);
  m.put(kData + 0x20, int32_t(1));
  assert(m.done() == -1);
  for (int32_t next : {3, -2, 1 << 30}) {
    m.put(kData + 0x20, next);
    assert(m.done() == -1);
  }
  // A bad size, an inline hash of more than one bucket, a bad count, bad pointers.
  for (int32_t size : {0, -4, 3, 1 << 21}) {
    m = image({10144, 5}, 4);
    m.put(kBox + 0xa0, size);
    assert(m.done() == -1);
  }
  m = image({10144, 5}, 4);
  m.put(kBox + 0x98, uint64_t(0));
  assert(m.done() == -1);
  for (int32_t count : {-1, 1 << 21}) {
    m = image({10144, 5}, 4);
    m.put(kBox + 0x60, count);
    assert(m.done() == -1);
  }
  m = image({10144, 5}, 4);
  m.put(kBox + 0x8c, int32_t(3)); // More free than there are.
  assert(m.done() == -1);
  for (uint64_t at : {kBox + 0x58, kBox + 0x98})
    for (uint64_t p : {uint64_t(0x7), uint64_t(0x110004), uint64_t(0x900000)}) {
      m = image({10144, 5}, 4);
      m.put(at, p);
      assert(m.done() == -1);
    }
  assert(m.done(kNestEnding, 0) == -1 && m.done(kNestEnding, 0x900000) == -1);
  std::puts("ending_test ok");
}
