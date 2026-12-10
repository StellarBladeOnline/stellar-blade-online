// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SP's show events (online/modes/sp/show.h) on the build machine: the five SP tags and nothing else, the custom text
// kept or "None", the queue (order, a full queue drops and counts, clear), the line Lua reads and the byte pipe that
// hands it over (each byte of each line, then 0), threads pushing while one takes, SP's ask for the senders, the status
// line and the hook bytes.
#include "online/modes/sp/show.h"

#include <cassert>
#include <cstdio>
#include <string>
#include <thread>
#include <vector>

using namespace sbo::spshow;

namespace {
Event make(uint64_t actor, Kind k, const char *custom) {
  Event e;
  e.actor = actor, e.kind = k;
  set_custom(e, custom);
  return e;
}
// Every line the pipe hands out until its first 0, as Lua's drain reads them.
std::vector<std::string> drain(Pipe &p, Queue &q) {
  std::vector<std::string> lines;
  std::string cur;
  for (int guard = 0; guard < 100000; ++guard) {
    const int b = p.next([&q](Event &e) { return q.take(e); });
    if (!b)
      break;
    assert(b > 0 && b < 128);
    cur += char(b);
    if (b == 10)
      lines.push_back(cur), cur.clear();
  }
  assert(cur.empty());
  return lines;
}
} // namespace

