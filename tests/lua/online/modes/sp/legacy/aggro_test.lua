-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: the aggro order (RL_AE_Aggro through one zone event for the whole wave). Orders are
-- sent from the gate reveals, coalesced to 4 a second. None goes out before wave 1, in a raid, in a joined run, while
-- held, on a guest, after the run or after a map load. A pause delays one. With the rows refused every enemy gets the
-- older pushes. The keeper asks again for bodies out of battle, 6 times a body and wave. A boss keeps the older path.
-- main.lua runs only in game, so this test loads the functions it needs from the source with fakes and a fake clock.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()
local function fn(name,head)
    local at=assert(s:find('\n'..(head or 'function ')..name..'(',1,true),name)
    local stop=assert(s:find('\nend\n',at+1,true),name..' end')
    return s:sub(at+1,stop+4)
end

local now,timers,orders,logs,pushes,moved,walks
local env=setmetatable({},{__index=_G})
env.os=setmetatable({clock=function() return now end},{__index=os})
env.log=function(l) logs[#logs+1]=l end
env.dlog=function() end
env.rlCrumb=function() end
env.safe=function(_,g) g() end
env.try=function(g) local ok,v=pcall(g) if ok then return v end end
env.ExecuteInGameThread=function(g) g() end
env.ExecuteWithDelay=function(ms,g) timers[#timers+1]={at=now+ms/1000,g=g} end
env.valid=function(c) return c~=nil and c.gone~=true end
env.className=function() return 'CH_M_NA_03' end
env.bossDef=function(c) return c.boss and {} or nil end
env.rlHid=function(c) return c.pooled==true end
env.rlIsDeadNow=function(c) return c.dead==true end
env.rlBodyGone=env.rlIsDeadNow
env.rlIsDowned=function(c) return c.downed==true end
env.dist3d=function(a,b) return math.sqrt((a.X-b.X)^2+(a.Y-b.Y)^2+(a.Z-b.Z)^2)/100 end
env.rlRunZoneEvent=function(kind,row)
    assert(kind==2 and row=='RL_AE_Aggro',tostring(row))
    orders[#orders+1]=now
    return true
end
env.rlHideAddr=function(c) return c:GetAddress() end
env.rlHideIsValid=function(c) return c:IsValid() end
env.rlHideApply=function(c,h) c.hidden=h end
env.rlHideCamera=function() end
env.rlLoopsHold=function() return env.held==true end
env.rlTachyGuest=function() return env.guest==true end
env.rlJoinHeld=function() return env.joinheld==true end
env.rlRaidLive=function() return env.raid==true end
local eve={K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end,IsValid=function() return true end,GetWorld=function() end}
env.getPawn=function() return eve end
env.ARENA={X=0,Y=0,Z=0}
env.BOSSES={}
env.RL_GATES,env.RL_AGGRO=4,true
env.RL_ARRIVALS={} -- No arena with an arrival of its own: arrivals_test.lua has those.
env.FName=function(n) return n end
env.StaticFindObject=function() return {ReportDamageEvent=function(_,_,m) pushes[#pushes+1]=m end,
    ReportNoiseEvent=function() end,SimpleMoveToActor=function(_,ctrl) walks[#walks+1]=ctrl end} end
env.rlMobHook=function() env.hooked=(env.hooked or 0)+1 end
for _,pat in ipairs({'\n(RL_AGGRO_GAP_S, [^\n]+)','\n(RL_TRACK_WARP_S = [^\n]+)','\n(RL_ORDER = [^\n]+)','\n(RL_HIDE = {[^\n]+)',
    '\n(RL_BURROWERS = [^\n]+)'}) do
    assert(load(assert(s:match(pat),pat),pat,'t',env))()
end
for _,name in ipairs({'rlStarterKept','rlHideHas','rlHideHold','rlHidePlaced','rlHideReveal','rlHideInView','rlHideOrder',
    'rlAggroRows','rlAggroMay','rlAggroWave','rlAggroOrder','rlAggroBodies','rlAggroKeep','rlAggroMeasure','rlInsistTrack',
    'rlAggroNow','rlAggroSoon','rlArrivalOf','rlGateCheck'}) do
    assert(load(fn(name),name,'t',env))()
end
local spread=assert(load(fn('spread','local function ')..'return spread','spread','t',env))()
env.rlAggro=function(m) env.rlAggroNow(m) end
env.rlAliveWaveBodies=function() return env.bodies end
env.rlWarpToEve=function(c,_,_,tag)
    moved[#moved+1]={c=c,tag=tag,at=now}
    env.RL_ORDER.warps=env.RL_ORDER.warps+1
    return true
end
local function body(t)
    t=t or {}
    t.addr=tostring(t)
    t.InteractionState=t.InteractionState or 0
    t.at=t.at or {X=2000,Y=0,Z=0}
    t.Controller={IsValid=function() return true end}
    t.GetAddress=function(self) return self.addr end
    t.IsValid=function(self) return self.gone~=true end
    t.IsBattle=function(self) return self.battle==true end
    t.K2_GetActorLocation=function(self) return self.at end
    t.K2_TeleportTo=function(self,to) self.at=to return true end
    t.GetController=function() return nil end
    t.Event_ChangeBattleState=function() end
    return t
end
-- run the timers due up to second to, in order
local function run(to)
    while true do
        local k
        for i,t in ipairs(timers) do if t.at<=to and (not k or t.at<timers[k].at) then k=i end end
        if not k then break end
        local t=table.remove(timers,k)
        now=math.max(now,t.at)
        t.g()
    end
    now=to
end
local function fresh()
    now=100
    timers,orders,logs,pushes,moved,walks={}, {}, {}, {}, {}, {}
    env.bodies={}
    env.wave,env.rlWaveLoad,env.rlLoadCount,env.rlLoopStartGen=1,1,1,1
    env.rlRunActive,env.rlRunOver,env.rlVictory,env.rlJoined=true,false,nil,nil
    env.held,env.guest,env.joinheld,env.raid=nil,nil,nil,nil
    env.RL_SBO_AGGRO_READY=function() return true end
    env.RL_ORDER.at,env.RL_ORDER.till,env.RL_ORDER.keepAt,env.RL_ORDER.pending=-100,-100,-100,nil
    env.RL_ORDER.wave,env.RL_ORDER.told=nil,nil
    env.RL_HIDE.reg,env.RL_HIDE.n={},0
end
local function count(from,to)
    local n=0
    for _,t in ipairs(orders) do if t>=from-1e-9 and t<to-1e-9 then n=n+1 end end
    return n
end
local function logged(text) for _,l in ipairs(logs) do if l:find(text,1,true) then return true end end return false end

-- 1. ten enemies through the gates: shown from 0.5 s to 1.1 s. The first order comes with the first reveal and one
-- follows the last. No second holds more than 4. No enemy gets a push of its own.
fresh()
local mobs={}
for i=1,10 do mobs[i]=body{} end
env.bodies=mobs
local shown={}
env.rlHideApply=function(c,h) c.hidden=h if not h and not shown[c] then shown[c]=now end end
spread(mobs)
run(103)
local first,last=1e9,0
for _,c in ipairs(mobs) do first,last=math.min(first,shown[c]),math.max(last,shown[c]) end
assert(math.abs(first-100.5)<0.01 and math.abs(last-101.1)<0.01,first..' '..last)
assert(#orders>=1 and orders[1]>=first and orders[1]<=first+0.05,'no order at the first reveal: '..tostring(orders[1]))
assert(count(last,last+0.45)>=1,'no order after the last reveal')
for _,t in ipairs(orders) do assert(count(t,t+1)<=4,'more than 4 orders in a second: '..count(t,t+1)) end
assert(#pushes==0,'an enemy was pushed on its own with the rows in')
assert(logged('AGGRO wave 1: 0 of 10 in battle at 0.5 s, 0 teleported'),table.concat(logs,' | '))
-- the measure once a wave. The teleports are told again once the wave is over.
for _,c in ipairs(mobs) do c.battle=true end
spread({body{}})
run(106)
local n=0
for _,l in ipairs(logs) do if l:find('in battle at 0.5 s',1,true) then n=n+1 end end
assert(n==1,'the measure ran '..n..' times in one wave')
env.RL_ORDER.warps=3
env.wave=2
spread({body{}})
assert(logged('AGGRO wave 1: over, 3 teleported') and env.RL_ORDER.warps==0,table.concat(logs,' | '))

-- one enemy: shown at 0.5 s, one more order 0.4 s after that
fresh()
spread({body{}})
run(105)
assert(count(100.89,101.1)==1,'no further order 0.4 s after the last reveal: '..table.concat(orders,' '))

-- 2. ten asks in one frame are one order
fresh()
for _=1,10 do assert(env.rlAggroOrder('x')==true) end
run(105)
assert(#orders==1,'coalesced asks: '..#orders)

-- 3. no order: before wave 1, raid, joined run, join hold, guest, run over, victory, rows refused, an older host
for name,set in pairs({wave=function() env.wave=0 end,raid=function() env.raid=true end,joined=function() env.rlJoined=5 end,
    held=function() env.joinheld=true end,guest=function() env.guest=true end,over=function() env.rlRunOver=true end,
    victory=function() env.rlVictory=true end,refused=function() env.RL_SBO_AGGRO_READY=function() return false end end,
    old=function() env.RL_SBO_AGGRO_READY=nil end}) do
    fresh()
    set()
    assert(env.rlAggroOrder('x')==false,name)
    run(105)
    assert(#orders==0,name)
    -- the same while an order waits
    fresh()
    assert(env.rlAggroOrder('x')==true)
    set()
    run(105)
    assert(#orders==0,name..' while an order waits')
end
fresh()
env.rlAggroOrder('x')
env.rlLoadCount=2
run(105)
assert(#orders==0,'an order after a map load')
assert(env.rlAggroOrder('x')==true,'an order of the old map blocks the new one')
run(106)
assert(#orders==1)

-- 4. a pause delays the order, for 20 checks at most. A timer that never ran blocks no later order.
fresh()
env.held=true
env.rlAggroOrder('x')
run(103)
assert(#orders==0,'an order while paused')
env.held=false
run(104)
assert(#orders==1,'the order is lost after a pause')
env.held=true
env.rlAggroOrder('x')
run(130)
assert(#orders==1 and #timers==0,'the pause checks never end')
fresh()
env.rlAggroOrder('x')
timers={}
now=now+16
env.rlAggroOrder('x')
run(118)
assert(#orders==1,'a lost timer blocks the orders')

-- 5. rlAggroNow: with the rows one order and the body hook, no push. A boss, a guest and refused rows: today's push.
fresh()
env.hooked=0
env.rlAggroNow(body{})
run(110)
assert(#orders==1 and #pushes==0 and env.hooked==1)
for name,set in pairs({boss=function() return body{boss=true} end,guest=function() env.guest=true return body{} end,
    refused=function() env.RL_SBO_AGGRO_READY=function() return false end return body{} end}) do
    fresh()
    env.rlAggroNow(set())
    run(110)
    assert(#orders==0 and #pushes==1,name)
end
-- the arrival: one order for the list. A boss alone gets none. Refused rows push each body.
fresh()
env.rlAggroSoon({body{},body{},body{}},600)
run(110)
assert(#orders==1 and #pushes==0)
fresh()
env.rlAggroSoon({body{boss=true}},600)
run(110)
assert(#orders==0 and #pushes==0,'an order for a boss arrival')
fresh()
env.RL_SBO_AGGRO_READY=function() return false end
env.rlAggroSoon({body{},body{},body{}},600)
run(110)
assert(#orders==0 and #pushes==3)

-- 6. rlInsistTrack: an enemy that never fights is brought after 12 s and given up after 14 s. Without rows 4 s and 8 s.
for _,case in ipairs({{true,12,14},{false,4,8}}) do
    fresh()
    env.RL_SBO_AGGRO_READY=function() return case[1] end
    env.rlInsistTrack(body{},1)
    run(140)
    assert(#moved==1 and moved[1].tag=='track bring','brought '..#moved)
    local at=moved[1].at-100.6
    assert(at>=case[2] and at<case[2]+0.6,'brought after '..at)
    assert(logged('still not fighting after '..case[3]..' s'),table.concat(logs,' | '))
end
-- an enemy that fights from 20 m: no order for the whole wave, only its own focus and move. Out of battle it asks again.
fresh()
local gunner=body{battle=true}
local ctrl={focus=0,K2_SetFocus=function(self) self.focus=self.focus+1 end}
gunner.GetController=function() return ctrl end
env.rlInsistTrack(gunner,1)
run(105)
assert(#orders==0,'orders for an enemy in battle: '..#orders)
assert(ctrl.focus>0 and #walks>0 and walks[1]==ctrl,'the enemy in battle got no focus and move of its own')
gunner.battle=false
run(106)
assert(#orders>0,'no order once it left the battle')

-- 7. the keeper, called each 0.5 s: an order a second while a body is out of battle, 6 at most, again at the next wave
local function keep(seconds)
    local stop=now+seconds
    while now<stop do env.rlAggroKeep() run(now+0.5) end
end
fresh()
local idle,fighter=body{},body{battle=true}
env.bodies={idle,fighter,body{boss=true},body{downed=true},body{InteractionState=2},body{pooled=true}}
keep(4)
assert(#orders==4,'keep orders in 4 s: '..#orders)
keep(20)
assert(#orders==6,'keep orders of a wave: '..#orders)
-- battle seen, then lost: its tries start over
idle.battle=true
keep(1)
idle.battle=false
keep(20)
assert(#orders==12,'tries after a battle: '..#orders)
env.wave=2
keep(20)
assert(#orders==18,'keep orders at the next wave: '..#orders)
-- only fighters, bosses, downed and hidden bodies: none. None either while paused or for bodies of an older map.
fresh()
local hidden=body{}
env.rlHideHold(hidden,'gate')
env.bodies={fighter,hidden,body{boss=true},body{downed=true},body{InteractionState=1},body{pooled=true}}
keep(5)
assert(#orders==0,'keep orders with nobody idle: '..#orders)
env.bodies={idle}
env.held=true
keep(5)
env.held=false
env.rlWaveLoad=0
keep(5)
assert(#orders==0,'keep orders while paused or on an old map: '..#orders)

-- 8. the wiring in main.lua
assert(s:find('safe("aggro keeper",rlAggroKeep)',1,true) and fn('rlRescuePump'):find('rlAggroKeep',1,true))
assert(fn('rlWarpToEve'):find('RL_ORDER.warps = RL_ORDER.warps + 1',1,true),'the teleports are not counted')
print('aggro_test ok')
