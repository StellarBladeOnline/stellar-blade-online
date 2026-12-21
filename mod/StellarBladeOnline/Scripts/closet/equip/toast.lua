-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- SB's short message ("No items available to equip.") made invisible. SB shows it when its Earring or Face Decorations
-- tile is pressed with nothing owned. The closet's Head page opens there (EquipPage.SB_NONE), so the message lay over
-- our rows. SB shows the same type for its other refusals too (a locked tile, combat, Tachy or Fusion mode): one on
-- screen from an earlier press is new here, so new is no proof by itself (EquipPage.SB_REFUSED). The page asks
-- for it each pass from the press on (closet/equip/page.lua's pace.toast_tick).
-- [V Ghidra, build 26123051] The tile press FUN_141dbfbf0 hands 'UI_Toast_NotOwnedEquipItems' (0x145c2ab30) to
-- FUN_141fcf050, which opens a UI logic of type 0x78 (ESBUILogicType_CommonToastMessage). It opens none while one is
-- open. FUN_1424f1530 makes a new widget for each open (FUN_143d25880) and, with no parent, adds it to the viewport by
-- the widget's vtable +0x308. The widget's class is the WidgetPath (+0x38) of the SBUIDefinitionData whose LogicType
-- (+0x60) is that type: FUN_1424effc0 collects them at the start and FUN_1424f1530 reads them. Property names:
-- 0x145e8b3a0 WidgetPath, 0x145f19c40 LogicType, in the class parameters at 0x145f2eba0.
-- Task OL8n [V Ghidra]: WidgetPath (record 0x145f2ec48, kind 0x10) is a soft OBJECT, no soft class. FUN_1424f1530 gives
-- its text (+0x48) to FUN_1422b6ad0, which appends '_C' when it is missing (FUN_142270bc0) and loads that class.
-- Conv_SoftClassReferenceToClass (0x14482c370) appends nothing and answers null for anything but a class: 0 widgets
-- at 4 of 4 opens of a game test. That the stored text has no '_C' is inferred (the asset was not read): the log says.
local U=require('core.unreal')
-- TRIES: walks in a row that found nothing before no more is made (a build with another type would walk at each press).
-- CHECK: s after a message was made invisible in which its opacity is read back for the log (does SB's animation write
-- it again?).
local Toast={DEFINITION='SBUIDefinitionData',TYPE=0x78,TRIES=3,CHECK=0.3}
local KISMET='/Script/Engine.Default__KismetSystemLibrary'
local WIDGETS='/Script/UMG.Default__WidgetBlueprintLibrary'
-- o.log(text), o.clock() (default os.clock). Returns off, look. p: the record of one press on SB's tile, the page's:
-- at its clock, last true once the page asks no more after this call. off sets p.done when nothing is left to do.
-- off(ctx,p): ctx a live widget of EVE's world. nil when a look is due first, else the number of messages on top, all
-- invisible now, and whether one of them is new (not made invisible for an earlier press).
-- look(p): the message's class path by one FindAllOf walk while none is known (about 2 ms in two game logs) and the
-- class itself: once a press, in a pass of its own. The path serves the Lua load.
function Toast.new(o)
    local log,clock=o.log,o.clock or os.clock
    local path,class,route,tries,said=nil,nil,nil,0,nil
    local hidden={} -- [address]=true: the messages on top at the last lookup, invisible.
    local function timed(p,t) p.ms=math.max(p.ms or 0,(clock()-t)*1000) end
    -- FindAllOf's order is not SB's: the count in the log says whether the first one is a choice.
    local function find_path()
        local found,n=nil,0
        U.each(FindAllOf and FindAllOf(Toast.DEFINITION) or {},function(_,d)
            d=U.valid(d)
            if d and U.value_of(d.LogicType)==Toast.TYPE then found,n=found or d,n+1 end
        end)
        if not found then return end
        -- Conv_SoftObjectReferenceToString (exec 0x14482cc90) gives the path's text (0x142b82200) and loads nothing.
        path=U.text(U.find(KISMET):Conv_SoftObjectReferenceToString(found.WidgetPath))
        log(("equip: SB's short message: widget path %s, %d definition(s) of type %d"):format(path,n,Toast.TYPE))
        if path:sub(-2)~='_C' then path=path..'_C' end -- As FUN_1422b6ad0.
    end
    local function find_class() class,route=U.class_at(path,U.controller()) end
    local function look(p)
        local t=clock()
        p.looked=true
        if not path and tries<Toast.TRIES then
            tries=tries+1
            pcall(find_path)
            if path then tries=0 end
        end
        if path and not U.valid(class) then pcall(find_class) end
        timed(p,t)
        return U.valid(class)~=nil
    end
    -- GetAllWidgetsOfClass's TopLevelOnly (FUN_143d7b4b0 tests +0x258 and +0x260) leaves out a message nested in
    -- another widget or closed: such a one would stay at opacity 0. That SB's own passes that test is inferred.
    local function widgets(ctx,top)
        local out,list={},{}
        U.find(WIDGETS):GetAllWidgetsOfClass(ctx,out,class,top)
        U.each(out,function(_,w) w=U.valid(w); if w then list[#list+1]=w end end)
        return list
    end
    local function ended(p,line)
        p.done=true
        log(("equip: SB's short message: %s; the longest lookup took %.1f ms"):format(line,p.ms or 0))
    end
    local function off(ctx,p)
        if p.hid then -- Hidden for this press: its opacity a moment later.
            if clock()-p.hid>=Toast.CHECK then
                local w=U.valid(p.w)
                ended(p,w and ('opacity %.2f %.1f s later'):format(w:GetRenderOpacity(),clock()-p.hid)
                    or ('the widget gone %.1f s later'):format(clock()-p.hid))
            end
            return 0,false
        end
        if not U.valid(class) then
            class=nil
            -- The walk route costs 25 to 35 ms a miss (core/unreal.lua): asked in the look only.
            if not (path and route=='soft path') then
                if not p.looked then return nil end
                assert(path,'no '..Toast.DEFINITION..' of type '..Toast.TYPE)
            else find_class() end
            if not U.valid(class) then
                if p.last or route~='soft path' then ended(p,'class not in memory: '..path) end
                return 0,false
            end
        end
        local now,n,new={},0,0
        for _,w in ipairs(widgets(ctx,true)) do
            -- Opacity, never hidden or taken off: a widget that is not drawn is not ticked, so its own end might never
            -- come. SB opens no other message while this one is open.
            w:SetRenderOpacity(0)
            local at=U.address(w)
            now[at],n=true,n+1
            if not hidden[at] then new,p.w=new+1,w end
        end
        hidden=now
        if new>0 then
            p.hid=clock()
            log(("equip: SB's short message: %d widget(s) hidden %.0f ms after the press"):format(new,
                (p.hid-p.at)*1000))
        elseif p.last then
            ended(p,n>0 and ('%d widget(s) on top, hidden for an earlier press'):format(n)
                or ('no widget on top (%d nested)'):format(#widgets(ctx,false)))
        end
        return n,new>0
    end
    return function(ctx,p)
        local t=clock()
        local ok,n,new=pcall(off,ctx,p)
        timed(p,t)
        if ok then return n,new end
        p.done=true
        n=U.why(n)
        if n~=said then said=n; log("equip: SB's message left over our page: "..n) end
        return 0,false
    end,look
end
return Toast
