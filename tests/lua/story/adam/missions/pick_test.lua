-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/missions/pick.lua: the squad's tier is the lowest top ({4,2,3} gives 2), none with a member without one;
-- a step stays within 1..max; a mission's state at a tier, locked naming the one to finish first (12 for a finale).
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Pick=require('story.adam.missions.pick')
assert(Pick.common_tier({4,2,3})==2,'tops 4, 2, 3 give 2')
assert(Pick.common_tier({5})==5,'solo: the top')
assert(Pick.common_tier({4,nil,3,n=3})==nil,'a member without a record: none')
assert(Pick.common_tier({})==nil,'no member: none')
assert(Pick.step(2,1,2)==nil and select(2,Pick.step(2,1,2))=='high','right past the max is refused')
assert(Pick.step(1,-1,2)==nil and select(2,Pick.step(1,-1,2))=='low','left past 1 is refused')
assert(Pick.step(2,-1,2)==1 and Pick.step(1,1,2)==2)
local done={[1]={[1]=true,[2]=true,[3]=true}} -- done_at[t][i]
local open={[1]=true,[2]=true,[3]=true,[4]=true}
local o={open=function(i) if open[i] then return true end return false,'previous' end,
    done_at=function(i,t) return (done[t] or {})[i]==true end}
assert(Pick.state(3,1,o)=='done','tier 1: mission 3 done')
assert(Pick.state(3,2,o)=='open','tier 2: mission 3 open, not done there')
assert(Pick.state(4,1,o)=='open')
local s,before=Pick.state(5,1,o); assert(s=='locked' and before==4,'mission 5 with 4 undone: locked, names 4')
assert(Pick.COUNT==15 and Pick.FINALE==13)
s,before=Pick.state(14,1,o); assert(s=='locked' and before==12,'a finale names mission 12')
assert(Pick.clears(1,o)==3 and Pick.clears(2,o)==0,'what counts at a tier')
for i=1,12 do done[1][i]=true end
assert(Pick.clears(1,o)==12)
done[1][13],done[1][15]=true,true; assert(Pick.clears(1,o)==Pick.FINALE,'two finales count once')
print('adam_pick_test ok')
