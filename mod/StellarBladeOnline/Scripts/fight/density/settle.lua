-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight.density's copy of online/modes/nightop/waves.lua's W.settle, with its UP.
-- A spot moved onto the navmesh SB's AI walks, so that no enemy is made inside a wall. The start p0 is projected onto
-- the navmesh, then the navmesh is walked from there towards the spot. Where the walk stops (a wall, a ledge, a gap),
-- the point comes back PULL cm from the stop; under CLOSEST cm from the start, the spot is dropped. The point lands on
-- the floor there (looked for in a taller box when the usual one finds none: a slope), as high over it as p0 stands
-- over its own navmesh point, plus UP. nav: project(p, tall), the navmesh point nearest p or nil; ray(a,b), true and
-- where when the walk from a to b stops, else false. Returns the point, or nil and why. For a spot dropped as too
-- close it also returns the point it would have had if that lies NEAREST cm from the start or more.
local UP,PULL,CLOSEST,NEAREST=100,150,500,200
return function(p0,spot,nav)
    local s=nav.project(p0)
    if not s then return nil,'no navmesh under the start' end
    local to,short={X=spot.X,Y=spot.Y,Z=s.Z},false
    local blocked,hit=nav.ray(s,to)
    if blocked then
        local d=math.sqrt((hit.X-s.X)^2+(hit.Y-s.Y)^2)
        if d-PULL<NEAREST then return nil,'blocked' end
        local f=(d-PULL)/d
        to,short={X=s.X+(hit.X-s.X)*f,Y=s.Y+(hit.Y-s.Y)*f,Z=hit.Z},d-PULL<CLOSEST
    end
    local floor=nav.project(to) or nav.project(to,true)
    if not floor then return nil,short and 'blocked' or 'no floor' end
    local at={X=floor.X,Y=floor.Y,Z=floor.Z+p0.Z-s.Z+UP}
    if short then return nil,'blocked',at end
    return at
end
