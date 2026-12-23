-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/city.lua with fake levels: only the streamed ones are held, each gets its own seconds back, a
-- level that is gone is left alone, a second hold keeps the first seconds.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local City=require('online.arrival.movie.city')
local FIELD='MinTimeBetweenVolumeUnloadRequests'
local function level(s,volumes) return {[FIELD]=s,EditorStreamingVolumes=volumes} end
local a,b,always=level(10,{1}),level(2,{1,2}),level(10,{})
local world={StreamingLevels={a,b,always}}
local eve={GetWorld=function() return world end}
local hold=City.new({player={her=function() return eve end},unreal={
    valid=function(x) return x and not x.gone and x or nil end,
    each=function(list,f) for i,x in ipairs(list) do f(i,x) end end}})
local function reads(x,y,z) assert(a[FIELD]==x and b[FIELD]==y and always[FIELD]==z) end
hold(false) reads(10,2,10)
hold(true) reads(City.KEEP,City.KEEP,10)
hold(true) reads(City.KEEP,City.KEEP,10)
hold(false) reads(10,2,10)
hold(false) reads(10,2,10)
hold(true) a.gone=true hold(false) reads(City.KEEP,2,10)
a.gone=nil hold(true) hold(false) reads(City.KEEP,2,10) -- Held by an earlier Lua load: left as it is.
eve=nil hold(true) reads(City.KEEP,2,10)
print('city_test ok')
