-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/online/list.lua: the raids of the Online save, picked at Adam. The SBO server holds the same list
-- (SBO-Server api/src/raid_rules.ts) and has the last word on what is open and what a kill pays. Each: id (a body of
-- zones/bodies.lua), mission (the memory with that boss: its first clear at any tier opens the raid), zone (the known
-- raid zone it is fought in: zones/list.lua, whose max is the raid's rank), out (where SB's reload puts EVE: the save's
-- MapName, a camp of that map and a place she walked in game, "x y z yaw" in cm and degrees). A raid with out nil is not
-- offered.
local Zones=require('world.raids.zones.list')
local L={}
-- Each place stands on SB's navmesh with a way to the boss's spot, 40 to 75 m from it. EVE stood there in game on
-- 2026-12-24 for 12 s and nothing hurt her. A revive in the raid brings her back to it.
local function WASTELAND(at) return {map='E03_WasteLand_P',camp='WLA_10_EnvS_179',at=at} end
local function DESERT(at) return {map='E05_GreatDesert_P',camp='WLB_40_EnvS_002',at=at} end
L.LIST={ -- One map after the other: the page's headings.
    {id='gigas',mission=3,zone='W3',out=WASTELAND('2889 -9080 2080 90')},
    {id='stalker',mission=5,zone='W1',out=WASTELAND('13048 25056 150 -150')},
    {id='tachy',mission=7,zone='W4',out=WASTELAND('11829 36462 270 15')},
    {id='juggernaut',mission=6,zone='G4',out=DESERT('18949 -15445 -19910 -15')},
    {id='belial',mission=10,zone='G1',out=DESERT('62215 -37165 -20590 0')},
    {id='elder',mission=15,zone='G2',out=DESERT('79228 -12047 -19570 -15')},
}
L.BY={}
for _,r in ipairs(L.LIST) do
    L.BY[r.id]=r
    r.rank=Zones.of(r.zone).max
end
function L.of(id) return L.BY[id] end
return L
