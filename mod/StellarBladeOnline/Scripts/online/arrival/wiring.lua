-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of the arrival (online/arrival/): a new character's first way into SBO Xion. The mark (mark.lua) says
-- which character had it. The key is the played character's id (online.entry's entry_flow.played()) on the Online save
-- only. A character that had Lily's intro (online.tour's M.tour.intro.seen()) is not new. main/pass.lua ticks M.arrival
-- every 250 ms, after sbo off too. main/frame.lua runs its frame. main/base.lua's open_screen asks it for the keys.
-- The movie does not start by itself yet. sbo arrival shot plays one of its shots (movie/shots.lua) with the movie's
-- camera (movie/camera.lua). A shot counts as an open screen and leaves the game its input, so the console still works.
return {
uses={'online.entry','online.tour'},
exports={'arrival'},
new=function(M)
local MAP='/game/sbo_world/xion_p' -- SBO Xion's map, as core/where.lua reads it.
local log=function(m) M.print('[SBO][ARRIVAL] '..tostring(m)..'\n') end
local me=require('core.where').me
local tour=require('main.loader').get(M,'online.tour','tour')
local function id()
    if not (M.link and (M.slot_line() or ''):find('^slot=online ')) then return nil end
    local played=M.entry_flow.played()
    return type(played)=='string' and played:find('^[%w_-]+$') and played or nil
end
local mark=require('online.arrival.mark').new({id=id,met=function()
        local t=tour()
        return t and t.intro.seen()
    end,
    read=function(name) return M.link.read_file(name) end,
    write=function(name,text) return M.link.write_file(name,text) end})
local camera=require('online.arrival.movie.camera').new({log=log,now=os.clock,actors=require('core.actors'),
    player=require('core.player'),unreal=require('core.unreal'),
    store=M.link and M.link.store('sbo-arrival-camera.txt')
        or {load=function() end,save=function() end,clear=function() end}})
local function in_xion()
    local m=me()
    return m~=nil and m.map==MAP
end
M.arrival={is_open=camera.is_on,frame=camera.frame,close=camera.stop,stop=camera.stop,nav=function() end,
    tick=function()
        if camera.is_on() and (M.off or not in_xion()) then camera.stop() end
        camera.tick()
    end}
return require('online.arrival.commands').new({mark=mark,id=id,off=camera.stop,shot=function(points)
    if not in_xion() then return nil,'EVE is not in SBO Xion' end
    if (M.open_screen() or M.arrival)~=M.arrival then return nil,'another screen of SBO is open' end
    return camera.play(points)
end})
end,
}
