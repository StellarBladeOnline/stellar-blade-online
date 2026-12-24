-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/rows/live.lua over fake tables that keep a number as the game does, in 4 bytes: nothing written before
-- our rows are in; the fields of the steps bought, each once; a pass with nothing new looks no row up; another class
-- and a step back written; a variant switched; at most 20 rows a pass; a row that cannot be found is said once and
-- tried again every 2 s, while the others are written.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local L=require('fight.classes.rows.list')
local now,ready,looks,writes,logs=0,false,0,{},{}
local rows,tables={},{}
for _,r in ipairs(L.ROWS) do
    local of=tables[r[1]] or {}
    tables[r[1]]=of
    local fields={}
    of[r[2]]=setmetatable({},{__index=fields,__newindex=function(_,f,v)
        writes[#writes+1]=r[2]:sub(10)..'.'..f
        fields[f]=string.unpack('f',string.pack('f',v))
    end})
    if r[1]~='CharacterTable' then rows[r[2]:sub(10)]=fields end
end
function StaticFindObject(path)
    local of=tables[path:match('^/Game/Local/Data/(%a+)%.%1$')]
    return of and {type=function() return 'UObject' end,IsValid=function() return true end,
        FindRow=function(_,key) looks=looks+1 return of[key] end}
end
local Live=require('fight.classes.rows.live')
local function new()
    return Live.new({ready=function() return ready end,clock=function() return now end,
        log=function(m) logs[#logs+1]=m end})
end
local l=new()
-- One pass: how many rows it looked up and the fields it wrote, sorted.
local function pass(...)
    looks,writes,now=0,{},now+0.25
    l.tick({...})
    table.sort(writes)
    return looks,table.concat(writes,' ')
end
local function near(a,b) return math.abs(a-b)<1e-5 end

assert(pass({'heal_pulse',{0,0,0,0,0,0}})==0 and #writes==0,'our rows are not in yet')
ready=true
local n,fields=pass({'heal_pulse',{0,0,0,0,0,0}})
assert(n==3 and fields=='AfterGlow.CalculationValue HealPulse.CalculationValue PulseShield.CalculationValue',fields)
assert(rows.HealPulse.CalculationValue==35 and rows.PulseShield.CalculationValue==0)
for _=1,20 do assert(pass({'heal_pulse',{0,0,0,0,0,0}})==0) end
-- one step: its own field alone
n,fields=pass({'heal_pulse',{0,1,0,0,0,0}})
assert(n==1 and fields=='HealPulse.CalculationValue' and rows.HealPulse.CalculationValue==36)
-- the variant switched on and off with the same steps: written each time, nothing in between
local slow={0,1,0,0,0,0,variant=true}
n,fields=pass({'heal_pulse',slow})
assert(n==1 and fields=='HealPulse.CalculationValue' and near(rows.HealPulse.CalculationValue,57.6),fields)
assert(pass({'heal_pulse',slow})==0)
n,fields=pass({'heal_pulse',{0,1,0,0,0,0,variant=false}})
assert(n==1 and fields=='HealPulse.CalculationValue' and rows.HealPulse.CalculationValue==36)
-- 0.14 is not a number the game's 4 bytes hold: written once, it holds
n=pass({'counter_window',{10,10,10,0,0,0}})
assert(n==3 and near(rows.Counter.CalculationValue,0.14) and rows.Counter.LifeTime==11)
for _=1,20 do assert(pass({'counter_window',{10,10,10,0,0,0}})==0) end
-- a Lua reload: what stands in the rows already is read, not written
l=new(); n,fields=pass({'counter_window',{10,10,10,0,0,0}}); assert(n==3 and fields=='')
-- another class, and back with fewer steps; a skill listed twice is one
pass({'sentry',{0,10,0,0,0,0}},{'sentry',{0,10,0,0,0,0}})
assert(rows.Sentry.LifeTime==16 and rows.SentryTwo.LifeTime==16 and near(rows.SentryHit.CalculationValue,-0.5))
n,fields=pass({'counter_window',{10,0,0,0,0,0}})
assert(fields=='Counter.CalculationValue Counter.LifeTime' and near(rows.Counter.CalculationValue,0.1))
-- the passive's rows, Vital Strike's in the skill table, a reach in the filter table
pass({'second_wind',{10,0,0}},{'vital_strike',{0,0,0,10,0,0}},{'shockwave',{10,10,10,0,0,0}})
assert(rows.SecondWindHeal.CalculationValue==60 and rows.VitalStrike.AttackDamageRate==7.5)
assert(rows.ShockFilter.FarDistance==900 and rows.VitalStrike.ShieldAttackDamageRate==7.5)
-- a field with a number at its end
pass({'executioner',{0,3,0}}); assert(rows.ExecutionerMark.ConditionActive_ActorStatCheckValue1==33)

-- at most 20 rows a pass, the rest in the next ones
l=new()
local many,total={},0
for id in pairs(require('fight.classes.progress.skill_nodes')) do many[#many+1]={id,{1,1,1,1,1,1}} end
for i=1,20 do
    local n=pass(table.unpack(many))
    assert(n<=Live.MOST,n)
    total=total+n
    if n==0 then assert(i>3) break end
end
assert(total==#(function() local seen,out={},{} for _,s in ipairs(many) do
    for _,e in ipairs(require('fight.classes.progress.steps').rows(s[1],s[2])) do
        if not seen[e[1]] then seen[e[1]]=true out[#out+1]=e[1] end
    end
end return out end)(),total)
assert(pass(table.unpack(many))==0 and #logs==0)

-- a row that cannot be found: said once, tried again after 2 s, the other rows written at once
l=new()
local gone=tables.EffectTable.SBOClass_AfterGlow
tables.EffectTable.SBOClass_AfterGlow=nil
pass({'heal_pulse',{0,10,0,10,0,0}})
assert(rows.HealPulse.CalculationValue==45 and #logs==1 and logs[1]:find('SBOClass_AfterGlow',1,true),logs[1])
for _=1,7 do assert(pass({'heal_pulse',{0,10,0,10,0,0}})==0) end
assert(pass({'heal_pulse',{0,10,0,10,0,0}})==1 and #logs==1)
assert(pass({'heal_pulse',{0,9,0,10,0,0}})==1 and rows.HealPulse.CalculationValue==44)
tables.EffectTable.SBOClass_AfterGlow=gone
for _=1,8 do pass({'heal_pulse',{0,9,0,10,0,0}}) end
assert(rows.AfterGlow.CalculationValue==15 and #logs==1)
-- a write that does not hold is a failure too
local real=tables.EffectTable.SBOClass_HealPulse
tables.EffectTable.SBOClass_HealPulse=setmetatable({},{__index={CalculationValue=1.0},__newindex=function() end})
pass({'heal_pulse',{0,0,0,0,0,0}})
assert(#logs==2 and logs[2]:find('CalculationValue reads 1.0',1,true),logs[2])
tables.EffectTable.SBOClass_HealPulse=real
print('classes live_test ok')
