-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/tachyon.lua over fake tables and the real clock of the skills: the result of the parry step ours
-- from the pass of the start to the end of the row on EVE, those of the dodge steps with node 4 alone, the balance our
-- rows may take in 10 s, the second that the mastery adds to the row and to the button, all of it put back, by the next
-- Lua load too. Another mod's name left alone with one log line.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Tachyon=require('fight.classes.tools.tachyon')
local Cooldown=require('fight.classes.tools.cooldown')
local Steps=require('fight.classes.progress.steps')
local PARRY='P_Eve_Sword_Normal_Guard2_1_JustParry1'
local DODGES={}
for _,form in ipairs({'Sword','Tachy','Fusion'}) do
    for _,lock in ipairs({'Normal','Lockon'}) do
        DODGES[#DODGES+1]=('P_Eve_%s_%s_JustEvade1_1_Cast1'):format(form,lock)
    end
end
local writes=0
local function name(text) return {text=text,ToString=function(n) return n.text end} end
function FName(text) return name(text) end
local results,steps={[PARRY]=PARRY},{} -- results: by step, its SkillResultAlias.
for _,s in ipairs(DODGES) do results[s]='None' end
for s in pairs(results) do
    steps[s]=setmetatable({},{__index=function(_,f) if f=='SkillResultAlias' then return name(results[s]) end end,
        __newindex=function(_,f,v)
            assert(f=='SkillResultAlias' and v.text,f)
            writes=writes+1
            results[s]=v.text
        end})
end
local effects={SBOClass_CounterBalance={CalculationValue=-2},SBOClass_Counter={LifeTime=0},SBOClass_Surge={LifeTime=0},SBOClass_SurgeSpeed={LifeTime=0}}
function StaticFindObject(path)
    local rows=assert(({['/Game/Local/Data/SkillActiveStepTable.SkillActiveStepTable']=steps,
        ['/Game/Local/Data/EffectTable.EffectTable']=effects})[path],path)
    return {type=function() return 'UObject' end,IsValid=function() return true end,
        FindRow=function(_,key) return rows[key] end}
end
local now,ready,shown,bought,asked,logs=0,true,{},nil,{},{}
local points=0 -- How often a step became ours: the wiring starts its guard then.
local cooldown=Cooldown.new({clock=function() return now end,paused=function() return false end})
local function new()
    return Tachyon.new({ready=function() return ready end,
        values=function(id) return bought and Steps.values(id,bought) or nil end,
        runs=function(id) return select(2,cooldown.left(id)) end,longer=cooldown.longer,
        shown=function(row) return shown[row]==true end,
        ask=function(row) asked[#asked+1]=row end,clock=function() return now end,
        log=function(m) logs[#logs+1]=m end,pointing=function() points=points+1 end})
end
local t=new()
local function pass(n) for _=1,n or 1 do now=now+0.25; cooldown.tick(); t.tick() end end
local ROWS={counter_window={'SBOClass_Counter'},surge={'SBOClass_Surge','SBOClass_SurgeSpeed'}}
local function start(id)
    local v=Steps.values(id,bought)
    cooldown.start(id,v.cooldown,v.time)
    for _,r in ipairs(ROWS[id]) do effects[r].LifeTime=v.time end
end
local function are(parry,dodge)
    assert(results[PARRY]==(parry and 'SBOClass_ParryResult' or PARRY),results[PARRY])
    for _,s in ipairs(DODGES) do assert(results[s]==(dodge and 'SBOClass_DodgeResult' or 'None'),s..' '..results[s]) end
end
-- nothing runs: nothing is written, also without our rows
ready=false; pass(4); ready,bought=true,{0,0,0,0,0,0}; pass(40); assert(writes==0); are(false,false)
-- a start: the parry step is ours in that pass. The row is not on her a second later: put back. Shown: ours again
assert(points==0); start('counter_window'); pass(); are(true,false); assert(points==1)
pass(2); are(true,false); pass(2); are(false,false)
shown[9101061]=true; pass(); are(true,false); assert(t.line()=='tachyon: parry ours, dodge own, balance left 6')
-- 6 balance in 10 s: five parries leave it ours, the sixth puts it back. After 10 s it is ours again, if it still runs
for _=1,5 do t.event('counter_window','parry') end
are(true,false); assert(t.line():find('left 1',1,true))
t.event('counter_window','parry'); are(false,false); assert(#asked==0)
pass(40); are(false,false); assert(t.line()=='tachyon: parry own, dodge own, balance left 6')
start('counter_window'); pass(); are(true,false)
-- the class cannot use it now (a bike, another class): put back at once
local kept=bought; bought=nil; pass(); are(false,false); bought=kept; pass(); are(true,false)
shown={}; pass(40); are(false,false)
-- node 4: all six dodge steps too. Every dodge takes 1
bought={0,0,0,10,0,0}; start('counter_window'); shown[9101061]=true; pass(); are(true,true)
for _=1,6 do t.event('counter_window','dodge') end
are(false,false); shown={}; pass(60)
-- one of the steps is changed back while the skill runs: written again within 2 s
start('counter_window'); shown[9101061]=true; pass(); results[PARRY]=PARRY; pass(8); are(true,true)
shown={}; pass(60); are(false,false)
-- the mastery: 3 balance a parry, 2 of them ours, so the third one is the last. A second more in the row, which is asked
-- once. The button waits as much longer. A dodge adds nothing. 20 s in all
bought={10,10,10,10,10,10}
local time=Steps.values('counter_window',bought).time
start('counter_window'); shown[9101061]=true; pass(); are(true,true)
local function runs() return select(2,cooldown.left('counter_window')) end
local before=runs()
t.event('counter_window','parry')
assert(math.abs(effects.SBOClass_Counter.LifeTime-(time-0.25+1))<1e-4 and math.abs(runs()-before-1)<1e-9)
assert(#asked==1 and asked[1]==9101061 and cooldown.busy('counter_window'))
t.event('counter_window','dodge'); assert(#asked==1)
pass(math.ceil(time/0.25)); assert(runs()>0 and cooldown.busy('counter_window'))
pass(8); assert(runs()==0); are(false,false)
assert(math.abs(effects.SBOClass_Counter.LifeTime-time)<1e-4,'its time is put back')
asked,shown={},{}; pass(60); start('counter_window'); shown[9101061]=true; pass()
for _=1,12 do t.event('counter_window','parry') end
assert(#asked==math.ceil(20-time) and math.abs(runs()-(20-0.25))<1e-9,#asked)
-- at the limit a parry with node 5 is still ours and strikes back. The row that takes balance holds 0 until 10 s later
local function takes() return effects.SBOClass_CounterBalance.CalculationValue end
are(true,false); assert(takes()==0 and t.line():find('left 0',1,true),t.line())
pass(39); assert(takes()==0); pass(2); assert(takes()==-2 and t.line():find('left 6',1,true)); are(true,true)
for _=1,3 do t.event('counter_window','parry') end; assert(takes()==0)
-- a row that is no longer on her is not asked again
pass(4); shown,asked={},{}; t.event('counter_window','parry'); assert(#asked==0); pass(90)
assert(math.abs(effects.SBOClass_Counter.LifeTime-time)<1e-4 and takes()==-2)
-- sbo off while it runs: all as shipped
start('counter_window'); shown[9101061]=true; pass(); t.event('counter_window','parry'); are(true,true)
t.stop(); are(false,false); assert(math.abs(effects.SBOClass_Counter.LifeTime-time)<1e-4)
-- a Lua reload while it runs: the next load, whose clocks are at 0, puts the names back in its first pass
pass(); are(true,true); cooldown.reset(); shown={}; t=new(); pass(); are(false,false); assert(#logs==0,logs[1])
-- sbo off before the first pass of that load: the same
shown[9101061]=true; start('counter_window'); pass(); are(true,true); cooldown.reset(); shown={}; t=new(); t.stop()
are(false,false); assert(#logs==0,logs[1])
-- Afterimage in the last 10 s may have taken 2 of the 6: the second parry of 2 balance is the last, not the third. 10 s
-- after its end all 6 are there again
t.stop(); shown={}; pass(90); cooldown.reset(); bought={0,0,0,0,0,0}; assert(t.line():find('left 6',1,true))
cooldown.start('afterimage',15,6); pass(23); assert(t.line():find('left 4',1,true),t.line())
bought={10,10,10,10,10,10}; start('counter_window'); shown[9101061]=true; pass(); are(true,true)
t.event('counter_window','parry'); are(true,true)
t.event('counter_window','parry'); are(true,false); assert(takes()==0 and t.line():find('left 0',1,true),t.line())
pass(41); assert(t.line():find('left 6',1,true),t.line()); t.stop(); shown={}; asked={}
-- another mod's name is left alone: one line, the others written
results[PARRY]='Other_Result'
start('counter_window'); shown[9101061]=true; pass(20)
assert(results[PARRY]=='Other_Result' and results[DODGES[1]]=='SBOClass_DodgeResult' and #logs==1,logs[2])
assert(logs[1]:find('step '..PARRY..' not changed: ',1,true) and logs[1]:find('another mod changed it',1,true),logs[1])
t.stop(); assert(results[PARRY]=='Other_Result' and results[DODGES[1]]=='None' and #logs==1)
-- Surge: nothing below ten steps of its mastery. Then a kill and a perfect parry add a second to both rows, 20 s in all.
-- It leaves the steps alone
results[PARRY]=PARRY; shown={}; pass(90); cooldown.reset(); asked,writes={},0
bought={10,10,10,10,10,9}; start('surge'); shown[9101062]=true; pass()
t.event('surge','kill'); assert(#asked==0); shown={}; pass(90); cooldown.reset()
bought={10,10,10,10,10,10}; time=Steps.values('surge',bought).time
start('surge'); shown[9101062]=true; pass(); t.event('surge','kill')
assert(table.concat(asked,' ')=='9101062 9101513',table.concat(asked,' '))
local want=time-0.25+1
assert(math.abs(effects.SBOClass_Surge.LifeTime-want)<1e-4 and math.abs(effects.SBOClass_SurgeSpeed.LifeTime-want)<1e-4)
t.event('surge','parry'); assert(#asked==4)
for _=1,20 do t.event('surge','kill') end
assert(#asked==2*math.ceil(20-time),#asked); are(false,false); assert(writes==0)
shown={}; pass(4); asked={}; t.event('surge','kill'); assert(#asked==0); pass(90)
assert(math.abs(effects.SBOClass_Surge.LifeTime-time)<1e-4 and math.abs(effects.SBOClass_SurgeSpeed.LifeTime-time)<1e-4)
print('classes tachyon_test ok')
