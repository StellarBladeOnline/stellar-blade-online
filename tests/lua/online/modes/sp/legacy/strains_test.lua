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
local asks={}
env.require=function(name)
    if name=='core.keep' then return {want=function() end,get=function(p) return held[p] end} end
    if name=='core.effect' then
        return {apply=function(pc,guid,id) assert(pc=='pc') asks[#asks+1]={guid=guid,id=id,at=now} end}
    end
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
env.rlBodyGone=function(c) return c.dead==true or c.pooled==true end
env.rlLoopsHold=function() return env.held==true end
env.runZoneEvent=function(kind,row) assert(kind==2) rows[#rows+1]={row=row,at=now} return true end
env.hz={BLINK_FX='shimmer',
    fxAt=function(path,at,scale)
        if env.nofx then return nil end
        fx[#fx+1]={path=path,at=at,scale=scale,t=now,K2_SetWorldLocation=function(f,l) f.at=l end,
            SetNiagaraVariableVec3=function(f,k,l) assert(k=='EndPos') f.to=l end}
        return fx[#fx]
    end,
    fxStop=function(c) c.off=now stopped[#stopped+1]=c end}
local function body(x,z)
    local t={at={X=x or 0,Y=0,Z=(z or 0)+90},half=90}
    t.addr=tostring(t)
    t.GetAddress=function(self) return self.addr end
    t.K2_GetActorLocation=function(self) return self.at end
    t.K2_GetActorRotation=function() return {Yaw=0} end
    t.CapsuleComponent={GetScaledCapsuleHalfHeight=function() return t.half end}
    t.CharacterMovement={IsFalling=function() return t.flung==true end}
    return t
end
local eve=body()
env.taEve=function() return eve.at,eve end
-- The constants and TA, then the functions, all as globals of env.
local at=assert(s:find('\nRL_SPLIT_CHANCE = ',1,true))
local stop=assert(s:find('\nlocal function taEve',at,true))
assert(load((s:sub(at+1,stop):gsub('\nlocal TA = ','\nTA = ')),'strains','t',env))()
assert(load(fn('taDist','local function ')..'\nreturn taDist','taDist','t',env))
env.taDist=load(fn('taDist','local function ')..'\nreturn taDist','taDist','t',env)()
for _,name in ipairs({'rlSplitIncoming','rlStrainFx','rlStrainLater','rlStrainFoot','rlStrainPoolEnd','rlStrainPool',
    'rlStrainGreen','rlStrainRead','rlStrainFrost','rlStrainGive','rlStrainRage','rlStrainGuard','rlStrainLinks','rlStrainUnlink','rlStrainGold','rlStrainEach',
    'rlStrainForget','rlStrainClear','rlStrainSplitter','rlStrainCopies','rlStrainIsCopy','rlStrainCopyJob',
    'rlStrainCopyClaim','rlStrainCopyTick','rlStrainCopyEnd','rlStrainCopiesEnd','rlSplitPending','rlTierSplitChild'}) do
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
    asks,env.bossBodies,env.rlPauseShield,env.RL_SBO_FOES={}, {}, nil, nil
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
-- A Splitter's copy on its way is no Swarmer: the last one still leaves its poison.
do
    local g=fresh(1,1)
    env.rlStrainGreen()
    g[1].dead=true
    env.TA.pending={{copy=true,need=1,untilT=now+5}}
    env.rlStrainGreen()
    assert(#fx==1 and env.rlSplitIncoming(now)==true,'a copy on its way stops the poison')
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
    for line in s:gmatch('\n(RL_WARN_SCALE, [^\n]+)') do assert(load(line,'scale','t',env))() end
    for line in s:gmatch('\n(RL_WARN_MS, [^\n]+)') do assert(load(line,'warn','t',env))() end
    for _,name in ipairs({'rlRevenantSwing','rlRevenantWarn','rlRevenantStrike'}) do assert(load(fn(name),name,'t',env))() end
    local warned,moved,blinked,sounds,pushed
    -- the calm ring of its own, never the shimmer that flashes. Without it in memory the shimmer stands in.
    local ring,flash=env.RL_STRAIN_FX.warn[1],env.RL_STRAIN_FX.strike[1]
    env.hz.warnFx=function(l,k,ms,p) assert(ms==600 and p==ring and k==0.4) warned[#warned+1]=l end
    env.hz.blinkFx=function(l,p) assert(p==flash) blinked[#blinked+1]=l end
    env.taSfx=function(n) sounds[#sounds+1]=n end
    env.rlAggro=function(c) pushed[#pushed+1]=c end
    env.className=function() return 'CH_M_NA_41' end
    env.rlIsDeadish=function(c) return c.dead==true end
    env.rlMoveActor=function(c,to,yaw) if env.refuse then return false end moved[#moved+1]={c=c,to=to,yaw=yaw,at=now} return true end
    eve.GetActorForwardVector=function() return {X=1,Y=0,Z=0} end
    eve.K2_GetActorLocation=function(self) return self.at end
    local function start()
        fresh()
        held[ring],held[flash]=true,true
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
    env.rlGetPC=function() return 'pc' end
    -- The swing of its own kind at the moment it comes: none before, none for the two kinds without a close attack.
    for char,row in pairs({[1779000016]=9104026,[1779000033]=9104043,[1779000002]=9104012,[1779000001]=false,
        [985040110]=false}) do
        b=start()
        env.TA.foe[b.c:GetAddress()]={guid=77,char=char}
        asks={}
        env.rlRevenantWarn(b,eve)
        run(100.49)
        assert(#asks==0)
        run(100.6)
        assert(#asks==(row and 1 or 0) and (not row or asks[1].id==row and asks[1].guid==77),char)
    end
    for why,set in pairs({['Eve moved away']=function() eve.at={X=301,Y=0,Z=90} end,
        paused=function() env.held=true end,dead=function(c) c.dead=true end,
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
    -- An enemy in full battle that reads as downed keeps its blink.
    local e=setmetatable({rlIsDowned=function() return true end},{__index=env})
    local gone=assert(load(fn('rlIsDeadish')..'\nreturn rlIsDeadish','deadish','t',e))()
    b=start() b.c.Controller={IsValid=function() return true end}
    assert(not gone(b.c),'a downed one is dead')
    b.c.dead=true
    assert(gone(b.c))
    -- Its strike is no rescue move: only a dead one is left where it is.
    e.isEnemyClass,e.bossDef=function() return true end,function() end
    local blocked=assert(load(fn('rlEnemyMoveBlocked')..'\nreturn rlEnemyMoveBlocked','blocked','t',e))()
    b=start()
    assert(blocked(b.c,'track bring') and not blocked(b.c,'blinker'),'its strike is refused')
    b.c.dead=true
    assert(blocked(b.c,'blinker'))
end
-- The strains' rows. foes(list): the native part sees them with GUIDs 1, 2, ...
local function foes(list,low,frost)
    local t={}
    for i,c in ipairs(list) do t[c.addr]={guid=i,low=low==true} end
    env.RL_SBO_FOES=function() return {frost=frost==true,foes=t} end
end
local function look() env.rlStrainRead() env.rlStrainEach(now) end
env.rlGetPC=function() return 'pc' end
env.className=function() return 'CH_M_NA_1' end
do
    local a,b=s:find('\nlocal TIERS = {.-\n}\n')
    assert(load(s:sub(a,b):gsub('\nlocal ','\n'),'TIERS','t',env))()
end
-- Blue: every living Rusher gets the frost row at once and again after 1.5 s, a downed one too: the game marks an enemy
-- in full battle so. A dead one, a boss, one the native part does not see and the other strains get none.
do
    local g=fresh(2,6)
    foes(g)
    g[2].dead,g[1].downed,g[3].dead=true,true,true
    env.bossBodies[g[4].addr]=true
    env.RL_SBO_FOES().foes[g[5].addr]=nil
    env.lastTier[g[6].addr]=4
    look()
    assert(#asks==1 and asks[1].guid==1 and asks[1].id==9104002,'asks '..#asks)
    now=now+1.4 look()
    assert(#asks==1,'given again too early')
    now=now+0.2 look()
    assert(#asks==2)
end
-- None without the native part, while the pause shield is up, after the run, or while SP kills them itself.
for _,case in ipairs({function() env.RL_SBO_FOES=function() end end,function() env.rlPauseShield=true end,
    function() env.rlRunOver=true end,function() env.rlVictory=true end,function() env.rlCleanUpAt=now-1 end}) do
    local g=fresh(2,1)
    foes(g)
    case()
    look()
    assert(#asks==0)
end
-- Twelve Rushers: 8 requests a look, those that wait longest first.
do
    local g=fresh(2,12)
    foes(g)
    look()
    assert(#asks==8)
    now=now+1.6 look()
    assert(#asks==16)
    local seen={}
    for i=1,12 do assert(not seen[asks[i].guid]) seen[asks[i].guid]=true end
end
-- Frost at the screen's edge: on once, off once, off at the run's end.
do
    local g=fresh(2,1)
    local edge={}
    env.hz.frost=function(on) edge[#edge+1]=on end
    foes(g,false,true)
    look() look()
    assert(#edge==1 and edge[1]==true)
    foes(g,false,false)
    look() look()
    assert(#edge==2 and edge[2]==false)
    foes(g,false,true)
    look()
    env.rlStrainClear()
    assert(#edge==4 and edge[4]==false and env.TA.frost==false)
end
-- hazards.lua's own H.frost: the slow's end fades the picture. sbo off (no timer fires from then on), an EVE who dies
-- and a clear in the middle of the fade take it off at once. EVE's death ends the poison pool too.
do
    local henv=setmetatable({},{__index=_G})
    henv._G=henv
    henv.FName=function(n) return n end
    henv.FindFirstOf=function() return {} end
    henv.ExecuteInGameThread=function(g) g() end
    henv.ExecuteWithDelay=env.ExecuteWithDelay
    henv.Key,henv.ModifierKey,henv.RegisterKeyBind={},{},function() end
    local picture
    local widget={IsValid=function() return true end}
    widget.__index=widget
    widget.GetAddress=function(self) return tostring(self) end
    widget.GetRenderOpacity=function(self) return self.opacity end
    widget.SetRenderOpacity=function(self,o) self.opacity=o end
    widget.AddChildToCanvas=function() return setmetatable({},widget) end
    widget.ImportFileAsTexture2D=widget.AddChildToCanvas
    for _,name in ipairs({'SetVisibility','AddToViewport','SetAnchors','SetOffsets','SetBrushFromTexture',
        'SetColorAndOpacity'}) do widget[name]=function() end end
    henv.StaticFindObject=function() return setmetatable({},widget) end
    henv.StaticConstructObject=function(_,_,name)
        local w=setmetatable({},widget)
        if name=='RL_HzOv_frost' then picture=w end
        return w
    end
    local H=assert(loadfile('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/hazards.lua','t',henv))()
    H.init({log=env.log,try=env.try,valid=env.valid,safe=env.safe,dir='.'})
    env.hz.frost=H.frost
    env.hz.stop=H.stop
    for _,name in ipairs({'rlQuiesce','rlMusicEvent','rlSboResult'}) do env[name]=function() end end
    env.WAVES_TO_WIN=20
    assert(load(fn('rlRunFailed'),'rlRunFailed','t',env))()
    local function frozen()
        local g=fresh(2,1)
        foes(g,false,true)
        look()
        run(now+1)
        assert(math.abs(picture.opacity-0.8)<1e-9)
        return g
    end
    foes(frozen(),false,false)
    look()
    assert(picture.opacity>0,'the end of the slow does not fade')
    run(now+1)
    assert(picture.opacity==0)
    frozen()
    timers={}
    env.rlStrainClear()
    assert(picture.opacity==0 and #timers==0,'the ice stays without timers')
    foes(frozen(),false,false)
    look()
    timers={}
    env.rlStrainClear()
    assert(picture.opacity==0 and #timers==0,'the ice stays half faded')
    frozen()
    env.rlStrainPool({X=0,Y=0,Z=0})
    env.rlRunFailed('death screen')
    assert(picture.opacity==0 and env.TA.frost==false and #env.TA.pools==0 and #stopped==1,'an effect outlives EVE')
    run(now+5)
    assert(picture.opacity==0 and #rows==0)
    env.hz.frost,env.hz.stop=nil,nil
end
-- Red: at half health one roar, then both rows. Healed, it stays enraged and does not roar again.
do
    local jolts,played={},{}
    env.hz.shakeCam=function(k) jolts[#jolts+1]=k end
    env.StaticFindObject=function() return {PlaySound2D=function(_,_,cue) played[#played+1]=cue end} end
    local g=fresh(3,1)
    held[env.RL_STRAIN_FX.roar[1]],held[env.RL_STRAIN_FX.roarSound[1]]=true,'cue'
    foes(g)
    look()
    assert(#asks==0 and #fx==0,'enraged above half health')
    env.TA.next[g[1].addr]=now+9
    foes(g,true)
    look()
    assert(#fx==1 and fx[1].path==env.RL_STRAIN_FX.roar[1] and #jolts==1 and #played==1 and played[1]=='cue')
    assert(#asks==2 and asks[1].id==9104003 and asks[2].id==9104007 and env.TA.next[g[1].addr]==nil)
    foes(g)
    now=now+1.6 look()
    assert(#asks==4 and #fx==1 and #played==1)
    -- another enemy takes the address
    env.rlStrainForget(g[1].addr)
    foes(g)
    now=now+1.6 look()
    assert(#asks==4)
end
-- A Brute's stomp: 5 % each 6 to 9 s, 10 % each 3 to 4 s once enraged. No Rusher is moved any more.
do
    for line in s:gmatch('\n(RL_STOMP_S, [^\n]+)') do assert(load(line,'stomp','t',env))() end
    env.rlStillFor=function() return 0 end
    env.taProbeTags=function() end
    env.taSfx=function() end
    env.hz.shakeCam=function() end
    local tick=assert(load(fn('taTick','local function ')..'\nreturn taTick','taTick','t',env))()
    for _,k in ipairs({{false,'RL_HZ_E_Hurt05',6,9},{true,'RL_HZ_E_Hurt10',3,4}}) do
        local g=fresh(3,1)
        env.TA.next={[g[1].addr]=now}
        env.TA.rage[g[1].addr]=k[1] or nil
        -- seen on the ground, by an effect kept in memory. With none kept nothing is searched for in the fight.
        held[env.RL_STRAIN_FX.stomp[1]]=k[1] or nil
        tick()
        assert(#rows==1 and rows[1].row==k[2])
        assert(#fx==(k[1] and 1 or 0),'stomp effects: '..#fx)
        if fx[1] then assert(fx[1].path==env.RL_STRAIN_FX.stomp[1] and fx[1].at.Z==g[1].at.Z-90) end
        local gap=env.TA.next[g[1].addr]-now
        assert(gap>=k[3] and gap<=k[4],gap)
    end
    local g=fresh(2,1)
    g[1].at.X=2000
    env.TA.next={[g[1].addr]=now}
    env.rlWarpToEve=function() error('a Rusher leapt') end
    foes(g)
    tick()
    assert(#asks==1 and #rows==0)
end
-- Yellow. Swarmers 1 to 12 m from a Juggernaut get both rows, at most six of them. Never one out of reach, a boss or
-- another Juggernaut.
do
    local tint={}
    env.rlTint={apply=function(c,_,col) tint[c]=col end,reset=function(c) tint[c]='reset' end}
    local function count(guid) local n=0 for _,r in ipairs(asks) do if r.guid==guid then n=n+1 end end return n end
    local function start(n)
        tint={}
        local g=fresh(1,n)
        held[env.RL_STRAIN_FX.link[1]]=true
        foes(g)
        env.lastTier[g[1].addr]=5
        return g
    end
    local g=start(5)
    g[1].downed,g[2].downed=true,true   -- both in full battle
    g[3].at.X=500+1201          -- g[1] stands at 1 m, g[5] at 5 m
    env.bossBodies[g[4].addr]=true
    env.lastTier[g[5].addr]=5   -- two Juggernauts in reach of g[2]: one renewal
    look()
    assert(#asks==2 and asks[1].guid==2 and asks[1].id==9104004 and asks[2].id==9104005,'asks '..#asks)
    assert(math.abs(tint[g[2]][1]-0.55)<1e-9 and math.abs(tint[g[2]][2]-0.85)<1e-9 and not tint[g[1]] and not tint[g[3]])
    -- One beam, from the nearer Juggernaut to g[2]. Both ends follow each frame.
    assert(#fx==1 and fx[1].path==env.RL_STRAIN_FX.link[1] and fx[1].scale==0.3,'beams '..#fx)
    assert(fx[1].at==g[1].at and fx[1].to==g[2].at)
    g[1].at,g[2].at={X=150,Y=0,Z=90},{X=250,Y=0,Z=90}
    env.rlStrainLinks()
    assert(fx[1].at==g[1].at and fx[1].to==g[2].at)
    look()
    assert(#asks==2 and #fx==1)
    fx[1].gone=true look()
    assert(#fx==2,'SB ended the beam: a new one')
    now=now+1.6 look()
    assert(count(2)==4)
    -- it takes its strain only now: gold again
    env.lastTier[g[2].addr],tint[g[2]]=3,nil
    look()
    assert(tint[g[2]] and math.abs(tint[g[2]][1]-1)<1e-9)
    -- both Juggernauts die: no more renewals, no beam, its own colour back
    local before=#asks
    g[1].dead,g[5].dead=true,true
    now=now+3 look()
    run(now+1)
    assert(#asks==before and fx[2].off and next(env.RL_LINKS)==nil and tint[g[2]]==env.TIERS[3].color and next(env.TA.guard)==nil)
    -- an enemy with no strain is reset
    g=start(2)
    env.lastTier[g[2].addr]=nil
    look()
    env.rlVictory=true
    look()
    assert(tint[g[2]]=='reset' and count(2)==2)
    -- more in reach: the same six keep the shield
    g=start(7)
    look()
    local first={}
    for a in pairs(env.TA.guard) do first[#first+1]=a end
    assert(#first==6)
    for i=1,40 do
        local c=body(300)
        env.rlRegistry[c.addr],env.RL_SBO_FOES().foes[c.addr]=c,{guid=100+i}
    end
    look()
    for _,a in ipairs(first) do assert(env.TA.guard[a],'the shield jumps') end
    local n=0
    for _ in pairs(env.TA.guard) do n=n+1 end
    assert(n==6,'protected '..n)
    -- a reused body is forgotten without a tint
    tint={}
    local beam=env.RL_LINKS[first[1]].fx
    env.rlStrainForget(first[1])
    assert(env.TA.guard[first[1]]==nil and next(tint)==nil and beam.off)
    -- sbo off gives the protected bodies their own look back; a map load or a run's end takes the bodies anyway
    for _,off in ipairs({false,true}) do
        g=start(2)
        env.lastTier[g[2].addr]=3
        look()
        assert(env.TA.guard[g[2].addr])
        tint={}
        local last=fx[#fx]
        env.rlStrainClear(off)
        assert(last.off and next(env.RL_LINKS)==nil)
        assert(tint[g[2]]==(off and env.TIERS[3].color or nil) and next(env.TA.guard)==nil)
    end
end
-- Purple: one Splitter in five leaves two copies of its own kind. Each is found by class and place, loses two thirds of
-- its health once while hidden, joins the wave and never splits.
do
    local made,swarm,held_,shown,looks,ends,orders
    local kind='CH_M_NA_05_Blueprint_C'
    env.className=function(c) return c.class or kind end
    env.FName=function(n) return n end
    env.bossDef=function(c) return c.boss end
    env.rlShownInArena=function(c) return c.inArena==true end
    local pc={ServerRequest_CreateActor=function(_,...)
        assert(select('#',...)==10,'the request takes 10 values')
        if env.refuse then error('refused') end
        made[#made+1]={...}
    end}
    env.rlGetPC=function() return pc end
    local effect={apply=function(p,guid,id) assert(p==pc) asks[#asks+1]={guid=guid,id=id,at=now} end}
    local before=env.require
    env.require=function(name) if name=='core.effect' then return effect end return before(name) end
    env.taSplit=function(c) swarm[#swarm+1]=c end
    env.rlHideHold=function(c) held_[c]=true end
    env.rlHideHas=function(c) return held_[c]==true end
    env.rlHideReveal=function(c) if held_[c] then held_[c]=nil shown[c]=now return true end end
    env.rlHideOnSight=nil
    env.resetLook=function(c) env.rlStrainForget(c.addr) end
    env.applyTier=function(c,t,scale) looks[c]={t=t,scale=scale} end
    env.rlAggro=function() end
    env.rlAggroOrder=function(why) orders[#orders+1]=why end
    env.rlForceKill=function(c,_,inRun) assert(inRun==true) ends[#ends+1]=c end
    env.taSfx=function() end
    env.hz.warnFx=function() end
    local tick=assert(load(fn('taTick','local function ')..'\nreturn taTick','taTick','t',env))()
    local roll=0
    env.math=setmetatable({random=function() return roll end},{__index=math})
    -- guid: its number in the native line. A dead body is not in it.
    local function see(list)
        local t={}
        for _,c in ipairs(list) do if not c.dead and c.guid then t[c.addr]={guid=c.guid,char=c.char or 985040102,low=c.low==true} end end
        env.RL_SBO_FOES=function() return {frost=false,foes=t} end
    end
    local function start()
        made,swarm,held_,shown,looks,ends,orders={}, {}, {}, {}, {}, {}, {}
        local g=fresh(4,2)
        env.TA.copy,env.TA.noCopies,env.TA.copyAt={}, nil, nil
        env.rlPickedAt,env.rlWaveBodies,env.rlWaveSet,env.rlWaveCarryN={}, {g[1],g[2]}, {}, 0
        env.rlSpawnAskedAt,env.refuse,roll=nil,nil,0.19
        for i,c in ipairs(g) do c.guid=i end
        see(g)
        tick()
        return g
    end
    local function die(g) g[1].dead=true see(g) now=now+0.4 tick() end
    local function come(x,guid)
        local c=body(x) c.guid=guid
        env.rlRegistry[c.addr]=c
        return c
    end
    -- 0.21 does not split. A downed one, a pooled one, a boss and SP's own kill neither.
    local g=start() roll=0.21 die(g)
    assert(#made==0 and #swarm==0 and logs[#logs]:find('died without splitting',1,true))
    g=start() g[1].downed=true tick() assert(#made==0,'a downed one splits')
    g=start() g[1].pooled=true tick() g[1].dead=true tick() assert(#made==0)
    g=start() g[1].boss=true die(g) assert(#made==0)
    g=start() env.bossBodies[g[1].addr]=true die(g) assert(#made==0)
    g=start() env.rlCleanUpAt=now die(g) assert(#made==0)
    g=start() env.rlVictory=true die(g) assert(#made==0)
    -- 0.19 asks for two of its own ID, 1.5 m to each side of where it last stood on the ground.
    g=start()
    g[1].flung,g[1].at=true,{X=100,Y=0,Z=900}
    tick() die(g)
    assert(#made==2 and #swarm==0 and made[1][1]==985040102 and made[2][1]==985040102)
    assert(made[1][2].Z==90 and math.abs(made[1][2].X-100)<1e-6 and math.abs(made[1][2].Y-150)<1e-6 and math.abs(made[2][2].Y+150)<1e-6)
    assert(made[1][3].Yaw==0 and made[1][4]==false and made[1][5]==true and made[1][6]==0 and made[1][7]==0
        and made[1][8]==0 and made[1][9]=='None' and made[1][10]==false)
    assert(env.rlSpawnAskedAt==now and env.rlSplitIncoming(now)==true)
    tick() assert(#made==2,'one death, one split')
    -- It leaves the split rows' own children alone.
    assert(env.rlSplitPending(true)==false)
    -- Not the corpse, one that stood there before, another class, one 6 m away or a boss.
    local far,other,boss=come(701,11),come(100,12),come(100,13)
    other.class,boss.boss='CH_M_NA_03_Blueprint_C',true
    tick()
    assert(next(env.TA.copy)==nil and #env.rlWaveBodies==2)
    env.rlRegistry[far.addr],env.rlRegistry[other.addr],env.rlRegistry[boss.addr]=nil,nil,nil
    -- Two come. A third is an ordinary enemy.
    local a,b=come(100),come(120)
    see({g[2]}) tick()
    local third=come(110,9)
    tick()
    assert(env.rlStrainIsCopy(a.addr) and env.rlStrainIsCopy(b.addr) and not env.rlStrainIsCopy(third.addr))
    assert(held_[a] and held_[b] and not looks[a] and env.lastTier[a.addr]==4)
    assert(#env.rlWaveBodies==4 and env.rlWaveSet[a.addr] and env.rlWaveCarryN==2 and env.rlPickedAt[a.addr]==now)
    assert(env.rlSplitIncoming(now)==false and #asks==0)
    -- The health: once the native part lists it, one row. Shown once it reads half or less.
    a.guid,b.guid=21,22
    see({g[2],a,b}) now=now+0.4 tick()
    assert(#asks==2 and asks[1].id==9104006 and asks[2].id==9104006 and held_[a])
    now=now+0.9 tick()
    assert(#asks==2,'a second hit before the answer')
    assert(looks[a].t==4 and looks[a].scale==0.75 and looks[b].scale==0.75)
    a.low=true see({g[2],a,b}) now=now+0.1 tick()
    assert(shown[a]==now and held_[b] and #asks==2 and orders[1]=='reveal')
    -- No answer: asked again after 1.5 s, shown after 2 s, three tries at most.
    now=now+0.5 tick()
    assert(#asks==3 and asks[3].guid==22)
    now=now+0.2 tick()
    assert(shown[b]==now)
    for _=1,9 do now=now+0.8 tick() end
    assert(#asks==4,'tries '..#asks)
    -- A copy's death never rolls, also when the corpse stays.
    made={} a.dead=true tick() tick()
    assert(#made==0)
    -- Its body goes back to the pool. The next enemy in it may split.
    a.pooled=true tick()
    assert(not env.rlStrainIsCopy(a.addr))
    a.dead,a.pooled,a.low=nil,nil,nil see({a}) tick() a.dead=true tick()
    assert(#made==2)
    -- A reused address loses the flag with its look.
    env.rlStrainForget(b.addr)
    assert(not env.rlStrainIsCopy(b.addr))
    -- An answer before 0.6 s: it shows only once it is small. One that died meanwhile gets no look.
    g=start() die(g) a=come(100,21) b=come(120,22) tick() see({g[2],a,b}) now=now+0.1 tick()
    a.low,b.dead=true,true see({g[2],a}) now=now+0.3 tick()
    assert(#asks==2 and not looks[a] and held_[a] and not shown[a],'shown before it is small')
    now=now+0.25 tick()
    assert(looks[a].scale==0.75 and shown[a]==now and not looks[b] and #asks==2)
    -- Several players: the third waits 1 s for the raise of its health.
    g=start() env.rlCoop={status={members=2}} die(g) a=come(100,21) tick() see({g[2],a})
    now=now+0.9 tick() assert(#asks==0,'the third comes before the raise')
    now=now+0.15 tick() assert(#asks==1 and held_[a])
    g=start() env.rlCoop.status.members=1 die(g) a=come(100,21) tick() see({g[2],a})
    now=now+0.1 tick() assert(#asks==1)
    env.rlCoop=nil
    -- No shield before the health is settled.
    g=start() die(g)
    a=come(100,21) env.lastTier[g[2].addr]=5 tick() see({g[2],a}) now=now+0.1 tick()
    assert(not env.TA.guard[a.addr])
    a.low=true see({g[2],a}) now=now+0.7 tick() now=now+0.1 tick()
    assert(env.TA.guard[a.addr])
    -- SP takes every enemy out: SB's own death row by GUID, without one the engine's damage. Not on a dead one.
    b=come(120) tick() asks={}
    env.rlStrainCopiesEnd()
    assert(#asks==1 and asks[1].guid==21 and asks[1].id==240 and #ends==1 and ends[1]==b)
    a.dead,b.dead=true,true env.rlStrainCopiesEnd()
    assert(#asks==1 and #ends==1)
    -- A win while one is on its way: it goes as it comes.
    g=start() die(g) env.rlVictory=true
    a=come(100,21) tick() see({a}) tick()
    assert(#ends==1 and ends[1]==a and asks[1].id==240,'a copy outlives the win')
    -- A pause does not use the 8 s up. Without any arrival the rest of the run gets the Swarmers.
    g=start() die(g)
    now=now+60 tick()
    assert(env.rlSplitIncoming(now)==true and not env.TA.noCopies)
    for _=1,20 do now=now+0.4 tick() end
    assert(env.TA.noCopies and env.rlSplitIncoming(now)==false)
    g[2].dead=true see({}) tick()
    assert(#swarm==1 and swarm[1]==g[2] and #made==2)
    -- No ID, no controller, a refused request: the Swarmers.
    g=start() env.RL_SBO_FOES=nil env.TA.self[g[1].addr].char=nil g[1].dead=true tick() assert(#swarm==1 and #made==0)
    g=start() env.rlGetPC=function() end die(g) assert(#swarm==1 and #made==0) env.rlGetPC=function() return pc end
    g=start() env.refuse=true die(g) assert(#swarm==1 and #env.TA.pending==0)
    -- The wave count: a copy is neither a new wave body nor a sign that the wave is still up. No hazard changes it.
    g=start() die(g) a=come(100,21) tick()
    for _,name in ipairs({'rlHzTierUp','rlNativeBatchTarget','rlNativeCountable'}) do assert(load(fn(name),name,'t',env))() end
    now=now+0.7 tick()
    env.rlHzTierUp(a)
    assert(env.lastTier[a.addr]==4 and looks[a].scale==0.75)
    env.WAVES_TO_WIN,env.rlWaveCountedAt,env.RL_NATIVE_CLEARED=20,now-20,{}
    env.rlIsBossWave=function() return false end
    env.rlAliveWaveBodies=function() return {g[2],a} end
    assert(env.rlNativeBatchTarget(4,nil,false)==5,'a copy hides a missed notice')
    env.rlAliveWaveBodies=function() return {g[2],body(1)} end
    assert(env.rlNativeBatchTarget(4,nil,false)==nil)
    env.rlIsMobBody,env.dist3d,env.ARENA_RADIUS_M=function() return true end,function() return 1 end,40
    a.InteractionState,third.InteractionState,env.rlWaveSet=0,0,{}
    assert(env.rlNativeCountable(third)==true and env.rlNativeCountable(a)==false)
    env.require,env.math=before,nil
end
-- A copy in a body SP had retired: SP's own rlHid brings it back in the call that finds it. The game crashed after a move
-- in that same call, so the size and the move that goes with it come 0.6 s later.
do
    local g=fresh(4,1)
    local c,moves=g[1],{}
    local was={rlHid=env.rlHid,applyTier=env.applyTier,resetLook=env.resetLook}
    env.TIERS={[4]={scale=1.15,speed=1.65}}
    for _,name in ipairs({'rlHid','rlUnretireBody','rlMoveActor'}) do assert(load(fn(name),name,'t',env))() end
    for _,name in ipairs({'resetLook','applyTier'}) do
        env[name]=assert(load(fn(name,'local function ')..'\nreturn '..name,name,'t',env))()
    end
    env.rlCrumb,env.rlSetMobSpeed,env.rlResetMobSpeed=function() end,function() end,function() end
    env.rlRetired,env.rlRetiredPooled,env.rlRetiredLoc,env.rlUnretiredAt={[c.addr]=true},{[c.addr]=true}, {}, {}
    env.TA.copy,env.TA.copyAt,env.rlPickedAt,env.rlWaveBodies,env.rlWaveSet={}, nil, {}, {}, {}
    env.className=function() return 'CH_M_NA_05_Blueprint_C' end
    c.IsValid=function() return true end
    c.SetActorHiddenInGame,c.SetActorEnableCollision,c.SetActorScale3D=function() end,function() end,function() end
    c.K2_TeleportTo=function() moves[#moves+1]=now return true end
    env.TA.pending={{copy=true,class='CH_M_NA_05_Blueprint_C',loc=c.at,need=1,untilT=now+8,old={}}}
    env.rlStrainCopyTick(now)
    assert(env.rlUnretiredAt[c.addr]==now and env.rlStrainIsCopy(c.addr) and #moves==0,'moved as it came back')
    now=now+0.4 env.rlStrainCopyTick(now)
    assert(#moves==0)
    now=now+0.4 env.rlStrainCopyTick(now)
    now=now+0.4 env.rlStrainCopyTick(now)
    assert(#moves==1 and math.abs(moves[1]-100.8)<1e-6,'one move, once the body had its time')
    for k,v in pairs(was) do env[k]=v end
end
-- The copies' wiring: the batch asks before anything else counts, a new body is hidden at first sight, SP's kill-all and
-- the last straggler reach them, a map load forgets them.
do
    local add=s:match('\n    local function add%(c, why%).-\n    end\n')
    local mine=assert(add:find('if rlStrainIsCopy(a) or rlStrainCopyClaim(c) then',1,true))
    assert(mine<add:find('spawnWaveOf(c)',1,true) and add:find('if why == "new" then rlSplitArrivals',mine,true))
    assert(fn('rlHideOnSight'):find('not onSpawnPoint(c) and not rlStrainCopyJob(c)',1,true))
    assert(fn('runZoneEvent','local function '):find('safe("strain copies end", rlStrainCopiesEnd)',1,true))
    local _,n=fn('rlStallTick'):gsub('if copy then rlStrainCopyEnd%(a%)','')
    assert(n==2 and fn('rlStallTick'):find('and S.last.skill and not copy then',1,true))
    assert(fn('rlForgetBodies'):find('TA.copy, TA.pending = {}, {}',1,true))
    assert(fn('rlTierAbilitiesStart'):find('TA.pending, TA.noCopies, TA.copyAt = {}, {}, {}, {}, nil, nil',1,true))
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
    assert(h:read('a'):match('legacy%.halt=function.-\n    end\n'):find("'rlStrainClear'"..'.-pcall%(s,true%)'),'sbo off leaves the pools')
    h:close()
end

-- The roster names each strain's trait in the player's language.
do
    local T=require('ui.text')
    assert(#T.en.splegacy.strains==6)
    assert(T.en.splegacy.strains[4]=='Can split into two smaller copies of itself')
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
