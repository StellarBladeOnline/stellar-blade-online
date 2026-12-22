-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/wiring.lua's hooks of Adam's mouth and gestures, through main.lua with a fake body: while a line of his
-- shows his mouth moves and he has a gesture, his idle comes back after it, the camera of Lily's intro makes him greet,
-- and a call of the engine that raises never holds his talk open.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
FName=function(s) return s end
require('core.keep').get=function(p) return p end
local played,wide,raises={},0,false
local function engine(t) t.type=function() return 'UObject' end t.IsValid=function() return true end return t end
package.loaded['story.adam.body.game']={load=function() return {} end,
    spawn=function()
        return {path='x',face=engine({SetMorphTarget=function(_,name,v) if name=='jaw_open' then wide=v end end}),
            anim=engine({PlaySlotAnimationAsDynamicMontage=function(_,clip)
                played[#played+1]=clip:match('[^.]+$')
                if raises then error('no slot') end
            end})}
    end,
    holo=function() end,pod=function() return {path='p'} end,same=function() return true end,remove=function() end,
    sweep=function() end}
load_main(true)
M.online=function() return true end
M.link.status=function() return 'mod=x steamid=7656\nslot=online index=0 marker=none saves=online\n' end
M.link.read_file=function() end
M.link.write_file=function() return true end
kit_ready=true
local at=require('story.adam.spot').AT
bt.me={map=require('story.adam.spot').MAP,at={X=at.X+200,Y=at.Y,Z=at.Z}}
local mouths={}
LoopInGameThreadWithDelay=function(_,f) mouths[#mouths+1]=f end
local widest=0
local function pass(n)
    for _=1,n do
        M.adam_talk.tick()
        for _=1,15 do
            clock=clock+0.25/15
            for i=#mouths,1,-1 do if mouths[i]() then table.remove(mouths,i) end end
            widest=math.max(widest,wide)
        end
    end
end
local G=require('story.adam.body.gestures')
local function clip(name) return G.CLIPS[name][1]:match('[^/]+$') end
pass(12) assert(#played==0,'he stands on the idle game.lua started')
assert(M.adam.greet() and played[1]==clip('notice')) pass(20) assert(#played==2 and played[2]==G.IDLE,'the idle again')
assert(M.adam.talk()) pass(4)
assert(#played==3 and #mouths==1 and widest>0.2,'a gesture, and his mouth moves')
M.adam_talk.stop() pass(4) assert(wide==0 and #mouths==0 and played[#played]==G.IDLE,'his mouth shuts, the idle')
assert(not M.adam_talk.is_open())
raises=true
assert(M.adam.talk()) local n=#played
pass(20) M.adam_talk.stop() assert(not M.adam_talk.is_open(),'nothing holds it open')
assert(#played<=n+3,'a call that raises is not tried again each tick: '..#played-n)
io.stdout:write('adam_talking_test ok\n')
