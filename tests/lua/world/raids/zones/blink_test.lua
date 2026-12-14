-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/blink.lua: the first blink 3-7 s after the boss is seen, then every 5-8 s, 2.6 m behind EVE at the
-- boss's own height and facing her; a floor tentacle never; none without EVE; another fight waits anew.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Blink=require('world.raids.zones.blink')
local now,rnd,eve,logs
local function actor(x,y,z,class)
    return {at={X=x,Y=y,Z=z},moves=0,K2_GetActorLocation=function(self) return self.at end,
        GetActorForwardVector=function(self) return self.forward end,
        GetClass=function() return {GetFName=function() return {ToString=function() return class or 'X_C' end} end} end,
        K2_TeleportTo=function(self,to,rot)
            if self.stuck then return false end
            self.at,self.yaw,self.moves=to,rot.Yaw,self.moves+1
            return true
        end}
end
local function new()
    now,rnd,eve,logs=100,0.5,actor(0,0,0),{}
    eve.forward={X=1,Y=0,Z=0}
    return Blink.new({U={valid=function(a) return a and not a.gone and a or nil end},clock=function() return now end,
        eve=function() return eve end,random=function() return rnd end,log=function(m) logs[#logs+1]=m end})
end
local function run(b,list,s) for _=1,s*4 do now=now+0.25 b.tick(list) end end
local b=new()
local boss=actor(3000,0,40)
local list={{address=1,actor=boss}}
b.tick(list); run(b,list,4.75); assert(boss.moves==0)
run(b,list,0.25); assert(boss.moves==1 and boss.at.X==-260 and boss.at.Y==0 and boss.at.Z==40 and boss.yaw==0)
assert(logs[1]=='raid zone: the god spot boss blinks behind EVE')
run(b,list,6.25); assert(boss.moves==1); run(b,list,0.25); assert(boss.moves==2)
-- across: EVE faces +Y, the far end of the spread
rnd,eve.forward=1,{X=0,Y=1,Z=0}
run(b,list,8); assert(boss.moves==3 and boss.at.X==-70 and boss.at.Y==-260,boss.at.X..' '..boss.at.Y)
-- a break in the ticks (the next fight, a pause): the first wait again
rnd=0.5; now=now+60; b.tick(list); run(b,list,4.75); assert(boss.moves==3); run(b,list,0.25); assert(boss.moves==4)
-- a refused move, no EVE, an actor gone, a tentacle
boss.stuck=true; local n=#logs; run(b,list,20); assert(boss.moves==4 and #logs==n)
for _,case in ipairs({'noeve','gone','tentacle'}) do
    b=new()
    local a=actor(3000,0,0,case=='tentacle' and 'CH_M_NA_14_Tentacle_C' or nil)
    if case=='noeve' then eve=nil end
    a.gone=case=='gone'
    run(b,{{address=2,actor=a}},20); assert(a.moves==0,case)
end
print('blink_test ok')
