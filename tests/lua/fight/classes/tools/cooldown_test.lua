-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/cooldown.lua on a fake clock: the seconds left go down with the passes, not while the game is
-- paused; a late pass (a map load) counts for one second; 1 s between two tools; the seconds a tool still runs; reset.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Cooldown=require('fight.classes.tools.cooldown')
local now,paused,asked=1000,false,0
local c=Cooldown.new({clock=function() return now end,paused=function() asked=asked+1; return paused end})
local function pass(n,by) for _=1,n do now=now+(by or 0.25); c.tick() end end
local function left(id,ready,runs)
    local a,b=c.left(id)
    assert(a==ready and b==(runs or 0),id..': '..a..' '..b)
end
left('x',0); assert(c.longest()==0)
pass(4); assert(asked==0,'nothing cools down: the game is not asked whether it is paused')
c.start('x',45,10)
left('x',45,10); left('y',1); assert(c.longest()==45)
pass(2); left('y',0.5)
pass(2); left('y',0); left('x',44,9)
-- a second tool: the gap again, for the first one too once it is ready
c.start('y',3,0)
left('y',3); assert(c.longest()==44)
-- paused: nothing refills, and the time of the pause is not made up for later
paused=true; pass(400); left('x',44,9); left('y',3)
paused=false; pass(4); left('x',43,8); left('y',2)
-- a map change: the pass that comes 40 s late counts for one second
pass(1,40); left('x',42,7); left('y',1)
-- the end of both
pass(8); left('y',0); left('x',40,5)
pass(20); left('x',35,0)
pass(140); left('x',0); assert(c.longest()==0)
c.start('x',45,10); c.reset()
left('x',0); left('y',0); assert(c.longest()==0)
print('classes cooldown_test ok')
