-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Outlands' wiring (world/maps/outlands/): sbo outlands and the watch while EVE is there.
return {
uses={'online.mmo'},
exports={'outlands'},
new=function(M)
local print=M.print
-- Outlands (world/maps/outlands/outlands.lua), logging [OL] lines, with the Steam link only (the native part adds the
-- rows and makes the warp): the pak gate once the zSBO_Outlands test pak is looked for, the rows asked in the world
-- before the first warp, the native answers and the watch at each pass (main/pass.lua: outlands.tick, with the
-- arrival hold, the recovery after a fall or a death and the switch-off of SB's actors while EVE is there), sbo
-- outlands [<point>|status|recover], on the Online save only, solo.
-- Each put of EVE (world/maps/outlands/engine.lua's Engine.put: the staff move inside Outlands, the hold's put on the
-- ground, the recovery) is declared first through online.mmo's realm_travel, read late: off, no declaration, the put
-- still runs.
local travel=require('main.loader').get(M,'online.mmo','realm_travel')
local Engine=require('world.maps.outlands.engine')
Engine.travel=function(...)
    local t=travel()
    if t then return t(...) end
end
M.outlands=M.link and require('world.maps.outlands.outlands').new({
    log=function(m) print('[SBO][OL] '..tostring(m)..'\n') end,
    status=function() return M.link.status() end,ask=function(line) return M.ask(line)() end,
    paks=require('core.pak_gate').paks_of(M.folder),read=require('core.link').files.read,
    online=function()
        local line=M.slot_line()
        return line~=nil and line:find('^slot=online ')~=nil
    end,
    me=require('core.where').me,photo=function() return M.photo_state() end,world=Engine})
return require('world.maps.outlands.commands').new({outlands=M.outlands})
end,
}
