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

-- 6. a body handed out again with no event: the stall guard finds it standing in an arena it reads as empty
assert(load(fn('rlStallFindLost'),'rlStallFindLost','t',env))()
env.try=function(g) local ok,v=pcall(g) if ok then return v end end   -- as main.lua's: false stays false
env.RL_STALL_CORPSE_S,env.ARENA,env.ARENA_RADIUS_M=15,{X=0},60
env.bossDef=function(c) return c.boss end
env.dist3d=function(l,o) return math.abs(l.X-o.X)/100 end
local function stands(a,change)
    local c=body(a,'CH_M_NA_14_Blueprint_C')
    c.bHidden,c.bCharacterHiddenInGame,c.InteractionState,c.Controller,c.x=false,false,0,{},4500
    c.IsValid=function(o) return not o.freed end
    c.K2_GetActorLocation=function(o) return {X=o.x} end
    for k,v in pairs(change or {}) do c[k]=v end
    return c
end
local lost=stands(90)
eve.IsValid=function() return true end
reset(lost,eve)
env.rlRetired={}
env.rlGoneAddr[90],env.rlClsCache[90]=true,'old'
env.className=function(c) return env.rlClsCache[c:GetAddress()] or c.cls end
env.valid=function(c) return c~=nil and c~=false and not (c.GetAddress and env.rlGoneAddr[c:GetAddress()]) end
env.RL_MOB_LIFE[90]={dead=true,at=100}
assert(env.rlStallFindLost(300)==1)
tick()
assert(env.rlRegistry[90]==lost and env.RL_MOB_LIFE[90].dead==false,'listed and alive, as after the event')
assert(env.rlGoneAddr[90]==nil and env.className(lost)=='CH_M_NA_14_Blueprint_C','a new body at a destroyed one\'s address')
reset(stands(91),stands(92,{bHidden=true}),stands(93,{bCharacterHiddenInGame=true}),stands(94,{InteractionState=1}),
    stands(95,{Controller=false}),stands(96,{x=9000}),stands(97,{boss=true}),stands(99),stands(100,{freed=true}),eve)
env.RL_MOB_LIFE[91]={dead=true,at=290}
env.rlRetired={[99]=true}
local known=stands(101)
live[#live+1],env.rlRegistry[101],env.RL_MOB_LIFE[101]=known,known,{dead=false,at=1}
assert(env.rlStallFindLost(300)==0 and #ticks==0,'fresh corpses, hidden, downed, far, boss, retired and counted bodies are left alone')
assert(select(2,fn('rlStallTick'):gsub('rlStallFindLost%(now%) > 0 then S%.emptySince = nil return end',''))==1,'the guard asks before it gives up')
assert(fn('rlStallTick'):find('S.looked = true rlStallFindLost(now)',1,true),'and looks once early in each wave')

-- 7. an enemy that split off another one is not the next wave: both counts of the watchdog ask for the wave rows' tag
assert(load(fn('rlFromWaveRow'),'rlFromWaveRow','t',env))()
env.FName=function(n) return n end
assert(env.rlFromWaveRow({ActorHasTag=function(_,n) return n=='RL_Mob' end}))
assert(not env.rlFromWaveRow({ActorHasTag=function() return false end}) and not env.rlFromWaveRow({}))
assert(select(2,s:gsub('strag%[#strag %+ 1%] = c',''))==2)
assert(select(2,s:gsub('rlIsMobBody%(c%) and rlFromWaveRow%(c%)',''))==2)

-- 8. the rescue asks for another, higher spot when the body does not fit; any other refusal ends it at once
assert(load(fn('rlRescueBeside'),'rlRescueBeside','t',env))()
env.rlD2SafePoint=function(p) return p end
local asked,fits,no={},3,'move'
env.rlWarpToEve=function(_,to,_,tag)
    asked[#asked+1]=to
    assert(tag=='verified inactive rescue')
    if #asked==fits then return true end
    return false,no
end
assert(env.rlRescueBeside({},40,{X=0,Y=0,Z=10},0)==true and #asked==3)
assert(asked[1].Z==10 and asked[3].Z==130 and math.abs(asked[1].X-asked[2].X)>100,'other sides, each one higher')
asked,fits={},9
assert(env.rlRescueBeside({},40,{X=0,Y=0,Z=10},0)==false and #asked==4)
asked,no={},'skill'
assert(env.rlRescueBeside({},40,{X=0,Y=0,Z=10},0)==false and #asked==1,'an attacking enemy is left alone')
assert(s:find('rescued=rlRescueBeside(c,a,e,st.rescues or 0)',1,true),'the watcher uses it')
print('online/modes/sp/legacy/body_again_test ok')
