-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world.residents' copy of story/adam/body/game.lua (the spawn and the idle montage) and of
-- fight/classes/trainer/ground/game.lua (the light).
-- world/residents/game.lua: the engine calls of the cast (stand.lua), on the game thread. The light as
-- closet/equip/turntable.lua makes its own: deferred, Movable before the setters, then finished. UFunction params read
-- in Ghidra, build 26123051, there and in world/daynight/floodlight.lua.
local U=require('core.unreal')
local Actors=require('core.actors')
local UE=require('UEHelpers')
local Load=require('world.residents.load')
local Gestures=require('world.residents.gestures')
local valid,find=U.valid,U.find
local Game={}
local KEEP_RELATIVE,ONLY_WHEN_RENDERED,MOVABLE,CANDELAS=0,3,2,1
local SOLID=3 -- ECollisionEnabled::QueryAndPhysics.
-- Off the game thread (load.lua). Found by core/unreal.lua's object_at: no walk of the object array.
local uuid=3300000 -- LatentInfo UUIDs of their own (closet: from 1, 1000000 and 2000000; Lily 3000000; Aria 3100000;
-- Adam 3200000).
local load=Load.new({loaded=Load.loaded,clock=os.clock,
    find=function(path) return (U.object_at(path,assert(U.controller(),'no controller'))) end,
    ask=function(path)
        uuid=uuid+1
        Load.ask(path,assert(valid(UE.GetPlayer()),'no EVE in the world'),uuid)
    end})
-- asset: no skeletal mesh, so no Skeleton is asked for.
function Game.load(path,asset) return load({path=path,asset=asset}) end
local slot=nil
function Game.slot()
    slot=slot or FName(Gestures.SLOT)
    return slot
end
-- The idle as a montage that gestures blend with: the instance it plays on. Without one the plain clip alone, and nil.
local function animate(mesh,idle)
    mesh:PlayAnimation(idle,true)
    local anim=valid(mesh:GetAnimInstance())
    local montage=anim and valid(Gestures.play(anim,idle,Game.slot(),Gestures.LOOPS))
    if not montage then return nil end
    mesh:PlayAnimation(montage,true) -- Looped for good, at full weight at once.
    return anim
end
-- A second mesh on the body that follows its pose (story/adam/body/game.lua's follow).
local function follow(actor,body,mesh)
    local identity=find('/Script/Engine.Default__KismetMathLibrary'):MakeTransform({X=0,Y=0,Z=0},
        {Pitch=0,Yaw=0,Roll=0},{X=1,Y=1,Z=1})
    local c=assert(valid(actor:AddComponentByClass(find('/Script/Engine.SkeletalMeshComponent'),false,identity,false)),
        'a face could not be added')
    c:K2_AttachToComponent(body,FName('None'),KEEP_RELATIVE,KEEP_RELATIVE,KEEP_RELATIVE,false)
    c:SetCollisionEnabled(0)
    c:SetSkeletalMesh(mesh,true)
    c:SetMasterPoseComponent(body,false)
    return c
end
local function light(d,def)
    local identity=find('/Script/Engine.Default__KismetMathLibrary'):MakeTransform({X=0,Y=0,Z=0},
        {Pitch=0,Yaw=0,Roll=0},{X=1,Y=1,Z=1})
    local l=assert(valid(d.actor:AddComponentByClass(find('/Script/Engine.PointLightComponent'),false,identity,true)),
        'a light could not be added')
    l:SetMobility(MOVABLE)
    l:SetIntensityUnits(CANDELAS)
    l:SetIntensity(def.cd)
    l:SetLightColor(def.color,true)
    l:SetCastShadows(false)
    d.actor:FinishAddComponent(l,false,identity)
    l:K2_SetWorldLocationAndRotation(def.at,{Pitch=0,Yaw=0,Roll=0},false,{},true)
    l:SetAttenuationRadius(def.reach)
end
-- One of cast.lua's as an actor: {actor=, path=, mesh=, face=, idle=, anim= (animate's)}. Raises with nothing left behind.
function Game.spawn(r,got)
    local eve=assert(valid(UE.GetPlayer()),'no EVE in the world')
    local d=Actors.spawn(eve:GetWorld(),r.at,{Pitch=0,Yaw=r.yaw,Roll=0},{path=r.mesh,static=r.static})
    local ok,why=pcall(function()
        if r.idle then
            d.mesh.VisibilityBasedAnimTickOption=ONLY_WHEN_RENDERED
            d.idle=got.idle
            d.anim=animate(d.mesh,got.idle)
        end
        if r.face then d.face=follow(d.actor,d.mesh,got.face) end
        if r.light then light(d,r.light) end
        if r.solid then -- core/actors.lua turns the actor's collision off. Each part has its own switch.
            d.actor:SetActorEnableCollision(true,false)
            d.mesh:SetCollisionEnabled(SOLID)
        end
    end)
    if not ok then
        Actors.remove(d)
        error(why,0)
    end
    return d
end
-- One more part p of post.lua's on d, with got's objects. Raises with nothing of it left. SetRenderCustomDepth (params
-- 0x146e65270) makes the hologram's material hide its inner surfaces.
function Game.add(d,p,got)
    if not p.mesh then return light(d,p.light) end
    local identity=find('/Script/Engine.Default__KismetMathLibrary'):MakeTransform({X=0,Y=0,Z=0},
        {Pitch=0,Yaw=0,Roll=0},{X=1,Y=1,Z=1})
    local class=p.skinned and '/Script/Engine.SkeletalMeshComponent' or '/Script/Engine.StaticMeshComponent'
    local c=assert(valid(d.actor:AddComponentByClass(find(class),false,identity,false)),'a part could not be added')
    local ok,why=pcall(function()
        c:SetMobility(MOVABLE)
        c:SetCollisionEnabled(p.solid and SOLID or 0)
        if p.skinned then
            c.VisibilityBasedAnimTickOption=ONLY_WHEN_RENDERED
            c:SetSkeletalMesh(got.mesh,true)
            for i=0,c:GetNumMaterials()-1 do c:SetMaterial(i,got.look) end
            c:SetRenderCustomDepth(true)
            c:PlayAnimation(got.clip,true)
        else c:SetStaticMesh(got.mesh) end
        c:K2_SetWorldLocationAndRotation(p.at,{Pitch=0,Yaw=p.yaw,Roll=0},false,{},true)
        c:SetWorldScale3D(p.scale)
    end)
    if not ok then
        pcall(function() c:K2_DestroyComponent(d.actor) end)
        error(why,0)
    end
end
function Game.same(d) return Actors.same(d.actor,d.path)~=nil end
Game.remove,Game.sweep=Actors.remove,Actors.sweep
return Game
