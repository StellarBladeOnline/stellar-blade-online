-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story.adam's copy of fight/classes/trainer/body.lua, cut to a body and a face (Adam's hair is on his face mesh).
-- story/adam/body/game.lua: the engine calls of Adam's body (stand.lua), on the game thread. spawn puts the parts as
-- SB's CH_NPC_Adam_01_Blueprint has them: the body plays, the face follows its pose (bUseBoundsFromMasterPoseComponent
-- in that blueprint).
local U=require('core.unreal')
local Actors=require('core.actors')
local UE=require('UEHelpers')
local Stand=require('story.adam.body.stand')
local Load=require('story.adam.body.load')
local Holo=require('story.adam.body.holo')
local Gestures=require('story.adam.body.gestures')
local Keep=require('core.keep')
local valid,find=U.valid,U.find
local Game={}
local SKINNED='/Script/Engine.SkeletalMeshComponent'
local KEEP_RELATIVE,ONLY_WHEN_RENDERED=0,3
-- His parts off the game thread (load.lua). Found by core/unreal.lua's object_at: no walk of the object array.
local function in_memory(path) return (U.object_at(path,assert(U.controller(),'no controller'))) end
local uuid=3200000 -- LatentInfo UUIDs of their own (closet: from 1, 1000000 and 2000000; Lily 3000000; Aria 3100000).
Game.load=Load.new({loaded=Load.loaded,clock=os.clock,find=in_memory,
    ask=function(path)
        uuid=uuid+1
        Load.ask(path,assert(valid(UE.GetPlayer()),'no EVE in the world'),uuid)
    end})
-- cm from EVE's capsule centre to her feet: her own Mesh's offset.
local function down(eve)
    local mesh=valid(eve.Mesh)
    local z=mesh and U.value_of(mesh.RelativeLocation).Z
    return z and -z or Stand.DOWN
end
local function follow(actor,body,mesh)
    local identity=find('/Script/Engine.Default__KismetMathLibrary'):MakeTransform({X=0,Y=0,Z=0},
        {Pitch=0,Yaw=0,Roll=0},{X=1,Y=1,Z=1})
    local c=assert(valid(actor:AddComponentByClass(find(SKINNED),false,identity,false)),'a part could not be added')
    c:K2_AttachToComponent(body,FName('None'),KEEP_RELATIVE,KEEP_RELATIVE,KEEP_RELATIVE,false)
    c:SetCollisionEnabled(0)
    c:SetSkeletalMesh(mesh,true)
    c:SetMasterPoseComponent(body,false)
    return c
end
-- His idle: a montage his gestures blend with (gestures.lua): the instance it plays on. Without his idle clip his
-- standing blend space alone, and nil.
local function animate(mesh,stand)
    local idle=Keep.get(Gestures.IDLE_PATH)
    if idle then
        mesh:PlayAnimation(idle,true)
        local anim=valid(mesh:GetAnimInstance())
        local montage=anim and valid(Gestures.play(anim,idle,FName(Gestures.SLOT),Gestures.LOOPS))
        if montage then
            mesh:PlayAnimation(montage,true) -- Looped for good, at full weight at once.
            return anim
        end
    end
    mesh:PlayAnimation(stand,true)
end
-- The parts as one actor: {actor=, path=, mesh=, face=, anim= (animate's)}. Raises with nothing left behind.
function Game.spawn(got,at,yaw)
    local eve=assert(valid(UE.GetPlayer()),'no EVE in the world')
    local d=Actors.spawn(eve:GetWorld(),{X=at.X,Y=at.Y,Z=at.Z-down(eve)},{Pitch=0,Yaw=yaw,Roll=0},
        {path=Stand.PARTS[1].path})
    local ok,why=pcall(function()
        d.mesh.VisibilityBasedAnimTickOption=ONLY_WHEN_RENDERED
        d.anim=animate(d.mesh,got.stand)
        d.face=follow(d.actor,d.mesh,got.face)
    end)
    if not ok then
        Actors.remove(d)
        error(why,0)
    end
    return d
end
-- His hologram look (holo.lua). Raises with his own materials back.
local LOOK={valid=valid,fname=function(n) return FName(n) end,name=function(m) return U.text(m:GetFName()) end,
    find=in_memory}
function Game.holo(d,got) Holo.dress({d.mesh,d.face},got,LOOK) end
-- The memory pod, its foot on the floor under at: {actor=, path=, mesh=}. No collision (core/actors.lua).
function Game.pod(_,at,yaw)
    local eve=assert(valid(UE.GetPlayer()),'no EVE in the world')
    return Actors.spawn(eve:GetWorld(),{X=at.X,Y=at.Y,Z=at.Z-down(eve)-Stand.POD.LOW},{Pitch=0,Yaw=yaw,Roll=0},
        {path=Stand.POD.path,static=true})
end
function Game.same(d) return Actors.same(d.actor,d.path)~=nil end
Game.remove,Game.sweep=Actors.remove,Actors.sweep
return Game
