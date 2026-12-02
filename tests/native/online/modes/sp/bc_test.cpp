// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Spike, throwaway: coop sp bc's guards, stage map walk, arrival and return tests, None and usable tests, answer word,
// status line and list line (online/modes/sp/bc.h). Each guard has one case: reads that pass every guard, with that
// guard's field changed. The walk reads a fake memory made of byte arrays.
#include "online/modes/sp/bc.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <map>
#include <string>
#include <vector>

using namespace coop::spbc;

namespace {
constexpr uint32_t kNone = 0x1d; // NAME_None's index in these cases.
// In game and playing on slot 2, EVE there, the rows and the names made, nothing under way, not in a type-5 zone.
Reads clear() {
  Reads r;
  r.ready = r.sub = r.names = r.logic = true;
  r.rows_ready = 1, r.flow = kInGame, r.phase = kPlaying, r.slot = 2;
  return r;
}
// The same in the arena: the run on, a type-5 zone.
Reads arena() {
  Reads r = clear();
  r.run = 1, r.type5 = true;
  return r;
}
// A fake memory: regions of bytes at addresses; a read outside every region fails.
struct Memory {
  std::map<uint64_t, std::vector<uint8_t>> at;
  template <class T> void put(uint64_t where, T v) {
    for (auto &[start, bytes] : at)
      if (where >= start && where + sizeof v <= start + bytes.size()) {
        std::memcpy(bytes.data() + (where - start), &v, sizeof v);
        return;
      }
    assert(!"put outside every region");
  }
  bool read(uint64_t where, void *out, size_t n) const {
    for (const auto &[start, bytes] : at)
      if (where >= start && where + n <= start + bytes.size()) {
        std::memcpy(out, bytes.data() + (where - start), n);
        return true;
      }
    return false;
  }
};
constexpr uint64_t kMap = 0x100000, kData = 0x200000, kHeapBits = 0x300000, kRows = 0x400000;
// A map of count elements, all set unless cleared, with inline bits or heap bits.
Memory map_of(int32_t count, int32_t numbits, bool heap, std::vector<int> cleared = {}) {
  Memory m;
  m.at[kMap] = std::vector<uint8_t>(0x30);
  m.at[kData] = std::vector<uint8_t>(size_t(count) * kElement);
  m.at[kHeapBits] = std::vector<uint8_t>(64);
  m.at[kRows] = std::vector<uint8_t>(16);
  m.put<uint64_t>(kMap, kData);
  m.put<int32_t>(kMap + kMapNum, count);
  m.put<uint64_t>(kMap + kMapHeapBits, heap ? kHeapBits : 0);
  m.put<int32_t>(kMap + kMapNumBits, numbits);
  const uint64_t bits = heap ? kHeapBits : kMap + kMapInlineBits;
  for (int32_t i = 0; i < numbits; ++i) { // Inline bits hold 128 (+0x10..+0x20), the heap region 512.
    bool set = true;
    for (int c : cleared)
      set = set && c != i;
    if (set) {
      uint32_t word = 0;
      m.read(bits + uint64_t(i >> 5) * 4, &word, sizeof word);
      m.put<uint32_t>(bits + uint64_t(i >> 5) * 4, word | 1u << (i & 31));
    }
  }
  for (int32_t i = 0; i < count; ++i) {
    const uint64_t e = kData + uint64_t(i) * kElement;
    m.put<uint64_t>(e + kElemKey, 0x1000 + uint64_t(i));
    m.put<uint64_t>(e + kElemAlias, i % 2 ? 0x2000 + uint64_t(i) : kNone); // Odd: an alias; even: None.
    m.put<int32_t>(e + kElemRowCount, i % 3 == 0 ? 1 : 0);                 // Every third: one row.
    m.put<uint64_t>(e + kElemRows, kRows);
  }
  m.put<uint64_t>(kRows, 0x3000);
  return m;
}
size_t walk(const Memory &m, Stage *out, size_t cap, uint32_t &seen) {
  return walk_map([&m](uint64_t a, void *o, size_t n) { return m.read(a, o, n); }, kMap, kNone, out, cap, seen);
}
} // namespace

