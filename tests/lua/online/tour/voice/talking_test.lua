-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/wiring.lua's hooks of Lily's mouth and gestures, through main.lua with a fake body and a fake voice: at an
-- arrival the intro waits for her body, LATE passes at most, and for a screen of ours to close. A body that comes after
-- her first line began still speaks and gestures. Each camera shot greets once; her answer closes by itself; a call of
-- the engine that raises never holds the intro open.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
FName=function(s) return s end
require('core.keep').get=function(p) return p end
local played,stops,wide,raises,stands={},0,0,false,false
local function engine(t) t.type=function() return 'UObject' end t.IsValid=function() return true end return t end
package.loaded['online.tour.body']={load=function() return stands and {} or false end,
    spawn=function()
        return {path='x',actor={},mesh={},
            face=engine({SetMorphTarget=function(_,name,v) if name=='jaw_open' then wide=math.max(wide,v) end end}),
            anim=engine({StopSlotAnimation=function() stops=stops+1 if raises then error('no slot') end end,
                PlaySlotAnimationAsDynamicMontage=function(_,clip)
                    played[#played+1]=clip:match('[^.]+$')
                    if raises then error('no slot') end
                end})}
    end,
    same=function() return true end,remove=function() end,sweep=function() end,here=function() end}
package.loaded['core.skeleton_size']={claim=function() return true end,release=function() end}
local lengths=require('online.tour.voice.lengths')
require('online.tour.voice.voice').new=function()
    return {play=function(wave) return lengths[wave] end,stop=function() end}
end
local pan
require('online.tour.intro.pan').new=function(o)
    pan=o
    return {look=function() end,busy=function() return false end,tick=function() end}
end
load_main(true)
M.link.status=function() return 'mod=x steamid=7656\nslot=online index=0 marker=none saves=online\n' end
M.link.read_file=function() end
M.link.write_file=function() return true end
local slot='c1'
M.entry_flow.played=function() return slot end
kit_ready=true
bt.me={map='/game/sbo_world/xion_p',at={X=-8405,Y=6289,Z=187}}
local mouths={} -- The per-frame loops asked while a line plays.
LoopInGameThreadWithDelay=function(_,f) mouths[#mouths+1]=f end
local function pass(n)
    for _=1,n do
        M.tour.tick()
        for _=1,15 do
            clock=clock+0.25/15
            for i=#mouths,1,-1 do if mouths[i]() then table.remove(mouths,i) end end
        end
    end
end
local G=require('online.tour.voice.gestures')
local function clip(name) return G.CLIPS[name]:match('[^/]+$') end
pass(39) assert(not M.tour_intro.is_open() and pan.place('lily')==nil,'she does not stand yet')
pass(1) assert(M.tour_intro.is_open() and #mouths==1 and wide==0 and #played==0,'10 s: line 1 without her')
stands=true pass(6)
assert(wide>0.1,'her mouth moves once she stands') assert(#played==1 and played[1]==clip('joy'),'she greets')
pass(20) assert(#mouths==0,'silent: no loop')
local greets={}
M.adam.greet=function() greets[#greets+1]='adam' end
M.classes.greet=function() greets[#greets+1]='aria' end
for _=1,5 do M.tour_intro.nav('select') end
assert(table.concat(greets,' ')=='adam aria',table.concat(greets,' '))
assert(#played==6 and played[2]==clip('relaxed') and played[6]==clip('ask'),'a gesture for each line')
M.tour_intro.nav('down') M.tour_intro.nav('select')
assert(played[7]==clip('smile') and #mouths==1)
pass(2) assert(M.tour_intro.is_open(),'she still speaks')
pass(math.ceil((lengths['SBO_Lily_answer_later_VO'] or 8)*4)+4)
assert(not M.tour_intro.is_open() and stops>0,'closed by itself, back to the idle')
-- a body whose calls raise: the intro still closes
raises=true
assert(M.tour_intro.play() and #played==8)
M.tour_intro.stop() assert(not M.tour_intro.is_open(),'nothing holds it open')
raises=false
-- the next slot's arrival: the intro once she stands and no screen of ours is open; the camera gets her place
local function arrive(id)
    slot=id
    local me=bt.me
    bt.me=nil pass(1) bt.me=me
end
stands=false arrive('c2') pass(9) assert(not M.tour_intro.is_open())
local menu=M.menu.is_open
M.menu.is_open=function() return true end
stands=true pass(5) assert(not M.tour_intro.is_open(),'not over the open menu')
M.menu.is_open=menu pass(5) assert(not M.tour_intro.is_open(),'the loading screen still covers her')
local status=M.link.status
M.link.status=function() return status()..'engine=on fight=waiting warp=idle me=764\n' end
pass(1) assert(M.tour_intro.is_open(),'she stands and the screen is gone: at once')
local Lily=require('online.tour.lily')
local p=pan.place('lily') assert(p.feet.X==Lily.AT.X and p.feet.Z==Lily.AT.Z-Lily.DOWN and p.yaw==Lily.AT.yaw)
M.tour_intro.stop()
io.stdout:write('tour_talking_test ok\n')
