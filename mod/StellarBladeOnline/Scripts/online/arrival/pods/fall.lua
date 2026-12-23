-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/pods/fall.lua: the fall of the four arrival pods onto the gate road of SBO Xion, no engine call. All
-- its numbers are here: cm, degrees and seconds after the first pod starts.
-- The sky over Xion is only a narrow crack in the rock. Each pod comes along the same line, down from the crack to its
-- own place: seen from a place, the crack's lower, wide part lies at YAW and PITCH. The line is in free air over its
-- whole length (seen in the game on 22 December 2026). The camera of shot 11 goes down beside it (movie/shots.lua):
-- change both together.
local Fall={YAW=-5,PITCH=40,
    FAR=46000, -- The length of the line.
    TIME=4.2, -- One pod's fall, at one speed.
    UPRIGHT=0.4, -- The last part of it: the pod turns from its line to upright.
    OPEN=0.3, -- After the own pod's landing: it is open. In the movie the picture is black then.
    REST=8} -- After the last landing: the time its effects have to end.
-- at: the pod's origin once it stands. A pod is 5.3 m high. Its foot is 24 cm above its origin (the bounds of SB's
-- meshes, build 26123051). The ground was reckoned from SB's navigation mesh, less the 17 cm it lies too high where EVE
-- stood at the landing (22 December 2026). Each foot is 10 cm in the ground. Look at them in the game.
-- yaw: its open side is the mesh's +Y. The own pod (opens) faces the gate bridge.
-- start: in the movie the first is shot 11's first moment. The pods land in shot 12, the own one last, at 5 s.
Fall.PODS={
    {at={X=-18600,Y=17725,Z=504},yaw=-126,start=0.8,opens=true},
    {at={X=-19040,Y=17680,Z=548},yaw=20,start=0},
    {at={X=-19520,Y=18220,Z=553},yaw=140,start=0.25},
    {at={X=-20600,Y=18220,Z=669},yaw=75,start=0.5},
}
Fall.OVER=0 -- When the last landing has had its REST.
for _,p in ipairs(Fall.PODS) do Fall.OVER=math.max(Fall.OVER,p.start+Fall.TIME+Fall.REST) end
local function soft(p) return p*p*(3-2*p) end
-- A pod's place and turn at t, and whether it stands. Its top points back to the crack while it falls. The yaw is its
-- last one all the way, so it does not spin when it turns upright.
function Fall.at(pod,t)
    local left=Fall.TIME-math.max(0,t-pod.start) -- s until it lands.
    if left<=0 then return pod.at,{Pitch=0,Yaw=pod.yaw,Roll=0},true end
    local up,side=math.rad(Fall.PITCH),math.rad(Fall.YAW)
    local far=Fall.FAR*left/Fall.TIME
    -- The line in the pod's own axes: a rotation without yaw turns +Z to (-cos R sin P, sin R, cos R cos P).
    local own=side-math.rad(pod.yaw)
    local x,y,z=math.cos(up)*math.cos(own),math.cos(up)*math.sin(own),math.sin(up)
    local lean=soft(math.min(1,left/Fall.UPRIGHT))
    return {X=pod.at.X+far*math.cos(up)*math.cos(side),Y=pod.at.Y+far*math.cos(up)*math.sin(side),
            Z=pod.at.Z+far*math.sin(up)},
        {Pitch=math.deg(math.atan(-x,z))*lean,Yaw=pod.yaw,Roll=math.deg(math.asin(y))*lean},false
end
return Fall
