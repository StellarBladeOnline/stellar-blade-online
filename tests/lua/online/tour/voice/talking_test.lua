-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/wiring.lua's hooks of Lily's mouth and gestures, through main.lua with a fake body and a fake voice: at an
-- arrival her body comes after her first line began, then her mouth moves and she waves; each camera shot greets once;
-- her answer closes by itself; a call of the engine that raises never holds the intro open.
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
require('online.tour.intro.pan').new=function()
    return {look=function() end,busy=function() return false end,tick=function() end}
end
load_main(true)
M.link.status=function() return 'mod=x steamid=7656\nslot=online index=0 marker=none saves=online\n' end
M.link.read_file=function() end
M.link.write_file=function() return true end
M.entry_flow.played=function() return 'c1' end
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
pass(6) assert(M.tour_intro.is_open() and #mouths==1 and wide==0 and #played==0,'line 1, and she does not stand yet')
stands=true pass(6)
assert(wide>0.1,'her mouth moves once she stands') assert(#played==1 and played[1]==clip('wave'),'she waves')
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
io.stdout:write('tour_talking_test ok\n')
