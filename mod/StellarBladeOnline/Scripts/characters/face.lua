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
local U=require('core.unreal')
local Face={}
Face.CLASS='/Game/Art/Character/PC/CH_P_EVE_01/Blueprints/CH_P_EVE_01_Blueprint.CH_P_EVE_01_Blueprint_C'
Face.EVENT=Face.CLASS..':NotifyBP_SetMesh'
-- o: log(line); her() the local player's EVE or nil; hook(path, cb) the wiring's RegisterHook behind the module's off
-- switch; body(slot, path, skeleton) (optional) each event of the local pawn with the body's mesh path and that mesh's
-- skeleton (characters/size.lua's claim in SB's dress).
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
    end
    return self
end
return Face
