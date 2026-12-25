-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of world tiers (fight/tiers/): SP's world tier lines on the open world's enemies, their kills paid in Beta
-- Seeds through online.modes.sp's sp_world export. Without SP installed it opens no file and sends the native part
-- tiers off only, except on a guest of a Coop session (her game runs the host's group with no journal) and in a
-- mission of the Online save.
-- story.escalation's tier, read through M.escalation, is the difficulty tier that the rolls and the raises follow. On
-- the Online save it is the tier of the mission in play: her run's, or the host's run she joined. The lines there are
-- raises.lua's, with or without SP's file.
-- main/pass.lua ticks M.tiers every 250 ms, also after sbo off (the tick then takes the kills it saw and asks
-- nothing; its first tick after sbo off gives the raised enemies their own look back). The page (ui/page.lua,
-- export tiers_page) is a page on the SBO menu's Modes tab while SP is installed. sbo tiers is commands.lua's.
return {
uses={'online.modes.sp','online.modes.race','story.escalation'},
exports={'tiers','tiers_page','tiers_hurt'},
new=function(M)
local print=M.print
local log=function(m) print('[SBO][WT] '..tostring(m)..'\n') end
-- online.modes.sp's view, read at each call: its stub while that module is off answers nothing (not installed).
local world=require('main.loader').view(M,'sp_world')
local U=require('core.unreal')
-- The colours of the raised enemies (paint.lua), in EVE's world.
local body=require('fight.tiers.body').new({U=U})
local paint=require('fight.tiers.paint').new({U=U,body=body,
    ctx=function() local pc=U.controller() return pc and pc.Pawn end,clock=os.clock,log=log})
-- The tier traits' rows and their hurt on EVE (hurt.lua): asked at the title on the coop save files while SP is
-- installed (main/pass.lua: tiers_hurt.title), read back and ticked at each pass (tiers_hurt.tick, also after sbo off).
M.tiers_hurt=M.link and require('fight.tiers.hurt').new({log=log,status=function() return M.link.status() end,
    ask=function(line) return M.ask(line)() end,installed=function() return world.installed()==true end})
-- The tier traits (traits.lua): off in a Coop session for those that move or measure an enemy against EVE.
local traits=require('fight.tiers.traits').new({U=U,body=body,clock=os.clock,log=log,random=math.random,
    hurt=M.tiers_hurt or nil,split=require('fight.tiers.split'),
    coop=function() local m=M.link and M.link.mode() return m=='host' or m=='guest' end,
    eve=function() local pc=U.controller() return pc and U.valid(pc.Pawn) end})
local Tiers=require('fight.tiers.tiers')
M.tiers=Tiers.new({
    status=function() return M.link and M.link.status() end,
    ask=function(line) return M.ask(line)() end,
    world=world,
    -- Another mode's run turns the tiers off. Night Operation's run and SP's trip come through world.busy(); the
    -- online modes through the link mode.
    runs={function() if M.race.armed()==true then return 'a race is on' end end},
    mode=function() return M.link and M.link.mode() end,
    base=function() return M.escalation.tier() end, -- nil with none and with that module off.
    run=function()
        if M.online()~=true then return nil end
        local host=M.escalation.member()
        local r=host or M.escalation.in_play()
        return r and {id=r.run,tier=r.tier,joined=host~=nil} or false
    end,
    paused=function() return M.kit~=nil and M.kit.paused(true) end,
    -- The host decides world tiers in a Coop session: his on or off, seed and lines go to every guest on mode word
    -- tiers. The pair is linked as fight/scaling/wiring.lua's pair() says (a host or guest session with the friend
    -- linked).
    pair=function()
        local link=M.link
        if not link then return false end
        local mode=link.mode()
        local _,linked=link.friend()
        return (mode=='host' or mode=='guest') and (linked==true or (link.loopback and link.loopback()==true))
    end,
    host=function()
        local h=M.link and M.link.host()
        return h and h.id
    end,
    send=function(text) return M.link~=nil and M.link.mode_line(Tiers.WORD,text)==true end,
    take=function() return M.link and M.link.take_mode(Tiers.WORD) or {} end,
    off=function() return M.off end,
    files=require('core.link').files,
    folder=M.folder,
    tell=M.tell,
    log=log,
    clock=os.clock,
    now=os.time,
    paint=paint,
    traits=traits,
})
M.tiers.installed=function() return world.installed()==true end
-- No page on the Online save: its setting and its seeds are a coop save's.
M.tiers_page=require('fight.tiers.ui.page').new({installed=function() return M.online()~=true and M.tiers.installed() end,state=M.tiers.state,set=M.tiers.set,
    pay=M.tiers.pay})
return require('fight.tiers.commands').new({tiers=M.tiers,traits=traits})
end,
}
