-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online.arrival's copy of Engine.put of world/maps/sboxion/engine.lua (land's put).
-- online/arrival/landing.lua: EVE put at her landing on the gate side of SBO Xion, beside her pod. In Online the move
-- is declared to the SBO relay first (online.mmo's realm_travel), so its referee counts no teleport. The game can
-- refuse the spot. Then one more try follows at the next pass. Refused twice, EVE stays where she is in the city.
local Landing={}
-- EVE's centre stood at 627 there (SBO Xion, build 26123051, 22 December 2026), plus 10 of lift as the map's recovery
-- does it. yaw: to the gate bridge and the city.
Landing.AT={X=-18438,Y=17607,Z=637,yaw=-36}
-- o: player (core/player.lua), unreal (core/unreal.lua), travel(what, x, y, z), log(m).
function Landing.new(o)
    local self={}
    local U,at=o.unreal,Landing.AT
    local again=false -- Refused once: the second try is due.
    -- K2_TeleportTo's exec 0x1446b65a0 calls the actor's vtable +0x548 with (location, rotation, 0, 0): the engine's
    -- test of the spot stays on, so the call can refuse. StopMovementImmediately (exec 0x14488dd80): a fall's speed
    -- does not go on at the new place.
    local function put()
        local e=assert(o.player.her(),'no EVE in the world')
        o.travel('put',at.X,at.Y,at.Z)
        if e:K2_TeleportTo({X=at.X,Y=at.Y,Z=at.Z},{Pitch=0,Yaw=at.yaw,Roll=0})==false then
            error('the game refused the spot',0)
        end
        local move=U.valid(e.CharacterMovement)
        if move then move:StopMovementImmediately() end
        -- Her camera looks where she faces (exec 0x144729820, the controller's vtable +0x6d0).
        local pc=U.controller()
        if pc then pc:SetControlRotation({Pitch=0,Yaw=at.yaw,Roll=0}) end
    end
    -- True when she stands there. Else false and why; one more try follows by itself.
    function self.land()
        local ok,why=pcall(put)
        again=not ok
        if ok then return true end
        return false,tostring(why)
    end
    function self.stop() again=false end
    -- Every 250 ms: the second try.
    function self.tick()
        if not again then return end
        local ok,why=self.land()
        again=false
        o.log('landing: '..(ok and 'EVE is there, at the second try' or 'refused twice, EVE stays where she is: '..why))
    end
    return self
end
return Landing
