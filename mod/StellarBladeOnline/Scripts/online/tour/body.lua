-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/body.lua: the engine calls of Lily's body (online/tour/lily.lua), on the game thread. load is
-- online.tour's copy of online/mmo/bodies/load.lua: an asset of SBO's own pak is not in the cooked registry, so
-- LoadAsset may miss it and the registry helpers' GetAsset finds it. A mesh with no Skeleton is refused: SetSkeletalMesh
-- reads it unchecked. spawn puts the parts as online/mmo/bodies/build.lua does: the body alone plays, the face and the
-- neck follow its pose, the hair hangs at its socket on its own AnimBP.
local U=require('core.unreal')
local Actors=require('core.actors')
local UE=require('UEHelpers')
local Lily=require('online.tour.lily')
local valid,find=U.valid,U.find
local Body={}
local SKINNED='/Script/Engine.SkeletalMeshComponent'
local KEEP_RELATIVE,ONLY_WHEN_RENDERED=0,3
local function asset(path)
    local a=valid(StaticFindObject(path))
    if a then return a end
    local ok,loaded=pcall(LoadAsset,path)
    a=ok and valid(loaded) or valid(StaticFindObject(path))
    if a then return a end
    local got
    ok,got=pcall(function()
        return StaticFindObject('/Script/AssetRegistry.Default__AssetRegistryHelpers'):GetAsset({ObjectPath=FName(path)})
    end)
    return ok and valid(got) or nil
end
function Body.load(part)
    if part.class then
        local c=valid(StaticFindObject(part.path))
        if c then return c end
        asset(part.path:sub(1,-3))
        return valid(StaticFindObject(part.path)) or nil
    end
    local a=asset(part.path)
    if a and not part.asset and not valid(a.Skeleton) then return nil end
    return a
end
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
-- The parts as one actor: {actor=, path=, mesh=}. Raises with nothing left behind.
function Body.spawn(got,at,yaw)
    local eve=assert(valid(UE.GetPlayer()),'no EVE in the world')
    local d=Actors.spawn(eve:GetWorld(),{X=at.X,Y=at.Y,Z=at.Z-down(eve)},{Pitch=0,Yaw=yaw,Roll=0},
        {path=Lily.PARTS[1].path})
    local ok,why=pcall(function()
        d.mesh.VisibilityBasedAnimTickOption=ONLY_WHEN_RENDERED
        d.mesh:PlayAnimation(got.stand,true)
        follow(d.actor,d.mesh,got.face)
        follow(d.actor,d.mesh,got.neck)
        local hair=follow(d.actor,d.mesh,got.hair,Lily.HAIR.socket)
        hair:K2_SetRelativeRotation(Lily.HAIR.rotation,false,{},false)
        hair:K2_SetRelativeLocation(Lily.HAIR.location,false,{},false)
        hair:SetAnimClass(got.hair_anim)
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
