// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After fight_game_shared.inc: its game_function and
// fault_filter.
// SBO's targets in SB's list of quest targets (world/markers/markers.h), the game thread's side: a look each frame while
// Lua wants targets or ours are in the list, under its own SEH latch. No look while a logic task is in flight: SB's
// quests change there.

namespace sbo::pose {
namespace {
std::mutex markers_m;
sbo::markers::Marks markers_asked;       // Under markers_m: what Lua wants.
std::atomic<uint32_t> markers_shows{0};  // Lua's asks to show the tracking set.
std::atomic<bool> markers_want{false}, markers_faulted{false};
std::atomic<bool> markers_held{false};   // Ours may be in the list.
std::atomic<int32_t> markers_all{0};
std::atomic<uint32_t> markers_set{0};    // markers.h's Step::set.
std::atomic<uint64_t> markers_fault_code{0}, markers_fault_rva{0}, markers_fault_address{0};
sbo::markers::Marks markers_now;         // The game thread's copy.
uint32_t markers_shown = 0;              // The asks served.

struct MarkersGame {
  bool read(uint64_t address, void *out, size_t n) {
    std::memcpy(out, reinterpret_cast<const void *>(address), n);
    return true;
  }
  void write(uint64_t address, const void *in, size_t n) { std::memcpy(reinterpret_cast<void *>(address), in, n); }
  void move(uint64_t to, uint64_t from, size_t n) {
    std::memmove(reinterpret_cast<void *>(to), reinterpret_cast<const void *>(from), n);
  }
  void add(uint64_t tracker, const sbo::markers::Entry &entry) {
    using Add = void (*)(void *tracker, const void *entry);
    game_function<Add>(sbo::markers::kAdd)(reinterpret_cast<void *>(tracker), &entry);
  }
  void tell(uint64_t delegates) {
    using Tell = void (*)(void *delegates);
    game_function<Tell>(sbo::markers::kTell)(reinterpret_cast<void *>(delegates));
  }
};
// Out of line, since clang-cl catches a fault only in a function the __try calls.
__declspec(noinline) void markers_body(bool show) {
  const uintptr_t client = at<uintptr_t>(base + (travel::kClientAt - game::kImageBase));
  if (!game::plausible(client) || at<int32_t>(client + travel::kFlow) != travel::kInGame) {
    markers_held = false, markers_all = 0; // The title: SB freed the list with its manager.
    return;
  }
  if (at<int32_t>(client + travel::kPhase) != travel::kPlaying)
    return;
  MarkersGame g;
  const sbo::markers::Step s = sbo::markers::step(g, base, markers_now, show);
  if (!s.read)
    return;
  markers_held = !markers_now.empty();
  markers_all = s.all;
  markers_set = s.set;
  if (s.shown)
    markers_shown = markers_shows;
}
// Each frame on the pinned build until the latch; after sbo off only until ours are out.
void markers_tick() {
  if (!markers_held && (blocked || !markers_want))
    return;
  if (blocked) {
    markers_now.clear();
  } else if (markers_m.try_lock()) {
    markers_now = markers_asked;
    markers_m.unlock();
  }
  if (pilot::logic_busy(safe_read, base))
    return;
  __try {
    markers_body(!markers_now.empty() && markers_shown != markers_shows);
  } __except (fault_filter(GetExceptionInformation(), markers_fault_code, markers_fault_rva, markers_fault_address)) {
    markers_faulted = true;
  }
}
} // namespace
} // namespace sbo::pose
