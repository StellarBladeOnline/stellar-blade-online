-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight.classes' copy of online/tour/body.lua.
-- fight/classes/trainer/body.lua: the engine calls of Lieutenant Aria's body (aria.lua), on the game thread. spawn puts
-- the parts as online/mmo/bodies/build.lua does: the body alone plays, the face follows its pose, the hair hangs at its
-- socket on its own AnimBP.
local U=require('core.unreal')
local Actors=require('core.actors')
local UE=require('UEHelpers')
local Aria=require('fight.classes.trainer.aria')
local Load=require('fight.classes.trainer.load')
local Keep=require('core.keep')
local Gestures=require('fight.classes.trainer.gestures')
local valid,find=U.valid,U.find
local Body={}
local SKINNED='/Script/Engine.SkeletalMeshComponent'
local KEEP_RELATIVE,ONLY_WHEN_RENDERED=0,3
local ANIM_BLUEPRINT,SINGLE_NODE=0,1 -- EAnimationMode
-- Her parts off the game thread (load.lua). Found by core/unreal.lua's object_at: no walk of the object
-- array, 25 to 35 ms for a path that is not in memory.
local uuid=3100000 -- LatentInfo UUIDs of their own (closet: from 1, 1000000 and 2000000; Lily: from 3000000).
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
    return z and -z or Aria.DOWN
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
-- fight.classes's copy of online/mmo/bodies/build.lua's look (a copy of characters/fit.lua's Fit.look).
-- The mesh c lit as leader (EVE's own Mesh): her four lighting channels and her custom depth with its stencil. A new
-- component has the engine's defaults: channel 0 alone, no custom depth. SB lights its characters on more channels. On
-- the defaults the hair drew flat and in blocks, the skin grey (seen in game on 23 December 2026: EVE has channels 0
-- and 1 and stencil 10). bChannel3 is written on the field, then SetLightingChannels sets channels 0 to 2. When only
-- bChannel3 changed, channel 0 is turned over and back, so that the call runs with a change and passes the channels
-- on. Channels that do not read as booleans on the leader are left as they are. Returns words for the log.
-- UPrimitiveComponent (SB-Win64-Shipping.exe, build 26123051, Ghidra): SetLightingChannels (parameters 0x146e64be0),
-- SetRenderCustomDepth (0x146e65270), SetCustomDepthStencilValue (0x146e646e0), LightingChannels (property
-- 0x146627430), bRenderCustomDepth (0x1466273c8), CustomDepthStencilValue (0x146626ea8), bChannel3 (0x1465453b8).
local function look(c,leader)
    local function read(o)
        local out={}
        pcall(function()
            local l=o.LightingChannels
            for i=0,3 do out[i+1]=l['bChannel'..i] end
        end)
        for i=1,4 do if type(out[i])~='boolean' then return nil end end
        return out
    end
    local function word(ch)
        local out=''
        for i=1,4 do out=out..(ch[i] and '1' or '0') end
        return out
    end
    local want,had=read(leader),read(c)
    if want then
        c.LightingChannels.bChannel3=want[4]
        if had and had[1]==want[1] and had[2]==want[2] and had[3]==want[3] and had[4]~=want[4] then
            c:SetLightingChannels(not want[1],want[2],want[3])
        end
        c:SetLightingChannels(want[1],want[2],want[3])
    end
    local depth,stencil=leader.bRenderCustomDepth==true,tonumber(leader.CustomDepthStencilValue) or 0
    c:SetRenderCustomDepth(depth)
    c:SetCustomDepthStencilValue(stencil)
    return string.format('channels %s, custom depth %s stencil %d',want and word(want) or 'left',depth and 1 or 0,
        stencil)
end
-- The parts as one actor, lit: her light in words, for the log.
-- {actor=, path=, mesh=, face=, anim= (animate's)}. Raises with nothing left behind.
function Body.spawn(got,at,yaw)
    local eve=assert(valid(UE.GetPlayer()),'no EVE in the world')
    local d=Actors.spawn(eve:GetWorld(),{X=at.X,Y=at.Y,Z=at.Z-down(eve)},{Pitch=0,Yaw=yaw,Roll=0},
        {path=Aria.PARTS[1].path})
    local hair
    local ok,why=pcall(function()
        d.mesh.VisibilityBasedAnimTickOption=ONLY_WHEN_RENDERED
        d.anim=animate(d.mesh,got.stand)
        d.face=follow(d.actor,d.mesh,got.face)
        hair=follow(d.actor,d.mesh,got.hair,Aria.HAIR.socket)
        hair:K2_SetRelativeRotation(Aria.HAIR.rotation,false,{},false)
        hair:K2_SetRelativeLocation(Aria.HAIR.location,false,{},false)
        hair:SetAnimClass(got.hair_anim)
    end)
    if not ok then
        Actors.remove(d)
        error(why,0)
    end
    -- A call the engine refuses leaves her standing as she is.
    local lit,words=pcall(function()
        local leader=assert(valid(eve.Mesh),'EVE has no Mesh')
        look(d.mesh,leader)
        look(d.face,leader)
        return look(hair,leader)
    end)
    d.lit=lit and 'lit as EVE: '..words or 'not lit as EVE: '..tostring(words)
    return d
end
function Body.same(d) return Actors.same(d.actor,d.path)~=nil end
Body.remove,Body.sweep=Actors.remove,Actors.sweep
-- EVE's place and the yaw that faces her back, for sbo class trainer here; nil without her.
function Body.here()
    local eve=valid(UE.GetPlayer())
    if not eve then return nil end
    local v,r=U.value_of(eve:K2_GetActorLocation()),U.value_of(eve:K2_GetActorRotation())
    return {X=v.X,Y=v.Y,Z=v.Z,yaw=r.Yaw}
end
return Body
