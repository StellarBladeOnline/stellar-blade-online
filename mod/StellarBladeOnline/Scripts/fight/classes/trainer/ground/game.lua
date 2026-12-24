-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/trainer/ground/game.lua: the engine calls of Lieutenant Aria's training ground (ground.lua), on the game
-- thread. The root is core/actors.lua's plain actor with a static mesh, every other prop a component of it.
-- The lights as closet/equip/turntable.lua makes its own: deferred, Movable before the setters, then finished.
-- UFunction params read in Ghidra, build 26123051, there and in world/daynight/floodlight.lua.
local U=require('core.unreal')
local Actors=require('core.actors')
local UE=require('UEHelpers')
local Aria=require('fight.classes.trainer.aria')
local Body=require('fight.classes.trainer.body')
local Ground=require('fight.classes.trainer.ground.ground')
local valid,find=U.valid,U.find
local Game={load=Body.load}
local SOLID,SKINNED='/Script/Engine.StaticMeshComponent','/Script/Engine.SkeletalMeshComponent'
local SPOT,POINT='/Script/Engine.SpotLightComponent','/Script/Engine.PointLightComponent'
local KEEP_RELATIVE,ONLY_WHEN_RENDERED,MOVABLE,CANDELAS=0,3,2,1
local BLOCKS=3 -- ECollisionEnabled::QueryAndPhysics.
local DOWN={Pitch=-90,Yaw=0,Roll=0}
local function in_memory(path) return (U.object_at(path,assert(U.controller(),'no controller'))) end
local function identity()
    return find('/Script/Engine.Default__KismetMathLibrary'):MakeTransform({X=0,Y=0,Z=0},{Pitch=0,Yaw=0,Roll=0},
        {X=1,Y=1,Z=1})
end
local function hang(c,on,socket)
    c:K2_AttachToComponent(on,FName(socket or 'None'),KEEP_RELATIVE,KEEP_RELATIVE,KEEP_RELATIVE,false)
end
local function part(d,class,on,socket)
    local c=assert(valid(d.actor:AddComponentByClass(find(class),false,identity(),false)),'a part could not be added')
    d.new[#d.new+1]=c
    hang(c,on,socket)
    c:SetCollisionEnabled(0)
    return c
end
local function place(d,c,p)
    local at,yaw=Ground.world(d.at,d.floor,p)
    c:K2_SetWorldLocationAndRotation(at,{Pitch=p.pitch or 0,Yaw=yaw,Roll=p.roll or 0},false,{},true)
    local s=p.scale or 1
    c:SetWorldScale3D({X=s,Y=s,Z=s})
end
-- An own light of a prop, on its mesh c.
local function light(d,c,def)
    local l=assert(valid(d.actor:AddComponentByClass(find(def.cone and SPOT or POINT),false,identity(),true)),
        'a light could not be added')
    d.new[#d.new+1]=l
    l:SetMobility(MOVABLE)
    l:SetIntensityUnits(CANDELAS)
    l:SetIntensity(def.cd)
    l:SetLightColor(def.color,true)
    l:SetCastShadows(def.cone~=nil)
    d.actor:FinishAddComponent(l,false,identity())
    hang(l,c)
    l:K2_SetRelativeLocationAndRotation(def.at,DOWN,false,{},true)
    l:SetAttenuationRadius(def.reach)
    if def.cone then
        l:SetInnerConeAngle(def.cone/2)
        l:SetOuterConeAngle(def.cone)
    end
end
-- The hologram look on every slot of c, with the slot's own textures. Raises when a material is not SB's own (another
-- mod's): a foe that is no hologram does not stand here.
local function hologram(c,look)
    for i=0,c:GetNumMaterials()-1 do
        local name=U.text(c:GetMaterial(i):GetFName())
        local tex=assert(Ground.textures(name),'no look for the material '..name)
        for param,path in pairs(tex) do tex[param]=assert(in_memory(path),path:match('[^.]+$')..' is not in memory') end
        local mid=assert(valid(c:CreateDynamicMaterialInstance(i,look,FName('None'))),'no instance')
        for param,t in pairs(tex) do mid:SetTextureParameterValue(FName(param),t) end
    end
end
-- Body, weapon and clip: the foe, unseen until it is a hologram.
local function foe(d,p,got)
    local c=part(d,SKINNED,d.mesh)
    c:SetVisibility(false,true)
    c.VisibilityBasedAnimTickOption=ONLY_WHEN_RENDERED
    c:SetSkeletalMesh(got.body,true)
    place(d,c,p)
    c:PlayAnimation(got.clip,true)
    local w=part(d,SKINNED,c,Ground.HAND)
    w:SetVisibility(false,false)
    w:SetSkeletalMesh(got.weapon,true)
    hologram(c,got.look)
    hologram(w,got.look)
    c:SetVisibility(true,true)
    d.foe,d.shown=c,true
end
-- The hologram with its weapon, seen or not.
function Game.show(d,on)
    assert(valid(d.foe),'its body is gone'):SetVisibility(on,true)
end
-- One more prop on d. Raises with nothing of it left.
function Game.add(d,p,got)
    d.new={}
    local ok,why=pcall(function()
        if got.body then return foe(d,p,got) end
        local c=part(d,got.sword and SKINNED or SOLID,d.mesh)
        if got.sword then c:SetSkeletalMesh(got.sword,true) else c:SetStaticMesh(got.mesh) end
        if p.solid then c:SetCollisionEnabled(BLOCKS) end
        place(d,c,p)
        if p.light then light(d,c,p.light) end
    end)
    if not ok then
        for i=#d.new,1,-1 do pcall(function() d.new[i]:K2_DestroyComponent(d.actor) end) end
        error(why,0)
    end
end
-- The actor with its root p at Aria's place at: {actor=, path=, mesh=, at=, floor=}.
function Game.start(at,p)
    local eve=assert(valid(UE.GetPlayer()),'no EVE in the world')
    local z=valid(eve.Mesh) and U.value_of(eve.Mesh.RelativeLocation).Z -- As body.lua's down.
    local floor=at.Z+(z or -Aria.DOWN)
    local where,yaw=Ground.world(at,floor,p)
    local d=Actors.spawn(eve:GetWorld(),where,{Pitch=0,Yaw=yaw,Roll=0},{path=p.parts[1].path,static=true})
    d.at,d.floor,d.new=at,floor,{}
    local ok,why=pcall(function()
        place(d,d.mesh,p)
        if p.solid then -- core/actors.lua turns the actor's collision off. Each part has its own switch.
            d.actor:SetActorEnableCollision(true,false)
            d.mesh:SetCollisionEnabled(BLOCKS)
        end
        if p.light then light(d,d.mesh,p.light) end
    end)
    if not ok then
        Actors.remove(d)
        error(why,0)
    end
    return d
end
function Game.same(d) return Actors.same(d.actor,d.path)~=nil end
Game.remove,Game.sweep=Actors.remove,Actors.sweep
return Game
