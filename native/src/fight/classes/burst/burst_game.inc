// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After fight/classes/wheel_game.inc (tool_world,
// tool_eve), bike_game_shared.inc (bike_name), fight_worker_shared.inc (fault_where) and
// fight/classes/passives/passives_worker.inc (passive_next, passive_status).
// The Burst gauge and the start of a Burst skill (fight/classes/burst/burst.h), read on the game thread when Lua polls
// sbo_tool_burst. The same poll gives the passives' triggers. The reads have a fault latch of their own: after a fault
// the wheel and the passives work on. The worker builds the status line from the atomics and logs the fault.

namespace sbo::pose {
namespace {
std::atomic<bool> burst_faulted{false};
std::atomic<uint64_t> burst_fault_code{0}, burst_fault_rva{0}, burst_fault_address{0};
// The last read, for the worker. burst_read_at is its time, 0 before the first one.
std::atomic<int32_t> burst_gauge{0}, burst_most{0};
std::atomic<bool> burst_open{false};
std::atomic<float> burst_left[sbo::class_burst::kButtons] = {};
std::atomic<uint64_t> burst_read_at{0};
// EVE's HP and max HP as of the status line's last read, both 0 when it failed.
std::atomic<uint32_t> burst_hp{0}, burst_hp_most{0};
std::atomic<uint64_t> burst_health_next{0};
// The game thread's alone.
sbo::class_burst::Starts burst_starts;
uint64_t burst_names[sbo::class_burst::kButtons] = {}; // The command rows' FNames, 0 until the game has them.

__declspec(noinline) int burst_read() {
  namespace cb = sbo::class_burst;
  const uintptr_t eve = tool_eve(tool_world()); // Her fsb, found as SB's HUD finds it for the same call.
  if (!eve)
    return 0;
  using Remaining = float (*)(uintptr_t fsb, uint64_t command, float *cooltime);
  cb::Reads reads;
  for (size_t i = 0; i < cb::kButtons; ++i) {
    if (!burst_names[i])
      burst_names[i] = bike_name(cb::kCommands[i], 0); // 0: FNAME_Find, never a new name.
    if (burst_names[i])
      reads[i].left = game_function<Remaining>(cb::kRemaining)(eve, burst_names[i], &reads[i].cooltime);
    burst_left[i] = reads[i].left;
  }
  burst_gauge = static_cast<int32_t>(at<float>(eve + cb::kGauge));
  burst_most = static_cast<int32_t>(at<float>(eve + cb::kGaugeMax));
  burst_open = cb::is_open(at<float>(eve + cb::kUnlock));
  const uint64_t now = GetTickCount64();
  burst_read_at = now;
  return burst_starts.poll(now, eve, reads);
}
int burst_start() {
  if (!game_pinned || blocked || burst_faulted)
    return 0;
  __try {
    return burst_read();
  } __except (fault_filter(GetExceptionInformation(), burst_fault_code, burst_fault_rva, burst_fault_address)) {
    burst_faulted = true;
    return 0;
  }
}
// sbo_tool_burst's answer: the button whose skill started, else the passives' next trigger, whatever the latch says.
int burst_poll() {
  const int button = burst_start();
  return button ? button : passive_next();
}
} // namespace

// Each worker pass, from tool_pass: the fault said once.
void burst_pass() {
  static bool fault_logged = false;
  if (!burst_faulted || std::exchange(fault_logged, true))
    return;
  char text[300];
  std::snprintf(text, sizeof text, "burst: fault 0x%08llx at %s reading 0x%llx, off until the game restarts",
                static_cast<unsigned long long>(burst_fault_code.load()), fault_where(burst_fault_rva).c_str(),
                static_cast<unsigned long long>(burst_fault_address.load()));
  say(text);
}

// sbo-status.txt's burst line (burst.h's line), off after sbo off too. While it is on EVE's HP follow, with no poll too:
// fight::vitals' read of our FSBActor (ReadProcessMemory, which fails instead of faulting) at most every 250 ms, as gun
// mode's copy of it (fight/gunmode/life_worker.inc). The passive line follows it.
std::string burst_status() {
  namespace cb = sbo::class_burst;
  const cb::State state = !game_pinned || blocked ? cb::State::off : burst_faulted ? cb::State::fault : cb::State::on;
  const uint64_t read_at = burst_read_at, now = GetTickCount64(); // The read first, so now is never before it.
  cb::Shown shown;
  shown.gauge = burst_gauge, shown.most = burst_most, shown.open = burst_open;
  for (size_t i = 0; i < cb::kButtons; ++i)
    shown.left[i] = burst_left[i];
  if (state == cb::State::on && now >= burst_health_next) {
    sbo::Vitals v{};
    const bool read = fight::vitals(base, rpm, v);
    burst_hp = read ? v[sbo::vital::hp] : 0, burst_hp_most = read ? v[sbo::vital::max_hp] : 0;
    burst_health_next = now + 250;
  }
  return cb::line(state, read_at ? now - read_at : UINT64_MAX, shown) +
         (state == cb::State::on ? cb::health(burst_hp, burst_hp_most) : std::string()) + "\n" + passive_status();
}
} // namespace sbo::pose
