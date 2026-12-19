// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The StellarBladeSetting guard (game/setting_guard.h), checked on the build machine over a fake memory: the alias set
// from every batch (rows/rows.h's item_aliases), point A's check of the equipped map, point B's check of the Boss
// Challenge diary, maps that do not read as SB's, the latch, the patch bytes and the log lines.
#include "game/setting_guard.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <map>
#include <string>

using namespace sbo::setting_guard;
namespace lion = sbo::lion;

namespace {
// Bytes by address; a read of any byte not written fails.
struct Memory {
  std::map<uint64_t, uint8_t> bytes;
  uint64_t next = 0x40000000; // Where the next element array or hash goes.
  uint64_t alloc(uint64_t n) {
    const uint64_t at = next;
    next += (n + 0xfff) & ~uint64_t(0xfff);
    return at;
  }
  template <class T> T get(uint64_t a) const {
    T v{};
    assert((*this)(a, &v, sizeof v));
    return v;
  }
  template <class T> void put(uint64_t a, T v) {
    uint8_t raw[sizeof v];
    std::memcpy(raw, &v, sizeof v);
    for (size_t k = 0; k < sizeof v; ++k)
      bytes[a + k] = raw[k];
  }
  bool operator()(uint64_t a, void *out, size_t n) const {
    auto *o = static_cast<uint8_t *>(out);
    for (size_t k = 0; k < n; ++k) {
      auto it = bytes.find(a + k);
      if (it == bytes.end())
        return false;
      o[k] = it->second;
    }
    return true;
  }
};

constexpr uint64_t kSboA = 0x0000000000001001, kSboB = 0x0000000200001002, kSbSuit = 0x0000000000000777,
                   kSbHair = 0x0000000000000778;
const uint64_t kNames[] = {kSboA, kSboB};

// A TSet header at set: its elements at data, count and free count, a hash of 4 buckets at a pointer.
void header(Memory &m, uint64_t set, uint64_t data, int32_t count, int32_t free, const int32_t (&b)[4]) {
  const uint64_t hash = m.alloc(16);
  m.put<uint64_t>(set, data);
  m.put<int32_t>(set + 8, count);
  m.put<int32_t>(set + 0x34, free);
  m.put<uint64_t>(set + 0x40, hash);
  m.put<int32_t>(set + 0x48, 4);
  for (int k = 0; k < 4; ++k)
    m.put<int32_t>(hash + 4 * k, b[k]);
}
// An item map at map holding (slot, alias) pairs, one bucket per slot & 3, chained in order.
void item_map(Memory &m, uint64_t map, std::initializer_list<std::pair<int32_t, uint64_t>> items) {
  const uint64_t data = m.alloc(0x160 * items.size());
  int32_t b[4] = {-1, -1, -1, -1}, last[4] = {-1, -1, -1, -1}, i = 0;
  for (const auto &[slot, alias] : items) {
    const uint64_t e = data + uint64_t(i) * 0x160;
    m.put<int32_t>(e, slot);
    m.put<uint64_t>(e + 0x28, alias);
    m.put<int32_t>(e + 0x158, -1);
    const int bucket = slot & 3;
    if (last[bucket] < 0)
      b[bucket] = i;
    else
      m.put<int32_t>(data + uint64_t(last[bucket]) * 0x160 + 0x158, i);
    last[bucket] = i++;
  }
  header(m, map, data, i, 0, b);
}
// An empty map (count equal to the free count).
void empty(Memory &m, uint64_t map) {
  m.put<int32_t>(map + 8, 0);
  m.put<int32_t>(map + 0x34, 0);
}

constexpr uint64_t kActor = 0x10000000, kClient = 0x20000000, kDiaryAt = kClient + 0x3b98;

// A diary with two presets (keys 0 and 3, each with its record's item map) and the three records, all clean.
Memory diary(uint64_t preset0 = kSbSuit, uint64_t r50 = kSbSuit, uint64_t r108 = kSbSuit, uint64_t r1c0 = kSbSuit) {
  Memory m;
  const uint64_t presets = m.alloc(2 * 0xc8);
  int32_t b[4] = {0, -1, -1, 1};
  header(m, kDiaryAt, presets, 2, 0, b);
  m.put<uint8_t>(presets, 0);
  m.put<int32_t>(presets + 0xc0, -1);
  m.put<uint8_t>(presets + 0xc8, 3);
  m.put<int32_t>(presets + 0xc8 + 0xc0, -1);
  item_map(m, presets + 8 + 8, {{1, kSbHair}, {2, preset0}});
  item_map(m, presets + 0xc8 + 8 + 8, {{1, kSbHair}});
  item_map(m, kDiaryAt + 0x50 + 8, {{5, r50}, {8, kSbHair}});
  item_map(m, kDiaryAt + 0x108 + 8, {{5, r108}});
  item_map(m, kDiaryAt + 0x1c0 + 8, {{5, r1c0}});
  return m;
}

void test_aliases() {
  // Two batches; the second one stands for a batch refused this run: the set names its items all the same.
  const lion::Row a[] = {{lion::Table::item, "SBOTeam_GothicRose", "BS_Yellow_Suit_Jacket", 1, 0, 0},
                         {lion::Table::character, "SBO_Lion", "Lion", 2, 0, 0},
                         {lion::Table::item, "BS_20", "BS_20", 0, 0, 0}}; // Shipped, patched in place: SB's own.
  const lion::Row b[] = {{lion::Table::item, "SP_LP_d1_a", nullptr, 3, 0, 0},
                         {lion::Table::item, "SBOChar_Lily_1", "BS_20", 4, 0, 0}};
  const lion::Batch one{"one", a, 3, nullptr}, two{"two", b, 2, nullptr};
  const lion::Batch *batches[] = {&one, &two};
  assert(lion::added_item(a[0]) && !lion::added_item(a[1]) && !lion::added_item(a[2]) && lion::added_item(b[0]));
  std::string made;
  const auto name = [&](const char *text, size_t len, uint32_t number) {
    made += std::string(text, len) + "#" + std::to_string(number) + " ";
    return uint64_t(len) | uint64_t(number) << 32;
  };
  uint64_t out[4] = {};
  assert(lion::item_aliases(batches, 2, name, out, 4) == 3);
  assert(made == "SBOTeam_GothicRose#0 SP_LP_d1_a#0 SBOChar_Lily#2 ");
  assert(out[0] == 18 && out[1] == 10 && out[2] == (12 | uint64_t(2) << 32));
  // Over the room: the count says so, nothing is written past it.
  uint64_t small[2] = {};
  made.clear();
  assert(lion::item_aliases(batches, 2, name, small, 2) == 3);
  assert(made == "SBOTeam_GothicRose#0 SP_LP_d1_a#0 ");
  // The refused batch's alias in a slot holds point A back like any other.
  Memory m;
  item_map(m, kActor + 0x3e8, {{5, kSbSuit}, {7, out[2]}});
  const Found f = copy_check(m, kActor, out, 3);
  assert(f.verdict == Verdict::held && f.alias == 2 && f.where == 0);
}

void test_copy() {
  // An SBO alias in slot 5, in slot 8 or in an ability slot holds point A back; SB's own aliases do not.
  for (const int32_t slot : {5, 8, 3}) {
    Memory m;
    item_map(m, kActor + 0x3e8, {{10, kSbHair}, {slot, kSboB}, {17, kSbSuit}});
    const Found f = copy_check(m, kActor, kNames, 2);
    assert(f.verdict == Verdict::held && f.alias == 1 && f.where == 0);
  }
  Memory m;
  item_map(m, kActor + 0x3e8, {{5, kSbSuit}, {8, kSbHair}, {1, kSbSuit}});
  assert(copy_check(m, kActor, kNames, 2).verdict == Verdict::clean);
  // The same name with another number is another FName.
  item_map(m, kActor + 0x3e8, {{5, kSboA | uint64_t(1) << 32}});
  assert(copy_check(m, kActor, kNames, 2).verdict == Verdict::clean);
  // RDX 0: SB's call runs unchanged, nothing read.
  Memory none;
  const Found f = copy_check(none, 0, kNames, 2);
  assert(f.verdict == Verdict::clean);
  Point p;
  assert(p.pass(f, false) && p.held == 0);
  // An empty map.
  Memory e;
  empty(e, kActor + 0x3e8);
  assert(copy_check(e, kActor, kNames, 2).verdict == Verdict::clean);
}

void test_gate() {
  // An SBO alias worn with a clean diary holds point A back.
  Memory m = diary();
  item_map(m, kActor + 0x3e8, {{5, kSboA}, {3, kSbSuit}});
  Found f = copy_gate(m, kDiaryAt, kActor, kNames, 2);
  assert(f.verdict == Verdict::held && f.alias == 0 && f.where == 0);
  // A diary that already holds one (the entry's copy): SB's copy runs, a retry dresses EVE from it.
  for (Memory d : {diary(kSboA), diary(kSbSuit, kSboB), diary(kSbSuit, kSbSuit, kSbSuit, kSboA)}) {
    item_map(d, kActor + 0x3e8, {{5, kSboA}, {3, kSbSuit}});
    assert(copy_gate(d, kDiaryAt, kActor, kNames, 2).verdict == Verdict::clean);
  }
  // Nothing worn: the diary is not read.
  Memory none;
  item_map(none, kActor + 0x3e8, {{5, kSbSuit}});
  assert(copy_gate(none, kDiaryAt, kActor, kNames, 2).verdict == Verdict::clean);
  // A diary the walk does not know turns the point off like any bad map.
  m.put<int32_t>(kDiaryAt + 0x50 + 8 + 0x48, 3);
  assert(copy_gate(m, kDiaryAt, kActor, kNames, 2).verdict == Verdict::bad);
}

void test_save() {
  Memory clean = diary();
  assert(save_check(clean, kClient, kNames, 2).verdict == Verdict::clean);
  struct Case {
    Memory m;
    int32_t where;
  } cases[] = {{diary(kSboA), 1}, {diary(kSbSuit, kSboA), 2}, {diary(kSbSuit, kSbSuit, kSboB), 3},
               {diary(kSbSuit, kSbSuit, kSbSuit, kSboA), 4}};
  for (Case &c : cases) {
    const Found f = save_check(c.m, kClient, kNames, 2);
    assert(f.verdict == Verdict::held && f.where == c.where);
  }
  // Empty records and an empty preset map are clean.
  Memory e;
  empty(e, kDiaryAt);
  for (size_t r : kRecords)
    empty(e, kDiaryAt + r + 8);
  assert(save_check(e, kClient, kNames, 2).verdict == Verdict::clean);
}

void test_bad() {
  // A hash size that is not a power of two.
  Memory m = diary();
  m.put<int32_t>(kDiaryAt + 0x50 + 8 + 0x48, 3);
  assert(save_check(m, kClient, kNames, 2).verdict == Verdict::bad);
  // A chain index out of range.
  Memory o;
  item_map(o, kActor + 0x3e8, {{5, kSbSuit}});
  o.put<int32_t>(o.get<uint64_t>(kActor + 0x3e8) + 0x158, 7);
  assert(copy_check(o, kActor, kNames, 2).verdict == Verdict::bad);
  // Fewer elements in the chains than the map holds: one is out of reach of the walk.
  Memory s;
  item_map(s, kActor + 0x3e8, {{5, kSbSuit}, {6, kSbSuit}});
  s.put<int32_t>(s.get<uint64_t>(kActor + 0x3e8 + 0x40) + 4 * 2, -1);
  assert(copy_check(s, kActor, kNames, 2).verdict == Verdict::bad);
  // A loop in a chain.
  Memory l;
  item_map(l, kActor + 0x3e8, {{5, kSbSuit}, {1, kSbSuit}});
  l.put<int32_t>(l.get<uint64_t>(kActor + 0x3e8) + 0x160 + 0x158, 0);
  assert(copy_check(l, kActor, kNames, 2).verdict == Verdict::bad);
  // A read that fails.
  Memory r;
  r.put<int32_t>(kActor + 0x3e8 + 8, 1);
  assert(copy_check(r, kActor, kNames, 2).verdict == Verdict::bad);
}

void test_point() {
  Point p;
  assert(p.pass(Found{}, false));
  assert(!p.pass(Found{Verdict::held, 1, 2}, false) && p.held == 1 && p.alias == 1 && p.where == 2);
  assert(!p.off);
  // A fault: SB's call runs and the point stays off for the run.
  assert(p.pass(Found{}, true) && p.off && p.faulted);
  assert(p.pass(Found{Verdict::held, 0, 0}, false) && p.held == 1);
  // A map the walk does not know: the same, with no fault.
  Point q;
  assert(q.pass(Found{Verdict::bad, -1, -1}, false) && q.off && !q.faulted);
}

void test_bytes() {
  uint8_t a[13], b[19];
  patch(a, sizeof a, 0x1122334455667788ull);
  const uint8_t want_a[13] = {0x48, 0xb8, 0x88, 0x77, 0x66, 0x55, 0x44, 0x33, 0x22, 0x11, 0xff, 0xe0, 0x90};
  assert(!std::memcmp(a, want_a, sizeof a));
  patch(b, sizeof b, 0x1122334455667788ull);
  assert(!std::memcmp(b, want_a, 12));
  for (size_t k = 12; k < 19; ++k)
    assert(b[k] == 0x90);
  // The prologue compare refuses other bytes.
  uint8_t copy[13];
  std::memcpy(copy, kDiaryCopyPrologue, sizeof copy);
  assert(pinned(copy, kDiaryCopyPrologue));
  copy[12] = 0x90;
  assert(!pinned(copy, kDiaryCopyPrologue));
  uint8_t save[19];
  std::memcpy(save, kBlockSavePrologue, sizeof save);
  assert(pinned(save, kBlockSavePrologue));
  save[0] = 0xe9; // Another mod's jump.
  assert(!pinned(save, kBlockSavePrologue));
  static_assert(sizeof kDiaryCopyPrologue == kDiaryCopyResume - kDiaryCopy);
  static_assert(sizeof kBlockSavePrologue == kBlockSaveResume - kBlockSave);
}

void test_lines() {
  assert(install_line(Install::on, Install::on, 25) ==
         "StellarBladeSetting guard: point A (FUN_141ab6e10) on, point B (FUN_141cf0210) on, 25 SBO aliases");
  const std::string refused = install_line(Install::bytes, Install::names, 0);
  assert(refused.find("not build 26123051's") != std::string::npos);
  assert(refused.find("the alias set was not made") != std::string::npos);
  assert(install_line(Install::write, Install::wait, 25).find("could not be written") != std::string::npos);
  assert(held_line('B', 3, "SBOChar_Lily_1", 2) ==
         "StellarBladeSetting guard: point B kept SB from writing the file 3 times this run, the last while the "
         "diary's +0x50 record held SBOChar_Lily_1");
  assert(held_line('A', 1, "SP_LP_d1_a", 0).find("1 time this run, the last while the equipped map held") !=
         std::string::npos);
}
} // namespace

int main() {
  test_aliases();
  test_copy();
  test_gate();
  test_save();
  test_bad();
  test_point();
  test_bytes();
  test_lines();
  std::puts("setting_guard_test: ok");
  return 0;
}
