-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story.adam's copy of online/tour/lily.lua's spot (near, hint, press), as fight/classes/trainer/aria.lua has it.
-- story/adam/spot.lua: Adam's spot in SBO Xion. EVE within TALK cm of his place: the SBO menu's hint names him, SB's
-- interact button, menu_key or View held opens his talk (main/input.lua's M.SPOTS, export adam_spot). Online save only.
-- shortcut: no body stands here yet. The asset paths of SB's Adam body, face, hair and idle are not strings in
-- SB-Win64-Shipping.exe (Ghidra, build 26123051, 17 Dec 2026: no path among the strings holding 'adam'; the exe holds
-- only his id CharID_N_Adam at 0x145bfd4e8, UTF-16). Add the body (a copy of online/tour/lily.lua's and body.lua's)
-- once those paths are read from SB's own data.
local Spot={TALK=250}
-- SBO Xion's map. Copy of world.maps.sboxion's D.MAP (world/maps/sboxion/data.lua).
Spot.MAP='/game/sbo_world/xion_p'
-- His place: 7 m to the right of Lieutenant Aria's (fight/classes/trainer/aria.lua's Aria.AT, X=-12219.7 Y=18501.4
-- Z=75.6 yaw=165.4), along her yaw + 90 (Schizo's view on Q8: Aria keeps her spot, Adam 6 to 8 m from her). Her floor
-- height: not read in game at his place yet.
Spot.AT={X=-12396.1,Y=17824.0,Z=75.6}
Spot.DOWN=90 -- cm from EVE's capsule centre to the floor (online/tour/lily.lua's Lily.DOWN), as AT is Aria's.
Spot.ABOVE=220 -- cm: a marker's anchor above the floor (online/partner/puppet.lua's ABOVE).

-- o: me() (core/where.lua's), shown() true on the Online save before sbo off, open() his talk.
function Spot.new(o)
    local self={}
    local at=Spot.AT
    local function near()
        local m=o.me()
        if not (m and m.map==Spot.MAP) then return false end
        local dx,dy,dz=m.at.X-at.X,m.at.Y-at.Y,m.at.Z-at.Z
        return dx*dx+dy*dy+dz*dz<=Spot.TALK*Spot.TALK
    end
    function self.hint()
        -- npc: his point, where the SBO menu draws the talk prompt.
        if o.shown() and near() then return {say=function(w) return w.adam.page.talk end,npc={X=at.X,Y=at.Y,Z=at.Z}} end
    end
    -- His place for a world marker (online.tour's): {at=the anchor over him, feet=his floor}, or nil while not shown.
    function self.at()
        if not o.shown() then return nil end
        local z=at.Z-Spot.DOWN
        return {at={X=at.X,Y=at.Y,Z=z+Spot.ABOVE},feet={X=at.X,Y=at.Y,Z=z}}
    end
    function self.press()
        if not (o.shown() and near()) then return false end
        o.open()
        return true
    end
    return self
end
return Spot
