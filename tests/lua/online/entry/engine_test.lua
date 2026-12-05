-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- online/entry/engine.lua's E.menu over a fake FindAllOf: the class default object and the widget-tree template come
-- before the live menu in the object array; only the live one (its full name holds the GameEngine outer) is kept. No
-- live menu gives nil; invalid objects and an empty walk give nil.
package.path='mod/StellarCoop/Scripts/?.lua;'..package.path
package.loaded.UEHelpers={GetPlayer=function() return nil end}
local function widget(full,valid)
    return {type=function() return 'UObject' end,IsValid=function() return valid~=false end,
        GetFullName=function() return full end,GetFName=function() return full:match('[.:]([^.:]+)$') end}
end
local CDO=widget('WB_Lobby_Menu_Set_C /Game/Art/UI/Widget/Lobby/WB_Lobby_Menu_Set.Default__WB_Lobby_Menu_Set_C')
local TEMPLATE=widget('WB_Lobby_Menu_Set_C /Game/Art/UI/Widget/Lobby/WB_Lobby.WB_Lobby_C:WidgetTree.WB_Lobby_Menu_Set')
local DEAD=widget('WB_Lobby_Menu_Set_C /Engine/Transient.GameEngine_0:GameInstance_0.WB_Lobby_C_1.WidgetTree.'
    ..'WB_Lobby_Menu_Set',false)
local LIVE=widget('WB_Lobby_Menu_Set_C /Engine/Transient.GameEngine_0:GameInstance_0.WB_Lobby_C_0.WidgetTree.'
    ..'WB_Lobby_Menu_Set')
local list
FindAllOf=function(name) assert(name=='WB_Lobby_Menu_Set_C'); return list end
local E=require('online.entry.engine')

list={CDO,TEMPLATE,DEAD,LIVE}
assert(E.menu()==LIVE,'The live menu, not the template first in the list')
list={CDO,TEMPLATE}
assert(E.menu()==nil,'Templates only: no menu')
list={DEAD}
assert(E.menu()==nil,'An invalid live menu is skipped')
list=nil
assert(E.menu()==nil,'Nothing in memory')
print('engine_test ok')
