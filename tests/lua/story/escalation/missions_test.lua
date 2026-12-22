-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/missions.lua: what one read of the 15 story missions changes at a tier, the replay save's three, the
-- marks of a file of 14 and of 13 moved to the 15.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Missions=require('story.escalation.missions')
local NONE,ALL=('0'):rep(15),('1'):rep(15)
assert(Missions.COUNT==15 and Missions.NONE==NONE and Missions.FINALE==13)
local function s(fresh,done) return {tier=2,cycle=3,fresh=fresh,done=done} end
-- each case: fresh, done, the read, fresh and done after it (nil: nothing changes), finished
for i,c in ipairs({
    {NONE,NONE,('2'):rep(15)},                                    -- done at the opening: not ticked
    {NONE,NONE,'100000000000000',ALL,NONE},                         -- a New Game+ start: each one seen not done
    {NONE,NONE,'212000000000000','010111111111111',NONE},             -- 1 and 0 are both not done
    {ALL,NONE,'221000000000000',ALL,'110000000000000'},               -- seen not done, then done: two at once
    {'010000000000000',NONE,('2'):rep(15),'010000000000000','010000000000000'}, -- only the one seen not done
    {ALL,'110000000000000','100000000000000'},                        -- the next New Game+ takes no tick away
    {ALL,NONE,nil},                                               -- not read
    {ALL,NONE,'022222222222222'},{NONE,NONE,NONE},                  -- place 1 not held: a load cleared the quests
    {ALL,'111111111111000','222222222222222',ALL,ALL,true},           -- the three finales last, with one ending
    {ALL,'111111110111111','121111112000000',ALL,ALL,true},           -- any order: Secret Garden last
    {ALL,NONE,'222222222222121',ALL,'111111111111010',true},          -- one ending is enough: 12 and a finale
    {ALL,NONE,'222222222221222',ALL,'111111111110111'},               -- mission 12 not done: no clear
    {ALL,ALL,nil,nil,nil,true},{ALL,ALL,'100000000000000',nil,nil,true}, -- finished stays, so a raise is tried again
}) do
    local was=s(c[1],c[2])
    local new,finished=Missions.step(was,c[3])
    assert(was.fresh==c[1] and was.done==c[2],i..': the state itself was changed')
    assert((new and new.fresh)==c[4] and (new and new.done)==c[5] and (not new or new.tier==2 and new.cycle==3),i)
    assert(finished==(c[6] or false),i..': finished')
end
-- a replay save of Eidos 7 holds missions 1 to 3: only they count, once Quest_Epic_02 (place 3) is held
local R=Missions.REPLAY
assert(R.from==1 and R.to==3 and R.gate==3)
for i,c in ipairs({
    {NONE,NONE,NONE},{NONE,NONE,'222000000000000'},{NONE,NONE,nil},  -- not held yet, done before it was seen, not read
    {NONE,NONE,'100000000000000'},                                    -- Quest_Epic_01 alone is not the replay's start
    {NONE,NONE,'111100000000000','111000000000000',NONE},               -- the next quest starts in the replay too: not counted
    {'111000000000000',NONE,'211000000000000','111000000000000','100000000000000'}, -- Abaddon, the Corrupter, then Gigas
    {'111000000000000','100000000000000','222000000000000','111000000000000','111000000000000'},
    {'111000000000000','000111111111111','222000000000000','111000000000000',ALL,true}, -- the last of the 15
}) do
    local new,finished=Missions.step(s(c[1],c[2]),c[3],R)
    assert((new and new.fresh)==c[4] and (new and new.done)==c[5] and finished==(c[6] or false),'replay '..i)
