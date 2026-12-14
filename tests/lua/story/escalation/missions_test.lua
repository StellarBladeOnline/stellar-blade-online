-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/missions.lua: what one read of the 14 story missions changes at a tier.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Missions=require('story.escalation.missions')
local NONE,ALL=('0'):rep(14),('1'):rep(14)
assert(Missions.COUNT==14 and Missions.NONE==NONE)
local function s(fresh,done) return {tier=2,cycle=3,fresh=fresh,done=done} end
-- each case: fresh, done, the read, fresh and done after it (nil: nothing changes), finished
for i,c in ipairs({
    {NONE,NONE,('2'):rep(14)},                                     -- done at the opening: not ticked
    {NONE,NONE,'10000000000000',ALL,NONE},                         -- a New Game+ start: each one seen not done
    {NONE,NONE,'21200000000002','01011111111110',NONE},            -- 1 and 0 are both not done
    {ALL,NONE,'22100000000000',ALL,'11000000000000'},              -- seen not done, then done: two at once
    {'01000000000000',NONE,'22222222222222','01000000000000','01000000000000'}, -- only the one seen not done
    {ALL,'11000000000000','10000000000000'},                       -- the next New Game+ takes no tick away
    {ALL,NONE,nil},                                                -- not read
    {ALL,NONE,'02222222222222'},{NONE,NONE,NONE},                  -- no Quest_Epic_01: a load cleared the quests
    {ALL,'11111111111110','22222222222222',ALL,ALL,true},          -- the ending last
    {ALL,'11111101111111','12111120000000',ALL,ALL,true},          -- any order
    {ALL,ALL,nil,nil,nil,true},{ALL,ALL,'10000000000000',nil,nil,true}, -- finished stays, so a raise is tried again
}) do
    local was=s(c[1],c[2])
    local new,finished=Missions.step(was,c[3])
    assert(was.fresh==c[1] and was.done==c[2],i..': the state itself was changed')
    assert((new and new.fresh)==c[4] and (new and new.done)==c[5] and (not new or new.tier==2 and new.cycle==3),i)
    assert(finished==(c[6] or false),i..': finished')
end
-- a replay save holds one mission: only that one counts, once its quest is held
for i,c in ipairs({
    {NONE,NONE,NONE},{NONE,NONE,'02000000000000'},{NONE,NONE,nil},  -- not held yet, done before it was seen, not read
    {NONE,NONE,'01100000000000','01000000000000',NONE},             -- the next quest starts in the replay too: not counted
    {ALL,NONE,'02200000000000',ALL,'01000000000000'},
    {ALL,'10111111111111','02000000000000',ALL,ALL,true},           -- the last of the 14
}) do
    local new,finished=Missions.step(s(c[1],c[2]),c[3],Missions.REPLAY)
    assert((new and new.fresh)==c[4] and (new and new.done)==c[5] and finished==(c[6] or false),'replay '..i)
end
-- another New Game+ count: what is done stays, nothing else was seen not done
local was=s(ALL,'01000000000000')
local new=Missions.forget(was,4)
assert(new.tier==2 and new.cycle==4 and new.fresh=='01000000000000' and new.done==new.fresh and was.cycle==3)
-- the list and the count
local list=Missions.list(s('11100000000000','01000000000000'))
assert(#list==14 and table.concat(list,' ',1,4)=='fresh done fresh open',table.concat(list,' '))
assert(Missions.count(s(ALL,NONE))==0 and Missions.count(s(ALL,'11000000000001'))==3)
print('escalation_missions_test ok')
