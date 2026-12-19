-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- characters/face.lua's probe: the hook waits for the local EVE of the Blueprint's class, is registered once on NotifyBP_SetMesh, and
-- logs each event's slot, the body's mesh path, the pawn's address and local or other. It writes nothing.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Face=require('characters.face')
local function object(addr,full,fields)
    local o=fields or {}
    o.type=function() return 'UObject' end
    o.IsValid=function() return true end
    o.GetAddress=function() return addr end
    o.GetFullName=function() return full end
    return setmetatable(o,{__newindex=function() error('the probe writes nothing') end})
end
local mesh=object(7,'SkeletalMesh /Game/Art/Character/SBO/Lily/SBO_Lily_Body.SBO_Lily_Body')
local class=object(9,'BlueprintGeneratedClass '..Face.CLASS)
local function pawn(addr)
    return object(addr,'CH_P_EVE_01_Blueprint_C /Game/x.y',{Mesh=object(addr+1,'C /x',{SkeletalMesh=mesh}),
        GetClass=function() return class end})
end
local me,other=pawn(100),pawn(200)
local logs,hooks,loaded={},{},false
local f=Face.new({log=function(m) logs[#logs+1]=m end,her=function() return loaded and me or nil end,
    hook=function(path,cb) hooks[#hooks+1]={path,cb} end})
f.tick()
assert(#hooks==0,'No hook before EVE is in the world')
loaded=true
f.tick(); f.tick()
assert(#hooks==1 and hooks[1][1]==Face.EVENT and Face.EVENT:find(':NotifyBP_SetMesh$'),'One hook on the event')
local function param(v) return {type=function() return 'RemoteUnrealParam' end,get=function() return v end} end
hooks[1][2](param(me),param(0))
assert(logs[#logs]=='SetMesh slot 0 body /Game/Art/Character/SBO/Lily/SBO_Lily_Body.SBO_Lily_Body pawn 100 local',
    logs[#logs])
hooks[1][2](param(other),param(2))
assert(logs[#logs]:find('^SetMesh slot 2 .* pawn 200 other$'),logs[#logs])
print('characters_face_test ok')
