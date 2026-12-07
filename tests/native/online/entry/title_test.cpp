// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Online flow's title stage (online/entry/title.h) on the build machine: the tag-Load blacks of a fake auto list
// (their FGuids, their lift), a widget found by FGuid among the loading controller's elements, the kept tip counts;
// the title studio entered only at state 2, its exit only once the view switch is done, the finalizer seen, a map
// change repaired once (never while the map loads), sbo off, the fault latch; the UI manager read at title.h's offsets
// inside its 0x588 bytes, never at a name of the glue's namespace; the camera fade line and the world settings' env
// line of the creator's probe.
#include "online/entry/title.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <vector>

using namespace sbo::title;

namespace {
void black(std::vector<uint8_t> &list, int i, const Guid &g, uint8_t tag, float life) {
  uint8_t *e = list.data() + size_t(i) * kEntry;
  std::memcpy(e, &g, sizeof g);
  std::memcpy(e + kLife, &life, sizeof life);
  e[kTag] = tag;
}
float life_of(const std::vector<uint8_t> &list, int i) {
  float f;
  std::memcpy(&f, list.data() + size_t(i) * kEntry + kLife, sizeof f);
  return f;
}

void test_blacks() {
  std::vector<uint8_t> list(3 * kEntry, 0);
  black(list, 0, {1, 2, 3, 4}, kLoad, 30.0f);
  black(list, 1, {5, 6, 7, 8}, 0, 30.0f); // SB's own black, tag None: never ours.
  black(list, 2, {9, 9, 9, 9}, kLoad, 30.0f);
  Guid out[4];
  assert(loads(list.data(), 3, out, 4) == 2);
  assert((out[0] == Guid{1, 2, 3, 4}) && (out[1] == Guid{9, 9, 9, 9}));
  assert(loads(list.data(), 3, out, 1) == 1);
  assert(loads(list.data(), -1, out, 4) == -1 && loads(list.data(), kMaxEntries + 1, out, 4) == -1);
  assert(lift(list.data(), 3) == 2);
  assert(life_of(list, 0) == 0.0f && life_of(list, 1) == 30.0f && life_of(list, 2) == 0.0f);
  assert(lift(list.data(), kMaxEntries + 1) == -1);
}

void test_widgets() {
  std::vector<uint8_t> elements(3 * kWidgetEntry, 0);
  const Guid a{1, 2, 3, 4}, b{5, 6, 7, 8};
  std::memcpy(elements.data() + kWidgetEntry, &a, sizeof a);
  std::memcpy(elements.data() + 2 * kWidgetEntry, &b, sizeof b);
  assert(widget_of(elements.data(), 3, a) == 1 && widget_of(elements.data(), 3, b) == 2);
  assert(widget_of(elements.data(), 3, Guid{7, 7, 7, 7}) == -1);
  assert(widget_of(elements.data(), 2, b) == -1); // Past the count: not read.
  assert(widget_of(elements.data(), kMaxWidgets + 1, a) == -1);
  Quiet q;
  assert(q.keep(a, 12) && !q.keep(a, 0)); // A black's count is kept once: the second would keep our 0.
  assert(q.find(a) == 0 && q.count[0] == 12 && q.find(b) == -1);
  for (uint32_t i = 0; i < Quiet::kMax - 1; ++i)
    assert(q.keep(Guid{i + 100, 0, 0, 0}, 1));
  assert(!q.keep(b, 1)); // Full.
  q.clear();
  assert(q.n == 0 && q.find(a) == -1);
}

// SB's side: the world and the studio's fields, what enter and exit do to them.
struct Fake {
  uintptr_t world_value = 0x1000;
  Studio studio{true, kIdle, 0};
  int enters = 0, exits = 0, hlods = 0, scans = 0;
  uintptr_t world() { return world_value; }
  Studio look() { return studio; }
  void enter() {
    ++enters;
    assert(studio.state == kIdle);
    studio.state = kEntered, studio.remain = 2;
  }
  void exit() {
    ++exits;
    assert(studio.state == kEntered && studio.remain == 0);
    studio.state = kLeaving;
  }
  void hlod() { ++hlods; }
  void scan() { ++scans; }
};

void test_stage() {
  Fake f;
  Stage s;
  assert(s.state(f) == Answer::idle && s.leave(f) == Answer::idle);
  f.studio.found = false;
  assert(s.enter(f, false) == Answer::missing && f.enters == 0);
  f.studio = {true, kLeaving, 0};
  assert(s.enter(f, false) == Answer::busy && f.enters == 0);
  f.studio = {true, kIdle, 0};
  assert(s.enter(f, true) == Answer::off && f.enters == 0); // Coop off.
  assert(s.enter(f, false) == Answer::entering && f.enters == 1 && s.holding());
  assert(s.enter(f, false) == Answer::entering && f.enters == 1); // Never twice.
  assert(s.state(f) == Answer::entering);
  assert(s.leave(f) == Answer::wait && f.exits == 0); // The view switch is not done.
  f.studio.remain = 0;
  assert(s.state(f) == Answer::on && s.enter(f, false) == Answer::on);
  assert(s.leave(f) == Answer::leaving && f.exits == 1);
  assert(s.leave(f) == Answer::leaving && f.exits == 1);
  assert(s.enter(f, false) == Answer::busy);
  f.studio.state = kIdle; // The finalizer ran.
  assert(s.state(f) == Answer::idle && !s.holding());
  assert(f.hlods == 0 && f.scans == 0 && s.repairs() == 0);
}

void test_map_change() {
  Fake f;
  Stage s;
  assert(s.enter(f, false) == Answer::entering);
  f.world_value = 0; // The map loads: nothing yet.
  f.studio.found = false;
  assert(s.state(f) == Answer::leaving && f.hlods == 0 && s.holding());
  assert(s.leave(f) == Answer::wait && f.exits == 0);
  f.world_value = 0x2000; // The new map, no studio in it.
  s.tick(f, false);
  assert(f.hlods == 1 && f.scans == 1 && s.repairs() == 1 && !s.holding());
  s.tick(f, false);
  assert(f.hlods == 1 && s.state(f) == Answer::missing);
  // Same world, the studio at state 2 while entered (it went and came back): a repair too.
  Fake g;
  Stage t;
  assert(t.enter(g, false) == Answer::entering);
  g.studio = {true, kIdle, 0};
  assert(t.state(g) == Answer::idle && g.hlods == 1 && t.repairs() == 1);
}

void test_sbo_off_and_fault() {
  Fake f;
  Stage s;
  assert(s.enter(f, false) == Answer::entering);
  s.tick(f, true); // Coop off while the view switch runs: waits.
  assert(f.exits == 0);
  f.studio.remain = 0;
  s.tick(f, true);
  assert(f.exits == 1);
  Fake g;
  Stage t;
  assert(t.enter(g, false) == Answer::entering);
  t.fault();
  assert(t.enter(g, false) == Answer::off && t.leave(g) == Answer::off && t.state(g) == Answer::off);
  assert(!t.holding());
  t.tick(g, false);
  assert(g.exits == 0 && g.hlods == 0);
}
} // namespace

