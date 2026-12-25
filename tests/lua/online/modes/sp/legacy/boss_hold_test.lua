-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: BOSS LOW HOLD and BOSS SLIVER HOLD kill a boss whose bar stands still near 0. While
-- the player still brings the bar down they leave the boss to the player's last hit.
-- main.lua runs only in game, so this test loads the function from the source with a fake bar and clock.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()
local at=assert(s:find('\nfunction rlBossHpHoldTick(',1,true))
local code=s:sub(at+1,assert(s:find('\nend\n',at,true))+4)

-- bar(seconds) for secs seconds, one scan each 3 s: the second of the first RL_AE_KillMobs, nil for none.
-- bar's second value is the number of living bodies, 1 if it gives none.
local function kill_at(bar,secs)
    local env=setmetatable({},{__index=_G})
    local now,killed=1000,nil
    env.os=setmetatable({clock=function() return now end},{__index=os})
    env.className=function(o) return o.cls end
    env.bossDef=function() return {} end
    env.valid=function(o) return o~=nil end
    env.try=function(g) return g() end
    env.log=function() end
    env.dist3d=function() return 0 end
    env.rlHph,env.wave,env.rlRunActive,env.rlLoopStartGen={},10,true,1
    env.RL_HPHOLD_ALIAS,env.RL_HPHOLD_PHASE_S,env.RL_HPHOLD_KILL_S={},30,75
    env.ExecuteWithDelay=function(_,g) g() end
    env.ExecuteInGameThread=function(g) g() end
    env.rlRunZoneEvent=function(_,row) if row=='RL_AE_KillMobs' then killed=killed or now-1000 end end
    env.rlBossHpBar=function() return bar(now-1000) end
    assert(load(code,'hold','t',env))()
    local boss={cls='CH_M_NA_53_Blueprint_C',K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end}
    local other={cls=boss.cls,K2_GetActorLocation=boss.K2_GetActorLocation}
    env.rlBossActor=boss   -- a dead one is still the wave's boss, as in game
    for _=0,secs,3 do
        local _,living=bar(now-1000)
        env.rlBossHpHoldTick(10,living==2 and {boss,other} or {other},{X=0,Y=0,Z=0})
        now=now+3
    end
    return killed
end

assert(not kill_at(function(t) return 0.06-0.001*t end,40),'a bar falling 0.3 % a scan from 6 % is ended by the script')
assert(not kill_at(function(t) return 0.0145-0.0001*t end,120),'a bar falling under 1.5 % is ended by the script')
local low=kill_at(function() return 0.04 end,40)
assert(low and low>=20,'a bar standing at 4 % for 20 s is not ended: '..tostring(low))
-- A boss that heals and is brought down again to the same place makes no progress.
local heal=kill_at(function(t) return t%6==0 and 0.04 or 0.05 end,60)
assert(heal and heal<40,'heals keep the clock at 0: '..tostring(heal))
-- 10 % is no low bar, standing or not.
assert(not kill_at(function() return 0.10 end,60),'a bar standing at 10 % is ended as a low one')
local sliver=kill_at(function() return 0.01 end,60)
assert(sliver and sliver>=45,'a bar standing under 1.5 % for 45 s is not ended: '..tostring(sliver))
-- Another boss of the same wave starts with a full bar and its own lowest value.
assert(not kill_at(function(t) return t<9 and 0.03 or t<30 and 1 or 0.06-0.001*(t-30) end,66),
    'the lowest bar of the boss before is kept for the next one')
-- The Royal Guards share the wave. The first falls to about 1 % in 45 s and dies, the second goes on from 18 %.
local function guards(second,linger)
    return function(t)
        if t<=45 then return 0.46-0.01*t,2 end
        if t<=45+linger then return 0,1 end   -- the bar of the dead guard is still on screen
        return second(t-48-linger),1
    end
end
local function falling(t) return math.max(0.18-0.003*t,0) end
assert(not kill_at(guards(falling,0),108),'the second guard is ended on the low values of the first')
assert(not kill_at(guards(falling,3),111),'the second guard is ended on the bar the dead guard left')
-- The first guard's last bar counts for nothing under 1.5 % either.
assert(not kill_at(guards(function(t) return t<3 and 0.03 or 0.0145-0.0001*t end,3),160),
    'the second guard is ended while its last 1.5 % still falls')
local second=kill_at(guards(function() return 0.04 end,0),90)
assert(second and second>=68,'a second guard standing at 4 % for 20 s is not ended: '..tostring(second))
print('boss_hold_test ok')
