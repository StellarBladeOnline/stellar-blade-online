-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world.residents' copy of story/adam/spot.lua's spot (near, hint, press).
-- world/residents/salon.lua: Kasim's hair salon in SBO Xion, at SB's own place. EVE within TALK cm of him: the SBO
-- menu's hint names the salon, SB's interact button, menu_key or View held opens SB's own Hair Salon page through the
-- native part (native/src/world/residents/salon.h). Online save only, as his body.
local Cast=require('world.residents.cast')
local Salon={TALK=250}
-- The answers of the native part's sbo_salon_open (salon.h's Open), its result count.
Salon.WORDS={'opened','shown','locked','off'}

-- o: me() (core/where.lua's), shown() true on the Online save before sbo off, open() a word of WORDS, or nil and why,
-- refused(why).
function Salon.new(o)
    local self={}
    local kasim=Cast.of('kasim')
    local at={X=kasim.at.X,Y=kasim.at.Y,Z=kasim.at.Z+Cast.FOOT}
    local function near()
        local m=o.me()
        if not (m and m.map==Cast.MAP) then return false end
        local dx,dy,dz=m.at.X-at.X,m.at.Y-at.Y,m.at.Z-at.Z
        return dx*dx+dy*dy+dz*dz<=Salon.TALK*Salon.TALK
    end
    -- npc: his point, where the SBO menu draws the talk prompt.
    function self.hint()
        if o.shown() and near() then return {say=function(w) return w.mapmarks.places.salon.name end,npc=at} end
    end
    function self.press()
        if not (o.shown() and near()) then return false end
        local word,why=o.open()
        if word~='opened' and word~='shown' then o.refused('the hair salon did not open: '..tostring(word or why)) end
        return true
    end
    return self
end
return Salon
