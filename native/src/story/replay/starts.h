// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Where each story mission starts, one row per mission. replay.h writes a row's map, camp and place into a save.
// quest.h asks the game for its quest. A mission without a row has no start: replay.h's build() refuses it.
// tests/native/story/replay/: replay_test.cpp, ask_test.cpp and quest_test.cpp use the rows.
#pragma once

#include <cstdint>

namespace sbo::replay {

struct Start {
  int mission;            // 1 to 15, story/escalation/missions.h's order.
  const char *map, *camp; // The save's MapName, the level of a WorldTable row. Its camp, a ZoneEnvSpawnTable row.
  float place[3], yaw;    // Where EVE stands (cm) and her yaw (degrees).
  const char *zone;       // The start of the name of each zone in which the quest is asked for.
  uint32_t quest;         // Its ID in QuestTable.
};
inline constexpr Start kStarts[] = {
    // Eidos 7. The camp and the place are those a first-run save holds there: CampEnvSpawnAlias DED10_EnvS_158, and the
    // location and yaw kept for DED10_Camp_00, the landing spot. Every zone that starts with Zone_DED, so Eidos 9's
    // Zone_DED40 too. Quest_Epic_02.
    {1, "F02", "DED10_EnvS_158", {44642.76171875f, -88091.546875f, 15031.5390625f}, 78.22325897216797f, "Zone_DED", 15},
};
// Mission 1's row: the replay save's own (sbo replay eidos7) and, until a request names a mission, the Online start's.
inline constexpr const Start &kEidos7 = kStarts[0];

// The row of a mission, or null: it has no start.
constexpr const Start *start_of(int mission) {
  for (const Start &s : kStarts)
    if (s.mission == mission)
      return &s;
  return nullptr;
}

} // namespace sbo::replay
