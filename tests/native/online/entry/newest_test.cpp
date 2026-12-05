// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// The newest save of SB's list (online/entry/newest.h): 0x141cf3750's pick (the larger of each entry's two times, a
// later entry only when strictly newer, the slot field and not the list index) and the newestsave= line over a fake
// memory image at a relocated base, with each failed read and each implausible list.
#include "online/entry/newest.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <map>
#include <string>
#include <vector>

using namespace coop::entry;

namespace {
constexpr uint64_t kBase = 0x7ff600000000, kAt = kBase + (kClient - coop::game::kImageBase);
constexpr uint64_t kObject = 0x1f2a4c30000, kData = 0x1f2a5000000;

struct Image {
  std::map<uint64_t, std::vector<uint8_t>> regions;
  int reads = 0;
  void put(uint64_t at, const void *p, size_t n) {
    auto &r = regions[at];
    r.assign(static_cast<const uint8_t *>(p), static_cast<const uint8_t *>(p) + n);
  }
  bool read(uint64_t at, void *out, size_t n) {
    ++reads;
    auto r = regions.upper_bound(at);
    if (r == regions.begin())
      return false;
    --r;
    if (at + n > r->first + r->second.size())
      return false;
    std::memcpy(out, r->second.data() + (at - r->first), n);
    return true;
  }
  std::string line() {
    reads = 0;
    return coop::entry::line(kBase, [this](uint64_t at, void *out, size_t n) { return read(at, out, n); });
  }
};

struct Fake {
  int32_t slot;
  int64_t a, b;
};

// The client at kObject with its list at kData: count entries, max room, entered slot.
Image client(const std::vector<Fake> &list, int32_t entered, int32_t max = -1, uint64_t data = kData) {
  Image m;
  m.put(kAt, &kObject, 8);
  std::vector<uint8_t> c(0xb00, 0);
  const int32_t count = int32_t(list.size());
  if (max < 0)
    max = count;
  std::memcpy(c.data() + kList, &data, 8);
  std::memcpy(c.data() + kList + 8, &count, 4);
  std::memcpy(c.data() + kList + 12, &max, 4);
  std::memcpy(c.data() + kEntered, &entered, 4);
  m.put(kObject, c.data(), c.size());
  std::vector<uint8_t> d(list.size() * kEntrySize, 0xcd);
  for (size_t i = 0; i < list.size(); ++i) {
    std::memcpy(d.data() + i * kEntrySize + kSlot, &list[i].slot, 4);
    std::memcpy(d.data() + i * kEntrySize + kTimeA, &list[i].a, 8);
    std::memcpy(d.data() + i * kEntrySize + kTimeB, &list[i].b, 8);
  }
  if (!d.empty())
    m.put(data, d.data(), d.size());
  return m;
}
} // namespace

int main() {
  // The pick alone.
  assert(newest(nullptr, 0) == -1);
  const Entry one[] = {{3, 10}};
  assert(newest(one, 1) == 0);
  const Entry tie[] = {{0, 50}, {1, 50}, {2, 49}};
  assert(newest(tie, 3) == 0); // A later entry with the same time does not win.
  const Entry later[] = {{0, 50}, {1, 49}, {2, 51}};
  assert(newest(later, 3) == 2);
  const Entry negative[] = {{0, -5}, {1, -2}};
  assert(newest(negative, 2) == 1); // Signed times, as 0x141cf3750 compares them.

  // The line: the second time counts when it is the larger, the slot field names the save, not the list index.
  {
    Image m = client({{0, 100, 0}, {4, 10, 300}, {2, 200, 250}}, 4);
    const std::string s = m.line();
    assert(s == "newestsave=4 count=3 entered=4 list=0@100,4@300,2@250");
    assert(m.reads == 4);
  }
  {
    Image m = client({{1, 500, 400}, {3, 500, 0}}, 3);
    assert(m.line() == "newestsave=1 count=2 entered=3 list=1@500,3@500"); // The tie keeps the first.
  }
  {
    Image m = client({}, -1, 0, 0);
    assert(m.line() == "newestsave=none count=0 entered=-1 list=");
  }

  // Every failure says why and reads no further.
  {
    Image m;
    assert(m.line() == "newestsave=? the client pointer is unreadable" && m.reads == 1);
    const uint64_t zero = 0;
    m.put(kAt, &zero, 8);
    assert(m.line() == "newestsave=? no client yet" && m.reads == 1);
    const uint64_t odd = kObject + 3;
    m.put(kAt, &odd, 8);
    assert(m.line() == "newestsave=? the client pointer is implausible");
    m.put(kAt, &kObject, 8);
    assert(m.line() == "newestsave=? the client is unreadable");
  }
  {
    Image m = client(std::vector<Fake>(17, Fake{0, 1, 1}), 0);
    assert(m.line() == "newestsave=? the list is implausible (count 17)");
  }
  {
    Image m = client({{0, 1, 1}, {1, 2, 2}}, 0, 1); // count over max.
    assert(m.line() == "newestsave=? the list is implausible (count 2)");
  }
  {
    Image m = client({{0, 1, 1}}, 0, -1, kData + 4); // Data not 8-aligned.
    assert(m.line() == "newestsave=? the list is implausible (count 1)");
  }
  {
    Image m = client({{0, 1, 1}, {1, 2, 2}}, 0);
    m.regions[kData].resize(kEntrySize); // The second entry is not mapped.
    assert(m.line() == "newestsave=? the list is unreadable");
  }
  std::puts("newest_test ok");
}
