-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/stops/stops.lua: the stops of Lily's tour of SBO Xion (LILY-06, Q16, Q17). A marker leads to the next
-- stop. EVE within RADIUS cm of it: Lily's radio line for the stop (ui/text's tour.stops), then the next stop. After
-- the last one her end line (tour.stops.finished) and done() reads true. The quest is done then (chain.lua).
-- shortcut: the stops reached are kept for this Lua load only. A reload or a new arrival starts the tour again from
-- the first stop; keep them in the tour's file once the SBO server keeps first-hour progress (Q86).
local Stops={RADIUS=200}
-- SBO Xion's map. Copy of world.maps.sboxion's D.MAP (world/maps/sboxion/data.lua).
Stops.MAP='/game/sbo_world/xion_p'
-- The stops in their order, at={X,Y,Z} in cm. The vending kiosk and the Survival Protocol cabinet: copy of
-- online.modes.sp's Spots.LIST places (online/modes/sp/xion/spots.lua, read in game on 3 December 2026 as
-- core/where.lua's me(): EVE's capsule centre).
-- shortcut: no raid kiosk stop: world.raids' Spots.KIOSK has no place yet (at=nil). Add it with its approved line once
-- the kiosk is placed.
-- shortcut: no closet booth stop: SBO Xion has no closet booth spot yet. Add it with its approved line once it has one.
-- shortcut: no Tetrapod door, Xion lift or underground district stop (Q17 names them): they wait for approved lines.
Stops.LIST={
    {id='vending',at={X=-385,Y=6648,Z=-962}},
    {id='cabinet',at={X=-84,Y=6875,Z=-962}},
}
Stops.DOWN=90 -- cm from EVE's capsule centre to the floor (online/tour/lily.lua's Lily.DOWN).
Stops.ABOVE=220 -- cm: the marker's anchor above the floor (online/partner/puppet.lua's ABOVE).

-- o: me() (core/where.lua's), here() whether the stops' places are in use (Survival Protocol installed), say(id) Lily's
-- radio line for a stop id or 'finished'.
function Stops.new(o)
    local self={}
    local reached={}
    -- The next stop not reached, or nil.
    function self.next()
        for _,s in ipairs(Stops.LIST) do if not reached[s.id] then return s end end
    end
    function self.here() return o.here()==true end
    function self.done() return self.here() and self.next()==nil end
    -- The tour starts again from the first stop.
    function self.reset() reached={} end
    -- The next stop's marker: {at=the anchor over it, feet=its floor}, or nil.
    function self.mark()
        local s=self.here() and self.next()
        if not s then return nil end
        local z=s.at.Z-Stops.DOWN
        return {at={X=s.at.X,Y=s.at.Y,Z=z+Stops.ABOVE},feet={X=s.at.X,Y=s.at.Y,Z=z}}
    end
    -- Every 250 ms while the tour is Lily's current quest.
    function self.tick()
        local s,m=self.here() and self.next(),o.me()
        if not (s and m and m.map==Stops.MAP) then return end
        local dx,dy,dz=m.at.X-s.at.X,m.at.Y-s.at.Y,m.at.Z-s.at.Z
        if dx*dx+dy*dy+dz*dz>Stops.RADIUS*Stops.RADIUS then return end
        reached[s.id]=true
        o.say(s.id)
        if not self.next() then o.say('finished') end
    end
    return self
end
return Stops
