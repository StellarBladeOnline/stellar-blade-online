-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/online/list.lua: the raids of the Online save, picked at Adam. The SBO server holds the same list
-- (SBO-Server api/src/raid_rules.ts) and has the last word on what is open and what a kill pays. Each: id (a body of
-- zones/bodies.lua), mission (the memory with that boss: its first clear at any tier opens the raid), zone (the known
-- raid zone it is fought in: zones/list.lua, whose max is the raid's rank), out (where SB's reload puts EVE: the save's
-- MapName, a camp of that map and a place she walked in game, "x y z yaw" in cm and degrees). A raid with out nil has
-- no walked place yet: it is not offered.
local Zones=require('world.raids.zones.list')
local L={}
L.LIST={ -- One map after the other: the page's headings.
    {id='gigas',mission=3,zone='W3'},
    {id='stalker',mission=5,zone='W1'},
    {id='tachy',mission=7,zone='W4'},
    {id='juggernaut',mission=6,zone='G4'},
    {id='belial',mission=10,zone='G1'},
    {id='elder',mission=15,zone='G2'},
}
L.BY={}
for _,r in ipairs(L.LIST) do
    L.BY[r.id]=r
    r.rank=Zones.of(r.zone).max
end
function L.of(id) return L.BY[id] end
return L
