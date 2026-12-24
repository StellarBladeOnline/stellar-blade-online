-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- SB's credits after an ending on the Online save. SB's credit widget (USBCommonCreditWidget) closes while a button is
-- held for CloseHoldTime, one second. An ending opens it with that off (bAllowClose, cleared at 0x1422d0fdc) and the
-- credits run for minutes. Once the ending counts, SB's own close is allowed. SB reads the hold on the keyboard and the
-- gamepad and does what follows the credits. Its hint (HB_Close) stays hidden then, so it is shown here.
local Credits={}
local SHOWN=4 -- ESlateVisibility::SelfHitTestInvisible.
-- o: won() an ending of the mission in play counts, all() the credit widgets the game has, log(line).
function Credits.new(o)
    local self={}
    function self.tick()
        if not o.won() then return end
        for _,w in ipairs(o.all() or {}) do
            if w:IsValid() and not w.bNotifyEndScroll then
                if not w.bAllowClose then
                    w.bAllowClose=true
                    w:EventChangeCloseAllow(true)
                    o.log('the credits can be closed')
                end
                local hint=w.HB_Close
                if hint and hint:IsValid() and hint:GetVisibility()~=SHOWN then hint:SetVisibility(SHOWN) end
            end
        end
    end
    return self
end
return Credits
