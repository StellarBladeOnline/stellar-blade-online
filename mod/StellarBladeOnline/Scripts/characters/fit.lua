-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- characters' copy of closet/head/made.lua's put (its make, attach, follow and tag steps), on any leader component.
-- A follower of ours on a leader skeletal mesh component. It draws a mesh with the leader's pose, so a suit of EVE's
-- takes the bone lengths of the body the leader wears (characters/stage.lua: a roster row's body on SB's menu stage).
-- The leader is hidden while the follower shows. It keeps its pose refreshed with VisibilityBasedAnimTickOption 0.
-- The follower is found again by its tag after a Lua reload. A second tag on the same leader makes a follower of its
-- own (characters/stage.lua's neck band, SBOFitNeck). Material objects are handed over as they are: a dynamic instance
-- SB made stays the same object.
-- The game's parts (SB-Win64-Shipping.exe, build 26123051, read 2026-12-07), each called by its UFunction name:
--   AActor.AddComponentByClass (name 0x1464d0868), USceneComponent.K2_AttachToComponent (name 0x1464d1500) with
--     rule 2 for location, rotation and scale: EAttachmentRule::SnapToTarget (enum entry 0x146548100, value 2).
--   USkinnedMeshComponent.SetMasterPoseComponent (name 0x14665beb0, FUN_144129240): it keeps the leader as a weak
--     pointer at +0x570, adds itself to the leader's followers and rebuilds its bone map (FUN_144129f60). Forced, it
--     rebuilds even with the same leader.
--   bUseBoundsFromMasterPoseComponent (name 0x14665bb90): no culling pop.
--   VisibilityBasedAnimTickOption (name 0x14665bc20): EVisibilityBasedAnimTickOption::AlwaysTickPoseAndRefreshBones
--     is 0 (enum entry 0x14665ff00, name 0x14665c1c0). SB's stage dress FUN_1424c12e0 writes 0 there itself
--     (component+0x7cc, 0x1424c189f).
--   AActor.GetComponentsByTag (name 0x1464d1988), USceneComponent.GetAttachParent (name 0x146648a90),
--     UActorComponent.ComponentTags (name 0x1464d2b20), ComponentHasTag (name 0x1464d2e20), K2_DestroyComponent
--     (name 0x1464d1590), USceneComponent.SetHiddenInGame (name 0x146648990), UMeshComponent.SetMaterial (name
--     0x1466244c8) and its OverrideMaterials.
--   UPrimitiveComponent.SetCollisionEnabled (name 0x146624728, thunk 0x1448f0470) and GetCollisionEnabled (name
--     0x1466235b0, thunk 0x1448ede80): ECollisionEnabled::NoCollision is 0 (enum entry 0x146549510). SB's studio
--     blends physics (FUN_1424c6530, FUN_14453e5a0) on its body slot and on each attached SkeletalMeshComponent
--     (FUN_140ef08e0 against FUN_144923a70): a follower with collision would get bodies to blend.
--   USkinnedMeshComponent.GetNumLODs (name 0x14665bd48, thunk 0x14492ae50) and ShowAllMaterialSections (name
--     0x14665bb60, thunk 0x144927630, FUN_14412c910: clears LODInfo[LOD]'s hidden sections, component +0x798, 0x48 a
--     LOD). Whether SetSkeletalMesh keeps those flags was not read: wear shows every section of the new mesh.
--   UPrimitiveComponent.SetLightingChannels (name 0x1465bc1c8), its LightingChannels (name 0x14601f618),
--     SetCastShadow (name 0x146624780), SetRenderCustomDepth (name 0x146624690) and SetCustomDepthStencilValue (name
--     0x1466246e0). A new component has the engine's defaults. The suits drew black on the stage with only their
--     emissive parts lit (her test, 2026-12-08): the studio's lights reach the body's channels, not the default one.
--     look copies the leader's lighting channels, shadow and custom depth (the outline stencil) onto the follower.
--   SB's FLightingChannels has four fields: bChannel0 to bChannel3 (names 0x146541a98, 0x146541a88, 0x146541a78,
--     0x146541a68). bChannel3's property params (0x1465453b8) give a one-byte struct; its SetBit (0x1417c31c0) sets
--     bit 3 (or byte [rcx],0x8). SetLightingChannels takes channels 0 to 2 only: bChannel0's parameter params
--     (0x1465bc798) are CPF_Parm in a three-byte parameter struct.
local U=require('core.unreal')
local valid,each,find=U.valid,U.each,U.find
local Fit={}
Fit.CLASS='/Script/Engine.SkeletalMeshComponent'
Fit.TAG='SBOFit' -- The game's own components never carry it. The tag of a follower made with none given.
Fit.ALWAYS=0 -- AlwaysTickPoseAndRefreshBones.
local IDENTITY={Translation={X=0,Y=0,Z=0},Rotation={X=0,Y=0,Z=0,W=1},Scale3D={X=1,Y=1,Z=1}}

-- The follower of leader on actor carrying tag (Fit.TAG when nil; an earlier call or Lua load made it), or nil.
function Fit.find(actor,leader,tag)
    local at=U.address(leader)
    local found=nil
    pcall(function()
        each(actor:GetComponentsByTag(find(Fit.CLASS),FName(tag or Fit.TAG)),function(_,c)
            c=valid(c)
            local parent=c and valid(c:GetAttachParent())
            if not found and parent and U.address(parent)==at then found=c end
        end)
    end)
    return found
