-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/tiers/hurt.lua: only kind 2 of the two rows may fire; fire refuses before the rows are in and for a name the
-- game has not made, then fires CreateSBZoneEvent(2, the row's FName) once the traits line reads rows. Fakes with
-- neutral names stand in for UE4SS's globals.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
package.loaded.UEHelpers={}
package.loaded['core.player']={her=function() return nil end} -- At the title: no EVE.
local calls={}
local names={SBOTier_Hurt05=7,SBOTier_Hurt10=8}
EFindName={FNAME_Find=0}
function FName(text) return {text=text,GetComparisonIndex=function() return names[text] or 0 end} end
local lib={CreateSBZoneEvent=function(_,kind,name) calls[#calls+1]={kind,name.text} end,IsValid=function() return true end,
    type=function() return 'UObject' end}
local aeffect={type=function() return 'UObject' end,IsValid=function() return true end,GetAddress=function() return 0x5a000 end,
    IsA=function(_,c) return c.path=='/Script/Engine.DataTable' end,FindRow=function() return nil end}
local classes={}
function StaticFindObject(path)
    if path=='/Script/SB.Default__SBBlueprintLibrary' then return lib end
    if path=='/Game/Local/Data/EventActorEffectTable.EventActorEffectTable' then return aeffect end
    if path:find('^/Script/') then
        classes[path]=classes[path] or {path=path,IsValid=function() return true end,type=function() return 'UObject' end}
        return classes[path]
    end
end
local Hurt=require('fight.tiers.hurt')

assert(Hurt.allowed(2,'SBOTier_Hurt05') and Hurt.allowed(2,'SBOTier_Hurt10'))
assert(not Hurt.allowed(0,'SBOTier_Hurt05') and not Hurt.allowed(2,'RL_HZ_E_Hurt05') and not Hurt.allowed(2,nil))

local status=''
local h=Hurt.new({log=function() end,status=function() return status end,ask=function() return true end})
local ok,why=h.fire('stomp')
assert(ok==false and why=='the tier traits rows are not in' and #calls==0)
-- An earlier Lua load put the rows in: the line reads rows.
status='traits=rows added=2/2\n'
h.tick()
assert(h.ready())
ok,why=h.fire('stomp')
assert(ok==true and calls[1][1]==2 and calls[1][2]=='SBOTier_Hurt05')
ok=h.fire('quake')
assert(ok==true and calls[2][2]=='SBOTier_Hurt10')
ok,why=h.fire('split')
assert(ok==false and why=='no such hurt' and #calls==2)
names.SBOTier_Hurt05=nil
ok,why=h.fire('stomp')
assert(ok==false and why=='SBOTier_Hurt05 is not a name yet' and #calls==2)
-- At the title on the coop save files with SP installed: one request naming EventActorEffectTable only; on your own
-- saves none. Without SP (world tiers never run) none either: the native request queue's 8 lines stay for the others.
local asked={}
local sp=false
local h3=Hurt.new({log=function() end,status=function() return 'traits=off\n' end,installed=function() return sp end,
    ask=function(l) asked[#asked+1]=l return true,'asked' end})
h3.title(true,true)
assert(#asked==0,'without SP')
h3=Hurt.new({log=function() end,status=function() return 'traits=off\n' end,installed=function() return true end,
    ask=function(l) asked[#asked+1]=l return true,'asked' end})
h3.title(true,false)
assert(#asked==0)
h3.title(true,true)
assert(#asked==1 and asked[1]=='traits rows EventActorEffectTable=0x5a000',tostring(asked[1]))
-- Rows that read back other than written (here the table finds no row): no hurt this game run, said once.
do
    local said,line={},'traits=off\n'
    local h4=Hurt.new({log=function(m) said[#said+1]=m end,status=function() return line end,
        installed=function() return true end,ask=function() return true,'asked' end})
    h4.title(true,true)
    line='traits=rows added=2/2 char=0/0 skills=0/0 stance=0/0\n'
    local WRONG='tier traits: rows read back other than written: no stomp and no quake'
    local function wrong()
        local n=0
        for _,m in ipairs(said) do if m==WRONG then n=n+1 end end
        return n
    end
    local t0=os.clock()
    while wrong()==0 and os.clock()-t0<5 do h4.tick() end
    assert(wrong()==1 and not h4.ready(),table.concat(said,' | '))
    local why=false
    for _,m in ipairs(said) do why=why or m:find('SBOTier_Hurt05 is not in EventActorEffectTable',1,true)~=nil end
    assert(why,table.concat(said,' | '))
    h4.tick()
    h4.tick()
    assert(wrong()==1)
    assert(not h4.ready(),'the read-back verdict stays')
end
-- A row whose donor SB changed (another target, a condition): the alias reads back right, the rest does not. No hurt
-- this game run. The rows of the donor's shape read back fine.
for _,case in ipairs({{},{'ToTarget',1},{'EventorType',2},{'EventCondition','Some_Condition'},
    {'EventConditionGroup','Some_Group'},{'ToCaster',1}}) do
    local said,line={},'traits=off\n'
    names.SBOTier_Hurt05=7
    local find_row=aeffect.FindRow
    aeffect.FindRow=function(_,name)
        local r={ID=name=='SBOTier_Hurt05' and 9100001 or 9100002,
            ActorEffectAlias=name=='SBOTier_Hurt05' and 'HPPercentRateDamage5' or 'HPPercentRateDamage10',
            ToTarget=0,EventorType=0,EventCondition='None',EventConditionGroup='None',ToCaster=0}
        if case[1] then r[case[1]]=case[2] end
        return r
    end
    local h5=Hurt.new({log=function(m) said[#said+1]=m end,status=function() return line end,
        installed=function() return true end,ask=function() return true,'asked' end})
    h5.title(true,true)
    line='traits=rows added=2/2 char=0/0 skills=0/0 stance=0/0\n'
    local function wrong()
        return table.concat(said,'\n'):find('tier traits: rows read back other than written',1,true)
    end
    local t0=os.clock()
    while not (h5.ready() or wrong()) and os.clock()-t0<5 do h5.tick() end
    assert((wrong()~=nil)==(case[1]~=nil) and h5.ready()==(case[1]==nil),
        (case[1] or 'as written')..': '..table.concat(said,' | '))
    assert(h5.fire('stomp')==(case[1]==nil),case[1])
    aeffect.FindRow=find_row
end
-- A refusal that stays: no hurt this game run.
local h2=Hurt.new({log=function() end,status=function() return 'traits=refused why=id row=1\n' end,
    ask=function() return true end})
h2.tick()
assert(not h2.ready())
-- sbo off: the tick ends the title's wait once; the rows already in stay
h.tick(true)
h.tick(true)
assert(h.ready())
print('hurt_test ok')
