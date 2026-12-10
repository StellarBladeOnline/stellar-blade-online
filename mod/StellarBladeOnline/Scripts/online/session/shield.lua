-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The menu shield: with no_pause on, SB's menus keep the world running in a Coop session (native
-- online/session/nopause.h). While one of them is held our EVE cannot be hurt. It is the rule of Survival Protocol's
-- pause shield (online/modes/sp/legacy/main.lua's rlPauseShieldOn): AActor.bCanBeDamaged written by name. The shield
-- is lifted when the menu closes, at sbo off, when the Coop session ends or Online starts, and at a map change (a new
-- EVE: the old one, gone, is never written). During an SP run SP's own shields own bCanBeDamaged, so this one stands
-- aside (lifted first when on). The lift gives back the value read before the shield. A tick with no EVE to read
-- keeps the shield on the EVE it holds. Logged as [SBO] menu shield: lines.
local Shield={}
-- o: held() (an SB menu held while the world runs on: kit.menu_held), coop() (a Coop session: not a match lobby, not
-- Online), sp_run() (an SP run is on), off() (sbo off), eve() (our EVE, or nil), address(eve) (its address),
-- valid(eve) (true while that object still lives), log(line).
function Shield.new(o)
    local self={}
    local on,at,was=nil,nil,true -- The EVE made unhurtable, its address and its bCanBeDamaged before the shield.
    local function write(eve,can) return pcall(function() eve.bCanBeDamaged=can end) end
    local function lives(eve) local ok,yes=pcall(o.valid,eve) return ok and yes==true end
    -- Every 250 ms (main/pass.lua), after SP's relay and after sbo off too.
    function self.tick()
        local eve=o.eve()
        local here=eve and o.address(eve)
        if on and (here~=nil and here~=at or not lives(on)) then
            local old=lives(on)
            if old then write(on,was) end -- Another EVE while the old one lives: it gets its value back.
            on,at=nil,nil
            o.log('menu shield: a new EVE'..(old and '' or ' (a map change)')..': the shield went with the old one')
        end
        local off,coop,sp=o.off(),o.coop(),o.sp_run()
        local want=not off and coop and not sp and o.held()
        if want and not on and eve~=nil then
            local ok,can=pcall(function() return eve.bCanBeDamaged end)
            if write(eve,false) then
                on,at,was=eve,here,not (ok and can==false)
                o.log("menu shield: EVE can't be hurt while an SB menu is held")
            end
        elseif on and not want then
            write(on,was)
            on,at=nil,nil
            o.log('menu shield: EVE can be hurt again ('..(off and 'sbo off' or not coop and 'no Coop session'
                or sp and 'an SP run' or 'the menu closed')..')')
        end
    end
    return self
end
return Shield