int main() {
  // The start's guards, in their order.
  assert(start_guard(clear(), false, true) == Why::none);
  assert(start_guard(clear(), true, true) == Why::pending);
  Reads r = clear();
  r.ready = false;
  assert(start_guard(r, false, true) == Why::client);
  r = clear(), r.names = false;
  assert(start_guard(r, false, true) == Why::names);
  r = clear(), r.sub = false;
  assert(start_guard(r, false, true) == Why::bcrows);
  r = clear(), r.rows_ready = 0;
  assert(start_guard(r, false, true) == Why::bcrows);
  r = clear(), r.rows_ready = 2;
  assert(start_guard(r, false, true) == Why::bcrows);
  r = clear(), r.slot = -1;
  assert(start_guard(r, false, true) == Why::slot);
  r = clear(), r.run = 1;
  assert(start_guard(r, false, true) == Why::run);
  r = clear(), r.retry = 1;
  assert(start_guard(r, false, true) == Why::retry);
  r = clear(), r.flow = 1;
  assert(start_guard(r, false, true) == Why::flow);
  r = clear(), r.flow = 0; // The title.
  assert(start_guard(r, false, true) == Why::flow);
  r = clear(), r.phase = 0xd;
  assert(start_guard(r, false, true) == Why::phase);
  r = clear(), r.warp = 1;
  assert(start_guard(r, false, true) == Why::warp);
  r = clear(), r.camp = 1;
  assert(start_guard(r, false, true) == Why::camp);
  r = clear(), r.reload = 1;
  assert(start_guard(r, false, true) == Why::reload);
  r = clear(), r.logic = false;
  assert(start_guard(r, false, true) == Why::logic);
  r = clear(), r.theater = true;
  assert(start_guard(r, false, true) == Why::theater);
  r = clear(), r.photo = true;
  assert(start_guard(r, false, true) == Why::photo);
  r = clear(), r.type5 = true;
  assert(start_plain_guard(r, false) == Why::none && start_guard(r, false, true) == Why::inzone);
  assert(start_guard(clear(), false, false) == Why::key);

  // The way back's guards: an accepted start, nothing pending, the same slot, in game and playing, the slot file as
  // the source, the run on, in a type-5 zone.
  assert(back_guard(arena(), true, false, 2) == Why::none);
  assert(back_guard(arena(), false, false, 2) == Why::nostart);
  assert(back_guard(arena(), true, true, 2) == Why::pending);
  r = arena(), r.ready = false;
  assert(back_guard(r, true, false, 2) == Why::client);
  assert(back_guard(arena(), true, false, 3) == Why::slot);
  r = arena(), r.slot = -1;
  assert(back_guard(r, true, false, -1) == Why::slot);
  r = arena(), r.flow = 1;
  assert(back_guard(r, true, false, 2) == Why::flow);
  r = arena(), r.phase = 0;
  assert(back_guard(r, true, false, 2) == Why::phase);
  r = arena(), r.warp = 1;
  assert(back_guard(r, true, false, 2) == Why::warp);
  r = arena(), r.camp = 1;
  assert(back_guard(r, true, false, 2) == Why::camp);
  r = arena(), r.reload = 1;
  assert(back_guard(r, true, false, 2) == Why::reload);
  r = arena(), r.logic = false;
  assert(back_guard(r, true, false, 2) == Why::logic);
  r = arena(), r.theater = true;
  assert(back_guard(r, true, false, 2) == Why::theater);
  r = arena(), r.photo = true;
  assert(back_guard(r, true, false, 2) == Why::photo);
  r = arena(), r.source = 1;
  assert(back_guard(r, true, false, 2) == Why::source);
  r = arena(), r.run = 0; // Right after the start on the story map, or after the game dropped the run.
  assert(back_guard(r, true, false, 2) == Why::notrun);
  r = arena(), r.type5 = false; // The warp queued, the arena not loaded yet.
  assert(back_plain_guard(r, true, false, 2) == Why::none && back_guard(r, true, false, 2) == Why::notarena);

  // None is NAME_None's index with number 0; a stage is usable with an alias or rows.
  assert(is_none(kNone, kNone) && !is_none(uint64_t(1) << 32 | kNone, kNone) && !is_none(0x42, kNone));
  assert(usable(0x42, 0, kNone) && usable(kNone, 1, kNone) && !usable(kNone, 0, kNone));
  assert(ptr_ok(0x10000) && !ptr_ok(0xfff8) && !ptr_ok(0x10004) && !ptr_ok(0x7fffffff0000));

  // The stage map's walk: inline bits, heap bits, a cleared bit, num and numbits apart, the cap, a bad pointer.
  Stage out[kMaxStages + 8];
  uint32_t seen = 0;
  Memory m = map_of(5, 5, false);
  size_t n = walk(m, out, kMaxStages, seen);
  assert(n == 5 && seen == 5 && out[0].key == 0x1000 && out[4].key == 0x1004);
  assert(out[0].rows == 1 && out[0].first == 0x3000 && out[0].ok);        // None alias, one row: usable.
  assert(out[1].alias == 0x2001 && out[1].rows == 0 && out[1].first == 0 && out[1].ok); // An alias: usable.
  assert(out[2].alias == kNone && out[2].rows == 0 && !out[2].ok);        // Neither: not usable.
  m = map_of(5, 5, true, {1, 3});
  n = walk(m, out, kMaxStages, seen);
  assert(n == 3 && seen == 3 && out[0].key == 0x1000 && out[1].key == 0x1002 && out[2].key == 0x1004);
  m = map_of(5, 3, false); // numbits below num: only the first three.
  n = walk(m, out, kMaxStages, seen);
  assert(n == 3 && seen == 3);
  m = map_of(70, 70, true); // More than the cap: counted, not kept.
  n = walk(m, out, kMaxStages, seen);
  assert(n == kMaxStages && seen == 70 && out[kMaxStages - 1].key == 0x1000 + kMaxStages - 1);
  m = map_of(5, 5, false);
  m.put<uint64_t>(kMap, 0x1234); // Data no pointer.
  assert(walk(m, out, kMaxStages, seen) == 0 && seen == 0);
  m = map_of(5, 5, true);
  m.put<uint64_t>(kMap + kMapHeapBits, 0x1234); // Heap bits no pointer.
  assert(walk(m, out, kMaxStages, seen) == 0);
  m = map_of(5, 5, false);
  m.put<int32_t>(kMap + kMapNum, 0);
  assert(walk(m, out, kMaxStages, seen) == 0);

  // The arrival and the way back.
  assert(!arrived(false, kInGame, kPlaying, true) && arrived(true, kInGame, kPlaying, true));
  assert(!arrived(true, 1, kPlaying, true) && !arrived(true, kInGame, 0, true) && !arrived(true, kInGame, kPlaying, false));
  assert(back_state(false, false, kInGame, kPlaying, true, 10) == Back::wait); // Reload not seen yet.
  assert(back_state(true, true, 1, 0, false, 10) == Back::wait);
  assert(back_state(true, false, kInGame, kPlaying, true, 10) == Back::done);
  assert(back_state(true, false, kInGame, kPlaying, false, 10) == Back::wait); // No EVE yet.
  assert(back_state(true, true, 1, 0, false, kBackMs + 1) == Back::late);
  assert(back_state(true, false, kInGame, kPlaying, true, kBackMs + 1) == Back::done);

  // The answer word keeps its three parts.
  Answer a;
  a.asks = 7, a.verb = Verb::back, a.why = Why::stuck;
  const Answer b = unpack(pack(a));
  assert(b.asks == 7 && b.verb == Verb::back && b.why == Why::stuck);
  assert(std::string(why_word(Why::stuck)) == "stuck" && std::string(why_word(Why::notarena)) == "notarena" &&
         std::string(verb_word(Verb::start)) == "start");

  // The status line: off, fault, a refusal, then a start, the arrival, a return and its before and after values.
  Snap s;
  Steps t;
  assert(status_line(0, false, "", s, t) == "spbc=off");
  a = Answer{};
  a.asks = 1, a.verb = Verb::list;
  assert(status_line(pack(a), true, "SB+0x1", s, t) == "spbc=fault asks=1 where=SB+0x1");
  a.asks = 2, a.verb = Verb::start, a.why = Why::key;
  std::string line = status_line(pack(a), false, "", s, t);
  assert(line.rfind("spbc=start asks=2 why=key key=- P=- D=- start=- arrived=0 type5arena=- dnow=- left=0", 0) == 0);
  assert(line.find(" back=") == line.npos);
  a.why = Why::none;
  t.key = "BC_Xion_Boss_Mann", t.preset = 0, t.d = 2, t.start = 1, t.type5 = 0;
  t.arrived = true, t.type5_arena = 1, t.d_now = 2;
  s.run = 1, s.step = 1, s.flow = 2, s.slot = 2, s.reload = 0, s.reload_step = 0;
  line = status_line(pack(a), false, "", s, t);
  assert(line.find(" key=BC_Xion_Boss_Mann P=0 D=2 start=1 arrived=1 type5arena=1 dnow=2 left=0 on=1 step=1 ") !=
         line.npos);
  assert(line.find(" flow=2 slot=2 reload=0/0 ") != line.npos && line.find(" type5=0") != line.npos);
  t.back = 1, t.slot_before = 2, t.alias_before = 0xab;
  assert(status_line(pack(a), false, "", s, t).find(" back=1 returned=wait slot=2/- D=2/- alias=ab/- ") !=
         std::string::npos);
  t.late = true;
  assert(status_line(pack(a), false, "", s, t).find(" returned=late ") != std::string::npos);
  t.late = false, t.returned = true, t.slot_after = 2, t.d_after = 1, t.alias_after = 0xcd;
  t.ng_before = 0, t.ng_after = 0, t.ngi_before = 1, t.ngi_after = 1, t.type5_after = 0;
  line = status_line(pack(a), false, "", s, t);
  assert(line.find(" back=1 returned=1 slot=2/2 D=2/1 alias=ab/cd a4=0/0 e4=1/1 type5after=0") != line.npos);
  t.late = true;
  assert(status_line(pack(a), false, "", s, t).find(" returned=late1 ") != std::string::npos);
  t.back = 0; // SB refused the reload: nothing is waited for.
  assert(status_line(pack(a), false, "", s, t).find(" back=0 returned=stuck ") != std::string::npos);
  t = Steps{}, t.left = true;
  assert(status_line(pack(a), false, "", s, t).find(" left=1 ") != std::string::npos);

  assert(list_line(3, "BC_Xion_Boss_Mann", "None", 2, "BC_Xion_Boss_Mann_01", true) ==
         "spbc list 3: BC_Xion_Boss_Mann alias=None rows=2 first=BC_Xion_Boss_Mann_01 usable=1");

  std::puts("spbc_test: ok");
  return 0;
}
