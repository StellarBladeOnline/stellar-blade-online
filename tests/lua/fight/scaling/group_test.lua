-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/scaling/group.lua over a fake link: who counts as a player of the host's memory mission.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Link=require('core.link')
local count=require('fight.scaling.group').new(Link.solo)
local roster,vitals={},{}
local link={members=function() return roster end,vitals=function(id) return vitals[id] end}
assert(count(link)==1,'alone')
roster={{id='1',linked=true},{id='2',linked=true},{id='3',linked=false},{id='4',linked=true,lost=true}}
assert(count(link)==1,'no vitals yet: nobody counts')
vitals={['1']={zone=1},['2']={zone=5},['3']={zone=1},['4']={zone=1}}
assert(count(link)==2,'one in the mission, one in SBO Xion, one not past the handshake, one lost')
vitals['2']={zone=0}
assert(count(link)==3,'she came too')
vitals={}
assert(count(link)==3,'vitals that stop for a moment: her last zone counts')
roster={}
assert(count(link)==1,'they left')
roster={{id='1',linked=true}}
assert(count(link)==1,'back, no vitals yet')
roster={}
for i=1,6 do roster[i]={id=tostring(i),linked=true} vitals[tostring(i)]={zone=1} end
assert(count(link)==4,'four at most')
print('fight.scaling group_test ok')
