-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- SB's camp phone screen at a booth, for the coop line on the pad. R2 (SB's Interaction_Key) at the booth stays SB's and
-- opens SB's phone screen. While that screen shows, the SBO menu's hint names R2 and the coop line; R2 again (or
-- menu_key) closes SB's screen with SB's own Cancel, then the SBO menu opens on its Online tab once the screen reads
-- closed. The native part reads the screen and runs the Cancel (native/src/online/session/phone.h).
-- A press counts only when a 250 ms pass saw the screen open before it: the R2 press that opened the screen is SB's.
-- One close ask a press; a screen still not closed WAIT s later gets one line and no coop line.
-- o: {state=function() -> 'closed', 'open', 'closing', 'busy', 'off' or nil (no native part), close=function() ->
-- 'asked', 'none', 'off' or nil, open_line=function() (as menu_key opens the SBO menu), log}.
local Phone={}
Phone.WAIT=2 -- Seconds from the close ask to the give-up.

function Phone.new(o)
    local self={}
    local seen,ask,off_said=nil,nil,false -- The first pass that saw the screen open; the close ask's time.
    -- Each 250 ms pass: near, a camp phone booth within reach (online/session/booth.lua's near).
    function self.pass(now,near)
        if ask then
            local s=o.state()
            if s=='closed' then
                ask,seen=nil,nil
                o.log('phone: SB\'s phone screen closed: coop line')
                return o.open_line()
            end
            if now-ask>=Phone.WAIT then
                ask,seen=nil,nil
                o.log('phone: SB\'s phone screen still '..tostring(s)..' 2 s after its close: the coop line stays shut')
            end
            return
        end
        if not near then seen=nil return end
        local s=o.state()
        if s=='open' then seen=seen or now else seen=nil end
        if (s=='off' or s==nil) and not off_said then
            off_said=true
            o.log('phone: the native part is off: R2 at a booth is SB\'s alone, menu_key opens the coop line')
        end
    end
    -- The SBO menu's hint over SB's screen (ui/kit/hub.lua's slow), or nil.
    function self.hint() return seen and not ask and {phone=true} or nil end
    -- R2 or menu_key at now: true when the press was the phone's.
    function self.press(now)
        if ask then return true end
        if not (seen and seen<now) then return false end
        local got=o.close()
        o.log('phone: close asked: '..tostring(got))
        if got~='asked' then
            seen=nil
            return false
        end
        ask=now
        return true
    end
    return self
end
return Phone
