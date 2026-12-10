-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: SP's watchers that only work in a run tick forever. With no run on and their state
-- already reset, a tick only reschedules itself: it hands nothing to the game thread (each hop was a callback and its
-- closures, about 26 a second with no run). While a run is on, or while their state still has to be reset, a tick
-- hands its work to the game thread as before. main.lua runs only in game, so this test loads the watchers from the
-- source with fakes.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()

local function fn(name)
    local at=assert(s:find('\nfunction '..name..'(',1,true),name)
    local stop=assert(s:find('\nend\n',at+1,true),name..' end')
    return s:sub(at+1,stop+4)
end

local delays,hops
local env=setmetatable({},{__index=_G})
env.ExecuteWithDelay=function(ms,cb) delays[#delays+1]={ms,cb} end
env.ExecuteInGameThread=function() hops=hops+1 end
for _,name in ipairs({'rlBossRescueWatch','rlBossIdleWatch','rlZombieWatch','rlHoldWatch','rlStallTick','rlNkZoneTick',
    'rlRescuePump','rlTestBossTrace','rlTestOn','rlIsBossWave'}) do
    assert(load(fn(name),name,'t',env))()
end
-- rlWaveWatch is local, with its state wdWave as an upvalue
local a=assert(s:find('\nlocal wdWave, wdT0, wdTries',1,true),'rlWaveWatch state')
local b=assert(s:find('\nend\n',assert(s:find('\nlocal function rlWaveWatch()',a,true)),true),'rlWaveWatch end')
local waveWatch,setWd=assert(load(s:sub(a+1,b+4)..'return rlWaveWatch,function(v) wdWave=v end\n','rlWaveWatch','t',env))()
env.BOSSES={{wave=10}}
env.wave=3
env.RL_FLAGS={}

-- each watcher: its delay, its state once reset, its state still to reset
local W={
    {'rlBossRescueWatch',1000,function() env.rlLoopStartGen=4 env.rlBrGen=4 env.rlBrNote={} end,function() env.rlBrGen=3 end},
    {'rlBossIdleWatch',1000,function() env.rlLoopStartGen=4 env.rlBiGen=4 end,function() env.rlBiGen=3 end},
    {'rlZombieWatch',1000,function() env.rlLoopStartGen=4 env.rlZombieGen=4 end,function() env.rlZombieGen=3 end},
    {'rlHoldWatch',5000,function() env.rlHwWave=-1 end,function() env.rlHwWave=2 end},
    {'rlStallTick',1000,function() env.RL_STALL={w=-1} end,function() env.RL_STALL={w=2} end},
    {'rlNkZoneTick',1000,function() env.RL_NKZONE={far={}} end,function() env.RL_NKZONE={far={x=1}} end},
    {'rlRescuePump',500,function() env.RL_RESCUE=nil end,function() env.RL_RESCUE={} end},
    {'rlTestBossTrace',1000,function() env.RL_FLAGS.bosstrace=nil end,nil},
    {'rlWaveWatch',3000,function() setWd(-1) end,function() setWd(2) end,waveWatch},
}
local function tick(w)
    delays,hops={},0
    ;(w[5] or env[w[1]])()
end
for _,w in ipairs(W) do
    local name,ms,reset,unreset=w[1],w[2],w[3],w[4]
    local self=w[5] or env[name]
    -- no run, state reset: only the reschedule
    env.rlRunActive=false
    reset()
    tick(w)
    assert(hops==0,name..': no game-thread hop with no run')
    assert(#delays==1 and delays[1][1]==ms and delays[1][2]==self,name..': reschedules itself every '..ms..' ms')
    -- no run, state still to reset: the game-thread half runs (it resets the state)
    if unreset then
        unreset()
        tick(w)
        assert(hops==1 and #delays==1,name..': the game-thread half resets the state')
    end
    -- a run: the game-thread half runs
    reset()
    env.rlRunActive=true
    if name=='rlTestBossTrace' then env.RL_FLAGS.bosstrace=true env.wave=10 env.rlRunOver=false end
    tick(w)
    assert(hops==1 and #delays==1 and delays[1][2]==self,name..': works in a run')
    env.wave=3
end
print('run_watchers_test: ok')
