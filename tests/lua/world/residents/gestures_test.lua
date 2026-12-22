-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world.residents' copy of story/adam/body's gestures test, for world/residents/gestures.lua: a clip once, its idle on
-- the way before it ends, never two montages within a blend, a missing clip changes nothing.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Gestures=require('world.residents.gestures')
local now,played,anim=10,{},nil
anim={PlaySlotAnimationAsDynamicMontage=function(_,clip,slot,blend_in,blend_out,rate,loops)
    assert(slot=='slot' and blend_in==Gestures.BLEND and blend_out==Gestures.BLEND and rate==1)
    played[#played+1]={clip=clip,loops=loops,at=now}
    return {}
end}
local body=anim
local g=Gestures.new({anim=function() return body end,idle=function() return 'idle clip' end,
    clip=function(p) return p~='missing' and p or nil end,secs=function() return 2 end,slot=function() return 'slot' end,
    now=function() return now end})
local function run(s) local till=now+s while now<till do now=now+0.25 g.tick() end end
run(5); assert(#played==0 and not g.busy(),'The idle alone: nothing')
g.show('missing'); run(1); assert(#played==0 and not g.busy())
g.show('wave'); assert(g.busy()); run(0.25)
assert(#played==1 and played[1].clip=='wave' and played[1].loops==1 and g.busy())
run(3)
assert(#played==2 and played[2].clip=='idle clip' and played[2].loops==Gestures.LOOPS and not g.busy(),#played)
local gap=played[2].at-played[1].at
assert(gap>=2-Gestures.EARLY and gap<=2-Gestures.BLEND,'The idle is in before the clip ends: '..gap)
g.show('a'); g.tick(); g.show('b'); g.tick()
assert(#played==3,'The second waits for the blend'); run(0.5); assert(#played==4 and played[4].clip=='b')
body=nil; g.show('wave'); run(3); assert(#played==4 and not g.busy(),'The body is gone')
print('residents gestures_test ok')
