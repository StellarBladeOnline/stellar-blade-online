-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The online entry's wiring (online/entry/): with the Steam link only, the Online entry on SB's title menu and its
-- probe (online/entry/entry.lua over online/entry/engine.lua), logging [EN] lines; coop entry. main/pass.lua ticks it
-- each 250 ms while coop is on; main/commands.lua stops it at coop off. Its hooks stay registered while the module is
-- off: each callback returns at once then.
return {
exports={'entry'},
new=function(M)
local log=function(m) M.print('[StellarCoop][EN] '..tostring(m)..'\n') end
M.entry=M.link and require('online.entry.entry').new({log=log,engine=require('online.entry.engine'),
    hook=function(path,cb)
        RegisterHook(path,function(...)
            if M.off_modules['online.entry'] then return end
            if not M.off then cb(...) end
        end)
    end,
    off=function() return M.off==true or M.off_modules['online.entry']~=nil end,
    title=function() return M.at_title end,
    map=function()
        local me=require('core.where').me()
        return me and me.map
    end,
    status=function() return M.link.status() end,
    text=function() return M.words().entry.online end,
    later=function() M.tell(function(w) return w.entry.later end) end})
return require('online.entry.commands').new({entry=M.entry})
end,
}
