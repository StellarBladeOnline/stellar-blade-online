-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/cooldown.lua on a fake clock: the seconds left go down with the passes, not while the game is
-- paused; a late pass (a map load) counts for one second; 1 s between two tools; the seconds a tool still runs; reset.
-- Two uses owed at once; no tool ready while its effect runs nor within 3 s of its last start; one that renews itself.
-- One made ready sooner: never less than nothing owed, nothing for one that owes nothing, the 3 s after a start stay.
-- One whose effect goes on: its limit, what it holds back, the seconds since its start.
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
-- each use owes one more. The long run is the same
c.start('x',40,10); assert(c.owed('x')==40 and c.busy('x'))
pass(42); assert(not c.busy('x')); c.start('x',40,10); assert(c.owed('x')==69.5 and c.longest()==69.5)
pass(118); assert(c.owed('x')==40)
-- a short cooldown ends before the effect: the tool waits for both
c.reset(); c.start('x',5,10); left('x',10.5,10); pass(41); left('x',0.25); pass(1); left('x',0)
-- an instant tool starts again after 3 s
c.reset(); c.start('y',1,0); left('y',3); pass(11); assert(c.busy('y')); pass(1); assert(not c.busy('y')); left('y',0)
-- one that renews itself too, while it still runs. Its run still goes down and holds a class change back
c.start('z',4,12,true); left('z',4,12); pass(12); assert(not c.busy('z')); left('z',1,9); pass(4); left('z',0,8)
assert(c.longest()==8); pass(31); left('z',0,0.25); pass(1); left('z',0); assert(c.longest()==0)
-- sooner: what it owes alone
c.reset(); c.start('x',12,0); c.sooner('x',5); assert(c.owed('x')==7); left('x',7)
c.sooner('x',9); assert(c.owed('x')==0 and c.busy('x')); left('x',3); assert(c.longest()==3)
c.sooner('x',1); c.sooner('y',1); assert(c.owed('x')==0 and c.owed('y')==0); pass(12); left('x',0)
-- longer: a running effect goes on, 20 s in all since its start. One that may not start meanwhile waits for all of it
c.reset(); assert(c.longer('x',2,20)==nil and c.ago('x')==math.huge)
c.start('x',12,11); assert(c.ago('x')==0)
for i=1,4 do assert(c.longer('x',2,20)==11+2*i) end
left('x',19.5,19)
assert(c.longer('x',2,20)==20 and c.longer('x',2,20)==nil); left('x',20.5,20)
pass(8); assert(c.ago('x')==2 and c.owed('x')==10 and c.longer('x',2,20)==nil,'in all, not what is left')
pass(72); left('x',0.5); assert(c.busy('x') and c.longest()==0.5 and c.longer('x',2,20)==nil,'it ran out')
pass(2); left('x',0); assert(c.ago('x')==20.5)
-- one that renews itself may start again after 3 s all the same. Its next start has all its seconds again
c.start('z',4,11,true); assert(c.longer('z',9,20)==20); pass(12); assert(not c.busy('z')); left('z',1,17)
c.start('z',4,11,true); left('z',5,11); assert(c.ago('z')==0 and c.longer('z',9,20)==20)
-- an instant one has nothing to go on, and a reset forgets them all
c.start('y',1,0); assert(c.longer('y',2,20)==nil)
c.reset(); assert(c.longer('z',2,30)==nil and c.ago('z')==math.huge and c.longest()==0)
print('classes cooldown_test ok')
