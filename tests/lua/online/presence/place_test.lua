-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online.presence's copy of tests/lua/online/entry/place_test.lua (December 2026), for its copy of place.lua.
-- online/presence/place.lua: the map hash's published values (the same as tests/lua/online/mmo/hash_test.lua), a slot's
-- last_place as the server sends it (decimal, also as a signed 32-bit number) named by its region in the words; an
-- unknown hash, a map with no region, a word or nothing give nil; every language file names every region.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Place=require('online.presence.place')
local Regions=require('core.regions')
assert(Place.hash('')==0x811c9dc5 and Place.hash('a')==0xe40c292c)
assert(Place.hash('/game/sbo_world/xion_p')==2009219326)
assert(Place.hash('/game/art/bg/worldmap/e03_wasteland_p/e03_wasteland_p')==2869824495)
local W={xion='Xion',wasteland='Wasteland'}
assert(Place.name('2009219326',W)=='Xion')
assert(Place.name('2869824495',W)=='Wasteland')
assert(Place.name(tostring(2869824495-2^32|0),W)=='Wasteland','a signed 32-bit hash')
assert(Place.name('12345',W)==nil and Place.name('Xion',W)==nil and Place.name(nil,W)==nil)
assert(Place.name('2009219326',nil)==nil)
local T=require('ui.text')
for code,lang in pairs(T) do
    if type(lang)=='table' and lang.entry then
        for i=0,#Regions.NAMES do
            assert(type(lang.entry.places)=='table' and lang.entry.places[Regions.NAMES[i]],code..': '..Regions.NAMES[i])
        end
    end
end
print('online.presence.place_test ok')
