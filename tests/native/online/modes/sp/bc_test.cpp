// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Spike, throwaway: coop sp bc's guards, None and usable tests, answer word, status line and list line
// (online/modes/sp/bc.h). Each guard has one case: reads that pass every guard, with that guard's field changed.
#include "online/modes/sp/bc.h"

#include <cassert>
#include <cstdio>
#include <string>

using namespace coop::spbc;

namespace {
constexpr uint32_t kNone = 0x1d; // NAME_None's index in these cases.
// In game on slot 2, the rows and the names made, nothing under way, not in a type-5 zone.
Reads clear() {
  Reads r;
  r.ready = r.sub = r.names = true;
  r.rows_ready = 1, r.flow = 2, r.slot = 2;
  return r;
}
} // namespace

int main() {
  // The start's guards, in their order.
  assert(start_guard(clear(), true) == Why::none);
  Reads r = clear();
  r.ready = false;
  assert(start_guard(r, true) == Why::client);
  r = clear(), r.names = false;
  assert(start_guard(r, true) == Why::names);
  r = clear(), r.sub = false;
  assert(start_guard(r, true) == Why::bcrows);
  r = clear(), r.rows_ready = 0;
  assert(start_guard(r, true) == Why::bcrows);
  r = clear(), r.flow = 1;
  assert(start_guard(r, true) == Why::flow);
  r = clear(), r.slot = -1;
  assert(start_guard(r, true) == Why::slot);
  r = clear(), r.run = 1;
  assert(start_guard(r, true) == Why::run);
  r = clear(), r.retry = 1;
  assert(start_guard(r, true) == Why::retry);
  r = clear(), r.reload = 1;
  assert(start_guard(r, true) == Why::reload);
  r = clear(), r.type5 = true;
  assert(start_guard(r, true) == Why::inzone);
  assert(start_guard(clear(), false) == Why::key);

  // The way back's guards: an accepted start first, then the same slot, no reload, the slot file as the source.
  Reads arena = clear();
  arena.run = 1, arena.type5 = true; // In the arena the run is on: back does not refuse it.
  assert(back_guard(arena, true, 2) == Why::none);
  assert(back_guard(arena, false, 2) == Why::nostart);
  r = arena, r.ready = false;
  assert(back_guard(r, true, 2) == Why::client);
  r = arena, r.flow = 1;
  assert(back_guard(r, true, 2) == Why::flow);
  assert(back_guard(arena, true, 3) == Why::slot);
  r = arena, r.slot = -1;
  assert(back_guard(r, true, -1) == Why::slot);
  r = arena, r.reload = 1;
  assert(back_guard(r, true, 2) == Why::reload);
  r = arena, r.source = 1;
  assert(back_guard(r, true, 2) == Why::source);

  // None is NAME_None's index with number 0; a stage is usable with an alias or rows.
  assert(is_none(kNone, kNone) && !is_none(uint64_t(1) << 32 | kNone, kNone) && !is_none(0x42, kNone));
  assert(usable(0x42, 0, kNone) && usable(kNone, 1, kNone) && !usable(kNone, 0, kNone));

  // The answer word keeps its three parts.
  Answer a;
  a.asks = 7, a.verb = Verb::back, a.why = Why::source;
  const Answer b = unpack(pack(a));
  assert(b.asks == 7 && b.verb == Verb::back && b.why == Why::source);
  assert(std::string(why_word(Why::game)) == "game" && std::string(verb_word(Verb::start)) == "start");

  // The status line: off, fault, a refusal, then a start and a return with its before and after values.
  Snap s;
  Steps t;
  assert(status_line(0, false, "", s, t) == "spbc=off");
  a = Answer{};
  a.asks = 1, a.verb = Verb::list;
  assert(status_line(pack(a), true, "SB+0x1", s, t) == "spbc=fault asks=1 where=SB+0x1");
  a.asks = 2, a.verb = Verb::start, a.why = Why::key;
  std::string line = status_line(pack(a), false, "", s, t);
  assert(line.rfind("spbc=start asks=2 why=key key=- P=- D=- start=-", 0) == 0 && line.find(" back=") == line.npos);
  a.why = Why::none;
  t.key = "BC_Xion_Boss_Mann", t.preset = 0, t.d = 2, t.start = 1, t.type5 = 0, t.d_now = 2;
  s.run = 1, s.step = 1, s.flow = 2, s.slot = 2;
  line = status_line(pack(a), false, "", s, t);
  assert(line.find(" key=BC_Xion_Boss_Mann P=0 D=2 start=1 on=1 step=1 ") != line.npos);
  assert(line.find(" flow=2 slot=2 reload=-/- ") != line.npos && line.find(" type5=0 dnow=2") != line.npos);
  t.back = 1, t.returned = true, t.slot_before = 2, t.slot_after = 2, t.d_after = 2, t.ng_before = 0, t.ng_after = 0;
  t.ngi_before = 1, t.ngi_after = 1, t.type5_after = 0;
  line = status_line(pack(a), false, "", s, t);
  assert(line.find(" back=1 returned=1 slot=2/2 D=2/2 a4=0/0 e4=1/1 type5after=0") != line.npos);
  t.timed_out = true;
  assert(status_line(pack(a), false, "", s, t).find(" returned=timeout ") != std::string::npos);

  assert(list_line(3, "BC_Xion_Boss_Mann", "None", 2, "BC_Xion_Boss_Mann_01", true) ==
         "spbc list 3: BC_Xion_Boss_Mann alias=None rows=2 first=BC_Xion_Boss_Mann_01 usable=1");

  std::puts("spbc_test: ok");
  return 0;
}
