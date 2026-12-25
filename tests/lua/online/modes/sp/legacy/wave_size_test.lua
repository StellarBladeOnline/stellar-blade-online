-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua and coop.lua: wave 1 and the Coop wave size. Match 12-07: the arena's starter waited
-- unaware (InteractionState 1), rlRecountable read it as dead and wave 1 was never counted. Wave 1 is the starter and 2
-- seeded adds. Each player past the first adds half the wave's size, rounded up, none on waves 10 and 20. A linked guest
-- uses the host's size (his line's xs). A wave with its extras holds at most RL_ARENA_MAX (16) bodies, the native part's
-- pairs of a shared fight. Wave 2 leaves room for all of wave 1, whose survivors fight on in it.
-- main.lua runs only in game, so this test loads the functions it needs from the source with fakes.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()

local function fn(name)
    local at=assert(s:find('\nfunction '..name..'(',1,true),name)
    local stop=assert(s:find('\nend\n',at+1,true),name..' end')
    return s:sub(at+1,stop+4)
end

local logs={}
local env=setmetatable({},{__index=_G})
env.log=function(l) logs[#logs+1]=l end
env.os=setmetatable({clock=function() return 100 end},{__index=os})
local function body(t) t.addr=t.addr or tostring(t) t.GetAddress=function(self) return self.addr end return t end
env.rlIsDeadNow=function(c) return c.dead==true end
env.rlBodyDead=function(c) return c.dead==true or c.IS~=0 end
env.rlAliveWaveBodies=function() local o={} for _,c in ipairs(env.rlWaveBodies or {}) do if not c.dead then o[#o+1]=c end end return o end
assert(load(assert(s:match('\n(RL_WAVE1_SIZE, RL_ARENA_MAX, RL_EXTRAS_WAIT_TRIES = [^\n]+)')),'consts','t',env))()
for _,name in ipairs({'rlRecountable','rlExtraCount','rlWaveSize','rlWaveCarry','rlWaveExtras'}) do
    assert(load(fn(name),name,'t',env))()
end

-- 1. the starter (unaware, IS 1, alive) counts before wave 1; a dead body never does; later waves keep the old rule
local starter=body{IS=1}
assert(env.rlRecountable(starter.addr,starter,true),'the unaware starter is countable before wave 1')
assert(not env.rlRecountable(starter.addr,starter,false),'after wave 1 an IS 1 recycled body is not a fresh arrival')
assert(not env.rlRecountable('x',body{IS=1,dead=true},true),'a dead body never counts')
assert(s:find('rlRecountable(a, why == "recycled" and c or nil, wave == 0 and not rlJoinHeld())',1,true),
    'the batch passes the wave-0 starter rule, not for a held guest')

-- 2. the extra count: (players - 1) * ceil(size / 2), none on the boss waves
assert(env.rlExtraCount(2,1,3)==0)
assert(env.rlExtraCount(2,2,3)==2 and env.rlExtraCount(2,3,3)==4 and env.rlExtraCount(2,4,3)==6,'3-enemy wave: 5, 7, 9')
assert(env.rlExtraCount(5,2,4)==2 and env.rlExtraCount(5,2,5)==3,'half, rounded up')
assert(env.rlExtraCount(10,4,8)==0 and env.rlExtraCount(20,4,8)==0,'no extras on waves 10 and 20')

-- wave extras with fakes: the top-up records what it was asked for
local asked
env.rlWaveTopUp=function(w,n,seeded) asked={w=w,n=n,seeded=seeded} return n end
local players=1
env.rlOnlinePlayers=function() return players end
local role,linked,partner='host',true,nil
env.rlCoop={run=7,role=function() return role end,linked=function() return linked end}
local gen=0
local function fresh() gen=gen+1 env.rlLoopStartGen=gen asked=nil env.rlCoop.host=partner end

-- wave 1 solo: the starter + 2 seeded adds, no extras
role,linked,players=nil,false,1
fresh()
assert(env.rlWaveExtras(1)==2 and asked.n==2 and asked.seeded==true,'wave 1 solo: 2 adds, seeded')
-- wave 1 with 2 players: 2 adds + ceil(3/2)=2 extras in one seeded call (5 bodies)
role,linked,players='host',true,2
fresh()
assert(env.rlWaveExtras(1)==4 and asked.n==4,'wave 1, 2 players: 5 bodies')
assert(env.rlCoop.xs=='1:3','the host publishes the wave size')
assert(env.rlWaveExtras(1)==0,'once a wave')
-- wave 1 with 4 players: 2 adds + 6 extras (9 bodies)
players=4; fresh()
assert(env.rlWaveExtras(1)==8,'wave 1, 4 players: 9 bodies')

-- the host's size is his count before extras; wave 1's survivors carried into wave 2 are not part of it
local b={} for i=1,5 do b[i]=body{} end
env.rlWaveBodies={b[1],b[2],b[3],b[4],b[5]}; env.rlWaveCarryN=1
players=2; fresh()
assert(env.rlWaveExtras(2)==2 and env.rlCoop.xs=='2:4','wave 2: 4 counted (1 carried) -> 2 extras')

-- 3. a linked guest waits for the host's size, then uses it; with no size she falls back to her own count
role,linked,players='guest',true,2
partner=nil; fresh()
assert(env.rlWaveExtras(3)==nil,'the guest waits for the host size')
env.rlWaveCarryN=0
assert(env.rlWaveExtras(3,true)==3,'after the wait: her own 5 bodies -> 3 extras')
partner={xw=3,xs=7}; fresh()
assert(env.rlWaveExtras(3)==4 and asked.n==4,'the host size 7 -> 4 extras, her own count ignored')
local extrasLine=false for _,l in ipairs(logs) do if l:find('^WAVE EXTRAS wave 3: 4 extra enemies for 2 players %(wave size 7, host%)') then extrasLine=true end end
assert(extrasLine,'the WAVE EXTRAS line keeps its words and adds the wave size')
partner={xw=2,xs=7}; fresh()
assert(env.rlWaveExtras(3)==nil,'a size of another wave is not used')
partner=nil; fresh()
assert(env.rlWaveExtras(1)==4,'wave 1 needs no host size')

-- 4. the arena cap is what the shared fight can pair (kMaxPairs): no wave and its extras hold more bodies
local sync=assert(io.open('native/src/game/fight/sync.h','r'))
local pairs_max=tonumber(sync:read('a'):match('kMaxPairs = (%d+);'))
sync:close()
assert(env.RL_ARENA_MAX==16 and pairs_max==16,'the cap is not the number of enemies the shared fight pairs')
role,linked='host',true
for n=2,4 do
    players=n
    local first=3+(n-1)*2 -- Wave 1 with its adds and extras.
    fresh()
    assert(1+env.rlWaveExtras(1)==first)
    for size=1,20 do
        for _,w in ipairs({2,3,19}) do
            env.rlWaveBodies={} for i=1,size do env.rlWaveBodies[i]=body{} end
            fresh(); logs={}
            local full,most=(n-1)*math.ceil(size/2),w==2 and 16-first or 16
            local k=env.rlWaveExtras(w)
            assert(k==math.min(full,math.max(0,most-size)),n..' players, wave '..w..', size '..size..': '..k)
            local said=false
            for _,l in ipairs(logs) do said=said or l==string.format('WAVE EXTRAS wave %d: %d extras capped to %d (wave size %d, at most %d bodies)',w,full,k,size,most) end
            assert(said==(k<full),'the cap is not logged as it is')
        end
    end
end
-- wave 2: each game has its own number of wave 1's survivors. Both get the same extras: 4 counted, 3 of 6 extras.
players=4
for carried=0,9 do
    env.rlWaveBodies={} for i=1,4+carried do env.rlWaveBodies[i]=body{} end
    env.rlWaveCarryN=carried
    fresh()
    assert(env.rlWaveExtras(2)==3,carried..' survivors change the extras')
end
env.rlWaveCarryN=0
-- the wave count reads wave 1's carryover before the tentacle sweep and keeps it: a carried CH_M_NA_14 is not swept
local cnt=s:sub(assert(s:find('local carried = rlWaveCarry(wave)',1,true)),assert(s:find('rlProfMark("tentacles")',1,true)))
assert(cnt:find('rlSweepTentacles(',1,true),'the carryover is read before the tentacle sweep')
assert(cnt:find('for _, c in ipairs(carried) do keep[c:GetAddress()] = true end',1,true),'the sweep keeps the carried bodies')
players=4; fresh()
assert(env.rlWaveExtras(1)==8,'wave 1, 4 players: 9 bodies, under the cap')

-- sbo sp players <n>: the fake head count while no one is linked
role,linked,players=nil,false,1
env.rlSboRun=true; env.rlCoop.status={members=3}
env.rlWaveBodies={b[1],b[2],b[3]}
fresh()
assert(env.rlWaveExtras(2)==4,'sbo sp players 3 on a 3-enemy wave: 4 extras')
env.rlSboRun=nil

-- wave 1's live bodies fight on in wave 2
local alive,dead=body{},body{dead=true}
env.rlWaveBodies={alive,dead}
local c2=env.rlWaveCarry(2)
assert(#c2==1 and c2[1]==alive,'wave 2 keeps wave 1 live bodies')
assert(#env.rlWaveCarry(3)==0,'no carry into later waves')

-- the extras timer: wave 1 at once, a guest retries
assert(s:find('ExecuteWithDelay(wc == 1 and 100 or 3500',1,true),'wave 1 adds come at once')

-- coop.lua (since v19): the host line carries xs
local C=dofile('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/coop.lua')
local line=assert(C.encodeHost({n=1,state='run',run=3,diff=1,wave=2,players=2,xs='2:5'}))
local h=assert(C.decode(line))
assert(h.xw==2 and h.xs==5,'xs decodes')
local h0=assert(C.decode(assert(C.encodeHost({n=1,state='run',run=3,diff=1,wave=2,players=2}))))
assert(h0.xw==nil and h0.xs==nil,'no xs yet')
assert(C.decode(line:gsub('2:5$','2:x'))==nil,'a bad xs is refused')
print('online/modes/sp/legacy/wave_size_test ok')
