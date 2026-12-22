-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/kiosk.lua over a fake EVE, a fake SP check, a fake raid state and a fake menu. At the kiosk spot (3D,
-- within its radius, on its map) with SP's raid lines: the hint gives the raid word and the press opens the raid page
-- on its raid rows, during a raid on Leave the raid. Away from the kiosk the press is never the kiosk's, during a raid
-- too: menu_key stays the SBO menu's. The kiosk spot here is made up for this test only.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Kiosk=require('world.raids.kiosk')
local W={raids={title='Raid bosses'}}

local MAP='/game/sbo_world/xion_p'
local f={installed=true,raid=false,me=nil,opened={},reads=0}
local function new(spot)
    return Kiosk.new({
        me=function() return f.me end,
        installed=function()
            f.reads=f.reads+1
            if f.installed then return true end
            return false,'Survival Protocol is not installed'
        end,
        under_way=function() return f.raid end,
        open=function(pick) f.opened[#f.opened+1]=pick end,
        spot=spot,
    })
end
local function at(x,y,z,map) f.me={at={X=x,Y=y,Z=z},map=map or MAP} end

-- Shipped: far from the kiosk no hint, no press and SP is not asked. At its place, Nova's by the Tetrapod, the hint.
local shipped=new()
at(0,0,0)
assert(shipped.hint()==nil and shipped.press()==false and #f.opened==0 and f.reads==0)
at(-12475,18965,86); assert(shipped.hint().say(W)=='Raid bosses' and shipped.place().Y==18965)
f.installed=false; assert(shipped.place()==nil,'Nothing answers there: no icon on the map'); f.installed=true

local k=new({map=MAP,at={1000,2000,-100},radius=150})
local function said() local h=k.hint(); return h and h.say(W) end
at(1000,2000,-100); assert(said()=='Raid bosses','On the kiosk spot')
at(1100,2100,-100); assert(said()=='Raid bosses','Within 1.5 m flat')
at(1000,2000,100); assert(said()==nil,'2 m above: out of reach (3D)')
f.reads=0
at(1000,2000,-100,'/game/e04'); assert(said()==nil and k.press()==false,'Another map')
assert(f.reads==0,'Away from the kiosk: SP is not asked')
f.me=nil; assert(said()==nil and k.press()==false,'No EVE read yet')
at(1000,2000,-100); f.installed=false
assert(said()==nil and k.press()==false and #f.opened==0,'Without SP: no hint, no press')
f.installed=true

local rows={{head=true,label='Raid under way'},{id='leave'},{id='menu'},{head=true,label='Wasteland'},{id='raid1'},
    {id='raid2'}}
local function first(pick) for _,r in ipairs(rows) do if not r.head and pick(r) then return r.id end end end
at(1000,2000,-100); assert(k.press()==true and first(f.opened[1])=='raid1',tostring(first(f.opened[1])))
assert(not f.opened[1]({head=true,label='Wasteland'}),'A heading is never picked')

-- During a raid: at the kiosk the press lands on Leave the raid. Anywhere else it is not the kiosk's.
f.raid=true
at(1000,2000,-100)
assert(k.press()==true and first(f.opened[2])=='leave',tostring(first(f.opened[2])))
at(50000,-3000,200,'/game/wastelanda')
assert(said()==nil and k.press()==false and #f.opened==2,'Away from the kiosk: menu_key stays the SBO menu\'s')
f.me=nil; assert(k.press()==false and #f.opened==2,'No EVE read: not the kiosk\'s press')
f.raid=false
at(3000,2000,-100); assert(k.press()==false and #f.opened==2,'Out of reach, no raid: not the kiosk\'s press')

-- Nova (o.nova): on the Online save she takes the kiosk's hint and press, SP or not; off it the kiosk is as above.
local nova={shown=false,talks=0}
local kn=Kiosk.new({me=function() return f.me end,installed=function() return f.installed end,
    under_way=function() return f.raid end,open=function(pick) f.opened[#f.opened+1]=pick end,
    spot={map=MAP,at={1000,2000,-100},radius=150},
    nova={shown=function() return nova.shown end,open=function() nova.talks=nova.talks+1 end}})
local WN={raids={title='Raid bosses'},nova={talk={hint='Talk to Nova'}}}
at(1000,2000,-100)
assert(kn.hint().say(WN)=='Raid bosses' and kn.hint().npc==nil and nova.talks==0,'Off Online: the raid kiosk')
nova.shown=true; f.installed=false
local h=kn.hint()
assert(h.say(WN)=='Talk to Nova' and h.npc.X==1000 and h.npc.Y==2000 and h.npc.Z==-100,'Online: Nova, without SP too')
local n=#f.opened
assert(kn.press()==true and nova.talks==1 and #f.opened==n,'Online: the press starts her talk, no raid page')
at(3000,2000,-100); assert(kn.hint()==nil and kn.press()==false and nova.talks==1,'Out of reach: not hers')
local shipped_nova=Kiosk.new({me=function() return f.me end,installed=function() return true end,
    under_way=function() return false end,open=function() end,
    nova={shown=function() return true end,open=function() nova.talks=nova.talks+1 end}})
at(0,0,0); assert(shipped_nova.hint()==nil and shipped_nova.press()==false and shipped_nova.place().X==-12475)
f.installed=true

print('kiosk_test ok')
