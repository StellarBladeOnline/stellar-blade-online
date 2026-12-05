// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The Online save's pick, the worker's side (online/saves/pick_game.inc): held from the shell's write until a save
// loads, coop goes off or "saves online off"; the detour wanted only while the title is shown; its answers, refusal and
// fault said once each in the log.

namespace coop::pose {

namespace {
bool online_pending = false;   // An Online load waits for Continue: from the shell's write until a save loads.
uint32_t online_answered = 0;  // pick_answered at the last line.
bool online_refused_said = false, online_fault_said = false;
} // namespace
std::string online_pick(bool on) {
  if (on && (!pinned || blocked))
    return "online pick refused: " + saves_why();
  online_pending = on;
  if (!on)
    pick_want = false;
  return on ? "online pick held: Continue loads StellarBladeOnln00.sav until a save loads"
            : "online pick released: Continue picks SB's newest save again";
}
std::vector<std::string> online_pick_pass() {
  std::vector<std::string> lines;
  if (const uint32_t n = pick_answered; n != online_answered) {
    online_answered = n;
    lines.push_back("online pick: SB's newest-slot pick (FUN_141cf3750) answered slot 0, StellarBladeOnln00.sav (" +
                    std::to_string(n) + " calls)");
  }
  if (pick_refused && !online_refused_said) {
    online_refused_said = true;
    lines.push_back("online pick refused for this run: FUN_141cf3750's first bytes are not the pinned build's, or its "
                    "page would not change");
  }
  if (pick_faulted && !online_fault_said) {
    online_fault_said = true;
    lines.push_back("online pick fault 0x" + [] {
      char text[100];
      std::snprintf(text, sizeof text, "%08llx in %s", static_cast<unsigned long long>(pick_fault_code.load()),
                    fault_where(pick_fault_rva).c_str());
      return std::string(text);
    }() + ": the detour answers no more this run");
  }
  if (!online_pending)
    return lines;
  const coop::State lua_now = lua_state();
  if (blocked || lua_now.world) {
    online_pending = false;
    pick_want = false;
    lines.push_back(blocked ? "online pick released: coop off"
                            : "online pick released: a save loaded (" + slot::line(loaded_slot(), slot::kNone, true,
                                                                                    saves_now()) + ")");
    return lines;
  }
  const bool want = lua_now.title && pinned;
  if (want != pick_want)
    lines.push_back(want ? "online pick armed: the title is shown" : "online pick waits: the title is not shown");
  pick_want = want;
  return lines;
}

} // namespace coop::pose
