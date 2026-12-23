-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of the arrival (online/arrival/): a new character's first way into SBO Xion. The mark (mark.lua) says
-- which character had it. The key is the played character's id (online.entry's entry_flow.played()) on the Online save
-- only. A character that had Lily's intro (online.tour's M.tour.intro.seen()) is not new. main/pass.lua ticks M.arrival
-- every 250 ms, after sbo off too. main/base.lua's open_screen asks it for the keys. No screen exists yet.
return {
uses={'online.entry','online.tour'},
exports={'arrival'},
new=function(M)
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
M.arrival={is_open=function() return false end,tick=function() end}
return require('online.arrival.commands').new({mark=mark,id=id})
end,
}
