-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/use.lua over a fake game: one apply on EVE with the tool's row, then its cooldown; each refusal
-- asks nothing and starts no cooldown; the row and the time of the tier band; sbo class band and ready refused, and a
-- fixed band without effect, while a friend is linked; another class refused while a tool cools down. Another
-- save, with a class or without one, has no cooldown.
-- A Burst button's use: the same rows with the cooldown of its steps, no wait and no enemy check, what the wheel then
-- holds; two charges, one skill that renews itself, one that is held while it runs. The rows the steps add, with the
-- skill from their first step on, or at the tenth. The Burst a skill gives back. A closed skill refused on the wheel.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Use=require('fight.classes.tools.use')
local now=0
local g={key='7-1',id='vitalist',rows=true,tier=0,guid=228,enemy=true}
local cooldown=require('fight.classes.tools.cooldown').new({clock=function() return now end,
    paused=function() return g.paused==true end})
local PC={}
local applied,logs,scans={},{},{}
local u=Use.new({state=function()
        if g.off then return nil,g.off end
        return g.id,nil,g.key
    end,cooldown=cooldown,bought=function(id) if g.closed~=id then return g.steps and g.steps[id] or {} end end,
    rows=function() return g.rows end,barred=function() return g.barred end,
    target=function() if g.target_raises then error('no world') end if g.guid then return g.guid,PC end return nil,'x' end,
    enemy=function(m) scans[#scans+1]=m; if g.enemy_raises then error('unread') end return g.enemy end,
    locked=function(m) if g.lock_raises then error('unread') end return g.lock~=nil and g.lock<=m end,
    tier=function() return g.tier end,linked=function() return g.linked==true end,drone=function() return g.drone end,
    soon=function(id) return g.soon==id end,back=function(n) g.back=(g.back or '')..('%g '):format(n) end,
    harms=function() return g.harms or {} end,gauge=function() return g.gauge or 0 end,
    apply=function(pc,guid,row)
        if g.apply_raises then error('refused') end
        assert(pc==PC and guid==228)
        if g.fail then g.fail(row) end
        applied[#applied+1]=row
    end,
    log=function(m) logs[#logs+1]=m end})
local function wait(s) for _=1,s do now=now+1; u.tick() end end
local function refused(i,why,n)
    local before,left=#applied,cooldown.longest()
    local ok,no,seconds=u.use(i)
    assert(ok==false and no==why and seconds==n,tostring(no)..' '..tostring(seconds))
    assert(#applied==before and cooldown.longest()==left,why..': asked or cooled down')
end
-- each refusal, none with a cooldown
g.id=nil; refused(1,'class')
g.off='save'; refused(1,'save'); g.off=nil
g.id='vitalist'; refused(2,'class')
g.closed='heal_pulse'; refused(1,'closed'); g.closed=nil
g.rows=false; refused(1,'rows'); g.rows=true
for _,why in ipairs({'mode','rifle','bike'}) do g.barred=why; refused(1,why) end
g.barred=nil
g.guid=nil; refused(1,'eve'); g.guid=228
g.target_raises=true; refused(1,'eve'); g.target_raises=nil
g.apply_raises=true; refused(1,'eve'); g.apply_raises=nil
assert(#logs==1 and logs[1]:find('heal_pulse: row 9101001 not asked',1,true),logs[1])
assert(#scans==0 and u.cooling()==nil)
-- used: one row, its cooldown, 1 s before the next tool
g.id='exoguard'
assert(u.use(1)==true and #applied==1 and applied[1]==9101021)
assert(u.cooling()==45)
refused(1,'wait',45); refused(2,'wait',1)
wait(1)
assert(u.use(2)==true and applied[2]==9101023)
local left,runs=cooldown.left('brace')
assert(left==40 and runs==8 and u.cooling()==44)
-- back on the title the cooldowns stay; another save starts ready, with no class yet or with the same one
g.off='save'; assert(u.cooling()==44)
g.off=nil; assert(u.cooling()==44 and u.left('brace')==40)
g.key,g.id='7-2',nil; assert(u.cooling()==nil)
g.key,g.id='7-1','vitalist'; wait(1); assert(u.use(1)==true and u.cooling()==45)
applied[3]=nil
g.key='7-3'; assert(u.left('heal_pulse')==0 and u.cooling()==nil)
g.id='overseer'
-- a tool that needs an enemy
g.enemy=false; refused(2,'enemy'); assert(#scans==1 and scans[1]==15)
assert(u.use(1)==true and applied[3]==9101203 and #scans==1,'the field needs no enemy')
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
-- Long Shot's drone shot: its own rows, on the locked enemy and the nearest one. The Scanner has none.
g.drone=true
u.ready(); assert(u.use(2)==true and applied[#applied]==9101237,'the drone shot at the locked enemy')
g.lock=41; u.ready(); assert(u.use(2)==true and applied[#applied]==9101236,'the drone shot at the nearest one')
u.ready(); assert(u.use(1)==true and applied[#applied]==9101051)
g.drone=nil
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

-- a Burst button started the skill: its row once, the cooldown of its steps on the shared clock. That clock holds the
-- button, whoever started the skill
local function burst(id,rows)
    local from=#applied
    assert(u.burst(id)==true)
    assert(table.concat(applied,' ',from+1)==rows,id..': '..table.concat(applied,' ',from+1))
end
-- A button's Burst, its cooldown, the charges it has left of how many and whether it is locked.
local function button(id,want)
    local b=u.button(id)
    local got=('%g %g %d/%d%s'):format(b.cost,b.cooldown,b.left,b.charges,b.held and ' held' or '')
    assert(got==want,id..': '..got)
end
g.key,g.id,g.tier='burst','vitalist',0
assert(u.cooling()==nil); button('heal_pulse','500 12 1/1')
burst('heal_pulse','9101001')
assert(u.cooling()==12); button('heal_pulse','500 12 0/1 held')
refused(1,'wait',12)
button('vital_strike','600 8 1/1') -- The second between two tools holds no button.
wait(12); assert(u.cooling()==nil and u.use(1)==true); button('heal_pulse','500 12 0/1 held')
wait(44); button('heal_pulse','500 12 0/1 held')
wait(1); button('heal_pulse','500 12 1/1')
-- pressed again before the clock ended: it starts anew, nothing adds up. After a wheel's use its longer one stays
burst('heal_pulse','9101001'); wait(9); burst('heal_pulse','9101001'); assert(u.cooling()==12)
u.ready(); assert(u.use(1)); burst('heal_pulse','9101001'); assert(u.cooling()==45)
button('heal_pulse','500 12 0/1 held')
-- Vital Strike: the game does it all
u.ready(); burst('vital_strike',''); assert(u.cooling()==8); button('vital_strike','600 8 0/1 held')
-- refused: no row and no clock
local function no_burst(id,why)
    local from=#applied
    local ok,no=u.burst(id)
    assert(ok==false and no==why and #applied==from and u.cooling()==nil,id..' '..tostring(no))
end
u.ready()
for _,id in ipairs({'heal_pulse','vital_strike'}) do
    g.guid=nil; no_burst(id,'eve'); g.guid=228
    g.target_raises=true; no_burst(id,'eve'); g.target_raises=nil
    g.barred='rifle'; no_burst(id,'rifle'); g.barred=nil
    g.rows=false; no_burst(id,'rows'); g.rows=true
end
g.apply_raises=true; no_burst('heal_pulse','eve'); g.apply_raises=nil
-- no enemy near: the game took the Burst, so the row is asked
g.id,g.enemy='descender',false
local looks=#scans
u.ready(); burst('shockwave','9101044'); assert(#scans==looks); g.enemy=true
-- the tier band and the enemy locked on to
g.id,g.tier,g.lock='splicer',3,15
u.ready(); burst('stasis','9101075'); assert(select(2,cooldown.left('stasis'))==3)
-- a guard can make the game forget the button's own cooldown: the clock holds it for the whole time
u.ready(); burst('slow_field','9101095'); wait(17); button('slow_field','600 18 0/1 held'); wait(1)
button('slow_field','600 18 1/1')
g.id,g.tier,g.lock='vitalist',0,nil

-- The steps of a skill: the button's cooldown and cost, the rows asked with it from the first step of a node on, the
-- effect's time and the reach. The wheel's cooldown stays.
g.steps={heal_pulse={10,10,1,1}}
u.ready(); burst('heal_pulse','9101001 9101201 9101112'); button('heal_pulse','500 9 0/1 held'); assert(u.cooling()==9)
u.ready(); assert(u.use(1)==true and applied[#applied]==9101112 and u.cooling()==45)
-- a node's row that is not asked is logged; the skill was used all the same
logs={}; g.fail=function(row) if row==9101201 then error('refused') end end
u.ready(); burst('heal_pulse','9101001 9101112'); g.fail=nil
assert(logs[2]:find('heal_pulse: row 9101201 not asked',1,true) and u.cooling()==9,logs[2])
-- Lifeline comes with the tenth step of the mastery alone
g.steps={heal_pulse={0,0,0,0,0,9}}; u.ready(); burst('heal_pulse','9101001')
g.steps.heal_pulse[6]=10; u.ready(); burst('heal_pulse','9101001 9101320')
-- Purge: its cast starts its own row, so none is asked. Its mastery gives Burst back at a start, never more than half
-- of what it costs, and nothing where it did not start. The heal comes back with a node's row
g.steps=nil; u.ready(); burst('purge',''); button('purge','400 10 0/1 held'); assert(g.back==nil)
g.steps={purge={10,0,1,0,0,1}}; u.ready(); burst('purge','9101325'); assert(g.back=='20 ' and u.cooling()==8,g.back)
g.steps.purge[6]=10; g.back=nil; u.ready(); burst('purge','9101325'); assert(g.back=='200 ',g.back)
-- Cataclysm: its row with every third Shockwave once the mastery is whole. ready and another save count from 1 again
local function blasts(want)
    local out={}
    for _=1,#want:gsub('[^ ]','')+1 do
        local from=#applied
        assert(u.burst('shockwave')==true)
        out[#out+1]=#applied-from
        assert(applied[from+1]==9101044 and (applied[from+2]==nil or applied[from+2]==9101443))
    end
    assert(table.concat(out,' ')==want,table.concat(out,' '))
end
g.id,g.steps.shockwave='descender',{0,0,0,0,0,9}; u.ready(); blasts('1 1 1 1 1 1')
g.steps.shockwave[6]=10; u.ready(); blasts('1 1 2 1 1 2 1 1')
u.ready(); blasts('1 1 2 1 1'); local save=g.key; g.key='other'; blasts('1 1 2'); g.key=save
g.id='vitalist'; u.ready()
g.back,g.guid=nil,nil; u.ready(); assert(u.burst('purge')==false and g.back==nil); g.guid=228
local Nodes,from=require('fight.classes.progress.skill_nodes'),nil
Nodes.purge.cost=300; u.ready(); burst('purge','9101325'); assert(g.back=='150 ',g.back); Nodes.purge.cost=400
-- Revive: its row, then those of its nodes. The heal at once comes before the first of the six
local kept=g.steps
g.steps=nil; u.ready(); burst('revive','9101328'); button('revive','1200 60 0/1 held'); assert(u.cooling()==60)
wait(59); button('revive','1200 60 0/1 held'); wait(1); button('revive','1200 60 1/1')
g.steps={revive={10,10,10,1,10,1}}; burst('revive','9101328 9101331 9101330'); button('revive','900 50 0/1 held')
g.steps=kept
-- It may start through a stun, but not out of a grab. In a block of her Burst skills its button costs nothing while she
-- has the Burst for it. No other skill does either. A start that cost nothing takes its price, one that failed does not
local function lets(id,want)
    local b=u.button(id)
    assert(tostring(b.through)..' '..tostring(b.free)==want and b.cost==Nodes[id].cost,id..': '..tostring(b.through))
end
u.ready(); g.gauge=400; lets('purge','false false')
g.harms={[2003000]=true}; lets('purge','true false'); lets('heal_pulse','false false')
g.harms={[2003000]=true,[2006001]=true}; lets('purge','false false')
g.harms={[4100001]=true}; lets('purge','false true'); lets('heal_pulse','false false')
g.gauge=399; lets('purge','false false'); g.gauge=1600; g.harms[3000301]=true; lets('purge','true true')
g.harms,g.gauge=nil,nil
from=#applied; assert(u.burst('purge',true)==true and table.concat(applied,' ',from+1)=='9101325 9101327')
g.back,g.guid=nil,nil; from=#applied; assert(u.burst('purge',true)==false and #applied==from); g.guid=228
-- the second sentry comes with the tenth step alone
g.id='overseer'; g.steps={sentry={10,10,10,10,9}}; u.ready(); burst('sentry','9101011')
g.steps.sentry[5]=10; u.ready(); burst('sentry','9101011 9101209')
assert(select(2,cooldown.left('sentry'))==16)
-- the second stasis has a row a tier band
g.id,g.tier='splicer',3; g.steps={stasis={10,1,0,0}}; u.ready(); burst('stasis','9101072 9101224')
g.steps.stasis={10,10,10,10}; u.ready(); burst('stasis','9101072 9101224 9101226'); g.tier=0
-- the reach of the steps counts for the look at enemies
g.id='descender'; g.steps={shockwave={10,10,10}}; u.ready(); assert(u.use(2)==true and scans[#scans]==9)

-- Two charges from a button: not within 3 s of the last start, then the second one. The third press finds it locked
-- until one cooldown is paid back
g.id='vitalist'; g.steps={heal_pulse={10,10,10,10,10}}; u.ready()
button('heal_pulse','500 9 2/2')
burst('heal_pulse','9101001 9101201 9101112'); button('heal_pulse','500 9 1/2 held')
wait(2); button('heal_pulse','500 9 1/2 held'); wait(1); button('heal_pulse','500 9 1/2')
burst('heal_pulse','9101001 9101201 9101112'); assert(u.cooling()==15); wait(3); button('heal_pulse','500 9 0/2 held')
wait(2); button('heal_pulse','500 9 0/2 held'); wait(1); button('heal_pulse','500 9 1/2')
-- a third start all the same adds no more than both charges owe
burst('heal_pulse','9101001 9101201 9101112'); burst('heal_pulse','9101001 9101201 9101112'); assert(u.cooling()==18)
wait(18); button('heal_pulse','500 9 2/2')
-- the wheel has no charges: it waits until nothing is owed. After its use the button waits too
burst('heal_pulse','9101001 9101201 9101112'); wait(4); refused(1,'wait',5); wait(5); assert(u.use(1)==true)
button('heal_pulse','500 9 0/2 held'); wait(35); button('heal_pulse','500 9 0/2 held'); wait(1)
button('heal_pulse','500 9 1/2')
-- the 3 s after the wheel's use too, where what is owed would let the button start
g.id,g.steps='vitalist',{heal_pulse={0,0,0,0,10}}; u.ready(); cooldown.start('heal_pulse',5,0)
button('heal_pulse','500 12 1/2 held'); wait(3); button('heal_pulse','500 12 1/2')
-- Brace has a charge left and stays held while it runs: a second one would add up
g.id='exoguard'; g.steps={brace={10,10,10,10,10}}; u.ready(); burst('brace','9101023 9101213')
wait(11); button('brace','400 13 1/2 held'); wait(1); button('brace','400 13 1/2')
-- the steady stand of its mastery comes with the tenth step alone
g.steps.brace[6]=9; u.ready(); burst('brace','9101023 9101213 9101214')
g.steps.brace[6]=10; u.ready(); burst('brace','9101023 9101213 9101214 9101389')
-- Guard Slam and Challenge: the game starts all of them, so no row is asked. Challenge is held while its rows run
g.steps=nil; u.ready(); burst('drop_strike','9101466')
-- Blink Strike asks nothing. With all its steps the mark that lets it strike on
u.ready(); burst('blink_strike','')
g.steps={blink_strike={0,0,0,0,0,10}}; u.ready(); burst('blink_strike','9101509'); g.steps=nil
-- Afterimage: its cast starts it. With all steps of node 5 the clock that lets it stop a second hit
u.ready(); burst('afterimage',''); assert(select(2,cooldown.left('afterimage'))==6)
g.steps={afterimage={0,0,0,0,10,0}}; u.ready(); burst('afterimage','9101503'); g.steps=nil
-- Frenzy runs 8 s, more with a kill. Its button lets it start again while it runs
u.ready(); burst('frenzy','9101458'); assert(select(2,cooldown.left('frenzy'))==8)
u.ready(); burst('guard_slam',''); button('guard_slam','600 10 0/1 held')
g.steps=nil; u.ready(); burst('challenge',''); button('challenge','300 12 0/1 held'); assert(u.cooling()==12)
-- one that renews itself starts again while it runs, once its cooldown is over
g.id='overseer'; g.steps={sentry={10,10}}; u.ready(); burst('sentry','9101011'); wait(10)
button('sentry','500 10 1/1'); assert(select(2,cooldown.left('sentry'))==6 and u.cooling()==6)
-- the steps are asked at each use: another class's skill on a button has its own
g.id='lancer'; burst('sentry','9101011')
-- another save: nothing held
g.id,g.steps='vitalist',nil; u.ready(); assert(u.use(1)); button('heal_pulse','500 12 0/1 held')
g.key='burst2'; button('heal_pulse','500 12 1/1')
-- one that a passive may make ready sooner says so to its button
g.soon='heal_pulse'; assert(u.button('heal_pulse').soon==true and u.button('vital_strike').soon==false); g.soon=nil
-- the first step that the steps of a skill give it goes to its button too
local Steps=require('fight.classes.progress.steps')
local values=Steps.values
Steps.values=function(...) local v=values(...) v.cast='SBOClass_NextCast' return v end
assert(u.button('heal_pulse').cast=='SBOClass_NextCast'); Steps.values=values; assert(u.button('heal_pulse').cast==nil)
-- a closed skill that sbo class burst put on a button starts as with no step
g.closed='slow_field'; button('slow_field','600 18 1/1'); burst('slow_field','9101094')
print('classes use_test ok')
