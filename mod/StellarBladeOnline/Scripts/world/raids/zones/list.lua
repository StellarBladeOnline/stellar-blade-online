-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/list.lua: the 12 raid zones, 6 in the Wasteland (WasteLandA) and 6 in the Great Desert
-- (WasteLandB), as Schizo approved them on 2026-12-09. Each: id, world (the world FName core/worlds.lua maps), max (the
-- highest raid tier it rolls), at ({x, y, z} in cm, read in game with sbo raid spot at the zone) and yaw (degrees the
-- boss faces). A zone with at nil is not up: the spot is walked in game before its place goes in, to check that no
-- quest target, NPC or trigger is within 150 m. The areas were picked on a guide map, away from every marked quest,
-- boss lair, camp, exit and shop, and off the routes between story places; the note beside each says where to look.
local L={}
L.LIST={
    {id='W3',world='WasteLandA',max=2,at=nil,yaw=nil}, -- south, between Camp #2 and Supply Camp #7
    {id='W1',world='WasteLandA',max=3,at=nil,yaw=nil}, -- middle, between Waypoint #2 and Mind Map Copy #1
    {id='W5',world='WasteLandA',max=3,at=nil,yaw=nil}, -- south-west, between Supply Camps #5 and #6
    {id='W6',world='WasteLandA',max=4,at=nil,yaw=nil}, -- west plain, east of the Solar Tower
    {id='W2',world='WasteLandA',max=4,at=nil,yaw=nil}, -- north-east, between Waypoint #4 and Supply Camp #2
    {id='W4',world='WasteLandA',max=5,at=nil,yaw=nil}, -- north, near the hanging tram
    {id='G4',world='WasteLandB',max=3,at=nil,yaw=nil}, -- south-west, near Camp #1
    {id='G1',world='WasteLandB',max=4,at=nil,yaw=nil}, -- west, between Supply Camp #13 and Camp #2
    {id='G5',world='WasteLandB',max=5,at=nil,yaw=nil}, -- south, between Waypoints #4 and #5
    {id='G2',world='WasteLandB',max=5,at=nil,yaw=nil}, -- north, past Shael's place
    {id='G6',world='WasteLandB',max=6,at=nil,yaw=nil}, -- east, near Camp #7
    {id='G3',world='WasteLandB',max=6,at=nil,yaw=nil}, -- north-east, past Camp #3
}
L.BY={}
for _,z in ipairs(L.LIST) do L.BY[z.id]=z end

-- The zone of that id, or nil.
function L.of(id) return L.BY[id] end
-- The zones of a world FName, in list order.
function L.of_world(world,list)
    local out={}
    for _,z in ipairs(list or L.LIST) do if z.world==world then out[#out+1]=z end end
    return out
end
return L
