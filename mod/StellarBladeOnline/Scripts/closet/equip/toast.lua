-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- SB's short message ("No items available to equip.") made invisible while a page of ours opens over it. SB shows it
-- when its Earring or Face Decorations tile is pressed with nothing owned. The closet's Head page opens there one
-- second later (EquipPage.SB_NONE), so the message lay over our rows for about a second.
-- [V Ghidra, build 26123051] The tile press FUN_141dbfbf0 hands 'UI_Toast_NotOwnedEquipItems' (0x145c2ab30) to
-- FUN_141fcf050, which opens a UI logic of type 0x78 (ESBUILogicType_CommonToastMessage). It opens none while one is
-- open. FUN_1424f1530 makes a new widget for each open (FUN_143d25880) and puts it straight into the viewport. The
-- widget's class is the WidgetPath (+0x38, a soft class) of the SBUIDefinitionData whose LogicType (+0x60) is that
-- type: FUN_1424effc0 collects them at the start and FUN_1424f1530 reads them. Property names: 0x145e8b3a0 WidgetPath,
-- 0x145f19c40 LogicType, in the class parameters at 0x145f2eba0.
local U=require('core.unreal')
-- TRIES: walks in a row that found nothing before no more is made (a build with another type would walk at each press).
local Toast={DEFINITION='SBUIDefinitionData',TYPE=0x78,TRIES=3}
local KISMET='/Script/Engine.Default__KismetSystemLibrary'
local WIDGETS='/Script/UMG.Default__WidgetBlueprintLibrary'
-- o.log(text). Returns off, look.
-- off(ctx): ctx a live widget of EVE's world; the number of messages made invisible (0 after a look that found no
-- definition), nil when a look is due first. It never walks.
-- look(): the definition found, by one FindAllOf walk (25 to 80 ms: in a pass of its own) while none is kept. SB's UI
-- manager keeps its definitions, so the one found serves the Lua load while its object is valid. true when there is one.
function Toast.new(o)
    local def,said,tries,missed=nil,nil,0,false -- missed: the last look found none.
    local function look()
        if def and U.valid(def) then return true end
        def=nil
        if tries>=Toast.TRIES then missed=true; return false end
        tries=tries+1
        pcall(function()
            U.each(FindAllOf and FindAllOf(Toast.DEFINITION) or {},function(_,d)
                d=U.valid(d)
                if d and U.value_of(d.LogicType)==Toast.TYPE then def=d end
            end)
        end)
        missed=def==nil
        if def then tries=0 end
        return def~=nil
    end
    local function off(ctx,d)
        assert(d,'no '..Toast.DEFINITION..' of type '..Toast.TYPE)
        local class=U.valid(U.find(KISMET):Conv_SoftClassReferenceToClass(d.WidgetPath))
        if not class then return 0 end -- Not in memory: no message was shown.
        local out,n={},0
        U.find(WIDGETS):GetAllWidgetsOfClass(ctx,out,class,false)
        U.each(out,function(_,w)
            w=U.valid(w)
            -- Opacity, never hidden or taken off: a widget that is not drawn is not ticked, so its own end might
            -- never come. SB opens no other message while this one is open.
            if w then w:SetRenderOpacity(0); n=n+1 end
        end)
        return n
    end
    return function(ctx)
        local d=def and U.valid(def)
        if not (d or missed) then return nil end
        local ok,n=pcall(off,ctx,d)
        if ok then
            o.log(("equip: SB's short message made invisible on %d widget(s)"):format(n))
            return n
        end
        n=U.why(n)
        if n~=said then said=n; o.log("equip: SB's message left over our page: "..n) end
        return 0
    end,look
end
return Toast
