// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// story.escalation's copy of fight/tiers/remix/remix_game.inc's way to write the pad and turn the call.
// Part of glue/tick.cpp, one translation unit with it (see there). After fight_worker_shared.inc: its fault_where.
// The end of SB's endless route search (story/escalation/route.h). The game thread turns the call at 0x141c65232 to the
// int3 pad 0x141c63be2 at its first frame on the pinned build. The pad jumps to route_find. sbo off and the first
// fault turn the call back. The pad's jump stays. Bytes that are not the pinned build's refuse the patch for the run.

namespace sbo::pose {
namespace {
namespace way = sbo::escalation::route;
using RouteFind = int *(*)(void *map, int *out, way::Entry *entry); // FUN_141c7c540
std::atomic<bool> route_patched{false}, route_faulted{false}, route_refused{false};
std::atomic<way::Cut> route_cut{way::Cut::none}; // The run's first cut, for the log.
std::atomic<uint64_t> route_fault_code{0}, route_fault_rva{0}, route_fault_address{0};
std::atomic<uint32_t> route_thread{0}; // The game thread, which alone counts the rounds.
uint32_t route_rounds = 0;             // The game thread's.

__declspec(noinline) void route_step(way::Entry *entry) {
  uint32_t other = 0; // On another thread only the step limit holds.
  const way::Cut cut = way::step(*entry, GetCurrentThreadId() == route_thread ? route_rounds : other);
  way::Cut none = way::Cut::none;
  if (cut != way::Cut::none)
    route_cut.compare_exchange_strong(none, cut);
}
// The pad jumps here from the loop's call, with FUN_141c7c540's own arguments.
int *route_find(void *map, int *out, way::Entry *entry) {
  if (!blocked && !route_faulted) {
    __try {
      route_step(entry);
    } __except (fault_filter(GetExceptionInformation(), route_fault_code, route_fault_rva, route_fault_address)) {
      route_faulted = true;
    }
  }
  return game_function<RouteFind>(way::kFind)(map, out, entry); // Outside the latch.
}

// The pad, then the call (on true); the call alone (false). False when a byte is not as expected or a page would not
// become writable.
bool route_write(bool on) {
  auto *pad = reinterpret_cast<uint8_t *>(base + (way::kPad - game::kImageBase));
  auto *call = reinterpret_cast<uint8_t *>(base + (way::kCall - game::kImageBase));
  auto *block = reinterpret_cast<uint8_t *>(base + (way::kBlock - game::kImageBase));
  DWORD old = 0;
  if (on) {
    uint8_t mine[way::kFarJump];
    way::jump(mine, reinterpret_cast<uintptr_t>(&route_find));
    if (std::memcmp(call - sizeof way::kBeforeCall, way::kBeforeCall, sizeof way::kBeforeCall) != 0 ||
        std::memcmp(block, way::kOldBlock, sizeof way::kOldBlock) != 0 ||
        std::memcmp(pad - sizeof way::kBeforePad, way::kBeforePad, sizeof way::kBeforePad) != 0 ||
        !way::pad_ready(pad, mine) || !VirtualProtect(pad, sizeof mine, PAGE_EXECUTE_READWRITE, &old))
      return false;
    std::memcpy(pad, mine, sizeof mine);
    VirtualProtect(pad, sizeof mine, old, &old);
    FlushInstructionCache(GetCurrentProcess(), pad, sizeof mine);
  }
  if (!VirtualProtect(block, 8, PAGE_EXECUTE_READWRITE, &old))
    return false;
  const auto from = static_cast<LONG64>(way::block_of(!on)), to = static_cast<LONG64>(way::block_of(on));
  const bool swapped = InterlockedCompareExchange64(reinterpret_cast<volatile LONG64 *>(block), to, from) == from;
  VirtualProtect(block, 8, old, &old);
  FlushInstructionCache(GetCurrentProcess(), block, 8);
  return swapped;
}
// Each frame on the pinned build, after sbo off too. A call that could not be put back stays with route_find, which
// then changes nothing.
void route_tick() {
  static bool stuck = false;
  const way::Patch p = way::patch(blocked, route_faulted, route_refused, route_patched);
  if (p == way::Patch::keep || stuck)
    return;
  const bool on = p == way::Patch::write;
  route_thread = GetCurrentThreadId(); // sbo_tick runs on the game thread.
  bool done = false;
  __try {
    done = route_write(on);
  } __except (fault_filter(GetExceptionInformation(), route_fault_code, route_fault_rva, route_fault_address)) {
    route_faulted = true;
  }
  if (done)
    route_patched = on;
  else if (on)
    route_refused = true;
  else
    stuck = true;
}
} // namespace

// Each worker pass: the first cut, the refusal and the fault, each said once.
void route_pass() {
  static bool cut_said = false, refused_said = false, fault_said = false;
  if (const way::Cut cut = route_cut; cut != way::Cut::none && !std::exchange(cut_said, true))
    say(way::cut_line(cut));
  if (route_refused && !std::exchange(refused_said, true))
    say("quest marker: the bytes at 0x141c65232 or 0x141c63be2 are not build 26123051's or could not be written; SB's "
        "route search stays without a limit for this run");
  if (!route_faulted || std::exchange(fault_said, true))
    return;
  char text[300];
  std::snprintf(text, sizeof text,
                "quest marker: fault 0x%08llx in %s reading 0x%llx: SB's route search has no limit for this run",
                static_cast<unsigned long long>(route_fault_code.load()), fault_where(route_fault_rva).c_str(),
                static_cast<unsigned long long>(route_fault_address.load()));
  say(text);
}
} // namespace sbo::pose
