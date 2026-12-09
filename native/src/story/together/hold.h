// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The shared quests' pause hold on a step of hers the host would make (story_game.inc's quest_host_hold, after its
// out-of-game and cutscene holds). ready: the world pause can be read (FreezeGame::ready). paused: SB's world pause
// (a menu or photo mode, FreezeGame::paused). menu_held: an SB menu held while the world runs on (no_pause: the pause
// detour swallowed its tag, so SB never set its pause). Null: no hold.
#pragma once

namespace sbo::together {
inline const char *pause_hold(bool ready, bool paused, bool menu_held) {
  if (!ready)
    return "out of game";
  return paused || menu_held ? "the game paused (a menu or photo mode)" : nullptr;
}
} // namespace sbo::together
