// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After fight_worker_shared.inc: its fault_where.
// Whether our EVE finished the story (story/escalation/ending.h), for story/escalation/wiring.lua: the status line
// ending=0|1. The same read gives missions_game.inc the kill achievements of three story missions (kills_seen). Read
// once a second on the game thread in game, under its own SEH latch. The way to the set is walked from the client at
// each read, so no pointer of the last map is used. No line when one step is missing, outside the game, after sbo off,
// off the pinned build and after a fault.

namespace sbo::pose {
namespace {
std::atomic<int> ending_seen{-1}; // ending.h's answer: 1, 0, -1 unread (no line).
std::atomic<int> kills_seen{-1};  // ending.h's kills() of the same set: bit i for kKills[i], -1 unread.
std::atomic<bool> ending_faulted{false};
std::atomic<uint64_t> ending_fault_code{0}, ending_fault_rva{0}, ending_fault_address{0};
constexpr uint64_t kEndingMs = 1000;
uint64_t ending_next = 0; // The game thread's.

// EVE's logic actor (SB's FindActor of the client's player GUID, +0x58), its FSBActor (+0x60), whose byte +0x49a must be set
// before SB gives out the container (+0x2670). kill: kills() of that container, -1 when the ending is not read.
__declspec(noinline) int ending_body(int &kill) {
  kill = -1;
  const uintptr_t client = at<uintptr_t>(base + (travel::kClientAt - game::kImageBase));
  if (!game::plausible(client) || at<int32_t>(client + travel::kFlow) != travel::kInGame ||
      at<int32_t>(client + travel::kPhase) != travel::kPlaying)
    return -1;
  const uintptr_t logic = at<uintptr_t>(base + (pilot::kLogicSingletonAt - game::kImageBase));
  if (!game::plausible(logic))
    return -1;
  const uintptr_t la = reinterpret_cast<uintptr_t>(game_function<FindActor>(kFindActor)(
      reinterpret_cast<void *>(logic), at<int32_t>(client + slot::kPlayerGuid)));
  const uintptr_t fsb = game::plausible(la) ? at<uintptr_t>(la + fight::kFsb) : 0;
  if (!game::plausible(fsb) || !at<uint8_t>(fsb + escalation::kActorSet))
    return -1;
  const uint64_t container = at<uint64_t>(fsb + escalation::kContainer);
  const int end = escalation::completed(container, escalation::kNestEnding, safe_read);
  if (end >= 0)
    kill = escalation::kills(container, safe_read);
  return end;
}
// A logic task in flight may add an actor while FindActor walks the map (pilot::logic_busy): the next frame tries
// again and the last answer stands until then.
void ending_tick() {
  const uint64_t now = GetTickCount64();
  if (now < ending_next || pilot::logic_busy(safe_read, base))
    return;
  ending_next = now + kEndingMs;
  int kill = -1;
  __try {
    ending_seen = ending_body(kill);
    kills_seen = kill;
  } __except (fault_filter(GetExceptionInformation(), ending_fault_code, ending_fault_rva, ending_fault_address)) {
    ending_seen = -1;
    kills_seen = -1;
    ending_faulted = true;
  }
}
// Worker: "\nending=<0|1>", empty when not read. The latch's fault goes to the log once.
std::string ending_status() {
  static bool told = false;
  if (ending_faulted && !std::exchange(told, true)) {
    char text[200];
    std::snprintf(text, sizeof text, "ending fault 0x%08llx in %s reading 0x%llx: the story's end is not read in this run",
                  static_cast<unsigned long long>(ending_fault_code.load()), fault_where(ending_fault_rva).c_str(),
                  static_cast<unsigned long long>(ending_fault_address.load()));
    say(text);
  }
  const int seen = ending_seen;
  return blocked || !game_pinned || seen < 0 ? std::string() : "\nending=" + std::to_string(seen);
}
} // namespace
} // namespace sbo::pose
