// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The grenades page of the class wheel (Ghidra, build 26123051): the grenades the player carries and the choice of one.
// The item model (the world's +0xe8) holds the names of SB's grenade wheel as an FName array at +0x208, their count at
// +0x210 and the selected index at +0x218. FUN_141cc4020(model) gives the bag, null with none. FUN_141c40860(bag, name)
// gives the count SB's grenade slot shows and its throw FUN_141e71340 asks for. SB's wheel chooses with a write of
// +0x218, then FUN_141e70cd0(slot, index, 0) on the HUD's slot at +0x178 (FUN_141e68250). That function reads an array of
// the slot (+0xd8) whose count is at +0xe0. With a count of 0 it would read before it, so pick refuses.
// tests/native/fight/classes/wheel/grenade_test.cpp checks this file.
#pragma once

#include <cstddef>
#include <cstdint>
#include <string>
#include <string_view>

namespace sbo::class_wheel {

constexpr size_t kNames = 0x208, kNamesCount = 0x210, kSelected = 0x218;
constexpr uint64_t kBag = 0x141cc4020;     // bag *(model)
constexpr uint64_t kUsable = 0x141c40860;  // int(bag, const FName *)
constexpr uint64_t kSetSlot = 0x141e70cd0; // void(slot, int index, bool)
constexpr int kMainHud = 1; // The HUD's UI type: FUN_141fc93f0 finds its entry, whose logic at +0x60 has this vtable.
constexpr uint64_t kHudVtable = 0x145c31dd8;
constexpr size_t kLogic = 0x60, kSlot = 0x178, kSlotCount = 0xe0;
constexpr int32_t kMaxGrenades = 32; // SB's wheel has fewer. A larger count is not read.

// One grenade on the status line: "<index>:<alias>:<count>", with a comma before all but the first. Nothing for a count
// of 0 or an alias the line could not carry.
inline void add_item(std::string &line, int32_t index, std::string_view alias, int32_t count) {
  if (count <= 0 || alias.empty())
    return;
  for (const char c : alias)
    if (!((c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || c == '_'))
      return;
  line += (line.empty() ? "" : ",") + std::to_string(index) + ":" + std::string(alias) + ":" + std::to_string(count);
}
// Whether the index Lua chose may be selected: one of the names, still carried, with a slot that can show it.
inline bool may_pick(int32_t index, int32_t names, int32_t usable, int32_t slot_count) {
  return index >= 0 && names <= kMaxGrenades && index < names && usable > 0 && slot_count > 0;
}
// sbo-status.txt's tool line. state: off, armed, refused or fault. selected: the model's, -1 unread.
inline std::string status_line(const char *state, int32_t selected, const std::string &items) {
  return std::string("tool=") + state + " sel=" + std::to_string(selected) + (items.empty() ? "" : " items=" + items);
}
} // namespace sbo::class_wheel
