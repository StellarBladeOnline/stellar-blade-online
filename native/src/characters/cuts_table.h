// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Written by tools/characters/cuts_table.py from tools/characters/data/cuts.json: do not edit. kCutSuits: the
// suits of EVE that have Lily cuts in the container zSBO_LilyCuts_P, by asset name. kSharedCuts: those whose one
// cut serves every Lily row (no skin material: the folder all). characters/cut.h finds a suit in either text
// form of its mesh path. The cut's path: /Game/Art/Character/SBO/LilyCuts/<the row's skin group or all>/
// <asset>.<asset>.
#pragma once

#include <cstddef>

namespace sbo::charcut {

constexpr const char *kCutSuits[] = {
    "CH_P_EVE_09",
    "CH_P_EVE_10",
    "CH_P_EVE_20",
    "CH_P_EVE_49",
    "CH_P_EVE_50",
    "CH_P_EVE_Fusion",
    "CH_P_EVE_Fusion_NoAcc",
};
constexpr size_t kCutSuitCount = 7;
constexpr const char *kSharedCuts[] = {
    "CH_P_EVE_10",
};
constexpr size_t kSharedCutCount = 1;

} // namespace sbo::charcut
