-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/use.lua over a fake game: one apply on EVE with the tool's row, then its cooldown; each refusal
-- asks nothing and starts no cooldown; the row and the time of the tier band; sbo class band and ready refused, and a
-- fixed band without effect, while a friend is linked; another class refused while a tool cools down. Another
-- save, with a class or without one, has no cooldown.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Use=require('fight.classes.tools.use')
local now=0
local cooldown=require('fight.classes.tools.cooldown').new({clock=function() return now end,
    paused=function() return false end})
local PC={}
local g={key='7-1',id='vitalist',rows=true,tier=0,guid=228,enemy=true}
local applied,logs,scans={},{},{}
local u=Use.new({state=function()
        if g.off then return nil,g.off end
        return g.id,nil,g.key
    end,cooldown=cooldown,
    rows=function() return g.rows end,barred=function() return g.barred end,
    target=function() if g.target_raises then error('no world') end if g.guid then return g.guid,PC end return nil,'x' end,
    enemy=function(m) scans[#scans+1]=m; if g.enemy_raises then error('unread') end return g.enemy end,
    locked=function(m) if g.lock_raises then error('unread') end return g.lock~=nil and g.lock<=m end,
    tier=function() return g.tier end,linked=function() return g.linked==true end,
    apply=function(pc,guid,row)
        if g.apply_raises then error('refused') end
        assert(pc==PC and guid==228)
        applied[#applied+1]=row
    end,
    log=function(m) logs[#logs+1]=m end})
local function wait(s) for _=1,s do now=now+1; cooldown.tick() end end
local function refused(i,why,n)
    local before,left=#applied,cooldown.longest()
    local ok,no,seconds=u.use(i)
    assert(ok==false and no==why and seconds==n,tostring(no)..' '..tostring(seconds))
    assert(#applied==before and cooldown.longest()==left,why..': asked or cooled down')
end
-- each refusal, none with a cooldown
g.id=nil; refused(1,'class')
g.off='save'; refused(1,'save'); g.off=nil
g.id='vitalist'; refused(3,'class')
g.rows=false; refused(1,'rows'); g.rows=true
for _,why in ipairs({'mode','rifle','bike'}) do g.barred=why; refused(1,why) end
g.barred=nil
g.guid=nil; refused(1,'eve'); g.guid=228
g.target_raises=true; refused(1,'eve'); g.target_raises=nil
g.apply_raises=true; refused(1,'eve'); g.apply_raises=nil
assert(#logs==1 and logs[1]:find('heal_pulse: row 9101001 not asked',1,true),logs[1])
assert(#scans==0 and u.cooling()==nil)
-- used: one row, its cooldown, 1 s before the next tool
assert(u.use(1)==true and #applied==1 and applied[1]==9101001)
assert(u.cooling()==45)
refused(1,'wait',45); refused(2,'wait',1)
wait(1)
assert(u.use(2)==true and applied[2]==9101002)
local left,runs=cooldown.left('second_wind')
assert(left==240 and runs==90 and u.cooling()==240)
-- back on the title the cooldowns stay; another save starts ready, with no class yet or with the same one
g.off='save'; assert(u.cooling()==240)
g.off=nil; assert(u.cooling()==240 and u.left('second_wind')==240)
g.key,g.id='7-2',nil; assert(u.cooling()==nil)
g.key,g.id='7-1','vitalist'; wait(1); assert(u.use(1)==true and u.cooling()==45)
applied[3]=nil
g.key='7-3'; assert(u.left('heal_pulse')==0 and u.cooling()==nil)
g.id='overseer'
-- a tool that needs an enemy
g.enemy=false; refused(2,'enemy'); assert(#scans==1 and scans[1]==15)
assert(u.use(1)==true and applied[3]==8000117 and #scans==1,'the field needs no enemy')
g.enemy=true
refused(2,'wait',1); assert(#scans==1,'no look for enemies while it cools down')
wait(1)
g.enemy_raises=true; assert(u.use(2)==true and applied[4]==9101011,'an unread enemy stops no tool')
g.enemy_raises=nil
-- the tier band: its row and its time
g.id='splicer'
for tier,band in pairs({[0]=1,[2]=1,[3]=2,[4]=2,[5]=3,[6]=3}) do
    g.tier=tier
    assert(u.band()==band,'tier '..tier)
    assert(u.ready()==true and u.use(1)==true and applied[#applied]==9101070+band)
    assert(select(2,cooldown.left('stasis'))==5-band)
end
-- the enemy she is locked on to, in range; the nearest one past it or with a lock that cannot be read
g.tier,g.lock=3,15; u.ready(); assert(u.use(1)==true and applied[#applied]==9101075)
assert(select(2,cooldown.left('stasis'))==3)
g.lock=16; u.ready(); assert(u.use(1)==true and applied[#applied]==9101072)
g.lock,g.lock_raises=1,true; u.ready(); assert(u.use(1)==true and applied[#applied]==9101072)
g.lock_raises=nil
u.ready(); assert(u.use(2)==true and applied[#applied]==9101091,'a tool with no lock row')
g.id,g.lock='lancer',40; u.ready(); assert(u.use(2)==true and applied[#applied]==9101056)
u.ready(); assert(u.use(1)==true and applied[#applied]==9101051)
g.id,g.lock='splicer',nil
g.tier=6
assert(u.fix(1)==true and select(2,u.band())==true)
u.ready(); assert(u.use(3)==true and applied[#applied]==9101094)
-- a friend linked: the test words refused, the fixed band without effect
g.linked=true
local at=u.cooling()
assert(u.ready()==false and u.fix(2)==false and u.cooling()==at)
assert(u.band()==3 and select(2,u.band())==false)
g.linked=nil
assert(u.fix(nil)==true and u.band()==3)
print('classes use_test ok')
