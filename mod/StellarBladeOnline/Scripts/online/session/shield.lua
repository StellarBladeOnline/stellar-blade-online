-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The menu shield: with no_pause on, SB's menus keep the world running in a Coop session (native
-- online/session/nopause.h). While one of them is held our EVE cannot be hurt. It is the rule of Survival Protocol's
-- pause shield (online/modes/sp/legacy/main.lua's rlPauseShieldOn): AActor.bCanBeDamaged written by name. The shield
-- is lifted when the menu closes, at sbo off, when the Coop session ends or Online starts, and at a map change (a new
-- EVE: the old one is never written). During an SP run SP's own shields own bCanBeDamaged, so this one stands aside
-- (lifted first when on). Logged as [SBO] menu shield: lines.
local Shield={}
-- o: held() (an SB menu held while the world runs on: kit.menu_held), coop() (a Coop session: not a match lobby, not
-- Online), sp_run() (an SP run is on), off() (sbo off), eve() (our EVE, or nil), address(eve) (its address), log(line).
function Shield.new(o)
    local self={}
    local on,at=nil,nil -- The EVE made unhurtable and its address.
    local function write(eve,can) return pcall(function() eve.bCanBeDamaged=can end) end
    -- Every 250 ms (main/pass.lua), after SP's relay and after sbo off too.
    function self.tick()
        local eve=o.eve()
        local here=eve and o.address(eve)
        if on and here~=at then
            on,at=nil,nil
            o.log('menu shield: a new EVE (a map change): the shield went with the old one')
        end
        local off,coop,sp=o.off(),o.coop(),o.sp_run()
        local want=eve~=nil and not off and coop and not sp and o.held()
        if want and not on then
            if write(eve,false) then
                on,at=eve,here
                o.log("menu shield: EVE can't be hurt while an SB menu is held")
            end
        elseif on and not want then
            write(on,true)
            on,at=nil,nil
            o.log('menu shield: EVE can be hurt again ('..(off and 'sbo off' or not coop and 'no Coop session'
                or sp and 'an SP run' or 'the menu closed')..')')
        end
    end
    return self
end
return Shield
