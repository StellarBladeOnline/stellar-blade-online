// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After ending_game.inc and quests_worker_shared.inc:
// the ending's last read, the save-slot line.
// The story missions' states (story/escalation/missions.h), for story/escalation/: the status line
// missions=<13 digits or ->. Read once a second on the game thread while EVE plays on a coop save or the Online save
// (missions.h's read_on()), under its own SEH latch. No line after sbo off, off the pinned build and after a fault.

namespace sbo::pose {
namespace {
std::atomic<uint32_t> missions_seen{escalation::kMissionsUnread}; // missions.h's word.
std::atomic<uint64_t> missions_coop{0}; // When the worker last saw a coop or the Online save loaded; 0: none is.
std::atomic<bool> missions_faulted{false};
std::atomic<uint64_t> missions_fault_code{0}, missions_fault_rva{0}, missions_fault_address{0};
constexpr uint64_t kMissionsMs = 1000;
uint64_t missions_next = 0; // The game thread's.

// missions.h's Game: plain reads (a fault is the SEH guard's and latches), this thread's ID and SB's getter of the
// local player's quest unit, which only reads while the world exists.
struct MissionsGame {
  bool read(uint64_t address, void *out, size_t n) {
    std::memcpy(out, reinterpret_cast<const void *>(address), n);
    return true;
  }
  uint32_t thread() { return GetCurrentThreadId(); }
  uint64_t unit(uint64_t manager) {
    using UnitOf = void *(*)(void *manager);
    return reinterpret_cast<uintptr_t>(game_function<UnitOf>(escalation::kUnitOf)(reinterpret_cast<void *>(manager)));
  }
};
__declspec(noinline) uint32_t missions_body(bool coop) {
  const uintptr_t client = at<uintptr_t>(base + (travel::kClientAt - game::kImageBase));
  if (!game::plausible(client) || at<int32_t>(client + travel::kFlow) != travel::kInGame ||
      at<int32_t>(client + travel::kPhase) != travel::kPlaying)
    return escalation::kMissionsUnread;
  MissionsGame g;
  return escalation::missions(g, base, coop, ending_seen, kills_seen);
}
// After ending_tick, so both reads are of the same second. A logic task in flight may change the quests: the next frame
// tries again and the last answer stands until then. A word of the worker over a second old (stuck in a file or Steam
// call) may speak of a save no longer loaded, so it counts as none.
void missions_tick() {
  const uint64_t now = GetTickCount64(), coop = missions_coop;
  if (now < missions_next || pilot::logic_busy(safe_read, base))
    return;
  missions_next = now + kMissionsMs;
  __try {
    missions_seen = missions_body(coop && now < coop + 1000);
  } __except (fault_filter(GetExceptionInformation(), missions_fault_code, missions_fault_rva, missions_fault_address)) {
    missions_seen = escalation::kMissionsUnread;
    missions_faulted = true;
  }
}
// Worker, every pass: hands the save-slot line's verdict to the game thread and gives "\nmissions=<13 digits or ->",
// empty when there is no line. The latch's fault goes to the log once.
std::string missions_status() {
  static bool told = false;
  missions_coop = escalation::read_on(quest_slot_line) ? GetTickCount64() : 0;
  if (missions_faulted && !std::exchange(told, true)) {
    char text[200];
    std::snprintf(text, sizeof text,
                  "missions fault 0x%08llx in %s reading 0x%llx: the story missions are not read in this run",
                  static_cast<unsigned long long>(missions_fault_code.load()), fault_where(missions_fault_rva).c_str(),
                  static_cast<unsigned long long>(missions_fault_address.load()));
    say(text);
  }
  return blocked || !game_pinned || missions_faulted ? std::string()
                                                     : "\n" + escalation::missions_line(missions_seen);
}
} // namespace
} // namespace sbo::pose
