// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// What other modules' parts read of online/session/nopause_game.inc, cut from it whole and in order.
// tick.cpp includes this file right before it.
namespace sbo::pose {
namespace {
// An SB menu is held while the world runs on: the shadow holds a swallowed tag (online/session/nopause.h). The game
// thread writes it. The status line's nopause_held and the shared quests' host hold (story_game.inc) read it.
std::atomic<bool> nopause_held{false};
} // namespace
} // namespace sbo::pose
