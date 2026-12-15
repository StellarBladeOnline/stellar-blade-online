-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/kiosk.lua: the raid kiosk in SBO Xion (export raid_kiosk). EVE within the kiosk's radius (3D, cm) on its
-- map with SP's raid lines: the menu's hint shows the raid word and SB's interact button, menu_key or View held opens
-- the raid page on its raid rows, on Leave the raid while a raid is under way. Away from the kiosk the press is never
-- the kiosk's: menu_key opens the SBO menu as it does anywhere, where the Modes tab's raid page leaves a raid.
local Spots=require('world.raids.spots')
local Kiosk={}
-- o: me (core/where.lua's), installed() (true with SP's raid lines), under_way() (true while a raid is on), open(pick)
-- (the menu on the raid page, its cursor on the first row pick is true for), spot (tests only; default Spots.KIOSK).
function Kiosk.new(o)
    local self={}
    local function at_kiosk()
        local s,m=o.spot or Spots.KIOSK,o.me()
        if not (s.at and m and m.map==s.map) then return false end
        local dx,dy,dz=m.at.X-s.at[1],m.at.Y-s.at[2],m.at.Z-s.at[3]
        -- SP is asked only on the spot: its catalogue is a file read.
        return dx*dx+dy*dy+dz*dz<=s.radius*s.radius and o.installed()==true
    end
    -- The menu's hint at the kiosk ({say=function(words)}), else nil.
    function self.hint()
        if at_kiosk() then return {say=function(w) return w.raids.title end} end
    end
    -- menu_key or View held: true when the press opened the raid page, else false.
    function self.press()
        if not at_kiosk() then return false end
        if o.under_way() then
            o.open(function(row) return row.id=='leave' end)
        else
            o.open(function(row) return row.id~=nil and row.id:match('^raid%d')~=nil end)
        end
        return true
    end
    return self
end
return Kiosk
