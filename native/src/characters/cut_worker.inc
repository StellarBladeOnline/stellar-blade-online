// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The cut swap, the worker's side (cut_game.inc): every 250 ms the store sbo-character-slots.txt (Lua writes it; the
// rows of the five coop slots) and whether the coop save is the game's, for the detour; the detour's lines, its
// refusal and its fault in the log. The store holds every slot, so the row is known before SB's first dress of a load.

namespace sbo::pose {

namespace {
uint64_t cut_next_ms = 0;
bool cut_refused_said = false, cut_fault_said = false;
uint32_t cut_dropped_said = 0;
} // namespace

// Called by stage_pass (characters/stage_worker.inc), the characters' worker pass.
void cut_pass() {
  if (const uint64_t now = GetTickCount64(); now >= cut_next_ms) {
    cut_next_ms = now + 250;
    bool exists = false;
    const std::string text = read_file(dir + L"sbo-character-slots.txt", exists, 4096);
    sbo::charcut::Slots last;
    for (int k = 0; k < sbo::charcut::kSlots; ++k)
      last.row[k] = cut_rows[k];
    const sbo::charcut::Slots s = sbo::charcut::read_slots(last, text.data(), text.size(), exists);
    for (int k = 0; k < sbo::charcut::kSlots; ++k)
      cut_rows[k] = s.row[k];
    cut_coop = saves_now() == slot::Saves::coop;
    ++cut_reads; // After the rows: Lua's wait for a new row counts it (sbo_char_slots_read).
  }
  for (uint32_t r = cut_lines_read; r != cut_lines_written; r = cut_lines_read)
    say(cut_lines[r % kCutLines]), cut_lines_read = r + 1;
  if (const uint32_t d = cut_lines_dropped; d != cut_dropped_said)
    cut_dropped_said = d, say("characters cut: " + std::to_string(d) + " lines dropped this run");
  if (cut_refused && !std::exchange(cut_refused_said, true))
    say("characters cut: the swap is off for this run: SB's bytes at FUN_1420c0ba0 are not build 26123051's");
  if (cut_faulted && !std::exchange(cut_fault_said, true)) {
    char text[200];
    std::snprintf(text, sizeof text, "characters cut: fault 0x%08llx in %s reading 0x%llx: the swap is off for this run",
                  static_cast<unsigned long long>(cut_fault_code.load()), fault_where(cut_fault_rva).c_str(),
                  static_cast<unsigned long long>(cut_fault_address.load()));
    say(text);
  }
}

} // namespace sbo::pose
