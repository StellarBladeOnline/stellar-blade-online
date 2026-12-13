-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The tier traits' batch as native/src/fight/tiers/traits_rows.h writes it, for core/enemy.lua's read-back: ROWS
-- {table, name, ID, checks}, each check {field, kind, value, changed} (core/enemy.lua's kinds).
-- tests/lua/fight/tiers/rows_test.lua checks that it says what the header writes. STOMP and QUAKE: the rows the
-- Brute's stomp and the Juggernaut's quake fire on EVE (traits.lua, through hurt.lua).
-- row() adds the donor's shape (traits_rows.h), which no patch writes: the player as the target, no eventor, no
-- condition and no caster. SB's handler 0x141c9e690 reads these fields, so an SB update that changes the donor refuses
-- the stomp and the quake. Read in Ghidra on build 26123051: the fields in the row's params (FStructParams 0x146db3700:
-- ToTarget +0x1c, EventorType +0x1d, EventCondition +0x28, EventConditionGroup +0x30, ToCaster +0x38) and the enums'
-- values (0x145e29de0 ZoneEvent_ActorTargetToPlayer 0, 0x145e29e50 ZoneEventEventorType_None 0, 0x145e29e80
-- ESBZoneEventActorCaster_None 0). The two tag names (+0x20, +0x3c) are read for another target or caster only.
local R={}
R.STOMP,R.QUAKE='SBOTier_Hurt05','SBOTier_Hurt10'
local function row(name,id,alias,changed)
    return {'EventActorEffectTable',name,id,{{'ActorEffectAlias','n',alias,changed},{'ToTarget','e',0},
        {'EventorType','e',0},{'EventCondition','n','None'},{'EventConditionGroup','n','None'},{'ToCaster','e',0}}}
end
R.ROWS={row(R.STOMP,9100001,'HPPercentRateDamage5',true),row(R.QUAKE,9100002,'HPPercentRateDamage10',false)}
return R