int main() {
  // The tags: SP's five, exact case; every other tag none.
  assert(kind_of("SP_WavePhase") == Kind::wave_phase);
  assert(kind_of("SP_MobAlive") == Kind::mob_alive);
  assert(kind_of("SP_MobDead") == Kind::mob_dead);
  assert(kind_of("SP_TachyDown") == Kind::tachy_down);
  assert(kind_of("SP_TachyUp") == Kind::tachy_up);
  for (const char *other : {"Slope", "SP_Phase_c02", "sp_mobalive", "SP_MobAlive_1", "", "None"})
    assert(kind_of(other) == Kind::none);
  for (Kind k : {Kind::wave_phase, Kind::mob_alive, Kind::mob_dead, Kind::tachy_down, Kind::tachy_up})
    assert(kind_of(word(k)) == k);

  // The custom text: kept as given, else None.
  assert(std::string(make(1, Kind::wave_phase, "c05").custom) == "c05");
  assert(std::string(make(1, Kind::wave_phase, "").custom) == "None");
  assert(std::string(make(1, Kind::wave_phase, "a b").custom) == "None");
  assert(std::string(make(1, Kind::wave_phase, "a\nb").custom) == "None");
  assert(std::string(make(1, Kind::wave_phase, std::string(kCustomChars, 'x').c_str()).custom) ==
         std::string(kCustomChars, 'x'));
  assert(std::string(make(1, Kind::wave_phase, std::string(kCustomChars + 1, 'x').c_str()).custom) == "None");

  // The line.
  assert(line(make(1234567890123ull, Kind::mob_alive, "None")) == "SP_MobAlive 1234567890123 None\n");
  assert(line(make(7, Kind::wave_phase, "s12")) == "SP_WavePhase 7 s12\n");

  // The queue: order kept, a full queue drops and counts, clear empties it.
  {
    Queue q;
    Event e;
    assert(!q.take(e));
    for (size_t i = 0; i < kSlots; ++i)
      assert(q.push(make(i + 1, Kind::mob_dead, "None")));
    assert(!q.push(make(999, Kind::mob_dead, "None")));
    assert(q.dropped() == 1 && q.pushed() == kSlots);
    for (size_t i = 0; i < kSlots; ++i)
      assert(q.take(e) && e.actor == i + 1);
    assert(!q.take(e));
    assert(q.push(make(5, Kind::tachy_up, "None")));
    q.clear();
    assert(!q.take(e));
  }

  // The pipe: each line byte by byte, lines in order, then 0; a later push is read at the next call.
  {
    Queue q;
    Pipe p;
    assert(p.next([&q](Event &e) { return q.take(e); }) == 0);
    q.push(make(11, Kind::mob_alive, "None"));
    q.push(make(22, Kind::wave_phase, "c03"));
    const std::vector<std::string> lines = drain(p, q);
    assert(lines.size() == 2);
    assert(lines[0] == "SP_MobAlive 11 None\n" && lines[1] == "SP_WavePhase 22 c03\n");
    assert(p.next([&q](Event &e) { return q.take(e); }) == 0);
    q.push(make(33, Kind::tachy_down, "None"));
    assert(drain(p, q) == std::vector<std::string>{"SP_TachyDown 33 None\n"});
  }

  // Threads push while the game thread drains: every event arrives once, in each thread's order.
  {
    Queue q;
    Pipe p;
    constexpr int kThreads = 4, kEach = 200;
    std::vector<std::thread> pushers;
    for (int t = 0; t < kThreads; ++t)
      pushers.emplace_back([&q, t] {
        for (int i = 0; i < kEach;)
          if (q.push(make(uint64_t(t) * 1000 + i, Kind::mob_dead, "None")))
            ++i;
      });
    std::vector<std::string> got;
    while (got.size() < size_t(kThreads * kEach)) {
      const std::vector<std::string> more = drain(p, q);
      got.insert(got.end(), more.begin(), more.end());
    }
    for (auto &t : pushers)
      t.join();
    int last[kThreads] = {-1, -1, -1, -1};
    for (const std::string &l : got) {
      const std::string head = "SP_MobDead ", tail = " None\n";
      assert(l.compare(0, head.size(), head) == 0 && l.size() > head.size() + tail.size() &&
             l.compare(l.size() - tail.size(), tail.size(), tail) == 0);
      const unsigned long long a = std::stoull(l.substr(head.size(), l.size() - head.size() - tail.size()));
      const int t = int(a / 1000), i = int(a % 1000);
      assert(t >= 0 && t < kThreads && i == last[t] + 1);
      last[t] = i;
    }
    for (int t = 0; t < kThreads; ++t)
      assert(last[t] == kEach - 1);
  }

  // SP's ask: none at the start; after an ask the senders are wanted for kAskFrames of sbo_tick's frames, then not
  // until the next ask. The count never wraps back into an ask.
  {
    Ask a;
    assert(!a.asking() && !a.frame() && !a.asking());
    a.asked();
    assert(a.asking());
    for (uint32_t i = 0; i < kAskFrames; ++i)
      assert(a.frame() && a.asking());
    assert(!a.frame() && !a.asking());
    for (int i = 0; i < 100000; ++i)
      assert(!a.frame());
    a.asked();
    assert(a.frame());
    // Asked at each frame (SP's host runs): wanted at every frame.
    for (int i = 0; i < 1000; ++i) {
      a.asked();
      assert(a.frame());
    }
  }

  // The status line.
  assert(status_line(State::in, 12, 0) == "spshow=in queued=12 dropped=0");
  assert(status_line(State::fault, 0, 3) == "spshow=fault queued=0 dropped=3");
  assert(std::string(state_word(State::waiting)) == "waiting" && std::string(state_word(State::off)) == "off" &&
         std::string(state_word(State::refused)) == "refused" && std::string(state_word(State::idle)) == "idle");

  // The hooks: 12 bytes replaced, every whole instruction of them compared. The pipe's byte range fits Lua's
  // argument count.
  static_assert(kPatchBytes == 12 && sizeof kSendPrologue >= kPatchBytes && sizeof kCharacterPrologue >= kPatchBytes);
  assert(kSendPrologue[0] == 0x48 && kCharacterPrologue[0] == 0x48);
  static_assert(kPipeArgs == 127, "every ASCII byte of a line is a result count of at most 127");

  std::printf("show_test ok\n");
  return 0;
}
