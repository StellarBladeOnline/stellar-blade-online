-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/pods/fall.lua: the way of the four arrival pods, no engine call: over Earth, then down onto the gate
-- road of SBO Xion. All its numbers are here: cm, degrees and the movie's seconds. Its seconds are cuts of
-- movie/shots.lua, whose cameras stand in the same two frames (over and beside): change both together.
-- The sky over Xion is only a narrow crack in the rock. Each pod comes along the same line, down from the crack to its
-- own place: seen from a place, the crack's lower, wide part lies at YAW and PITCH. The line is in free air over its
-- whole length (seen in the game on 22 December 2026).
local Fall={YAW=-5,PITCH=40,
    SPEED=11000, -- cm a second down the line.
    LIT=47, -- The flames start.
    START=53.3, -- They come out of the crack. Before it they are over Earth.
    OPEN=0.95, -- s after the own pod's landing: it is open. In the movie the picture is black then.
    REST=8, -- s after the last landing: the time its effects have to end.
    SUNK=115, -- cm: how deep a pod is in the ground, more than its pointed foot.
    GROUND=34, -- cm: the ground over the at of a pod.
    SETTLE=14} -- 1/s: how fast its top comes from the line to its lean.
-- at: the pod's origin if it stood on its foot. It stands SUNK deeper. A pod is 5.3 m high. Its foot is 24 cm
-- above its origin (the bounds of SB's meshes, build 26123051). The ground was reckoned from SB's navigation mesh, less the 17 cm it lies too high where EVE
-- stood at the landing (22 December 2026).
-- lean: where its top points once it stands, the side and the degrees up.
-- spin: its turn in the film from the crack on, until OPEN s after the own landing. Over Earth it turns on from it.
-- yaw: its turn from then on, as stand.lua's pods have it. Its open side is the mesh's +Y. The own pod
-- (opens) faces the gate bridge.
-- hit: it lands. The own one is the last, on the music's hit.
-- off: its place among the four over Earth, m ahead, right and down.
Fall.PODS={
    {at={X=-18600,Y=17725,Z=504},yaw=-126,lean={107,80},hit=56,off={0,0,0},spin=70,opens=true},
    {at={X=-19040,Y=17680,Z=548},yaw=20,lean={-20,71},hit=55.2,off={14,-6,3},spin=140},
    {at={X=-19520,Y=18220,Z=553},yaw=140,lean={12,69},hit=55.45,off={30,9,5},spin=210},
    {at={X=-20600,Y=18220,Z=669},yaw=75,lean={-45,73},hit=55.7,off={52,-14,9},spin=280},
}
Fall.OVER=0 -- When the last landing has had its REST.
Fall.TURN=0 -- When the own pod is open and each one takes its yaw.
for _,p in ipairs(Fall.PODS) do
    Fall.OVER=math.max(Fall.OVER,p.hit+Fall.REST)
    if p.opens then Fall.TURN=p.hit+Fall.OPEN end
end
-- A place over Earth (movie/space.lua), m ahead, right and up as a camera there sees it that looks along yaw 240.
function Fall.over(ahead,right,up)
    local c,s=math.cos(math.rad(240)),math.sin(math.rad(240))
    return {X=6000000+100*(ahead*c-right*s),Y=100*(ahead*s+right*c),Z=7150000+100*up}
end
-- A place beside the own pod's line, m up the line from where it stands, m to the side and m square to both.
function Fall.beside(far,side,up)
    local a,b,at=math.rad(Fall.YAW),math.rad(Fall.PITCH),Fall.PODS[1].at
    far,side,up=far*100,side*100,up*100
    return {X=at.X+far*math.cos(b)*math.cos(a)-side*math.sin(a)-up*math.cos(a)*math.sin(b),
        Y=at.Y+far*math.cos(b)*math.sin(a)+side*math.cos(a)-up*math.sin(a)*math.sin(b),
        Z=at.Z+far*math.sin(b)+up*math.cos(b)}
end
-- The turn with this yaw whose top points to side and up degrees. A rotation without yaw turns +Z to (-cos R sin P,
-- sin R, cos R cos P).
local function lean(side,up,yaw)
    local own=math.rad(side-yaw)
    up=math.rad(up)
    return {Pitch=math.deg(math.atan(-math.cos(up)*math.cos(own),math.sin(up))),Yaw=yaw,
        Roll=math.deg(math.asin(math.cos(up)*math.sin(own)))}
end
-- A landed pod's place and turn, e s after its hit: its top swings from the line to its lean and rocks a little.
local function stuck(pod,yaw,e)
    e=math.min(e,60) -- Still long before. An endless e (pods.lua's open one) has no sine.
    local k=math.exp(-Fall.SETTLE*e)
    local a,b,side,up=math.rad(Fall.YAW),math.rad(Fall.PITCH),math.rad(pod.lean[1]),
        math.rad(pod.lean[2]+2.5*math.exp(-5*e)*math.sin(38*e))
    local x=(1-k)*math.cos(up)*math.cos(side)+k*math.cos(b)*math.cos(a)
    local y=(1-k)*math.cos(up)*math.sin(side)+k*math.cos(b)*math.sin(a)
    local z=(1-k)*math.sin(up)+k*math.sin(b)
    return {X=pod.at.X,Y=pod.at.Y,Z=pod.at.Z-Fall.SUNK},
        lean(math.deg(math.atan(y,x)),math.deg(math.atan(z,math.sqrt(x*x+y*y))),yaw)
end
-- Where and how the pod stands for good.
function Fall.stands(pod) return stuck(pod,pod.yaw,math.huge) end
-- A pod's place and turn at the movie's second t, and whether it stands.
function Fall.at(pod,t)
    if t>=pod.hit then
        local at,turn=stuck(pod,t>=Fall.TURN and pod.yaw or pod.spin,t-pod.hit)
        return at,turn,true
    end
    if t>=Fall.START then
        local far=Fall.SPEED*(pod.hit-t)
        local a,b,at=math.rad(Fall.YAW),math.rad(Fall.PITCH),pod.at
        return {X=at.X+far*math.cos(b)*math.cos(a),Y=at.Y+far*math.cos(b)*math.sin(a),Z=at.Z-Fall.SUNK+far*math.sin(b)},
            lean(Fall.YAW,Fall.PITCH,pod.spin),false
    end
    local a,r,d=pod.off[1],pod.off[2],pod.off[3]
    if t<4 then return Fall.over(20+a-t*0.8,r,-6-d*0.6+t*0.1),lean(60,35+t*1.5,t*4+pod.spin),false end
    if t<47 then return Fall.over(18+a,r-2,-6.5-d*0.6),lean(60,35+t*1.5,t*4+pod.spin),false end
    if t<51 then -- Away from the title, faster and faster.
        local s=(t-47)^2
        return Fall.over(16+a+s*9,r*1.2,-2-d*0.4-s*4),lean(60,22,pod.spin),false
    end
    local yaw=pod.spin+t*30
    if t<52.2 then return Fall.over(9+a*0.8,r-1,-1-d),lean(60,30,yaw),false end
    return Fall.over(7+a*0.25,r*0.8,-16-a*0.9-(t-52.2)*14),lean(60,72,yaw),false
end
return Fall
