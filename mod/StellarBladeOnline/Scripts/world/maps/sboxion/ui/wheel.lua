-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Warp to Xion's entry in the function wheel (main/functions.lua gathers it through M.sboxion_wheel): sbo xion, the
-- city arrival. o: {run=function(name) -> ok, message (main/commands.lua's M.run), gate=function() -> pak version or
-- nil, why (sboxion.lua's gate), words=function() -> the player's words, online=function() -> true on the Online save
-- (M.online()), enter=function(name) -> ok, message (sboxion.lua's enter)}. Without the zSBO_Xion pak it asks nothing.
-- On the Online save it calls enter('city') itself: the Online lock (main/lock.lua) leaves sbo xion only its status.
local Wheel={}
function Wheel.new(o)
    return {title=function(w) return w.xion.wheel end,run=function()
        local ver,why=o.gate()
        if not ver then
            return false,'sbo xion needs the zSBO_Xion test pak ('..tostring(why)..')',o.words().xion.no_pak
        end
        if o.online() then return o.enter('city') end
        return o.run('xion')
    end}
end
return Wheel
