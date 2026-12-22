-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- mouth_test: online/tour/voice/mouth.lua opens Lily's mouth by her line's digits, shuts it after the line, runs one
-- loop at a time and ends it when she is gone or a call fails. mouths.lua has a string as long as each wave the guide speaks.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Mouth=require('online.tour.voice.mouth')
local function near(a,b) return math.abs(a-b)<1e-9 end
assert(Mouth.level('09',0)==0 and near(Mouth.level('09',0.5/30),0.5) and near(Mouth.level('09',1/30),1))
assert(near(Mouth.level('09',1.5/30),0.5) and Mouth.level('09',2/30)==0 and Mouth.level('09',-1)==0,'0 outside of it')

local t,face,w,loops,logs,bad=0,{},{},{},{},false
local function new()
    t,face,w,loops,logs,bad=0,{},{},{},{},false
    return Mouth.new({now=function() return t end,face=function() return face end,
        set=function(f,name,v) assert(f==face); if bad then error('no such call') end w[name]=v end,
        loop=function(f) loops[#loops+1]=f end,log=function(m) logs[#logs+1]=m end})
end
-- s seconds of 60 frames a second: whether the loop is over.
local function run(s)
    for _=1,math.floor(s*60+0.5) do
        t=t+1/60
        if loops[#loops]() then return true end
    end
    return false
end
local m=new()
m.say(('9'):rep(30))
assert(#loops==1 and not run(0.5))
assert(w.jaw_open>0.34 and w.jaw_open<=0.35 and w.lowerLip_down_left>0.45,'wide open')
assert(run(3) and t<2,'the loop ends once her mouth is shut')
for name,v in pairs(w) do assert(v==0,name..' is back to 0') end
-- the next line starts a loop of its own; a line over another one keeps the loop there is
m.say(('9'):rep(30)) assert(#loops==2) run(0.2) m.say(('0'):rep(60)) assert(#loops==2)
run(0.5) assert(w.jaw_open<0.01,'the new line is silent there') assert(run(5))
-- stopped in the middle: it shuts within half a second
m.say(('9'):rep(300)) run(1) m.say(nil) assert(w.jaw_open>0.3) assert(run(0.5) and w.jaw_open==0)
m.say(nil) assert(#loops==3,'silent and shut: no loop')
-- she is gone in the middle of a line: nothing is set again, the loop ends with the line. A later line works
m=new() m.say(('9'):rep(30)) run(0.2) face=nil w={} assert(not run(0.5) and run(0.5) and next(w)==nil)
face={} m.say('99999') assert(#loops==2 and not run(0.1))
-- she comes in the middle of a line (an arrival): her mouth goes on from there
m=new() face=nil m.say(('9'):rep(60)) assert(not run(1) and next(w)==nil)
face={} assert(not run(0.5) and w.jaw_open>0.34) assert(run(2) and w.jaw_open==0 and #loops==1)
-- stopped before she came: the loop ends
m=new() face=nil m.say(('9'):rep(300)) run(0.1) m.say(nil) assert(run(0.1) and #loops==1)
-- a failing call ends the loop and is logged once
m=new() bad=true m.say('999') assert(run(0.1) and #logs==1) m.say('999') assert(run(0.1) and #logs==1)

local Voice=require('online.tour.voice.voice')
local mouths,lengths=require('online.tour.voice.mouths'),require('online.tour.voice.lengths')
for _,k in ipairs(Voice.keys(require('ui.text').en)) do
    local n=Voice.wave(k)
    assert(mouths[n] and not mouths[n]:find('%D'),n..' has digits')
    assert(math.abs(#mouths[n]/Mouth.RATE-lengths[n])<0.05,n..' is as long as its wave')
end
print('tour_mouth_test ok')
