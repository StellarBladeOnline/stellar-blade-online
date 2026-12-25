-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: an enemy the game hands out a second time within a wave can stand at its gate with
-- CharacterObjectState 0. The rescue took that for "not spawned" and left it there, 38 m from Eve, so wave 7 stood
-- for 12 minutes. It was listed twice as well. main.lua runs only in game: the functions come from the source.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()

local function fn(name)
    local at=assert(s:find('\nfunction '..name..'(',1,true),name)
    local stop=assert(s:find('\nend\n',at+1,true),name..' end')
    return s:sub(at+1,stop+4)
end

local clock,warps,logs=0,{},{}
local env=setmetatable({},{__index=_G})
env.try=function(g) local ok,v=pcall(g) if ok then return v end end
env.log=function(l) logs[#logs+1]=l end
env.valid=function(c) return c~=nil and c.gone~=true end
env.StaticFindObject=function() return {GetTimeSeconds=function() return clock end} end
env.className=function(c) return c.cls end
env.isEnemyClass=function(n) return n:find('^CH_M_')~=nil end
env.dist3d=function(a,b) return math.sqrt((a.X-b.X)^2+(a.Y-b.Y)^2+(a.Z-b.Z)^2)/100 end
env.rlHid=function(c) return c.bCharacterHiddenInGame end
env.rlShownInArena=function() return false end
env.rlIsDeadNow=function(c) return c.dead==true end
for _,name in ipairs({'bossDef','rlMobHook','rlAggro','rlIsDowned','rlRetireBody'}) do env[name]=function() end end
env.rlD2SafePoint=function(l) return l end
env.rlWarpToEve=function(c) warps[#warps+1]=c return true end
env.getPawn=function() return {K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end} end
env.rlHitchMs=25
env.ARENA,env.ARENA_RADIUS_M={X=0,Y=0,Z=0},80
env.rlRunActive,env.rlLoadCount,env.rlWaveLoad,env.wave=true,1,1,7
for _,name in ipairs({'rlRescueBeside','rlRescueTick','rlAliveWaveBodies'}) do assert(load(fn(name),name,'t',env))() end

local function body(a,state)
    return {cls='CH_M_NA_44_Type_B_Blueprint_C',CharacterObjectState=state,InteractionState=0,bCharacterHiddenInGame=false,
        GetAddress=function() return a end,K2_GetActorLocation=function() return {X=3800,Y=0,Z=0} end,
        IsRunningSkill=function() return false end,IsRunningInteraction=function() return false end,
        IsBattle=function() return true end,Event_ChangeBattleState=function() end}
end
local function idle(c,counted,secs)
    warps,env.RL_RESCUE,env.registry,env.rlWaveSet={},nil,{[5]=c},counted and {[5]=true} or {}
    for _=0,secs*2 do clock=clock+0.5 env.rlRescueTick() end
    return #warps
end

-- 1. a counted body that stands still far from Eve is brought to her, whatever its object state says
assert(idle(body(5,3),true,10)==1,'the normal state, as before')
assert(idle(body(5,0),true,10)==1,'object state 0')
-- 2. a body nobody counted with object state 0 is not in play yet
assert(idle(body(5,0),false,30)==0)
-- 3. a body in the game's pool stays there
local pooled=body(5,0) pooled.bCharacterHiddenInGame=true
assert(idle(pooled,true,30)==0)

-- 3b. the body whose part of the tick held the frame is named with its slowest step
local wall,slow=0,body(5,3)
env.os=setmetatable({clock=function() return wall end},{__index=os})
slow.K2_GetActorLocation=function() wall=wall+0.030 return {X=100,Y=0,Z=0} end
logs={}
idle(slow,true,0)
assert(#logs==1 and logs[1]=='HITCH in rescue: CH_M_NA_44_Type_B_Blueprint_C 30 ms, most in place read (30 ms)',tostring(logs[1]))
local waker=body(5,3)
env.rlAggro=function() wall=wall+0.300 end
logs={}
idle(waker,true,4)
assert(logs[1]:find('^WANDER WAKE') and logs[2]:find('300 ms, most in rlAggro (300 ms)',1,true),tostring(logs[2]))
env.rlAggro=function() end
env.os=nil

-- 4. a body on the wave's list twice is one enemy
local a,b=body(5,3),body(6,3)
env.rlWaveBodies={a,b,a,a}
assert(#env.rlAliveWaveBodies()==2)
a.dead=true
assert(#env.rlAliveWaveBodies()==1 and env.rlAliveWaveBodies()[1]==b)

print('ok')
