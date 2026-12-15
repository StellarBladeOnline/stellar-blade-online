// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// fight.classes' copy of closet/pause_open_game.inc, on SB's Skills tab. Part of glue/tick.cpp, one translation unit
// with it (see there). SB's pause menu opened on its Skills page (fight/classes/skills_open.h) for
// sbo_class_open_skills, on the game thread: the reads (ui_reads, pause_tab_menu) under this part's latch, SB's calls
// outside it as SB makes them. 'opened' is SB taking the request: its next UI tick may still refuse. After sbo off the
// export answers off before any read.

namespace sbo::pose {
namespace {
std::atomic<bool> skills_open_faulted{false}; // The latch: off for the run after a fault of the reads.
std::atomic<uint64_t> skills_open_fault_code{0}, skills_open_fault_rva{0}, skills_open_fault_address{0};
// FUN_141fcaa50 (manager, request, force: 0, tab now: 0, flag: 0), as the pause key's FUN_141fca5c0 calls it.
using SkillsAsk = void (*)(void *manager, void *request, uint8_t force, uint8_t tab_now, uint8_t flag);
using SkillsTabChange = void (*)(void *logic, int32_t tab); // FUN_141d91780.

sbo::skills_open::Open class_open_skills() {
  using namespace sbo::skills_open;
  if (skills_open_faulted)
    return Open::off;
  uintptr_t manager = 0, logic = 0, entry = 0;
  int32_t current = 0, pending = 0, pending_tab = 0;
  uint8_t lock = 0;
  bool playing = false;
  __try {
    const devinfo::Reads r = ui_reads();
    playing = devinfo::refuse(r, true) == devinfo::Why::none; // Client, manager, in game, playing.
    if (playing) {
      manager = r.manager;
      pending = at<int32_t>(manager + kPending);
      pending_tab = at<int32_t>(manager + kPendingTab); // The waiting request's tab (FUN_141fcaa50 at 0x141fcab3a).
      // The type 0x51 entry as FUN_141fcaa50 finds it: one with no live logic is never asked over.
      entry = reinterpret_cast<uintptr_t>(game_function<FindUi>(devinfo::kFindUi)(reinterpret_cast<void *>(manager),
                                                                                kMenuType));
    }
    logic = pause_tab_menu();
    if (logic) {
      current = at<int32_t>(logic + sbo::pause_tab::kCurrent);
      lock = at<uint8_t>(logic + sbo::pause_tab::kLock);
    }
  } __except (fault_filter(GetExceptionInformation(), skills_open_fault_code, skills_open_fault_rva,
                           skills_open_fault_address)) {
    skills_open_faulted = true;
  }
  if (skills_open_faulted)
    return Open::off;
  const Plan p = plan(logic != 0, entry != 0, current, lock, playing, pending, pending_tab);
  if (p.step == Step::enter)
    game_function<SkillsTabChange>(kTabChange)(reinterpret_cast<void *>(logic), kSkills);
  if (p.step != Step::ask)
    return p.answer;
  // The request as FUN_141fca5c0 fills it: the vtable, the tab, every other byte 0 (its arrays empty: nothing to free).
  alignas(8) uint8_t request[kAskSize] = {};
  const uint64_t vtable = base + (kAskVtable - game::kImageBase);
  std::memcpy(request, &vtable, sizeof vtable);
  std::memcpy(request + kAskTab, &kSkills, sizeof kSkills);
  game_function<SkillsAsk>(kAsk)(reinterpret_cast<void *>(manager), request, 0, 0, 0);
  __try {
    pending = at<int32_t>(manager + kPending);
  } __except (fault_filter(GetExceptionInformation(), skills_open_fault_code, skills_open_fault_rva,
                           skills_open_fault_address)) {
    skills_open_faulted = true;
  }
  return skills_open_faulted ? Open::off : asked(pending);
}
} // namespace
} // namespace sbo::pose
