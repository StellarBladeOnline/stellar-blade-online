-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Presence (online/presence/): M.presence (presence.lua, nil without the link) with sbo presence.
-- main/pass.lua ticks M.presence every 250 ms to write sbo-presence.txt for the native part. It reads the realm's state
-- (online.mmo), whether Night Operation, a fishing tournament, a photo hunt or a Survival Protocol run is on and
-- whether a raid boss is up. It reads the settings steam_presence, discord_presence and presence_join too. Off, it
-- writes nothing: the native part drops the last state after 15 s.
return {
uses={'online.mmo','online.modes.nightop','online.modes.fishing','online.modes.photohunt','online.modes.sp',
    'world.raids'},
exports={'presence'},
new=function(M)
if M.link then
    local get=require('main.loader').get
    local realm=get(M,'online.mmo','realm')
    local night=get(M,'online.modes.nightop','night')
    local fishing=get(M,'online.modes.fishing','fishing')
    local photohunt=get(M,'online.modes.photohunt','photohunt')
    local sp_party=get(M,'online.modes.sp','sp_party')
    local raid=get(M,'world.raids','raid')
    -- Each get gives the export while its module is on, else nil: nothing runs, no round, no realm.
    local function ask(export,f) local e=export(); if e then return e[f]() end end
    M.presence=require('online.presence.presence').new({link=M.link,settings=M.settings,words=M.words,
        online=M.online,realm=function() return ask(realm,'state') end,
        night=function() return ask(night,'running')==true end,fishing=function() return ask(fishing,'round') end,
        photohunt=function() return ask(photohunt,'round') end,sp=function() return ask(sp_party,'in_run')==true end,
        raid=function() return ask(raid,'tier')~=nil end,me=require('core.where').me,clock=os.time,log=M.log})
end
return require('online.presence.commands').new({presence=M.presence})
end,
}
