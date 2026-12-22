// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Whether our EVE finished the story: the achievement Nest_Ending (AchievementTable ID 10144, one row for every ending)
// is in her FSBActor's set of completed achievements. Read through a read function only (read(address, out, n), false
// when the memory is unreadable; a fake image in tests/native/story/escalation/ending_test.cpp). It never calls the
// game and never writes. The game's own test, mirrored here, all read on build 26123051:
//   - FUN_141a31820 (actor, alias) finds the row's ID, then FUN_141a31480 gives the container: the pointer at the
//     FSBActor's +0x2670, 0 for an actor whose byte +0x49a is 0 (the caller's to check before it hands in the pointer);
//   - FUN_141a340c0 (container, ID) looks the ID up and only its presence counts: elements' array at +0x58, their count
//     at +0x60, the free count at +0x8c (equal: empty), the hash's inline bucket at +0x90, the hash's array at +0x98
//     when it has one, its size at +0xa0; the bucket is ID & (size - 1). An element is 0x28 bytes, its ID at +0, the
//     next element's index in its bucket at +0x20, -1 at the end.
// A torn read while the game changes the set ends in unread, never in a loop. No Windows types.
// For the caller: the FSBActor owns the container (made in FUN_141a692b0, let go in FUN_141a59970). So the way to it is
// walked again at each read and its pointer is never kept. After a load FUN_141cf1620 fills the set through one message
// an entry. A read before that gives 0 on a finished save, so a 0 is never final: story/escalation/tier.lua waits until
// an answer stood for 3 s and takes a later one. No FSBActor, byte or container: no ending= line.
#pragma once

#include <cstddef>
#include <cstdint>

#include "game/memory.h" // plausible, get

namespace sbo::escalation {

constexpr int32_t kNestEnding = 10144;
constexpr size_t kContainer = 0x2670, kActorSet = 0x49a; // On the FSBActor.
constexpr size_t kSet = 0x58, kSetCount = 8, kSetFree = 0x34, kSetHash = 0x38, kSetHashArray = 0x40,
                 kSetHashSize = 0x48, kSetHeader = 0x50;
constexpr size_t kElement = 0x28, kElementNext = 0x20;
constexpr int32_t kMaxElements = 1 << 20;

// 1: the achievement id is in the container's set, 0: it is not, -1: unread (a failed read or an implausible value).
template <class Read> int completed(uint64_t container, int32_t id, Read &&read) {
  uint8_t h[kSetHeader];
  if (!game::plausible(container) || !read(container + kSet, h, sizeof h))
    return -1;
  const uint64_t data = game::get<uint64_t>(h, 0), array = game::get<uint64_t>(h, kSetHashArray);
  const int32_t count = game::get<int32_t>(h, kSetCount), free = game::get<int32_t>(h, kSetFree),
                size = game::get<int32_t>(h, kSetHashSize);
  if (count < 0 || count > kMaxElements || free < 0 || free > count)
    return -1;
  if (count == free)
    return 0;
  if (size <= 0 || size > kMaxElements || (size & (size - 1)) || (!array && size > 1) || !game::plausible(data) ||
      (array && !game::plausible(array)))
    return -1;
  int32_t index = -1;
  if (!read((array ? array : container + kSet + kSetHash) + uint64_t(uint32_t(id) & uint32_t(size - 1)) * 4, &index, 4))
    return -1;
  for (int32_t steps = 0; index != -1; ++steps) {
    uint8_t e[kElement];
    if (index < 0 || index >= count || steps >= count || !read(data + uint64_t(index) * kElement, e, sizeof e))
      return -1;
    if (game::get<int32_t>(e, 0) == id)
      return 1;
    index = game::get<int32_t>(e, kElementNext);
  }
  return 0;
}

// The kill achievements that end five story missions (missions.h), AchievementTable rows of build 26123051. Each has
// bMaintainNewGamePlus false (row byte +0xe4, read by FUN_141cfa010), so New Game+ does not carry it.
constexpr int32_t kKills[] = {
    900124, // Kill_Character_DED_M_Opener_01: Abaddon, Eidos 7 (DED10)
    900125, // Kill_Character_DED_M_GrubShooterElite_01: the Corrupter, Eidos 7 (DED20)
    900138, // Kill_Character_SE_M_WeaponMasterA_01: the second Belial fight, Raphael Space Center (SE_06)
    900130, // Kill_Character_UME_M_Sawshark_01: the Stalker, Matrix 11
    900131, // Kill_Character_UME_M_SkullJuggernaut_01: the Juggernaut, Matrix 11
};
constexpr int kKillCount = int(sizeof kKills / sizeof kKills[0]);

// Bit i set: kKills[i] is in the container's set. -1: one of them unread.
template <class Read> int kills(uint64_t container, Read &&read) {
  int out = 0;
  for (int i = 0; i < kKillCount; ++i) {
    const int found = completed(container, kKills[i], read);
    if (found < 0)
      return -1;
    out |= found << i;
  }
  return out;
}

} // namespace sbo::escalation
