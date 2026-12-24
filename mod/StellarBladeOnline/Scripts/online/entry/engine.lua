-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The online entry's calls into the game (online/entry/entry.lua holds the logic; tests/lua/online/entry/entry_test.lua
-- gives it a fake of this file). Every name here was read in SB's paks of build 26123051 (2026-12-05):
-- WB_Lobby_Menu_Set (WidgetBlueprintGeneratedClass WB_Lobby_Menu_Set_C) holds 14 WB_Lobby_Menu_Slot_C buttons as
-- class properties, WB_Lobby_Menu_Btn_ShortCut among them (text key UI_Lobby_ShortCut, Collapsed). The Set's
-- RefreshMenuItem (LobbyType, bCanNewGamePlus and 9 more bools) sets their visibility. The Slot's EventNotification
-- (InEvent, a string), EventWidgetFocusActive (InWidgetTag, InWidget) and 'Set Text' (Text, an FText) are its BP
-- functions. SB's code binds no Button_Action of a ShortCut slot (Ghidra 26123051: no WB_Lobby_Menu_Btn_ShortCut string;
-- 0x141ef3420 binds the other buttons' paths). WB_Lobby has no ShortCut accept handler.
-- SBBlueprintLibrary::IsLastInputDeviceGamepad (Ghidra 26123051: its exec 0x14265d640 in the native table that
-- 0x14266d070 registers) takes no argument: false when 0x142321dc0 finds no SB player controller, else whether the
-- byte 0x147037892 is 2.
local U=require('core.unreal')
local UE=require('UEHelpers')
local E={}
E.SET='/Game/Art/UI/Widget/Lobby/WB_Lobby_Menu_Set.WB_Lobby_Menu_Set_C'
E.SLOT='/Game/Art/UI/Widget/Lobby/WB_Lobby_Menu_Slot.WB_Lobby_Menu_Slot_C'
local VISIBLE,COLLAPSED=0,1 -- ESlateVisibility.
-- Whether both classes are in memory (the title's menu is built), and whether the look walked every object (25 to 35
-- ms for a class not in memory). Only with a controller that has a pawn, which core/unreal.lua's class_at needs for
-- its soft path (a name-hash find): without one nothing is looked up (false, false).
function E.ready()
    local pc=U.controller()
    if not (pc and U.valid(pc:K2_GetPawn())) then return false,false end
    local set,route=U.class_at(E.SET,pc)
    local slot=set and U.class_at(E.SLOT,pc)
    return set~=nil and slot~=nil,route~='soft path'
end
-- A post-hook on each function; raises when UE4SS cannot hook one.
function E.hook(hook,refresh,event,focus)
    hook(E.SET..':RefreshMenuItem',refresh)
    hook(E.SLOT..':EventNotification',event)
    hook(E.SLOT..':EventWidgetFocusActive',focus)
end
-- The title's live menu, or nil. FindAllOf also gives the class default object and the widget-tree template (the
-- WB_Lobby_Menu_Set archetype inside WB_Lobby_C's WidgetTree, loaded with the package): only a widget built in the game
-- instance, whose full name holds the transient GameEngine outer, is kept (core/unreal.lua's death_screen keeps the
-- live HUD the same way). FindAllOf walks every object (25 to 80 ms): entry.lua calls it once a second at most and
-- stops once ShortCut shows.
function E.menu()
    local found=nil
    U.each(FindAllOf('WB_Lobby_Menu_Set_C') or {},function(_,w)
        w=not found and U.valid(w)
        if w and U.text(w:GetFullName()):find('GameEngine',1,true) then found=w end
    end)
    return found
end
-- SB's Continue, as the title's own widget asks it: WB_Lobby_C (its parent SBUserWidget in SB's paks of build 26123051;
-- its package holds the NotifyBlueprint call and the literal OnActionContinue) calls SBUserWidget::NotifyBlueprint
-- (FString). Ghidra 26123051: the exec 0x1427e3920 calls 0x142537100, which runs the BP event ConsumeNotifyBlueprint
-- and, when that does not consume it, the widget's virtual at +0x4b8, then queues the string to the UI manager. The
-- lobby logic's handler 0x141eed4d0 (+0x4b8 of the vtable 0x145c3c118) turns it into an FName; on OnActionContinue
-- (the FName 0x146f4f668 that 0x1407443d0 makes) it takes the slot 0x141cf3750 picks, stops with SB's popup when
-- 0x14c2e4bd0 refuses that slot's entry, else sets the client's +0x868 (the slot) and +0x86c = 2 and fades out; it does
-- nothing while a fade's handle is held. The live widget is the one whose full name holds the GameEngine outer, as
-- menu() keeps. true, or false and why.
E.LOBBY='WB_Lobby_C'
function E.continue()
    local found=nil
    U.each(FindAllOf(E.LOBBY) or {},function(_,w)
        w=not found and U.valid(w)
        if w and U.text(w:GetFullName()):find('GameEngine',1,true) then found=w end
    end)
    if not found then return false,'no live '..E.LOBBY end
    found:NotifyBlueprint('OnActionContinue')
    return true
