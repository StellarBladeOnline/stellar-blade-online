-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight.classes' copy of tests/lua/online/tour/voice/gestures_test.lua.
-- gestures_test: fight/classes/trainer/gestures.lua plays a clip in the realm AnimBP's upper slot for Aria's lines, by
-- name, by kind or by length, none for EVE's, and goes back to the idle. core/keep.lua takes every path.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local G=require('fight.classes.trainer.gestures')
local Keep=require('core.keep')
local function wave(line,who) return 'SBO_Aria_'..line..'_'..(who or 'aria')..'_VO' end
assert(G.pick(wave('first_01_03'),6)=='resolve' and G.pick(wave('changed_to_lancer'),5)=='sure')
assert(G.pick(wave('respec_nothing_01_01'),2)=='no' and G.pick(wave('respec_ask_solo_01_01'),2)=='hand')
assert(G.pick(wave('common_01_01'),1.3)=='arms' and G.pick(wave('common_01_03'),2,'arms')=='sure','in turns')
assert(G.pick(wave('none_01_03'),4,'sure')=='hand' and G.pick(wave('none_01_03'),4,'hand')=='arms','in turns')
assert(G.pick(wave('changed_solo_01_01'),5.4)=='talk' and G.pick(wave('changed_solo_01_01'),5.4,'talk')=='arms')
assert(G.pick(wave('first_01_02','eve'),2)==nil and G.pick(nil)==nil,'EVE speaks: Aria listens')
local calls,anim={},nil
anim={StopSlotAnimation=function() calls[#calls+1]='stop' end,
    PlaySlotAnimationAsDynamicMontage=function(_,clip,slot,_,_,_,loops) assert(slot=='UpperSlot' and loops==1)
        calls[#calls+1]=clip:match('[^.]+$') end}
local g=G.new({anim=function() return anim end,clip=function(p) return p end,fname=function(s) return s end})
g.line(wave('first_01_01'),5) g.line(wave('first_01_02','eve'),2) g.line(nil) g.line(wave('first_01_03'),6)
assert(table.concat(calls,' ')=='P_EVE_Talk_Arms P_EVE_Talk_Resolve','it plays to its end: '..table.concat(calls,' '))
g.line(wave('changed_solo_01_01'),6) g.line(nil)
assert(calls[3]=='P_EVE_Talk_Serious_Loop' and calls[4]=='stop','the talk loop stops with its line')
anim=nil
local ok,why=g.show('arms') assert(ok==false and why:find('AnimBP'))
for name in pairs(G.LINES) do assert(G.path(G.LINES[name]),name) end
for _,p in ipairs(G.paths()) do assert(Keep.path_ok(p),p) end
-- what the arrival's movie (online/arrival/movie/acts.lua) shows
for _,n in ipairs({'sky','reach','no','resolve'}) do assert(G.path(n),n) end
print('trainer_gestures_test ok')