// The glue's namespace has a kController of its own (the photo pause's controller getter): the UI manager's reads
// must keep title.h's offsets there. The fault of 0xc0000005 at m + 0x142321f00 came from that name.
namespace sbo::pose_like {
constexpr uint64_t kController = 0x142321ee0;
void test_manager_reads() {
  const uintptr_t m = 0x354b3400;
  assert(kController == 0x142321ee0);
  assert(sbo::title::auto_list_at(m) == m + 0x3b0 && sbo::title::auto_count_at(m) == m + 0x3b8);
  assert(sbo::title::widgets_at(m) == m + 0x2b0 && sbo::title::widget_count_at(m) == m + 0x2b8);
  for (const uintptr_t at : {sbo::title::auto_list_at(m), sbo::title::auto_count_at(m), sbo::title::widgets_at(m),
                             sbo::title::widget_count_at(m)})
    assert(at >= m && at + sizeof(int32_t) <= m + sbo::title::kUiManagerSize);
}
} // namespace sbo::pose_like

void put(std::vector<uint8_t> &b, size_t off, float f) { std::memcpy(b.data() + off, &f, sizeof f); }

void test_fade_line() {
  std::vector<uint8_t> pcm(kFadeCount + 8, 0), list(2 * kFadeEntry, 0);
  const uint32_t flags = kFadeOn | kFadeHold;
  std::memcpy(pcm.data() + kFadeFlags, &flags, sizeof flags);
  put(pcm, kFadeAmount, 1.0f), put(pcm, kFadeAlpha, 0.0f), put(pcm, kFadeAlpha + 4, 1.0f);
  put(list, kEntryAmount, 1.0f), put(list, kEntryFrom, 1.0f), put(list, kEntryLeft, 0.5f);
  const uint32_t hold = 3;
  std::memcpy(list.data() + kEntryFlags, &hold, sizeof hold);
  put(list, kFadeEntry + kEntryAmount, 0.25f);
  const std::string line = fade_line(pcm.data(), list.data(), 2);
  assert(line == "engine fade on hold amount 1.00 from 0.00 to 1.00 time 0.00 left 0.00; SB fades 2: amount 1.00 "
                 "from 1.00 to 0.00 delay 0.00 left 0.50 hold auto, "
                 "amount 0.25 from 0.00 to 0.00 delay 0.00 left 0.00");
  assert(fade_line(pcm.data(), nullptr, 1).find("SB fades not read (count 1)") != std::string::npos);
  assert(fade_line(pcm.data(), list.data(), kMaxFades + 1).find("not read") != std::string::npos);
  assert(fade_line(pcm.data(), nullptr, 0).find("SB fades 0") != std::string::npos);
  put(list, kEntryAmount, 3.0e38f); // A garbage float: cut, never past the buffer.
  assert(fade_line(pcm.data(), list.data(), 1).size() < 400);
  // The offsets read on build 26123051 (0x144470c50, 0x152c427b0).
  static_assert(kCamera == 0x360 && kFades == 0x2ab0 && kFadeCount == 0x2ab8 && kFadeEntry == 0x40);
  static_assert(kFadeFlags == 0x2a88 && kFadeAmount == 0x304 && kFadeAlpha == 0x29c0 && kFadeLeft == 0x29cc);
}

