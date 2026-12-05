// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// The save SB takes as the newest of its list, read only, for the online entry's probe (online/entry/entry.lua logs it
// in SBO Xion). In a zone of type 5 SB builds EVE again from that save: the mode dispatcher 0x141c17870 calls
// 0x141c21d10 when the zone row's byte +0x25 is 5. 0x141c21d10 loads the slot 0x141cf3750 picks (PlayerActor, Item
// and AcquisitionSkill). This file makes the same pick from the same list through a read function (ReadProcessMemory on
// the worker, which fails rather than faults; a fake image in tests/native/online/entry/newest_test.cpp) and writes the
// newestsave= status line. It calls no game function and writes nothing. No Windows types.
#pragma once

#include <cstdint>
#include <cstring>
#include <string>

#include "game/memory.h" // plausible(), kImageBase

namespace coop::entry {

constexpr uint64_t kClient = 0x1470373f8; // The client game-flow singleton's pointer (getter 0x141a987d0).
// The client's slot list (a TArray filled from the save files by 0x141cd7310): its data at +0xa08, its count at +0xa10,
// as 0x141cf3750 reads them. The slot the game entered at +0x54 (stored by 0x141cd8230).
constexpr uint64_t kList = 0xa08, kCount = 0xa10, kEntered = 0x54;
// One list entry is 0xa8 bytes. 0x141cf3750 takes, for each entry, the larger of its two int64 times at +0x50 and +0x58
// and returns the slot (int32 at +0x48) of the entry with the largest; a later entry wins only when its time is larger.
constexpr uint64_t kEntrySize = 0xa8, kSlot = 0x48, kTimeA = 0x50, kTimeB = 0x58;
// SaveSlotMaxCount defaults to 5 (0x141cf98f0); more than this many entries is not SB's list.
constexpr int32_t kMaxEntries = 16;

struct Entry {
  int32_t slot = 0;
  int64_t time = 0; // The larger of the two times.
};

// The pick of 0x141cf3750 over count entries: the index of the newest, or -1 for an empty list.
// online/saves/shell.h has its own copy of this pick (online_shell::newest): change both together.
inline int newest(const Entry *list, int32_t count) {
  if (count <= 0)
    return -1;
  int best = 0;
  for (int i = 1; i < count; ++i)
    if (list[i].time > list[best].time)
      best = i;
  return best;
}

// "newestsave=<slot> count=<n> entered=<slot> list=<slot>@<time>,..." for the log, "newestsave=none count=0 ..." for
// an empty list, or "newestsave=? <why>" when a read fails or the list is not plausible. read(address, out, n) returns
// false when the memory is unreadable. Four reads at most.
template <class Read> std::string line(uint64_t base, Read &&read) {
  uint64_t client = 0;
  if (!read(base + (kClient - game::kImageBase), &client, 8))
    return "newestsave=? the client pointer is unreadable";
  if (!client)
    return "newestsave=? no client yet";
  if (!game::plausible(client))
    return "newestsave=? the client pointer is implausible";
  uint8_t head[0x10] = {}; // The TArray: data, count, max.
  int32_t entered = 0;
  if (!read(client + kList, head, sizeof head) || !read(client + kEntered, &entered, 4))
    return "newestsave=? the client is unreadable";
  uint64_t data = 0;
  int32_t count = 0, max = 0;
  std::memcpy(&data, head, 8);
  std::memcpy(&count, head + 8, 4);
  std::memcpy(&max, head + 12, 4);
  if (count < 0 || count > kMaxEntries || count > max || (count && !game::plausible(data)))
    return "newestsave=? the list is implausible (count " + std::to_string(count) + ")";
  Entry list[kMaxEntries];
  uint8_t bytes[kMaxEntries * kEntrySize];
  if (count && !read(data, bytes, size_t(count) * kEntrySize))
    return "newestsave=? the list is unreadable";
  std::string text;
  for (int i = 0; i < count; ++i) {
    const uint8_t *e = bytes + i * kEntrySize;
    int64_t a = 0, b = 0;
    std::memcpy(&list[i].slot, e + kSlot, 4);
    std::memcpy(&a, e + kTimeA, 8);
    std::memcpy(&b, e + kTimeB, 8);
    list[i].time = a > b ? a : b;
    text += (i ? "," : "") + std::to_string(list[i].slot) + "@" + std::to_string(list[i].time);
  }
  const int best = newest(list, count);
  return "newestsave=" + (best < 0 ? std::string("none") : std::to_string(list[best].slot)) +
         " count=" + std::to_string(count) + " entered=" + std::to_string(entered) + " list=" + text;
}

} // namespace coop::entry
