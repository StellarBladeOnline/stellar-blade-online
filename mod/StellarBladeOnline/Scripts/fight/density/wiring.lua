-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Enemy density (fight/density/): more enemies from Dusk on or in a group in a memory mission of the
-- Online save, by the tier of the run in play and the players in it (group.lua). A coop save never gets them.
-- density.lua decides; this file is its game side (g below). The run comes from story.escalation's
-- escalation export, an SP trip or Night Operation's run from online.modes.sp's sp_world export (busy()). Its own loop
-- on the game thread ticks it every 250 ms, set up from the game thread's queue once the runtime's loops run; it does
-- nothing after sbo off or while the module is off. sbo density is commands.lua's. Its lines go to UE4SS.log as
-- [SBO][DENS].
return {
uses={'story.escalation','online.modes.sp'},
exports={'density'},
new=function(M)
local print=M.print
local log=function(m) print('[SBO][DENS] '..tostring(m)..'\n') end
local U=require('core.unreal')
local Player=require('core.player')
local Link=require('core.link')
local settle=require('fight.density.settle')
local Density=require('fight.density.density')
local count_players=require('fight.density.group').new(Link.solo)
local world=require('main.loader').view(M,'sp_world') -- Its stub while that module is off: never busy.
local SPAWN='/Game/Local/Data/EventSpawnTable.EventSpawnTable'
local CHARACTER='/Game/Local/Data/CharacterTable.CharacterTable'
-- NavigationSystemV1's static calls. EXTENT: how far from a point they look for the navmesh (cm across, then up or
-- down); TALL when EXTENT finds no floor: fight.density's copy of online/modes/nightop/run.lua's navmesh.
local NAV='/Script/NavigationSystem.Default__NavigationSystemV1'
local EXTENT,TALL={X=100,Y=100,Z=500},{X=100,Y=100,Z=1500}
local function place_of(actor)
    local v=U.value_of(actor:K2_GetActorLocation())
    return {X=v.X,Y=v.Y,Z=v.Z}
end
local function count(array)
    local c=0
    U.each(array,function() c=c+1 end)
    return c
end
local characters={} -- CharacterTable rows by name: {chr, type, rank}, read once a Lua load.
local function character(alias)
    local c=characters[alias]
    if c==nil then
        local r=U.value_of(U.find(CHARACTER):FindRow(alias))
        c=r and {chr=math.tointeger(U.value_of(r.Id)),type=U.value_of(r.ActorType),rank=U.text(r.Rank)} or false
        characters[alias]=c
    end
    return c or nil
end
-- Fight.classes' copy of main/ui.lua's cutscene read, without its down check: a theater plays or EVE is held by a
-- level sequence.
local function cutscene()
    local theater=('\n'..(M.link and M.link.status() or '')):match('theater=(%S+)')
    if theater and theater~='none' and theater~='fault' then return true end
    local read,held=pcall(function() return Player.her():IsAttachedToLevelSequenceWithoutPlayable()==true end)
    return read and held
