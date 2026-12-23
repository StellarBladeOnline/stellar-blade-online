-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online lock (her decision of 2026-12-05): in Online (main/base.lua's M.online) a player changes no setting and no
-- rule. main/commands.lua's M.run refuses there each console word below that changes play, a setting or a rule, with a
-- log line; the same word runs in solo and Coop as before. Reads (status, list, probe of a state) stay open. The
-- words that serve play stay open too: hosting, joining and leaving a group, chat, friends, the character, the modes'
-- starts, the bike's ride, gun mode, emotes.
-- The developer test words (Lock.DEV, her decision of 2026-12-06) take one more path in Online: main/commands.lua asks
-- online.staff's staff_dev export, which runs the word only after the SBO server logs it for a staff member with the
-- dev power. The settings words, sbo bike tune and the rules (Lock.WORDS) never take it.
local Lock={}
-- Each locked word: true (every use refused), or the first words it still takes (nil, alone, is always taken).
local function only(...)
    local open={}
    for _,w in ipairs({...}) do open[w]=true end
    return function(a) return a~=nil and not open[a] end
end
local function never(...) -- The first words refused; any other use is taken.
    local shut={}
    for _,w in ipairs({...}) do shut[w]=true end
    return function(a) return a~=nil and shut[a]==true end
end
Lock.WORDS={
    -- The coop settings words: a setting or a switch changed until the mod reloads.
    keys=true,look=only(),freeze=true,
    fight=only('status'),spectate=only('status'),quests=only('status'),world=only('status'),scenes=only('status'),
    daynight=only('status'),weather=only('status','forecast'),
    -- The bike's riding values, the scaling and the world tiers.
    bike=never('tune'),scaling=only('status'),tiers=only('status'),
    -- The class: its choice and its tools.
    class=only('status'),
    -- The realm's internal request words: her declared moves (realm travel, realm wire 5) are the mod's own.
    realm=never('travel'),
}
Lock.DEV={
    -- Debug, test and developer words that change play.
    fly=true,slowmo=true,glide=true,chainspin=true,devmenu=true,devinfo=true,shortcut=true,pvp=true,no=true,
    recruiter=true,revive=true,scene=true,lines=true,lily=true,mxiii=true,xion=only('status'),outlands=only('status'),
    arrival=only('status','skip'),
    leviathan=true,lion=true,gardener=true,tendril=true,mann=true,nier=true,orcal=true,enya=true,
    gift=only(),saves=only('probe'),travel=never('spot','probe'),race=never('look','probe','drive'),
    lobby=never('hop','back','view','seq','parts'),
    -- sbo sp clerk go moves EVE with no declared travel: a test tool. The clerk's status and here stay open.
    sp=function(a,b) return a=='players' or a=='clerk' and b=='go' end,
    -- The raid zones' test spawn (world/raids/zones/flow.lua): any raid boss beside EVE. Its off stays open. The test
    -- of the gap rule's rows on EVE: its auto, which ends it, stays open. The module refuses that one to the staff too.
    raid=function(sub,arg) return sub=='try' and arg~='off' or sub=='gap' and arg~='auto' end,
    -- The ghost's lag test, recording and replay, the ghost bench and the realm's one-PC group test, probes, mirror
    -- slot and body bench. Their off stays open: it stops a test started before Online began (the realm's join makes
    -- Online). sbo realm on, off and status serve play.
    loopback=only('off'),bench=only('off'),
    record=function(a) return a~='off' end,replay=function(a) return a~='off' end, -- Alone they start one.
    realm=function(sub,arg)
        return sub=='benchset' or (sub=='with' or sub=='probe' or sub=='mirror' or sub=='bench') and arg~='off'
    end,
    -- Night Operation's test flags: a run with no aggro or no moving enemies.
    nightop=function(...)
        for _,w in ipairs({...}) do if w=='noaggro' or w=='nomove' then return true end end
        return false
    end,
}
local function hit(rule,...) return rule==true or type(rule)=='function' and rule(...) end
-- Whether sbo <name> <a> ... is a developer test word that the lock refuses (Lock.DEV).
function Lock.dev(name,...) return hit(Lock.DEV[name or ''],...)==true end
-- The reason sbo <name> <a> ... is refused in Online, or nil when it runs.
function Lock.refused(name,...)
    if hit(Lock.WORDS[name or ''],...) or Lock.dev(name,...) then
        return 'sbo '..table.concat({name,...},' ')..' is refused in Online: the SBO server decides play there, '
            ..'no player changes a setting or a rule'
    end
end
return Lock
