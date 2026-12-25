-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: the spawn hide. An enemy is hidden from the moment SP first sees it on the spawn
-- point until it is placed at its gate, then shown inside the arrival puff. The game's visibility refresh can show it
-- again, so it is hidden again every frame while registered. A body never stays hidden for good: a timeout shows it
-- where it stands. The wave-1 starter is held hidden until a wave is counted. Reveals are staggered, off-camera first.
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
local now=100
local env=setmetatable({},{__index=_G})
env.log=function(l) logs[#logs+1]=l end
env.os=setmetatable({clock=function() return now end},{__index=os})
-- a fake body: its SetActorHiddenInGame calls are recorded, hidden is what the player sees
local function body(t)
    t.addr=t.addr or tostring(t)
    t.cls=t.cls or 'CH_M_NA_03_BP_C'
    t.calls=0
    t.GetAddress=function(self) return self.addr end
    t.IsValid=function(self) return self.gone~=true end
    t.SetActorHiddenInGame=function(self,h) self.hidden=h self.calls=self.calls+1 end
    return t
end
env.valid=function(c) return c~=nil and c.gone~=true end
env.className=function(c) return c.cls end
env.isEnemyClass=function(n) return n:find('^CH_M_')~=nil end
env.bossDef=function(c) return c.boss and {} or nil end
env.rlHid=function(c) return c.pooled==true end
env.rlIsDeadNow=function(c) return c.dead==true end
env.onSpawnPoint=function(c) return c.far~=true end
env.rlStrainCopyJob=function(c) return c.copy end
env.rlRecountable=function(a) return not (env.counted and env.counted[a]) end
env.rlRaidLive=function() return env.raid==true end
env.rlRunActive,env.rlRunOver,env.wave=true,false,1
env.rlGoneAddr,env.rlRetired={},{}
assert(load(assert(s:match('\n(RL_HIDE = {[^\n]+)')),'RL_HIDE','t',env))()
for _,name in ipairs({'rlHideApply','rlHideAddr','rlHideIsValid','rlHideHas','rlHideHold','rlHideOnSight',
    'rlHideController','rlHidePlaced','rlHideReveal','rlHideSlot','rlHidePooled','rlHideTick','rlHideClear','rlHideInView',
    'rlHideOrder'}) do
    assert(load(fn(name),name,'t',env))()
end
local H=env.RL_HIDE

-- 1. first sight: an enemy on the spawn point during a run is hidden and registered
local e1=body{}
assert(env.rlHideOnSight(e1,'new body')==true and e1.hidden==true and env.rlHideHas(e1),'a new enemy is hidden at first sight')
assert(H.n==1)
-- never Eve, a boss, a pooled body, a counted live enemy, a body off the spawn point, a dead one, outside a run or a raid
local refused={body{cls='CH_P_EVE_01_C'},body{boss=true},body{pooled=true},body{far=true},body{dead=true}}
local counted=body{} env.counted={[counted.addr]=true} refused[#refused+1]=counted
for i,c in ipairs(refused) do
    assert(env.rlHideOnSight(c,'new body')==false and c.hidden==nil,'refused body '..i..' was hidden')
end
env.rlRunOver=true
local late=body{}
assert(env.rlHideOnSight(late)==false and late.hidden==nil,'no hide once the run is over')
env.rlRunOver=false
env.raid=true
assert(env.rlHideOnSight(late)==false,'no hide in a raid')
env.raid=false
assert(H.n==1,'only the enemy arrival is registered')
-- a Splitter's copy comes off the spawn point: hidden at first sight too
local copy=body{far=true,copy={}}
assert(env.rlHideOnSight(copy,'new body')==true and copy.hidden==true)
env.rlHideReveal(copy,'test')
-- a pooled body handed out again: seen through its new controller's pawn
local pooled=body{}
assert(env.rlHideController({Pawn=pooled})==true and pooled.hidden==true,'the new controller\'s pawn is hidden')
assert(env.rlHideController({Pawn=nil})==false,'a controller with no pawn hides nothing')
assert(H.n==2)

-- 2. every frame the registered bodies are hidden again (the game's visibility refresh shows them)
e1.hidden=false pooled.hidden=false
now=now+0.1
env.rlHideTick()
assert(e1.hidden==true and pooled.hidden==true,'the tick hides a shown body again')

-- 3. placed, then revealed: out of the registry, shown, never hidden again by the tick
assert(env.rlHidePlaced(e1,0.5)==true)
assert(env.rlHideReveal(e1,'gate')==true and e1.hidden==false and not env.rlHideHas(e1),'the reveal shows and unregisters')
local c0=e1.calls
env.rlHideTick()
assert(e1.calls==c0 and e1.hidden==false,'a revealed body is left alone')
-- a body retired meanwhile stays hidden at its reveal
local ret=body{} env.rlHideHold(ret,'gate') env.rlRetired[ret.addr]=true
assert(env.rlHideReveal(ret)==false and ret.hidden==true,'a retired body is not shown')
env.rlRetired[ret.addr]=nil

-- 4. safety: a body never placed is shown where it stands after TIMEOUT_S and logged; a pooled one is only dropped
now=now+H.TIMEOUT_S+0.1
env.rlHideTick()
assert(pooled.hidden==false and not env.rlHideHas(pooled),'an unplaced body is shown after the timeout')
assert(logs[#logs]:find('SPAWN HIDE',1,true) and logs[#logs]:find('never placed',1,true),'the timeout is logged: '..tostring(logs[#logs]))
-- the pool check runs with the real rlHid, which reads every body the spawn hide holds as out of the pool
do
    local fake=env.rlHid
    local henv=setmetatable({},{__index=env})
    henv.try=function(f) local ok,v=pcall(f) if ok then return v end end
    henv.rlRetired,henv.rlRetiredPooled={}, {}
    assert(load(fn('rlHid'),'rlHid','t',henv))()
    env.rlHid=henv.rlHid
    local inpool=body{} env.rlHideHold(inpool,'new body')
    inpool.bCharacterHiddenInGame=true   -- the game took it back: pool flag set, no AI controller
    local live=body{Controller={IsValid=function() return true end}} env.rlHideHold(live,'new body')
    live.bCharacterHiddenInGame=true     -- a held body can carry the pool flag while it lives (game test 12-08)
    now=now+H.TIMEOUT_S+0.1
    env.rlHideTick()
    assert(not env.rlHideHas(inpool) and inpool.hidden==true,'a body back in the game\'s pool is dropped, not shown')
    local dropped=false
    for _,l in ipairs(logs) do if l:find('SPAWN HIDE',1,true) and l:find('dropped as pooled',1,true) then dropped=true end end
    assert(dropped,'the pooled drop is logged, so a game test can find a live body it left hidden')
    assert(live.hidden==false and not env.rlHideHas(live),'a live body with the pool flag is shown after the timeout')
    env.rlHid=fake
end
-- a placed body whose reveal never ran: the timeout counts from the due time
local placed=body{} env.rlHideHold(placed,'gate') env.rlHidePlaced(placed,1.0)
now=now+H.TIMEOUT_S+0.5
env.rlHideTick()
assert(placed.hidden==true,'the timeout of a placed body counts from its reveal time')
now=now+1
env.rlHideTick()
assert(placed.hidden==false and logs[#logs]:find('reveal was due',1,true),'a placed body is shown after its timeout')

-- 5. the starter: held hidden while no wave is counted, then the normal timeout once a wave is
env.wave=0
local starter=body{}
assert(env.rlHideOnSight(starter,'new body'))
now=now+30
env.rlHideTick()
assert(starter.hidden==true and env.rlHideHas(starter),'the starter stays hidden through the wave-1 hold')
env.wave=1
env.rlHideTick()
now=now+H.TIMEOUT_S-0.5
env.rlHideTick()
assert(starter.hidden==true,'the timeout starts when wave 1 is counted')
now=now+1
env.rlHideTick()
assert(starter.hidden==false,'the starter is shown if wave 1 never placed it')
-- placed at its gate the hold ends at once; never past HOLD_S
env.wave=0
local s2=body{} env.rlHideOnSight(s2)
now=now+H.HOLD_S+1
env.rlHideTick()
assert(s2.hidden==false and logs[#logs]:find('starter hold',1,true),'the starter hold ends after HOLD_S')
-- a guest who joined a running Coop run (rlJoinHeld): her wave stays 0 until the host's next wave, so her starter is
-- never held. It gets the normal timeout
env.rlJoinHeld=function() return true end
local guest=body{}
assert(env.rlHideOnSight(guest,'new body')==true and guest.hidden==true,'a held guest\'s arrival is still hidden')
now=now+H.TIMEOUT_S+0.1
env.rlHideTick()
assert(guest.hidden==false and not env.rlHideHas(guest),'a held guest\'s starter is shown after the normal timeout')
assert(logs[#logs]:find('(timeout)',1,true),'it is logged as a timeout, not a starter hold')
env.rlJoinHeld=nil
env.wave=1

-- 6. freed bodies are dropped; the run's end shows the rest
local freed=body{} env.rlHideHold(freed) freed.gone=true
local alive=body{} env.rlHideHold(alive)
env.rlRunOver=true
env.rlHideTick()
assert(alive.hidden==false and H.n==0,'the run\'s end shows and clears')
env.rlRunOver=false

-- 7. clear: sbo off and a run reset show the bodies, a map load does not touch them
local a1=body{} env.rlHideHold(a1)
env.rlHideClear('SP off',true)
assert(a1.hidden==false and H.n==0)
local a2=body{} env.rlHideHold(a2)
env.rlHideClear('map load',false)
assert(a2.hidden==true and H.n==0 and next(H.reg)==nil)

-- 8. staggered reveals: each one STEP_S after the last handed out, at least minS from now
H.nextAt=0
local d1,d2,d3=env.rlHideSlot(0.32),env.rlHideSlot(0.32),env.rlHideSlot(0.32)
assert(math.abs(d1-0.32)<1e-9 and math.abs(d2-0.52)<1e-9 and math.abs(d3-0.72)<1e-9,'stagger '..d1..' '..d2..' '..d3)
now=now+5
assert(math.abs(env.rlHideSlot(0.32)-0.32)<1e-9,'no wait once the last reveal is past')

-- 9. the camera's forward cone: a spot ahead is in view, beside or behind it is not; the order puts those first
local cam={X=0,Y=0,Z=0,fx=1,fy=0,fz=0}
assert(env.rlHideInView(cam,{X=1000,Y=100,Z=0})==true)
assert(env.rlHideInView(cam,{X=-1000,Y=0,Z=0})==false and env.rlHideInView(cam,{X=0,Y=1000,Z=0})==false)
assert(env.rlHideInView(nil,{X=1,Y=0,Z=0})==nil,'no camera: unknown')
local order=env.rlHideOrder(cam,{{X=1000,Y=0,Z=0},{X=-1000,Y=0,Z=0},{X=900,Y=50,Z=0},{X=0,Y=-800,Z=0}})
assert(table.concat(order,',')=='2,4,1,3','off-camera spots first, stable: '..table.concat(order,','))
assert(table.concat(env.rlHideOrder(nil,{{X=1,Y=0,Z=0},{X=2,Y=0,Z=0}}),',')=='1,2','no camera: the spread order')

-- 10. a split child (the wave-1 adds and extras): hidden before it moves, the shimmer at its spot, shown after it
local events,timers={},{}
env.TA={childSeen={},pending={{loc={X=0,Y=0,Z=0},untilT=now+8,need=1,place=1}}}
env.safe=function(_,fn0) fn0() end
env.resetLook,env.applyTier,env.rlSawTier,env.rlAggro=function() end,function() end,function() end,function() end
env.lastTier={}
env.RL_WARP_REVEAL_MS=320
env.hz={warpFx=function(l) events[#events+1]='fx' env.fxAt=l return true end}
env.ExecuteWithDelay=function(ms,cb) timers[#timers+1]={ms=ms,cb=cb} end
env.ExecuteInGameThread=function(cb) cb() end
env.rlAggroOrder=function(why) events[#events+1]='order '..why end
env.rlLoadCount=3
H.nextAt=0
local child=body{}
child.K2_TeleportTo=function(self,to) events[#events+1]=self.hidden and 'move hidden' or 'move shown' self.at=to return true end
assert(load(fn('rlTierSplitChild'),'rlTierSplitChild','t',env))()
env.rlTierSplitChild(child)
assert(events[1]=='move hidden' and events[2]=='fx','hidden before the move, the shimmer after: '..table.concat(events,','))
assert(env.fxAt==child.at,'the shimmer goes off where the body was placed')
assert(child.hidden==true and env.rlHideHas(child) and #timers==1 and timers[1].ms==320,'the reveal waits for the shimmer')
timers[1].cb()
assert(child.hidden==false and not env.rlHideHas(child),'the child is shown inside the shimmer')
assert(events[3]=='order reveal','no aggro order at the child\'s reveal: '..table.concat(events,','))
-- 10b. at most 3 shimmers a request; RL_FLAGS.nowarpfx turns them off; a child seen less than 20 s ago is shown at once
local nfx=0
env.hz={warpFx=function() nfx=nfx+1 return true end}
env.TA={childSeen={},pending={{loc={X=0,Y=0,Z=0},untilT=now+8,need=6,place=6}}}
for _=1,6 do local c=body{} c.K2_TeleportTo=function() return true end env.rlTierSplitChild(c) end
assert(nfx==3,'shimmers for 6 children of one request: '..nfx)
env.TA={childSeen={},pending={{loc={X=0,Y=0,Z=0},untilT=now+8,need=1,place=1}}}
env.RL_FLAGS={nowarpfx=true}
local c2=body{} c2.K2_TeleportTo=function() return true end
env.rlTierSplitChild(c2)
assert(nfx==3,'a shimmer with nowarpfx set')
env.RL_FLAGS=nil
local c3=body{} c3.K2_TeleportTo=function() return true end
env.rlHideHold(c3,'split child')
env.TA.childSeen[c3:GetAddress()]=now
env.rlTierSplitChild(c3)
assert(c3.hidden==false and not env.rlHideHas(c3),'a child seen again is shown at once, not after the timeout')

-- 11. the wiring in main.lua
local topup=fn('rlWaveTopUp')
assert(not topup:find('warpFx',1,true),'the wave top-up fires no shimmer at the request')
assert(not fn('rlZombieSwap'):find('warpFx',1,true),'the zombie swap fires no shimmer at the request')
assert(s:find('if RL_HIDE and RL_HIDE.n > 0 then pcall(rlHideTick) end',1,true),'SP\'s loop runs the tick every frame')
assert(s:find('pcall(rlHideOnSight, obj, "new body")',1,true),'the SBCharacter notice hides at first sight')
assert(s:find('pcall(rlHideController, obj)',1,true),'the AIController notice hides the pawn')
assert(s:find('rlHideClear("map load", false)',1,true) and s:find('rlHideClear("run reset", true)',1,true))
assert(s:find('rlHideHold(c, "split child")                             -- (sp-coop-fixes) hidden through the 600 ms wait',1,true),
    'a reused body is hidden before the 600 ms wait')
local sp=assert(s:find('\nlocal function spread(',1,true))
local spEnd=assert(s:find('\nend\n',sp,true))
local spread=s:sub(sp,spEnd)
assert(spread:find('rlHideHold(m, "gate")',1,true) and spread:find('rlHidePlaced(m, due)',1,true)
    and spread:find('rlHideReveal(mm, "gate")',1,true),'spread holds, places and reveals through the registry')
assert(not spread:find('SetActorHiddenInGame',1,true),'spread hides and shows only through the registry')
-- host.lua keeps Host.POLL_S for every class: no every-frame window after a spawn request (25-119 ms GC hitches)
assert(not s:find('rlPollFastUntil',1,true),'main.lua opens an every-frame poll window')
local hf=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/host.lua','r'))
local hs=hf:read('a') hf:close()
assert(not hs:find('rlPollFastUntil',1,true) and not hs:find('Host.FAST',1,true),'host.lua lists a class every frame after a spawn')
-- The game's pool flag bCharacterHiddenInGame is set on a body the spawn hide holds (game test 12-08: wave 1 was never
-- counted). rlHid must not read a held body as pooled. Once it is revealed the flag counts again.
do
    local henv=setmetatable({},{__index=env})
    henv.try=function(f) local ok,v=pcall(f) if ok then return v end end
    henv.rlRetired,henv.rlRetiredPooled={}, {}
    assert(load(fn('rlHid'),'rlHid','t',henv))()
    local st=body{bCharacterHiddenInGame=true}
    assert(env.rlHideHold(st,'starter'))
    assert(henv.rlHid(st)==false,'a body held by the spawn hide reads as pooled')
    env.rlHideReveal(st,'gate')
    assert(henv.rlHid(st)==true,'a revealed body with the pool flag does not read as pooled')
end
-- The stall guard showed "1 ENEMY LEFT" on wave 1 with 3 enemies up (game test 12-08): its 2 adds were held by the spawn
-- hide or not placed yet. A held body is alive for the stall guard. A revealed hidden body and a dead held body are not.
do
    local senv=setmetatable({},{__index=env})
    senv.try=function(f) local ok,v=pcall(f) if ok then return v end end
    senv.RL_MOB_LIFE={}
    senv.registry,senv.bossBodies={}, {}
    assert(load(fn('rlStallAlive'),'rlStallAlive','t',senv))()
    assert(load(fn('rlStallBodies'),'rlStallBodies','t',senv))()
    local starter=body{}
    local add1,add2=body{bHidden=true},body{bHidden=true,bCharacterHiddenInGame=true}
    env.rlHideHold(add1,'split child') env.rlHideHold(add2,'split child')
    senv.rlWaveBodies={starter,add1,add2}
    assert(#senv.rlStallBodies()==3,'the stall guard leaves out bodies the spawn hide holds')
    env.rlHideReveal(add1,'gate') add1.bHidden=true
    assert(senv.rlStallAlive(add1)==false,'a revealed body the game hides counts as alive')
    senv.RL_MOB_LIFE[add2.addr]={dead=true}
    assert(senv.rlStallAlive(add2)==false,'a dead held body counts as alive')
    env.rlHideReveal(add2,'gate')
    -- bodies asked for and not placed yet: a job with a body left to place before its deadline
    assert(load(fn('rlSplitIncoming'),'rlSplitIncoming','t',senv))()
    senv.TA={pending={{need=0,place=1,untilT=now+8}}}
    assert(senv.rlSplitIncoming(now)==true,'a job whose need the batch reserve cleared is not incoming')
    senv.TA.pending[1].place=0
    assert(senv.rlSplitIncoming(now)==false,'a placed job is still incoming')
    senv.TA.pending[1].place=1
    assert(senv.rlSplitIncoming(now+9)==false,'a job past its deadline is still incoming')
    -- the last-body clock waits for incoming bodies and for the wave's first RL_STRAG_SETTLE_S
    assert(s:find('if #alive == 1 and not incoming and now - S.since >= RL_STRAG_SETTLE_S then',1,true),
        'the last-body clock runs while bodies are on their way')
    assert(s:find('if incoming then S.emptySince = nil return end',1,true),'the empty-arena clock runs while bodies are on their way')
end
print('spawn_hide_test ok')
