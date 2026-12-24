// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// missions() is story.escalation's copy of story.quests' walk of the quest unit (story/quests/own.h's look).
//
// The state of each of the 15 story missions on the loaded coop save or Online save (read_kind()), from the local
// player's quest unit, the kill
// achievements (ending.h's kills()) and the story's end (ending.h). Reads only, through a Game:
// read(address, out, n), thread() and unit(manager), FUN_141c5fad0. That getter makes the world when it is missing, so
// the world is read first. A finished quest stays in the unit's ID map and a load puts it back with its state
// (FUN_141c5c400, FUN_141c58ca0). The map is empty while a save loads (FUN_141c5a760 clears it), so all 0 is never proof
// that no mission was started: story/escalation/ decides what a read counts for.
// A mission is held while its quest is in the map. A whole quest is done once it is complete. A mission that ends at a
// boss is done once the kill achievement is in the set. That counts only while its quest is held: the set of the last
// save may still stand while a load cleared the quests. On a coop save the three finales (save Lily, kill Lily, kill the
// Elder) all read the story's end: any ending counts for all three. On the Online save each one reads its own quest: a
// finale's start holds Quest_Epic_13, the boss gives the finale's quest and its end film completes that one only.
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

constexpr int kMissions = 15; // 15 at most: missions()'s word holds 2 bits each and ~0 is unread.
constexpr int kFinale = 12;   // The index of the first finale.
constexpr uint32_t kMissionsUnread = ~0u;
constexpr uint64_t kUnitOf = 0x141c5fad0; // The local player's quest unit, or 0.

// The save loaded: the player's own or none, a coop save, or the Online save.
enum class Kind { none, coop, online };

// One mission. quest: the QuestTable ID whose hold makes it held. also: another quest whose hold counts too, 0 none.
// kill: the index in ending.h's kKills whose completion is done, -1 when the quest's completion is.
struct Mission {
  int32_t quest, also;
  int kill;
};
constexpr Mission kMission[kMissions] = {
    {14, 15, 0},  // 1 Eidos 7 to Abaddon: Quest_Epic_01 or Quest_Epic_02 (a replay save starts at 02), 900124
    {15, 0, 1},   // 2 Eidos 7 to the Corrupter: Quest_Epic_02, 900125
    {15, 0, -1},  // 3 Eidos 7 to Gigas: Quest_Epic_02 (Scavenger Adam)
    {17, 0, -1},  // 4 Quest_Epic_04 (Altess Levoire)
    {19, 0, 3},   // 5 Matrix 11 to the Stalker: Quest_Epic_06, 900130
    {19, 0, 4},   // 6 Matrix 11 to the Juggernaut: Quest_Epic_06, 900131
    {19, 0, -1},  // 7 Matrix 11 to Tachy: Quest_Epic_06 (Alpha Signal)
    {21, 0, -1},  // 8 Quest_Epic_08 (Abyss Levoire)
    {30, 0, -1},  // 9 Quest_Epic_Hidden (Secret Garden)
    {23, 0, 2},   // 10 Spire 4 to the second Belial fight: Quest_Epic_10, 900138
    {23, 0, -1},  // 11 Spire 4 to the end: Quest_Epic_10 (Eye of the Hurricane)
    {25, 0, -1},  // 12 Quest_Epic_12 (Last Fragment)
    // The finales, read on the Online save only. On a coop save they are the story's end.
    {27, 26, -1}, // 13 Save Lily: Quest_Epic_14_1 or Quest_Epic_13
    {28, 26, -1}, // 14 Kill Lily: Quest_Epic_14_2 or Quest_Epic_13
    {29, 26, -1}, // 15 Kill the Elder: Quest_Epic_14_3 or Quest_Epic_13
};
constexpr int32_t kLastQuest = 30; // The highest ID above.

// Whether the quest of that ID is read for a mission on that save.
constexpr bool wanted(int32_t id, Kind kind) {
  for (int i = 0; i < (kind == Kind::online ? kMissions : kFinale); ++i)
    if (id > 0 && (id == kMission[i].quest || id == kMission[i].also))
      return true;
  return false;
}

// The save of that slot line (game/slot.h's line()): a coop save, or the Online save, where the SBO server's
// mission record takes the run's mission done (story/escalation/online.lua). none on the player's own saves: the
// missions are not read there.
inline Kind read_kind(const std::string &slot_line) {
  return slot_line.rfind("slot=coop ", 0) == 0     ? Kind::coop
         : slot_line.rfind("slot=online ", 0) == 0 ? Kind::online
                                                   : Kind::none;
}

// The missions as one word, 2 bits each from bit 0: 0 not held, 1 held and not done, 2 done. kMissionsUnread when one
// of them cannot be read and off a coop or the Online save. kind: read_kind() of the save loaded; ending: ending.h's
// answer, -1 unread, for a coop save only; kills: ending.h's kills(), -1 unread.
template <class Game> uint32_t missions(Game &g, uint64_t base, Kind kind, int ending, int kills) {
  const auto get = [&g](uint64_t at, auto &out) { return g.read(at, &out, sizeof out); };
  const auto global = [base](uint64_t address) { return base + (address - quest::kImageBase); };
  uint32_t logic = 0;
  uint64_t world = 0, manager = 0;
  if (kind == Kind::none || (kind == Kind::coop && ending < 0) || kills < 0 ||
      !get(global(quest::kLogicThread), logic) || (logic && g.thread() == logic) ||
      !get(global(quest::kWorldGlobal), world) || !get(global(quest::kManagerGlobal), manager) ||
      !game::plausible(world) || !game::plausible(manager))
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
  uint8_t held[kLastQuest + 1] = {}; // By quest ID: 0 not held, 1 held and not done, 2 complete.
  for (int32_t s = 0; s < slots; ++s) {
    if (!(words[s / 32] >> (s % 32) & 1)) // A free slot keeps its old key and quest.
      continue;
    const uint64_t element = data + quest::kElement * uint64_t(s);
    int32_t id = 0, state = 0;
    uint64_t object = 0, vtable = 0;
    if (!get(element, id))
      return kMissionsUnread;
    if (!wanted(id, kind))
      continue;
    if (!get(element + 8, object) || !game::plausible(object) || !get(object, vtable) ||
        vtable != global(quest::kQuestVtable) || !get(object + quest::kQuestState, state) || state < -1 ||
        state > quest::kFailed)
      return kMissionsUnread;
    held[id] = quest::complete(int8_t(state)) ? 2 : 1;
  }
  uint32_t out = 0;
  for (int i = 0; i < kMissions; ++i) {
    const Mission &m = kMission[i];
    uint32_t digit = 0;
    if (i >= kFinale && kind == Kind::coop)
      digit = ending ? 2 : 0;
    else if (held[m.quest] || (m.also && held[m.also]))
      digit = m.kill >= 0 ? (kills >> m.kill & 1 ? 2 : 1) : held[m.quest] == 2 ? 2 : 1;
    out |= digit << 2 * i;
  }
  return out;
}

// sbo-status.txt's line: missions=<15 digits, the first mission first>, or missions=- when not read.
inline std::string missions_line(uint32_t word) {
  if (word == kMissionsUnread)
    return "missions=-";
  std::string line = "missions=";
  for (int i = 0; i < kMissions; ++i)
    line += char('0' + (word >> 2 * i & 3));
  return line;
}

} // namespace sbo::escalation