end
-- The follower of leader, a component of actor: the one with tag (Fit.TAG when nil) attached to leader (Fit.find),
-- else a new one. Returns it and, when a new one's tag did not hold, why (a Lua reload makes another then). Raises when
-- none is made or a call fails; a component made before the failing call is destroyed first.
function Fit.follower(actor,leader,tag)
    tag=tag or Fit.TAG
    local found=Fit.find(actor,leader,tag)
    if found then return found end
    local c=valid(actor:AddComponentByClass(find(Fit.CLASS),true,IDENTITY,false))
    if not c then error('no follower component made',0) end
    local ok,why=pcall(function()
        c:SetCollisionEnabled(0) -- Never blocks the camera or the floor. No physics bodies either.
        assert(c:GetCollisionEnabled()==0,'its collision did not turn off')
        c:K2_AttachToComponent(leader,FName('None'),2,2,2,true)
        c:SetMasterPoseComponent(leader,true)
        pcall(function() c.bUseBoundsFromMasterPoseComponent=true end)
        c:SetHiddenInGame(true,false)
    end)
    if not ok then
        pcall(function() c:K2_DestroyComponent(c) end)
        error(why,0)
    end
    -- A new component's ComponentTags is empty: UE4SS 3.0.1 lands a write at 1 there (closet/head/made.lua's note).
    local tagged,tag_why=pcall(function()
        c.ComponentTags[1]=FName(tag)
        assert(c:ComponentHasTag(FName(tag))==true,'the tag did not hold')
    end)
    return c,not tagged and U.why(tag_why) or nil
end

-- The override slots that hold a material now: {slot=<0-based>, m=<the object>}.
function Fit.overrides(c)
    local out={}
    each(c.OverrideMaterials,function(i,m)
        m=valid(m)
        if m then out[#out+1]={slot=i-1,m=m} end
    end)
    return out
end
-- Every override off: each slot shows its mesh's own material.
function Fit.clear(c)
    for _,x in ipairs(Fit.overrides(c)) do c:SetMaterial(x.slot,nil) end
end

-- The follower c lit as the leader: the leader's four lighting channels, shadow and custom depth. SB's menu stage body
-- is on channels 0, 1 and 3 (every property of both components read in her game, 2026-12-08): the stage's lights
-- reach channel 3, which SetLightingChannels does not set. A follower on 000 or 110 drew black, on 111 in the world's
-- colours. bChannel3 is written on the field, then SetLightingChannels sets 0 to 2 and makes the render state again
-- when one of them changed. When only bChannel3 changed, channel 0 is turned over and back so the render state is
-- made again too. Channels that do not read as booleans on the leader are left as they are, said in the words.
-- Returns words for the log, the follower's channels read back among them.
function Fit.look(c,leader)
    local function bit(x) return x and '1' or '0' end
    local function read(o)
        local out={}
        pcall(function()
            local l=o.LightingChannels
            for i=0,3 do out[i+1]=l['bChannel'..i] end
        end)
        for i=1,4 do if type(out[i])~='boolean' then return nil end end
        return out
    end
    local function word(ch) return ch and bit(ch[1])..bit(ch[2])..bit(ch[3])..bit(ch[4]) or 'unread' end
    local want,had=read(leader),read(c)
    local said
    if want then
        pcall(function() c.LightingChannels.bChannel3=want[4] end)
        if had and had[1]==want[1] and had[2]==want[2] and had[3]==want[3] and had[4]~=want[4] then
            c:SetLightingChannels(not want[1],want[2],want[3])
        end
        c:SetLightingChannels(want[1],want[2],want[3])
        local got=read(c)
        said='channels '..word(want).." (the body's)"..(word(got)~=word(want) and ', read back '..word(got) or '')
    else
        said="channels left "..word(had)..": the body's did not read"
    end
    local shadow=leader.CastShadow==true
    c:SetCastShadow(shadow)
    local depth,stencil=leader.bRenderCustomDepth==true,tonumber(leader.CustomDepthStencilValue) or 0
    c:SetRenderCustomDepth(depth)
    c:SetCustomDepthStencilValue(stencil)
    return string.format('%s, shadow %s, custom depth %s stencil %d',said,bit(shadow),bit(depth),stencil)
end
-- mesh on the follower c with every section shown and the material objects mats ({slot=, m=}) over its own,
-- following leader, lit as the leader (Fit.look), shown.
function Fit.wear(c,mesh,mats,leader)
    c:SetSkeletalMesh(mesh,true)
    local ok,n=pcall(function() return c:GetNumLODs() end)
    for lod=0,(ok and n and n>0 and n or 1)-1 do c:ShowAllMaterialSections(lod) end
    Fit.clear(c)
    for _,x in ipairs(mats or {}) do c:SetMaterial(x.slot,x.m) end
    c:SetMasterPoseComponent(leader,true)
    Fit.look(c,leader)
    c:SetHiddenInGame(false,false)
end
-- The follower hidden with no mesh and no override.
function Fit.empty(c)
    c:SetHiddenInGame(true,false)
    Fit.clear(c)
    c:SetSkeletalMesh(nil,true)
end

-- The leader hidden, its pose refreshed while hidden. Returns its option before.
function Fit.hide(leader)
    local was=leader.VisibilityBasedAnimTickOption
    if was~=Fit.ALWAYS then leader.VisibilityBasedAnimTickOption=Fit.ALWAYS end
    leader:SetHiddenInGame(true,false)
    return was
end
-- The leader shown with its option before (was; nil leaves the option as it is).
function Fit.show(leader,was)
    leader:SetHiddenInGame(false,false)
    if was~=nil and leader.VisibilityBasedAnimTickOption~=was then leader.VisibilityBasedAnimTickOption=was end
end
return Fit
