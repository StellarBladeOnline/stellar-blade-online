-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/passives/engine.lua over a fake game that runs the rows it is asked: Second Wind's row put on EVE,
-- again after her death or a map change, never twice in 2 s, ended with the class or where the skills are off; nothing
-- asked in a pause, while she is away or with no list of her rows; its clock by its steps and its notice; what stands
-- after a Lua reload and after sbo off. Field dressing under 30 % of max HP, once in 180 s, for each class but the
-- Vitalist. Then three made-up passives: triggers, one parry or dodge a second, an error in one, sums within 60 %,
-- sooner.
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
local rests,e
local function new()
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
                ..' near='..(g.near or '-')..'\nother=1\n'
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
        say=function(...) said[#said+1]=table.concat({...},' ') end,log=function(m) logs[#logs+1]=m end})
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
assert(e.line()=='passives: holds 9101002, guard 0, power 0, speed 0, Burst 0 of 400, events: none',e.line())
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
    start('vitalist',{second_wind=steps}); pass(1,'9101002')
    e.event('wind')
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

-- Made-up passives of a class: one entry each, beside their ids and their numbers
local ran={}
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
    ran.s=('%g %g %d %d %s'):format(s.share,s.shield,near,bosses,tostring(s.now==now))
    return {guard=x.v.less,power=ran.power,speed=near}
end}
start('tachyon',{t_just={10,0,0}})
-- the holder of a trigger comes with the passive that needs it, one for both that share it
pass(1,'9101302'); assert(e.soon('surge')==true and e.soon('counter_window')==false)
ran={}; e.event('parry'); assert(#ran==1 and ran[1]=='parry 1 10 '..now,ran[1])
assert(asks[1]==9101306 and asks[2]==9101308 and value.SBOClass_GiveHeal.CalculationValue==5)
assert(table.concat(sooner,', ')=='counter_window surge 1.5, surge 2',table.concat(sooner,', ')); asks={}
-- one parry or dodge a second. x keeps what the passive counts
e.event('dodge'); now=now+0.9; e.event('parry'); assert(#ran==1); now=now+0.1; e.event('dodge')
assert(ran[2]:find('dodge 2',1,true)); asks={}; pass(0.25); e.event('elite')
assert(ran[3]:find('elite 3',1,true) and #ran==3); asks={}
e.event('kill'); e.event('wind'); assert(#ran==3 and #said==0)
assert(e.line()=='passives: holds 9101302, guard 0, power 0, speed 0, Burst 150 of 400, '
    ..'events: parry 2, dodge 2, kill 1, wind 1, elite 1',e.line())
-- a pause: run, given after it
pass(3,'9101306'); g.paused=true; e.event('parry'); pass(1); g.paused=nil; pass(0.25,'9101306 9101308')
-- closed: its count is gone
g.steps={}; pass(1,'9101316'); e.event('parry'); assert(#ran==4); g.steps={t_just={0,0,0}}; pass(1,'9101302')
e.event('parry'); assert(ran[5]:find('parry 1 0',1,true)); asks={}

-- an error in one does not stop another. Said once
start('tachyon',{t_bad={0,0,0},t_sum={0,0,0}}); ran={}
g.near,g.shield='3,8b,9','50/200'
pass(1,'9101310 9101313 9101300'); assert(ran.s=='100 25 2 1 true',ran.s)
e.event('kill'); e.event('kill'); assert(ran[1]=='sum' and ran[2]=='sum')
assert(logs[#logs]:find('t_bad',1,true) and logs[#logs]:find('broken',1,true))
n=#logs; e.event('kill'); assert(#logs==n)
-- the sums: written and asked when they change, to a tenth. Power has two rows and a hundredth
local function holds(row,x) return math.abs(value['SBOClass_'..row].CalculationValue-x)<1e-6 end
assert(holds('Guard',8) and holds('Speed',2)); pass(3)
ran.power=12.34; pass(0.25,'9101311 9101312'); assert(holds('Power',0.123) and holds('PowerGun',0.123))
ran.power=12.31; pass(3); ran.power=0; pass(0.25,'9101311 9101312'); assert(holds('Power',0)); pass(3)
assert(e.line():find('holds 9101300 9101310 9101311 9101312 9101313, guard 8, power 0, speed 2, ',1,true),e.line())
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
-- what of a heal still waits is lost with the class and with sbo off: another class or a later sbo on gets none of it
List.PASSIVES.t_just.run=function(x) x.p.heal(20) end
start('tachyon',{t_just={0,0,0}}); pass(1,'9101302'); e.event('parry'); pass(0,'9101306')
g.class='exoguard'; pass(5,'9101316'); g.class='tachyon'; pass(1,'9101302')
now=now+9; e.event('parry'); pass(0,'9101306'); stop(9,'9101316 9101316 9101316'); pass(5,'9101302')

-- sbo class events on: the holders of every trigger with no passive that needs them. Not with a friend linked
start('exoguard'); pass(1); e.events(true); pass(1,'9101300 9101302 9101304'); g.linked=true; pass(1,'9101316')
g.linked=nil; pass(1,'9101300 9101302 9101304'); e.events(false); pass(1,'9101316')
print('classes engine_test ok')
