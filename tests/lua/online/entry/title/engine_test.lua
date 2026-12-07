-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/entry/title/engine.lua over fake UE4SS objects: SB's black with its arguments and its GUID read; the lines put
-- only on live loading widgets in the viewport; the title's live widgets collapsed and given back as they were, never
-- on another object at a kept address; the title menu's widgets collapsed, the movie left; the loaded-through check;
-- an actor destroyed only while it is the one made.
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
print('online_entry_title_engine_test ok')
