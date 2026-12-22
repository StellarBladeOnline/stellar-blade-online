-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/stops/stops.lua: the stops in order, each with Lily's line once EVE is within RADIUS, the end line after
-- the last one and done() then; nothing on another map, far away or without Survival Protocol; the marker over the
-- next stop; reset() starts again. Every stop has its line in every language.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Stops=require('online.tour.stops.stops')
local T=require('ui.text')
local me,here,said=nil,true,{}
local stops=Stops.new({me=function() return me end,here=function() return here end,
    say=function(id) said[#said+1]=id end})
local function at(s,off) return {map=Stops.MAP,at={X=s.at.X+(off or 0),Y=s.at.Y,Z=s.at.Z}} end
local first,second=Stops.LIST[1],Stops.LIST[2]
assert(first.id=='vending' and second.id=='cabinet' and #Stops.LIST==2,'the kiosk, then the cabinet')
stops.tick(); assert(#said==0 and not stops.done(),'nobody: nothing')
me=at(second); stops.tick(); assert(#said==0,'the cabinet first: not its turn')
me=at(first,Stops.RADIUS+1); stops.tick(); assert(#said==0,'past RADIUS: not there')
local mk=stops.mark()
assert(mk.at.X==first.at.X and mk.feet.Z==first.at.Z-Stops.DOWN and mk.at.Z==mk.feet.Z+Stops.ABOVE,'the marker')
me=at(first); me.map='/game/other'; stops.tick(); assert(#said==0,'another map')
here=false; me=at(first); stops.tick(); assert(#said==0 and stops.mark()==nil and not stops.done(),'no SP: none')
here=true; stops.tick(); assert(said[1]=='vending' and #said==1,'the kiosk\'s line')
stops.tick(); assert(#said==1,'once')
me=at(second,-Stops.RADIUS+1); stops.tick()
assert(said[2]=='cabinet' and said[3]=='finished' and stops.done() and stops.mark()==nil,'the cabinet, then the end')
stops.reset(); assert(not stops.done() and stops.next().id=='vending','reset: from the first stop')
for name,w in pairs(T) do
    if type(w)=='table' and w.tour then
        for _,s in ipairs(Stops.LIST) do assert(type(w.tour.stops[s.id])=='string',name..' '..s.id) end
        assert(type(w.tour.stops.finished)=='string' and type(w.tour.quests.tour.say)=='string',name)
    end
end
print('tour_stops_test ok')
