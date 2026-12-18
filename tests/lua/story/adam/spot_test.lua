-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/spot.lua: his place where Schizo stood for it (18 December), clear of Lieutenant Aria's, the two talk spots apart, the hint and the press at
-- his spot only, on SBO Xion only, his marker place (at()), nothing while not shown (off the Online save, after sbo
-- off).
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Spot=require('story.adam.spot')
local A=Spot.AT
local ARIA={X=-12219.7,Y=18501.4} -- fight/classes/trainer/aria.lua's Aria.AT, the place Schizo chose (Q8).
local d=math.sqrt((A.X-ARIA.X)^2+(A.Y-ARIA.Y)^2)
assert(A.X==-12935 and A.Y==19215 and A.Z==86,'Adam stands where Schizo stood for his usual spot')
assert(d>2*250 and Spot.TALK<=250,'his talk spot and her 250 cm one do not overlap')
local f={shown=true,opened=0,me={map=Spot.MAP,at={X=A.X+100,Y=A.Y,Z=A.Z}}}
local s=Spot.new({me=function() return f.me end,shown=function() return f.shown end,
    open=function() f.opened=f.opened+1 end})
local h=s.hint()
assert(h and h.say({adam={page={talk='Talk to Adam'}}})=='Talk to Adam','the hint at his spot')
assert(h.npc.X==A.X and h.npc.Y==A.Y and h.npc.Z==A.Z,'the talk prompt at his point')
assert(s.press()==true and f.opened==1,'the press at his spot opens his talk')
local p=s.at()
assert(p.feet.X==A.X and p.feet.Y==A.Y and p.feet.Z==A.Z-Spot.DOWN and p.at.Z==p.feet.Z+Spot.ABOVE,'his marker place')
f.me.at.X=A.X+Spot.TALK+1
assert(s.hint()==nil and s.press()==false and f.opened==1,'nothing beyond his reach')
f.me.at.X=A.X; f.me.map='/game/art/bg/worldmap/level_p/f02'
assert(s.hint()==nil and s.press()==false,'nothing on another map')
f.me.map=Spot.MAP; f.shown=false
assert(s.hint()==nil and s.press()==false and f.opened==1 and s.at()==nil,
    'nothing off the Online save or after sbo off')
f.shown=true; f.me=nil
assert(s.hint()==nil and s.press()==false,'nothing without EVE')
print('story.adam.spot_test ok')
