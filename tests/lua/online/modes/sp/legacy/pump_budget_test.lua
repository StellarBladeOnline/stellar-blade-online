-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/main.lua: SP's one-loop timer queue (pump) stops running due callbacks once a frame has
-- used RL_TQ_BUDGET_MS. The rest stay queued in their order and run on the next frame. main.lua runs only in game, so
-- this test loads the queue's block from the source with a fake clock.
local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local s=f:read('a')
f:close()

local function fn(name)
    local at=assert(s:find('\nfunction '..name..'(',1,true),name)
    local stop=assert(s:find('\nend\n',at+1,true),name..' end')
    return s:sub(at+1,stop+4)
end

local now=100
local loop
local env=setmetatable({},{__index=_G})
env.os=setmetatable({clock=function() return now end},{__index=os})
env.print=function() end
env.RegisterKeyBind=function() end
env.LoopInGameThreadAfterFrames=function(_,cb) loop=cb end
env.rlCrumbAll=false
for _,name in ipairs({'rlCbTag','rlCbIn','rlCbOut','rlGuard'}) do assert(load(fn(name),name,'t',env))() end
local a=assert(s:find('\nif RL_ONELOOP then\n',1,true),'queue block')
local b=assert(s:find('\nelseif type(ExecuteInGameThreadWithDelay)',a,true),'queue block end')
env.RL_ONELOOP=true
assert(load(s:sub(a+1,b)..'end\n','queue','t',env))()
assert(type(loop)=='function','the pump is handed to LoopInGameThreadAfterFrames')

-- three callbacks of 3 ms each, all due: the first frame runs two (6 ms passes the 4 ms budget), the next runs the third
local ran={}
for i=1,3 do env.ExecuteWithDelay(0,function() ran[#ran+1]=i now=now+0.003 end) end
now=now+0.001
loop()
assert(#ran==2 and ran[1]==1 and ran[2]==2,'one frame stops once its budget is used: ran '..#ran)
assert(#env.RL_TQ==1 and env.RL_TQ_NEXT<=now,'the callback left over stays due')
loop()
assert(#ran==3 and ran[3]==3,'the callback left over runs on the next frame')
assert(#env.RL_TQ==0,'the queue is empty')

-- cheap callbacks all run in one frame, in the order they were queued
ran={}
for i=1,5 do env.ExecuteWithDelay(0,function() ran[#ran+1]=i end) end
now=now+0.001
loop()
assert(#ran==5 and ran[1]==1 and ran[5]==5,'cheap callbacks run in one frame')

-- a callback that alone passes the budget still runs: one callback a frame at least
ran={}
for i=1,2 do env.ExecuteWithDelay(0,function() ran[#ran+1]=i now=now+0.010 end) end
now=now+0.001
loop()
assert(#ran==1,'a slow callback runs alone')
loop()
assert(#ran==2,'the next one runs on the next frame')
print('pump_budget_test: ok')
