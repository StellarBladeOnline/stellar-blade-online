-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/body.lua: the engine calls of Lily's body (online/tour/lily.lua), on the game thread. spawn puts
-- the parts as online/mmo/bodies/build.lua does: the body alone plays, the face follows its pose, the hair hangs at its
-- socket on its own AnimBP. Each of the three is lit as EVE's own Mesh (online/tour/light.lua).
local U=require('core.unreal')
local Actors=require('core.actors')
local UE=require('UEHelpers')
local Lily=require('online.tour.lily')
local Load=require('online.tour.load')
local Light=require('online.tour.light')
local Keep=require('core.keep')
local Gestures=require('online.tour.voice.gestures')
local valid,find=U.valid,U.find
local Body={}
local SKINNED='/Script/Engine.SkeletalMeshComponent'
local KEEP_RELATIVE,ONLY_WHEN_RENDERED=0,3
local ANIM_BLUEPRINT,SINGLE_NODE=0,1 -- EAnimationMode
-- Her parts off the game thread (online/tour/load.lua). Found by core/unreal.lua's object_at: no walk of the object
-- array, 25 to 35 ms for a path that is not in memory.
local uuid=3000000 -- LatentInfo UUIDs of their own (the closet counts from 1, 1000000 and 2000000).
Body.load=Load.new({loaded=Load.loaded,clock=os.clock,
    find=function(path) return (U.object_at(path,assert(U.controller(),'no controller'))) end,
    ask=function(path)
        uuid=uuid+1
        Load.ask(path,assert(valid(UE.GetPlayer()),'no EVE in the world'),uuid)
    end})
-- cm from EVE's capsule centre to her feet: her own Mesh's offset.
local function down(eve)
    local mesh=valid(eve.Mesh)
    local z=mesh and U.value_of(mesh.RelativeLocation).Z
    return z and -z or Lily.DOWN
end
local function follow(actor,body,mesh,socket)
    local identity=find('/Script/Engine.Default__KismetMathLibrary'):MakeTransform({X=0,Y=0,Z=0},
        {Pitch=0,Yaw=0,Roll=0},{X=1,Y=1,Z=1})
    local c=assert(valid(actor:AddComponentByClass(find(SKINNED),false,identity,false)),'a part could not be added')
    c:K2_AttachToComponent(body,FName(socket or 'None'),KEEP_RELATIVE,KEEP_RELATIVE,KEEP_RELATIVE,false)
    c:SetCollisionEnabled(0)
    c:SetSkeletalMesh(mesh,true)
    if not socket then c:SetMasterPoseComponent(body,false) end
    return c
end
-- Her idle: on SBO's realm AnimBP, whose slot takes her gestures (online/mmo/bodies/build.lua's animate): its instance.
-- Without it her standing blend space alone, and nil.
local function animate(mesh,stand)
    local class=Keep.get(Gestures.ANIM)
    if class then
        mesh:SetAnimationMode(ANIM_BLUEPRINT)
        mesh:SetAnimClass(class)
        local anim=valid(mesh:GetAnimInstance())
        if anim and anim:IsA(class) then return anim end
        mesh:SetAnimationMode(SINGLE_NODE)
    end
    mesh:PlayAnimation(stand,true)
end
-- The parts as one actor: {actor=, path=, mesh=, face=, anim= (animate's), lit= (words on her light for the log)}.
-- Raises with nothing left behind.
function Body.spawn(got,at,yaw)
    local eve=assert(valid(UE.GetPlayer()),'no EVE in the world')
    local d=Actors.spawn(eve:GetWorld(),{X=at.X,Y=at.Y,Z=at.Z-down(eve)},{Pitch=0,Yaw=yaw,Roll=0},
        {path=Lily.PARTS[1].path})
    local ok,why=pcall(function()
        d.mesh.VisibilityBasedAnimTickOption=ONLY_WHEN_RENDERED
        d.anim=animate(d.mesh,got.stand)
        d.face=follow(d.actor,d.mesh,got.face)
        local hair=follow(d.actor,d.mesh,got.hair,Lily.HAIR.socket)
        hair:K2_SetRelativeRotation(Lily.HAIR.rotation,false,{},false)
        hair:K2_SetRelativeLocation(Lily.HAIR.location,false,{},false)
        hair:SetAnimClass(got.hair_anim)
        -- Without it she still stands, lit as before.
        local lit,said=pcall(function()
            local her=assert(valid(eve.Mesh),'EVE has no Mesh')
            Light.look(d.face,her)
            Light.look(hair,her)
            return Light.look(d.mesh,her)
        end)
        d.lit=(lit and 'lit as EVE: ' or 'not lit as EVE: ')..tostring(said)
    end)
    if not ok then
        Actors.remove(d)
        error(why,0)
    end
    return d
end
function Body.same(d) return Actors.same(d.actor,d.path)~=nil end
Body.remove,Body.sweep=Actors.remove,Actors.sweep
-- EVE's place and the yaw that faces her back, for sbo tour here; nil without her.
function Body.here()
    local eve=valid(UE.GetPlayer())
    if not eve then return nil end
    local v,r=U.value_of(eve:K2_GetActorLocation()),U.value_of(eve:K2_GetActorRotation())
    return {X=v.X,Y=v.Y,Z=v.Z,yaw=r.Yaw}
end
return Body
