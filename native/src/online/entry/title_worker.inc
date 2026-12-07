// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The Online flow's loading screen, the worker's side (online/entry/title_game.inc): its fault in the log.

namespace sbo::pose {

namespace {
bool title_fault_logged = false;
} // namespace

// Every pass: the fault, said once.
void title_pass() {
  if (!title_faulted || title_fault_logged)
    return;
  title_fault_logged = true;
  char text[200];
  std::snprintf(text, sizeof text, "title loading fault 0x%08llx in %s reading 0x%llx: the loading screen lines stop for the run",
                static_cast<unsigned long long>(title_fault_code.load()), fault_where(title_fault_rva).c_str(),
                static_cast<unsigned long long>(title_fault_address.load()));
  say(text);
}

} // namespace sbo::pose
