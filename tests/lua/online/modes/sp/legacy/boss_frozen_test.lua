-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: a boss that attacks from one spot is not taken for a frozen one. Game run of 25 Dec:
-- Scarlet stood 40 s beside EVE and fought. The guard was about to kill her.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()
local at=assert(s:find('\nfunction rlBossFrozenNative(',1,true))
local stop=assert(s:find('\nend\n',at+1,true))

local function run(skill,seconds)
    local now,kills=1000,0
    local env=setmetatable({os={clock=function() return now end}},{__index=_G})
    env.try=function(g) local ok,v=pcall(g) if ok then return v end end
    env.bossDef=function() return {} end
    env.className=function() return 'CH_M_NA_961_Blueprint_C' end
    env.dist3d=function() return 5 end
    env.rlStillFor=function() return now-1000 end
    env.log,env.rlMoveActor=function() end,function() end
    env.ExecuteWithDelay=function() kills=kills+1 end
    env.rlLoopStartGen,env.RL_BOSS_IDLE_NEAR_M=1,25
    env.rlBossFrozenTry,env.rlBossFrozenAt,env.rlBiFought={},{},{[7]=true}
    for name,value in s:gmatch('(RL_BOSS_FROZEN_[A-Z_]*S) = (%d+)') do env[name]=tonumber(value) end
    env.RL_BOSS_FROZEN_S,env.RL_BOSS_FROZEN_RG_S,env.RL_BOSS_FROZEN_TRIES=12,4,3
    assert(load(s:sub(at+1,stop+4),'frozen','t',env))()
    local boss={GetAddress=function() return 7 end,K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end,
        IsRunningSkill=function() return skill(now-1000) end}
    for _=1,seconds do env.rlBossFrozenNative(10,{boss},{X=0,Y=0,Z=0}) now=now+1 end
    return kills
end
-- 12 s without a step start the clock of the spot, which runs 12 s more
assert(run(function() return false end,23)==0 and run(function() return false end,26)>0,'a boss that does nothing is ended')
assert(run(function(t) return t%6<3 end,80)==0,'one that attacks from its spot goes on')
assert(run(function() return true end,100)==0 and run(function() return true end,105)>0,'one stuck in a skill is ended after 90 s')
print('online/modes/sp/legacy/boss_frozen_test ok')
