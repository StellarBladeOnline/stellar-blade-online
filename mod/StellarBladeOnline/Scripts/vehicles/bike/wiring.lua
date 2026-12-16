-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The bike's wiring (vehicles/bike/): the ride with its own drive and paid fetch, the other players' parked bikes.
-- The move onto her parked bike is declared through online.mmo's realm_travel first (Online: realm wire 5).
return {
uses={'online.lobby','online.group','online.modes.race','eve','online.modes.nightop','online.session','online.saves',
    'fight.gunmode','online.mmo'},
exports={'bike','others','bike_wheel'},
new=function(M)
local print,log=M.print,M.log
local U=require('core.unreal')
local Keep=require('core.keep')
local Sound=require('vehicles.bike.sound')
local Ride=require('vehicles.bike.ride')
-- The kit pak's sounds and get-on and get-off clips (tools/bike/kit_pak.py) go through the keep: loaded off the frame
-- by SB's async loader, held for the game run, nil while not served or missing on this PC (the pak not installed).
Keep.want(Sound.paths())
Keep.want({Ride.GET_ON,Ride.GET_OFF})
local function kept(p) return Keep.serves(p) and Keep.get(p) or nil end
local function eve() return U.valid(require('UEHelpers').GetPlayer()) end
local realm_travel=require('main.loader').get(M,'online.mmo','realm_travel')
local STATICS='/Script/Engine.Default__GameplayStatics'
-- The bike's sounds (vehicles/bike/sound.lua), logging [BK] lines. Read on build 26123051:
-- UGameplayStatics.SpawnSound2D (natives entry 0x14655a980, exec 0x144769050): world context, sound, volume, pitch,
-- start time, concurrency, persist across a level change, auto destroy; it sets the volume and pitch through the same
-- calls as below, then plays from the start time, and returns the audio component. A loop is not destroyed when it
-- ends, a one-shot is. UAudioComponent: SetVolumeMultiplier (entry 0x1464fac80, exec 0x1446ee970 calling
-- 0x144094850), SetPitchMultiplier (0x1464fac20, exec 0x1446ee8a0 calling 0x144094900), SetPaused (0x1464fac10, exec
-- 0x1446ef280 calling 0x144093960, which flips bit 7 of +0x283) and Stop (0x1464faca0, exec 0x1446ef430: its virtual
-- at +0x580); then K2_DestroyComponent, as world/weather/wiring.lua frees its sounds.
local function audio(w,vol,pitch,auto)
    return U.valid(U.find(STATICS):SpawnSound2D(eve(),w,vol,pitch,0,nil,false,auto))
end
local sound=Sound.new({log=function(m) print('[SBO][BK] '..tostring(m)..'\n') end,asset=kept,
    loop=function(w) return audio(w,0.01,1,false) end,
    shot=function(w,vol,pitch) audio(w,vol,pitch,true) end,
    set=function(c,vol,pitch)
        c=assert(U.valid(c),'the sound is gone')
        c:SetVolumeMultiplier(vol)
        c:SetPitchMultiplier(pitch)
    end,
    pause=function(c,on) assert(U.valid(c),'the sound is gone'):SetPaused(on) end,
    stop=function(c)
        c=U.valid(c)
        if c then c:Stop(); c:K2_DestroyComponent(c) end
    end})
-- The bike (vehicles/bike/ride.lua), logging [BK] lines: SB's own bike as a part on EVE and her ride on it with
-- vehicles/bike/model.lua through its own copy of the races' driving (vehicles/bike/drive.lua; drove: whether the
-- races' drive runs), on any save.
-- sbo-bike.txt lets the next Lua load put her main mesh back and sbo-bike-stand.txt sweep the parked bike an
-- earlier load left (stand_store). A mount is refused, with its reason,
-- while SBO's own state holds EVE (busy) or one of our screens is open. Its parked bike's refusals and prompt come in
-- the menu's words (words, tell), a map by its travel world's name (worlds). Its place is kept per account and save
-- beside sbo-settings.txt (file), never while an SBO lobby is open (lobby). Its line goes to every member (send).
-- At an activated Xion camp (camp: the follow's camp_near) its paid fetch spends betacrystal through
-- vehicles/bike/fetch.lua (fetch, with the Steam link only), as sbo gift spends items: the same FName and pause rules.
-- Its lines name the money with SB's word (game_text).
M.bike=Ride.new({sound=sound,clip=kept,log=function(m) print('[SBO][BK] '..tostring(m)..'\n') end,
    ask=function(line) return M.ask(line)() end,status=function() return M.link and M.link.status() end,
    words=M.words,tell=M.tell,game_text=M.game_words,worlds=require('core.worlds'),
    file=M.link and {read=M.link.read_file,write=M.link.write_file},
    lobby=function() return M.sbo~=nil and M.sbo.active() end,
    store=M.link and M.link.store('sbo-bike.txt'),stand_store=M.link and M.link.store('sbo-bike-stand.txt'),
    drive=require('vehicles.bike.drive').new({log=function(m) print('[SBO][DR] '..tostring(m)..'\n') end,
        store=M.link and M.link.store('sbo-drive.txt'),settings=M.settings}),
    drove=function() return M.drive.active() end,
    send=M.link and function(p) return M.link.bike(p) end,
    camp=M.link and function(world,m) return M.travel and M.travel.camp_near(world,m) end,
    travel=function(...) -- online.mmo's realm_travel, read late: off, nothing declared.
        local t=realm_travel()
        if t then return t(...) end
    end,
    fetch=M.link and require('vehicles.bike.fetch').new({
        log=function(m) print('[SBO][BK] '..tostring(m)..'\n') end,
        ask=function(line) return M.ask(line)() end,status=function() return M.link.status() end,name=M.fname,
        paused=M.logic_paused}),
    settings=M.settings,
    -- (an SB menu held while the world runs on, no_pause, refuses the mount as a pause does)
    paused=function() return M.kit~=nil and (M.kit.paused(true) or M.kit.menu_held(true)) end,photo=M.photo_state,
    frozen=function() return M.link~=nil and M.link.paused() end,life=function() return M.link and M.link.life() end,
    armed=function() return M.race.armed() end,
    busy=function()
        if M.doro.active() then return 'the Doro look is on: sbo race look off ends it' end
        if M.emote.active() then return 'sbo emote plays: sbo emote off ends it' end
        if M.sbo and M.sbo.seated() then return 'EVE sits on a hall seat: stand her up first' end
        if M.flight.active() then return 'sbo fly is on: sbo fly off ends it' end
        if M.glide.active() then return 'sbo glide is on: sbo glide off ends it' end
        if M.night.running() then return 'Night Operation is running: sbo nightop stop ends it' end
        if M.gun.out() then return 'the rifle is out: put it away first' end
        if M.menu and (M.menu.is_open() or M.box.is_open() or M.code_box.is_open() or M.approval.is_open()
            or M.saves_ui.is_open() or M.lobby.is_open() or M.open_screen()~=nil) then
            return 'an SBO menu or the chat is open'
        end
    end})
-- Other players' parked bikes (vehicles/bike/others.lua), logging [BK] lines, with the link only: a copy of each
-- member's bike (bikes, members for names, our SteamID left out) on the map our EVE stands on, as the bike's preload
-- and setting allow (status, settings); sbo-bike-copies.txt lets the next Lua load sweep them.
M.others=M.link and require('vehicles.bike.others').new({
    log=function(m) print('[SBO][BK] '..tostring(m)..'\n') end,
    bikes=function() return M.link.bikes() end,members=M.link.members,
    me=function() return (M.link.saves() or {}).steamid end,
    eve=function() return U.her(U.valid(require('UEHelpers').GetPlayer())) end,status=M.link.status,settings=M.settings,
    store=M.link.store('sbo-bike-copies.txt')})
-- The function wheel's entry (main/functions.lua gathers it): the summon, run as sbo bike.
M.bike_wheel=require('vehicles.bike.ui.wheel').new({run=function(...) return M.run(...) end})
return require('vehicles.bike.commands').new({bike=M.bike,
    guest=function() return M.link~=nil and M.link.mode()=='guest' end})
end,
}
