-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online.arrival's copy of Engine.put of world/maps/sboxion/engine.lua (land's put).
-- online/arrival/landing.lua: EVE put at her landing on the gate side of SBO Xion, beside her pod. In Online the move
-- is declared to the SBO relay first (online.mmo's realm_travel), so its referee counts no teleport. The game can
-- refuse the spot. Then one more try follows at the next pass. Refused twice, EVE stays where she is in the city.
local Landing={}
-- EVE's centre stands at 643 there (SBO Xion, build 26123051, 22 December 2026). The game refuses 637 and takes 650.
-- yaw: to the gate bridge and the city. view: her camera's. At yaw her own pod stands between her and the camera.
Landing.AT={X=-18438,Y=17607,Z=660,yaw=-36,view={Pitch=-6,Yaw=-66,Roll=0}}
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
        -- The controller's rotation (exec 0x144729820, its vtable +0x6d0) and that of her camera's arm, the CameraBoom
        -- of SB's character (made in 0x14235e2b0; K2_SetWorldRotation's exec 0x14490e0e0). After the controller's alone
        -- the arm kept the direction from before the move.
        local pc,boom=U.controller(),U.valid(e.CameraBoom)
        if pc then pc:SetControlRotation(at.view) end
        if boom then boom:K2_SetWorldRotation(at.view,false,{},true) end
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
