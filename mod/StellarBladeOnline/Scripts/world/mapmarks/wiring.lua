-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Map marks (world/mapmarks/): SB's own map in SBO Xion with SBO's places on it. places.lua lists them
-- and reads where they are from the exports of the modules that own them, late. mapmarks.lua hands them to the native
-- part, skin.lua gives SB's icons their picture and words. main/pass.lua calls M.mapmarks_tick every 250 ms. A click on
-- a mark follows its place, as at SB's own icons: Quest markers (M.markers.follow) shows it on SB's compass until the
-- next click on it or the end of the game. After sbo off the native part gives SB its map back itself.
return {
uses={'story.adam','fight.classes','online.tour','online.modes.sp','world.raids','world.markers'},
exports={'mapmarks_tick'},
new=function(M)
local Places=require('world.mapmarks.places')
local marks=require('world.mapmarks.mapmarks').new({
    ask=function(line) return M.ask(line)() end,
    status=function() return M.link and M.link.status() end,
})
local pictures={}
for _,p in ipairs(Places.LIST) do pictures[#pictures+1]=p.picture end
local EVERY=4 -- Passes of 250 ms between two looks at the places.
local pass=0
local followed={} -- By mark id.
local skin=require('world.mapmarks.skin').new({
    log=function(m) M.print('[SBO][MAP] '..tostring(m)..'\n') end,
    pictures=pictures,picture=Places.picture,
    words=function(id)
        local p=M.words().mapmarks.places[id]
        if p then return p.name,p.line end
    end,
    follow=function(id,on)
        followed[id]=on or nil
        pass=0 -- The next pass looks: SB's page draws its icons anew at the click.
    end,
})
M.mapmarks_tick=function()
    if M.off then return skin.stop() end
    skin.tick()
    pass=(pass+1)%EVERY
    if pass==1 then
        local now=M.online()==true and Places.now({adam=M.adam,classes=M.classes,tour_spot=M.tour_spot,
            sp_spots=M.sp_spots,raid_kiosk=M.raid_kiosk},followed) or {}
        M.markers.follow(marks.want(now) and Places.targets(now) or {})
    end
end
end,
}
