-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/use.lua over a fake game: one apply on EVE with the tool's row, then its cooldown; each refusal
-- asks nothing and starts no cooldown; the row and the time of the tier band; sbo class band and ready refused, and a
-- fixed band without effect, while a friend is linked; another class refused while a tool cools down. Another
-- save, with a class or without one, has no cooldown.
-- A Burst button's use: the same rows with its own seconds, no wait and no enemy check, what the wheel then holds.
-- With nodes: the rows of each class's full tree in order, none twice and no loop; two charges; seconds off another
-- tool; a tool started by another one; the later casts, on the enemy locked on to then, dropped with EVE down, at
-- another save, by sbo class ready and where the tools are off.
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
    end,cooldown=cooldown,taken=function(class) assert(class==g.id); return g.taken end,
    rows=function() return g.rows end,barred=function() return g.barred end,
    target=function() if g.target_raises then error('no world') end if g.guid then return g.guid,PC end return nil,'x' end,
    enemy=function(m) scans[#scans+1]=m; if g.enemy_raises then error('unread') end return g.enemy end,
    locked=function(m) if g.lock_raises then error('unread') end return g.lock~=nil and g.lock<=m end,
    tier=function() return g.tier end,linked=function() return g.linked==true end,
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

-- a Burst button started the skill: its row once, its own seconds on the shared clock. That clock holds the button,
-- whoever started the skill
local function burst(id,seconds,rows)
    local from=#applied
    assert(u.burst(id,seconds)==true)
    assert(table.concat(applied,' ',from+1)==rows,id..': '..table.concat(applied,' ',from+1))
end
g.key,g.id,g.tier='burst','vitalist',0
assert(u.cooling()==nil and u.held('heal_pulse')==false)
burst('heal_pulse',12,'9101001')
assert(u.cooling()==12 and u.held('heal_pulse')==true)
refused(1,'wait',12)
assert(u.held('second_wind')==false,'the second between two tools holds none')
wait(12); assert(u.cooling()==nil and u.use(1)==true and u.held('heal_pulse')==true)
wait(44); assert(u.held('heal_pulse')==true)
wait(1); assert(u.held('heal_pulse')==false)
-- pressed again before the clock ended: it starts anew, nothing adds up. After a wheel's use its longer one stays
burst('heal_pulse',12,'9101001'); wait(9); burst('heal_pulse',12,'9101001'); assert(u.cooling()==12)
u.ready(); assert(u.use(1)); burst('heal_pulse',12,'9101001'); assert(u.cooling()==45 and u.held('heal_pulse')==true)
-- Vital Strike: the game does it all
u.ready(); burst('vital_strike',8,'')
assert(u.cooling()==8 and u.held('vital_strike')==true and u.active('vital_strike')==0)
-- refused: no row and no clock
local function no_burst(id,why)
    local from=#applied
    local ok,no=u.burst(id,8)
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
u.ready(); burst('shockwave',8,'9101044'); assert(#scans==looks); g.enemy=true
-- the tier band and the enemy locked on to
g.id,g.tier,g.lock='splicer',3,15
u.ready(); burst('stasis',15,'9101075'); assert(u.active('stasis')==3 and select(2,cooldown.left('stasis'))==3)
-- a guard can make the game forget the button's own cooldown: the clock holds it for the whole time
u.ready(); burst('slow_field',18,'9101095'); wait(3); assert(u.held('slow_field')==true)
wait(14); assert(u.held('slow_field')==true); wait(1); assert(u.held('slow_field')==false)
g.id,g.tier,g.lock='vitalist',0,nil
-- the nodes: rows, times and casts count, cooldowns and charges do not
g.taken={4,4,4}
u.ready(); burst('heal_pulse',12,'9101111 9101102 9101103 9101112')
assert(u.cooling()==12 and cooldown.owed('second_wind')==0)
wait(1); assert(u.use(2)==true); u.ready()
assert(u.use(2)==true); wait(1); burst('heal_pulse',12,'9101111 9101102 9101103 9101112')
assert(cooldown.owed('second_wind')==219,'a button takes no second off the other tool')
g.id='exoguard'; u.ready(); assert(u.active('shield_boost')==20 and u.active('brace')==10)
burst('shield_boost',20.5,'9101132 9101044'); wait(9); assert(applied[#applied]==9101044)
wait(1); assert(applied[#applied]==9101022,'the later cast')
-- a skill a node started runs: held, as the one the button started
g.id='overseer'; u.ready()
burst('sentry',16.5,'9101124 9101032'); assert(u.held('sentry')==true); wait(17)
assert(u.held('sentry')==false)
burst('mending_field',15.5,'8000117 9101102 9101096 9101124')
assert(u.held('sentry')==true and u.held('mending_field')==true)
wait(16); assert(u.held('sentry')==true and u.held('mending_field')==false); wait(1); assert(u.held('sentry')==false)
-- its own second cast does not hold it past the cooldown
g.id='descender'; u.ready(); burst('shockwave',8,'9101157 9101101'); wait(2)
assert(applied[#applied]==9101157); wait(6); assert(u.held('shockwave')==false)
-- another save: nothing held
g.id='vitalist'; u.ready(); assert(u.use(1) and u.held('heal_pulse')==true)
g.key='burst2'; assert(u.held('heal_pulse')==false)
g.taken=nil

-- The full tree of each class: what one use of each tool asks at once, then later (@ its second).
g.key,g.id,g.tier,g.lock,g.linked='tree','vitalist',0,nil,nil
local FULL={4,4,4}
local function asks(i,seconds) -- The rows tool i asks, in order.
    local from,at=#applied,now
    assert(u.use(i)==true)
    local out=table.concat(applied,' ',from+1)
    for _=1,seconds*4 do
        from=#applied
        now=now+0.25; u.tick()
        for k=from+1,#applied do out=out..' '..applied[k]..('@%g'):format(now-at) end
    end
    return out
end
g.taken=FULL
for _,c in ipairs({{'vitalist','9101111 9101102 9101103 9101112','9101117'},
        {'overseer','8000117 9101102 9101096 9101124','9101124 9101032'},
        {'exoguard','9101132 9101044 9101022@10','9101134 9101102 9101032'},
        {'mechanist','9101141 9101102 9101101','9101142 9101143 9101096 9101103'},
        {'descender','9101154 9101157 9101158','9101157 9101101 9101157@2'},
        {'lancer','9101164 9101167 9101101 9101103','9101167 9101167@2'},
        {'tachyon','9101172 9101096','9101176 9101102 9101172'},
        {'splicer','9101071 9101103','9101184 9101102','9101094 9101101 9101051'}}) do
    g.id=c[1]
    for i=1,#c-1 do
        u.ready()
        local got=asks(i,15)
        assert(got==c[i+1],c[1]..' '..i..': '..got)
    end
end
-- the band below for Deep stasis and Long slow
g.id='splicer'
for tier,rows in pairs({[3]='9101071 9101094',[5]='9101072 9101095'}) do
    g.tier=tier; u.ready(); assert(u.use(1)); wait(1); assert(u.use(3))
    assert(applied[#applied-4]..' '..applied[#applied-2]==rows,tier)
end
g.tier=0
-- the enemy locked on to: the tool's own row, a tool started with it, the Scanner's mark of Weak field
g.lock=15
u.ready(); assert(asks(1,0)=='9101074 9101103'); wait(1); assert(asks(3,0)=='9101094 9101101 9101055')
g.id='lancer'; u.ready(); assert(asks(1,0)=='9101192 9101194 9101101 9101103')
-- a later cast takes the one she is locked on to then
g.lock=nil; u.ready(); assert(u.use(2)); g.lock=40; wait(2); assert(applied[#applied]==9101194)
g.lock=nil
-- a tool started with another: no cooldown of its own, not ready while it runs, left out while it runs already
u.ready(); assert(asks(1,0)=='9101164 9101167 9101101 9101103'); refused(2,'wait',2)
wait(2); assert(u.left('long_shot')==0 and cooldown.owed('long_shot')==0)
u.ready(); assert(u.use(2)); wait(1); assert(asks(1,0)=='9101164 9101101 9101103')
g.id='overseer'; u.ready(); assert(asks(2,0)=='9101124 9101032'); wait(1)
assert(asks(1,20)=='8000117 9101102 9101096','one sentry at a time')
-- a started tool with no lasting effect is never lost: its row follows once the game takes it again, with After shock
-- and Double shot too. The row of a Long shot waits for its hit
local function started(id,tree,first,second,gap,row,times)
    g.id,g.taken=id,tree; u.ready()
    local at,n,out=now,#applied,{}
    assert(u.use(first))
    for i=1,32 do
        if i==gap*4+1 then assert(u.use(second)) end
        now=now+0.25; u.tick()
        for k=n+1,#applied do if applied[k]==row then out[#out+1]=('%g'):format(now-at) end end
        n=#applied
    end
    assert(table.concat(out,' ')==times,id..' '..gap..': '..table.concat(out,' '))
end
started('descender',{4,0,0},2,1,1,9101044,'0.25 1.5')
started('lancer',{4,0,0},2,1,1,9101053,'0.25 1.5')
for gap,times in pairs({'0.25 1.5 3','0.25 2 3.5','0.25 2 3.5'}) do
    started('descender',{4,4,0},2,1,gap,9101157,times)
    started('lancer',{4,4,0},2,1,gap,9101167,times)
end
g.taken=FULL
-- two charges, not while the first one runs. The cooldown goes on: the third waits for what is owed past one
g.id='exoguard'; u.ready()
assert(select(3,u.left('brace'))==2 and u.use(2) and select(3,u.left('brace'))==1)
wait(9); refused(2,'wait',2); wait(2); assert(u.left('brace')==0 and u.use(2)==true)
assert(select(3,u.left('brace'))==0 and u.cooling()==61)
wait(11); refused(2,'wait',14); wait(14); assert(u.use(2)==true)
-- seconds off the other tool, never under 0; Second wind makes both heal pulses ready
g.id='vitalist'; u.ready(); assert(u.use(2)); wait(1); assert(cooldown.owed('second_wind')==219)
assert(u.use(1) and cooldown.owed('second_wind')==209); wait(2); assert(u.use(1))
assert(cooldown.owed('second_wind')==197 and select(3,u.left('heal_pulse'))==0)
for _=1,25 do wait(8); if u.left('heal_pulse')==0 then assert(u.use(1)) end end
wait(2); assert(u.use(2)==true and cooldown.owed('heal_pulse')==0 and select(3,u.left('heal_pulse'))==2)
-- two later casts of one tool with both its charges: each waits until the last start is 1.5 s old
g.id='lancer'; u.ready()
local from,at,seen=#applied,now,{}
assert(u.use(2))
for i=1,28 do
    now=now+0.25; u.tick()
    if i==7 then assert(u.use(2)) end
    for k=from+1,#applied do seen[#seen+1]=now-at; assert(applied[k]==9101167) end
    from=#applied
end
assert(table.concat(seen,' ')=='0.25 1.75 3.25 4.75',table.concat(seen,' '))
-- the later casts are dropped: EVE down, no read of her, the tools off, another save, sbo class ready. Not while paused
g.id='exoguard'
local function drops(what,set,back)
    u.ready(); assert(u.use(1)); wait(5)
    local n=#applied
    set(); wait(1); back()
    wait(8); assert(#applied==n,what)
end
drops('down',function() g.guid=nil end,function() g.guid=228 end)
drops('unread',function() g.target_raises=true end,function() g.target_raises=nil end)
drops('barred',function() g.barred='bike' end,function() g.barred=nil end)
drops('off',function() g.off='online' end,function() g.off=nil end)
drops('save',function() g.key='tree2' end,function() g.key='tree' end)
drops('ready',function() u.ready() end,function() end)
u.ready(); assert(u.use(1)); wait(5); g.paused=true; wait(30)
assert(applied[#applied]==9101044); g.paused=nil; wait(5); assert(applied[#applied]==9101022)
-- a row that is not asked is logged; the tool was used all the same
g.id='mechanist'; u.ready(); logs={}
local apply_fails=0
g.fail=function(row) if row==9101102 then apply_fails=apply_fails+1 error('refused') end end
assert(asks(1,0)=='9101141 9101101' and apply_fails==1 and cooldown.owed('beta_battery')==48)
assert(logs[2]:find('also: row 9101102 not asked',1,true),logs[2])
print('classes use_test ok')
