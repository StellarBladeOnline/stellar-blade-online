-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/cooldown.lua on a fake clock: the seconds left go down with the passes, not while the game is
-- paused; a late pass (a map load) counts for one second; 1 s between two tools; the seconds a tool still runs; reset.
-- Two charges; no tool ready while its effect runs, started by another tool too; seconds taken off.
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
-- two charges: the spare is one cooldown. Each use owes one more, the long run is the same
c.start('x',40,10)
assert(c.left('x',40)==10.5 and c.left('x')==40,'its effect still runs')
pass(41); assert(c.left('x',40)==0.25); pass(1); assert(c.left('x',40)==0 and c.owed('x')==29.5)
c.start('x',40,10); assert(c.owed('x')==69.5 and c.left('x',40)==29.5 and c.longest()==69.5)
pass(118); assert(c.left('x',40)==0 and c.left('x')==40)
-- an instant tool starts again after 1.5 s, two charges or not
c.reset(); c.start('y',40,0); assert(c.left('y',40)==1.5 and select(2,c.left('y'))==0)
-- started with another tool: it runs and owes nothing. It is not ready before its end and holds a class change back
c.reset(); c.run('z',12)
left('z',12.5,12); left('y',0); assert(c.busy('z') and c.owed('z')==0 and c.longest()==12.5)
pass(48); left('z',0.5); pass(2); left('z',0); assert(not c.busy('z') and c.longest()==0)
-- seconds off: never under 0, all of them, not those its effect runs
c.start('x',40,10); c.off('x',6); left('x',34,10); c.off('x',math.huge); left('x',10.5,10); c.off('y',5)
assert(c.owed('x')==0 and c.owed('y')==0)
-- a pass says what it took off; it counts for a cast that waits with every tool ready, not while paused
c.reset(); asked=0
now=now+0.25; assert(c.tick()==0 and asked==0)
now=now+0.25; assert(c.tick(true)==0.25 and asked==1)
paused=true; now=now+0.25; assert(c.tick(true)==0)
print('classes cooldown_test ok')
