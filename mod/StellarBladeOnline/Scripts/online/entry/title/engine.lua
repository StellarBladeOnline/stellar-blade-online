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
-- - The title's widgets: WB_Lobby_C (/Game/Art/UI/Widget/Lobby/WB_Lobby: the menu and the Bink title movie BinkMedia,
--   3840x2160) and WB_Lobby_Background_C (/Game/Art/UI/Widget/Lobby/WB_Lobby_Background).
-- - The stage: BP_Studio_GameMenu_C (/Game/GameDesign/Level/Studio/BP_Studio_GameMenu). Its light volume in the maps
--   that place it: an SBEnvControlVolume whose EnvSettingData is /Game/Art/BG/Common/LightingPreset/UIStudio_NEW_ENV
--   (AbyssLab_P: the volume at the studio root + (-2.6, -4.4, 245.1), scale 15.7, Priority 1000, VolumeRadius 5000).
--   A volume spawned by Lua never joins SB's light blend: SBEnvControlVolume's register step (vtable +0x518,
--   0x142618fe0) runs inside SpawnActor and skips a volume whose EnvSettingData (+0x318) is still empty.
-- - SB's forced light setting: USBBlueprintLibrary::ApplySBEnvSettingDataToScene(data) (exec 0x142660980, in
--   SBBlueprintLibrary's native table 0x145d68680) sets, in the WorldSettings of every UWorld, +0x2f0 = 1 and
--   +0x2f8 = data + 0x90. UnApplySBEnvSettingDataToScene() (exec 0x142660870, same table) sets both back to 0 in every
--   UWorld. The blend (0x1446b00a0) takes that one setting at weight 1 and skips the volume list while both are set.
--   +0x2f8 is no UPROPERTY (SBWorldSettings' properties jump from WorldEnvControlSettings +0x2e0 to +0x320): it does
--   not keep the data alive. The spawned volume holds it through its EnvSettingData property until unapply ran.
-- - World rendering: UGameplayStatics::GetEnableWorldRendering(WorldContextObject) (exec 0x14476e430, in
--   GameplayStatics' native table 0x14655a210) reads bit 2 (4 = off) of the world context's GameViewport (+0x210)
--   +0x6c.
-- - SB's async load: UKismetSystemLibrary::LoadAsset (exec 0x14482ba40) makes a latent action whose constructor
--   0x1442bfcb0 calls RequestAsyncLoad 0x1445c5440 ("RequestAsyncLoad SingleDelegate"): the load starts in the call.
local U=require('core.unreal')
local E={}
E.LIBRARY='/Script/SB.Default__SBBlueprintLibrary'
E.KISMET='/Script/Engine.Default__KismetSystemLibrary'
E.STATICS='/Script/Engine.Default__GameplayStatics'
E.LOADING='WB_Loading_Basic_C'
E.LOBBY={'WB_Lobby_C','WB_Lobby_Background_C'}
E.MENU={'WB_Lobby_Menu_Set','Image_Eve_NewLogo','TextBlock_version','WB_Common_Indicator'}
E.ENV_CLASS='/Script/SB.SBEnvControlVolume'
local COLLAPSED=1 -- ESlateVisibility.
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
local function collapse(w,kept)
    kept[#kept+1]={w=w,full=U.text(w:GetFullName()),vis=U.value_of(w:GetVisibility())}
    w:SetVisibility(COLLAPSED)
end
-- The title's live widgets collapsed: what show_lobby() needs to give them back ({widget, full name, visibility}).
function E.hide_lobby()
    local kept={}
    for _,class in ipairs(E.LOBBY) do
        U.each(FindAllOf(class) or {},function(_,w)
            w=U.valid(w)
            if live(w) then collapse(w,kept) end
        end)
    end
    return kept
end
-- The title menu's widgets in each live WB_Lobby_C collapsed (BinkMedia, the title movie, plays on): show_lobby() gives
-- them back. Its variables WB_Lobby_Menu_Set (the menu), Image_Eve_NewLogo (the logo above it), TextBlock_version and
-- WB_Common_Indicator (SB's key hints at the bottom right, under ours), read in WB_Lobby's class properties (pak data).
function E.hide_menu()
    local kept={}
    U.each(FindAllOf(E.LOBBY[1]) or {},function(_,lobby)
        lobby=U.valid(lobby)
        if not live(lobby) then return end
        for _,name in ipairs(E.MENU) do
            local w=U.valid(lobby[name])
            if w then collapse(w,kept) end
        end
    end)
    return kept
end
function E.show_lobby(kept)
    for _,k in ipairs(kept or {}) do
        local w=U.valid(k.w)
        if w and U.text(w:GetFullName())==k.full then w:SetVisibility(k.vis) end
    end
end
-- online.entry's copy of closet/equip/studio.lua's Studio.load_async: one async load of path with the controller as
-- world context and callback target (UFunction params WorldContextObject, Asset, OnLoaded, LatentInfo). Raises when
-- UE4SS cannot make the call.
function E.load_async(path,uuid)
    local pc=assert(U.controller(),'no player controller')
    local k=U.find(E.KISMET)
    local soft=k:Conv_SoftObjPathToSoftObjRef(k:MakeSoftObjectPath(path))
    k:LoadAsset(pc,soft,{},{Linkage=-1,UUID=uuid,ExecutionFunction=FName('None'),CallbackTarget=pc})
end
-- online.entry's copy of closet/equip/studio.lua's Studio.done_loading: the object at path once it is loaded through
-- (no AsyncLoading internal flag, no RF_NeedLoad), else nil. nil also when UE4SS has no flag tables.
function E.loaded(path)
    local obj=U.valid(StaticFindObject(path))
    local i,f=rawget(_G,'EInternalObjectFlags'),rawget(_G,'EObjectFlags')
    if not (obj and i and f and i.AsyncLoading and f.RF_NeedLoad) then return nil end
    if obj:HasAnyInternalFlags(i.AsyncLoading) or obj:HasAnyFlags(f.RF_NeedLoad) then return nil end
    return obj
end
-- An actor of class at {X, Y, Z} with no turn in the controller's world: the actor and its full name.
function E.spawn(class,at)
    local pc=assert(U.controller(),'no player controller')
    local a=assert(U.valid(pc:GetWorld():SpawnActor(class,at,{Pitch=0,Yaw=0,Roll=0})),'SpawnActor gave nothing')
    return a,U.text(a:GetFullName())
end
-- The holder of the light setting: an SBEnvControlVolume at at whose EnvSettingData keeps env loaded while it is
-- applied (it never joins the blend: see the head of this file).
function E.env(env,at)
    local a,full=E.spawn(U.find(E.ENV_CLASS),at)
    a.EnvSettingData=env
    return a,full
end
-- apply_env puts SB's forced light setting env on every world. unapply_env takes it off every world.
function E.apply_env(env) U.find(E.LIBRARY):ApplySBEnvSettingDataToScene(env) end
function E.unapply_env() U.find(E.LIBRARY):UnApplySBEnvSettingDataToScene() end
-- true when the controller's world is rendered, false when SB turned its rendering off.
function E.world_rendering()
    local pc=assert(U.controller(),'no player controller')
    return U.find(E.STATICS):GetEnableWorldRendering(pc)==true
end
-- The actor spawned as full, destroyed while it is still that object.
function E.destroy(a,full)
    a=U.valid(a)
    if a and U.text(a:GetFullName())==full then a:K2_DestroyActor() end
end
return E
