// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// fight.classes' copy of closet/pause_open.h, on SB's Skills tab (5) in place of Equipment (1).
// Back on the class tree screen opened from SB's Skills page opens SB's pause menu on that page again
// (fight/classes/wiring.lua, fight/classes/skills_open_game.inc's call, the export sbo_class_open_skills). SB's pause
// key opens the menu through FUN_141fca5c0(UI manager): a 0x80-byte request on its stack (vtable 0x145c0f6a0 at +0,
// zero but the tab at +0x18) handed to FUN_141fcaa50(manager, &request, 0, 0, 0) at 0x141fca8d7. FUN_141fcaa50 returns
// while the manager's +0xc0 holds a request, refuses unless the client may pause and photo mode is off, else writes 1
// at +0xc0 and copies the request to +0xc8. The manager's tick runs FUN_141fcac70, which opens the menu (type 0x51) and
// hands the request to the logic's FUN_141d90750, whose tab change FUN_141d926d0 reads the tab at +0x18 (0x141d926fa).
// With the menu already open FUN_141fcac70 closes it instead, so the call is made only with no pause menu open. With
// the menu open on another tab, SB's tab change by number FUN_141d91780(logic, tab) moves it to Skills. Tab 5 is the
// Skills page: the GameMenu logic's init 0x141d90210 maps tabs 1 to 8 to WB_Equip_Set, WB_QuestJournal, WB_Map_Set,
// WB_Bag_Set, WB_NewSkill_Master and so on (ui/kit/online_page.lua's SB_PAGES). The addresses are for Stellar Blade's
// Steam build 26123051. This part has no Windows call; tests/native/fight/classes/skills_open_test.cpp checks it.
#pragma once

#include <cstddef>
#include <cstdint>

namespace sbo::skills_open {

constexpr uint64_t kAsk = 0x141fcaa50;       // SB's request to open the pause menu: (manager, request, 0, 0, 0).
constexpr uint64_t kAskVtable = 0x145c0f6a0; // The request's vtable, as FUN_141fca5c0 writes it (0x141fca86a).
constexpr size_t kAskSize = 0x80;            // The request: FUN_141fcaa50 reads it up to +0x7d.
constexpr size_t kAskTab = 0x18;             // int32: the tab the menu opens on (FUN_141d926d0 at 0x141d926fa).
constexpr size_t kPending = 0xc0;            // int32 in the UI manager: the waiting request, 1 for the pause menu.
constexpr size_t kPendingTab = 0xe0;         // int32 in the UI manager: the waiting request's tab (0x141fcab3a).
constexpr int32_t kSkills = 5;               // SB's Skills tab (WB_NewSkill_Master, the fifth of WB_Tap_Set).
constexpr uint64_t kTabChange = 0x141d91780; // SB's tab change by number: (logic, tab), called at 0x141b895f7.
constexpr int32_t kMenuType = 0x51;          // The pause menu's UI type, as FUN_141fcaa50 finds it (FUN_141fc93f0).

// What sbo_class_open_skills hands Lua, as its result count: SB's request made, the menu already open (now on
// Skills), locked (SB's tab lock, not playing, a request waiting or SB's own refusal) or off (not the pinned build,
// sbo off, or after the part's fault).
enum class Open : uint8_t { opened = 1, shown = 2, locked = 3, off = 4 };
// What the game thread does: ask SB for the menu, change the open menu's tab, or nothing.
enum class Step : uint8_t { ask, enter, none };
struct Plan {
  Step step;
  Open answer;
};
// open: SB's pause menu is open with its live logic (current: its tab, lock: its tab lock byte); entry: the UI manager
// has a type 0x51 entry (FUN_141fc93f0), live or not; playing: the client in game and playing; pending: the manager's
// +0xc0 (1: a pause request already waiting for SB's UI tick); pending_tab: that request's tab, the manager's +0xe0.
inline Plan plan(bool open, bool entry, int32_t current, uint8_t lock, bool playing, int32_t pending,
                 int32_t pending_tab) {
  if (open) {
    if (current == kSkills)
      return {Step::none, Open::shown};
    if (lock == 1) // FUN_141d926d0 refuses every tab change while it is 1 (0x141d926db).
      return {Step::none, Open::locked};
    return {Step::enter, Open::shown};
  }
  if (entry) // An entry with no live logic: SB's request would close it (FUN_141fcac70), so nothing is asked.
    return {Step::none, Open::locked};
  if (!playing)
    return {Step::none, Open::locked};
  if (pending == 1) // A request before SB's UI tick: ours opens Skills; SB's pause key may open another tab.
    return {Step::none, pending_tab == kSkills ? Open::opened : Open::locked};
  if (pending != 0)
    return {Step::none, Open::locked};
  return {Step::ask, Open::opened};
}
// The manager's +0xc0 after SB's request: 1 when SB took it, else SB refused it.
inline Open asked(int32_t pending) { return pending == 1 ? Open::opened : Open::locked; }

} // namespace sbo::skills_open
