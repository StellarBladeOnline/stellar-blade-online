-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/mmo/took.lua on a fake clock: no line before 60 s; then one line with the tick count, the ticks over 16 ms,
-- the longest tick with its parts (largest first), each part's sum and longest, the frame work's longest and its
-- frames over 16 ms, the slowest load with its path; no line for a minute in which the realm was off at every tick;
-- Took.NONE passes a load through.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Took=require('online.mmo.took')
local now=0
local t=Took.new(function() return now end)
local function tick(parts,on,load)
    t.start()
    for _,p in ipairs(parts) do
        now=now+p[2]
        t.mark(p[1])
    end
    if load then
        assert(t.timed(function(path) now=now+load[2]; return path..'!' end,load[1])==load[1]..'!')
        t.mark('clips')
    end
    return t.finish(on)
end
assert(tick({{'status',0.001},{'display',0.002}},true)==nil,'no line before 60 s')
assert(tick({{'status',0.001},{'display',0.020}},true,{'/Game/A.A',0.004})==nil)
t.frame(0.002)
t.frame(0.026)
now=60
local line=tick({{'status',0},{'display',0.001}},true)
assert(line=='realm tick, last 60 s: 3 ticks, 1 over 16 ms, longest 25.0 ms (display 20.0, clips 4.0, status 1.0); '
    ..'each part, its sum/longest in ms: status 2.0/1.0, display 23.0/20.0, clips 4.0/4.0; frame work longest 26.0 ms, '
    ..'1 frames over 16 ms; slowest load 4.0 ms: /Game/A.A',line)
-- The next minute starts afresh: the realm off at each tick gives no line.
tick({{'status',0.030}},false)
now=121
assert(tick({{'status',0}},false)==nil,'a minute with the realm off has no line')
now=200
assert(tick({{'status',0}},true):find('^realm tick, last 60 s: 1 ticks, 0 over 16 ms, longest 0.0 ms %(no part over 0 '
    ..'ms%); each part, its sum/longest in ms: status 0.0/0.0; frame work longest 0.0 ms, 0 frames over 16 ms$'),
    'only this minute\'s parts, no load words')
assert(Took.NONE.timed(function(p) return p..'?' end,'x')=='x?' and Took.NONE.finish(true)==nil)
print('online.mmo took_test ok')
