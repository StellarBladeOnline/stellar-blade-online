-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- gestures_test: online/tour/voice/gestures.lua plays a clip in the realm AnimBP's upper slot for each line of Lily's
-- intro and goes back to the idle after it. Every line of her intro has one, and core/keep.lua takes every path.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local G=require('online.tour.voice.gestures')
local Keep=require('core.keep')
local calls,anim,missing={},nil,false
anim={StopSlotAnimation=function(_,blend,slot) calls[#calls+1]={'stop',blend,slot} end,
    PlaySlotAnimationAsDynamicMontage=function(_,clip,slot,i,o,rate,loops) calls[#calls+1]={clip,slot,i,o,rate,loops} end}
local g=G.new({anim=function() return anim end,clip=function(p) return not missing and p or nil end,
    fname=function(s) return s end})
assert(g.line(nil) and #calls==0,'nothing plays: nothing to stop')
assert(g.line('intro_01'))
assert(calls[1][1]=='/Game/Art/Character/PC/CH_P_EVE_01/Animation/P_EVE_Talk_Joy.P_EVE_Talk_Joy')
assert(calls[1][2]=='UpperSlot' and calls[1][3]==0.25 and calls[1][6]==1)
g.line('quest_tour') assert(calls[2][1]=='stop' and calls[2][3]=='UpperSlot','a radio line: the idle')
g.line(nil) assert(#calls==2)
g.line('intro_02') missing=true
local ok,why=g.line('intro_05') assert(ok==false and why:find('smile') and #calls==3,'a clip that is not in')
missing=false anim=nil
ok,why=g.show('nod') assert(ok==false and why:find('AnimBP'),'without the realm pak')
assert(g.show('nope')==false)
-- a line that begins before she stands: its gesture once she does, and none after the line
local stands=anim
calls={} g.line('intro_01') g.tick() assert(#calls==0)
anim={StopSlotAnimation=function() calls[#calls+1]='stop' end,
    PlaySlotAnimationAsDynamicMontage=function(_,clip) calls[#calls+1]=clip end}
g.tick() assert(#calls==1 and calls[1]:find('Talk_Joy')) g.tick() assert(#calls==1,'once')
g.line(nil) stands,anim=anim,nil calls={} g.line('intro_01') g.line(nil) anim=stands g.tick()
assert(#calls==0,'the line was over before she came')
local t=require('ui.text').en.tour.intro
for i in ipairs(t.lines) do assert(G.path(G.LINES[('intro_%02d'):format(i)]),'line '..i) end
for k in pairs(t.answers) do assert(G.path(G.LINES['answer_'..k]),k) end
for _,p in ipairs(G.paths()) do assert(Keep.path_ok(p),p) end
-- what the arrival's movie (online/arrival/movie/acts.lua) shows
for _,n in ipairs({'up','sky','joy'}) do assert(G.path(n),n) end
anim=nil
for name,from in pairs({up=1.2,joy=0}) do
    local at
    anim={PlaySlotAnimationAsDynamicMontage=function(_,...) at=select(8,...) end}
    g.show(name) assert(at==from,'the second it starts at')
end
print('tour_gestures_test ok')
