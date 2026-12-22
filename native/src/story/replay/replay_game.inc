// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The replay save's quest (story/replay/quest.h) on the game thread, under its own SEH latch: the first fault ends its
// reads and its call for the run.

namespace sbo::pose {
namespace {
std::atomic<uint64_t> replay_allowed{0}; // When the worker last said a replay save is loaded; 0: it is not.
std::atomic<bool> replay_session{false}; // The worker's: a session is open, so nothing is asked.
// For the worker: quest.h's state, kReplayRead once Asker::replay() holds, and the asks made in this run << 8.
std::atomic<uint32_t> replay_word{0};
constexpr uint32_t kReplayRead = 0x80;
std::atomic<bool> replay_faulted{false};
std::atomic<uint64_t> replay_fault_code{0}, replay_fault_rva{0}, replay_fault_address{0};
// The game thread's.
uint64_t replay_next = 0;
uint32_t replay_asks = 0;
replay::Asker replay_asker;
// quest.h's Game: plain reads (a fault is the SEH guard's, and latches), this thread's ID and SB's two functions.
struct ReplayGame {
  bool read(uint64_t address, void *out, size_t n) {
    std::memcpy(out, reinterpret_cast<const void *>(address), n);
    return true;
  }
  uint32_t thread() { return GetCurrentThreadId(); }
  uint64_t unit(uint64_t manager) {
    using UnitOf = void *(*)(void *manager);
    return reinterpret_cast<uintptr_t>(game_function<UnitOf>(replay::kUnitOf)(reinterpret_cast<void *>(manager)));
  }
  bool acquire(uint64_t manager, uint32_t owner, uint32_t quest) {
    using Acquire = bool (*)(void *manager, uint32_t owner, uint32_t quest);
    return game_function<Acquire>(replay::kAcquireById)(reinterpret_cast<void *>(manager), owner, quest);
  }
};
__declspec(noinline) void replay_body(bool save, uint64_t now_ms) {
  ReplayGame g;
  replay::Now n;
  replay::Unit unit;
  // Whose quest is asked for. No row, no quest: such a save reads as none loaded.
  const replay::Start *const start = save ? replay::start_of(replay::mission_in_play) : nullptr;
  n.save = start != nullptr, n.session = replay_session;
  const uintptr_t client = start ? at<uintptr_t>(base + (travel::kClientAt - game::kImageBase)) : 0;
  n.playing = game::plausible(client) && at<int32_t>(client + travel::kFlow) == travel::kInGame &&
              at<int32_t>(client + travel::kPhase) == travel::kPlaying;
  if (n.playing) {
    uint32_t mode = 0;
    if (lion_gate(mode) != lion::Why::none) // A logic task in flight: the next pass looks again, nothing is forgotten.
      return;
    unit = replay::unit(g, base, start->quest);
    n.held = unit.held, n.first = unit.first;
    // A scene, or a theater read that faulted and so cannot say. A menu or photo mode pauses the world; a menu held
    // while the world runs on (nopause_held) counts too.
    n.scene = theater_was.plays || theater_faulted;
    FreezeGame f;
    n.paused = !f.ready() || f.paused() || nopause_held;
    const uintptr_t logic = at<uintptr_t>(base + (quest::kLogicGlobal - game::kImageBase));
    char zone[64];
    size_t len = 0;
    if (game::plausible(logic) &&
        pilot::fname(safe_read, base + (quest::kNamePool - game::kImageBase), at<uint32_t>(logic + quest::kZoneAt),
                     at<uint32_t>(logic + quest::kZoneAt + 4), zone, sizeof zone, len))
      n.area = replay::in_area(*start, std::string_view(zone, len));
  }
  if (replay_asker.step(n, now_ms)) {
    ++replay_asks;
    replay_asker.answered(g.acquire(unit.manager, unit.owner, start->quest));
  }
  replay_word = uint32_t(replay_asker.state()) | (replay_asker.replay() ? kReplayRead : 0) | replay_asks << 8;
}
// Each frame: a pass every 250 ms. A word of the worker over a second old (stuck in a file or Steam call) may speak of
// a save no longer loaded, so it counts as none.
void replay_tick() {
  const uint64_t now = GetTickCount64(), allowed = replay_allowed;
  if (now < replay_next)
    return;
  replay_next = now + 250;
  __try {
    replay_body(allowed && now < allowed + 1000, now);
  } __except (fault_filter(GetExceptionInformation(), replay_fault_code, replay_fault_rva, replay_fault_address)) {
    replay_faulted = true;
  }
}
} // namespace
} // namespace sbo::pose
