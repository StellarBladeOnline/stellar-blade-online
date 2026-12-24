-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/burst/slots.lua over fake tables: the buttons of a class pointed at our rows, Burst and cooldown
-- written before the names; every other button, and all four with none asked for, as shipped, also after a Lua reload;
-- a skill that is held too dear to start; 3 s in the row of one with two charges or that a passive may make ready
-- sooner; the cast of each skill in the row it shares; a row another mod changed never written; a write that fails
-- leaves the row as shipped; a pass with nothing new writes nothing, a check every 2 s repairs. The game's block test
-- is left out for a skill that has to start through a stun alone. The price is 0 for one that has to start in a block
-- of her Burst skills.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Slots=require('fight.classes.burst.slots')
local Skills=require('fight.classes.burst.skills')
local writes,refuse={},{} -- Each write as 'row field=value'; refuse: fields that raise.
local function name(text) return {text=text,ToString=function(n) return n.text end} end
function FName(text) return name(text) end
local function row(key,fields) -- As a live row: reads give what was written last.
    return setmetatable({},{__index=fields,__newindex=function(_,f,v)
        if refuse[key..' '..f] then error('no write') end
        writes[#writes+1]=('%s %s=%s'):format(key,f,type(v)=='table' and v.text or type(v)=='boolean' and tostring(v)
            or ('%g'):format(v))
        fields[f]=type(v)=='table' and name(v.text) or type(v)=='boolean' and v
            or type(v)=='number' and string.unpack('f',string.pack('f',v)) -- 4 bytes, as the game.
    end})
end
local commands,skills={},{}
-- The skills with a row and a first step of their own.
local FIRST={SBOClass_VitalStrike='SBOClass_VitalCast',SBOClass_Challenge='SBOClass_DareCast',
    SBOClass_GuardSlam='SBOClass_SlamCast',SBOClass_DropStrike='SBOClass_DropRise',
    SBOClass_BlinkStrike='SBOClass_BlinkCast'}
for _,b in ipairs(Skills.BUTTONS) do
    commands[b.command]=row(b.command,{SkillAlias=name(b.skill),SkillPriorityAlias=name(b.priority)})
end
for _,n in ipairs({'Burst1','Burst2','Burst3','Burst4','VitalStrike','Challenge','GuardSlam','DropStrike',
        'BlinkStrike'}) do
    n='SBOClass_'..n
    skills[n]=row(n,{CoolTime=1.0,UseEnergyAmount=600.0,bIgnoreBlockSkill=false,
        FirstSkillActiveAlias=name(FIRST[n] or 'SBOClass_BurstCast')})
end
local function data(rows) -- A table as StaticFindObject gives it.
    return {type=function() return 'UObject' end,IsValid=function() return true end,
        FindRow=function(_,key) return rows[key] end}
end
local tables={['/Game/Local/Data/SkillCommandTable.SkillCommandTable']=data(commands),
    ['/Game/Local/Data/SkillTable.SkillTable']=data(skills)}
function StaticFindObject(path) return tables[path] end
local now,held,own,logs=0,{},{},{} -- own: by skill, what its steps changed.
local Steps=require('fight.classes.progress.steps')
local function button(id) -- As tools/use.lua's.
    local v,x=Steps.values(id),own[id] or {}
    return {cost=x.cost or v.cost,cooldown=x.cooldown or v.cooldown,charges=x.charges or 1,left=x.left or 1,
        held=held[id]==true,soon=x.soon,cast=x.cast,through=x.through==true,free=x.free==true}
