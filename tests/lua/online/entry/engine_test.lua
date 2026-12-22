-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/entry/engine.lua's E.menu over a fake FindAllOf: the class default object and the widget-tree template come
-- before the live menu in the object array; only the live one (its full name holds the GameEngine outer) is kept. No
-- live menu gives nil; invalid objects and an empty walk give nil. E.continue: NotifyBlueprint('OnActionContinue') on
-- the live WB_Lobby_C only; none live is refused with why. E.zone_index: the index of a name the game has, nil for one
-- it has not made, found and never added. E.pawn: EVE hidden and her movement off, then shown and walking; shown on the
-- Online map (here) she never walks; no EVE or no CharacterMovement is refused with why. E.moving: MovementMode not 0.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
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
local list,lobbies
FindAllOf=function(name)
    if name=='WB_Lobby_C' then return lobbies end
    assert(name=='WB_Lobby_Menu_Set_C')
    return list
end
local E=require('online.entry.engine')

list={CDO,TEMPLATE,DEAD,LIVE}
assert(E.menu()==LIVE,'The live menu, not the template first in the list')
list={CDO,TEMPLATE}
assert(E.menu()==nil,'Templates only: no menu')
list={DEAD}
assert(E.menu()==nil,'An invalid live menu is skipped')
list=nil
assert(E.menu()==nil,'Nothing in memory')

local told={}
local function lobby(full)
    local w=widget(full)
    w.NotifyBlueprint=function(self,word) told[#told+1]={self,word} end
    return w
end
local LOBBY_CDO=lobby('WB_Lobby_C /Game/Art/UI/Widget/Lobby/WB_Lobby.Default__WB_Lobby_C')
local LOBBY=lobby('WB_Lobby_C /Engine/Transient.GameEngine_0:GameInstance_0.WB_Lobby_C_0')
lobbies={LOBBY_CDO}
local ok,why=E.continue()
assert(ok==false and why=='no live WB_Lobby_C' and #told==0)
lobbies={LOBBY_CDO,LOBBY}
assert(E.continue()==true and #told==1 and told[1][1]==LOBBY and told[1][2]=='OnActionContinue')
-- zone_index: the index of Zone_SBO_Online once its row made the name; nil before.
EFindName={FNAME_Find=0}
local made={Zone_SBO_Online=4321}
FName=function(alias,how)
    assert(how==EFindName.FNAME_Find,'A find, never an add')
    local index=made[alias] or 0
    return {type=function() return 'UObject' end,IsValid=function() return true end,
        ToString=function() return index>0 and alias or 'None' end,GetComparisonIndex=function() return index end}
end
assert(E.zone_index('Zone_SBO_Online')==4321)
-- Then the FName's number: SB keeps the last _<digits> there, plus 1. Not with a leading 0 or with no _ before them.
made.Zone_WLA_10,made.Zone_WLA_0,made.Zone_ME_01,made.Zone_DED10=7,7,8,9
for alias,want in pairs({Zone_SBO_Online=0,Zone_WLA_10=11,Zone_WLA_0=1,Zone_ME_01=0,Zone_DED10=0}) do
    local index,number=E.zone_index(alias)
    assert(index==made[alias] and number==want,alias..' '..tostring(number))
end
made.Zone_SBO_Online=nil
assert(E.zone_index('Zone_SBO_Online')==nil,'a name not made yet has no index')
-- pawn: EVE hidden and held (DisableMovement), then shown and walking (MOVE_Walking 1).
local did={}
local move={type=function() return 'UObject' end,IsValid=function() return true end,
    DisableMovement=function() did[#did+1]='none' end,
    SetMovementMode=function(_,m,c) did[#did+1]='mode '..m..' '..c end}
local eve={type=function() return 'UObject' end,IsValid=function() return true end,CharacterMovement=move,
    SetActorHiddenInGame=function(_,on) did[#did+1]='hidden '..tostring(on) end}
local ok2,why2=E.pawn(true)
assert(ok2==false and why2=='no EVE in the world' and #did==0)
package.loaded.UEHelpers.GetPlayer=function() return eve end
assert(E.pawn(true)==true and E.pawn(false)==true)
assert(table.concat(did,',')=='hidden true,none,hidden false,mode 1 0',table.concat(did,','))
did={}
assert(E.pawn(true,true)==true and E.pawn(false,true)==true)
assert(table.concat(did,',')=='hidden true,none,hidden false','on the Online map she is never asked to walk: '
    ..table.concat(did,','))
move.MovementMode=0
assert(E.moving()==false)
move.MovementMode=1
assert(E.moving()==true)
eve.CharacterMovement=nil
ok2,why2=E.pawn(true)
assert(ok2==false and why2=='EVE has no CharacterMovement')
assert(E.moving()==nil)
print('engine_test ok')
