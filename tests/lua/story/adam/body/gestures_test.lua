-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- gestures_test: story/adam/body/gestures.lua keeps an idle montage under Adam's gestures: the idle starts before a
-- gesture ends, never while the last blend runs, and a gesture asked for too soon starts once it is over. Every line of
-- his talk has a gesture. core/keep.lua takes every path.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local G=require('story.adam.body.gestures')
local Keep=require('core.keep')
local t,calls,anim=0,{},nil
anim={PlaySlotAnimationAsDynamicMontage=function(_,clip,slot,i,o,rate,loops)
    assert(slot=='DefaultSlot' and i==G.BLEND and o==G.BLEND and rate==1)
    calls[#calls+1]={clip=clip:match('[^.]+$'),at=t,loops=loops}
end}
local g=G.new({anim=function() return anim end,clip=function(p) return p end,fname=function(s) return s end,
    now=function() return t end})
local function run(s) for _=1,math.floor(s/0.25+0.5) do t=t+0.25; g.tick() end end
assert(g.show(nil) and #calls==0,'the idle plays already')
g.line('first_01',4.8) assert(#calls==1 and calls[1].clip=='N_Adam_Talk_Notice' and calls[1].loops==1)
run(6)
local len=G.CLIPS.notice[2]
assert(#calls==2 and calls[2].clip==G.IDLE and calls[2].loops==G.LOOPS)
assert(calls[2].at<=len-G.BLEND and calls[2].at>len-1,'the idle is in before his gesture fades: '..calls[2].at)
run(5) assert(#calls==2,'one idle, no more')
-- pressed on fast: the last one asked for starts, a GAP after the one before
t=20 g.line('first_01',4.8) t=20.05 g.line('first_02',7) t=20.1 g.line(nil) t=20.15 g.line('none_01',5) assert(#calls==3)
run(1) assert(#calls==4 and calls[4].clip=='N_Adam_Talk_Denial' and calls[4].at-calls[3].at>=G.GAP)
-- the talk ends in the middle of a gesture: the idle
t=t+1 g.line(nil) assert(calls[5].clip==G.IDLE) run(5) assert(#calls==5)
-- he goes in the middle of one: nothing more plays
g.line('first_02',7) assert(#calls==6) anim=nil run(9) assert(#calls==6)
local ok,why=g.show('nod') assert(ok==false and why:find('idle montage'))
ok,why=g.show('nope') assert(ok==false and why:find('nope'))
-- a clip that is not in memory is said; a call that raises is not tried again at each tick
anim={PlaySlotAnimationAsDynamicMontage=function() calls[#calls+1]='raised' error('no body') end}
local bare=G.new({anim=function() return anim end,clip=function() return nil end,fname=function(s) return s end,
    now=function() return t end})
ok,why=bare.show('nod') assert(ok==false and why:find('no clip'),'the clip is not in')
calls={} t=t+20 assert(not pcall(g.show,'nod') and #calls==1) for _=1,20 do t=t+0.25 g.tick() end assert(#calls==1)
assert(G.pick('x_01',1)=='nod' and G.pick('x_01',4)=='talk' and G.pick('x_01',9)=='talk')
local T=require('ui.text').en.adam.talk
for _,s in ipairs({'none','first'}) do for i in ipairs(T[s]) do assert(G.path(G.LINES[('%s_%02d'):format(s,i)])) end end
for _,p in ipairs(G.paths()) do assert(Keep.path_ok(p),p) end
-- what the arrival's movie (online/arrival/movie/acts.lua) shows
local at={} G.play({PlaySlotAnimationAsDynamicMontage=function(_,...) at={...} end},'clip','slot',1,G.CLIPS.raise[3])
assert(at[8]==0.75 and G.CLIPS.raise[3]<G.CLIPS.raise[2],'it starts as his head goes up')
print('adam_gestures_test ok')
