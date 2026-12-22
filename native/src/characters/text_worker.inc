// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The characters' item names, the worker's side (text_game.inc): a line for each pass that wrote and the fault once.

namespace sbo::pose {

namespace {
uint32_t chartext_logged = 0;
bool chartext_fault_logged = false;
} // namespace

// Called by stage_pass (characters/stage_worker.inc), the characters' worker pass.
void chartext_pass() {
  if (chartext_faulted) {
    if (std::exchange(chartext_fault_logged, true))
      return;
    char text[300];
    std::snprintf(text, sizeof text,
                  "chartext: fault 0x%08llx at %s reading 0x%llx, off until the game restarts; the names already "
                  "added stay",
                  static_cast<unsigned long long>(chartext_fault_code.load()), fault_where(chartext_fault_rva).c_str(),
                  static_cast<unsigned long long>(chartext_fault_address.load()));
    say(text);
    return;
  }
  if (const uint32_t w = chartext_word; w != chartext_logged)
    chartext_logged = w, say(chartext::line(w));
}

} // namespace sbo::pose
