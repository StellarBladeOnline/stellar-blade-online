// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// fight/classes/burst/burst.h: when a Burst skill started, the commands' names and the burst= status line.
#include "fight/classes/burst/burst.h"
#include "rows/rows.h"

#include <cassert>
#include <cstring>

using namespace sbo::class_burst;

namespace {
constexpr uintptr_t kEve = 0x1000;
// One poll that reads left on BurstSkill 1, with a cooldown of 12 s. The other three are at rest.
struct One {
  Starts starts;
  uint64_t now = 5000;
  int read(float left, uint64_t ms = 16, float cooltime = 12.0f, uintptr_t eve = kEve) {
    Reads r;
    r.fill({0.0f, 1.0f});
    r[0] = {left, left == kNone ? 0.0f : cooltime};
    return starts.poll(now += ms, eve, r);
  }
};
} // namespace

int main() {
  for (const char *command : kCommands) { // SB's FName of "X_1" is "X" with the number 2, so burst_game.inc splits it.
    const sbo::lion::NameParts p = sbo::lion::split_number(command);
    assert(p.number == 2 && p.len == std::strlen(command) - 2);
  }
  {
    One s;
    assert(s.read(0) == 0 && s.read(12.0f) == 1); // A press: given once.
    assert(s.read(12.0f) == 0 && s.read(11.9f) == 0 && s.read(0.4f) == 0 && s.read(0) == 0);
    assert(s.read(12.0f) == 1); // The next press.
    assert(s.read(0) == 0 && s.read(10.9f, 1100) == 1); // A hitch right after the press.
    assert(s.read(0) == 0 && s.read(10.5f, 1500) == 1); // The longest one that counts.
  }
  {
    One s;
    assert(s.read(0) == 0 && s.read(8.0f) == 0); // An old cooldown came into view.
    assert(s.read(kNone) == 0 && s.read(7.5f) == 0);
  }
  {
    One s; // The rifle out and back at once, then ready, then pressed.
    assert(s.read(0) == 0 && s.read(12.0f) == 1 && s.read(kNone) == 0 && s.read(11.8f) == 0);
    assert(s.read(0) == 0 && s.read(kNone) == 0 && s.read(12.0f) == 1);
  }
  {
    One s; // EVE's own skill on the button for a moment, then ours again: another cooldown, not a start.
    assert(s.read(0) == 0 && s.read(12.0f) == 1);
    assert(s.read(0, 16, 1.0f) == 0 && s.read(11.5f) == 0 && s.read(11.4f) == 0);
  }
  {
    One s;
    assert(s.read(11.9f) == 0);                        // The first read.
    assert(s.read(0) == 0 && s.read(12.0f, 1501) == 0); // The first one after a pause.
    assert(s.read(0) == 0 && s.read(12.0f, 16, 12.0f, kEve + 8) == 0); // Another EVE.
    assert(s.read(0, 16, 12.0f, kEve + 8) == 0 && s.read(12.0f, 16, 12.0f, kEve + 8) == 1);
  }
  {
    One s; // A command first outside the stance: its first value is no start.
    assert(s.read(kNone) == 0 && s.read(12.0f) == 0);
  }
  {
    Starts s;
    Reads r;
    r.fill({0.0f, 8.0f});
    assert(s.poll(5000, kEve, r) == 0);
    r[1].left = r[3].left = 8.0f; // Two in one read.
    assert(s.poll(5016, kEve, r) == 2 && s.poll(5032, kEve, r) == 4 && s.poll(5048, kEve, r) == 0);
    r[1].left = r[3].left = 0;
    assert(s.poll(5064, kEve, r) == 0);
    r[1].left = r[3].left = 8.0f;
    assert(s.poll(5080, kEve, r) == 2 && s.poll(9000, kEve, r) == 0); // A pause forgets the second.
  }

  Shown shown;
  shown.gauge = 1100, shown.most = 1600, shown.open = true;
  shown.left = {11.94f, 0.0f, 0.04f, kNone};
  assert(line(State::on, 1000, shown) == "burst=1100/1600 open=1 cool=11.9,0.0,0.0,-");
  shown.gauge = 0, shown.open = false;
  shown.left.fill(kNone); // The rifle is out.
  assert(line(State::on, 0, shown) == "burst=0/1600 open=0 cool=-,-,-,-");
  assert(line(State::on, 1001, shown) == "burst=-"); // Lua did not poll.
  assert(line(State::fault, 0, shown) == "burst=fault" && line(State::off, 0, shown) == "burst=off");
  assert(health(State::on, 299, 1000) == " hp=299/1000" && health(State::on, 0, 1000) == " hp=0/1000");
  assert(health(State::fault, 299, 1000) == " hp=299/1000"); // The passives and Field dressing work on.
  assert(health(State::on, 0, 0).empty() && health(State::off, 299, 1000).empty());
  assert(is_open(1.0f) && is_open(2.0f) && !is_open(0.0f) && !is_open(0.9f)); // FUN_141a64f60's own test.
  return 0;
}
