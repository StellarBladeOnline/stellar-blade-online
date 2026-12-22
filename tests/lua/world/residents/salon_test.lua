-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/residents/salon.lua over a fake EVE and a fake native part: the hint and the press within 2.5 m of Kasim on
-- SBO Xion's map while he is shown; a refusal is said; elsewhere the press is not his.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Salon=require('world.residents.salon')
local Cast=require('world.residents.cast')
local W=require('ui.text').en
local f={shown=true,opens=0,word='opened',why=nil,said={}}
local s=Salon.new({me=function() return f.me end,shown=function() return f.shown end,
    open=function() f.opens=f.opens+1 return f.word,f.why end,refused=function(m) f.said[#f.said+1]=m end})
local k=Cast.of('kasim').at
local function at(dx,dz,map) f.me={map=map or Cast.MAP,at={X=k.X+dx,Y=k.Y,Z=k.Z+Cast.FOOT+(dz or 0)}} end
assert(s.hint()==nil and s.press()==false,'No EVE read')
at(200); local h=s.hint()
assert(h.say(W)==W.mapmarks.places.salon.name and h.npc.X==k.X and h.npc.Z==k.Z+97)
assert(s.press()==true and f.opens==1 and #f.said==0)
f.word='shown'; assert(s.press()==true and #f.said==0)
f.word='locked'; assert(s.press()==true and f.said[1]=='the hair salon did not open: locked')
f.word,f.why=nil,'no native part'; assert(s.press()==true and f.said[2]:find('no native part',1,true))
at(260); assert(s.hint()==nil and s.press()==false,'Out of reach')
at(0,300); assert(s.hint()==nil,'A floor above')
at(0,0,'/game/e04'); assert(s.hint()==nil and s.press()==false,'SB\'s own Xion has its own Kasim')
at(0); f.shown=false; assert(s.hint()==nil and s.press()==false and f.opens==4)
assert(Salon.WORDS[1]=='opened' and Salon.WORDS[4]=='off') -- salon.h's Open.
print('residents salon_test ok')
