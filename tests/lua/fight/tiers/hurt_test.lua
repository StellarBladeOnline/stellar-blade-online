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
