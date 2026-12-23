-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/path.lua: where the camera of the arrival's movie is at a time, no engine call. A path is a list
-- of points {t=s, at={X,Y,Z}, pitch=, yaw=, fov=, light=} in the order of their times. Between two points everything
-- moves with a soft start and end. The turn goes the short way round. Two points at one time are a cut. light: the
-- exposure's bias in stops.
local Path={}
local function soft(p) return p*p*(3-2*p) end
-- The place, the turn, the field of view, whether the path is over (the last point then) and the light.
function Path.at(points,t)
    local i=#points
    while i>1 and t<points[i].t do i=i-1 end
    local a,b=points[i],points[i+1]
    local p=b and soft(math.max(0,t-a.t)/(b.t-a.t)) or 0
    b=b or a
    local function mix(x,y) return x+(y-x)*p end
    return {X=mix(a.at.X,b.at.X),Y=mix(a.at.Y,b.at.Y),Z=mix(a.at.Z,b.at.Z)},
        {Pitch=mix(a.pitch,b.pitch),Yaw=a.yaw+((b.yaw-a.yaw+180)%360-180)*p,Roll=0},
        mix(a.fov,b.fov),i==#points,mix(a.light,b.light)
end
return Path
