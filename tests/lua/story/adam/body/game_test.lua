-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/body/game.lua's pod_look over a fake pod: the clean materials on slots 0 and 2, the blue light in front of
-- the open side with its values; a light that cannot be made raises with the mesh's own materials back.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
package.loaded.UEHelpers={}
local function object(t)
    t.type=function() return 'UObject' end
    t.IsValid=function() return true end
    return t
end
StaticFindObject=function(path)
    return object({path=path,MakeTransform=function() return {} end})
end
local Stand=require('story.adam.body.stand')
local Game=require('story.adam.body.game')
local slots,light,order={},nil,{}
local function said(name) return function(_,v) order[#order+1]=name; light[name]=v end end
local pod={mesh=object({SetMaterial=function(_,slot,m) slots[slot]=m or 'own' end,
        K2_GetComponentLocation=function() return {X=1000,Y=2000,Z=10} end,
        K2_GetComponentRotation=function() return {Pitch=0,Yaw=-90,Roll=0} end}),
    actor=object({AddComponentByClass=function(_,class,_,_,deferred)
            assert(class.path=='/Script/Engine.PointLightComponent' and deferred==true)
            if not light then return nil end
            return object({SetMobility=said('mobility'),SetIntensityUnits=said('units'),SetIntensity=said('cd'),
                SetLightColor=said('color'),SetCastShadows=said('shadows'),SetAttenuationRadius=said('reach'),
                K2_SetWorldLocationAndRotation=said('at')})
        end,FinishAddComponent=function() order[#order+1]='finish' end})}
local got={pod_0='clean 0',pod_2='clean 2'}
light={}
Game.pod_look(pod,got)
local L=Stand.POD.LIGHT
assert(slots[0]=='clean 0' and slots[2]=='clean 2' and slots[1]==nil,'the inside stays')
assert(order[1]=='mobility' and light.mobility==2 and light.units==1 and light.cd==L.cd and light.reach==L.reach
    and light.shadows==false and light.color.B>light.color.R)
assert(order[6]=='finish','deferred: finished after the setters')
-- Yaw -90 and FRONT 90: the open side faces +X.
assert(math.abs(light.at.X-(1000+L.out))<0.01 and math.abs(light.at.Y-2000)<0.01
    and light.at.Z==10+Stand.POD.LOW+L.up)
light=nil
local ok,why=pcall(Game.pod_look,pod,got)
assert(not ok and tostring(why):find('a light could not be added',1,true) and slots[0]=='own' and slots[2]=='own')
print('story.adam body game_test ok')
