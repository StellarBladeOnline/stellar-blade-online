-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: every boss a pool can draw has its G.BOSSPOOL entry, its titles, its phase row
-- allowed and in the row batches for that difficulty's arena and slot, and its spawn row there. A boss without its row
-- never comes. main.lua runs only in game, so this test loads the tables it needs from the source.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local LEGACY='mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/'
local f=assert(io.open(LEGACY..'main.lua','r'))
local s=f:read('a')
f:close()
local env=setmetatable({},{__index=_G})
local function run(from,to)
    local at=assert(s:find(from,1,true),from)
    local _,stop=assert(s:find(to,at+1,true))
    assert(load(s:sub(at+1,stop),from,'t',env))()
end
run('\nBOSS_NAMES = {','\n}\n')
run('\nRL_BOSS_POOLS = {','\n}\n')
run('\nRL_ZONE = {','\nlocal ZE_ATTACH_EFFECT')
local pool={}
for _,b in ipairs(dofile(LEGACY..'generated.lua').BOSSPOOL) do
    assert(not pool[b.key],b.key..' twice in G.BOSSPOOL')
    pool[b.key]=b
end
local rows={}
for _,batch in ipairs(require('online.modes.sp.rows.list')) do
    for _,r in ipairs(batch.rows) do rows[r[1]..' '..r[2]]=true end
end

local PREFIX={'RL_','RL2_','RL3_','RL4_','RL5_','RL6_'} -- the arena of difficulty 1 to 5 and of Omega
assert(#env.RL_BOSS_POOLS==#PREFIX)
for d,slots in ipairs(env.RL_BOSS_POOLS) do
    assert(s:find('prefix = "'..PREFIX[d]..'"',1,true),'no arena has '..PREFIX[d])
    for slot=1,2 do
        for key,weight in pairs(slots[slot]) do
            local at='D'..d..' slot '..slot..' '..key
            local b=assert(pool[key],at..': not in G.BOSSPOOL')
            assert(weight>0 and #b.match>0,at)
            local phase=b['phase'..slot]:gsub('^RL_',PREFIX[d])
            assert(phase==PREFIX[d]..'PB'..slot..'_'..key,at..': '..phase)
            assert(env.RL_ZONE.allowed(22,phase),at..': '..phase..' is refused')
            assert(rows['ZonePhaseEventTable '..phase],at..': no phase row')
            assert(rows['EventSpawnTable '..PREFIX[d]..'B'..slot..'_'..key..'_E_CharS_001'],at..': no spawn row')
            -- The Royal Guard Pair has no titles of its own: main.lua gives it BOSS_EPITHET's.
            local names=env.BOSS_NAMES[b.label]
            assert(names or key=='RoyalGuards',at..': no titles')
            for tier=0,names and 6 or -1 do assert(type(names[tier])=='string',at..': title '..tier) end
        end
    end
end
-- Where SBO's three bosses are drawn, and nowhere their rows are missing.
local P=env.RL_BOSS_POOLS
assert(P[3][1].Belial==1 and P[5][2].Mann==1 and P[5][2].Providence==1.5 and P[6][2].Mann==1 and P[6][2].Providence==1.5)
for _,r in ipairs({'RL_PB1_Belial','RL3_PB2_Belial','RL5_PB1_Mann','RL4_PB2_Providence'}) do
    assert(not env.RL_ZONE.allowed(22,r) and not rows['ZonePhaseEventTable '..r],r)
end

-- BOSS FROZEN kills a boss that stands still. Providence stands still while it charges, so the idle watch leaves it alone.
local asked=0
env.try=function(g) local ok,v=pcall(g) if ok then return v end end
env.valid=function(o) return o~=nil end
env.className=function(o) return o.cls end
env.safe=function(_,g) g() end
env.log=function() end
env.ExecuteInGameThread=function(g) g() end
env.ExecuteWithDelay=function() end
env.getPawn=function() return {K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end} end
env.rlIsBossWave=function() return true end
env.rlBossOfWave=function() return true end
env.rlIsDeadNow=function() return false end
env.rlHid=function() return false end
env.rlBiMarkFought=function() end
env.rlBossFrozenNative=function() asked=asked+1 end
env.rlRunActive,env.RL_NATIVE_PHASES,env.wave=true,true,20
env.rlBiGen,env.rlLoopStartGen,env.rlBiDone,env.rlBiWaveAt,env.rlBiDiagAt=1,1,{},{[20]=-1000},math.huge
env.RL_BOSS_IDLE_MINAGE_S=10
run('\nfunction rlBossIdleWatch()','\nend\n')
local function frozen(cls) asked=0 env.registry={{cls=cls}} env.rlBossIdleWatch() return asked==1 end
assert(frozen('CH_M_NA_901_Blueprint_C') and frozen('CH_M_NA_31_Blueprint_C'),'BOSS FROZEN never asked')
assert(not frozen('CH_M_NA_54_Blueprint_C') and not frozen('CH_M_NA_39_Blueprint_C'),'BOSS FROZEN takes a boss that charges')
print('boss_pool_test ok')
