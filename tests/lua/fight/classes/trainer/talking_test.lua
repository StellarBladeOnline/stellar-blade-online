-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/wiring.lua's hooks of Lieutenant Aria's gestures, through main.lua with a fake body: the camera of Lily's
-- intro makes her nod, each line of her talk has a gesture, and a call of the engine that raises never holds it open.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M
local run=Loader.run
Loader.run=function(state,list)
    M=state
    M.link.store=function() return {load=function() return nil end,save=function() end,clear=function() end} end
    return run(state,list)
end
FName=function(s) return s end
require('core.keep').get=function(p) return p end
local played,raises={},false
local function engine(t) t.type=function() return 'UObject' end t.IsValid=function() return true end return t end
package.loaded['fight.classes.trainer.body']={load=function() return {} end,
    spawn=function()
        return {path='x',mesh={},anim=engine({StopSlotAnimation=function()
                played[#played+1]='stop'
                if raises then error('no slot') end
            end,
            PlaySlotAnimationAsDynamicMontage=function(_,clip)
                played[#played+1]=clip:match('[^.]+$')
                if raises then error('no slot') end
            end})}
    end,
    same=function() return true end,remove=function() end,sweep=function() end}
package.loaded['core.skeleton_size']={claim=function() return true end,release=function() end}
local talk=nil -- The talk the wiring makes.
local Talk=require('fight.classes.trainer.talk')
local make=Talk.new
Talk.new=function(o) talk=make(o) return talk end
load_main(true)
M.link.status=function() return 'mod=x steamid=7656\nslot=coop index=2 marker=none saves=coop\n' end
M.link.read_file=function() end
M.link.write_file=function() return true end
local Aria=require('fight.classes.trainer.aria')
bt.me={map=Aria.MAP,at={X=Aria.AT.X+200,Y=Aria.AT.Y,Z=Aria.AT.Z}}
for _=1,4 do M.classes.tick() end
local G=require('fight.classes.trainer.gestures')
local function clip(name) return G.CLIPS[name]:match('[^/]+$') end
local ok,why=M.classes.greet()
assert(ok and #played==1 and played[1]==clip('arms'),tostring(why))
assert(M.class_spot.press() and talk.is_open())
assert(#played==2,'her first line has a gesture')
for _=1,40 do if talk.is_open() then clock=clock+1 talk.tick() end end
assert(#played==3 and played[3]~='stop','her line after EVE\'s too: '..table.concat(played,' '))
talk.stop()
raises=true
assert(M.class_spot.press() and talk.is_open(),'the talk opens all the same')
talk.stop() assert(not talk.is_open(),'nothing holds it open')
io.stdout:write('trainer_talking_test ok\n')
