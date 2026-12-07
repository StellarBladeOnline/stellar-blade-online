-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/entry/title/engine.lua over fake UE4SS objects: SB's black with its arguments and its GUID read; the lines put
-- only on live loading widgets in the viewport; the title's live widgets collapsed and given back as they were, never
-- on another object at a kept address; the title menu's widgets collapsed, the movie left; the loaded-through check;
-- an actor destroyed only while it is the one made; the title's widgets SB shows again collapsed again (a new one
-- kept with its own visibility); the probe lines, SB's lighting collection among them.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
package.loaded.UEHelpers={GetPlayerController=function() return nil end}
local function obj(full,more)
    local o={full=full,valid=true}
    o.type=function() return 'UObject' end
    o.IsValid=function() return o.valid end
    o.GetFullName=function() return o.full end
    for k,v in pairs(more or {}) do o[k]=v end
    return o
end
local guid,args={A=0,B=0,C=7,D=0},nil
local lib=obj('Default__SBBlueprintLibrary',{LoadingScreenFadeAuto=function(_,...) args={...}; return guid end})
local objects={['/Script/SB.Default__SBBlueprintLibrary']=lib}
StaticFindObject=function(path) return objects[path] end
local lists={}
FindAllOf=function(class) return lists[class] end
local E=require('online.entry.title.engine')

assert(E.black(120,0.5)==true)
assert(table.concat(args,',')=='120,0.5,0,1,0.5,1,0,5',table.concat(args,','))
guid={A=0,B=0,C=0,D=0}
assert(E.black(1,0)==false,'A zero GUID: no black')

local function widget(full,inview)
    local w=obj(full,{IsInViewport=function() return inview end})
    w.TextBlock_Tip=obj(full..'.Tip',{SetText=function(_,t) w.text=t end})
    return w
end
FText=function(s) return 'FText('..s..')' end
local live=widget('WB_Loading_Basic_C /Engine/Transient.GameEngine_0:GameInstance_0.WB_Loading_Basic_C_3',true)
local pooled=widget('WB_Loading_Basic_C /Engine/Transient.GameEngine_0:GameInstance_0.WB_Loading_Basic_C_2',false)
local cdo=widget('WB_Loading_Basic_C /Game/Art/UI/Widget/Loading/WB_Loading_Basic.Default__WB_Loading_Basic_C',true)
lists.WB_Loading_Basic_C={cdo,pooled,live}
assert(E.tip('Hi')==1 and live.text=='FText(Hi)' and pooled.text==nil and cdo.text==nil)
lists.WB_Loading_Basic_C=nil
assert(E.tip('Hi')==0)

local function lobby(full,vis)
    local w=obj(full)
    w.vis=vis
    w.GetVisibility=function() return w.vis end
    w.SetVisibility=function(_,v) w.vis=v end
    return w
