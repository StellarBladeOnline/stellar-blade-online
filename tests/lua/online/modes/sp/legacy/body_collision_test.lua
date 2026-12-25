-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: the collision calls of a body retired or brought back held the game thread for up to
-- 25 ms a body, up to five bodies in one block at a wave change. Each call is now a game-thread callback of its own.
-- main.lua runs only in game, so this test loads the functions from the source with fakes.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()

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
for _,name in ipairs({'rlRetireRefused','rlSolidStep','rlSolidSoon','rlRetireBody','rlUnretireBody','rlMoveActor'}) do
    assert(load(fn(name),name,'t',env))()
end

local function body(a)
    local c={dead=true,solid=true,capsule=3}
    c.IsValid=function() return not c.gone end
    c.GetAddress=function() return a end
    c.K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end
    c.SetActorHiddenInGame=function(_,h) c.hidden=h end
    c.SetActorEnableCollision=function(_,on) calls[#calls+1]=a c.solid=on end
    c.CapsuleComponent={SetCollisionEnabled=function(_,m) calls[#calls+1]=a c.capsule=m end}
    c.K2_TeleportTo=function() c.solidAtMove=c.solid and c.capsule==3 return true end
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
assert(drain()==1 and #calls==6,'one call a callback, two a body')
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
assert(both.solid and both.capsule==3 and #calls==2,'calls '..#calls)

-- 5. a teleport tests collision, so the waiting steps run before it and not again after it
calls={}
local moved=body(7)
env.rlRetired[7],moved.dead,moved.solid,moved.capsule=true,false,false,0
env.rlUnretireBody(moved)
assert(env.rlMoveActor(moved,{X=1,Y=2,Z=3},0,'test')==true and moved.solidAtMove)
drain()
assert(#calls==2)

-- 6. a map load or a destroyed body: nothing is touched
calls={}
local old,gone=body(8),body(9)
env.rlRetireBody(old) env.rlLoadCount=2 drain()
env.rlRetireBody(gone) gone.gone=true drain()
assert(#calls==0 and next(env.rlSolidDue)==nil)
print('online/modes/sp/legacy/body_collision_test ok')
