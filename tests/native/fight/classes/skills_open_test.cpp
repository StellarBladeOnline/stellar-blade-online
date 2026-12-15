// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// fight.classes' copy of tests/native/closet/pause_open_test.cpp, on the Skills tab.
// The pause menu's open on its Skills page (fight/classes/skills_open.h), checked on the build machine (no Windows): the
// answer codes Lua reads, the plan for each state of the game and the pinned addresses of build 26123051.
#include "fight/classes/skills_open.h"

#include <cassert>
#include <cstdio>

using namespace sbo::skills_open;

int main() {
  // The codes sbo_class_open_skills hands Lua as its result count (fight/classes/wiring.lua).
  static_assert(int(Open::opened) == 1 && int(Open::shown) == 2 && int(Open::locked) == 3 && int(Open::off) == 4);
  // plan(logic, entry, current, lock, playing, pending, pending tab). No pause menu entry, the client playing, no
  // request waiting: SB's request is asked for.
  Plan p = plan(false, false, 0, 0, true, 0, kSkills);
  assert(p.step == Step::ask && p.answer == Open::opened);
  // A pause request already waiting (+0xc0 is 1, a second press before SB's UI tick) on Skills (+0xe0): nothing
  // asked, opened.
  p = plan(false, false, 0, 0, true, 1, kSkills);
  assert(p.step == Step::none && p.answer == Open::opened);
  // SB's own pause key waiting on another tab (its shortcut setting): the menu would open there, so locked.
  p = plan(false, false, 0, 0, true, 1, 0);
  assert(p.step == Step::none && p.answer == Open::locked);
  p = plan(false, false, 0, 0, true, 1, 3);
  assert(p.step == Step::none && p.answer == Open::locked);
  // Another request waiting, or not playing (a map change, the title screen): nothing.
  p = plan(false, false, 0, 0, true, 2, kSkills);
  assert(p.step == Step::none && p.answer == Open::locked);
  p = plan(false, false, 0, 0, false, 0, kSkills);
  assert(p.step == Step::none && p.answer == Open::locked);
  // A type 0x51 entry with no live logic (built or torn down): never asked, as SB's request would close that menu.
  p = plan(false, true, 0, 0, true, 0, kSkills);
  assert(p.step == Step::none && p.answer == Open::locked);
  p = plan(false, true, 0, 0, true, 1, kSkills);
  assert(p.step == Step::none && p.answer == Open::locked);
  // The pause menu open on Skills: nothing to do.
  p = plan(true, true, kSkills, 0, true, 0, kSkills);
  assert(p.step == Step::none && p.answer == Open::shown);
  // Open on another tab (SBO's Online page 9 among them): SB's tab change to Skills.
  p = plan(true, true, 1, 0, true, 0, kSkills);
  assert(p.step == Step::enter && p.answer == Open::shown);
  // A lock byte other than 1 lets SB change the tab (ui/pause_tab.h's Gate).
  p = plan(true, true, 9, 2, false, 0, kSkills);
  assert(p.step == Step::enter && p.answer == Open::shown);
  // Open with SB's tab lock on: nothing changes.
  p = plan(true, true, 1, 1, true, 0, kSkills);
  assert(p.step == Step::none && p.answer == Open::locked);
  // After SB's request: 1 waiting at the manager's +0xc0 is the open, anything else SB's own refusal.
  assert(asked(1) == Open::opened && asked(0) == Open::locked && asked(2) == Open::locked);
  // The pinned build's addresses, read in Ghidra on build 26123051.
  static_assert(kAsk == 0x141fcaa50 && kAskVtable == 0x145c0f6a0 && kTabChange == 0x141d91780);
  static_assert(kAskSize == 0x80 && kAskTab == 0x18 && kPending == 0xc0 && kPendingTab == 0xe0);
  static_assert(kSkills == 5 && kMenuType == 0x51);
  std::puts("fight_classes_skills_open_test ok");
  return 0;
}