void test_env_line() {
  std::vector<uint8_t> ws(kEnvActive + 8, 0);
  assert(env_line(ws.data()) == "; env: forced 0, setting none, volumes 0, active 0");
  ws[kEnvForced] = 1, ws[kEnvActive] = 1;
  const uint64_t setting = 0x1000;
  const int32_t volumes = 3;
  std::memcpy(ws.data() + kEnvSetting, &setting, sizeof setting);
  std::memcpy(ws.data() + kEnvVolumes, &volumes, sizeof volumes);
  assert(env_line(ws.data()) == "; env: forced 1, setting set, volumes 3, active 1");
  assert(env_line(nullptr) == "; env: no world settings");
  // The offsets read on build 26123051 (0x14469c820, 0x142660980, 0x1446b00a0, 0x1446a36c0).
  static_assert(kLevel == 0x30 && kSettings == 0x268 && kEnvVolumes == 0x2e8 && kEnvForced == 0x2f0);
  static_assert(kEnvSetting == 0x2f8 && kEnvActive == 0x1420);
}

int main() {
  test_blacks();
  test_widgets();
  test_stage();
  test_map_change();
  test_sbo_off_and_fault();
  test_fade_line();
  test_env_line();
  sbo::pose_like::test_manager_reads();
  std::puts("title_test: ok");
  return 0;
}
