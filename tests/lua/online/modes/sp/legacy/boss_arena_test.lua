-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: the boss watchdog never starts a boss phase again while a live enemy the player can
-- see stands in the arena. It never re-picks a boss in that time either. Match 12-07: the game set its pool flag on
-- wave 19's live CH_M_NA_46, SP counted the arena as empty and Abaddon came next to it. A second boss while THE boss
-- lives is taken out.
-- The wait is bounded (rlHolderBound): a holder out of battle is brought next to Eve at 45 s and parked at 90 s.
-- A holder in battle fights, even when it stands still. It is never moved or parked.
-- main.lua runs only in game, so this test loads the functions it needs from the source with fake bodies.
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
env.ARENA={X=0,Y=0,Z=0}
env.ARENA_RADIUS_M=80
env.try=function(g) local ok,v=pcall(g) if ok then return v end end
env.valid=function(o) return o~=nil and o.ok~=false end
env.className=function(o) return o.cls end
env.dist3d=function(a,b) return math.sqrt((a.X-b.X)^2+(a.Y-b.Y)^2+(a.Z-b.Z)^2)/100 end
env.isEnemyClass=function(n) return n:find('^CH_M_')~=nil end
env.rlIsDeadNow=function(c) return c.dead==true end
env.rlRetired={}
env.rlHid=function(c) return c.bCharacterHiddenInGame==true or env.rlRetired[c.addr]==true end
env.log=function(l) logs[#logs+1]=l end
env.rlMoveActor=function(c) c.moved=true end
local game={}
env.FindAllOf=function() return game end
assert(load(assert(s:match('\n(RL_HOLD_BRING_S, RL_HOLD_PARK_S = [^\n]+)')),'hold','t',env))()
local now=0
env.os=setmetatable({clock=function() return now end},{__index=os})
local warps,aggros={},0
env.rlWarpToEve=function(c,to,yaw,tag) warps[#warps+1]={c=c,tag=tag} c.at={X=to.X,Y=to.Y,Z=to.Z} return true end
env.rlAggro=function() aggros=aggros+1 end
env.getPawn=function() return {K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end} end
local still={}
env.rlStillFor=function(c) return still[c] or 0 end
for _,name in ipairs({'rlShownInArena','rlArenaHolders','rlAliveWaveBodies','rlBossDouble','rlHolderNote','rlParkBody',
    'rlHolderBound'}) do
    assert(load(fn(name),name,'t',env))()
end

local function body(t)
    t.addr=t.addr or tostring(t)
    t.InteractionState=t.InteractionState or 0
    t.GetAddress=function(self) return self.addr end
    t.K2_GetActorLocation=function(self) return self.at or {X=0,Y=0,Z=0} end
    t.IsBattle=function(self) return self.battle~=false end
    t.SetActorHiddenInGame=function(self,v) self.bHidden=v end
    t.SetActorEnableCollision=function() end
    return t
end

-- the 19:06:20 body: pool flag set by the game, still shown, alive, in the arena
local na46=body{cls='CH_M_NA_46_BluePrint_C',bCharacterHiddenInGame=true,bHidden=false}
env.rlWaveBodies={na46}
assert(#env.rlAliveWaveBodies()==1,'a live body the player sees counts as alive even with the pool flag')
-- a body SP retired and hid stays out
local hid=body{cls='CH_M_NA_03_C',bHidden=true}
env.rlRetired[hid.addr]=true
env.rlWaveBodies={hid}
assert(#env.rlAliveWaveBodies()==0,'a retired hidden body is not alive')
-- a really pooled body (pool flag and hidden) stays out
env.rlWaveBodies={body{cls='CH_M_NA_03_C',bCharacterHiddenInGame=true,bHidden=true}}
assert(#env.rlAliveWaveBodies()==0,'a pooled hidden body is not alive')

-- rlArenaHolders: the game's list, not only SP's registry
env.rlRegistry={}
game={na46}
assert(env.rlArenaHolders()==na46,'the game list body holds the arena')
game={body{cls='CH_M_NA_46_C',bHidden=true}, body{cls='CH_M_NA_46_C',bHidden=false,dead=true},
      body{cls='CH_M_NA_46_C',bHidden=false,at={X=1e6,Y=0,Z=0}}, body{cls='CH_P_EVE_C',bHidden=false},
      body{cls='CH_M_NA_14_Tentacle_C',bHidden=false}}
assert(env.rlArenaHolders()==nil,'hidden, dead, far, non-enemy and stray tentacles do not hold the arena')
env.rlRegistry={x=na46}; game={}
assert(env.rlArenaHolders()==na46,'the registry is read first')
assert(not fn('rlArenaHolders'):find('rlHid',1,true),'rlArenaHolders does not read the pool flag through rlHid')

-- never two bosses
local gigas=body{cls='CH_M_NA_05_Blueprint_C',bHidden=false}
local abaddon=body{cls='CH_M_NA_39_Blueprint_C',bHidden=false}
local B={match={'^CH_M_NA_39_Blueprint'},oldMatch={'^CH_M_NA_05_Blueprint'}}
env.rlBossActor=abaddon
assert(env.rlBossDouble(gigas,B)==true and gigas.bHidden==true and env.rlRetired[gigas.addr],'a late old-pick boss is taken out')
assert(logs[#logs]:find('BOSS DOUBLE',1,true),'BOSS DOUBLE is logged')
assert(env.rlBossDouble(body{cls='CH_M_NA_39_Blueprint_C'},B)==false,'a second body of the same class stays (Royal Guard Pair)')
assert(env.rlBossDouble(body{cls='CH_M_NA_10_C'},B)==false,'an escort stays')
abaddon.dead=true
assert(env.rlBossDouble(body{cls='CH_M_NA_05_Blueprint_C'},B)==false,'after THE boss died a new boss is not taken out')

-- the park move goes through the real rlMoveActor and rlEnemyMoveBlocked: bossDef matches a boss body and the boss
-- refusal must let the park's tags through, or the double stays in the arena with its AI running
do
    local real=setmetatable({},{__index=env})
    real.AUTOTEST=false
    real.bossDef=function(c) return c.cls:find('^CH_M_NA_05_Blueprint') and B or nil end
    real.rlIsDowned=function() return false end
    real.rlCrumb=function() end
    real.rlRetired={}
    for _,name in ipairs({'rlEnemyMoveBlocked','rlMoveActor','rlParkBody','rlBossDouble'}) do
        assert(load(fn(name),name,'t',real))()
    end
    local function teleportable(t)
        t=body(t)
        t.IsValid=function() return true end
        t.K2_GetActorRotation=function() return {Yaw=0} end
        t.K2_TeleportTo=function(self,loc) self.at=loc return self.stuck~=true end
        return t
    end
    abaddon.dead=nil
    real.rlBossActor=abaddon
    local late=teleportable{cls='CH_M_NA_05_Blueprint_C',bHidden=false,at={X=500,Y=0,Z=0}}
    assert(real.bossDef(late)==B and real.rlEnemyMoveBlocked(late,'some move')==true,'a boss body is refused other moves')
    assert(real.rlBossDouble(late,B)==true and late.at.X==0 and late.bHidden==true and real.rlRetired[late.addr],
        'BOSS DOUBLE moves the late boss body out')
    assert(logs[#logs]:find('moved out',1,true),'the move is logged')
    local stuck=teleportable{cls='CH_M_NA_05_Blueprint_C',bHidden=false,stuck=true}
    assert(real.rlBossDouble(stuck,B)==true and stuck.bHidden==true,'a body that does not move is still hidden')
    assert(not logs[#logs]:find('moved out',1,true),'a failed move is not logged as moved out')
    local holder=teleportable{cls='CH_M_NA_05_Blueprint_C',bHidden=false,battle=false,at={X=700,Y=0,Z=0}}
    now=0; local hst={}
    assert(load(fn('rlHolderBound'),'rlHolderBound','t',real))()
    real.rlHolderBound(holder,hst); now=env.RL_HOLD_PARK_S
    assert(real.rlHolderBound(holder,hst)==false and holder.at.X==0,'a boss body that holds the arena is moved out when parked')
    assert(logs[#logs]:find('moved out',1,true),'the holder move is logged')

    -- a second boss body is taken out before its batch is counted: a double alone leaves an empty batch, so handleBatch
    -- returns before the wave counter, the splash, the tentacle sweep and rlWaveBodies
    assert(load(fn('rlDropBossDoubles'),'rlDropBossDoubles','t',real))()
    real.rlBoss={def=B}
    local double=teleportable{cls='CH_M_NA_05_Blueprint_C',bHidden=false}
    local mob=teleportable{cls='CH_M_NA_10_C',bHidden=false}
    local kept=real.rlDropBossDoubles({double})
    assert(#kept==0 and real.rlRetired[double.addr],'a double alone leaves an empty batch')
    kept=real.rlDropBossDoubles({mob,teleportable{cls='CH_M_NA_05_Blueprint_C',bHidden=false}})
    assert(#kept==1 and kept[1]==mob,'the other bodies of the batch stay')
    real.rlBoss=nil
    local first=teleportable{cls='CH_M_NA_05_Blueprint_C',bHidden=false}
    kept=real.rlDropBossDoubles({first})
    assert(#kept==1 and not real.rlRetired[first.addr],'with no boss up a boss body is the boss')
    local hbAt=assert(s:find('\nlocal function handleBatch()',1,true))
    local hb=s:sub(hbAt+1,assert(s:find('\nend\n',hbAt+1,true)))
    local drop=assert(hb:find('fresh = rlDropBossDoubles(fresh)',1,true),'handleBatch takes the doubles out')
    assert(drop<assert(hb:find('if #fresh == 0 then return end',1,true)),'before the empty batch return')
    assert(drop<assert(hb:find('wave = wave + 1',1,true)),'before the wave count')
    assert(not hb:find('rlBossDouble(',1,true),'no second double check after the count')
    abaddon.dead=true
end

-- the bound on the wait: a holder out of battle is brought at 45 s and parked at 90 s
env.rlRetired={}; env.rlRegistry={}
local idle=body{cls='CH_M_NA_46_BluePrint_C',bHidden=false,battle=false,at={X=3000,Y=0,Z=0}}
game={idle}; still[idle]=60
local st={}
now=100
assert(env.rlHolderBound(idle,st,{name='Abaddon'})==true and #warps==0,'no bring before 45 s')
now=144
assert(env.rlHolderBound(idle,st)==true and #warps==0,'no bring at 44 s')
now=145
assert(env.rlHolderBound(idle,st)==true and #warps==1 and warps[1].tag=='boss holder bring','brought at 45 s')
assert(aggros==1 and logs[#logs]:find('brought next to Eve',1,true),'pushed at Eve and logged')
now=180
assert(env.rlHolderBound(idle,st)==true and #warps==1,'brought once')
now=189
assert(env.rlHolderBound(idle,st)==true and not env.rlRetired[idle.addr],'not parked before 90 s')
now=190
assert(env.rlHolderBound(idle,st)==false,'parked at 90 s')
assert(env.rlRetired[idle.addr] and idle.bHidden==true and idle.moved,'the parked holder is hidden, moved out and retired')
assert(logs[#logs]:find('BOSS HOLDER',1,true) and logs[#logs]:find('parked',1,true),'the park is logged')
assert(env.rlArenaHolders()==nil,'a parked holder no longer holds the arena')
-- a holder in battle fights, even when it stands still: never moved or parked
for _,stillFor in ipairs({2,60}) do
    local fighter=body{cls='CH_M_NA_46_BluePrint_C',bHidden=false}
    st={}; now=0; still[fighter]=stillFor; warps={}
    for t=0,600,8 do now=t assert(env.rlHolderBound(fighter,st)==true) end
    assert(#warps==0 and not env.rlRetired[fighter.addr] and fighter.bHidden==false,'a holder in battle is left alone (still '..stillFor..' s)')
end
-- the hold clock counts only time out of battle
local back=body{cls='CH_M_NA_10_C',bHidden=false}
st={}; now=0; warps={}
for t=0,80,8 do now=t env.rlHolderBound(back,st) end
back.battle=false; now=88
assert(env.rlHolderBound(back,st)==true and #warps==0,'just out of battle: no bring')
now=88+45
assert(env.rlHolderBound(back,st)==true and #warps==1,'brought 45 s after it left battle')
-- the bring keeps rlWarpToEve's battle refusal: its tag is not the one rlWarpToEve lets through in battle
local wte=fn('rlWarpToEve')
assert(wte:find('tag ~= "verified inactive rescue" then return no("battle")',1,true),'rlWarpToEve lets only that tag through in battle')
assert(not fn('rlHolderBound'):find('verified inactive rescue',1,true),'the holder bring does not use that tag')
-- a new holder starts its own clock
local other=body{cls='CH_M_NA_03_C',bHidden=false,battle=false}
local calm=body{cls='CH_M_NA_10_C',bHidden=false,battle=false}
now=1000
st={}; env.rlHolderBound(calm,st); now=1080; env.rlHolderBound(other,st); now=1100
assert(env.rlHolderBound(other,st)==true,'the hold clock restarts with another holder')

-- the watchdog and the re-pick ask rlArenaHolders; the re-pick keeps the old pick's main pattern
local wd=s:sub(assert(s:find('local function watch()',1,true)),assert(s:find('\nfunction rlRepickBoss(',1,true)))
local retry=assert(wd:find('-> phase %s again',1,true))
local gate=assert(wd:find('rlArenaHolders()',1,true))
assert(gate<retry,'the retry comes after the arena check')
assert(wd:find('elseif alive == 0',1,true),'no retry while a holder stands')
local rp=assert(wd:find('rlRepickBoss(slot)',1,true))
assert(wd:sub(1,rp):find('BOSS RE-PICK: waiting',1,true),'the re-pick waits while a body stands')
local _,bounds=wd:gsub('rlHolderBound%(',''); assert(bounds==2,'the watchdog and the re-pick both bound their wait')
assert(wd:find('hold.at = hold.at + 8',1,true),'paused time does not count toward the hold')
local _,notes=s:gsub('still up %- defeat','')
assert(notes==1,'the boss delayed notice has one format ('..notes..' found)')
local _,calls=wd:gsub('delayed%(',''); assert(calls==2,'the holder and the wave bodies show the same notice')
assert(fn('rlRepickBoss'):find('oldMatch',1,true),'rlRepickBoss keeps the old pick')
print('online/modes/sp/legacy/boss_arena_test ok')
