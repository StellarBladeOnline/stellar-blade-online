-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- core/player.lua: EVE and her controller by their classes (online/modes/nightop/probe.lua's), the fight check's reach
-- of world/maps/matrix13/quest/zone_talks.lua (5000 cm), and the look for a living enemy, in a fight or not.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local function object(fields)
    local o=fields or {}
    o.type=function() return 'UObject' end
    o.IsValid=function() return true end
    return o
end
local classes={}
StaticFindObject=function(path) classes[path]=classes[path] or object({path=path}); return classes[path] end
local function of(class) return object({IsA=function(_,c) return c.path==class end}) end
local eve,pc=of('/Script/SB.SBCharacter'),of('/Script/SB.SBNetworkPlayerController')
package.loaded.UEHelpers={GetPlayer=function() return eve end,GetPlayerController=function() return pc end}
local Player=require('core.player')
assert(Player.her()==eve and Player.controller()==pc)
eve,pc=of('/Script/Engine.Pawn'),of('/Script/Engine.PlayerController')
assert(Player.her()==nil and Player.controller()==nil,'Another class: none')
assert(Player.NEAR==5000 and type(Player.engaged)=='function')
-- enemy: a monster that has not seen her counts, and any body in a fight; not herself, a citizen, a dead or hidden one
-- or one farther away. A body that goes while it is read is passed over. engaged takes only those in a fight.
local U=require('core.unreal')
local function body(x,class,fields)
    fields=fields or {}
    return object({K2_GetActorLocation=function() if fields.gone then error('gone') end return {X=x,Y=0,Z=0} end,
        GetAddress=function() return x+(fields.add or 1) end,InteractionState=fields.st or 0,
        bCharacterHiddenInGame=fields.hidden==true,Controller=object(),IsBattle=function() return fields.fights==true end,
        GetClass=function() return object({GetFName=function() return object({ToString=function() return class end}) end}) end})
end
local her,list=body(0,'CH_P_EVE_01_Blueprint_C'),{}
U.actors_of=function() return list end
local function near(c,m) list={her,c}; return Player.enemy(her,m or 1500) end
list={her}; assert(Player.enemy(her,1500)==false,'EVE is no enemy')
assert(near(body(1400,'CH_M_NA_08_Blueprint_C'))==true)
assert(Player.engaged(her,1500)==false)
assert(near(body(1600,'CH_M_NA_08_Blueprint_C'))==false)
assert(near(body(500,'CH_NPC_Citizen_C'))==false)
assert(near(body(500,'CH_NPC_Rael_Blueprint_C',{fights=true}))==true and Player.engaged(her,1500)==true)
assert(near(body(500,'CH_M_NA_08_Blueprint_C',{st=3}))==false)
assert(near(body(500,'CH_M_NA_08_Blueprint_C',{hidden=true}))==false)
list={body(400,'CH_M_NA_08_Blueprint_C',{gone=true}),body(500,'CH_M_NA_08_Blueprint_C')}
assert(Player.enemy(her,1500)==true)
print('core/player_test: ok')
