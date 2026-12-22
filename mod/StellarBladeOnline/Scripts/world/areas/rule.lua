-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/areas/rule.lua: which areas an Online character may be in (Schizo, 17 Dec). The Wasteland (WasteLandA) opens
-- once story mission 3 (Eidos 7 to Gigas) is done at any tier, the Great Desert (WasteLandB) once mission 7 (Matrix 11 to
-- Tachy) is. SBO Xion is always open. SB's own Xion is open too until MotherSphere says whether it is a place in Online (Q2).
-- The rule holds on the Online save only: off it every area is open. Pure.
local Rule={}
-- Each area in order: id (the world FName of core/worlds.lua; SBOXion is SBO's name for its hub) and after (the story
-- mission that opens it, nil: always open).
Rule.AREAS={
    {id='SBOXion'},
    {id='Xion'}, -- shortcut: open while Q2 is open, close it if MotherSphere answers SBO Xion only.
    {id='WasteLandA',after=3},
    {id='WasteLandB',after=7},
}
Rule.BY={}
for _,a in ipairs(Rule.AREAS) do Rule.BY[a.id]=a end
-- Whether area id is open: true or false; nil for an id the rule does not know. online: whether this is the Online
-- save. ever(i): whether mission i was done at any tier (story.escalation's ever_done), nil when not known. Not known
-- counts as not done, so in Online nothing past Xion opens until the tier ledger answers.
function Rule.open(id,online,ever)
    local a=Rule.BY[id]
    if not a then return nil end
    if not online or not a.after then return true end
    return ever~=nil and ever(a.after)==true
end
-- The ids of the open areas, in AREAS order.
function Rule.list(online,ever)
    local out={}
    for _,a in ipairs(Rule.AREAS) do if Rule.open(a.id,online,ever) then out[#out+1]=a.id end end
    return out
end
return Rule
