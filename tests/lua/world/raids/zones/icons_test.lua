-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/icons.lua: icons only in open areas, each with its max tier (god spots 6), known zones and god
-- spots marked, a zone that is not up left out.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Icons=require('world.raids.zones.icons')
local function open(set) return function(w) return set[w] end end
local function ids(list) local out={} for _,i in ipairs(list) do out[#out+1]=i.id end return table.concat(out,',') end
-- Nothing open (a stub's nil too): no icon.
assert(#Icons.icons(open({}))==0)
assert(#Icons.icons(function() return nil end)==0)
-- The Wasteland open: W1 to W6 in list order.
local w=Icons.icons(open({WasteLandA=true}))
assert(ids(w)=='W3,W1,W5,W6,W2,W4',ids(w))
local by={}
for _,i in ipairs(w) do by[i.id]=i end
assert(by.W6.god and by.W6.max==6 and not by.W6.known)
assert(by.W3.known and by.W3.max==1 and not by.W3.god)
assert(by.W5.max==3 and not by.W5.known and by.W5.world=='WasteLandA' and by.W5.at[1]==-33770)
-- Both open: all 12. G6 shows 5 (its max with a tier), G3 the god spot 6.
local all=Icons.icons(open({WasteLandA=true,WasteLandB=true}))
assert(#all==12,#all)
for _,i in ipairs(all) do by[i.id]=i end
assert(by.G6.max==5 and not by.G6.god and by.G3.max==6 and by.G3.god)
-- A zone with at nil is not up: left out.
local list={{id='X1',world='WasteLandA',max=2},{id='X2',world='WasteLandA',max=3,fixed=true,at={1,2,3}}}
assert(ids(Icons.icons(open({WasteLandA=true}),list))=='X2')
print('raid_icons_test ok')
