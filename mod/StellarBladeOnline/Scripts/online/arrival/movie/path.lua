-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/path.lua: the picture of the arrival's movie at a second, no engine call. The path is a list of
-- cuts in the order of their times (movie/shots.lua). A cut lasts until the next one, the last one until the list's
-- ends: {t=, from=, to=, look=, shake=, punch=, kick=, rack=}. from and to are points {x, y, z, pitch, yaw, field of
-- view, light, roll, focus=}: cm, degrees, stops of exposure, cm to what is sharp. The camera goes from one to the other
-- at one speed, with ease= from a stand to a stand. With own= the light stays the game's. The list's beats= are the seconds of the music's hits.
local Path={}
-- A blow that dies away e s after it, from 1. It ends at 0, so nothing is written for it any more. A higher end shows as
-- a small jump of the view.
local function fade(e,rate)
    local v=math.exp(-e*rate)
    return v<0.001 and 0 or v
end
-- Two waves for a hand that holds the camera and two for a hard shake, k apart from each other.
local function wave(t,k,a,b,far) return math.sin(t*2*math.pi*a+k)*0.6+math.sin(t*2*math.pi*b+k*far)*0.4 end
local function slow(t,k) return wave(t,k,0.43,1.1,1.9) end
local function hard(t,k) return wave(t,k,7.3,11.9,2.7) end
-- The music's beat as the picture shows it, from the last hit on.
local function beat(beats,t)
    local i=beats and #beats or 0
    while i>0 and beats[i]>t do i=i-1 end
    if i==0 then return 0 end
    local v=fade(t-beats[i],9)
    return v<0.03 and 0 or v -- As filmed.
end
-- The place, the turn, the field of view and the FPostProcessSettings fields by name at second t. held: at a cut's
-- time the end of the cut before it.
function Path.at(cuts,t,held)
    local i=#cuts
    while i>1 and (t<cuts[i].t or held and t==cuts[i].t) do i=i-1 end
    local c=cuts[i]
    local a,b,look=c.from,c.to,c.look
    local e=math.max(0,t-c.t)
    local p=math.min(1,e/((cuts[i+1] and cuts[i+1].t or cuts.ends)-c.t))
    if c.ease then p=p*p*(3-2*p) end
    local function mix(k) return a[k]+(b[k]-a[k])*p end
    local shake=c.shake or 0
    local hand,rough=math.min(1,shake*3),shake>=0.5 and shake or 0
    local blow=0 -- The pods' hits shake the camera, each less than a second.
    for _,hit in ipairs(look and cuts.hits or {}) do if t>=hit[1] then blow=blow+hit[2]*fade(t-hit[1],5) end end
    rough=rough+blow
    local pulse=look and beat(cuts.beats,t) or 0
    local post={AutoExposureBias=not c.own and mix(7)+(c.kick or 0)*fade(e,12) or nil}
    if look then
        for field,v in pairs(look) do post[field]=v end
        post.SceneFringeIntensity=look.SceneFringeIntensity+pulse*(t<26 and 4 or 5)
        if a.focus then
            post.DepthOfFieldFocalDistance=mix('focus')
            post.DepthOfFieldFstop=a.focus<70 and 5 or 2.4
            post.DepthOfFieldSensorWidth=36
        elseif c.rack and e<0.6 then -- The focus pulled from near to far.
            local k=e/0.6
            post.DepthOfFieldFocalDistance,post.DepthOfFieldFstop=60+900*k^3,1.2+18*k^2
        else post.DepthOfFieldFocalDistance,post.DepthOfFieldFstop=0,22 end -- All sharp.
    end
    return {X=mix(1),Y=mix(2),Z=mix(3)},
        {Pitch=mix(4)+slow(t,1)*0.5*hand+hard(t,1)*rough,Yaw=mix(5)+slow(t,4)*0.6*hand+hard(t,5)*rough,
            Roll=mix(8)+hard(t,9)*rough*0.8},
        math.min(150,mix(6)*(1+(c.punch or 0)*fade(e,9))*(1-pulse*0.02)*(1+0.012*blow)),post
end
return Path