end
local nav=nil -- NavigationSystemV1's default object, found once.
local g={
    hold=function()
        if not M.link then return 'native' end
        local mode=M.link.mode()
        if mode=='guest' then return 'guest' end -- The host's game makes the extras of a shared mission.
        if Link.solo((M.link.zone())) then return 'solo' end -- First: density.lua forgets the extras at it.
        if world.busy() then return 'busy' end
        if M.photo_state()~='0' then return 'photo' end
        if cutscene() then return 'cutscene' end
        return nil
    end,
    -- The tier of the run in play; nil with none, on a coop save and while that module is off.
    tier=function()
        if M.online()~=true then return nil end
        local r=M.escalation.member() or M.escalation.in_play()
        return r and r.tier
    end,
    players=function() return M.link.mode()=='host' and count_players(M.link) or 1 end,
    -- The world's address (a load can make a new one with the same zone and count), the zone and our zone resets (camp
    -- rest, death) from the engine line, as online/group/group.lua reads them; nil
    -- with no area (no engine line, or the world and SB's logic name different zones).
    epoch=function()
        local _,area=M.link.zone()
        if not area then return nil end
        local resets=('\n'..(M.link.status() or '')):match('\nengine=[^\r\n]* rest=(%d+):')
        local eve=Player.her()
        local here=eve and U.valid(eve:GetWorld())
        if not here then return nil end
        return string.format('%x:%s:%s',U.address(here),area,resets or '0')
    end,
    eve=function()
        local eve=Player.her()
        return eve and place_of(eve) or nil
    end,
    names=function()
        local list={}
        U.find(SPAWN):ForEachRow(function(key) list[#list+1]=U.text(key) end)
        return list
    end,
    row=function(name)
        local r=assert(U.value_of(U.find(SPAWN):FindRow(name)),'no row')
        local out={id=math.tointeger(U.value_of(r.Id)),point=U.text(r.SpawnPointName),
            spawn_type=U.value_of(r.SpawnType),save_type=U.value_of(r.SaveType),
            keep=U.value_of(r.bResetZoneKeepObject)==true,
            events=count(r.EventOnSpawning)+count(r.EventOnDead)+count(r.EventOnBattle)
                +count(r.EventFirstTimeOnBattle)+count(r.ConditionsTrigger),
            achievements=count(r.CheckAchievements),tag=U.text(r.TagName)~='None',effects={}}
        U.each(r.SpawnEffectList,function(_,e) out.effects[#out.effects+1]=U.text(e) end)
        U.each(r.CharacterAlias,function(_,a) out.alias=out.alias or U.text(a) end)
        local c=out.alias and character(out.alias)
        if c then out.chr,out.type,out.rank=c.chr,c.type,c.rank end
        return out
    end,
    spawn_points=function()
        return (U.actors_of(U.find('/Script/SB.SBSpawnPoint'),'SBSpawnPoint',Player.her()))
    end,
    point=function(obj,eve)
        obj=U.valid(obj) -- Its level may have gone since the scan listed it.
        if not obj then return nil end
        local at=place_of(obj)
        if math.sqrt((at.X-eve.X)^2+(at.Y-eve.Y)^2)>Density.SCAN_CM then return nil end
        return U.text(obj.SpawnPointName),at
    end,
    -- The standing characters but EVE: InteractionState 0 or 1 and shown (online/modes/nightop/run.lua's up()).
    bodies=function()
        local eve,out=Player.her(),{}
        local mine=eve and U.address(eve)
        for _,c in ipairs((U.actors_of(U.find('/Script/SB.SBCharacter'),'SBCharacter',eve))) do
            pcall(function()
                local st=c.InteractionState
                if U.address(c)~=mine and (st==0 or st==1) and c.bCharacterHiddenInGame~=true then
                    out[#out+1]=place_of(c)
                end
            end)
        end
        return out
    end,
    settle=function(p0,spot)
        local eve=Player.her()
        if nav==nil then nav=U.find(NAV) end
        return settle(p0,spot,{project=function(p,tall)
                local o={}
                return nav:K2_ProjectPointToNavigation(eve,p,o,nil,nil,tall and TALL or EXTENT)==true
                    and {X=o.X,Y=o.Y,Z=o.Z} or nil
            end,
            ray=function(a,b)
                local o={}
                return nav:NavigationRaycast(eve,a,b,o,nil,nil)==true,{X=o.X,Y=o.Y,Z=o.Z}
            end})
    end,
    -- SB's create request with cheat on (any CharacterTable Id at any place, no row), not a player, player 0, our key
    -- and its spawn index, no spawn point, no possess: online/modes/nightop/run.lua's Run.spawn with a key of ours.
    -- 0x1423bdd20 (ServerRequest_CreateActor) puts the key at its job's +0x3c and the index at +0x40; 0x141b0a990 hands
    -- both to NewActor 0x141ad24d0 when cheat is on.
    create=function(chr,at,yaw,key,index)
        local pc=assert(Player.controller(),'no SB player controller')
        pc:ServerRequest_CreateActor(chr,at,{Pitch=0,Yaw=yaw,Roll=0},false,true,0,key,index,FName('None'),false)
    end,
}
M.density=Density.new({log=log,first=require('fight.density.rules').first(os.time())})
local function tick()
    if M.off or M.off_modules['fight.density'] then return end
    M.guarded('density',M.density.tick,g)
end
-- Queued: the game thread runs it after main.lua set up the runtime's loops, so this loop comes after theirs.
ExecuteInGameThread(function() LoopInGameThreadWithDelay(250,tick) end)
return require('fight.density.commands').new({density=M.density})
end,
}
