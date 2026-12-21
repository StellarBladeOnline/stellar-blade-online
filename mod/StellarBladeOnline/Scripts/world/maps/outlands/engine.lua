-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Outlands' copy of world/maps/sboxion/engine.lua's zone_index, move, put, black, controller, standalone, respawn,
-- screen, hide and revived, plus world/xionlift/engine.lua's hold and unhold: outlands owns them; a fix here does
-- not reach theirs.
-- Outlands' engine reads and writes (world/maps/outlands/outlands.lua's world), on the game thread: the zone's FName
-- index for the native request, the recovery's calls (world/maps/outlands/recover.lua), the arrival hold's calls
-- (world/maps/outlands/arrival.lua: her move input, her movement held in the air, the streaming levels' pending state,
-- the ground under a point)
-- and the switch-off's calls (world/maps/outlands/switchoff.lua). The modules call them only while EVE is in
-- Outlands or for a command.
local U=require('core.unreal')
local N=require('core.player')
local Actors=require('core.actors')
local Engine={}
local function eve() return assert(N.her(),'no EVE in the world') end
local function path_of(o) return U.text(o:GetFullName()):match('^%S+ (.+)$') or '' end
-- An FName's index, or nil when this game run has not made the name yet (a row name exists once its row is in).
function Engine.zone_index(alias)
    local n=U.value_of(FName(alias,EFindName.FNAME_Find))
    local index=n:GetComparisonIndex()
    if not index or index==0 or U.text(n):lower()~=alias:lower() then return nil end
    return index
end
-- EVE's place, yaw, movement mode, her world's time and her address, all from one EVE in one call; nil with no EVE.
-- mode is CharacterMovement.MovementMode (EMovementMode: 1 Walking, 2 NavWalking, 3 Falling), nil with no movement
-- component. time is UGameplayStatics::GetTimeSeconds (exec 0x14475bc80 on build 26123051: the context's world, then
-- the float at world +0x748). half is her capsule's scaled half height (GetScaledCapsuleHalfHeight).
function Engine.move()
    local e=N.her()
    if not e then return nil end
    local at,turn=U.value_of(e:K2_GetActorLocation()),U.value_of(e:K2_GetActorRotation())
    local move=U.valid(e.CharacterMovement)
    return {at={X=at.X,Y=at.Y,Z=at.Z},yaw=turn.Yaw,mode=move and move.MovementMode or nil,
        time=U.find('/Script/Engine.Default__GameplayStatics'):GetTimeSeconds(e),pawn=U.address(e),
        half=U.value_of(e.CapsuleComponent:GetScaledCapsuleHalfHeight())}
