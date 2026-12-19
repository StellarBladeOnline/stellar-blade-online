// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// sbo character probe live (plan C, READS-SUMMARY R11): one log line on a live EquipmentTable row of the characters
// batch, the first in characters/characters_rows.h. characters/probe_game.inc finds it with SB's own lookup by FName
// FUN_141a9b810(manager, unused, const FName *) on the tables manager (the global 0x1470373b0), as rows/rows_game.inc's
// read-back does. This file reads the row's vtable at row +0 and that vtable's +0x20 entry through a read that fails
// rather than faults, and compares each with the static read, rebased. Build 26123051, read 2026-12-19:
//   - FUN_1426ceae0, the EquipmentTable row struct's construct, zeroes 0x258 bytes, then jumps to FUN_1426dc900, which
//     stores the vtable 0x145de13f8 at row +0 (A: LEA RAX,[0x145de13f8] at 0x1426dc900, MOV [RCX],RAX at 0x1426dc90b);
//   - that vtable's +0x20 holds 0x140e333c0 (M of the vtable), a bare RET 0 (A and M: c2 00 00);
//   - SB's lookup calls +0x20 once on a row not used yet (D of FUN_141a9b810; A: MOV RDX,[RCX+0x20] at 0x141a9b854).
// No Windows call here: tests/native/characters/probe_test.cpp checks it.
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <string>

#include "characters/characters_rows.h"
#include "game/memory.h"

namespace sbo::charprobe {

constexpr uint64_t kTables = 0x1470373b0;         // The tables manager global (rows/rows_game.inc's manager).
constexpr uint64_t kEquipmentByName = 0x141a9b810; // SB's EquipmentTable row by FName.
constexpr uint64_t kRowVtable = 0x145de13f8;      // The EquipmentTable row's vtable, set by FUN_1426dc900.
constexpr uint64_t kRowInit = 0x140e333c0;        // Its +0x20 entry: RET 0.
constexpr size_t kInitSlot = 0x20;

// The batch's first EquipmentTable row name, or null.
inline const char *first_row() {
  for (size_t r = 0; r < lion::kCharacters.count; ++r)
    if (lion::kCharacters.rows[r].table == lion::Table::equipment)
      return lion::kCharacters.rows[r].name;
  return nullptr;
}

// The line for alias's row at row (0: SB's lookup found none) on the image at base; read(address, out, size) fails
// rather than faults.
template <class Read> std::string line(uint64_t base, const char *alias, uint64_t row, Read &&read) {
  char text[400];
  const uint64_t want_vtable = base + (kRowVtable - game::kImageBase), want_init = base + (kRowInit - game::kImageBase);
  uint64_t vtable = 0, init = 0;
  if (!row || !read(row, &vtable, 8) || !read(vtable + kInitSlot, &init, 8)) {
    std::snprintf(text, sizeof text, "characters probe live: EquipmentTable row %s unread (%s)", alias ? alias : "-",
                  row ? "a read failed" : "SB's lookup found none");
    return text;
  }
  std::snprintf(text, sizeof text,
                "characters probe live: EquipmentTable row %s at 0x%llx: vtable 0x%llx, static 0x145de13f8 rebased "
                "0x%llx, %s; its +0x20 0x%llx, static 0x140e333c0 rebased 0x%llx, %s",
                alias, static_cast<unsigned long long>(row), static_cast<unsigned long long>(vtable),
                static_cast<unsigned long long>(want_vtable), vtable == want_vtable ? "same" : "differs",
                static_cast<unsigned long long>(init), static_cast<unsigned long long>(want_init),
                init == want_init ? "same" : "differs");
  return text;
}

} // namespace sbo::charprobe
