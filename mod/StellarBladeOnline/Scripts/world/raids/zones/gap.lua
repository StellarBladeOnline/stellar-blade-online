-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/gap.lua: the gap rule of the raid zones. A boss above EVE's escalation tier (story.escalation) puts
-- effect rows on her: one tier above, she takes x1.5 and deals 0.25 of her attack rate less; two or more, she takes x6
-- and deals 0.5 less. The rows are our own in EffectTable (the native part's raidgap batch), each 4 s long with its
-- stat given back at its end. So zones/flow.lua puts them on again every 2 s and nothing has to take them off. Pure.
-- The three rows of a gap go on one after the other, so the native rows need one Flag a stat: SBO_RaidGapTake,
-- SBO_RaidGapMelee and SBO_RaidGapRange, each shared by that stat's row of ONE and of FAR. An effect that starts with
-- Overlap Change ends every other running effect of the same row ID or the same Flag (FUN_141ba7560, build 26123051:
-- row +0x10 and +0x14). One Flag for all would leave the last row only.
local Gap={
    -- FinalHPDamageReduceRate (stat 71), PhysicAttackPowerRate (stat 28), RangeAttackPowerRate (stat 31).
    ONE={9103001,9103002,9103003}, -- SBORaid_Take1, SBORaid_Melee1, SBORaid_Range1
    FAR={9103004,9103005,9103006}, -- SBORaid_Take2, SBORaid_Melee2, SBORaid_Range2
}
-- The rows for a boss of raid tier boss against escalation tier own, then the notice's word. Nothing at or below her
-- tier, and nothing with own nil (escalation closed).
function Gap.of(boss,own)
    if not own or boss<=own then return nil end
    if boss==own+1 then return Gap.ONE,'gap1' end
    return Gap.FAR,'gap2'
end
return Gap
