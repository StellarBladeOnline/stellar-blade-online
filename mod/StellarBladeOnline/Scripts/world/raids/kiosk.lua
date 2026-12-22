-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/kiosk.lua: the raid kiosk in SBO Xion (export raid_kiosk). EVE within the kiosk's radius (3D, cm) on its
-- map with SP's raid lines: the menu's hint shows the raid word and SB's interact button, menu_key or View held opens
-- the raid page on its raid rows, on Leave the raid while a raid is under way. Away from the kiosk the press is never
-- the kiosk's: menu_key opens the SBO menu as it does anywhere, where the Modes tab's raid page leaves a raid.
-- On the Online save Nova stands at the kiosk (nova/talk.lua): there the hint names her and the press starts her talk,
-- SP or not. Her body is world.residents'.
local Spots=require('world.raids.spots')
local Kiosk={}
-- o: me (core/where.lua's), installed() (true with SP's raid lines), under_way() (true while a raid is on), open(pick)
-- (the menu on the raid page, its cursor on the first row pick is true for), nova (optional: shown() true on the Online
-- save before sbo off, open() her talk), spot (tests only; default Spots.KIOSK).
function Kiosk.new(o)
    local self={}
    local function near()
        local s,m=o.spot or Spots.KIOSK,o.me()
        if not (s.at and m and m.map==s.map) then return nil end
        local dx,dy,dz=m.at.X-s.at[1],m.at.Y-s.at[2],m.at.Z-s.at[3]
        if dx*dx+dy*dy+dz*dz<=s.radius*s.radius then return s.at end
    end
    local function nova() return o.nova~=nil and o.nova.shown()==true end
    -- SP is asked only on the spot: its catalogue is a file read.
    local function at_kiosk() return near()~=nil and o.installed()==true end
    -- Its place {X,Y,Z} for SB's map (world.mapmarks), EVE near it or not; nil while nothing answers there.
    function self.place()
        local s=o.spot or Spots.KIOSK
        if s.at and (nova() or o.installed()==true) then return {X=s.at[1],Y=s.at[2],Z=s.at[3]} end
    end
    -- The menu's hint at the kiosk ({say=function(words)}; Nova's with npc={X,Y,Z}, her point for the talk prompt),
    -- else nil.
    function self.hint()
        local p=near()
        if p and nova() then return {say=function(w) return w.nova.talk.hint end,npc={X=p[1],Y=p[2],Z=p[3]}} end
        if at_kiosk() then return {say=function(w) return w.raids.title end} end
    end
    -- SB's interact button, menu_key or View held: true when the press started Nova's talk or opened the raid page,
    -- else false.
    function self.press()
        if near() and nova() then
            o.nova.open()
            return true
        end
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
