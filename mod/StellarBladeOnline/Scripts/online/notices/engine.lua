-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/notices/engine.lua: the sanction card's calls into the game (online/notices/ui/card.lua holds the logic; its
-- test gives it a fake of these). Read in Ghidra on build 26123051:
-- - USBBlueprintLibrary::LoadingScreenFadeAuto (exec 0x1426641e0) reads Lifetime, StartDuration, StartFrom, StartTo,
--   EndDuration, EndFrom, EndTo and Tag, then calls 0x1424f4380 (a thunk of 0x14c91ad10) with the UI manager of
--   0x1421343b0. That call appends an entry of a new FGuid to the manager's auto list and returns the FGuid (A, B, C, D).
--   The loading controller's start fade 0x1424eb950 lerps the loading widget's RootWidget (+0x680) through
--   UWidget::SetRenderOpacity 0x143d03a60 from StartFrom to StartTo, clamped to 0..1 (0x142531ce0), then holds StartTo:
--   a StartTo below 1 dims without any load. Tag 0 is ESBUILoadingScreenTag None (table 0x145f2cb70).
-- - The widget (WB_Loading_Basic, parent USBLoadingScreenWidget, fields at 0x145e93d78) fades its ThrobberWidget
--   (+0x688) in over 5 s and its tick 0x142531ec0 changes the tip on TextBlock_Tip (+0x6a8): quiet() hides both on every
--   live loading widget (ESlateVisibility Hidden).
local U=require('core.unreal')
local E={LIBRARY='/Script/SB.Default__SBBlueprintLibrary',LOADING='WB_Loading_Basic_C'}
local HIDDEN=2
local function live(w) return w and U.text(w:GetFullName()):find('GameEngine',1,true)~=nil end
-- The throbber and the tip hidden on every live loading widget.
function E.quiet()
    U.each(FindAllOf(E.LOADING) or {},function(_,w)
        w=U.valid(w)
        if not live(w) then return end
        for _,part in ipairs({'ThrobberWidget','TextBlock_Tip'}) do
            pcall(function() U.valid(w[part]):SetVisibility(HIDDEN) end)
        end
    end)
end
-- SB's loading fade as a dim: from 0 to to over fade s, held, back to 0 over fade s at its end, lifetime s at most.
-- Its FGuid as {A, B, C, D}, or nil and why (SB made none: a zero FGuid; or it did not read).
function E.dim(lifetime,fade,to)
    local id=U.find(E.LIBRARY):LoadingScreenFadeAuto(lifetime,fade,0,to,fade,to,0,0)
    local read,guid=pcall(function()
        local g=U.value_of(id)
        return {g.A&0xffffffff,g.B&0xffffffff,g.C&0xffffffff,g.D&0xffffffff}
    end)
    if not read then return nil,'its FGuid did not read' end
    if (guid[1]|guid[2]|guid[3]|guid[4])==0 then return nil,'SB made no loading screen' end
    E.quiet()
    return guid
end
return E