end
-- online.entry's copy of world/maps/sboxion/engine.lua's zone_index: an FName's index, or nil when this game run has
-- not made the name yet (a row name exists once its row is in). Play asks the native reload with Zone_SBO_Online's.
-- Then the FName's number: 1 more than the last _<digits> of the text, which SB keeps out of the name (0x142953420: at
-- most 10 digits, no leading 0). 0 without one. Zone_WLA_10 and Zone_WLA_20 share an index.
function E.zone_index(alias)
    local n=U.value_of(FName(alias,EFindName.FNAME_Find))
    local index=n:GetComparisonIndex()
    if not index or index==0 or U.text(n):lower()~=alias:lower() then return nil end
    local digits=alias:match('^.+_(%d+)$')
    if not digits or #digits>10 or #digits>1 and digits:sub(1,1)=='0' then return index,0 end
    return index,math.tointeger(tonumber(digits))+1
end
-- EVE (the pawn): hidden and held still (on), or shown (off). Engine calls only: AActor::SetActorHiddenInGame, then the
-- pawn's CharacterMovement's DisableMovement (MOVE_None: no gravity, no input). Shown on the Online map (here) she keeps
-- MOVE_None: the map has no collision, so walking there drops her to KillZ. A map change replaces the pawn. Shown
-- elsewhere she gets SetMovementMode(MOVE_Walking, 0) (EMovementMode 1). true, or false and why.
function E.pawn(on,here)
    local pawn=U.valid(UE.GetPlayer())
    if not pawn then return false,'no EVE in the world' end
    pawn:SetActorHiddenInGame(on)
    local move=U.valid(pawn.CharacterMovement)
    if not move then return false,'EVE has no CharacterMovement' end
    if on then move:DisableMovement() elseif not here then move:SetMovementMode(1,0) end
    return true
end
-- Whether EVE's CharacterMovement has a movement mode other than MOVE_None (0), or nil when there is no EVE or no
-- CharacterMovement. MovementMode is UCharacterMovementComponent's byte property (Ghidra 26123051: its name
-- 0x145e7a140, read by name through UE4SS).
function E.moving()
    local pawn=U.valid(UE.GetPlayer())
    local move=pawn and U.valid(pawn.CharacterMovement)
    if not move then return nil end
    return move.MovementMode~=0
end
function E.object(ctx) return U.valid(ctx) end
function E.button(set) return U.valid(set.WB_Lobby_Menu_Btn_ShortCut) end
function E.name(w) return U.text(U.valid(w):GetFName()) end
function E.text(param) return U.text(U.value_of(param)) end
function E.visibility(w) return U.value_of(w:GetVisibility()) end
function E.shown(w) return E.visibility(w)==VISIBLE end
function E.show(w,text)
    w:SetVisibility(VISIBLE)
    w['Set Text'](w,FText(text))
end
function E.hide(w) w:SetVisibility(COLLAPSED) end
-- Whether the mouse is on the slot: UWidget::IsHovered on the slot, else on its child Button_Action (the child of
-- each lobby slot whose click SB binds in 0x141ef3420), read only when the slot has it as a property.
function E.hovered(w)
    if w:IsHovered()==true then return true end
    local b=U.valid(w.Button_Action)
    return b~=nil and b:IsHovered()==true
end
function E.gamepad() return U.find('/Script/SB.Default__SBBlueprintLibrary'):IsLastInputDeviceGamepad()==true end
-- The class paths of the player controller, the pawn and the game mode (nil for one that is missing) and whether the
-- controller is an SBPlayerController.
function E.classes()
    local function path(o) return o and U.text(U.valid(o):GetClass():GetFullName()) or nil end
    local pc,pawn=U.controller(),U.valid(UE.GetPlayer())
    local ctx=pc or pawn
    local mode=ctx and U.valid(U.find('/Script/Engine.Default__GameplayStatics'):GetGameMode(ctx))
    return {pc=path(pc),pawn=path(pawn),mode=path(mode),
        sb=pc~=nil and pc:IsA(U.find('/Script/SB.SBPlayerController'))==true}
end
return E
