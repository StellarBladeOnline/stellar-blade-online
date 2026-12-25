-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/density/group.lua over a fake link: who counts as a player of the host's memory mission.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Link=require('core.link')
local count=require('fight.density.group').new(Link.solo)
local roster,vitals={},{}
local fight='fight=on mode=on role=host enemies=3 her=on'
local link={fight=function() return fight end,members=function() return roster end,vitals=function(id) return vitals[id] end}
assert(count(link)==1,'alone')
roster={{id='1',linked=true},{id='2',linked=true},{id='3',linked=false},{id='4',linked=true,lost=true}}
assert(count(link)==1,'no vitals yet: nobody counts')
vitals={['1']={zone=1},['2']={zone=5},['3']={zone=1},['4']={zone=1}}
assert(count(link)==2,'one in the mission, one in SBO Xion, one not past the handshake, one lost')
vitals['2']={zone=0}
assert(count(link)==3,'she came too')
vitals={}
assert(count(link)==3,'vitals that stop for a moment: her last zone counts')
for _,line in ipairs({'fight=off why=main','fight=waiting mode=on role=host her=on','fight=on mode=on role=host her=off'}) do
    fight=line
    assert(count(link)==1,'no shared fight: '..line)
end
fight=nil
assert(count(link)==1,'no fight line')
fight='fight=on mode=on role=host enemies=3 her=on'
assert(count(link)==3,'shared again')
roster={}
assert(count(link)==1,'they left')
roster={{id='1',linked=true}}
assert(count(link)==1,'back, no vitals yet')
roster={}
for i=1,6 do roster[i]={id=tostring(i),linked=true} vitals[tostring(i)]={zone=1} end
assert(count(link)==4,'four at most')
print('fight.density group_test ok')
