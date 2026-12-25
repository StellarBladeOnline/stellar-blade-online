-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: a pooled body the game hands out again is an enemy again. A floor tentacle leaves
-- SP's enemy list once it is down. The game used that body for wave 5: nothing listed it, so nothing counted it or
-- brought it to Eve and the wave never ended. The game's own SP_MobAlive event puts the body back on the list.
-- main.lua runs only in game, so this test loads the function from the source with fakes.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()

local function fn(name)
    local at=assert(s:find('\nfunction '..name..'(',1,true),name)
    local stop=assert(s:find('\nend\n',at+1,true),name..' end')
    return s:sub(at+1,stop+4)
end

local logs
local env=setmetatable({},{__index=_G})
env.log=function(l) logs[#logs+1]=l end
env.valid=function(c) return c~=nil and c.freed~=true and not env.rlGoneAddr[c.addr] end
env.className=function(c) return c.cls end
env.isEnemyClass=function(n) return n:find('^CH_M_')~=nil end
assert(load(fn('rlMobLifeEvent'),'rlMobLifeEvent','t',env))()

local function reset()
    logs={}
    env.rlLoopStartGen,env.rlLoadCount,env.rlRunActive,env.rlRunOver,env.rlVictory=3,2,true,false,false
    env.RL_MOB_LIFE,env.rlRegistry,env.rlGoneAddr,env.rlNameOf,env.rlBodyLoad,env.rlBodyAddr,env.liveMap={},{},{},{},{},{},{}
end
env.try=function(g) local ok,v=pcall(g) return ok and v or nil end
local function body(cls,freed) return {addr=77,cls=cls,freed=freed,IsValid=function() return not freed end} end
local tent=body('CH_M_NA_14_Blueprint_C')

-- 1. a body that left the list comes back alive: listed like a new one, its tombstone and old name gone
reset()
env.rlGoneAddr[77],env.rlNameOf[77]=true,'old'
env.rlMobLifeEvent('SP_MobAlive',77,3,2,tent)
assert(env.rlRegistry[77]==tent,'back on the enemy list')
assert(env.rlGoneAddr[77]==nil and env.rlNameOf[77]==nil,'no longer read as destroyed')
assert(env.rlBodyLoad[77]==2 and env.rlBodyAddr[77] and env.liveMap[77],'tracked in this map load')
assert(env.RL_MOB_LIFE[77].dead==false)

-- 2. a listed body keeps its entry
reset()
env.rlRegistry[77]='listed'
env.rlMobLifeEvent('SP_MobAlive',77,3,2,tent)
assert(env.rlRegistry[77]=='listed')

-- 3. a death, a body of no enemy class, a freed body and an event of an older map load list nothing
for _,c in ipairs({{'SP_MobDead',2,tent},{'SP_MobAlive',2,body('CH_P_EVE_01_Blueprint_C')},
    {'SP_MobAlive',2,body('CH_M_NA_14_Blueprint_C',true)},{'SP_MobAlive',1,tent}}) do
    reset()
    env.rlMobLifeEvent(c[1],77,3,c[2],c[3])
    assert(next(env.rlRegistry)==nil,c[1]..' lists nothing')
end

-- 4. the event's dispatcher hands the body over
assert(s:find('rlMobLifeEvent(event, address, generation, load, body)',1,true),'the hook passes the body')
print('online/modes/sp/legacy/body_again_test ok')
