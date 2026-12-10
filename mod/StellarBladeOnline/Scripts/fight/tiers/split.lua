-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Copies Survival Protocol's Splitter burst (SurvivalProtocol, here online/modes/sp/legacy/main.lua: taSplit). Schizo
-- decided the port (2026-12-10); it falls under the SBO License.
-- fight/tiers/split.lua: a fallen Splitter's two bodies. SP spawned them from its own spawn rows (RL_SPLIT_*, kind 0)
-- at its arenas' spawn point, moved them to the body and gave them tier 1. Here the player controller's create request
-- spawns SB's own character DED_M_ClriketA_01 (CharacterTable ID 15003001, SP's split character) at the body, cheat on
-- and key 0, as core/enemy.lua does: no spawn row, no spawn point, no zone storage, nothing saved. The key becomes the
-- body's EventSpawnId (0x1423bdd20 stores it at the job's +0x3c, 0x141b0a990 hands it to 0x141ad24d0,
-- CreateClientActor 0x141ba7f60 writes it at +0x61c), so world tiers never roll these bodies: they stay plain. On build
-- 26123051 the request (0x1423bdd20) queues a job on SB's local logic queue (0x141af4b70); the bodies show later. SP's
-- warning effect and sound are not ported.
local U=require('core.unreal')
local Split={ID=15003001,NAME='DED_M_ClriketA_01',APART_CM=100}
-- One body: the one call, for Split.ID only.
local function spawn(pc,id,at,yaw)
    assert(id==Split.ID,'not the split character')
    pc:ServerRequest_CreateActor(id,at,{Pitch=0,Yaw=yaw,Roll=0},false,true,0,0,0,FName('None'),false)
end
-- Two bodies at at ({X,Y,Z}), APART_CM apart across yaw, both facing yaw (degrees). The bodies asked (0 to 2) and,
-- under 2, why: a request that raises stops the burst.
function Split.burst(at,yaw)
    local pc=U.controller()
    if not pc then return 0,'no SB player controller' end
    local r=math.rad(yaw+90)
    local dx,dy=math.cos(r)*Split.APART_CM/2,math.sin(r)*Split.APART_CM/2
    local n=0
    for _,s in ipairs({1,-1}) do
        local ok,why=pcall(spawn,pc,Split.ID,{X=at.X+s*dx,Y=at.Y+s*dy,Z=at.Z},yaw)
        if not ok then return n,tostring(why) end
        n=n+1
    end
    return n
end
return Split
