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
-- - SB's async load: UKismetSystemLibrary::LoadAsset (exec 0x14482ba40) makes a latent action whose constructor
--   0x1442bfcb0 calls RequestAsyncLoad 0x1445c5440 ("RequestAsyncLoad SingleDelegate"): the load starts in the call.
-- - The probes of the creator's black (2026-12-06): UserWidget IsInViewport, APlayerCameraManager GetCameraLocation,
--   GetCameraRotation and GetFOVAngle, GameplayStatics IsGamePaused, GetGlobalTimeDilation and GetTimeSeconds, AActor
--   K2_GetComponentsByClass (the exe has no GetComponentsByClass): names read in the exe's strings. The engine fade
--   fields (FadeAmount and the rest) are no UPROPERTY in this build: sbo_title_fade reads them natively.
-- - The light probe (2026-12-07): KismetMaterialParameterCollectionLibrary GetScalarParameterValue and
--   GetVectorParameterValue (exe strings) on /Game/Art/FX/MPC/GlobalMaterialParameterCollection, SB's only lighting
--   collection, written each frame by 0x1423404a0. Its parameter names are read in the pak's ScalarParameters and
--   VectorParameters.
local U=require('core.unreal')
local E={}
E.LIBRARY='/Script/SB.Default__SBBlueprintLibrary'
E.KISMET='/Script/Engine.Default__KismetSystemLibrary'
E.LOADING='WB_Loading_Basic_C'
E.LOBBY={'WB_Lobby_C','WB_Lobby_Background_C'}
E.MENU={'WB_Lobby_Menu_Set','Image_Eve_NewLogo','TextBlock_version','WB_Common_Indicator'}
E.ENV_CLASS='/Script/SB.SBEnvControlVolume'
E.STATICS='/Script/Engine.Default__GameplayStatics'
E.CAMERA='/Script/Engine.CameraComponent'
E.MESH='/Script/Engine.StaticMeshComponent'
E.LIGHT='/Script/Engine.LightComponent'
E.POINT='/Script/Engine.PointLight'
E.MPC_LIBRARY='/Script/Engine.Default__KismetMaterialParameterCollectionLibrary'
E.MPC='/Game/Art/FX/MPC/GlobalMaterialParameterCollection.GlobalMaterialParameterCollection'
E.MPC_SCALARS={'MainLightIntensity','SkyLightIntensity','ExposureCompensation','EV100','BloomIntensity'}
E.MPC_VECTORS={'SkyLightColor','MainLightColor'}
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
-- The title's live widgets SB shows again while the creator is open collapsed again; a new one joins kept (its own
-- visibility kept). The classes collapsed again.
function E.hold_lobby(kept)
    local again={}
    for _,class in ipairs(E.LOBBY) do
        U.each(FindAllOf(class) or {},function(_,w)
            w=U.valid(w)
            if not live(w) or U.value_of(w:GetVisibility())==COLLAPSED then return end
            local full,known=U.text(w:GetFullName()),false
            for _,k in ipairs(kept) do known=known or k.full==full end
            if known then w:SetVisibility(COLLAPSED) else collapse(w,kept) end
            again[#again+1]=class
        end)
    end
    return again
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
-- The light volume beside the stage: an SBEnvControlVolume with env's settings.
function E.env(env,at,scale,priority,radius)
    local a,full=E.spawn(U.find(E.ENV_CLASS),at)
    a.EnvSettingData,a.Priority,a.VolumeRadius=env,priority,radius
    a:SetActorScale3D({X=scale,Y=scale,Z=scale})
    return a,full
end
-- The actor spawned as full, destroyed while it is still that object.
function E.destroy(a,full)
    a=U.valid(a)
    if a and U.text(a:GetFullName())==full then a:K2_DestroyActor() end
end
-- The probes of the creator's black on the title (online/entry/title/stage.lua logs them). Each gives one line and
-- raises when UE4SS cannot read it. GetFullName gives the class name first.
local function short(o) return U.text(o:GetFullName()):match('^%S+') end
-- Every live UserWidget in the viewport: its class, ESlateVisibility and IsVisible. Its z-order is no UPROPERTY.
function E.probe_widgets()
    local out={}
    U.each(FindAllOf('UserWidget') or {},function(_,w)
        w=U.valid(w)
        if not (live(w) and w:IsInViewport()) then return end
        local vis=tostring(U.value_of(w:GetVisibility()))
        out[#out+1]=('%s %s %s'):format(short(w),vis,w:IsVisible() and 'shown' or 'hidden')
    end)
    return #out..' widgets in the viewport: '..table.concat(out,', ')
end
-- The view target and where the camera manager puts the camera (APlayerCameraManager UFunctions GetCameraLocation,
-- GetCameraRotation, GetFOVAngle).
function E.probe_view()
    local pc=assert(U.controller(),'no player controller')
    local view=U.valid(pc:GetViewTarget())
    local m=assert(U.valid(pc.PlayerCameraManager),'no camera manager')
    local at,r=U.value_of(m:GetCameraLocation()),U.value_of(m:GetCameraRotation())
    return ('view target %s, camera at %.0f %.0f %.0f, pitch %.1f, yaw %.1f, FOV %.1f'):format(
        view and U.text(view:GetFullName()) or 'none',at.X,at.Y,at.Z,r.Pitch,r.Yaw,m:GetFOVAngle())
end
-- The controller's world, its WorldSettings' class, the world the game viewport draws, the world rendering, the pause,
-- the time dilation and the world time.
function E.probe_world()
    local pc=assert(U.controller(),'no player controller')
    local world=assert(U.valid(pc:GetWorld()),'no world')
    local here,settings,drawn=U.address(world),'none','none'
    U.each(FindAllOf('WorldSettings') or {},function(_,a)
        a=U.valid(a)
        if a and U.address(a:GetWorld())==here then settings=short(a) end
    end)
    U.each(FindAllOf('GameViewportClient') or {},function(_,v)
        v=U.valid(v)
        local w=v and U.valid(v.World)
        if w then drawn=U.address(w)==here and 'this world' or U.text(w:GetFullName()) end
    end)
    local s=U.find(E.STATICS)
    return ('world %s, settings %s, viewport draws %s, rendering %s, paused %s, dilation %.2f, time %.2f s'):format(
        U.text(world:GetFullName()),settings,drawn,s:GetEnableWorldRendering(pc) and 'on' or 'off',
        tostring(s:IsGamePaused(pc)),s:GetGlobalTimeDilation(pc),s:GetTimeSeconds(pc))
end
-- SB's global lighting collection as the frame sees it: its scalars, then its colours (R G B).
function E.probe_light()
    local pc=assert(U.controller(),'no player controller')
    local mpc=assert(U.valid(U.find(E.MPC)),'GlobalMaterialParameterCollection not in memory')
    local k=U.find(E.MPC_LIBRARY)
    local out={}
    for _,n in ipairs(E.MPC_SCALARS) do
        out[#out+1]=('%s %.3f'):format(n,k:GetScalarParameterValue(pc,mpc,FName(n)))
    end
    for _,n in ipairs(E.MPC_VECTORS) do
        local c=U.value_of(k:GetVectorParameterValue(pc,mpc,FName(n)))
        out[#out+1]=('%s %.3f %.3f %.3f'):format(n,c.R,c.G,c.B)
    end
    return table.concat(out,', ')
end
local MOBILITY={[0]='static','stationary','movable'}
-- The stage actor a: where it is, hidden or not, its static meshes shown, then each light with its mobility,
-- visibility and intensity.
function E.probe_studio(a)
    a=assert(U.valid(a),'no stage actor')
    local lights,shown,meshes={},0,0
    U.each(a:K2_GetComponentsByClass(U.find('/Script/Engine.LightComponent')),function(_,c)
        c=U.valid(c)
        if not c then return end
        local m=U.value_of(c.Mobility)
        lights[#lights+1]=('%s %s %s %.0f'):format(U.text(c:GetFName()),MOBILITY[m] or tostring(m),
            c:IsVisible() and 'shown' or 'hidden',c.Intensity)
    end)
    U.each(a:K2_GetComponentsByClass(U.find('/Script/Engine.StaticMeshComponent')),function(_,c)
        c=U.valid(c)
        if not c then return end
        meshes=meshes+1
        if c:IsVisible() then shown=shown+1 end
    end)
    local at=U.value_of(a:K2_GetActorLocation())
    return ('stage at %.0f %.0f %.0f, hidden %s, %d of %d meshes shown, %d lights: %s'):format(at.X,at.Y,at.Z,
        tostring(a.bHidden),shown,meshes,#lights,table.concat(lights,', '))
end
-- The probe steps of the creator's black on the title (online/entry/title/stage.lua runs one a creator open and undoes
-- it at the close). Engine UFunctions only: AActor K2_GetActorLocation, K2_SetActorLocation, K2_GetComponentsByClass,
-- K2_DestroyActor; UPrimitiveComponent SetHiddenInGame; USceneComponent SetMobility; ULightComponent SetIntensity;
-- UPointLightComponent SetAttenuationRadius; UCameraComponent PostProcessBlendWeight and PostProcessSettings; SB's
-- ApplySBEnvSettingDataToScene and UnApplySBEnvSettingDataToScene (exec 0x142660980 and 0x142660870, read 2026-12-06).
-- The view target and its location.
function E.view()
    local pc=assert(U.controller(),'no player controller')
    local v=assert(U.valid(pc:GetViewTarget()),'no view target')
    local at=U.value_of(v:K2_GetActorLocation())
    return v,{X=at.X,Y=at.Y,Z=at.Z}
end
function E.place(a,at) assert(U.valid(a),'no actor'):K2_SetActorLocation(at,false,{},false) end
-- Each shown static mesh of the stage a hidden: the meshes it hid, for E.unhide.
function E.hide_meshes(a)
    local hid={}
    U.each(assert(U.valid(a),'no stage actor'):K2_GetComponentsByClass(U.find(E.MESH)),function(_,c)
        c=U.valid(c)
        if c and c:IsVisible() then c:SetHiddenInGame(true,false); hid[#hid+1]=c end
    end)
    return hid
end
function E.unhide(hid) for _,c in ipairs(hid) do c=U.valid(c); if c then c:SetHiddenInGame(false,false) end end end
-- The view camera's exposure held at 1 with a bias (on), or its post process blend set back to 0. The values read back.
function E.exposure(on,bias)
    local v=E.view()
    local cam=nil
    U.each(v:K2_GetComponentsByClass(U.find(E.CAMERA)),function(_,c) cam=cam or U.valid(c) end)
    assert(cam,'the view target has no camera')
    local pp=cam.PostProcessSettings
    pp.bOverride_AutoExposureMinBrightness,pp.AutoExposureMinBrightness=on,1
    pp.bOverride_AutoExposureMaxBrightness,pp.AutoExposureMaxBrightness=on,1
    pp.bOverride_AutoExposureBias,pp.AutoExposureBias=on,bias
    cam.PostProcessBlendWeight=on and 1 or 0
    pp=cam.PostProcessSettings
    return ('blend %.2f, min %s %.2f, max %s %.2f, bias %s %.2f'):format(cam.PostProcessBlendWeight,
        tostring(pp.bOverride_AutoExposureMinBrightness),pp.AutoExposureMinBrightness,
        tostring(pp.bOverride_AutoExposureMaxBrightness),pp.AutoExposureMaxBrightness,
        tostring(pp.bOverride_AutoExposureBias),pp.AutoExposureBias)
end
-- A movable point light of our own at at (default lighting channel 0): the actor and its full name.
function E.lamp(at,intensity,radius)
    local a,full=E.spawn(U.find(E.POINT),at)
    U.each(a:K2_GetComponentsByClass(U.find(E.LIGHT)),function(_,c)
        c=U.valid(c)
        if not c then return end
        c:SetMobility(2)
        c:SetIntensity(intensity)
        c:SetAttenuationRadius(radius)
    end)
    return a,full
end
function E.apply_env(env) U.find(E.LIBRARY):ApplySBEnvSettingDataToScene(env) end
function E.unapply_env() U.find(E.LIBRARY):UnApplySBEnvSettingDataToScene() end
return E
