-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: the collision of a body retired or brought back held the game thread for up to 27 ms
-- a body, up to five bodies in one block at a wave change. SB's SetActorEnableCollision takes two values, so the script's
-- call with one failed and its error cost that time. Only the capsule's call is left, in a game-thread callback.
-- main.lua runs only in game, so this test loads the functions from the source with fakes.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()

assert(not s:find('SetActorEnableCollision%([^,)]*%)'),'a call with one value fails in SB')

local function fn(name)
    local at=assert(s:find('\nfunction '..name..'(',1,true),name)
    local stop=assert(s:find('\nend\n',at+1,true),name..' end')
    return s:sub(at+1,stop+4)
end

local queue,calls={},{}
local env=setmetatable({},{__index=_G})
env.try=function(g) local ok,v=pcall(g) if ok then return v end end
env.safe=function(_,g) g() end
env.log=function() end
env.rlCrumb=function() end
env.className=function() return 'CH_M_NA_03_BP_C' end
env.valid=function(c) return c~=nil and not c.gone end
env.ExecuteInGameThread=function(g) queue[#queue+1]=g end
env.rlATOld=function() return false end
env.rlHid=function(c) return c.hidden==true end
env.rlIsDeadNow=function(c) return c.dead==true end
env.rlSolidDue,env.rlRetired,env.rlUnretiredAt,env.rlRetiredLoc={},{},{},{}
env.rlRunActive,env.rlRunOver,env.rlVictory,env.rlLoadCount=true,false,false,1
for _,name in ipairs({'rlRetireRefused','rlSolidStep','rlSolidQueue','rlSolidSoon','rlLift','rlRetireBody','rlUnretireBody','rlParkBody',
    'rlMoveActor','rlModMobKnobs'}) do
    assert(load(fn(name),name,'t',env))()
end
local at=assert(s:find('\nlocal function applyTier(',1,true))
env.applyTier=assert(load(s:sub(at+1,assert(s:find('\nend\n',at,true))+4)..'return applyTier','applyTier','t',env))()
env.TIERS={{scale=1.25,speed=1.0}}
env.rlSetMobSpeed=function() end

local function body(a)
    local c={dead=true,solid=true,capsule=3}
    c.IsValid=function() return not c.gone end
    c.GetAddress=function() return a end
    c.K2_GetActorLocation=function() return {X=0,Y=0,Z=c.z or 0} end
    c.SetActorHiddenInGame=function(_,h) c.hidden=h end
    c.CapsuleComponent={SetCollisionEnabled=function(_,m) calls[#calls+1]=a c.capsule,c.solid=m,m==3 end}
    c.K2_TeleportTo=function(_,l) c.solidAtMove,c.z,c.moves=c.solid and c.capsule==3,l.Z,(c.moves or 0)+1 return true end
    return c
end
local function drain()
    local most=0
    while #queue>0 do
        local before=#calls
        table.remove(queue,1)()
        most=math.max(most,#calls-before)
    end
    return most
end

-- 1. three corpses in one block: all hidden and marked at once, no collision call in the block, then one a callback
local list={body(1),body(2),body(3)}
for a,c in ipairs(list) do env.rlRetireBody(c) assert(c.hidden and env.rlRetired[a]) end
assert(#calls==0,'collision calls inside the block: '..#calls)
assert(drain()==1 and #calls==3,'one call a callback, one a body')
for _,c in ipairs(list) do assert(c.solid==false and c.capsule==0) end
assert(next(env.rlSolidDue)==nil)

-- 2. a body the game used again comes back the same way
calls={}
list[1].dead=false
assert(env.rlUnretireBody(list[1])==true and list[1].hidden==false and #calls==0)
assert(drain()==1 and list[1].solid and list[1].capsule==3)

-- 3. a living body is refused; one that lives again before its steps run keeps its collision
local live=body(4) live.dead=false
assert(env.rlRetireBody(live)==false and #queue==0 and not env.rlRetired[4])
local again=body(5)
env.rlRetireBody(again)
again.dead=false
drain()
assert(again.solid and again.capsule==3,'a body of the next wave lost its collision')

-- 4. retired and brought back before the steps: only the newer call's steps run
calls={}
local both=body(6)
env.rlRetireBody(both)
both.dead=false
env.rlUnretireBody(both)
drain()
assert(both.solid and both.capsule==3 and #calls==1,'calls '..#calls)

-- 5. a teleport tests collision, so the waiting steps run before it and not again after it
calls={}
local moved=body(7)
env.rlRetired[7],moved.dead,moved.solid,moved.capsule=true,false,false,0
env.rlUnretireBody(moved)
assert(env.rlMoveActor(moved,{X=1,Y=2,Z=3},0,'test')==true and moved.solidAtMove)
drain()
assert(#calls==1)

-- 6. a map load or a destroyed body: nothing is touched
calls={}
local old,gone=body(8),body(9)
env.rlRetireBody(old) env.rlLoadCount=2 drain()
env.rlRetireBody(gone) gone.gone=true drain()
assert(#calls==0 and next(env.rlSolidDue)==nil)

-- 7. the wave batch brings two bodies back, then makes them bigger and lifts them in the same block. No collision call
-- and no teleport run there. The lift comes after the call, from where the body stands then.
calls={}
env.rlLoadCount=3
env.rlMods,env.RL_MOB_SIZE_MAX={{mobScale=1.2}},2
local pair={body(10),body(11)}
for a,c in ipairs(pair) do
    env.rlRetired[a+9],c.dead,c.solid,c.capsule=true,false,false,0
    c.GetActorScale3D=function() return {X=1,Y=1,Z=1} end
    c.SetActorScale3D=function(_,v) c.size=v.X end
    c.CapsuleComponent.GetScaledCapsuleHalfHeight=function() return 100 end
    env.rlUnretireBody(c)
    env.applyTier(c,1)
end
env.rlModMobKnobs(pair)
assert(#calls==0 and not pair[1].moves and not pair[2].moves,'collision calls inside the batch: '..#calls)
pair[2].z=50
assert(drain()==1 and #calls==2 and next(env.rlSolidDue)==nil)
for i,c in ipairs(pair) do
    assert(c.solid and c.capsule==3 and c.size==1.2 and c.solidAtMove and c.moves==1)
    assert(math.abs(c.z-(i==2 and 50 or 0)-55)<0.01,'30 for the tier, 25 for the modifier: '..c.z)
end
-- a body with no step waiting is lifted at once
env.rlLift(pair[1],10,'tier lift')
assert(pair[1].moves==2 and #queue==0)
-- a warp in the same block replaces the lift
calls={}
local warped=body(12)
env.rlRetired[12],warped.dead,warped.solid,warped.capsule=true,false,false,0
env.rlUnretireBody(warped)
env.rlLift(warped,30,'tier lift')
env.rlMoveActor(warped,{X=1,Y=2,Z=500},0,'test')
drain()
assert(warped.solidAtMove and warped.z==500 and warped.moves==1 and #calls==1)

-- 8. a run reset empties rlRetired while the steps wait: the hidden body still loses its collision
local left=body(13)
env.rlRetireBody(left)
env.rlRetired,env.rlRunActive={},false
drain()
assert(left.hidden and left.solid==false and left.capsule==0,'a hidden body stayed solid')

-- 9. parked while its steps wait (the park move is refused, so they did not run): it stays without collision
env.rlRunActive=true
local parked=body(14)
env.rlRetired[14],parked.dead=true,false
env.rlUnretireBody(parked)
env.rlEnemyMoveBlocked=function() return true end
env.rlParkBody(parked,'boss double')
drain()
assert(parked.hidden and parked.solid==false and parked.capsule==0,'a parked body became solid again')
print('online/modes/sp/legacy/body_collision_test ok')
