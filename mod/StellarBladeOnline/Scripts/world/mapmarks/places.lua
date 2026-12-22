-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/mapmarks/places.lua: the places on SB's map in SBO Xion. id: the mark's, also its words' key (ui/text's
-- mapmarks.places) and mapmarks.h's. picture: SB's own map icon it gets (skin.lua). of(from): the place {X,Y,Z} now, or
-- nil for none: a module that is off or has nothing there gives no mark. Adam's is the missions' too: until a mission
-- has an entrance of its own in the open world, it starts at his pod.
local Places={}
-- from: the exports wiring.lua hands over ({adam,classes,tour_spot,sp_spots,raid_kiosk}, by their names).
-- What an export's at() or place(name) gives; nil from an off module's stub.
local function read(e,f,name)
    local p=type(e)=='table' and type(e[f])=='function' and e[f](name) or nil
    return type(p)=='table' and p or nil
end
-- A spot of Survival Protocol's (online.modes.sp's export sp_spots) while its mode is installed.
local function spot(from,name)
    local p=read(from.sp_spots,'place',name)
    return p and {X=p[1],Y=p[2],Z=p[3]}
end
-- Where Kasim, the hairdresser of SB's Xion, stands: SBO Xion has him at the same place.
local SALON={X=-4368,Y=2802,Z=208}
Places.LIST={
    {id='adam',picture='Icon_Map_Dungeon',of=function(from) return (read(from.adam,'at') or {}).feet end},
    {id='aria',picture='Icon_Pin_Star',of=function(from) return (read(from.classes,'at') or {}).feet end},
    {id='lily',picture='Icon_Pin_People',of=function(from) return read(from.tour_spot,'place') end},
    {id='cabinet',picture='Icon_Pin_Monster',of=function(from) return spot(from,'cabinet') end},
    {id='vending',picture='Icon_Map_Shop',of=function(from) return spot(from,'vending') end},
    {id='salon',picture='Icon_Map_HairSalon',of=function() return SALON end},
    {id='raids',picture='Icon_Map_RequestBoard',of=function(from) return read(from.raid_kiosk,'place') end},
}
-- The marks now, in LIST's order: {{id=, at={X,Y,Z}, followed=true or nil}}. A place whose read raises is left out.
-- followed: {[id]=true}, the places the player follows.
function Places.now(from,followed,list)
    local out={}
    for _,p in ipairs(list or Places.LIST) do
        local ok,at=pcall(p.of,from)
        if ok and at then out[#out+1]={id=p.id,at=at,followed=followed and followed[p.id]} end
    end
    return out
end
-- The followed ones of now's marks as world.markers' extra targets, over the head of who stands there.
local HEAD=180 -- cm over the ground.
function Places.targets(marks)
    local out={}
    for _,m in ipairs(marks) do
        if m.followed then out[#out+1]={type=2,at={X=m.at.X,Y=m.at.Y,Z=m.at.Z+HEAD}} end
    end
    return out
end
function Places.picture(id)
    for _,p in ipairs(Places.LIST) do if p.id==id then return p.picture end end
end
return Places
