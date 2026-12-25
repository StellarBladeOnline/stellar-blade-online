-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: a pooled body the game hands out again is an enemy again. A floor tentacle leaves
-- SP's enemy list once it is down. The game used that body for wave 5: nothing listed it, so nothing counted it or
-- brought it to Eve and the wave never ended. The game's own SP_MobAlive event puts the body back on the list.
-- main.lua runs only in game, so this test loads the functions from the source with fakes.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()

local function fn(name)
    local at=assert(s:find('\nfunction '..name..'(',1,true),name)
    local stop=assert(s:find('\nend\n',at+1,true),name..' end')
    return s:sub(at+1,stop+4)
end

local logs,live,ticks,lists
local env=setmetatable({},{__index=_G})
env.log=function(l) logs[#logs+1]=l end
env.try=function(g) local ok,v=pcall(g) return ok and v or nil end
env.safe=function(_,g) g() end
env.ExecuteInGameThread=function(g) g() end
env.ExecuteWithDelay=function(_,g) ticks[#ticks+1]=g end
env.FindAllOf=function(n) assert(n=='SBCharacter') lists=lists+1 return live end
env.className=function(c) return c.cls end
env.isEnemyClass=function(n) return n:find('^CH_M_')~=nil end
for _,name in ipairs({'rlRelistSoon','rlMobLifeEvent','rlPruneTentacles'}) do assert(load(fn(name),name,'t',env))() end

local function body(a,cls) return {cls=cls,GetAddress=function() return a end} end
local function reset(...)
    logs,ticks,lists,live={},{},0,{...}
    env.rlLoopStartGen,env.rlLoadCount,env.rlRunActive,env.rlRunOver,env.rlVictory=3,2,true,false,false
    env.rlAgain,env.rlAgainAt=nil,nil
    env.RL_MOB_LIFE,env.rlRegistry,env.rlGoneAddr,env.rlNameOf,env.rlBodyLoad,env.rlBodyAddr,env.liveMap,env.rlClsCache=
        {},{},{},{},{},{},{},{}
end
local function tick() local q=ticks ticks={} for _,g in ipairs(q) do g() end end
local tent,mob,eve=body(77,'CH_M_NA_14_Blueprint_C'),body(78,'CH_M_NA_03_BP_C'),body(79,'CH_P_EVE_01_Blueprint_C')

-- 1. bodies that left the list come back alive: listed like new ones, with one list of the characters for them all
reset(eve,tent,mob)
env.rlGoneAddr[77],env.rlNameOf[77],env.rlClsCache[77]=true,'old','old'
env.rlMobLifeEvent('SP_MobAlive',77,3,2)
env.rlMobLifeEvent('SP_MobAlive',78,3,2)
assert(lists==0,'nothing is listed inside the event')
tick()
assert(env.rlRegistry[77]==tent and env.rlRegistry[78]==mob and lists==1,'back on the enemy list, one listing')
assert(env.rlRegistry[79]==nil,'a body with no event stays off')
assert(env.rlGoneAddr[77]==nil and env.rlNameOf[77]==nil and env.rlClsCache[77]==nil,'no longer read as destroyed')
assert(env.rlBodyLoad[77]==2 and env.rlBodyAddr[77] and env.liveMap[77],'tracked in this map load')
assert(env.RL_MOB_LIFE[77].dead==false)

-- 2. a listed body and a death ask for nothing; a new body the watch listed meanwhile keeps its entry
reset(tent)
env.rlRegistry[77]='listed'
env.rlMobLifeEvent('SP_MobAlive',77,3,2)
env.rlMobLifeEvent('SP_MobDead',78,3,2)
assert(#ticks==0,'nothing to look for')
reset(tent)
env.rlMobLifeEvent('SP_MobAlive',77,3,2)
env.rlRegistry[77]='listed'
tick()
assert(env.rlRegistry[77]=='listed')

-- 3. a body of no enemy class, one that is gone and an event of an older map load list nothing
reset(eve)
env.rlMobLifeEvent('SP_MobAlive',79,3,2)
env.rlMobLifeEvent('SP_MobAlive',77,3,2)
tick()
assert(next(env.rlRegistry)==nil)
reset(tent)
env.rlMobLifeEvent('SP_MobAlive',77,3,2)
env.rlLoadCount=3
tick()
assert(next(env.rlRegistry)==nil and lists==0,'a map load came: nothing is listed')

-- 4. a tick that never came (a load drops SP's timers) does not block the next one
reset(tent)
env.rlMobLifeEvent('SP_MobAlive',78,3,2)
ticks={}
env.rlAgainAt=env.rlAgainAt-2
env.rlMobLifeEvent('SP_MobAlive',77,3,2)
tick()
assert(env.rlRegistry[77]==tent)

-- 5. the watchdog's clean-up keeps a living, unaware tentacle and takes a dead, hidden or freed one off the list
reset()
env.valid=function(c) return not c.freed end
env.rlHid=function(c) return c.hidden==true end
env.rlBodyDead=function(c) return c.st~=0 end
env.RL_MOB_LIFE={[1]={dead=false},[2]={dead=true},[3]={dead=false},[4]={dead=false}}
for a,c in ipairs({{st=1},{st=1},{st=0,hidden=true},{st=0,freed=true},{st=1},{st=1}}) do
    env.rlRegistry[a],env.rlClsCache[a]=c,a==6 and 'CH_M_NA_03_BP_C' or 'CH_M_NA_14_Blueprint_C'
end
env.rlPruneTentacles()
assert(env.rlRegistry[1],'alive and unaware: stays')
assert(not env.rlRegistry[2] and not env.rlRegistry[3] and not env.rlRegistry[4],'dead, hidden and freed ones leave')
assert(not env.rlRegistry[5],'no life record: the old signal decides')
assert(env.rlRegistry[6],'another enemy is not this clean-up\'s')
print('online/modes/sp/legacy/body_again_test ok')
