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

-- 4. a body on the wave's list twice is one enemy
local a,b=body(5,3),body(6,3)
env.rlWaveBodies={a,b,a,a}
assert(#env.rlAliveWaveBodies()==2)
a.dead=true
assert(#env.rlAliveWaveBodies()==1 and env.rlAliveWaveBodies()[1]==b)

-- 5. a body that reads as downed: left alone as long as a player can finish it, then up and brought to Eve. A dead one
--    stays where it is.
assert(load(fn('rlIsDowned'),'rlIsDowned','t',env))()
local woken=0
env.rlActivate=function(c) woken=woken+1 end
env.RL_DOWN_UP_S=tonumber(s:match('\nRL_DOWN_UP_S = (%d+)'))
env.rlEB={recs={}}
env.rlEBRec=function(c) return env.rlEB.recs[c:GetAddress()] end
local function down(secs,dead)
    local d=body(5,3)
    d.InteractionState,d.dead=1,dead
    env.rlEB.recs[5]={aware=1}
    woken=0
    return idle(d,true,secs)
end
assert(down(18)==0 and woken==0,'a downed enemy was moved')
assert(down(24)==1 and woken==1,'a lost enemy stays down')
assert(down(24,true)==0 and woken==0)

print('ok')