end
-- the replay save's marks dropped, those of the missions done kept
local u=Missions.unseen(s('111111111111111','010000000000001'),R)
assert(u.fresh=='010111111111111' and u.done=='010000000000001' and u.tier==2 and u.cycle==3)
-- another New Game+ count: what is done stays, nothing else was seen not done
local was=s(ALL,'010000000000000')
local new=Missions.forget(was,4)
assert(new.tier==2 and new.cycle==4 and new.fresh=='010000000000000' and new.done==new.fresh and was.cycle==3)
-- the list and the count
local list=Missions.list(s('111000000000000','010000000000000'))
assert(#list==15 and table.concat(list,' ',1,4)=='fresh done fresh open',table.concat(list,' '))
assert(Missions.count(s(ALL,NONE))==0 and Missions.count(s(ALL,'110000000000001'))==3)
-- a file of 14 (Quest_Epic_01 to 13, then the end): Quest_Epic_02 gives 1 to 3, 04 and 08 one each, 06 gives 5 to 7,
-- Quest_Epic_10 10 and 11, 12 mission 12, the end the three finales. Secret Garden was none. The talks, Burning Xion and 13 go
local function done(old) return select(2,Missions.migrate('2',('0'):rep(14),old)) end
assert(done(('0'):rep(14))==NONE and done(('1'):rep(14))=='111111110111111')
assert(done('01000000000000')=='111000000000000')
assert(done('00010101000000')=='000111110000000')
assert(done('10101010101010')==NONE,'the talks, Burning Xion and Quest_Epic_13 give nothing')
assert(done('00000000010000')=='000000000110000' and done('00000000000100')=='000000000001000')
assert(done('00000000000001')=='000000000000111')
-- the fresh marks: a quest seen not done says nothing of a kill inside it. Abaddon takes Quest_Epic_01's, the
-- Corrupter and the second Belial fight none. A mission done keeps its fresh mark
local f,d=Missions.migrate('2','01000000010000',('0'):rep(14))
assert(f=='001000000010000' and d==NONE,f)
f=Missions.migrate('2','10000000000000',('0'):rep(14)); assert(f=='100000000000000',f)
f,d=Missions.migrate('2',('0'):rep(14),'01000000010000'); assert(f==d and d=='111000000110000',f)
assert(Missions.migrate('2',('1'):rep(14),('0'):rep(14))=='101100110011111')
-- a file of 13: Matrix 11 (5) gives 5 to 7, each other mission keeps its marks. Its quest seen not done says nothing of
-- the Stalker and the Juggernaut
local function from13(fresh,old) return Missions.migrate('3',fresh,old) end
f,d=from13(('0'):rep(13),('1'):rep(13)); assert(f==ALL and d==ALL)
f,d=from13(('1'):rep(13),('0'):rep(13)); assert(f=='111100111111111' and d==NONE,f)
f,d=from13(('0'):rep(13),'0000100000000'); assert(f=='000011100000000' and d==f)
f,d=from13(('0'):rep(13),'1111010101001'); assert(d=='111100010101001',d)
-- the clears: missions 1 to 12, then one for any finale
assert(Missions.CLEARS==13 and Missions.clears(NONE)==0 and Missions.clears(ALL)==13)
assert(Missions.clears('000000000000111')==1 and Missions.clears('111111111111000')==12 and Missions.clears('010000000000010')==2)
-- the marks of each tier: those below the current one cleared, the current one's own, none above
local marks=Missions.marks(s(ALL,'001000000000000'),6)
assert(#marks==6 and marks[1]==ALL and marks[2]=='001000000000000' and marks[3]==NONE and marks[6]==NONE)
-- open: mission 1 always, i once i-1 was done at any tier, the finales once 12 was. A new tier locks nothing
local by={'001000000000000',NONE,NONE,NONE,NONE,NONE} -- 3 done on tier 1 only
assert(Missions.open(by,1) and Missions.open(by,3) and Missions.open(by,4) and Missions.ever(by,3) and not Missions.ever(by,4))
local shut,why=Missions.open(by,5); assert(shut==false and why=='previous')
for i=13,15 do assert(Missions.open(by,i)==false) end
by[2]='000000000001000'; for i=13,15 do assert(Missions.open(by,i)) end
print('escalation_missions_test ok')
