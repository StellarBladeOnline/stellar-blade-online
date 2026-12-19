// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// sbo character probe live's line (characters/probe.h) for sbo_char_probe, on the game thread (Lua calls the export
// there), behind this part's SEH latch: a fault turns the export off for the run. SB's lookup runs only while the
// tables manager is set; it writes nothing but the lazy init flag of a row not used yet, as SB's own first use does.
// The row's two words are read with ReadProcessMemory (rpm). After worker.inc, freeze_game_shared.inc and
// fight_game_shared.inc: rpm, MakeName, fault_filter.

namespace sbo::pose {
namespace {
using CharRowByName = void *(*)(void *manager, uint64_t unused, const uint64_t *name); // FUN_141a9b810.
std::atomic<bool> chprobe_faulted{false}; // The latch: off for the run after a fault.
std::atomic<uint64_t> chprobe_fault_code{0}, chprobe_fault_rva{0}, chprobe_fault_address{0};
sbo::chardlc::Stream chprobe_stream; // Game thread only.

// Out of line with plain values in and out: the __try below catches a fault only in a function it calls. Every name of
// charprobe is written with its namespace: this file is inside sbo::pose, where rows_game.inc's kEquipmentByName hid
// charprobe's (the same address today).
__declspec(noinline) size_t chprobe_body(char *out, size_t cap) {
  const char *alias = sbo::charprobe::first_row();
  const uintptr_t manager = at<uintptr_t>(base + (sbo::charprobe::kTables - game::kImageBase));
  uint64_t row = 0;
  if (alias && game::plausible(manager)) {
    const lion::NameParts p = lion::split_number(alias);
    wchar_t wide[64];
    uint32_t n = 0;
    for (; n < p.len && n + 1 < 64; ++n)
      wide[n] = wchar_t(uint8_t(alias[n]));
    wide[n] = 0;
    const NameView view{wide, n, false};
    uint64_t name = 0;
    game_function<MakeName>(kMakeName)(&name, &view, 1, p.number); // 1: FNAME_Add, as the rows engine makes it.
    row = reinterpret_cast<uintptr_t>(
        game_function<CharRowByName>(sbo::charprobe::kEquipmentByName)(reinterpret_cast<void *>(manager), 0, &name));
  }
  const std::string s = sbo::charprobe::line(base, alias, row, rpm);
  const size_t len = s.size() < cap ? s.size() : cap;
  std::memcpy(out, s.data(), len);
  return len;
}
size_t chprobe_fill(char *out, size_t cap) {
  size_t n = 0;
  __try {
    n = chprobe_body(out, cap);
  } __except (fault_filter(GetExceptionInformation(), chprobe_fault_code, chprobe_fault_rva, chprobe_fault_address)) {
    chprobe_faulted = true;
    n = 0;
  }
  return n;
}
// sbo_char_probe's answer: 1 + the next character, 1 at a text's end, 0 off.
int chprobe_next() {
  if (chprobe_faulted)
    return 0;
  const int r = chprobe_stream.next(chprobe_fill);
  return chprobe_faulted ? 0 : r;
}
} // namespace
} // namespace sbo::pose
