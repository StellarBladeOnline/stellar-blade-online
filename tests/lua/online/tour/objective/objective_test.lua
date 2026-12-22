-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/objective/objective.lua: Lily's stop or step first, then Aria without a class, then Adam, then nothing;
-- nothing while the Online class record is unread;
-- an absent module is passed over. online/tour/ui/objective_hud.lua on a fake kit: SB's icon, the
-- quest's name and its task set and shown, hidden on nil.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local O=require('online.tour.objective.objective')
assert(O.target({at='tour',class=false,adam=true})=='tour')
assert(O.target({at='social',class=true,adam=true})=='social')
assert(O.target({at='adam',class=false,adam=true})=='aria','no class: Aria first')
assert(O.target({class=false,adam=nil})=='aria')
assert(O.target({class=true,adam=true})=='adam')
assert(O.target({class=true,adam=nil})==nil,'story.adam absent: stop at Aria')
assert(O.target({class=nil,adam=true})=='adam','fight.classes absent: Adam')
assert(O.target({class=true,adam=false})==nil,'all done')
assert(O.target({wait=true,adam=true})==nil,'Online class record unread: no Adam before Aria')
assert(O.target({at='tour',wait=true,adam=true})=='tour')
-- the world markers: each NPC until its first talk, Lily's quest or not
local function same(a,b) return table.concat(a,',')==table.concat(b,',') end
assert(same(O.marks({at='tour',class=false,adam=true}),{'aria','adam'}),'both until their first talk')
assert(same(O.marks({class=true,adam=true}),{'adam'}))
assert(same(O.marks({class=false,adam=false}),{'aria'}))
assert(same(O.marks({class=nil,adam=nil}),{}),'modules absent: none')
-- the HUD line
local Hud=require('online.tour.ui.objective_hud')
local set,shown,up,icon,kit_view={},nil,false,nil,nil
local kit={add=function(name,place,build)
        assert(name==Hud.GROUP and place.w>0)
        kit_view=build({image=function(_,_,w,h,tex) icon=tex..w..h end,
            text=function() return {set=function(s) set[#set+1]=s end} end})
    end,
    view=function() return up and kit_view or nil end,show=function(_,on) shown=on end}
local h=Hud.new({kit=kit})
h.build()
assert(icon=='diamond8080','the main quest\'s icon at SB\'s size')
h.draw('q','x'); assert(shown==false and #set==0,'no view: hidden')
up=true; h.draw('q','x'); assert(shown==true and set[1]=='q' and set[2]=='x')
h.draw(nil); assert(shown==false and #set==2)
print('tour_objective_test ok')
