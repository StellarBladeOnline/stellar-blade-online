-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story.adam's copy of tests/lua/online/tour/voice/mouth_test.lua.
-- mouth_test: story/adam/talk/mouth.lua makes the opening from the letters of a line, in step with the time talk.lua
-- gives it, shuts the mouth after the line, runs one loop at a time and ends it when he is gone or a call fails.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Mouth=require('story.adam.talk.mouth')
local Talk=require('story.adam.talk.talk')
assert(Mouth.of('Bad, me!')=='08200060',Mouth.of('Bad, me!'))
for lang,words in pairs(require('ui.text')) do
    local set=type(words)=='table' and words.adam and words.adam.talk
    if set then
        for _,l in ipairs({set.none[1],set.first[1],set.first[2]}) do
            local c=Mouth.of(l)
            assert(#c==#l and not c:find('%D') and c:find('[5-9]'),lang..': '..c)
            assert(#c/Mouth.RATE<=math.max(Talk.MIN,Talk.LINE+#l*Talk.PER),lang..': shut before the line goes')
        end
    end
end
-- the waves' digits: as long as the wave, one a PER s, and both shut and open in each
local Lengths=require('story.adam.voice.lengths')
for wave,c in pairs(require('story.adam.voice.mouths')) do
    assert(not c:find('%D') and c:find('0') and c:find('[89]'),wave)
    assert(math.abs(#c/Mouth.RATE-Lengths[wave])<=Talk.PER,wave..': '..#c)
end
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
m.say(('9'):rep(30)) assert(#loops==1 and not run(1) and w.jaw_open>0.59 and w.jaw_open<=0.6,'wide open')
assert(run(3) and t<3,'the loop ends once his mouth is shut')
for name,v in pairs(w) do assert(v==0,name..' is back to 0') end
m.say(('9'):rep(300)) run(1) m.say(('0'):rep(300)) assert(#loops==2,'one loop at a time') run(0.5)
assert(w.jaw_open<0.01) m.say(nil) assert(run(1))
-- he is gone in the middle of a line: nothing is set. The loop ends with the line
m=new() m.say(('9'):rep(20)) run(0.2) face=nil w={} assert(run(3) and next(w)==nil,'gone: nothing is set')
-- he comes in the middle of one: his mouth goes on from there
m=new() face=nil m.say(('9'):rep(60)) assert(not run(1) and next(w)==nil)
face={} assert(not run(0.5) and w.jaw_open>0.59 and #loops==1)
m=new() bad=true m.say('999') assert(run(0.1) and #logs==1) m.say('999') assert(run(0.1) and #logs==1,'logged once')
print('adam_mouth_test ok')
