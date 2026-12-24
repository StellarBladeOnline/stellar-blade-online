-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/passives/engine.lua over a fake game that runs the rows it is asked: Second Wind's row put on EVE,
-- again after her death or a map change, never twice in 2 s, ended with the class or where the skills are off; nothing
-- asked in a pause, while she is away or with no list of her rows; its clock by its steps and its notice; what stands
-- after a Lua reload and after sbo off. Field dressing under 30 % of max HP, once in 180 s, for each class but the
-- Vitalist. Then three made-up passives: triggers, one parry or dodge a second, an error in one, sums within 60 %,
-- sooner. Then a made-up entry of an active skill and one that uses every power: a row asked, a clock of its own, the
-- actives' cooldown, Burst given whole, a power added by the module. The 60 % hold with no passive too.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local value={} -- By row: the number in its live row.
function StaticFindObject()
    return {type=function() return 'UObject' end,IsValid=function() return true end,
        FindRow=function(_,key) value[key]=value[key] or {CalculationValue=0.0} return value[key] end}
end
local List=require('fight.classes.passives.list')
local Classes=require('fight.classes.classes')
local Skills=require('fight.classes.burst.skills')
local Nodes=require('fight.classes.progress.skill_nodes')
local Engine=require('fight.classes.passives.engine')
local HOLD,END=9101002,List.END
local now,g=100,nil -- g: the game and the save as they are now.
local pauses=0 -- How often the engine asked whether the game is paused.
local asks,said,logs,sooner={},{},{},{}
local lit={} -- The skills whose lights were started.
local rests,actives,e -- actives: the cooldown of the skills on the buttons.
local function new()
    actives=require('fight.classes.tools.cooldown').new({clock=function() return now end,
        paused=function() return g.paused==true end})
    rests=require('fight.classes.tools.cooldown').new({clock=function() return now end,
        paused=function() return g.paused==true end})
    e=Engine.new({off=function() return g.off,not g.off and g.class or nil end,
        bought=function(id) return g.steps[id] end,paused=function() pauses=pauses+1 return g.paused==true end,
        status=function()
            local hp='\nburst='..(g.gauge or '-')..(g.hp and ' hp='..g.hp..'/1000' or '')..'\n'
            if g.bare then return '\nmod=1\n' end
            if g.line==false then return hp end
            if g.line then return hp..'passive='..g.line..'\n' end
            local rows={}
            for id in pairs(g.rows) do rows[#rows+1]=id end
            table.sort(rows)
            return hp..'passive=on shield='..(g.shield or '0/0')..' rows='..(rows[1] and table.concat(rows,',') or '-')
                ..' near='..(g.near or '-')..(g.harms and ' state='..g.harms or '')..'\nother=1\n'
        end,
        target=function() if g.eve then return g.eve,'pc' end end,
        controller=function() return not g.gone and 'pc' or nil end,
        apply=function(pc,guid,row)
            if g.fault then error(g.fault,0) end
            assert(pc=='pc' and guid==(g.eve or 228))
            asks[#asks+1]=row
            if g.deaf then return end
            if row==END then g.rows={} elseif row<9101306 or row>9101309 then g.rows[row]=true end
        end,
        cooldown=rests,clock=function() return now end,linked=function() return g.linked==true end,
        sooner=function(ids,s) sooner[#sooner+1]=table.concat(ids,' ')..' '..s end,
        ago=actives.ago,longer=actives.longer,
        say=function(...) said[#said+1]=table.concat({...},' ') end,log=function(m) logs[#logs+1]=m end})
    e.power('look',function(id) lit[#lit+1]=id end)
end
local function start(class,steps)
    g={class=class,steps=steps or {},rows={},eve=228,hp=1000}
    asks,said,logs,sooner,value={},{},{},{},{}
    new()
end
-- s seconds of 250 ms passes, then what was asked in them.
local function pass(s,want)
    for _=1,s/0.25 do now=now+0.25; e.tick() end
    local text=table.concat(asks,' ')
    asks={}
    assert(text==(want or ''),(text=='' and 'nothing' or text)..' asked, not '..tostring(want))
end

-- Second Wind: put on after two passes without it, then it stands
start('vitalist',{second_wind={0,0,0}})
assert(e.reading()==false,'no pass yet')
pass(0.25); assert(e.reading()==true); pass(0.25,'9101002'); pass(10)
assert(e.line()=='passives: holds 9101002, guard 0, heal 0, power 0, speed 0, Burst 0 of 400, events: none',e.line())
-- closed: nothing
start('vitalist'); pass(5); assert(e.reading()==true)
-- she died or came back with nothing, as after a map change: again, not while she is away
start('vitalist',{second_wind={0,0,0}}); pass(1,'9101002')
g.rows,g.eve={},nil; pass(5); g.eve=228; pass(0.5,'9101002'); pass(5)
-- a game that does not take it: every 2 s, a call that fails is said once
g.rows,g.deaf={},true; pass(4.25,'9101002 9101002'); g.deaf,g.fault=nil,'no controller'
pass(6); assert(logs[#logs]:find('no controller',1,true)); local n=#logs; pass(4); assert(#logs==n)
g.fault=nil; pass(2.25,'9101002')
-- one status that misses it once asks nothing
g.rows={}; pass(0.25); g.rows={[HOLD]=true}; pass(3)
-- the Demogorgon's stage kills EVE when its time is over: her row is ended at once and comes back 20 s after the stage
g.harms='10001'; pass(0.25,'9101316'); pass(30); g.harms='-'; pass(19.5); pass(1,'9101002')
-- a pause, photo mode; with no list of her rows
g.rows,g.paused={},true; pass(5); g.paused=nil; pass(0.5,'9101002')
for _,line in ipairs({'-','off','unread'}) do
    g.rows,g.line={},line; pass(5); assert(e.line()=='passives: '..line,e.line())
end
g.line=nil; pass(0.5,'9101002')
-- where the skills are off: ended once, then put back
for _,off in ipairs({'mode','bike','rifle'}) do
    g.off=off; pass(0.25,'9101316'); assert(e.reading()==true); pass(0.25); assert(e.reading()==false); pass(3)
    g.off=nil; pass(0.5,'9101002'); assert(e.reading()==true)
end
-- not taken: again after 1 s. Not while she is away
g.off,g.deaf='mode',true; pass(2.25,'9101316 9101316 9101316'); g.eve=nil; pass(3); g.eve,g.deaf=228,nil
pass(0.25,'9101316'); pass(2); g.off=nil; pass(0.5,'9101002')
-- with no class and no row of ours the game is asked nothing, not even whether it is paused: photo mode is not looked
-- for at the title
start(nil); g.off='save'; pauses=0; pass(5); assert(pauses==0 and e.reading()==false)
start('vitalist',{second_wind={0,0,0}}); pass(1,'9101002')
-- another class, no class, the skill closed by a respec
g.class='lancer'; pass(1,'9101316'); g.class='vitalist'; pass(0.5,'9101002')
g.off='class'; pass(1,'9101316'); g.off=nil; pass(0.5,'9101002')
g.steps={}; pass(1,'9101316'); g.steps={second_wind={0,0,0}}; pass(0.5,'9101002')
-- a skill's own rows on EVE are none of the passives' business
g.rows[9101023]=true; pass(3); g.rows[9101023]=nil

-- it saved her: the row ended by itself, its heal is the trigger. Its clock by the steps, its notice, then again
local function wind(steps,seconds)
    start('vitalist',{second_wind=steps}); pass(1,'9101002'); lit={}
    e.event('wind'); assert(#lit==1 and lit[1]=='second_wind','its light')
    assert(e.left('second_wind')==seconds and said[1]=='wind '..seconds and #said==1,tostring(said[1]))
    assert(logs[#logs]:find('second_wind: '..seconds..' s',1,true),logs[#logs])
    pass(0.25) -- The status is a moment old.
    g.rows={}; pass(seconds-0.5); assert(e.left('second_wind')==0.25)
end
wind({0,0,0},240); pass(0.25); pass(0.25,'9101002'); pass(5)
wind({10,10,0},180); wind({10,10,9},126); wind({10,10,9,variant=true},63)
-- the clock stands still in a pause, goes on in another class. Death and a new row change nothing
start('vitalist',{second_wind={0,0,0}}); pass(1,'9101002'); e.event('wind'); g.rows={}
pass(40); assert(e.left('second_wind')==200); g.paused=true; pass(40); g.paused=nil; assert(e.left('second_wind')==200)
g.class='tachyon'; pass(40); g.class='vitalist'; assert(e.left('second_wind')==160); pass(5)
e.event('wind'); assert(e.left('second_wind')==155,'it cannot fire twice')
rests.reset(); pass(0.5,'9101002')
-- no class: no clock
g.off='mode'; pass(1,'9101316'); e.event('wind'); assert(e.left('second_wind')==0 and #said==1)

-- a Lua reload: the row still runs, so nothing is asked. One that nobody wants any more is ended
start('vitalist',{second_wind={0,0,0}}); g.rows={[HOLD]=true}; pass(5)
start('vitalist'); g.rows={[HOLD]=true}; pass(3,'9101316')
start('vitalist'); g.rows={[9101310]=true}; pass(3,'9101316')
-- an older native part has no such line: nothing asked, said once
start('vitalist',{second_wind={0,0,0}}); g.line=false; pass(9)
assert(#logs==1 and logs[1]:find('passives',1,true),logs[1]); assert(e.line()=='passives: no passive line yet')
start('lancer'); g.line=false; pass(9); assert(#logs==0,'no passive to miss')
start('vitalist',{second_wind={0,0,0}}); g.bare=true; pass(9); assert(#logs==0,'the native part has not written yet')

-- sbo off: three times, 1 s apart, on the EVE seen last. No status then
local function stop(s,want)
    for _=1,s/0.25 do now=now+0.25; e.stop() end
    local text=table.concat(asks,' ')
    asks={}
    assert(text==want,text)
end
start('vitalist',{second_wind={0,0,0}}); stop(3,'') -- Nothing was ever asked.
pass(0.5,'9101002'); stop(9,'9101316 9101316 9101316') -- Asked, not seen yet.
-- One of an earlier Lua load.
start('lancer'); g.rows,g.deaf={[HOLD]=true},true; pass(0.25,'9101316')
stop(9,'9101316 9101316 9101316'); start('vitalist',{second_wind={0,0,0}})
pass(1,'9101002'); g.deaf=true; stop(0.25,'9101316'); stop(9,'9101316 9101316')
g.deaf=nil; g.rows={}; pass(3,'9101002'); g.gone=true; stop(3,''); g.gone=nil; stop(9,'9101316 9101316 9101316')

-- Field dressing: under 30 % of max HP by itself, once in 180 s, with an older native part too
start('lancer')
local function none(why) pass(0.5); assert(#said==0 and e.left('field_dressing')==0,why) end
g.hp=nil; none('no HP read')
g.hp=0; none('0 HP')
g.hp=300; none('30 % is not under 30 %')
g.hp=1000; none('full')
g.hp=299
g.off='class'; none('no class'); g.off='mode'; none('a race'); g.off=nil
g.class='vitalist'; none('the Vitalist has Second wind'); g.class='lancer'
g.paused=true; none('photo mode'); g.paused=nil
g.eve=nil; none('down or in a cutscene'); g.eve=228
-- not taken: no cooldown, one log line, tried again
g.fault='no controller'; none('not taken'); assert(#logs==1 and logs[1]:find('no controller',1,true)); g.fault=nil
pass(0.25,'9101234'); assert(said[1]=='dressed 3 180' and #said==1)
local left,runs=e.left('field_dressing'); assert(left==180 and runs==3)
-- still under 30 %: once in 180 s, for another class too. The time of a pause does not count
g.rows={}; g.class='tachyon'; pass(100); assert(e.left('field_dressing')==80)
g.paused=true; pass(100); g.paused=nil; assert(e.left('field_dressing')==80)
pass(79.75); pass(0.25,'9101234'); assert(#said==2)
-- every class but the Vitalist, with the HP behind a line that has the gauge and with no passive line
for _,c in ipairs(Classes.LIST) do
    start(c.id); g.hp,g.gauge,g.line=250,'0/1600 open=1 cool=0.0,0.0,-,-',false
    pass(180,c.id~='vitalist' and '9101234' or '')
end

-- Burst that no passive gives comes with the next pass, 400 in 10 s at most
start('vitalist'); pass(0.25); e.burst(200); pass(0); pass(0.25,'9101308')
assert(value.SBOClass_GiveBurst.CalculationValue==200)
e.burst(150); e.burst(200); pass(1,'9101308'); assert(value.SBOClass_GiveBurst.CalculationValue==200)
e.burst(200); pass(1); pass(10); e.burst(200); pass(0.25,'9101308')

-- The game's rows that hold her back, as the native part named them last. None without a line or from an older one
local function harms(want)
    pass(0.25)
    local ids={}
    for id in pairs(e.harms()) do ids[#ids+1]=id end
    table.sort(ids); assert(table.concat(ids,' ')==want,table.concat(ids,' '))
end
start('vitalist'); harms(''); g.harms='2003000,4100001'; harms('2003000 4100001'); g.harms='-'; harms('')
g.harms='3000300'; harms('3000300'); g.line='-'; harms(''); g.line=nil; harms('3000300'); g.bare=true; harms('')

-- Made-up passives of a class: one entry each, beside their ids and their numbers
local ran={}
local shipped=Skills.PASSIVE.tachyon
Skills.PASSIVE.tachyon={'t_just','t_bad','t_sum'}
for _,id in ipairs(Skills.PASSIVE.tachyon) do
    Nodes[id]={passive=true,cooldown=60,numbers={heal={3},less={8}},nodes={{to={heal=5}},{to={less=80}},{}}}
end
List.PASSIVES.t_just={on={'just','elite'},soon='surge',run=function(x,name)
    x.n=(x.n or 0)+1
    ran[#ran+1]=name..' '..x.n..' '..x.b[1]..' '..x.now
    x.p.heal(x.v.heal); x.p.burst(50); x.p.sooner(1.5); x.p.sooner(2,'surge')
end}
List.PASSIVES.t_bad={on={'kill'},run=function() error('broken') end}
List.PASSIVES.t_sum={on={'kill'},run=function() ran[#ran+1]='sum' end,sum=function(x,s)
    local near,bosses=s.near(8)
    ran.close=s.near(7.8)
    ran.s=('%g %g %d %d %s'):format(s.share,s.shield,near,bosses,tostring(s.now==now))
    return {guard=x.v.less,power=ran.power,speed=near}
end}
start('tachyon',{t_just={10,0,0}})
-- the holder of a trigger comes with the passive that needs it, one for both that share it
pass(1,'9101302'); assert(e.soon('surge')==true and e.soon('counter_window')==false)
ran={}; e.event('parry'); assert(#ran==1 and ran[1]=='parry 1 10 '..now,ran[1])
assert(asks[1]==9101306 and asks[2]==9101308 and value.SBOClass_GiveHeal.CalculationValue==5)
assert(table.concat(sooner,', ')=='counter_window surge blink_strike afterimage 1.5, surge 2',table.concat(sooner,', '))
asks={}
-- one parry or dodge a second. x keeps what the passive counts
e.event('dodge'); now=now+0.9; e.event('parry'); assert(#ran==1); now=now+0.1; e.event('dodge')
assert(ran[2]:find('dodge 2',1,true)); asks={}; pass(0.25); e.event('elite')
assert(ran[3]:find('elite 3',1,true) and #ran==3); asks={}
e.event('kill'); e.event('wind'); assert(#ran==3 and #said==0)
assert(e.line()=='passives: holds 9101302, guard 0, heal 0, power 0, speed 0, Burst 150 of 400, '
    ..'events: parry 2, dodge 2, kill 1, wind 1, elite 1',e.line())
-- a pause: run, given after it
pass(3,'9101306'); g.paused=true; e.event('parry'); pass(1); g.paused=nil; pass(0.25,'9101306 9101308')
-- closed: its count is gone
g.steps={}; pass(1,'9101316'); e.event('parry'); assert(#ran==4); g.steps={t_just={0,0,0}}; pass(1,'9101302')
e.event('parry'); assert(ran[5]:find('parry 1 0',1,true)); asks={}

-- an error in one does not stop another. Said once
start('tachyon',{t_bad={0,0,0},t_sum={0,0,0}}); ran={}
g.near,g.shield='30,79b,81','50/200' -- The distances in tenths of a metre.
pass(1,'9101310 9101313 9101300'); assert(ran.s=='100 25 2 1 true' and ran.close==1,ran.s)
e.event('kill'); e.event('kill'); assert(ran[1]=='sum' and ran[2]=='sum')
assert(logs[#logs]:find('t_bad',1,true) and logs[#logs]:find('broken',1,true))
n=#logs; e.event('kill'); assert(#logs==n)
-- the sums: written and asked when they change, to a tenth. Power has two rows and a hundredth
local function holds(row,x) return math.abs(value['SBOClass_'..row].CalculationValue-x)<1e-6 end
assert(holds('Guard',8) and holds('Speed',2)); pass(3)
ran.power=12.34; pass(0.25,'9101311 9101312'); assert(holds('Power',0.123) and holds('PowerGun',0.123))
ran.power=12.31; pass(3); ran.power=0; pass(0.25,'9101311 9101312'); assert(holds('Power',0)); pass(3)
assert(e.line():find('holds 9101300 9101310 9101311 9101312 9101313, guard 8, heal 0, power 0, speed 2, ',1,true),
    e.line())
-- 60 % at most with the skills on the buttons, below 0 where they cut more by themselves
g.steps.t_sum={0,10,0}; pass(0.25,'9101310'); assert(holds('Guard',60))
g.steps.brace={10,10,10,0,0,0}; g.rows[9101023]=true; pass(0.25,'9101310'); assert(holds('Guard',15))
g.rows[9101143]=true; g.steps.barrier={0,0,10,0,0,10}; pass(0.25,'9101310'); assert(holds('Guard',-15))
g.rows[9101023],g.rows[9101143]=nil,nil; pass(0.25,'9101310'); assert(holds('Guard',60))
-- gone with her death: put back with the holders. HP not read: the sums stay as they are
pass(3)
g.rows={}; pass(0.5,'9101300 9101310 9101313'); g.hp,g.near=nil,'-'; pass(3)
g.hp=500; pass(0.25,'9101313'); assert(ran.s:find('^50 25 0 0'),ran.s)
-- an earlier Lua load's sum: its number is not known, so 0 is written too
start('tachyon',{t_sum={0,0,0}}); g.near='-'; g.rows={[9101300]=true,[9101311]=true,[9101312]=true}
value.SBOClass_Power={CalculationValue=0.5}; pass(3,'9101310 9101311 9101312'); assert(holds('Power',0))
-- closed: ended
g.steps={}; pass(3,'9101316')
-- sbo off right after a sum was asked
List.PASSIVES.t_sum.on=nil; start('tachyon',{t_sum={0,0,0}}); pass(0.25,'9101310'); g.rows={}
stop(9,'9101316 9101316 9101316')
-- less heal while Surge runs: 1.5 % each 0.4 s of the 8 %
start('tachyon',{t_just={0,0,0}}); List.PASSIVES.t_just.run=function(x) x.p.heal(8,true) end
g.shield,g.hp='0/200',980; pass(0.5,'9101302'); g.rows[9101062]=true; pass(0.25); e.event('parry')
assert(math.abs(value.SBOClass_GiveHeal.CalculationValue-4.25)<1e-6)
assert(math.abs(value.SBOClass_GiveShield.CalculationValue-30)<1e-6,'80 - 20 HP over of 200')
-- less too for each of Ricochet's two jumps, which run side by side: 0.5 % each 0.4 s
start('tachyon',{t_just={0,0,0},ricochet={10,10,10,10,10,10}}); pass(0.5,'9101302')
g.rows[9101041],g.rows[9101444]=true,true; pass(0.25); e.event('parry')
assert(math.abs(value.SBOClass_GiveHeal.CalculationValue-5.5)<1e-6)
-- what of a heal still waits is lost with the class and with sbo off: another class or a later sbo on gets none of it
List.PASSIVES.t_just.run=function(x) x.p.heal(20) end
start('tachyon',{t_just={0,0,0}}); pass(1,'9101302'); e.event('parry'); pass(0,'9101306')
g.class='exoguard'; pass(5,'9101316'); g.class='tachyon'; pass(1,'9101302')
now=now+9; e.event('parry'); pass(0,'9101306'); stop(9,'9101316 9101316 9101316'); pass(5,'9101302')

-- An active skill has an entry too: its triggers come while it is open. Its numbers are those of its own steps
List.PASSIVES.t_just=nil
Skills.PASSIVE.tachyon={'t_all'}
Nodes.t_all={passive=true,cooldown=60,numbers={},nodes={{},{},{}}}
-- The shipped one of Surge hands a kill and a perfect parry to tools/tachyon.lua
local handed={}
for _,name in ipairs(List.PASSIVES.surge.on) do
    List.PASSIVES.surge.run({id='surge',p={tachyon=function(id,what) handed[#handed+1]=id..' '..what end}},name)
end
assert(table.concat(handed,', ')=='surge kill, surge parry')
List.PASSIVES.surge={on={'kill'},run=function(x,name) ran[#ran+1]=x.id..' '..name..' '..x.v.heal end}
start('tachyon'); ran={}; pass(1); e.event('kill'); assert(#ran==0,'closed')
g.steps.surge={0,0,0}; pass(1,'9101300'); e.event('kill')
assert(#ran==1 and ran[1]=='surge kill '..require('fight.classes.progress.steps').values('surge',{0,0,0}).heal,ran[1])
g.class='lancer'; pass(1,'9101316'); e.event('kill'); assert(#ran==1,'another class')
List.PASSIVES.surge=nil
-- parry and dodge by name come each time, with their own name. just stays at one a second beside them
local does=function() end
List.PASSIVES.t_all={on={'parry','just'},run=function(x,name) ran[#ran+1]=name; does(x) end}
start('tachyon',{t_all={0,0,0}}); pass(1); ran={}
e.event('parry'); e.event('parry'); e.event('dodge'); assert(table.concat(ran,' ')=='parry parry',table.concat(ran,' '))
now=now+1; e.event('dodge'); e.event('dodge'); e.event('parry')
assert(table.concat(ran,' ')=='parry parry dodge parry',table.concat(ran,' '))
-- a row of ours asked in the same frame. Not while she is away
does=function(x) x.p.ask(9101234) end
e.event('parry'); pass(0,'9101234'); g.eve=nil; e.event('parry'); g.eve=228; pass(0)
-- once: a clock of its own by its key, which stands still in a pause and outlives a change of the class
does=function(x) ran[#ran+1]=tostring(x.p.once('t_key',2))..' '..tostring(x.p.once('t_other',9)) end
ran={}; e.event('parry'); e.event('parry'); assert(ran[2]=='true true' and ran[4]=='false false',ran[4])
g.paused=true; pass(5); g.paused=nil; pass(1.75); g.class='lancer'; pass(0.25); g.class='tachyon'; pass(0.25)
ran={}; e.event('parry'); assert(ran[2]=='true false',ran[2]); assert(e.left('t_key')==2)
-- ago: the seconds since the active's last start, by the actives' clock
does=function(x) ran.ago=x.p.ago('surge') end
e.event('parry'); assert(ran.ago==math.huge); actives.start('surge',24,8); now=now+1.5; e.event('parry')
assert(ran.ago==1.5)
-- longer: the seconds left are written into the row's LifeTime, then it is asked. Nothing once the effect ran out
does=function(x) x.p.longer('surge',2,10,9101062,9101062,'SBOClass_Surge') end
actives.tick(); actives.tick(); local _,runs_on=actives.left('surge'); assert(runs_on==7)
e.event('parry'); pass(0); assert(not value.SBOClass_Surge,'its row is not on her')
g.rows[9101062]=true; e.tick(); e.event('parry'); pass(0,'9101062'); assert(value.SBOClass_Surge.LifeTime==9)
value.SBOClass_Surge.LifeTime=0; e.event('parry'); pass(0); assert(value.SBOClass_Surge.LifeTime==0,'10 s in all')
g.rows={}; e.tick(); g.rows[9101062]=true
-- Burst given back whole
does=function(x) x.p.burst(600,true) end
e.event('parry'); pass(0,'9101308'); assert(value.SBOClass_GiveBurst.CalculationValue==600)
-- a power that the module adds, also for an entry that is open already
e.power('t_power',function(a,b) ran.power=a..b end); does=function(x) x.p.t_power('counter','plate') end
e.event('parry'); assert(ran.power=='counterplate')
-- the rows on her as the native part listed them last
assert(e.shown(9101062)==false); pass(0.25); assert(e.shown(9101062)==true and e.shown(9101023)==false)
g.rows={}; pass(0.25); assert(e.shown(9101062)==false)
-- soon as a function of the numbers: true, one id or none. An error in it is none
for _,c in ipairs({{true,true,true},{'surge',true,false},{nil,false,false}}) do
    List.PASSIVES.t_all.soon=function(v) assert(v.cooldown==60) return c[1] end
    assert(e.soon('surge')==c[2] and e.soon('counter_window')==c[3])
end
List.PASSIVES.t_all.soon=function() error('no number') end
assert(e.soon('surge')==false and logs[#logs]:find('t_all: .*no number'),logs[#logs])
Skills.PASSIVE.tachyon,List.PASSIVES.t_all=shipped,nil

-- the 60 % with no passive that adds to a sum: Brace cuts 45 %, a second row 20 %. 5 % are given back while both run
List.CUTS[9101024]={'brace','less'}
local real=require('fight.classes.progress.steps').values
require('fight.classes.progress.steps').values=function(id,b)
    if id=='brace' then return {less=ran.less} end
    return real(id,b)
end
start('exoguard'); ran.less=32.5; g.rows={[9101023]=true,[9101024]=true}; pass(3); assert(not value.SBOClass_Guard)
g.steps.brace={0,0,0}; pass(0.25,'9101310'); assert(holds('Guard',-5)); pass(3)
g.rows[9101024]=nil; pass(0.25,'9101310'); assert(holds('Guard',0)); pass(3)
g.steps={}; pass(0.25,'9101316')
List.CUTS[9101024]=nil; require('fight.classes.progress.steps').values=real

-- Purge and Revive's cover cut 70 % together: 10 % are given back while both run
start('vitalist',{purge={0,0,0,10,0,0},revive={0,0,0,10,0,0}}); g.rows={[9101324]=true,[9101331]=true}
pass(0.25,'9101310'); assert(holds('Guard',-10)); pass(3)
g.rows[9101324]=nil; pass(0.25,'9101310'); assert(holds('Guard',0))

-- So do Brace and Challenge with 65 %, though no passive of the Exoguard is open
start('exoguard',{brace={0,0,10,0,0,0},challenge={0,0,0,0,10,0}}); g.rows={[9101023]=true,[9101381]=true}
pass(0.25,'9101310'); assert(holds('Guard',-5)); pass(3)
g.rows[9101023]=nil; pass(0.25,'9101310'); assert(holds('Guard',0))

-- the sum heal makes the 8 % of what the passives give smaller
local passives=Skills.PASSIVE.exoguard
Skills.PASSIVE.exoguard={'t_heal'}
Nodes.t_heal={passive=true,cooldown=60,numbers={},nodes={{},{},{}}}
List.PASSIVES.t_heal={on={'potion'},run=function(x) x.p.heal(8) end,sum=function() return {heal=60} end}
start('exoguard',{t_heal={0,0,0}}); pass(0.25,'9101323'); assert(holds('HealUp',0.6))
assert(e.line():find('guard 0, heal 60, power 0, speed 0, ',1,true),e.line())
e.event('potion'); pass(0,'9101306'); assert(holds('GiveHeal',5))
Skills.PASSIVE.exoguard,List.PASSIVES.t_heal=passives,nil

-- Triage: heals 30 % stronger under 35 % HP, 40 % under 50 % with its steps
lit={}; start('vitalist',{triage={0,0,0}}); pass(1); g.hp=350; pass(1)
g.hp=349; pass(0.25,'9101323'); assert(holds('HealUp',0.3)); pass(1)
g.hp=350; pass(0.25,'9101323'); assert(holds('HealUp',0)); pass(4); assert(#lit==0 and not value.SBOClass_Guard)
-- a heal that finds her there: one light. With its mastery she takes less damage for 3 s after the last one. HP that
-- fall or stand and a heal over the share do nothing
start('vitalist',{triage={10,10,10}}); g.hp=480; pass(0.25,'9101323'); assert(holds('HealUp',0.4)); pass(1)
g.hp=300; pass(3); g.hp=305; pass(1); assert(#lit==0) -- Half a percent is no heal.
g.hp=400; pass(0.25,'9101310'); assert(holds('Guard',50) and #lit==1 and lit[1]=='triage')
pass(2); g.hp=450; pass(0.25); pass(2.75); assert(#lit==1); pass(0.25,'9101310'); assert(holds('Guard',0) and #lit==1)
g.hp=600; pass(0.25,'9101310 9101323'); assert(holds('Guard',50) and holds('HealUp',0) and #lit==2)
pass(2.75); g.hp=700; pass(0.25,'9101310'); assert(holds('Guard',0) and #lit==2)
-- its 50 % stand beside the cut of Purge within the 60
g.hp=300; pass(0.25,'9101323'); g.steps.purge={0,0,0,0,0,0}; g.rows[9101324]=true; g.hp=400
pass(0.25,'9101310'); assert(holds('Guard',35)); lit={}

-- Good Timing: a perfect parry or dodge heals 3 %, 5 % with its steps, once a second. Heal Pulse is ready sooner with
-- the mastery alone, from its first step on
start('vitalist',{good_timing={0,0,0}}); pass(1); assert(e.soon('heal_pulse')==false)
e.event('parry'); pass(0,'9101306'); assert(holds('GiveHeal',3) and #lit==1 and lit[1]=='good_timing' and #sooner==0)
now=now+0.5; e.event('dodge'); pass(0); assert(#lit==1); now=now+0.5; e.event('dodge'); pass(0,'9101306')
g.steps.good_timing={10,10,1}; pass(1); e.event('parry'); pass(0,'9101306'); assert(holds('GiveHeal',5))
assert(e.soon('heal_pulse')==true and e.soon('purge')==false and table.concat(sooner,', ')=='heal_pulse 0.2')
g.steps.good_timing={10,10,10,variant=true}; sooner={}; pass(1); e.event('parry'); pass(0,'9101306')
assert(holds('GiveHeal',7) and e.soon('heal_pulse')==false and #sooner==0); lit={} -- Held breath.

-- Field Medic: a fifth of what each potion heals: 8 % of max HP, 12 % for the tumbler, of which 8 come in a second
start('vitalist',{field_medic={0,9,9}}); pass(1)
for _,c in ipairs({{'potion',8*1.18},{'sip',8*1.18},{'tumbler',12*1.18}}) do
    e.event(c[1]); pass(0,'9101306'); assert(holds('GiveHeal',8)); pass(1,'9101306'); assert(holds('GiveHeal',c[2]-8))
    pass(2)
end
assert(#lit==3 and lit[3]=='field_medic')
-- with ten steps it ends what Purge ends and every second potion comes back, the kind she used then
g.steps.field_medic={0,10,0}; pass(1)
for _=1,2 do e.event('potion'); pass(3,'9101322 9101306 9101306') end
g.steps.field_medic={0,0,10}; pass(1)
for _,c in ipairs({{'potion'},{'sip',9101333},{'potion'},{'tumbler',9101334},{'sip'},{'potion',9101332}}) do
    e.event(c[1]); local text=table.concat(asks,' '); asks={}; pass(3,'9101306')
    assert(text==(c[2] and c[2]..' 9101306' or '9101306'),c[1]..': '..text)
end
-- Strong dose: every third. Its count starts anew once the skill was closed
g.steps.field_medic={0,0,10,variant=true}; pass(1); local got=''
for _=1,6 do e.event('sip'); got=got..(asks[1]==9101333 and 'x' or '-'); asks={}; pass(3,'9101306') end
assert(got=='--x--x',got); lit={}
-- with every step, then with Strong dose, all of it comes: 33.98 % for the tumbler
for _,c in ipairs({{'potion',40*0.354},{'tumbler',60*0.354},{'potion',40*0.5664,true},{'tumbler',60*0.5664,true}}) do
    g.steps.field_medic={10,10,10,variant=c[3]}; pass(1); e.event(c[1]); local sum=0
    for _=1,24 do
        for _,row in ipairs(asks) do if row==9101306 then sum=sum+value.SBOClass_GiveHeal.CalculationValue end end
        asks={}; now=now+0.25; e.tick()
    end
    assert(#asks==0 and math.abs(sum-c[2])<1e-6,c[1]..': '..sum..' %, not '..c[2])
end

-- Drop Strike's mastery: a kill within 1.5 s of the press gives back its 450 Burst and frees the button, once a use
start('descender',{drop_strike={10,10,10,10,10,10}}); pass(1,'9101300'); assert(e.soon('drop_strike')==true)
actives.start('drop_strike',8,0); now=now+1; e.event('kill'); pass(0,'9101308')
assert(value.SBOClass_GiveBurst.CalculationValue==450 and #sooner==1 and sooner[1]:find('^drop_strike 8'),
    value.SBOClass_GiveBurst.CalculationValue..' '..table.concat(sooner,','))
e.event('kill'); pass(0); actives.reset(); pass(2); assert(#sooner==1)
actives.start('drop_strike',8,0); now=now+2; e.event('kill'); pass(0); assert(#sooner==1,'the kill of another blow')
g.steps.drop_strike={10,10,10,10,10,9}; actives.reset(); pass(1); assert(e.soon('drop_strike')==false)
actives.start('drop_strike',8,0); now=now+1; e.event('kill'); pass(0); assert(#sooner==1)

-- Frenzy's mastery: a kill asks its second row for the seconds left and 2 more, 20 s in all. Nothing without a running
-- one and nothing before the node
start('descender',{frenzy={10,10,10,10,10,10}}); pass(1,'9101300'); e.event('kill'); pass(0)
actives.tick(); actives.start('frenzy',17,11); for _=1,4 do now=now+1; actives.tick() end
g.rows[9101458]=true; e.tick(); e.event('kill'); pass(0,'9101459')
assert(value.SBOClass_FrenzyMore.LifeTime==9,value.SBOClass_FrenzyMore.LifeTime)
for _=1,5 do e.event('kill') end; pass(0,'9101459 9101459 9101459 9101459')
local _,last=actives.left('frenzy'); assert(last==16 and value.SBOClass_FrenzyMore.LifeTime==16,last)
-- the longer one alone on her goes on too. After a death or a map change neither is left while the clock still runs
g.rows={[9101300]=true,[9101459]=true}; actives.reset(); actives.start('frenzy',17,11); e.tick()
e.event('kill'); pass(0,'9101459')
g.rows={[9101300]=true}; e.tick(); e.event('kill'); pass(0)
_,last=actives.left('frenzy'); assert(last==13,last)
g.rows[9101458]=true; e.tick()
g.steps.frenzy[6]=0; actives.reset(); pass(1); actives.start('frenzy',17,11); pass(1); e.event('kill'); pass(0)

-- Counter Plate: a perfect parry fills 10 % of the shield, once a second. A dodge gives nothing before node 2 and does
-- not start that second either
start('exoguard',{counter_plate={0,0,0}}); g.shield='0/200'; pass(1); lit={}
e.event('dodge'); assert(#lit==0); e.event('parry'); pass(0,'9101307')
assert(holds('GiveShield',10) and #lit==1 and lit[1]=='counter_plate')
pass(0.5); e.event('parry'); pass(0.5); e.event('parry'); pass(0,'9101307'); assert(#lit==2)
-- with one step of node 2 a dodge gives a tenth of a parry, with all of them the same 14 %. Both share the second
g.steps.counter_plate={0,1,0}; pass(1); e.event('dodge'); pass(0,'9101307'); assert(holds('GiveShield',1))
g.steps.counter_plate={10,10,0}; pass(1); e.event('dodge'); pass(0,'9101307'); assert(holds('GiveShield',14))
e.event('parry'); pass(0.5); assert(#lit==4)
-- the mastery cuts the next hit: its row is asked, then counts in the 60 % with Brace
g.steps.counter_plate={10,10,10}; pass(1); e.event('parry'); pass(0,'9101390 9101307'); pass(3)
g.steps.brace={0,0,0,0,0,0}; g.rows[9101023]=true; pass(0.25,'9101310'); assert(holds('Guard',-25)); pass(3)
g.rows[9101390]=nil; pass(0.25,'9101310'); assert(holds('Guard',0)); g.rows[9101023]=nil; pass(1)
-- Parry plate: 28 % at a parry, a dodge gives nothing
g.steps.counter_plate={10,10,0,variant=true}; e.tick(); e.event('dodge'); pass(1); e.event('parry')
pass(0,'9101307'); assert(holds('GiveShield',28)); lit={}

-- Stand Together: 8 % less damage, 16 % with its steps. One light when an enemy comes within 15 m after 30 s with none
start('exoguard',{stand_together={0,0,0}}); pass(0.25,'9101310'); assert(holds('Guard',8) and #lit==0)
g.near='149'; pass(0.25); assert(#lit==1 and lit[1]=='stand_together'); pass(40); g.near='-'; pass(29)
g.near='30'; pass(1); assert(#lit==1); g.near='-'; pass(30); g.near='30,40b'; pass(1); assert(#lit==2)
g.steps.stand_together={10,10,10}; pass(0.25,'9101310'); assert(holds('Guard',16))
-- Last line: 24 %, only at half of her HP or less. No light while it does not work
g.steps.stand_together={10,10,10,variant=true}; g.near='-'; pass(0.25,'9101310'); assert(holds('Guard',0)); pass(31)
g.near='30'; pass(1); assert(#lit==2); g.hp=500; pass(0.25,'9101310'); assert(holds('Guard',24) and #lit==3)
g.hp=501; pass(0.25,'9101310'); assert(holds('Guard',0)); lit={}

-- Last Plate: a blast when the shield breaks, once in 45 s, 35 s with its steps. The stun comes from node 2 on
start('exoguard',{last_plate={0,0,0}}); g.shield='0/200'; pass(1)
e.event('broken'); pass(0,'9101392'); assert(#lit==1 and lit[1]=='last_plate' and e.left('last_plate')==45)
pass(44.75); e.event('broken'); pass(0); pass(0.25); e.event('broken'); pass(0,'9101392'); assert(#lit==2)
rests.reset(); g.steps.last_plate={10,1,0}; pass(1); e.event('broken'); pass(0,'9101392 9101393')
assert(e.left('last_plate')==35)
-- while EVE is down or in a cutscene nothing comes and no clock starts
rests.reset(); g.steps.last_plate={10,0,10}; pass(1); g.eve=nil; e.event('broken'); pass(1); g.eve=228
assert(#lit==3 and e.left('last_plate')==0 and e.left('last_plate_refill')==0)
-- the mastery fills the shield with the blast or without it, once in 90 s
rests.reset(); g.steps.last_plate={10,0,10}; pass(1); e.event('broken'); pass(0,'9101392 9101307')
assert(holds('GiveShield',100)); pass(35); e.event('broken'); pass(0,'9101392')
pass(54.75); e.event('broken'); pass(0,'9101392'); pass(0.25); e.event('broken'); pass(0,'9101307'); assert(#lit==6)
lit={}

-- Surrounded: 5 % less damage for each enemy within 8 m, a boss counts as three, 20 % at most. One light at the top
start('exoguard',{surrounded={0,0,0}}); g.near='30,80,81'; pass(0.25,'9101310'); assert(holds('Guard',10))
g.near='30,40,50'; pass(0.25,'9101310'); assert(holds('Guard',15) and #lit==0)
g.near='30b,40'; pass(0.25,'9101310'); assert(holds('Guard',20) and #lit==1 and lit[1]=='surrounded'); pass(3)
g.near='30'; pass(0.25,'9101310'); g.near='30b,40,50'; pass(0.25,'9101310'); assert(#lit==1); pass(10)
g.near='-'; pass(0.25,'9101310'); assert(holds('Guard',0)); g.near='30b,40'; pass(0.25,'9101310'); assert(#lit==2)
-- a boss and two others at 6 % each make 24 %, then 30 % and 15 % more damage with the mastery
g.steps.surrounded={10,0,0}; g.near='30b,40,50'; pass(0.25,'9101310'); assert(holds('Guard',24))
g.steps.surrounded={10,0,10}; pass(0.25,'9101310 9101311 9101312'); assert(holds('Guard',30) and holds('Power',0.15))
-- its reach in tenths of a metre: 8.5 m are within the 8.6 of its third step, not within the 8.4 of the second
g.steps.surrounded={0,2,0}; g.near='85'; pass(0.25,'9101310 9101311 9101312'); assert(holds('Guard',0))
g.steps.surrounded={0,3,0}; pass(0.25,'9101310'); assert(holds('Guard',5)); pass(3)
-- with Stand Together, Brace and Challenge at their highest it is 60 % in all
g.steps={surrounded={10,10,10},stand_together={10,10,10},brace={0,0,10,0,0,0},challenge={0,0,0,0,10,0}}
g.near='30b,40,50'; pass(0.25,'9101310 9101311 9101312'); assert(holds('Guard',46))
g.rows[9101023]=true; pass(0.25,'9101310'); assert(holds('Guard',15))
g.rows[9101381]=true; pass(0.25,'9101310'); assert(holds('Guard',-5)); lit={}

-- Chain Reaction: a kill takes 2 s off each active of the class, a boss's 5 % of HP too. Not a boss's broken shield
start('descender',{chain_reaction={0,0,0}}); pass(1,'9101300'); sooner={}
assert(e.soon('shockwave')==true and e.soon('frenzy')==true)
e.event('kill'); pass(0); assert(#sooner==1 and sooner[1]=='shockwave ricochet drop_strike frenzy 2.0',sooner[1])
assert(#lit==1 and lit[1]=='chain_reaction'); e.event('boss_broken'); pass(0); assert(#sooner==1 and #lit==1)
e.event('boss_share'); pass(0); assert(#sooner==2)
-- 3 s with node 1. The tenth step of node 2 lets the shield count, the ninth does not. The mastery gives 80 Burst
g.steps.chain_reaction={10,9,0}; pass(1); e.event('boss_broken'); assert(#sooner==2)
g.steps.chain_reaction={10,0,0}; pass(1); e.event('kill'); assert(sooner[3]:find(' 3.0$'),sooner[3])
g.steps.chain_reaction={10,10,10}; pass(1); e.event('boss_broken'); pass(0,'9101308')
assert(#sooner==4 and holds('GiveBurst',80)); pass(2)
-- Domino: half as much again, no Burst
g.steps.chain_reaction={10,0,10,variant=true}; pass(1); e.event('kill'); pass(0)
assert(sooner[5]:find(' 4.5$'),sooner[5])
lit={}

-- Executioner: its row stands on EVE beside the kill's holder. A kill shows its light, a boss's 5 % of HP does not
start('descender',{executioner={0,0,0}}); pass(1,'9101300 9101461'); e.event('boss_share'); assert(#lit==0)
e.event('kill'); pass(0); assert(#lit==1 and lit[1]=='executioner'); lit={}

-- Momentum: a perfect parry or dodge asks its row, once a second. The row for two hits comes with the tenth step of
-- node 2 alone
start('descender',{momentum={0,0,0}}); pass(1); e.event('parry'); pass(0,'9101463')
assert(#lit==1 and lit[1]=='momentum'); e.event('dodge'); pass(0); pass(1); e.event('dodge'); pass(0,'9101463')
g.steps.momentum={0,9,0}; pass(1); e.event('parry'); pass(0,'9101463')
g.steps.momentum={0,10,0}; pass(1); e.event('parry'); pass(0,'9101465'); lit={}

-- Blood Rush: a kill heals 3 %. An elite heals 6 % on top with node 2 and nothing more before it
start('descender',{blood_rush={0,0,0}}); g.hp=500; pass(1,'9101300 9101302'); e.event('kill'); pass(0,'9101306')
assert(holds('GiveHeal',3) and #lit==1 and lit[1]=='blood_rush'); pass(10); e.event('elite'); pass(1)
g.steps.blood_rush={0,10,0}; pass(1); e.event('elite'); pass(0,'9101306'); assert(holds('GiveHeal',6)); pass(10)
-- at full HP the tenth step of the mastery alone gives the shield what is over
g.hp=1000; g.shield='0/200'; g.steps.blood_rush={10,0,9}; pass(1); e.event('kill'); pass(0,'9101306'); pass(10)
g.steps.blood_rush={10,0,10}; pass(1); e.event('kill'); pass(0,'9101306 9101307'); assert(value.SBOClass_GiveShield)
pass(10); lit={}

-- Rhythm: a perfect parry or dodge gives 100 Burst, once a second. The heal comes with node 2, 200 with the mastery
start('tachyon',{rhythm={0,0,0}}); g.hp=500; pass(1); e.event('parry'); pass(0,'9101308')
assert(holds('GiveBurst',100) and #lit==1 and lit[1]=='rhythm'); e.event('dodge'); pass(0); assert(#lit==1); pass(20)
g.steps.rhythm={10,10,0}; pass(1); e.event('dodge'); pass(0,'9101306 9101308')
assert(holds('GiveBurst',130) and holds('GiveHeal',2)); pass(20)
g.steps.rhythm={10,10,10}; pass(1); e.event('parry'); pass(0,'9101306 9101308'); assert(holds('GiveBurst',200))
-- Hard beat: half as much again, no heal
pass(20); g.steps.rhythm={10,10,10,variant=true}; pass(1); e.event('parry'); pass(0,'9101308')
assert(holds('GiveBurst',300)); pass(10); lit={}

-- Quick Hands: a perfect parry or dodge takes 1 s off each active of the class, once a second. Beta comes with node 2
start('tachyon',{quick_hands={0,0,0}}); pass(1); sooner={}; assert(e.soon('counter_window') and e.soon('afterimage'))
e.event('parry'); pass(0); assert(#sooner==1 and sooner[1]=='counter_window surge blink_strike afterimage 1.0',sooner[1])
assert(#lit==1 and lit[1]=='quick_hands'); e.event('dodge'); pass(0); assert(#sooner==1)
g.steps.quick_hands={10,10,10}; pass(1); e.event('dodge'); pass(0,'9101309')
assert(sooner[2]:find(' 2.5$') and holds('GiveBeta',20)); pass(10)
g.steps.quick_hands={10,10,10,variant=true}; pass(1); e.event('dodge'); pass(0); assert(sooner[3]:find(' 3.5$'))
lit={}
-- no button of the class opens within 3 s of its last start
start('tachyon'); for _,id in ipairs(Skills.OF.tachyon) do actives.start(id,8,0) end
now=now+1; actives.tick()
for _,id in ipairs(Skills.OF.tachyon) do
    for _=1,4 do actives.sooner(id,2.5) end
    assert(actives.owed(id)==0 and (actives.left(id))==2,id)
end

-- Flow: every fifth hit in a row adds 3 %, 15 % at most. 10 s without a hit or one hit taken end it. The count stops at
-- the most
local function flow(steps,list,want)
    local got={}
    start('tachyon',{flow=steps}); pass(1,'9101302 9101304'); lit={}
    for _,c in ipairs(list) do
        if type(c)=='string' then e.event('hurt') elseif c<0 then now=now-c else for _=1,c do e.event('hit') end end
        now=now+0.0001; e.tick(); got[#got+1]=e.line():match('power ([%d.]+)')
    end
    asks={}
    assert(table.concat(got,' ')==want,table.concat(got,' '))
end
flow({0,0,0},{4,1,20,-9,5,-9.75,-0.25,5,'hurt',200,'hurt'},'0 3 15 15 15 15 0 3 0 15 0')
assert(lit[1]=='flow' and #lit==2,'at its most, again 10 s later')
flow({10,10,10},{3,1,36,200,'hurt','hurt',-10},'0 3.3 30 30 16.4 6.5 0')
-- a pause of 60 s does not end it, 10 s of play after it do
start('tachyon',{flow={0,0,0}}); pass(1,'9101302 9101304'); for _=1,5 do e.event('hit') end
pass(5,'9101311 9101312'); g.paused=true; pass(60); g.paused=nil; pass(4); assert(e.line():find('power 3',1,true),e.line())
pass(1.5,'9101311 9101312'); assert(e.line():find('power 0',1,true),e.line())
-- the tenth step of node 1 alone makes it four hits. Fast current: 30 % more at most, 5 s
flow({9,0,0},{4,1},'0 3.3'); flow({10,0,0,variant=true},{23,1,-4.9,-0.2},'16.4 19.5 19.5 0')
-- the rows: melee and shots alike
start('tachyon',{flow={0,0,0}}); pass(1,'9101302 9101304'); for _=1,5 do e.event('hit') end
pass(0.25,'9101311 9101312'); assert(holds('Power',0.03) and holds('PowerGun',0.03)); lit={}

-- Even Keel: over 50 % HP more damage, at 50 % and under it less damage taken. Everything at any HP with its last step
local function keel(steps,want)
    local got={}
    start('tachyon',{even_keel=steps}); lit={}
    for _,hp in ipairs({1000,510,500,100}) do
        g.hp=hp; now=now+0.25; e.tick()
        got[#got+1]=('%s/%s/%s'):format(e.line():match('guard ([%d.]+), heal 0, power ([%d.]+), speed ([%d.]+)'))
    end
    asks={}
    assert(table.concat(got,' ')==want,table.concat(got,' '))
end
keel({0,0,0},'0/10/0 0/10/0 10/0/0 10/0/0'); assert(#lit==1 and lit[1]=='even_keel')
keel({10,10,9},'0/14.7/5 0/14.7/5 14.7/0/0 14.7/0/0'); keel({10,10,10},'15/15/5 15/15/5 15/15/5 15/15/5')
assert(#lit==0)
keel({0,0,0,variant=true},'0/15/0 0/15/0 0/0/0 0/0/0')
-- its light: not within 5 points of 50 %, not twice in 5 s
start('tachyon',{even_keel={0,0,0}}); lit={}
local function at(...) for _,hp in ipairs({...}) do g.hp=hp; now=now+0.25; e.tick() end return #lit end
assert(at(560,460,540)==0 and at(440)==1 and at(560)==1); now=now+5; assert(at(560)==1 and at(440)==2); asks,lit={},{}

-- sbo class events on: the holders of every trigger with no passive that needs them. Not with a friend linked
start('exoguard'); pass(1); e.events(true); pass(1,'9101300 9101302 9101304'); g.linked=true; pass(1,'9101316')
g.linked=nil; pass(1,'9101300 9101302 9101304'); e.events(false); pass(1,'9101316')
print('classes engine_test ok')