end
local function new()
    return Slots.new({button=button,clock=function() return now end,log=function(m) logs[#logs+1]=m end})
end
local s=new()
local function pass(want) writes={}; now=now+0.25; s.tick(want); return table.concat(writes,'\n') end
-- Button i's two names as they are now.
local function names(i)
    local r=commands[Skills.BUTTONS[i].command]
    return r.SkillAlias.text..' '..r.SkillPriorityAlias.text
end
local SHIPPED={}
for i in ipairs(Skills.BUTTONS) do SHIPPED[i]=names(i) end
local function shipped(...) for _,i in ipairs({...}) do assert(names(i)==SHIPPED[i],i..': '..names(i)) end end
local function cost(n) return skills['SBOClass_'..n].UseEnergyAmount end
local function cast(n) return skills['SBOClass_'..n].FirstSkillActiveAlias.text end
-- no class: nothing written
assert(pass({})=='' and s.id(1)==nil); shipped(1,2,3,4)
assert(s.line()=='1 own, 2 own, 3 own, 4 own',s.line())
-- a class: Burst, cooldown and cast, then the names
local VITALIST=Skills.OF.vitalist
assert(pass(VITALIST)==[[SBOClass_Burst1 CoolTime=12
SBOClass_Burst1 UseEnergyAmount=500
SBOClass_Burst1 FirstSkillActiveAlias=SBOClass_PulseCast
P_Eve_Sword_Burst_SpinAttack1_1 SkillAlias=SBOClass_Burst1
P_Eve_Sword_Burst_SpinAttack1_1 SkillPriorityAlias=None
SBOClass_VitalStrike CoolTime=8
P_Eve_Sword_Burst_FinishAttack1_1 SkillAlias=SBOClass_VitalStrike
P_Eve_Sword_Burst_FinishAttack1_1 SkillPriorityAlias=None
SBOClass_Burst3 CoolTime=10
SBOClass_Burst3 UseEnergyAmount=400
SBOClass_Burst3 FirstSkillActiveAlias=SBOClass_PurgeCast
P_Eve_Sword_Burst_MeleeCombatBuff1_1 SkillAlias=SBOClass_Burst3
SBOClass_Burst4 CoolTime=60
SBOClass_Burst4 UseEnergyAmount=1200
SBOClass_Burst4 FirstSkillActiveAlias=SBOClass_ReviveCast
P_Eve_Sword_Burst_MassiveAttack1_1 SkillAlias=SBOClass_Burst4
P_Eve_Sword_Burst_MassiveAttack1_1 SkillPriorityAlias=None]],table.concat(writes,'\n'))
assert(s.id(1)=='heal_pulse' and s.id(2)=='vital_strike' and s.id(3)=='purge' and s.id(4)=='revive')
assert(s.line()=='1 heal_pulse 500 / 12 s, 1 of 1 left, 2 vital_strike 600 / 8 s, 1 of 1 left, '
    ..'3 purge 400 / 10 s, 1 of 1 left, 4 revive 1200 / 60 s, 1 of 1 left',s.line())
for _=1,12 do assert(pass(VITALIST)=='','nothing new') end
-- used, by the wheel or a button: the button refuses, then works again
held.heal_pulse=true
assert(pass(VITALIST)=='SBOClass_Burst1 UseEnergyAmount=1e+06' and cost('Burst1')==1000000)
assert(s.line():find('1 heal_pulse 500 / 12 s, 1 of 1 left, locked, 2',1,true),s.line())
held.heal_pulse=nil
assert(pass(VITALIST)=='SBOClass_Burst1 UseEnergyAmount=500')
-- steps bought: the Burst and the cooldown in the next pass, a half number once. With two charges the game's own
-- cooldown is the 3 s between two starts
own={heal_pulse={cooldown=11.7},vital_strike={cost=585}}
assert(pass(VITALIST)=='SBOClass_Burst1 CoolTime=11.7\nSBOClass_VitalStrike UseEnergyAmount=585')
now=now+2; assert(pass(VITALIST)=='','11.7 holds')
own={heal_pulse={cooldown=9,charges=2,left=1}}
assert(pass(VITALIST)=='SBOClass_Burst1 CoolTime=3\nSBOClass_VitalStrike UseEnergyAmount=600' and Slots.LEAST==3)
assert(s.line():find('1 heal_pulse 500 / 9 s, 1 of 2 left, 2',1,true),s.line())
-- one that a passive may make ready sooner: the game's own cooldown must not hold the button longer than ours
own={heal_pulse={soon=true}}; assert(pass(VITALIST)=='')
assert(s.line():find('1 heal_pulse 500 / 12 s, 1 of 1 left, 2',1,true),s.line())
own={}; assert(pass(VITALIST)=='SBOClass_Burst1 CoolTime=12')
-- one that has to start through a stun: the row leaves out the game's block test for as long. The skill of the next
-- class there does not, nor does the row once the button is back, also after a Lua reload
local function through(n) return skills['SBOClass_'..n].bIgnoreBlockSkill end
own={purge={through=true}}; assert(pass(VITALIST)=='SBOClass_Burst3 bIgnoreBlockSkill=true' and pass(VITALIST)=='')
own={}; assert(pass(VITALIST)=='SBOClass_Burst3 bIgnoreBlockSkill=false')
own={purge={through=true}}; pass(VITALIST)
assert(through('Burst3') and not through('Burst1') and not through('VitalStrike'))
pass(Skills.OF.splicer); assert(names(3)=='SBOClass_Burst3 None' and through('Burst3')==false)
pass(VITALIST); assert(through('Burst3')); pass({}); shipped(1,2,3,4); assert(through('Burst3')==false)
pass(VITALIST); s=new(); pass({}); shipped(1,2,3,4); assert(through('Burst3')==false)
-- one that has to start in a block of her Burst skills: no price, unless it is locked
own={}; pass(VITALIST); assert(s.free(3)==false and s.free(4)==false)
own={purge={free=true}}; assert(pass(VITALIST)=='SBOClass_Burst3 UseEnergyAmount=0' and s.free(3)==true)
assert(s.free(1)==false)
held.purge=true; assert(pass(VITALIST)=='SBOClass_Burst3 UseEnergyAmount=1e+06' and s.free(3)==false); held.purge=nil
assert(pass(VITALIST)=='SBOClass_Burst3 UseEnergyAmount=0')
own={}; assert(pass(VITALIST)=='SBOClass_Burst3 UseEnergyAmount=400' and s.free(3)==false)
-- another class: the third button too. The row holds the cooldown alone: the lock waits for the effect
pass(Skills.OF.splicer); assert(names(2)=='SBOClass_Burst2 None' and names(3)=='SBOClass_Burst3 None'); shipped(4)
pass(Skills.OF.overseer); shipped(3,4)
assert(skills.SBOClass_Burst1.CoolTime==15 and skills.SBOClass_Burst2.CoolTime==12)
pass(Skills.OF.tachyon)
assert(skills.SBOClass_Burst1.CoolTime==15 and skills.SBOClass_Burst2.CoolTime==20)
-- a skill with a cast of its own: in the row it shares, before the button is pointed. The next skill there gets its own
-- or the common one back. A cast that the steps give goes first. A row of its own keeps the step it has
s.tick({})
assert(pass(Skills.OF.descender):find([[SBOClass_Burst1 FirstSkillActiveAlias=SBOClass_ShockwaveCast
P_Eve_Sword_Burst_SpinAttack1_1 SkillAlias=SBOClass_Burst1]],1,true),table.concat(writes,'\n'))
assert(cast('Burst1')=='SBOClass_ShockwaveCast' and cast('Burst2')=='SBOClass_RicochetCast'
    and names(3)=='SBOClass_DropStrike None' and cast('DropStrike')=='SBOClass_DropRise'
    and names(4)=='SBOClass_Burst4 None' and cast('Burst4')=='SBOClass_FrenzyCast')
own={shockwave={cast='SBOClass_NextCast'}}
assert(pass(Skills.OF.descender)=='SBOClass_Burst1 FirstSkillActiveAlias=SBOClass_NextCast',table.concat(writes,'\n'))
own={}; pass(Skills.OF.descender); assert(cast('Burst1')=='SBOClass_ShockwaveCast')
-- Blink Strike: ten steps of its fourth node change its first step alone, nine do not. Without them it is back
pass(Skills.OF.tachyon)
assert(names(3)=='SBOClass_BlinkStrike None' and cast('BlinkStrike')=='SBOClass_BlinkCast'
    and cast('Burst1')=='SBOClass_CounterCast' and cast('Burst2')=='SBOClass_SurgeCast'
    and names(4):find('^SBOClass_Burst4 ') and cast('Burst4')=='SBOClass_AfterCast',names(4))
own={blink_strike={cast=Steps.values('blink_strike',{0,0,0,9,0,0}).cast}}; assert(pass(Skills.OF.tachyon)=='')
own={blink_strike={cast=Steps.values('blink_strike',{0,0,0,10,0,0}).cast}}
assert(pass(Skills.OF.tachyon)=='SBOClass_BlinkStrike FirstSkillActiveAlias=SBOClass_BlinkVanish',
    table.concat(writes,'\n'))
own={}; assert(pass(Skills.OF.tachyon)=='SBOClass_BlinkStrike FirstSkillActiveAlias=SBOClass_BlinkCast')
pass(Skills.OF.lancer); assert(cast('Burst1')=='SBOClass_BurstCast')
pass(Skills.OF.exoguard); assert(cast('Burst1')=='SBOClass_ShieldBoostCast' and cast('Burst2')=='SBOClass_BraceCast')
assert(names(3)=='SBOClass_Challenge None' and names(4)=='SBOClass_GuardSlam None')
pass(VITALIST); assert(cast('Burst1')=='SBOClass_PulseCast' and cast('VitalStrike')=='SBOClass_VitalCast')
-- back: at once, with no pass
s.tick({}); shipped(1,2,3,4); assert(s.id(1)==nil)
pass(VITALIST); assert(names(1)=='SBOClass_Burst1 None','pointed again after back')
-- a Lua reload with the buttons ours, the last one half put back: the new load puts them back in its first pass
commands[Skills.BUTTONS[2].command].SkillPriorityAlias=name(Skills.BUTTONS[2].priority)
s=new(); pass({}); shipped(1,2,3,4)
-- or it takes them over
pass(VITALIST); s=new(); assert(pass(VITALIST)=='' and s.id(2)=='vital_strike')
-- a skill's own row on a button, one this load does not start there: ours all the same, in any case
for _,alias in ipairs({'SBOClass_GuardSlam','sboclass_guardslam'}) do
    commands[Skills.BUTTONS[4].command].SkillAlias=name(alias)
    commands[Skills.BUTTONS[4].command].SkillPriorityAlias=name('None')
    s=new(); pass({}); shipped(1,2,3,4)
end
pass(VITALIST)
-- a name the game wrote in another case is the same name
commands[Skills.BUTTONS[1].command].SkillAlias=name('sboclass_burst1'); now=now+2; assert(pass(VITALIST)=='')
-- changed behind our back: repaired within 2 s
skills.SBOClass_Burst1.CoolTime=1; skills.SBOClass_Burst1.FirstSkillActiveAlias=name('None')
commands[Skills.BUTTONS[2].command].SkillAlias=name('None')
commands[Skills.BUTTONS[2].command].SkillPriorityAlias=name(Skills.BUTTONS[2].priority)
for _=1,8 do pass(VITALIST) end
assert(skills.SBOClass_Burst1.CoolTime==12 and cast('Burst1')=='SBOClass_PulseCast')
assert(names(2)=='SBOClass_VitalStrike None')
-- another mod's: left alone, one line; ours again once it is gone
s.tick({}); logs={}
commands[Skills.BUTTONS[1].command].SkillAlias=name('Other_Skill')
for _=1,20 do assert(not pass(VITALIST):find('SpinAttack',1,true)) end
assert(names(1)=='Other_Skill '..Skills.BUTTONS[1].priority and s.id(1)==nil and s.id(2)=='vital_strike')
s.tick({}); assert(names(1)=='Other_Skill '..Skills.BUTTONS[1].priority); shipped(2,3,4)
local n=0
for _,l in ipairs(logs) do if l:find('another mod',1,true) then n=n+1 end end
assert(n==1,n)
commands[Skills.BUTTONS[1].command].SkillAlias=name('None')
for _=1,9 do pass(VITALIST) end
assert(s.id(1)=='heal_pulse')
-- a write that fails: the row as shipped, one line, tried again every 2 s
for _,field in ipairs({'P_Eve_Sword_Burst_SpinAttack1_1 SkillPriorityAlias','P_Eve_Sword_Burst_SpinAttack1_1 SkillAlias',
        'SBOClass_Burst1 UseEnergyAmount','SBOClass_Burst1 CoolTime','SBOClass_Burst1 FirstSkillActiveAlias'}) do
    s.tick({}); skills.SBOClass_Burst1.CoolTime=1; skills.SBOClass_Burst1.UseEnergyAmount=600
    skills.SBOClass_Burst1.FirstSkillActiveAlias=name('None')
    logs,refuse={},{[field]=true}
    for _=1,20 do pass(VITALIST) end
    shipped(1); assert(s.id(1)==nil and s.id(2)=='vital_strike' and s.id(3)=='purge' and s.id(4)=='revive',field)
    local lines=table.concat(logs,'\n')
    assert(select(2,lines:gsub('no write',''))==1,lines)
    refuse={}
    for _=1,9 do pass(VITALIST) end
    assert(s.id(1)=='heal_pulse' and names(1)=='SBOClass_Burst1 None',field)
end
-- a put-back that fails is tried again too
refuse={['P_Eve_Sword_Burst_SpinAttack1_1 SkillAlias']=true}; pass({}); assert(names(1)~=SHIPPED[1]); shipped(2,3,4)
refuse={}
for _=1,8 do pass({}) end
shipped(1)
-- our rows are not in the tables, then no table at all: EVE's own, nothing raised
s.tick({}); local gone=skills.SBOClass_Burst1; skills.SBOClass_Burst1=nil
pass(VITALIST); shipped(1); assert(s.id(1)==nil); skills.SBOClass_Burst1=gone
s.tick({}); tables={}; package.loaded['core.unreal']=nil
package.loaded['fight.classes.burst.slots']=nil; package.loaded['fight.classes.rows.live']=nil
Slots=require('fight.classes.burst.slots'); s=new(); pass(VITALIST); s.tick({}); shipped(1,2,3,4); assert(s.id(2)==nil)
print('classes burst slots_test ok')
