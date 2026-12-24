-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- SBO Xion's wiring (world/maps/sboxion/): its rows at the title, sbo xion and the watch while EVE is there.
return {
uses={'online.partner','world.weather','online.mmo'},
exports={'sboxion','sboxion_wheel'},
new=function(M)
local print=M.print
-- SBO Xion (world/maps/sboxion/sboxion.lua), logging [SX] lines, with the Steam link only (the native part adds the
-- rows and makes the warp): its rows asked at the title on the coop save files once the zSBO_Xion test pak is found
-- under SB/Content/Paks (main/pass.lua: sboxion.title), their read-back, the native answers and the watch at each
-- pass (sboxion.tick, with the recovery after a fall or a death and the rooms while EVE is there, the rooms' hidden
-- rows kept in sbo-xion-rooms.txt for the next Lua load's sweep, the NPC bodies' actor paths in sbo-xion-npcs.txt
-- for that sweep too, an NPC's line said in the menu's words), sbo xion
-- [city|gate|leave|status|recover|rooms|tetrapod|npc] on a coop save or the Online save (the title's Online flow
-- warps there), solo.
-- The respawn's wait for a friend's revive holds while a member past the handshake stands in SBO Xion: her ghost's
-- map (online/partner's puppet for slot 0, M.ghost_of for the others) is data.lua's D.MAP. A member on another map
-- cannot revive us. Partner off: no ghost, so no wait.
-- The NPCs' shelter reads the weather's export late (world/weather's now(), the wx= line as a table): the weather off
-- reads as no weather, so every NPC stays at its own spot.
-- Each put of EVE (world/maps/sboxion/engine.lua's Engine.put: the recovery, the Tetrapod door) is declared first
-- through online.mmo's realm_travel, read late: off, no declaration, the put still runs.
local puppet,D=require('main.loader').view(M,'puppet'),require('world.maps.sboxion.data')
local weather=require('main.loader').get(M,'world.weather','weather')
local travel=require('main.loader').get(M,'online.mmo','realm_travel')
local Engine=require('world.maps.sboxion.engine')
Engine.travel=function(...)
    local t=travel()
    if t then return t(...) end
end
-- Asked for each put, before it. While SB cannot take the effect (a warp or a respawn runs) the put goes without it.
Engine.unhurt=function()
    local Effect=require('core.effect')
    local guid,pc=Effect.target(M.link.status())
    local ok,why=guid~=nil,pc
    if ok then ok,why=pcall(Effect.apply,pc,guid,Engine.UNHURT) end
    if not ok then print('[SBO][SX] sboxion: put: no guard against fall damage: '..tostring(why)..'\n') end
end
local function together()
    for _,m in ipairs(M.link.members()) do
        local ghost=m.linked and (m.slot==0 and puppet or M.ghost_of(m.slot))
        if ghost and ghost.her_map()==D.MAP then return true end
    end
    return false
end
M.sboxion=M.link and require('world.maps.sboxion.sboxion').new({
    log=function(m) print('[SBO][SX] '..tostring(m)..'\n') end,
    status=function() return M.link.status() end,ask=function(line) return M.ask(line)() end,
    paks=require('core.pak_gate').paks_of(M.folder),read=require('core.link').files.read,
    slot=function(what) return M.sbo_slot(what,true) end,me=require('core.where').me,together=together,
    photo=function() return M.photo_state() end,world=Engine,
    weather=function()
        local w=weather()
        return w and w.now()
    end,
    rooms_store=M.link.store('sbo-xion-rooms.txt'),npcs_store=M.link.store('sbo-xion-npcs.txt'),
    say=function(name)
        M.tell(function(w) return string.format(w.xion.says,w.xion[name],w.xion[name..'_hello']) end)
    end})
-- The function wheel's entry (main/functions.lua gathers it): Warp to Xion, sbo xion; on the Online save the city
-- arrival through sboxion.enter. nil without the Steam link, which gives no slot.
M.sboxion_wheel=M.sboxion and require('world.maps.sboxion.ui.wheel').new({run=function(...) return M.run(...) end,
    gate=M.sboxion.gate,words=M.words,online=function() return M.online() end,enter=M.sboxion.enter})
return require('world.maps.sboxion.commands').new({xion=M.sboxion})
end,
}
