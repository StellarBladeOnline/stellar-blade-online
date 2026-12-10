// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Written by hand: two rows need no generator and no data file.
// The tier traits' batch (kTraitsRecipe; mod/.../fight/tiers/rows.lua lists the same rows for the read-back): the two
// EventActorEffectTable rows the Brute's stomp and the Juggernaut's quake (fight/tiers/traits.lua) fire on EVE through
// SBBlueprintLibrary's CreateSBZoneEvent of kind 2. They copy Survival Protocol's RL_HZ_E_Hurt05 and RL_HZ_E_Hurt10
// (SP v0.1.8's RoguelikeMode_P: ActorEffectAlias HPPercentRateDamage5 and HPPercentRateDamage10, ToTarget
// ZoneEvent_ActorTargetToPlayer, no condition), under names and IDs of their own, so they need neither SP's pak nor
// SP's batches and go in beside them.
//
// How kind 2 runs (read in Ghidra on build 26123051): SB's zone event switch sends case 2
// (ZoneEvent_AttachActorEffect, its name at 0x145e4e1b0) to 0x141c9e690, which finds the EventActorEffectTable row by
// the event's name (0x141cb55d0), reads its ToTarget (row +0x1c) and EventorType (+0x1d) and puts its ActorEffectAlias
// on the target. No ZoneEventTable row is read, so the batch adds none.
//
// The donor AYL_01_E_ActorEff_009 is a shipped row of that shape (build 26123051's dump: ActorEffectAlias
// HPPercentRateDamage10, ToTarget ZoneEvent_ActorTargetToPlayer, EventorType None, no tag, no condition). Both rows
// copy it and write ActorEffectAlias. HPPercentRateDamage5 and HPPercentRateDamage10 are shipped EffectTable rows.
// IDs 9100001 and 9100002 are free: the table's highest shipped ID is 1059 and SP's batches use 1060 to 977552. An SB
// update that takes one refuses the batch (Why::id). Offsets read in Ghidra on build 26123051 from the property params:
// SBZoneEventActorEffectTableProperty (FStructParams 0x146db3700, 0x50 bytes) Id +0x10, ActorEffectAlias +0x14 (its
// params 0x145e02b10, name 0x145dd7da8).
#pragma once

#include "rows/rows.h"

namespace sbo::lion {

constexpr Patch kTraitsPatches[] = {
    // SBOTier_Hurt05
    {0x14, Kind::name, 0, "HPPercentRateDamage5"}, // ActorEffectAlias
    // SBOTier_Hurt10
    {0x14, Kind::name, 0, "HPPercentRateDamage10"}, // ActorEffectAlias, the donor's
};
constexpr Row kTraitsRecipe[] = {
    {Table::aeffect, "SBOTier_Hurt05", "AYL_01_E_ActorEff_009", 9100001u, 0, 1},
    {Table::aeffect, "SBOTier_Hurt10", "AYL_01_E_ActorEff_009", 9100002u, 1, 1},
};
constexpr size_t kTraitsRows = sizeof kTraitsRecipe / sizeof kTraitsRecipe[0];
static_assert(kTraitsRows < 256, "a row index fits a byte");
constexpr Batch kTraits{"traits", kTraitsRecipe, kTraitsRows, kTraitsPatches};
// The rows the stomp and the quake fire.
constexpr char kTraitsStomp[] = "SBOTier_Hurt05";
constexpr char kTraitsQuake[] = "SBOTier_Hurt10";

} // namespace sbo::lion
