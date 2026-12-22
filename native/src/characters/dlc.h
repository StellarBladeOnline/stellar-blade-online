// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SB's view of the characters' items for our EVE, for sbo character's pick and the greyed entries of the creator and
// of sbo character list (characters/sb.lua reads it through sbo_char_items, one character a call):
//   - the item in her equip slot 5 (NanoSuit): SB's equipped map at FSB +0x3e8, found with SB's own find
//     FUN_141a9aa60(map, &index, slot) (D and A: elements of 0x160 bytes, the key at +0, the next index at +0x158),
//     its alias FName at element +0x28 (online/lobby/preset.h's kSlotAlias, closet/sb_equip.h's kAlias);
//   - per SBOChar_ item of the batch (kCharacters' ItemTable rows, in their order) whether she holds it: SB's held
//     count by alias FUN_141be1580(bucket, &alias) (D and A: the bucket's alias map at +0x90, each instance's count
//     summed), on her inventory bucket FUN_141ad8490(logic singleton, 1, GUID) (D and A: RCX singleton, EDX type, R8D
//     GUID);
//   - whether the item's ValidConditionGroup passes for her, the way SB's add of a saved item tests it
//     (FUN_141bdc870, A 0x141bdc9ed to 0x141bdca2f): the condition manager (global 0x1470373b8, which its getter
//     FUN_141a98da0 reads, A 0x141a98da4) builds the group, FUN_141c8c820(manager, &out, group FName by value,
//     FSB + 0x10), then FUN_141c8bda0(out.object, FSB + 0x10) tests it (AL nonzero passes) and FUN_140e39af0(&out)
//     releases the shared pointer (A: the controller's count at +8, XADD -1). A group SB cannot build passes, as in
//     SB's add (JZ 0x141bdca13 to the add). The group is the one the batch writes at ItemTable +0x1ac.
// Her FSB: the logic actor of her GUID (client 0x1470373f8 +0x58, read by SB's load restore at 0x141fe2cf4 for
// FindActor; game/slot.h's kPlayerGuid) through FindActor FUN_141ad7cf0 on the logic singleton (global 0x1470373e0,
// its getter FUN_141a98a30, A 0x141a98a34), then +0x60 (A 0x141bdc9e0). The getters allocate when their global is
// null: G reads the globals and calls nothing while one is null.
// The text: '<slot 5> <pairs>', slot 5 the alias, '-' for none or None, '?' unread; then two digits per item, held
// (0 none, 1 one or more) then pass (0 fails, 1 passes), each '2' when unread; 'none' while her FSB or bucket is not
// there. The addresses are for Stellar Blade's Steam build 26123051. No Windows call here:
// tests/native/characters/dlc_test.cpp checks it.
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstring>

#include "characters/characters_rows.h"

namespace sbo::chardlc {

constexpr uint64_t kClient = 0x1470373f8, kLogicSingleton = 0x1470373e0, kConditions = 0x1470373b8;
constexpr uint64_t kFindActor = 0x141ad7cf0, kFindBucket = 0x141ad8490, kHeld = 0x141be1580, kSlotFind = 0x141a9aa60,
                   kBuild = 0x141c8c820, kTest = 0x141c8bda0, kRelease = 0x140e39af0;
constexpr size_t kPlayerGuid = 0x58, kLogicFsb = 0x60, kFsbContext = 0x10, kEquipped = 0x3e8, kSlotElement = 0x160,
                 kSlotAlias = 0x28;
constexpr int32_t kInventory = 1, kNanoSuit = 5;
constexpr uint32_t kGroupField = 0x1ac; // ItemTable ValidConditionGroup (params 0x145e0d400).
// None's FName comparison index: SB's add compares the row's group with it (A 0x141bdc9a0, MOV ECX,[0x147017b00]).
constexpr uint64_t kNoneName = 0x147017b00;
constexpr size_t kMaxItems = 32;

// The batch's items: alias and condition group (null for none), in kCharacters' order.
struct Entry {
  const char *alias = nullptr, *group = nullptr;
};
inline size_t entries(Entry *out, size_t cap) {
  size_t n = 0;
  for (size_t r = 0; r < lion::kCharacters.count && n < cap; ++r) {
    const lion::Row &row = lion::kCharacters.rows[r];
    if (row.table != lion::Table::item)
      continue;
    out[n] = Entry{row.name, nullptr};
    for (uint16_t p = row.first; p < row.first + row.count; ++p)
      if (lion::kCharacters.patches[p].at == kGroupField && lion::kCharacters.patches[p].kind == lion::Kind::name)
        out[n].group = lion::kCharacters.patches[p].text;
    ++n;
  }
  return n;
}

// G: bool ready() (her FSB, bucket and the condition manager are there); uint64_t name(const char *) (0: not made);
// int held(uint64_t alias) (-1 unread); int pass(uint64_t group) (0, 1, -1 unread); int slot5(char *out, size_t cap)
// (the alias's length, 0 for none, -1 unread).
template <class G> size_t text(G &g, char *out, size_t cap) {
  size_t len = 0;
  const auto put = [&](const char *s, size_t n) {
    for (size_t k = 0; k < n && len + 1 < cap; ++k)
      out[len++] = s[k];
  };
  if (cap)
    out[0] = 0;
  if (!g.ready()) {
    put("none", 4);
  } else {
    char alias[256];
    const int n = g.slot5(alias, sizeof alias);
    if (n < 0)
      put("?", 1);
    else if (n == 0)
      put("-", 1);
    else
      put(alias, size_t(n));
    put(" ", 1);
    Entry e[kMaxItems];
    const size_t items = entries(e, kMaxItems);
    for (size_t k = 0; k < items; ++k) {
      const uint64_t name = g.name(e[k].alias);
      const int h = name ? g.held(name) : -1;
      int p = 1;
      if (e[k].group) {
        const uint64_t group = g.name(e[k].group);
        p = group ? g.pass(group) : -1;
      }
      const char two[2] = {h < 0 ? '2' : h > 0 ? '1' : '0', p < 0 ? '2' : p > 0 ? '1' : '0'};
      put(two, 2);
    }
  }
  if (cap)
    out[len] = 0;
  return len;
}

// characters' copy of closet/sb_equip.h's Stream: one character a call (sbo_char_items' result count). At the start
// of a text the caller reads it into buf. Each call then hands 1 + the next character (2 to 128). At its end a call
// hands 1; the next call starts a new text.
struct Stream {
  char buf[512] = {};
  size_t len = 0, at = 0;
  bool open = false;
  template <class Fill> int next(Fill &&fill) {
    if (!open) {
      len = fill(buf, sizeof buf);
      at = 0;
      open = true;
    }
    if (at < len)
      return 1 + int(uint8_t(buf[at++]) & 0x7f);
    open = false;
    return 1;
  }
};

} // namespace sbo::chardlc