end
-- Engine.travel(what, x, y, z): online.mmo's realm_travel, set by world/maps/outlands/wiring.lua (nil in a test).
Engine.travel=nil
-- Puts EVE at a place facing yaw; false when the game refused. In Online the move is first declared to the SBO relay
-- (Engine.travel: realm travel put, realm wire 5), so its referee counts no teleport. K2_TeleportTo's exec
-- 0x1446b65a0 calls the actor's vtable +0x548 with (location, rotation, 0, 0): the two zeros leave the engine's test
-- of the spot on, so the call can refuse. Then StopMovementImmediately (exec 0x14488dd80, a jump to the movement
-- component's vtable +0x440), so a fall's speed does not go on at the new place. No stop call follows a refusal.
function Engine.put(at,yaw)
    local e=eve()
    if Engine.travel then Engine.travel('put',at.X,at.Y,at.Z) end
    if e:K2_TeleportTo({X=at.X,Y=at.Y,Z=at.Z},{Pitch=0,Yaw=yaw,Roll=0})==false then return false end
    local move=U.valid(e.CharacterMovement)
    if move then move:StopMovementImmediately() end
    return true
end
-- SB's black over a put-back: USBBlueprintLibrary::LoadingScreenFadeAuto (exec 0x1426641e0 on build 26123051), the
-- widget faded in over fade s, standing hold s and faded out over out s, with the tag None. With fade 0 it is full
-- inside the call. true when SB made the black, false when it made none, nil when its GUID did not read.
function Engine.black(hold,fade,out)
    local id=U.find('/Script/SB.Default__SBBlueprintLibrary'):LoadingScreenFadeAuto(hold,fade,fade>0 and 0 or 1,1,out,
        1,0,0)
    local read,up=pcall(function()
        local g=U.value_of(id)
        return (g.A|g.B|g.C|g.D)~=0 -- Raises on a field that is no integer: the GUID did not read.
    end)
    if read then return up end
end
-- The respawn's pieces: the SB player controller (or nil), whether the game is standalone and SB's in-place respawn
-- of the actor of GUID me. ServerRequest_ActorRespawn's exec 0x1427639f0 reads an int and a bool and calls the
-- controller's vtable +0x1488 (0x1423bf600), which queues the job FSBActorRespawn. With the bool false the job's
-- Simulate 0x141b10b30 does not move the actor to a camp. It reads no zone type.
function Engine.controller() return N.controller() end
function Engine.standalone(pc)
    return U.find('/Script/Engine.Default__KismetSystemLibrary'):IsStandalone(pc)==true
end
function Engine.respawn(pc,me) pc:ServerRequest_ActorRespawn(me,false) end
-- The death screen (core/unreal.lua's death_screen), kept while its widget lives. screen(look): true while one of its
-- animations plays, false when none does, nil with no widget; it is looked for only when look is true, since the
-- search walks the object array. hide(): hides the kept widget and returns the call that shows it again as it was,
-- or nil with no widget. revived(): tells it its revival animation ended (FinishComaRevivalAnimation), so SB gives the
-- mouse cursor back after an in-place respawn; true when the call was made, nil with no widget.
local HIDDEN=2 -- ESlateVisibility Hidden.
local dead_screen=nil
function Engine.screen(look)
    if not U.valid(dead_screen) then dead_screen=look and U.death_screen() or nil end
    if not dead_screen then return nil end
    return dead_screen:IsAnyAnimationPlaying()==true
end
function Engine.hide()
    local s=U.valid(dead_screen)
    if not s then return nil end
    local was=s:GetVisibility()
    s:SetVisibility(HIDDEN)
    return function() if U.valid(s) then s:SetVisibility(was) end end
end
function Engine.revived()
    if Engine.screen(true)==nil then return nil end
    dead_screen:NotifyBlueprint('FinishComaRevivalAnimation')
    return true
end
-- Her move input held (on) or given back. AController::SetIgnoreMoveInput counts: each hold is given back once, on the
-- controller that took it, while it is still that object (a map change makes a new one). A hold returns that
-- controller's path.
local held={}
function Engine.hold(on)
    if on then
        local pc=assert(N.controller(),'no player controller')
        pc:SetIgnoreMoveInput(true)
        held[#held+1]={pc=pc,path=path_of(pc)}
        return held[#held].path
    end
    for k=#held,1,-1 do
        local pc=Actors.same(held[k].pc,held[k].path)
        held[k]=nil
        if pc then pc:SetIgnoreMoveInput(false) end
    end
end
-- EVE held in the air (on) or let go, for the arrival hold. On: StopMovementImmediately (exec 0x14488dd80 on build
-- 26123051, a jump to the movement component's vtable +0x440), then SetMovementMode(0, 0) (MOVE_None; exec 0x144720120
-- calls vtable +0x5b0, SB's 0x142177420, which returns with no change while the owner's +0x2ac8 reads above 0, else
-- stores the mode byte at +0x19c and calls OnMovementModeChanged at +0x5b8, SB's 0x142152330). MovementMode is read
-- back. When SB kept another mode, GravityScale (+0x184) is written 0 and its value kept: SB's GetGravityZ 0x142152100
-- returns GravityScale * GravityScale times its factors, so she stays in that mode with no gravity. Returns how she is
-- held. Off: on the movement component that was held, while it is still that object (a map change makes a new one),
-- GravityScale back, then SetMovementMode(3, 0) (MOVE_Falling) while the mode still reads 0, so she lands from the
-- put's lift. A mode set since then (by SB, or by a put) is left. Returns the mode read back, nil with nothing held,
-- false when the object is gone.
local frozen=nil -- {move=, path=, gravity=<GravityScale before the fallback, or nil>}
function Engine.freeze(on)
    if not on then
        local f=frozen
        frozen=nil
        if not f then return nil end
        local move=Actors.same(f.move,f.path)
        if not move then return false end
        if f.gravity then move.GravityScale=f.gravity end
        if move.MovementMode==0 then move:SetMovementMode(3,0) end
        return move.MovementMode
    end
    local move=assert(U.valid(eve().CharacterMovement),'EVE has no CharacterMovement')
    move:StopMovementImmediately()
    move:SetMovementMode(0,0)
    local f={move=move,path=path_of(move)}
    local mode=move.MovementMode
    if mode~=0 then f.gravity,move.GravityScale=move.GravityScale,0 end
    frozen=f
    return mode==0 and 'mode none' or 'no gravity (SB kept mode '..tostring(mode)..')'
end
-- SB's water height at a place, cm (sbo outlands water): USBBlueprintLibrary::GetWorldWaterHeight, exec 0x14266b3d0
-- on build 26123051, reads one location and returns one float. Its body 0x1425cdfa0 is a method of SB's water sector
-- object, the object at *(0x1470373c8) + 0x58. It gives the higher of the top of the SBWaterVolume at the place and
-- SB's ocean height, data.lua's NO_WATER inside an SBExclusiveWaterVolume or with no water.
function Engine.water(at)
    return U.value_of(U.find('/Script/SB.Default__SBBlueprintLibrary'):GetWorldWaterHeight({X=at.X,Y=at.Y,Z=at.Z}))
end
-- The volumetric clouds (sbo outlands clouds): r.VolumetricCloud, registered on build 26123051 by 0x140be3f50 with
-- default 1 and flags 0x20 (not a cheat variable); the cloud passes draw only while it reads above 0 (0x143428ea0).
-- The console command sets it as online/photo/wiring.lua sets its variable, to 1 or 0 only; the value is read back
-- after the set (tests/tools/matchmaking_scan_test.py allows this one call line). Returns the value read back, or nil
-- when no player controller lets the command run.
local CLOUDS='r.VolumetricCloud'
function Engine.clouds(value)
    local library=U.find('/Script/Engine.Default__KismetSystemLibrary')
    local pc=N.controller()
    if not pc then return nil end
    library:ExecuteConsoleCommand(pc,CLOUDS..' '..(value==1 and 1 or 0),pc)
    return library:GetConsoleVariableIntValue(CLOUDS)
end
-- The streaming levels of EVE's world: how many read IsStreamingStatePending (ULevelStreaming's exec 0x14483ccc0 on
-- build 26123051: loaded against ShouldBeLoaded, visible against ShouldBeVisible, the loaded package against the
-- asked one) and how many are listed. World Composition sets the wanted state of each tile from the player's place.
function Engine.pending()
    local pending,listed=0,0
    U.each(eve():GetWorld().StreamingLevels,function(_,l)
        l=U.valid(l)
        if l then
            listed=listed+1
            if l:IsStreamingStatePending()==true then pending=pending+1 end
        end
    end)
    return pending,listed
end
-- The ground under (x, y): the Z of the first blocking hit of a line from top down to bottom (cm), traced on the
-- Visibility channel (ETraceTypeQuery 0, as fight/gunmode's laser traces it) with complex collision off and EVE
-- ignored; nil with no hit.
local CLEAR,IGNORE={R=0,G=0,B=0,A=0},{}
function Engine.ground(x,y,top,bottom)
    local hit={}
    local blocked=U.find('/Script/Engine.Default__KismetSystemLibrary'):LineTraceSingle(eve(),{X=x,Y=y,Z=top},
        {X=x,Y=y,Z=bottom},0,false,IGNORE,0,hit,true,CLEAR,CLEAR,0)
    if blocked~=true or not hit.ImpactPoint then return nil end
    return U.value_of(hit.ImpactPoint).Z
end
-- The switch-off's calls. class(path): a class object (nil while no level holding one of its actors is in) with the
-- route of the lookup (core/unreal.lua's class_at: the soft path, a name-hash find that never loads, once proven on her
-- pawn's class; else the walk of StaticFindObject, 25 to 35 ms in game for a path not in memory). actors(cls, name):
-- its actors in EVE's world, subclasses included (core/unreal.lua's actors_of). off(a): the actor hidden, with no
-- collision and no tick, as the mod hides actors elsewhere (SetActorHiddenInGame; SetActorEnableCollision with SB's
-- second argument, inFastUpdate false; SetActorTickEnabled), after its three states are read (bHidden,
-- GetActorEnableCollision, IsActorTickEnabled). It returns what back(entry) needs. back(entry): the three states as
-- they were while the actor is still the one switched off; false when it is gone.
function Engine.class(path) return U.class_at(path,N.controller()) end
function Engine.actors(cls,name) return (U.actors_of(assert(U.valid(cls),'its class is gone'),name,eve())) end
function Engine.key(a) return U.address(a) end
function Engine.off(a)
    local was={hidden=a.bHidden==true,collide=a:GetActorEnableCollision()==true,tick=a:IsActorTickEnabled()==true}
    a:SetActorHiddenInGame(true)
    a:SetActorEnableCollision(false,false)
    a:SetActorTickEnabled(false)
    return {actor=a,path=path_of(a),was=was}
end
function Engine.back(entry)
    local a=Actors.same(entry.actor,entry.path)
    if not a then return false end
    a:SetActorHiddenInGame(entry.was.hidden)
    a:SetActorEnableCollision(entry.was.collide,false)
    a:SetActorTickEnabled(entry.was.tick)
    return true
end
return Engine
