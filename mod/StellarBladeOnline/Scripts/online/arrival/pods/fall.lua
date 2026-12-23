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
    LIT=30, -- The flames start, out of the picture: they need a moment to grow.
    SLOW=0.1, -- The speed of the flames in SKY, as if the shot were in slow motion.
    GROW=2, -- s after its start that a flame may be slow.
    START=53.31, -- They come out of the crack. Before it they are over Earth, but for SKY.
    LEAD=6000, -- cm a second of their landings apart: how far they are ahead of each other in SKY.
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
-- What the city sees of them, high up on their line, in the movie's shots of the sky: from this second to that one, how
-- far the own one is up the line at first (cm), its speed, and how many times its size it is: 200 m away a pod with its
-- fire is a thread of light. Over 40000 cm the rock hides them.
Fall.SKY={{32,35,36000,2000,3},{35,41.06,34000,2700,5},{41.06,47,31000,2800,7}}
Fall.PODS={
    {at={X=-18600,Y=17725,Z=504},yaw=-126,lean={107,80},hit=56.03,off={0,0,0},spin=70,opens=true},
    {at={X=-19040,Y=17680,Z=548},yaw=20,lean={-20,71},hit=55.56,off={14,-6,3},spin=140},
    {at={X=-19520,Y=18220,Z=553},yaw=140,lean={12,69},hit=55.31,off={30,9,5},spin=210},
    {at={X=-20600,Y=18220,Z=669},yaw=75,lean={-45,73},hit=55.06,off={52,-14,9},spin=280},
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
-- The place far cm up the own pod's line.
function Fall.line(far) return Fall.beside(far/100,0,0) end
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
-- How many times its size a pod is at the movie's second t.
function Fall.size(t)
    for _,s in ipairs(Fall.SKY) do if t>=s[1] and t<s[2] then return s[5] end end
    return 1
end
-- The speed of a pod's flames at second t, lit: when they started.
function Fall.rate(t,lit)
    return t>=lit+Fall.GROW and Fall.size(t)>1 and Fall.SLOW or 1
end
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
    for _,s in ipairs(Fall.SKY) do
        if t>=s[1] and t<s[2] then
            local p=Fall.line(s[3]-s[4]*(t-s[1])-Fall.LEAD*(Fall.PODS[1].hit-pod.hit))
            local own=Fall.PODS[1].at
            return {X=p.X+pod.at.X-own.X,Y=p.Y+pod.at.Y-own.Y,Z=p.Z+pod.at.Z-own.Z},lean(Fall.YAW,Fall.PITCH,pod.spin+t*8),false
        end
    end
    local a,r,d=pod.off[1],pod.off[2],pod.off[3]
    if t<4 then return Fall.over(20+a-t*0.8,r,-6-d*0.6+t*0.1),lean(60,35+t*1.5,t*4+pod.spin),false end
    if t<47 then return Fall.over(18+a,r-2,-6.5-d*0.6),lean(60,35+t*1.5,t*4+pod.spin),false end
    if t<51.06 then -- Away from the title, faster and faster.
        local s=(t-47)^2
        return Fall.over(16+a+s*9,r*1.2,-2-d*0.4-s*4),lean(60,22,pod.spin),false
    end
    local yaw=pod.spin+t*30
    if t<52.06 then return Fall.over(9+a*0.8,r-1,-1-d),lean(60,30,yaw),false end
    return Fall.over(7+a*0.25,r*0.8,-16-a*0.9-(t-52.06)*14),lean(60,72,yaw),false
end
return Fall
