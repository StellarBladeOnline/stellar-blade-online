-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Lily cut list (characters/cuts.lua, written by tools/characters/cuts_table.py): a suit's cut for a Lily row is
-- the one of the row's skin group (lily_shower takes lily_rainy's, lily_dayoff lily_offduty's); a cloth-only suit has
-- one cut for every row; a suit without cuts, a row that is not Lily's and an unknown path give nil; each cut is known
-- as one, the suit itself is not.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Cuts=require('characters.cuts')
local Roster=require('characters.roster')
local S20='/Game/Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20.CH_P_EVE_20'
local S10='/Game/Art/Character/PC/CH_P_EVE_10/CH_P_EVE_10.CH_P_EVE_10'
assert(Cuts.of(S20,'lily_shower')=='/Game/Art/Character/SBO/LilyCuts/lily_rainy/CH_P_EVE_20.CH_P_EVE_20')
assert(Cuts.of(S20,'lily_dayoff')=='/Game/Art/Character/SBO/LilyCuts/lily_offduty/CH_P_EVE_20.CH_P_EVE_20')
assert(Cuts.of(S20,'lily')=='/Game/Art/Character/SBO/LilyCuts/lily/CH_P_EVE_20.CH_P_EVE_20')
for _,id in ipairs(Roster.list) do
    local row=Roster.get(id)
    if row.of=='lily' then
        assert(Cuts.of(S10,id)=='/Game/Art/Character/SBO/LilyCuts/all/CH_P_EVE_10.CH_P_EVE_10',id)
        assert(Cuts.of(S20,id),id)
    else
        assert(Cuts.of(S20,id)==nil,id)
    end
end
-- CH_P_EVE_12 has no game file (P-3), so no cut; CH_P_EVE_37 has one since run 2 of plan C
assert(Cuts.of('/Game/Art/Character/PC/CH_P_EVE_12/CH_P_EVE_12.CH_P_EVE_12','lily')==nil)
assert(Cuts.of('/Game/Art/Character/PC/CH_P_EVE_37/CH_P_EVE_37.CH_P_EVE_37','lily')=='/Game/Art/Character/SBO/LilyCuts/lily/CH_P_EVE_37.CH_P_EVE_37')
assert(Cuts.of(nil,'lily')==nil and Cuts.of(S20,nil)==nil)
assert(Cuts.is('/Game/Art/Character/SBO/LilyCuts/lily_yorha/CH_P_EVE_49.CH_P_EVE_49'))
assert(Cuts.is('/Game/Art/Character/SBO/LilyCuts/all/CH_P_EVE_10.CH_P_EVE_10'))
assert(not Cuts.is(S20) and not Cuts.is(nil))
print('characters_cuts_test ok')
