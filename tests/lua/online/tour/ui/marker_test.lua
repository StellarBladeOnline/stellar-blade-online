-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/ui/marker.lua on a fake kit: a marker over an NPC in view with its distance past 15 m, an arrow on the
-- edge for one behind, none for an NPC not listed, all hidden while paused or with no camera. With no NPC to mark it
-- asks the engine nothing.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Marker=require('online.tour.ui.marker')
local shown,moved,views,texts,turned={},{},{},{},{}
local paused,camera,asked=false,true,0
local function node(name,k) return {set=function(s) texts[name..'.'..k]=s end,turn=function(a) turned[name]=a end} end
local kit={
    add=function(name,place,build)
        assert(place.w>0 and place.inside)
        views[name]=build({image=function() return {} end,text=function() return {} end})
        for k in pairs(views[name]) do views[name][k]=node(name,k) end
    end,
    view=function(name) return views[name] end,
    show=function(name,on) shown[name]=on end,
    move=function(name,x,y) moved[name]={x,y} end,
    paused=function() asked=asked+1 return paused end,menu_held=function() asked=asked+1 return false end,
    -- A camera at the origin looking along +X, 90 degrees wide, on a 3840 by 2160 screen; no engine projection.
    project=function(at) return camera and {camera={X=0,Y=0,Z=0},rotation={Pitch=0,Yaw=0},fov=90,anchor=at,
        width=3840,height=2160} or nil end,
}
local m=Marker.new({kit=kit,theme={teal=1}})
m.build()
for _,id in ipairs(Marker.IDS) do assert(views[Marker.group('mark',id)] and views[Marker.group('arrow',id)]) end
local me={X=0,Y=0,Z=0}
-- Aria 30 m ahead in view, Adam 10 m behind
m.draw({aria={at={X=3000,Y=0,Z=0}},adam={at={X=-1000,Y=0,Z=0}}},me,0)
assert(shown.tour_mark_aria==true and shown.tour_arrow_aria==false,'Aria in view: the marker')
assert(texts['tour_mark_aria.far']=='30 m',tostring(texts['tour_mark_aria.far']))
assert(moved.tour_mark_aria[1]==3840/2-80,'centred over her')
assert(shown.tour_arrow_adam==true and shown.tour_mark_adam==false,'Adam behind: the arrow')
assert(texts['tour_arrow_adam.far']=='10 m' and turned.tour_arrow_adam~=nil)
-- near and in view: no distance
m.draw({aria={at={X=1000,Y=0,Z=0}}},me,0)
assert(shown.tour_mark_aria==true and texts['tour_mark_aria.far']=='')
assert(shown.tour_mark_adam==false and shown.tour_arrow_adam==false,'Adam not listed: hidden')
paused=true; m.draw({aria={at={X=3000,Y=0,Z=0}}},me,0)
assert(shown.tour_mark_aria==false and shown.tour_arrow_aria==false,'paused: hidden')
paused,camera=false,false; m.draw({aria={at={X=3000,Y=0,Z=0}}},me,0)
assert(shown.tour_mark_aria==false,'no camera: hidden')
camera=true; m.draw({aria={at={X=3000,Y=0,Z=0}}},me,0)
assert(shown.tour_mark_aria==true)
-- no NPC to mark: all hidden, no pause check
asked=0; m.draw({},me,0)
assert(asked==0,'empty list: no paused() or menu_held() call')
assert(shown.tour_mark_aria==false and shown.tour_arrow_aria==false,'empty list: hidden')
m.stop()
assert(shown.tour_mark_aria==false and shown.tour_arrow_aria==false,'stop hides all')
print('tour_marker_test ok')