end
local menu=lobby('WB_Lobby_C /Engine/Transient.GameEngine_0:GameInstance_0.WB_Lobby_C_0',4)
local back=lobby('WB_Lobby_Background_C /Engine/Transient.GameEngine_0:GameInstance_0.WB_Lobby_Background_C_0',0)
local tpl=lobby('WB_Lobby_C /Game/Art/UI/Widget/Lobby/WB_Lobby.Default__WB_Lobby_C',0)
lists.WB_Lobby_C,lists.WB_Lobby_Background_C={tpl,menu},{back}
local kept=E.hide_lobby()
assert(#kept==2 and menu.vis==1 and back.vis==1 and tpl.vis==0)
back.full='Other /Engine/Transient.GameEngine_0:Something' -- Another object at the kept address.
E.show_lobby(kept)
assert(menu.vis==4 and back.vis==1,'Given back as it was; never on another object')
-- Held: a kept widget SB showed again collapsed (its first visibility kept), a new one added, a collapsed one left.
back.full,back.vis='WB_Lobby_Background_C /Engine/Transient.GameEngine_0:GameInstance_0.WB_Lobby_Background_C_0',0
kept=E.hide_lobby()
back.vis=0 -- SB showed it again.
local fresh=lobby('WB_Lobby_Background_C /Engine/Transient.GameEngine_0:GameInstance_0.WB_Lobby_Background_C_1',3)
lists.WB_Lobby_Background_C={back,fresh}
local again=E.hold_lobby(kept)
assert(table.concat(again,',')=='WB_Lobby_Background_C,WB_Lobby_Background_C' and back.vis==1 and fresh.vis==1)
assert(#kept==3 and kept[2].vis==0 and kept[3].vis==3,'Its first visibility kept; the new one added')
assert(#E.hold_lobby(kept)==0 and #kept==3,'Nothing shown again: nothing done')
E.show_lobby(kept)
assert(menu.vis==4 and back.vis==0 and fresh.vis==3)
lists.WB_Lobby_Background_C={back}

-- The title menu: the four widgets of each live WB_Lobby_C collapsed (never the movie), given back as they were.
local parts={}
for _,name in ipairs({'WB_Lobby_Menu_Set','Image_Eve_NewLogo','TextBlock_version','WB_Common_Indicator','BinkMedia'}) do
    parts[name]=lobby(menu.full..'.WidgetTree.'..name,4)
    menu[name]=parts[name]
end
menu.vis=4
local tpl_set=lobby(tpl.full..'.WidgetTree.WB_Lobby_Menu_Set',4)
tpl.WB_Lobby_Menu_Set=tpl_set
kept=E.hide_menu()
assert(#kept==4 and parts.WB_Lobby_Menu_Set.vis==1 and parts.Image_Eve_NewLogo.vis==1
    and parts.TextBlock_version.vis==1 and parts.WB_Common_Indicator.vis==1,#kept)
assert(parts.BinkMedia.vis==4 and menu.vis==4 and tpl_set.vis==4,'The movie, the lobby and the template untouched')
E.show_lobby(kept)
assert(parts.WB_Lobby_Menu_Set.vis==4 and parts.WB_Common_Indicator.vis==4)
lists.WB_Lobby_C=nil
assert(#E.hide_menu()==0)

EInternalObjectFlags,EObjectFlags={AsyncLoading=1},{RF_NeedLoad=2}
local loading=true
local class=obj('BlueprintGeneratedClass /Game/GameDesign/Level/Studio/BP_Studio_GameMenu.BP_Studio_GameMenu_C',{
    HasAnyInternalFlags=function() return loading end,HasAnyFlags=function() return false end})
objects['/Game/GameDesign/Level/Studio/BP_Studio_GameMenu.BP_Studio_GameMenu_C']=class
assert(E.loaded('/Game/GameDesign/Level/Studio/BP_Studio_GameMenu.BP_Studio_GameMenu_C')==nil,'Still loading')
loading=false
assert(E.loaded('/Game/GameDesign/Level/Studio/BP_Studio_GameMenu.BP_Studio_GameMenu_C')==class)
assert(E.loaded('/Game/Nothing.Nothing')==nil)

local destroyed=0
local actor=obj('BP_Studio_GameMenu_C /Game/Lobby/Lobby.Lobby:PersistentLevel.BP_Studio_GameMenu_C_0',{
    K2_DestroyActor=function() destroyed=destroyed+1 end})
E.destroy(actor,'BP_Studio_GameMenu_C /Game/Lobby/Lobby.Lobby:PersistentLevel.BP_Studio_GameMenu_C_1')
assert(destroyed==0,'Another object at the address')
E.destroy(actor,actor.full)
assert(destroyed==1)
actor.valid=false
E.destroy(actor,actor.full)
assert(destroyed==1)

-- The probes: the live widgets in the viewport only; the stage's lights with their mobility.
lists.UserWidget={widget(live.full,true),pooled,cdo}
lists.UserWidget[1].GetVisibility=function() return 4 end
lists.UserWidget[1].IsVisible=function() return true end
assert(E.probe_widgets()=='1 widgets in the viewport: WB_Loading_Basic_C 4 shown',E.probe_widgets())
objects['/Script/Engine.LightComponent']=obj('Class /Script/Engine.LightComponent')
objects['/Script/Engine.StaticMeshComponent']=obj('Class /Script/Engine.StaticMeshComponent')
local function part(name,shown,more)
    return obj(name,setmetatable({GetFName=function() return name end,IsVisible=function() return shown end},
        {__index=more}))
end
local stage=obj('BP_Studio_GameMenu_C /Game/Lobby/Lobby.Lobby:PersistentLevel.BP_Studio_GameMenu_C_0',{bHidden=false,
    K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end,
    K2_GetComponentsByClass=function(_,c)
        if c.full:find('Light',1,true) then
            local l=part('Stage_Light_01',true)
            l.Mobility,l.Intensity=2,4000
            return {l}
        end
        return {part('Floor',true),part('Wall',false)}
    end})
assert(E.probe_studio(stage)=='stage at 0 0 0, hidden false, 1 of 2 meshes shown, 1 lights: '
    ..'Stage_Light_01 movable shown 4000',E.probe_studio(stage))
-- The probe steps' calls: the world probe finds GameplayStatics; the view target moved; the stage's shown meshes
-- hidden then shown; the camera's exposure written and read back; our own lamp made movable with its settings.
objects['/Script/Engine.Default__GameplayStatics']=obj('Default__GameplayStatics',{
    GetEnableWorldRendering=function() return true end,IsGamePaused=function() return false end,
    GetGlobalTimeDilation=function() return 1 end,GetTimeSeconds=function() return 12 end})
lists.WorldSettings,lists.GameViewportClient=nil,nil
local here=obj('World /Game/Lobby/Lobby.Lobby',{GetAddress=function() return 0x1000 end})
local view=obj('Actor /Game/Lobby/Lobby.Lobby:PersistentLevel.Actor_7',{
    at={X=-304,Y=18,Z=541},K2_GetActorLocation=function(self) return self.at end,
    K2_SetActorLocation=function(self,at) self.at=at end})
local cam=obj('CameraComponent /Game/Lobby/Lobby.Lobby:PersistentLevel.Actor_7.Camera',{
    PostProcessBlendWeight=0,PostProcessSettings={AutoExposureBias=0}})
view.K2_GetComponentsByClass=function() return {cam} end
local steps_pc=obj('PC',{GetWorld=function() return here end,GetViewTarget=function() return view end,
    IsA=function() return true end})
package.loaded.UEHelpers.GetPlayerController=function() return steps_pc end
objects['/Script/Engine.PlayerController']=obj('Class /Script/Engine.PlayerController')
assert(E.probe_world():find('rendering on, paused false, dilation 1.00, time 12.00 s',1,true),E.probe_world())
-- SB's lighting collection read through the engine library, the controller as world context.
assert(not pcall(E.probe_light),'Without the collection in memory the probe says why')
local mpc=obj('MaterialParameterCollection /Game/Art/FX/MPC/GlobalMaterialParameterCollection')
objects[E.MPC]=mpc
FName=function(s) return s end
objects[E.MPC_LIBRARY]=obj('Default__KismetMaterialParameterCollectionLibrary',{
    GetScalarParameterValue=function(_,ctx,c,n) assert(ctx==steps_pc and c==mpc); return n=='EV100' and 9.5 or 0 end,
    GetVectorParameterValue=function(_,_,_,n) return {R=0.066,G=0.084,B=n=='SkyLightColor' and 0.115 or 0} end})
assert(E.probe_light()=='MainLightIntensity 0.000, SkyLightIntensity 0.000, ExposureCompensation 0.000, '
    ..'EV100 9.500, BloomIntensity 0.000, SkyLightColor 0.066 0.084 0.115, MainLightColor 0.066 0.084 0.000',
    E.probe_light())
local v,at=E.view()
assert(v==view and at.X==-304 and at.Z==541)
E.place(v,{X=-1104,Y=18,Z=741})
assert(view.at.X==-1104 and view.at.Z==741)
objects['/Script/Engine.CameraComponent']=obj('Class /Script/Engine.CameraComponent')
assert(E.exposure(true,3)=='blend 1.00, min true 1.00, max true 1.00, bias true 3.00',E.exposure(true,3))
assert(E.exposure(false,0):find('blend 0.00, min false',1,true))
local function mesh(name,shown)
    local m=obj(name,{shown=shown})
    m.IsVisible=function() return m.shown end
    m.SetHiddenInGame=function(_,hide) m.shown=not hide end
    return m
end
local floor,wall=mesh('Floor',true),mesh('Wall',false)
objects['/Script/Engine.StaticMeshComponent']=obj('Class /Script/Engine.StaticMeshComponent')
local stage=obj('BP_Studio_GameMenu_C S',{K2_GetComponentsByClass=function() return {floor,wall} end})
local hid=E.hide_meshes(stage)
assert(#hid==1 and not floor.shown and not wall.shown)
E.unhide(hid)
assert(floor.shown and not wall.shown,'Only the meshes it hid come back')
local made={}
local lampc=obj('PointLightComponent L.Light',{SetMobility=function(_,m) made.mobility=m end,
    SetIntensity=function(_,i) made.intensity=i end,SetAttenuationRadius=function(_,r) made.radius=r end})
here.SpawnActor=function(_,class,where)
    return obj('PointLight /Game/Lobby/Lobby.Lobby:PersistentLevel.PointLight_0',{class=class,at=where,
        K2_GetComponentsByClass=function() return {lampc} end})
end
objects['/Script/Engine.PointLight']=obj('Class /Script/Engine.PointLight')
objects['/Script/Engine.LightComponent']=obj('Class /Script/Engine.LightComponent')
local la=E.lamp({X=-4,Y=18,Z=541},50000,3000)
assert(la.at.X==-4 and made.mobility==2 and made.intensity==50000 and made.radius==3000)
print('online_entry_title_engine_test ok')
