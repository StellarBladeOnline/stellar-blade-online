// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The Online flow's title stage, the worker's side (online/entry/title_game.inc): its memory reads, its repairs and its
// fault in the log.

namespace coop::pose {

namespace {
bool title_fault_logged = false;
uint32_t title_repairs_said = 0, title_memory_said = 0;
} // namespace

// Every pass: a line for each memory read Lua asked (coop_title_memory) and each repair after a map change. The fault
// is said once.
void title_pass() {
  if (const uint32_t n = title_memory_seq; n != title_memory_said) {
    title_memory_said = n;
    say("title stage: memory read " + std::to_string(n) + ": working set " + std::to_string(title_memory_ws.load()) +
        " MB, private " + std::to_string(title_memory_private.load()) + " MB");
  }
  if (const uint32_t n = title_repairs; n != title_repairs_said) {
    title_repairs_said = n;
    say("title stage: SB.HLOD back to 1 after a map change (" + std::to_string(n) + " this run)");
  }
  if (!title_faulted || title_fault_logged)
    return;
  title_fault_logged = true;
  char text[200];
  std::snprintf(text, sizeof text, "title stage fault 0x%08llx in %s reading 0x%llx: the title stage stops for the run",
                static_cast<unsigned long long>(title_fault_code.load()), fault_where(title_fault_rva).c_str(),
                static_cast<unsigned long long>(title_fault_address.load()));
  say(text);
}

} // namespace coop::pose
