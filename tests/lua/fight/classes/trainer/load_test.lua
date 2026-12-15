-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight.classes' copy of tests/lua/online/tour/load_test.lua.
-- fight/classes/trainer/load.lua over a fake memory: a part is asked for once, false while it loads, its object once loaded
-- through, nil after WAIT s or for a mesh with no Skeleton. A class is asked for by its Blueprint.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Load=require('fight.classes.trainer.load')
local function obj(more)
    local o={IsValid=function() return true end,type=function() return 'UObject' end}
    for k,v in pairs(more or {}) do o[k]=v end
    return o
end
local memory,asked,now={},{},0
local load=Load.new({find=function(p) return memory[p] end,ask=function(p) asked[#asked+1]=p end,
    loaded=function(x) return not x.loading end,clock=function() return now end})
local mesh={path='/Game/M.M'}
assert(load(mesh)==false and load(mesh)==false and #asked==1 and asked[1]=='/Game/M.M')
local m=obj({Skeleton=obj(),loading=true})
memory['/Game/M.M']=m; assert(load(mesh)==false,'in memory, still loading')
m.loading=nil; assert(load(mesh)==m and #asked==1)
-- collected since: asked again
memory['/Game/M.M']=nil; assert(load(mesh)==false and #asked==2)
-- not on this PC: nil after WAIT s, the next try asks again
while now<Load.WAIT-0.25 do now=now+0.25; assert(load(mesh)==false,now) end
now=now+0.25; assert(load(mesh)==nil and #asked==2); assert(load(mesh)==false and #asked==3)
-- left alone for a while (EVE on another map): asked again, not missing
now=now+60; assert(load(mesh)==false and #asked==4)
-- no Skeleton
memory['/Game/M.M']=obj(); assert(load(mesh)==nil)
memory['/Game/B.B']=obj(); assert(load({path='/Game/B.B',asset=true})==memory['/Game/B.B'])
-- a class
local class={path='/Game/A.A_C',class=true}
assert(load(class)==false and asked[#asked]=='/Game/A.A')
memory['/Game/A.A_C']=obj(); assert(load(class)==memory['/Game/A.A_C'])
-- the engine's own words
EInternalObjectFlags,EObjectFlags={AsyncLoading=1},{RF_NeedLoad=2}
local function flagged(i,f) return {HasAnyInternalFlags=function(_,x) return i==x end,HasAnyFlags=function(_,x) return f==x end} end
assert(Load.loaded(flagged()) and not Load.loaded(flagged(1)) and not Load.loaded(flagged(nil,2)))
print('classes trainer load_test ok')
