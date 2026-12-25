-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: what the six enemy strains do.
-- main.lua runs only in game, so this test loads the functions it needs from the source with fakes and a fake clock.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()
local function fn(name,head)
    local at=assert(s:find('\n'..(head or 'function ')..name..'(',1,true),name)
    local line=s:match('[^\n]*',at+1)
    if line:find(' end$') then return line end
    local stop=assert(s:find('\nend\n',at+1,true),name..' end')
    return s:sub(at+1,stop+4)
end

local now,timers,rows,fx,stopped,logs
local env=setmetatable({},{__index=_G})
local held={} -- The paths the keep holds.
env.require=function(name)
    if name=='core.keep' then return {want=function() end,get=function(p) return held[p] end} end
    return require(name)
end
env.os=setmetatable({clock=function() return now end},{__index=os})
env.log=function(l) logs[#logs+1]=l end
env.safe=function(_,g) g() end
env.try=function(g) local ok,v=pcall(g) if ok then return v end end
env.valid=function(c) return c~=nil and c.gone~=true end
env.ExecuteInGameThread=function(g) g() end
env.ExecuteWithDelay=function(ms,g) timers[#timers+1]={at=now+ms/1000,g=g} end
env.rlIsDeadNow=function(c) return c.dead==true end
env.rlHid=function(c) return c.pooled==true end
env.rlBodyDead=function(c) return c.dead==true or c.pooled==true or c.downed==true end
env.rlLoopsHold=function() return env.held==true end
env.runZoneEvent=function(kind,row) assert(kind==2) rows[#rows+1]={row=row,at=now} return true end
env.hz={BLINK_FX='shimmer',
    fxAt=function(path,at,scale)
        if env.nofx then return nil end
        fx[#fx+1]={path=path,at=at,scale=scale,t=now}
        return fx[#fx]
    end,
    fxStop=function(c) c.off=now stopped[#stopped+1]=c end}
local function body(x,z)
    local t={at={X=x or 0,Y=0,Z=(z or 0)+90},half=90}
    t.addr=tostring(t)
    t.GetAddress=function(self) return self.addr end
    t.K2_GetActorLocation=function(self) return self.at end
    t.CapsuleComponent={GetScaledCapsuleHalfHeight=function() return t.half end}
    t.CharacterMovement={IsFalling=function() return t.flung==true end}
    return t
end
local eve=body()
env.taEve=function() return eve.at,eve end
-- The constants and TA, then the functions, all as globals of env.
local at=assert(s:find('\nRL_POOL_S, ',1,true))
local stop=assert(s:find('\nlocal function taEve',at,true))
assert(load((s:sub(at+1,stop):gsub('\nlocal TA = ','\nTA = ')),'strains','t',env))()
assert(load(fn('taDist','local function ')..'\nreturn taDist','taDist','t',env))
env.taDist=load(fn('taDist','local function ')..'\nreturn taDist','taDist','t',env)()
for _,name in ipairs({'rlSplitIncoming','rlStrainFx','rlStrainLater','rlStrainFoot','rlStrainPoolEnd','rlStrainPool',
    'rlStrainGreen','rlStrainForget','rlStrainClear'}) do
    assert(load(fn(name),name,'t',env))()
end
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
local POISON=env.RL_STRAIN_FX.poison[1]
for _,paths in pairs(env.RL_STRAIN_FX) do
    for _,p in ipairs(paths) do assert(require('core.keep').path_ok(p),p) end
end
local function fresh(tier,n)
    now,timers,rows,fx,stopped,logs=100,{}, {}, {}, {}, {}
    env.rlRunActive,env.rlRunOver,env.rlVictory,env.rlLoadCount,env.wave=true,false,nil,1,4
    env.rlCleanUpAt,env.held,env.nofx=nil,nil,nil
    env.TA.pending={}
    env.rlStrainClear()
    fx,stopped={}, {}
    held={[POISON]=true}
    env.rlRegistry,env.lastTier={}, {}
    eve.at={X=0,Y=0,Z=90}
    local out={}
    for i=1,n or 0 do
        out[i]=body(i*100)
        env.rlRegistry[out[i].addr],env.lastTier[out[i].addr]=out[i],tier
    end
    return out
end

-- Green: the third of three to die leaves one pool at its spot. EVE 1 m away loses 5 % three times.
do
    local g=fresh(1,3)
    env.rlStrainGreen()
    g[2].dead,g[3].dead=true,true
    env.rlStrainGreen()
    assert(#fx==0,'a pool while one lives')
    -- flung up as it dies: the pool lies where it last stood
    g[1].flung,g[1].at=true,{X=100,Y=0,Z=900}
    env.rlStrainGreen()
    g[1].dead=true
    env.rlStrainGreen()
    env.rlStrainGreen()
    assert(#fx==1 and fx[1].path==POISON and fx[1].at.X==100 and fx[1].at.Z==0,'one pool on the ground')
    run(110)
    assert(#rows==3 and rows[1].row=='RL_HZ_E_Hurt05','burns '..#rows)
    assert(math.abs(rows[1].at-100.5)<0.01 and math.abs(rows[3].at-102.5)<0.01)
    assert(#stopped==1 and math.abs(fx[1].off-103)<0.01,'the pool ends after 3 s')
end
-- A downed last one still lives. A pooled one was not killed.
do
    local g=fresh(1,1)
    env.rlStrainGreen()
    g[1].downed=true
    env.rlStrainGreen()
    g[1].pooled=true
    env.rlStrainGreen()
    assert(#fx==0)
end
-- No burn 2.1 m away, 1.6 m above, while paused, or once the run ended.
for _,case in ipairs({function() eve.at={X=310,Y=0,Z=90} end,function() eve.at={X=100,Y=0,Z=250} end,
    function() env.held=true end,function() env.rlRunOver=true end}) do
    local g=fresh(1,1)
    env.rlStrainGreen()
    g[1].dead=true
    env.rlStrainGreen()
    assert(#fx==1)
    case()
    run(110)
    assert(#rows==0 and #stopped==1)
end
-- No pool: SP killed them itself, a split child on its way, the run over or won, no effect at all.
for _,case in ipairs({function() env.rlCleanUpAt=now-1 end,
    function() env.TA.pending={{need=1,place=1,untilT=now+5}} end,function() env.rlRunOver=true end,
    function() env.rlVictory=true end,function() env.nofx=true end}) do
    local g=fresh(1,1)
    env.rlStrainGreen()
    g[1].dead=true
    case()
    env.rlStrainGreen()
    run(110)
    assert(#fx==0 and #rows==0 and #env.TA.pools==0)
end
-- The poison not in memory: the second effect, then the shimmer. The log says it.
do
    fresh()
    held={[env.RL_STRAIN_FX.poison[2]]=true}
    env.rlStrainPool({X=0,Y=0,Z=0})
    held={}
    env.rlStrainPool({X=0,Y=0,Z=0})
    assert(fx[1].path==env.RL_STRAIN_FX.poison[2] and fx[2].path=='shimmer' and logs[2]:find('no poison effect',1,true))
end
-- Three pools: the oldest goes at once and burns no more. A run's end takes the rest.
do
    fresh()
    env.rlStrainPool({X=0,Y=0,Z=0})
    env.rlStrainPool({X=9000,Y=0,Z=0})
    env.rlStrainPool({X=9000,Y=0,Z=0})
    assert(#env.TA.pools==2 and #stopped==1 and stopped[1]==fx[1])
    run(100.6)
    assert(#rows==0,'a closed pool burns')
    env.rlStrainClear()
    assert(#env.TA.pools==0 and #stopped==3)
    -- After a map load the old map's effect is not touched.
    env.rlStrainPool({X=0,Y=0,Z=0})
    env.rlLoadCount=2
    env.rlStrainClear()
    run(110)
    assert(#stopped==3 and #rows==0)
end
-- Orange: warns at both ends, comes 0.5 s later to the marked spot and faces EVE where she then stands.
do
    for line in s:gmatch('\n(RL_BLINK_BACK, [^\n]+)') do assert(load(line,'back','t',env))() end
    for line in s:gmatch('\n(RL_WARN_MS, [^\n]+)') do assert(load(line,'warn','t',env))() end
    for _,name in ipairs({'rlRevenantWarn','rlRevenantStrike'}) do assert(load(fn(name),name,'t',env))() end
    local warned,moved,blinked,sounds,pushed
    env.hz.warnFx=function(l,_,ms) assert(ms==600) warned[#warned+1]=l end
    env.hz.blinkFx=function(l) blinked[#blinked+1]=l end
    env.taSfx=function(n) sounds[#sounds+1]=n end
    env.rlAggro=function(c) pushed[#pushed+1]=c end
    env.className=function() return 'CH_M_NA_41' end
    env.rlIsDeadish=function(c) return c.dead==true or c.downed==true end
    env.rlMoveActor=function(c,to,yaw) if env.refuse then return false end moved[#moved+1]={c=c,to=to,yaw=yaw,at=now} return true end
    eve.GetActorForwardVector=function() return {X=1,Y=0,Z=0} end
    eve.K2_GetActorLocation=function(self) return self.at end
    local function start()
        fresh()
        warned,moved,blinked,sounds,pushed={}, {}, {}, {}, {}
        env.rlWarnUntil,env.rlStrikes,env.rlStrikeCancels,env.refuse,env.rlPauseShield=-100,0,{},nil,nil
        return {c=body(2000),nxt=0}
    end
    local b,b2=start(),{c=body(3000),nxt=0}
    assert(env.rlRevenantWarn(b,eve)==true and env.rlRevenantWarn(b2,eve)==false and b2.nxt==0,'two warn at once')
    assert(#warned==2 and warned[1].X==2000 and warned[2].X==-180 and math.abs(warned[2].Y)<=40)
    assert(#sounds==1 and sounds[1]=='tier_warn')
    run(100.49)
    assert(#moved==0,'it came before the half second')
    eve.at={X=100,Y=100,Z=90}
    run(100.51)
    assert(#moved==1 and moved[1].to==warned[2] and #blinked==1 and pushed[1]==b.c)
    assert(math.abs(moved[1].yaw-math.deg(math.atan(100-warned[2].Y,280)))<1e-6 and b.nxt>=105)
    run(100.7)
    assert(env.rlRevenantWarn(b2,eve)==true)
    for why,set in pairs({['Eve moved away']=function() eve.at={X=301,Y=0,Z=90} end,
        paused=function() env.held=true end,dead=function(c) c.downed=true end,
        ['run over']=function() env.rlVictory=true end,['move refused']=function() env.refuse=true end}) do
        b=start()
        env.rlRevenantWarn(b,eve)
        set(b.c)
        run(101)
        assert(#moved==0 and #blinked==0 and env.rlStrikeCancels[why]==1 and math.abs(b.nxt-102.5)<0.01,why)
    end
    b=start()
    env.rlRevenantWarn(b,eve)
    env.rlLoadCount=2
    run(101)
    assert(#moved==0,'a strike after a map load')
    assert(fn('rlAddBlinker'):find('rlRevenantWarn(b, pawn)',1,true))
end
-- The wiring: each tick, a run's start and end, a map load, a reused body, SP's own kills.
assert(fn('taTick','local function '):find('rlStrainGreen',1,true))
for _,name in ipairs({'rlTierAbilitiesStart','rlTierAbilitiesStop','rlForgetBodies'}) do
    assert(fn(name):find('rlStrainClear()',1,true),name)
end
assert(fn('resetLook','local function '):find('rlStrainForget(',1,true))
assert(fn('rlForceKill'):find('rlCleanUpAt = os.clock()',1,true)
    and fn('runZoneEvent','local function '):find('"RL_AE_KillMobs" then rlCleanUpAt',1,true))
do
    local h=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/host.lua','r'))
    assert(h:read('a'):match('legacy%.halt=function.-\n    end\n'):find("'rlStrainClear'",1,true),'sbo off leaves the pools')
    h:close()
end

-- The roster names each strain's trait in the player's language.
do
    local T=require('ui.text')
    assert(#T.en.splegacy.strains==6)
    local got
    env.SBO_WORDS=function() return T.pick('de','game') end
    env.ann={setRoster=function(l) got=l end}
    env.rlSeenTiers={}
    local a,b=s:find('\nlocal TIERS = {.-\n}\n')
    assert(load(s:sub(a,b):gsub('\nlocal ','\n'),'TIERS','t',env))()
    assert(load(fn('rlSawTier'),'rlSawTier','t',env))()
    env.rlSawTier(5)
    assert(#got==1 and got[1].traits==T.de.splegacy.strains[5] and got[1].title=='Juggernauts')
end
print('strains_test ok')
