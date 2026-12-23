-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/shots.lua: the shots of the arrival's movie, each a path of movie/path.lua. cm and degrees on
-- SBO Xion's map. The field of view is horizontal. The numbers are the storyboard's. Shot 2 is left out: in the game it
-- showed a fence. All shots were looked at in the game on 22 December 2026.
local Shots={LEFT_OUT={[2]='it showed a fence'}}
-- light: the exposure's bias in stops. The sky's beam sweeps through the shots with a lower one.
local LIGHT=1.5
local function point(t,x,y,z,pitch,yaw,fov,light)
    return {t=t,at={X=x,Y=y,Z=z},pitch=pitch,yaw=yaw,fov=fov,light=light or LIGHT}
end
Shots.LIST={
    -- Along the long bridge into the city.
    [1]={point(0,-13600,13500,1300,-10,-48,70),point(9,-10300,9500,750,-4,-48,70)},
    -- Kaya in her shop.
    [3]={point(0,-8060,-1640,40,-3,-104,55),point(6.5,-8085,-1740,40,-3,-104,55)},
    -- Kasim in front of his salon. He is tall: a lower camera cuts off his head.
    [4]={point(0,-4125,2540,265,0,132,55),point(6.5,-4155,2573,265,0,132,55)},
    -- Over the north bridge into the hangar square.
    [5]={point(0,-13080,14700,520,-7,93,65),point(9,-13250,17900,300,-8,55,65)},
    -- Aria, Adam with the memory pod, Captain Nova with the raid terminal.
    [6]={point(0,-12640,18600,110,-2,-13,45,0.4),point(3,-12580,18586,110,1,-13,45,0.4)},
    [7]={point(0,-12700,18950,140,0,123,60,0.9),point(3,-12725,18990,140,0,123,60,0.9)},
    [8]={point(0,-12960,18760,120,-1,23,55,0.8),point(3,-12900,18785,120,-1,23,55,0.8)},
    -- From the gate bridge to Lily's square, the city behind it.
    [9]={point(0,-14900,14600,430,-6,-44,60),point(5,-13780,13500,260,-3,-44,55)},
    -- Up to the crack in the rock with its beam of light. The splash shows over the rock, the crack at its right.
    [10]={point(0,-13780,13500,260,-3,-44,55),point(6,-13780,13500,240,45,-40,80,0.5)},
    -- Down the rock beside the pods' line (pods/fall.lua), Xion below. The camera is slower than the pods: one after
    -- the other they shoot past it.
    [11]={point(0,14244,14349,28989,-41,171,80),point(3.4,-2621,15825,14783,-37,173,70)},
    -- The landing: three pods, then the own one. It starts past the yellow container on the road.
    [12]={point(0,-17720,17094,618,8,141,66),point(2.6,-17900,17250,600,2,144,60)},
    -- The landing from the front, held. Then a cut behind EVE's right side: the gate bridge and the city before her.
    [13]={point(0,-17900,17250,600,2,144,60),point(1.5,-17900,17250,600,2,144,60),
        point(1.5,-18536,17914,740,-6,-44,75,1),point(3,-18536,17914,740,-6,-44,75,1)},
}
-- The whole movie as one path: the shots in this order, each as long as its own path, 60 s in all. STARTS: each shot's
-- first second. CUTS: the seconds at which one shot ends and the next starts at another place.
Shots.ORDER={1,3,4,5,6,7,8,9,10,11,12,13}
Shots.MOVIE,Shots.STARTS,Shots.CUTS={},{},{}
local at,was=0,nil
for _,n in ipairs(Shots.ORDER) do
    local s=Shots.LIST[n]
    local a=s[1].at
    if not (was and was.X==a.X and was.Y==a.Y and was.Z==a.Z) then Shots.CUTS[#Shots.CUTS+1]=at end
    Shots.STARTS[n]=at
    for _,p in ipairs(s) do
        Shots.MOVIE[#Shots.MOVIE+1]=point(at+p.t,p.at.X,p.at.Y,p.at.Z,p.pitch,p.yaw,p.fov,p.light)
    end
    at,was=at+s[#s].t,s[#s].at
end
return Shots
