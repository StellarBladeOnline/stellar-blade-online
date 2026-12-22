-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Survival Protocol's two spots in SBO Xion: the cabinet opens SP's menu on PROTOCOL, Kaya's shop on REWARDS. EVE within a spot's radius (3D, cm) on SBO Xion's map with SP's SBO mode installed: the menu's hint shows
-- the spot's word with SB's interact glyph (main/pass.lua) and SB's interact button, menu_key or View held opens the
-- menu (main/input.lua, main/keys.lua).
local Spots={}
-- SBO Xion's map. Copy of world.maps.sboxion's D.MAP (world/maps/sboxion/data.lua).
Spots.MAP='/game/sbo_world/xion_p'
-- at={x,y,z} in cm. The cabinet: read in game with sbo xion status (the same actor read as core/where.lua's me()) on 3
-- December 2026 in the underground district. vending, the Beta Seeds shop: in front of the counter of Kaya's shop
-- (Schizo, 22 December 2026), where world/maps/sboxion/data.lua's waypoint kaya is. npc: Kaya, for the talk prompt
-- (world/residents/cast.lua's place of her, SB's own; her body is world.residents'). rows: the page's row ids the
-- cursor lands on (ui/page.lua).
Spots.LIST={
    {name='cabinet',map=Spots.MAP,at={-84,6875,-962},radius=150,rows='^tier%d'},
    {name='vending',map=Spots.MAP,at={-8177,-1880,30},radius=200,rows='^buy ',npc={X=-8178.9,Y=-2105.1,Z=11.3}},
}
-- o: me (core/where.lua's), installed (economy.installed), open(pick, name) (pick is true for the spot's page rows;
-- the wiring reads name, 'cabinet' or 'vending', to choose SP's menu tab), list (tests only; default Spots.LIST).
function Spots.new(o)
    local self={}
    local function near()
        local m=o.me()
        if not m then return nil end
        local here=nil -- The spots on EVE's map; the catalogue is read only there.
        for _,s in ipairs(o.list or Spots.LIST) do
            if s.at and m.map==s.map then here=true end
        end
        if not (here and o.installed()) then return nil end
        for _,s in ipairs(o.list or Spots.LIST) do
            local a=s.at
            if a and m.map==s.map then
                local dx,dy,dz=m.at.X-a[1],m.at.Y-a[2],m.at.Z-a[3]
                if dx*dx+dy*dy+dz*dz<=s.radius*s.radius then return s end
            end
        end
    end
    -- A spot's place {x,y,z} by name for SB's map (world.mapmarks), EVE near it or not; nil while SP's mode is not
    -- installed.
    function self.place(name)
        for _,s in ipairs(o.list or Spots.LIST) do
            if s.name==name and s.at and o.installed() then return s.at end
        end
    end
    -- The menu's hint at a spot ({say=function(words)}, Kaya's with npc), else nil.
    function self.hint()
        local s=near()
        if s then return {say=function(w) return w.spmenu[s.name] end,npc=s.npc} end
    end
    -- menu_key or View held: true when EVE stands at a spot (SP's menu opens on its tab), else false.
    function self.press()
        local s=near()
        if not s then return false end
        o.open(function(row) return row.id~=nil and row.id:match(s.rows)~=nil end,s.name)
        return true
    end
    return self
end
return Spots
