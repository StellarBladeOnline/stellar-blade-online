-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The face-and-hair hook of plan C, its first part: a probe line at each NotifyBP_SetMesh of EVE's Blueprint. SB fires
-- that event from ASBCharacter::SetMeshInfo (0x1420c0ba0) once a slot is dressed: ProcessEvent (vtable +0x218) at
-- 0x1420c21df on the FName at 0x146f6cd50, which FUN_14082e880 makes from "NotifyBP_SetMesh" (0x145d960a0). Its one
-- parameter is the slot, a byte (R13B at 0x1420c21cc, the slot SetMeshInfo checks against the count at 0x1420c0d06).
-- EVE's Blueprint implements it with an empty graph (pak, READS-SUMMARY R12), so the post-hook is the only code that
-- runs there. The line: the slot, the body's mesh path (EVE's Mesh), the pawn's address and whether it is the local
-- player's pawn. Nothing is written. The hook is registered once the local EVE is an instance of the Blueprint (its
-- class is then loaded), once a Lua load, with no object lookup by path (a StaticFindObject of a path not in memory
-- costs 25 to 35 ms in game); characters/wiring.lua drops every call while the module is off.
-- Tachy mode (plan C, S12): a post-hook on the same class's NotifyShowEvent(EventTagName, CustomNameValue). At 'Start'
-- with tag Tachy or TachyFusion the Blueprint has set Mesh to its Tachy mesh (CH_P_EVE_10, CH_P_EVE_Fusion or
-- CH_P_EVE_Fusion_NoAcc) and each of Mesh's slots to that mesh's own material (bytecode statements 28591 and 1068 to
-- 1237, two decoders, READS P-4). The hook then sets the chosen Lily row's cut of that mesh, and each slot to the
-- cut's own material. At 'End' the Blueprint puts back the mesh and materials it saved at 'Start' (statements 27768,
-- 5610 to 5669): the suit's cut that SetMeshInfo dressed. No Lily row or no cut: nothing.
local U=require('core.unreal')
local Face={}
Face.CLASS='/Game/Art/Character/PC/CH_P_EVE_01/Blueprints/CH_P_EVE_01_Blueprint.CH_P_EVE_01_Blueprint_C'
Face.EVENT=Face.CLASS..':NotifyBP_SetMesh'
Face.SHOW=Face.CLASS..':NotifyShowEvent'
Face.TACHY={Tachy=true,TachyFusion=true}
-- o: log(line); her() the local player's EVE or nil; hook(path, cb) the wiring's RegisterHook behind the module's off
-- switch; body(slot, path, skeleton) (optional) each event of the local pawn with the body's mesh path and that mesh's
-- skeleton (characters/size.lua's claim in SB's dress); tachy_cut(mesh) (optional) the object path of the chosen Lily
-- row's cut of a Tachy mesh, nil for none; load(path) the object at a path, loaded.
function Face.new(o)
    local self={}
    local registered=false
    local function path_of(x)
        local ok,p=pcall(function() return U.text(x:GetFullName()):match('^%S+ (.+)$') end)
        return ok and p or '?'
    end
    -- One event: pawn the Blueprint instance, slot its byte.
    function self.event(pawn,slot)
        local found,me=pcall(o.her)
        local here=found and me~=nil and U.address(me)==U.address(pawn)
        local body=U.valid(pawn.Mesh)
        local mesh=body and U.valid(body.SkeletalMesh)
        o.log(string.format('SetMesh slot %s body %s pawn %s %s',tostring(slot),mesh and path_of(mesh) or '-',
            tostring(U.address(pawn)),here and 'local' or 'other'))
        if here and o.body then o.body(slot,mesh and path_of(mesh) or nil,mesh and U.valid(mesh.Skeleton) or nil) end
    end
    -- One NotifyShowEvent: at Tachy mode's Start on the local pawn, the cut of the Tachy mesh the Blueprint just set.
    function self.show(pawn,tag,value)
        if not (Face.TACHY[tag] and value=='Start' and o.tachy_cut) then return end
        local found,me=pcall(o.her)
        if not (found and me~=nil and U.address(me)==U.address(pawn)) then return end
        local body=U.valid(pawn.Mesh)
        local mesh=body and U.valid(body.SkeletalMesh)
        local path=mesh and path_of(mesh)
        local cut=path and o.tachy_cut(path)
        if not cut then return end
        local ok,e=pcall(function()
            local m=assert(o.load(cut),'not loaded')
            body:SetSkeletalMesh(m,true)
            U.each(m.Materials,function(i,slot) body:SetMaterial(i-1,U.valid(slot.MaterialInterface)) end)
        end)
        o.log(ok and 'tachy '..tag..': '..path..' as '..cut or 'tachy '..tag..': '..cut..' not put: '..tostring(e))
    end
    -- Each characters tick: the hook registered once the local EVE is of the Blueprint's class.
    function self.tick()
        if registered then return end
        local ok,class=pcall(function()
            local me=o.her()
            return me and path_of(me:GetClass())
        end)
        if not (ok and class==Face.CLASS) then return end
        registered=true
        local ok,e=pcall(o.hook,Face.EVENT,function(ctx,slot)
            local pawn=U.valid(ctx:get())
            if pawn then self.event(pawn,slot and slot:get()) end
        end)
        o.log(ok and 'face hook on '..Face.EVENT or 'face hook not registered: '..tostring(e))
        local function name(p) local ok,t=pcall(U.text,p) return ok and t or nil end
        ok,e=pcall(o.hook,Face.SHOW,function(ctx,tag,value)
            local pawn=U.valid(ctx:get())
            if pawn then self.show(pawn,name(tag),name(value)) end
        end)
        o.log(ok and 'face hook on '..Face.SHOW or 'face hook not registered: '..tostring(e))
    end
    return self
end
return Face
