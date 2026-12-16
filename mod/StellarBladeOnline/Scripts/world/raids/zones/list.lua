-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/list.lua: the 12 raid zones, 6 in the Wasteland (WasteLandA) and 6 in the Great Desert
-- (WasteLandB), as Schizo approved them on 2026-12-09. Each: id, world (the world FName core/worlds.lua maps), max (the
-- highest raid tier it rolls), fixed (true: a known zone, whose boss always comes at max, as Schizo and MotherSphere
-- approved them on 2026-12-13), at ({x, y, z} in cm, read in game with sbo raid spot at the zone) and yaw (degrees the
-- boss faces; nil: 0). A zone with at nil is not up. Schizo walked every spot in game on 2026-12-09 (no quest target,
-- NPC or trigger within 150 m) and kept G2 292 m from G1 and W4 197 m from W1. The areas were picked on a guide map,
-- away from every marked quest, boss lair, camp, exit and shop. They are off the routes between story places. The
-- note beside each says where to look.
-- god and open count only with a difficulty tier (story.escalation, every coop save it can read; L.now): god, the map's
-- one god spot, whose boss always comes at raid tier 6 with flow.lua's F.GOD; open, the zone's max in place of max. So
-- only a god spot rolls tier 6.
local L={}
L.LIST={
    -- south, between Camp #2 and Supply Camp #7
    {id='W3',world='WasteLandA',max=1,fixed=true,at={2889,-5080,2246},yaw=nil},
    -- middle, between Waypoint #2 and Mind Map Copy #1
    {id='W1',world='WasteLandA',max=3,fixed=true,at={6553,21306,192},yaw=nil},
    {id='W5',world='WasteLandA',max=3,at={-33770,-12406,-2610},yaw=nil}, -- south-west, between Supply Camps #5 and #6
    {id='W6',world='WasteLandA',max=4,god=true,at={-9714,-32850,1684},yaw=nil}, -- west plain, east of the Solar Tower
    -- north-east, between Waypoint #4 and Supply Camp #2
    {id='W2',world='WasteLandA',max=4,at={27887,7072,389},yaw=nil},
    {id='W4',world='WasteLandA',max=5,fixed=true,at={17142,37886,731},yaw=nil}, -- north, near the hanging tram
    {id='G4',world='WasteLandB',max=3,fixed=true,at={24262,-16869,-19838},yaw=nil}, -- south-west, near Camp #1
    -- west, between Supply Camp #13 and Camp #2
    {id='G1',world='WasteLandB',max=4,fixed=true,at={68715,-37165,-20473},yaw=nil},
    {id='G5',world='WasteLandB',max=5,at={-15424,-16985,-21441},yaw=nil}, -- south, between Waypoints #4 and #5
    {id='G2',world='WasteLandB',max=5,fixed=true,at={86472,-13988,-19205},yaw=nil}, -- north, past Shael's place
    {id='G6',world='WasteLandB',max=6,open=5,at={-5250,53966,-20479},yaw=nil}, -- east, near Camp #7
    {id='G3',world='WasteLandB',max=6,god=true,at={70524,58089,-16852},yaw=nil}, -- north-east, past Camp #3
}
L.BY={}
for _,z in ipairs(L.LIST) do L.BY[z.id]=z end

-- The zone of that id, or nil.
function L.of(id) return L.BY[id] end
-- Zone z as it stands now: itself without a difficulty tier, else with its god spot or its open max.
function L.now(z,open)
    if not open or not (z.god or z.open) then return z end
    return {id=z.id,world=z.world,max=z.god and 6 or z.open,fixed=z.god or z.fixed,god=z.god,at=z.at,yaw=z.yaw}
end
-- The zones of a world FName, in list order.
function L.of_world(world,list)
    local out={}
    for _,z in ipairs(list or L.LIST) do if z.world==world then out[#out+1]=z end end
    return out
end
return L
