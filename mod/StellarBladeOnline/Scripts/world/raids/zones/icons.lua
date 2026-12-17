-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/icons.lua: the map icon data of the raid zones (Schizo, 17 Dec: all 12 with their max tier, known
-- zones and god spots marked). Data only: placing an icon on SB's map needs Ghidra facts first. Pure.
-- The max is the one with a difficulty tier (list.lua's L.now): a god spot 6, G6 5. Online gives every player a tier.
local List=require('world.raids.zones.list')
local Icons={}
-- One icon {id, world, at, max, known, god} per zone that is up (at set) in an area open(world) says is open, in
-- list.lua's order. open: function(world) giving true for an open area.
function Icons.icons(open,list)
    local out={}
    for _,z in ipairs(list or List.LIST) do
        if z.at and open(z.world)==true then
            out[#out+1]={id=z.id,world=z.world,at=z.at,max=List.now(z,true).max,known=z.fixed==true,god=z.god==true}
        end
    end
    return out
end
return Icons
