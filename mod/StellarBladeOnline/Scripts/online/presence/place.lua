-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online.presence's copy of online/entry/place.lua (December 2026), to name the realm region on Discord: online.entry
-- owns its own; a fix there does not reach it. That file is itself online.entry's copy of online/mmo/hash.lua's
-- Hash.of.
-- A slot's last_place as the server sends it: the realm map hash of the character's last presence in decimal
-- (SBO-Server api/src/characters.ts played(): FNV-1a 32 of the map's package path, lowercased). Its name is the map's
-- region in core/regions.lua, in the menu's words (entry.places); a map with no region or an unknown hash gives nil.
local Regions=require('core.regions')
local Place={}
function Place.hash(path)
    local h=2166136261
    for i=1,#path do h=((h~path:byte(i))*16777619)&0xffffffff end
    return h
end
local BY_HASH={} -- Map hash to region name.
for map,r in pairs(Regions.MAPS) do BY_HASH[Place.hash(map)]=r.name end
-- The place's name in words places ({<region>=<name>}), or nil.
function Place.name(value,places)
    local n=type(value)=='string' and value:match('^%-?%d+$') and math.tointeger(tonumber(value))
    local region=n and BY_HASH[n&0xffffffff]
    return region and places and places[region] or nil
end
return Place
