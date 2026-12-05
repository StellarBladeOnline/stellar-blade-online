// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The Online save's pick, the worker's side (online/saves/pick_game.inc): online/saves/pick.h's state fed with what
// the worker reads, its wishes handed to the game thread, its lines for the log.

namespace coop::pose {

namespace {
online_pick::Pick online_state;
online_pick::Seen online_seen() {
  online_pick::Seen s;
  s.pinned = pinned;
  s.blocked = blocked;
  s.online = saves_now() == slot::Saves::online;
  const coop::State lua_now = lua_state();
  s.title = lua_now.title;
  s.world = lua_now.world;
  s.answered = pick_answered;
  s.redirected = pick_redirected;
  s.refused = pick_refused;
  if (pick_faulted) {
    char text[100];
    std::snprintf(text, sizeof text, "%08llx in %s", static_cast<unsigned long long>(pick_fault_code.load()),
                  fault_where(pick_fault_rva).c_str());
    s.fault = std::string("online pick fault 0x") + text + ": the detour and the title guard stop for this run";
  }
  return s;
}
} // namespace
std::string online_pick(bool on) { return online_state.hold(on, online_seen(), saves_why()); }
std::vector<std::string> online_pick_pass() {
  online_pick::Wants w;
  std::vector<std::string> lines = online_state.pass(online_seen(), w);
  pick_want = w.pick;
  pick_guard = w.guard;
  return lines;
}

} // namespace coop::pose
