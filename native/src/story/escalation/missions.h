// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// missions() is story.escalation's copy of story.quests' walk of the quest unit (story/quests/own.h's look).
//
// The state of each story mission on the loaded coop save: the main quests Quest_Epic_01 to Quest_Epic_13 (QuestTable
// IDs 14 to 26) in the local player's quest unit, then the story's end (ending.h). Reads only, through a Game:
// read(address, out, n), thread() and unit(manager), FUN_141c5fad0. That getter makes the world when it is missing, so
// the world is read first. A finished quest stays in the unit's ID map and a load puts it back with its state
// (FUN_141c5c400, FUN_141c58ca0). The map is empty while a save loads (FUN_141c5a760 clears it), so all 0 is never proof
// that no mission was started: story/escalation/ decides what a read counts for.
//
// The offsets are game/quests/engine.h's: Ghidra, build 26123051, 2026-12-14. No Windows types.
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstring>
#include <string>

#include "game/memory.h"        // plausible(), get(), kImageBase
#include "game/quests/engine.h" // the globals, the unit's and the quest's offsets

namespace sbo::escalation {

constexpr int32_t kFirstMission = 14, kLastMission = 26; // Quest_Epic_01's and Quest_Epic_13's ID.
constexpr int kMissions = 14;                            // Those 13 quests, then the ending.
constexpr uint32_t kMissionsUnread = ~0u;
constexpr uint64_t kUnitOf = 0x141c5fad0; // The local player's quest unit, or 0.

// The missions as one word, 2 bits each from bit 0: 0 not held, 1 held and not done, 2 done. kMissionsUnread when one
// of them cannot be read and off a coop save. coop: a coop save is loaded; ending: ending.h's answer, -1 unread.
template <class Game> uint32_t missions(Game &g, uint64_t base, bool coop, int ending) {
  const auto get = [&g](uint64_t at, auto &out) { return g.read(at, &out, sizeof out); };
  const auto global = [base](uint64_t address) { return base + (address - quest::kImageBase); };
  uint32_t logic = 0;
  uint64_t world = 0, manager = 0;
  if (!coop || ending < 0 || !get(global(quest::kLogicThread), logic) ||
      (logic && g.thread() == logic) || !get(global(quest::kWorldGlobal), world) ||
      !get(global(quest::kManagerGlobal), manager) || !game::plausible(world) || !game::plausible(manager))
    return kMissionsUnread;
  const uint64_t unit = g.unit(manager);
  uint8_t u[quest::kUnitRead];
  if (!game::plausible(unit) || !g.read(unit, u, sizeof u))
    return kMissionsUnread;
  const uint64_t data = game::get<uint64_t>(u, quest::kMapData), heap = game::get<uint64_t>(u, quest::kMapBitsHeap);
  const int32_t num = game::get<int32_t>(u, quest::kMapNum), bits = game::get<int32_t>(u, quest::kMapNumBits);
  const int32_t slots = num < bits ? num : bits;
  if (!game::get<uint32_t>(u, quest::kOwner) || num < 0 || bits < 0 || num > quest::kMaxSlots ||
      bits > quest::kMaxSlots || (slots > 0 && !game::plausible(data)) ||
      (heap ? !game::plausible(heap) : bits > quest::kInlineBits))
    return kMissionsUnread;
  uint32_t words[quest::kMaxSlots / 32] = {};
  const size_t nwords = (size_t(slots) + 31) / 32;
  if (!heap)
    std::memcpy(words, u + quest::kMapBits, 16);
  else if (nwords && !g.read(heap, words, 4 * nwords))
    return kMissionsUnread;
  uint32_t out = uint32_t(ending ? 2 : 0) << 2 * (kMissions - 1);
  for (int32_t s = 0; s < slots; ++s) {
    if (!(words[s / 32] >> (s % 32) & 1)) // A free slot keeps its old key and quest.
      continue;
    const uint64_t element = data + quest::kElement * uint64_t(s);
    int32_t id = 0, state = 0;
    uint64_t object = 0, vtable = 0;
    if (!get(element, id))
      return kMissionsUnread;
    if (id < kFirstMission || id > kLastMission)
      continue;
    if (!get(element + 8, object) || !game::plausible(object) || !get(object, vtable) ||
        vtable != global(quest::kQuestVtable) || !get(object + quest::kQuestState, state) || state < -1 ||
        state > quest::kFailed)
      return kMissionsUnread;
    out |= uint32_t(quest::complete(int8_t(state)) ? 2 : 1) << 2 * (id - kFirstMission);
  }
  return out;
}

// sbo-status.txt's line: missions=<14 digits, the first mission first>, or missions=- when not read.
inline std::string missions_line(uint32_t word) {
  if (word == kMissionsUnread)
    return "missions=-";
  std::string line = "missions=";
  for (int i = 0; i < kMissions; ++i)
    line += char('0' + (word >> 2 * i & 3));
  return line;
}

} // namespace sbo::escalation
