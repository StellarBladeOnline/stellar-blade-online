// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SP's bosses, the worker's side (phase.h): the job's log lines, its latch said once and the spboss status line.
// Part of glue/tick.cpp, one translation unit with it (see there). run_worker.inc's sprun_pass and sprun_status call
// both.

namespace sbo::pose {
namespace {
bool spboss_latch_logged = false;
// Each worker pass.
void spboss_pass() {
  std::vector<std::string> lines;
  {
    std::lock_guard<std::mutex> lock(spboss_said_m);
    lines.swap(spboss_said);
  }
  for (const std::string &line : lines)
    say(line);
  if (!spboss_beat.latched() || std::exchange(spboss_latch_logged, true))
    return;
  char text[300];
  if (spboss_fault_code)
    std::snprintf(text, sizeof text, "sp boss: fault 0x%08llx at %s reading 0x%llx, off until the game restarts",
                  static_cast<unsigned long long>(spboss_fault_code.load()), fault_where(spboss_fault_rva).c_str(),
                  static_cast<unsigned long long>(spboss_fault_address.load()));
  else
    std::snprintf(text, sizeof text, "sp boss: stopped (%s), off until the game restarts", spboss_beat.why());
  say(text);
}
std::string spboss_status() {
  return spboss::status_line(spboss_beat.latched() ? spboss_beat.why() : nullptr, blocked || !game_pinned, spboss_hold,
                             spboss_bodies, spboss_rows);
}
} // namespace
} // namespace sbo::pose
