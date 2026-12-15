-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- EVE, her controller and the fight check, moved out of online/modes/nightop/probe.lua and
-- world/maps/matrix13/quest/zone_talks.lua.
local U=require('core.unreal')
local UE=require('UEHelpers')
local Player={}
local function her()
    local eve=U.valid(UE.GetPlayer())
    return eve and eve:IsA(U.find('/Script/SB.SBCharacter')) and eve or nil
end
local function controller()
    local pc=U.valid(UE.GetPlayerController())
    return pc and pc:IsA(U.find('/Script/SB.SBNetworkPlayerController')) and pc or nil
end
-- cm: an engaged enemy farther than this is no fight [inference].
Player.NEAR=5000
-- The cm between here and character c.
local function away(here,c)
    local at=U.value_of(c:K2_GetActorLocation())
    return math.sqrt((at.X-here.X)^2+(at.Y-here.Y)^2+(at.Z-here.Z)^2)
end
-- Whether an enemy within near cm (NEAR unless given) of EVE fights: IsBattle, standing, shown, with a controller.
-- Also online/lobby/sbo.lua's fight check, through main.lua.
local function engaged(eve,near)
    local here=U.value_of(eve:K2_GetActorLocation())
    local mine=U.address(eve)
    for _,c in ipairs((U.actors_of(U.find('/Script/SB.SBCharacter'),'SBCharacter',eve))) do
        local ok,fights=pcall(function()
            if U.address(c)==mine or c:IsBattle()~=true or c.bCharacterHiddenInGame==true then return false end
            local st=c.InteractionState
            return (st==0 or st==1) and U.valid(c.Controller)~=nil and away(here,c)<=(near or Player.NEAR)
        end)
        if ok and fights then return true end
    end
    return false
end
-- Whether a living enemy is within near cm of EVE, one that has not seen her too: standing, shown, and in a fight or
-- of a monster class (SB names those blueprints CH_M_...). One list of the characters a call, the distance read first.
local function enemy(eve,near)
    local here=U.value_of(eve:K2_GetActorLocation())
    local mine=U.address(eve)
    for _,c in ipairs((U.actors_of(U.find('/Script/SB.SBCharacter'),'SBCharacter',eve))) do
        local ok,is=pcall(function()
            if U.address(c)==mine or away(here,c)>near or c.bCharacterHiddenInGame==true then return false end
            local st=c.InteractionState
            return (st==0 or st==1) and (c:IsBattle()==true or U.text(c:GetClass():GetFName()):find('^CH_M_')~=nil)
        end)
        if ok and is then return true end
    end
    return false
end
Player.her,Player.controller,Player.engaged,Player.enemy=her,controller,engaged,enemy
return Player
