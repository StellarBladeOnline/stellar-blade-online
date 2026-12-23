-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online.arrival's copy of tests/lua/story/adam/body/load_test.lua.
-- online/arrival/pods/load.lua over a fake memory: an asset is asked for once, false while it loads, its object once
-- loaded through, nil after WAIT s, asked for again after a pause.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Load=require('online.arrival.pods.load')
local memory,asked,now={},0,0
local load=Load.new({find=function(p) return memory[p] end,ask=function(p) assert(p=='/Game/M.M'); asked=asked+1 end,
    loaded=function(x) return not x.loading end,clock=function() return now end})
local M='/Game/M.M'
assert(load(M)==false and load(M)==false and asked==1)
local m={loading=true}
memory[M]=m; assert(load(M)==false,'in memory, still loading')
m.loading=nil; assert(load(M)==m and asked==1)
memory[M]=nil; assert(load(M)==false and asked==2,'collected since')
while now<Load.WAIT-0.25 do now=now+0.25; assert(load(M)==false,now) end
now=now+0.25; assert(load(M)==nil and asked==2); assert(load(M)==false and asked==3,'not on this PC')
now=now+60; assert(load(M)==false and asked==4,'left alone for a while: asked again, not missing')
EInternalObjectFlags,EObjectFlags={AsyncLoading=1},{RF_NeedLoad=2}
local function flagged(i,f) return {HasAnyInternalFlags=function(_,x) return i==x end,HasAnyFlags=function(_,x) return f==x end} end
assert(Load.loaded(flagged()) and not Load.loaded(flagged(1)) and not Load.loaded(flagged(nil,2)))
print('arrival_pods_load_test ok')
