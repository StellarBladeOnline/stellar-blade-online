-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: wave 1 and the co-op wave size. Match 12-07: the arena's starter waited unaware
-- (InteractionState 1), rlRecountable read it as dead and wave 1 was never counted. Wave 1 is the starter and 2 seeded
-- adds. main.lua runs only in game, so this test loads the functions it needs from the source with fakes.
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
assert(load(assert(s:match('\n(RL_WAVE1_SIZE[^\n]+)')),'consts','t',env))()
for _,name in ipairs({'rlRecountable','rlExtraCount','rlWaveCarry','rlWaveExtras'}) do
    assert(load(fn(name),name,'t',env))()
end

-- the starter (unaware, IS 1, alive) counts before wave 1; a dead body never does; later waves keep the old rule
local starter=body{IS=1}
assert(env.rlRecountable(starter.addr,starter,true),'the unaware starter is countable before wave 1')
assert(not env.rlRecountable(starter.addr,starter,false),'after wave 1 an IS 1 recycled body is not a fresh arrival')
assert(not env.rlRecountable('x',body{IS=1,dead=true},true),'a dead body never counts')
assert(s:find('rlRecountable(a, why == "recycled" and c or nil, wave == 0 and not rlJoinHeld())',1,true),
    'the batch passes the wave-0 starter rule, not for a held guest')

-- wave extras with fakes: the top-up records what it was asked for
local asked
env.rlWaveTopUp=function(w,n,seeded) asked={w=w,n=n,seeded=seeded} return n end
local players=1
env.rlOnlinePlayers=function() return players end
local role,linked,partner='host',true,nil
env.rlCoop={run=7,role=function() return role end,linked=function() return linked end}
local gen=0
local function fresh() gen=gen+1 env.rlLoopStartGen=gen asked=nil env.rlCoop.partner=partner end

-- wave 1 solo: the starter + 2 seeded adds
role,linked,players=nil,false,1
fresh()
assert(env.rlWaveExtras(1)==2 and asked.n==2 and asked.seeded==true,'wave 1 solo: 2 adds, seeded')
assert(env.rlWaveExtras(1)==0,'once a wave')
local added=false for _,l in ipairs(logs) do if l=="WAVE 1 ADDS: 2 of 2 enemies added to the arena's starter" then added=true end end
assert(added,'the adds are logged')
fresh()
assert(env.rlWaveExtras(2)==0 and asked==nil,'no adds after wave 1 solo')

-- wave 1's live bodies fight on in wave 2
local alive,dead=body{},body{dead=true}
env.rlWaveBodies={alive,dead}
local c2=env.rlWaveCarry(2)
assert(#c2==1 and c2[1]==alive,'wave 2 keeps wave 1 live bodies')
assert(#env.rlWaveCarry(3)==0,'no carry into later waves')
assert(s:find('local carried = rlWaveCarry(wave)',1,true),'the count keeps the carried bodies')

-- the extras timer: wave 1 at once
assert(s:find('ExecuteWithDelay(wc == 1 and 100 or 3500',1,true),'wave 1 adds come at once')
print('online/modes/sp/legacy/wave_size_test ok')
