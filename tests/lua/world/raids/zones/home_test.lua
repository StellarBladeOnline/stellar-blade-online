-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/home.lua: a boss over 150 m from its spot for 5 s goes back to it, again after 3 s when refused; a
-- near one, one that comes back by itself and another fight's at the same address stay where they are.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Home=require('world.raids.zones.home')
local now,logs=100,{}
local function actor(x,y,z)
    return {at={X=x,Y=y,Z=z},moves=0,K2_GetActorLocation=function(self) return self.at end,
        K2_TeleportTo=function(self,to)
            if self.stuck then return false end
            self.at,self.moves={X=to.X,Y=to.Y,Z=to.Z},self.moves+1
            return true
        end}
end
local h=Home.new({U={valid=function(a) return a and not a.gone and a or nil end},clock=function() return now end,
    log=function(m) logs[#logs+1]=m end})
local boss=actor(14143,12977,58)
local list={{address=1,actor=boss}}
local function run(s) for _=1,s*4 do now=now+0.25 h.tick(list) end end
run(1)
boss.at={X=14143+14900,Y=12977,Z=9000}; run(20); assert(boss.moves==0) -- 149 m, high up
boss.at={X=-51055,Y=-38031,Z=-2577}; run(4); assert(boss.moves==0)
boss.at={X=14143,Y=12977,Z=58}; run(2) -- back by itself: the 5 s start again
boss.at={X=-51055,Y=-38031,Z=-2577}; run(5); assert(boss.moves==0)
run(0.5); assert(boss.moves==1 and boss.at.X==14143 and boss.at.Y==12977 and boss.at.Z==208)
assert(#logs==1 and logs[1]=='raid zone: the boss strayed 827 m: put back at its spot',logs[1])
boss.at={X=-51055,Y=-38031,Z=-2577}; boss.stuck=true; run(5.5); assert(boss.moves==1 and #logs==2)
assert(logs[2]=='raid zone: the boss strayed 827 m: the game refused to put it back')
run(2); assert(#logs==2); boss.stuck=false; run(1); assert(boss.moves==2)
-- nobody listed for a while, then another fight at that address far away: its own spot
local none=list; list={}; run(3); list=none; boss.at={X=0,Y=90000,Z=0}; run(20); assert(boss.moves==2)
boss.gone=true; boss.at={X=0,Y=0,Z=0}; run(20); assert(boss.moves==2)
print('home_test ok')
