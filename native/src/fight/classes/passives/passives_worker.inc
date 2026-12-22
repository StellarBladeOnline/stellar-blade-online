// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After worker.inc: its rpm, base and game_pinned.
// What the class passives read (fight/classes/passives/passives.h): a pass on the worker while Lua polls, the events
// for that poll on the game thread and the status line's text. All reads go through rpm, so nothing here can fault.

namespace sbo::pose {
namespace {
constexpr uint64_t kPassiveMs = 40;         // Between two reads. The worker sleeps 5 or 50 ms.
constexpr uint64_t kPassivePolledMs = 1000; // Lua polls each frame. With no poll for longer nothing is read.
std::atomic<uint64_t> passive_polled_at{0}; // 0 before the first poll.
sbo::class_passives::Events passive_events;
sbo::class_passives::Reader passive_reader; // The worker's alone.

// Game thread, each poll of sbo_tool_burst: the oldest trigger not yet given, 5 to 17, or 0. Reads no game memory. What
// was left when the polls stopped is dropped.
int passive_next() {
  const uint64_t now = GetTickCount64();
  if (now - passive_polled_at.exchange(now) > kPassivePolledMs)
    passive_events.clear();
  return game_pinned && !blocked ? passive_events.take() : 0;
}
} // namespace

// Each worker pass, from tool_pass.
void passive_pass() {
  static uint64_t next = 0;
  const uint64_t polled = passive_polled_at, now = GetTickCount64(); // The poll first, so now is never before it.
  if (!game_pinned || blocked || !polled || now - polled > kPassivePolledMs || now < next)
    return;
  next = now + kPassiveMs;
  passive_reader.pass(now, base, rpm, [](int event) { passive_events.put(event); });
}

// Worker: sbo-status.txt's passive line, behind the burst line (burst_status).
std::string passive_status() {
  using sbo::class_passives::State;
  const uint64_t polled = passive_polled_at, now = GetTickCount64();
  const bool on = polled && now - polled <= kPassivePolledMs;
  return passive_reader.line(!game_pinned || blocked ? State::off : on ? State::on : State::idle, now);
}
} // namespace sbo::pose
