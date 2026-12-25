-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: a boss of Omega starts on the fight floor. The stage builds it at its entrance, 51 m
-- out, where the Democrawler stood for 10 minutes on 2026-12-25. main.lua runs only in game, so this test loads the
-- functions it needs from the source with fake bodies.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a'):gsub('\r\n','\n')
f:close()
local function fn(name)
    local at=assert(s:find('\nfunction '..name..'(',1,true),name)
    local stop=assert(s:find('\nend\n',at+1,true),name..' end')
    return s:sub(at+1,stop+4)
end
local logs={}
local env=setmetatable({},{__index=_G})
env.ARENA={X=100,Y=-100,Z=220}
env.try=function(g) local ok,v=pcall(g) if ok then return v end end
env.valid=function(o) return o~=nil end
env.className=function(o) return o.cls end
env.isEnemyClass=function() return true end
env.bossDef=function(c,w) if c.boss and (w==nil or w==c.boss) then return {wave=c.boss} end end
env.rlIsDeadNow=function(c) return c.dead==true end
env.rlIsDowned=function() return false end
env.rlCrumb=function() end
env.log=function(l) logs[#logs+1]=l end
env.getPawn=function() return {K2_GetActorLocation=function() return {X=100,Y=-1000,Z=300} end} end
local now=100
env.os=setmetatable({clock=function() return now end},{__index=os})
for _,name in ipairs({'rlEnemyMoveBlocked','rlMoveActor','rlBossStart'}) do assert(load(fn(name),name,'t',env))() end
local nk=assert(s:match('RL_ARENAS%.nk = {.-bossAt = ({[^}]+})'),"Omega's boss spot")
env.rlArena={bossAt=load('return '..nk)()}
local function body(t)
    t.at=t.at or {X=-103,Y=5067,Z=-130}
    t.GetAddress=function(self) return self end
    t.IsValid=function() return true end
    t.K2_GetActorLocation=function(self) return self.at end
    t.K2_TeleportTo=function(self,to,rot)
        self.asked=(self.asked or 0)+1
        if self.tight and self.asked<2 then return false end
        self.at,self.yaw=to,rot.Yaw
        return true
    end
    return t
end
local function far(c) return math.sqrt((c.at.X-100)^2+(c.at.Y+100)^2)/100 end

-- The boss starts on the floor and faces EVE. An enemy of the batch that is no boss of this wave stays.
local crawler,mob,old=body({cls='CH_M_NA_22_Blueprint_C',boss=10}),body({cls='CH_M_NA_03'}),body({cls='CH_M_NA_05',boss=20})
assert(env.rlBossStart({crawler,mob,old},10)==true)
assert(far(crawler)<20 and math.abs(crawler.yaw+90)<1,'on the floor, facing EVE')
assert(not mob.asked and not old.asked and #logs==1 and logs[1]:find('fight floor'))
-- A pair stands side by side, not inside each other.
local a,b,c=body({cls='CH_NPC_Rael_A',boss=10}),body({cls='CH_NPC_Rael_B',boss=10}),body({cls='CH_NPC_Rael_C',boss=10})
env.rlBossStart({a,b,c},10)
assert(b.at.X-a.at.X==500 and c.at.X-a.at.X==-500 and far(b)<20 and far(c)<20)
-- A large one that does not fit gets a second try higher up.
local big=body({cls='CH_M_NA_54',boss=20,tight=true})
assert(env.rlBossStart({big},20) and big.asked==2 and far(big)<20)
-- One in the arena, a dead one and one just back from retirement stay where they are.
local near,dead,back=body({cls='CH_A',boss=10,at={X=100,Y=1500,Z=200}}),body({cls='CH_B',boss=10,dead=true}),body({cls='CH_C',boss=10})
env.rlUnretiredAt={[back]=now-1}
assert(env.rlBossStart({near,dead,back},10)==false and not near.asked and not dead.asked and not back.asked)
now=now+5
assert(env.rlBossStart({back}) and far(back)<20,'the nudge 5 s later brings it')
-- An arena without the spot keeps the stage's own.
env.rlArena={}
local own=body({cls='CH_D',boss=10})
assert(env.rlBossStart({own},10)==false and not own.asked)
-- The wave count places the boss before its puff and its camera are played.
local at=assert(s:find('rlBossStart(fresh, wave)',1,true))
assert(at<assert(s:find('hz.bossPuff(rlBossActor',at,true)),'before the entrance effects')
print('online/modes/sp/legacy/boss_start_test ok')
