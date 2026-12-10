// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SP's show events (online/modes/sp/show.h) on the build machine: the five SP tags and nothing else, the custom text
// kept or "None", the queue of the senders' raw FNames (order, a full queue drops and counts, clear), their text read
// when the game thread takes them (SP's five kept, every other or unreadable tag left), the line Lua reads and the byte
// pipe that hands it over (each byte of each line, then 0), threads pushing while one takes, SP's ask for the senders,
// the status line and the hook bytes.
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
// A fake FName pool: each name an id (comparison index 10 + its place here, number 0), its text read as pilot::fname
// would give it. An id not listed cannot be read.
const std::vector<std::string> kNames = {"SP_WavePhase", "SP_MobAlive", "SP_MobDead", "SP_TachyDown",
                                         "SP_TachyUp",   "None",        "c05",        "c03",
                                         "Slope",        "Start",       "a b",        "SP_MobAlive_0"};
uint64_t id(const std::string &text) {
  for (size_t i = 0; i < kNames.size(); ++i)
    if (kNames[i] == text)
      return 10 + i;
  return 0;
}
size_t reads = 0; // The texts read, each a read of the pool.
bool text(uint64_t name, char *out, size_t cap, size_t &n) {
  ++reads;
  n = 0;
  if (name < 10 || name - 10 >= kNames.size() || kNames[name - 10].size() >= cap)
    return false;
  const std::string &t = kNames[name - 10];
  t.copy(out, t.size());
  out[t.size()] = 0;
  n = t.size();
  return true;
}
Sent sent(uint64_t actor, const char *tag, const char *custom) { return Sent{actor, id(tag), id(custom)}; }
// Every line the pipe hands out until its first 0, as Lua's drain reads them.
std::vector<std::string> drain(Pipe &p, Queue &q) {
  std::vector<std::string> lines;
  std::string cur;
  for (int guard = 0; guard < 100000; ++guard) {
    const int b = p.next([&q](Event &e) { return take_event(q, text, e); });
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

  // The queue: the senders' values as they gave them, order kept, a full queue drops and counts, clear empties it.
  {
    Queue q;
    Sent e;
    assert(!q.take(e));
    for (size_t i = 0; i < kSlots; ++i)
      assert(q.push(Sent{i + 1, 0x0000000500001234ull + i, 0x0000000700000042ull}));
    assert(!q.push(Sent{999, 1, 1}));
    assert(q.dropped() == 1 && q.pushed() == kSlots);
    for (size_t i = 0; i < kSlots; ++i)
      assert(q.take(e) && e.actor == i + 1 && e.tag == 0x0000000500001234ull + i && e.custom == 0x0000000700000042ull);
    assert(!q.take(e));
    assert(q.push(sent(5, "SP_TachyUp", "None")));
    q.clear();
    assert(!q.take(e));
  }

  // The game thread's take: the FNames' text read there, SP's five kept with their actor and custom text, every other
  // tag and an unreadable one taken and left; an unreadable or bad custom name reads None. No read while none waits.
  {
    Queue q;
    Event e;
    reads = 0;
    assert(!take_event(q, text, e) && reads == 0);
    q.push(sent(1, "Slope", "Start"));
    q.push(Sent{2, 9999, id("c05")});
    q.push(sent(3, "SP_WavePhase", "c05"));
    q.push(sent(4, "SP_MobAlive", "None"));
    q.push(Sent{5, id("SP_TachyDown"), 9999});
    q.push(sent(6, "SP_MobDead", "a b"));
    q.push(Sent{7, id("SP_TachyUp"), 9999});
    q.push(sent(9, "SP_MobAlive_0", "None"));
    q.push(sent(8, "Start", "None"));
    assert(take_event(q, text, e) && e.actor == 3 && e.kind == Kind::wave_phase && std::string(e.custom) == "c05");
    assert(take_event(q, text, e) && e.actor == 4 && e.kind == Kind::mob_alive && std::string(e.custom) == "None");
    assert(take_event(q, text, e) && e.actor == 5 && e.kind == Kind::tachy_down && std::string(e.custom) == "None");
    assert(take_event(q, text, e) && e.actor == 6 && e.kind == Kind::mob_dead && std::string(e.custom) == "None");
    assert(take_event(q, text, e) && e.actor == 7 && e.kind == Kind::tachy_up && std::string(e.custom) == "None");
    assert(!take_event(q, text, e));
    Sent left;
    assert(!q.take(left));
  }

  // The pipe: each line byte by byte, lines in order, then 0; a later push is read at the next call; other tags never
  // make a line.
  {
    Queue q;
    Pipe p;
    assert(p.next([&q](Event &e) { return take_event(q, text, e); }) == 0);
    q.push(sent(11, "SP_MobAlive", "None"));
    q.push(sent(12, "Slope", "Start"));
    q.push(sent(22, "SP_WavePhase", "c03"));
    const std::vector<std::string> lines = drain(p, q);
    assert(lines.size() == 2);
    assert(lines[0] == "SP_MobAlive 11 None\n" && lines[1] == "SP_WavePhase 22 c03\n");
    assert(p.next([&q](Event &e) { return take_event(q, text, e); }) == 0);
    q.push(sent(33, "SP_TachyDown", "None"));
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
          if (q.push(sent(uint64_t(t) * 1000 + i, "SP_MobDead", "None")))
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
