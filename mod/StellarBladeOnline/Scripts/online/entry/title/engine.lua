-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title stage's calls into the game (online/entry/title/stage.lua holds the logic;
-- tests/lua/online/entry/title/stage_test.lua gives it a fake of this file). Read on build 26123051 (2026-12-05):
-- - SB's loading screen: USBBlueprintLibrary::LoadingScreenFadeAuto (exec 0x1426641e0, impl 0x14c91ad10) puts up a
--   WB_Loading_Basic through SB's loading controller and returns its FGuid (A, B, C, D). It reads the hold, a start
--   block (duration, from, to), an end block and a tag. world/maps/sboxion/engine.lua and online/lobby call it too. WB_Loading_Basic (/Game/Art/UI/Widget/Loading, parent SBLoadingScreenWidget,
--   the widget of the UI definition /Game/Art/UI/Definition/Loading) is black (Border_44, Black_1) with a centred
--   VerticalBox: Image_Symbol (StellaSymbol, 256x256), then TextBlock_Tip, a RichTextBlock over
--   /Game/Art/UI/TextStyleSet/Default_TextStyleSet (rows Default: ScriptF 40, FFFFFF; Test_Gray: ScriptF 30, B4B4B4).
local U=require('core.unreal')
local E={}
E.LIBRARY='/Script/SB.Default__SBBlueprintLibrary'
E.LOADING='WB_Loading_Basic_C'
local function live(w) return w and U.text(w:GetFullName()):find('GameEngine',1,true)~=nil end
-- SB's black: hold s, fade in over fade s, out over fade s, tag 5 (Load). true when SB made it, false when it made none
-- (a zero GUID), nil when the GUID did not read.
function E.black(hold,fade)
    local id=U.find(E.LIBRARY):LoadingScreenFadeAuto(hold,fade,0,1,fade,1,0,5)
    local read,up=pcall(function()
        local g=U.value_of(id)
        return (g.A|g.B|g.C|g.D)~=0
    end)
    if read then return up end
end
-- text on TextBlock_Tip of every live loading widget: how many.
function E.tip(text)
    local n=0
    U.each(FindAllOf(E.LOADING) or {},function(_,w)
        w=U.valid(w)
        if not (live(w) and w:IsInViewport()) then return end
        local tip=U.valid(w.TextBlock_Tip)
        if tip then tip:SetText(FText(text)); n=n+1 end
    end)
    return n
end
return E
