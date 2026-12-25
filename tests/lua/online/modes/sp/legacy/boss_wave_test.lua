-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: a boss body belongs to the wave it came with. In a run the wave 10 Corrupter, 471 m
-- away, was brought back at wave 20 and stood beside the wave 20 boss. bossBodies keeps the boss wave of each body.
-- main.lua runs only in game, so this test loads the functions it needs from the source with fake bodies.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()

local function cut(from,to)
    local at=assert(s:find(from,1,true),from)
    local _,stop=assert(s:find(to,at+1,true))
    return s:sub(at+1,stop)
end
local function fn(name) return cut('\nfunction '..name..'(','\nend\n') end

local env=setmetatable({},{__index=_G})
env.try=function(g) local ok,v=pcall(g) if ok then return v end end
env.valid=function(o) return o~=nil end
env.className=function(o) return o.cls end
env.safe=function(_,g) g() end
env.log=function() end
env.ExecuteInGameThread=function(g) g() end
env.ExecuteWithDelay=function() end
env.dist3d=function(a,b) return math.abs(a.X-b.X)/100 end
env.rlIsDeadNow=function(c) return c.dead==true end
env.rlHid=function() return false end
env.rlBossBad=function(c) return c.x>8000 end
local rescued={}
env.rlBossRescue=function(c) rescued[c]=true end
env.rlBossNudge=function() end
env.rlRunActive,env.rlLoopStartGen,env.rlBrGen=true,1,0
env.registry,env.bossBodies={}, {}
local now=100
env.os=setmetatable({clock=function() return now end},{__index=os})
local w10={wave=10,match={'^CH_M_NA_07_02'}}
local w20={wave=20,match={'^CH_NPC_Rael_'}}
env.BOSSES={w10,w20}
env.bossWaveNow=function() return env.wave end

assert(load(cut('\nlocal function bossDef(','\nend\n'):gsub('^local ',''),'bossDef','t',env))()
for _,name in ipairs({'rlBossPatSkip','rlBossOfWave','rlBossRescueWatch','rlTestBossBodies'}) do
    assert(load(fn(name),name,'t',env))()
end
-- What main.lua does with a boss batch.
local mark=assert(load('local boss,fresh=...\n'..cut('\n        bossBodies[boss.actor:GetAddress()] =',
    'pcall(rlBossNudge, c) end\n            end\n        end\n'),'mark','t',env))

local function body(cls,x)
    local c={cls=cls,x=x}
    c.GetAddress=function() return tostring(c) end
    c.K2_GetActorLocation=function() return {X=x,Y=0,Z=0} end
    env.registry[tostring(c)]=c
    return c
end
local function watch() rescued={} for _=1,6 do now=now+1 env.rlBossRescueWatch() end end

-- Wave 10's boss is rescued at wave 10 and left alone at wave 20.
local old=body('CH_M_NA_07_02_Blueprint_C',47100)
mark({actor=old,def=w10},{old})
env.wave=10
watch()
assert(rescued[old],'the wave 10 boss is not rescued at wave 10')
env.wave=20
watch()
assert(not rescued[old],'the wave 10 boss is brought back at wave 20')

-- Both guards of wave 20, the second one too once its class no longer matches (escorts match at the arrival only).
local a,b=body('CH_NPC_Rael_01_Blueprint_C',47100),body('CH_NPC_Rael_02_Blueprint_C',47100)
mark({actor=a,def=w20},{a,b})
w20.match={'^CH_NPC_Rael_01'}
watch()
assert(rescued[a] and rescued[b] and not rescued[old],'wave 20 rescues its two guards and nobody else')
local list=env.rlTestBossBodies()
assert(#list==2 and list[1]~=old and list[2]~=old,'the test kit counts the wave 10 boss at wave 20')

-- The guards are CH_NPC_Rael in every arena. A Revenant left over from wave 17 was brought to wave 20's guards from
-- 704 m away in the arena of difficulty 3, because its class is still in the RoyalGuards entry.
w20.match={'^CH_NPC_Rael_','^CH_M_NA_41_Blueprint'}
env.rlBossPick,env.rlBossStarted,env.rlArena={[2]={key='RoyalGuards'}},{[2]=true},{key='m11'}
local revenant=body('CH_M_NA_41_Blueprint_C',70400)
watch()
assert(not rescued[revenant],'a Revenant counts as a Royal Guard')
assert(env.rlBossOfWave(body('CH_NPC_Rael_Blueprint_C',0),'new',20),'a guard is no guard any more')
env.rlBossPick,env.rlBossStarted,env.rlArena=nil,nil,nil

-- The same class in both waves is still wave 20's boss before it is marked.
w20.match={'^CH_M_NA_07_02'}
assert(env.rlBossOfWave(old,tostring(old),20),'the class of wave 20 is not matched')

-- The idle watch, whose bodies the hold ticks may end, asks the same question.
assert(fn('rlBossIdleWatch'):find('rlBossOfWave(c, a, w)',1,true),'the idle watch takes a boss of another wave')
print('boss_wave_test ok')
