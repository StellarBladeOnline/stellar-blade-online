-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The tier traits' batch as native/src/fight/tiers/traits_rows.h writes it, for core/enemy.lua's read-back: ROWS
-- {table, name, ID, checks}, each check {field, kind, value, changed} (core/enemy.lua's kinds).
-- tests/lua/fight/tiers/rows_test.lua checks that it says what the header writes. STOMP and QUAKE: the rows the
-- Brute's stomp and the Juggernaut's quake fire on EVE (traits.lua, through hurt.lua).
local R={}
R.STOMP,R.QUAKE='SBOTier_Hurt05','SBOTier_Hurt10'
R.ROWS={
    {'EventActorEffectTable',R.STOMP,9100001,{{'ActorEffectAlias','n','HPPercentRateDamage5',true}}},
    {'EventActorEffectTable',R.QUAKE,9100002,{{'ActorEffectAlias','n','HPPercentRateDamage10',false}}},
}
return R
