-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Lily's guide (online/tour/): Lily stands in SBO Xion (lily.lua, body.lua) and walks the player through
-- SBO's systems one quest at a time (quests.lua, chain.lua). Her page (ui/page.lua, export tour_page) is on the SBO
-- menu's Modes tab; at her spot (export tour_spot) menu_key or View held opens it (main/input.lua's M.SPOTS).
-- main/pass.lua ticks M.tour every 250 ms.
-- It runs on the Online save only (Schizo, 17 Dec: everything SBO goes on the Online save). The tour and the social
-- quest are one file an account, sbo-tour-<SteamID>-online.txt; Lily's intro is one file a character slot,
-- sbo-tour-intro-<character id>.txt, keyed by online.entry's entry_flow.played() (M.tour.intro). Both files are
-- interim: where the server keeps first-hour progress is MotherSphere's Q86. Lily pays nothing here: her gift is the
-- SBO server's. The quests (quests.lua): the tour of SBO Xion's stops and the social quest are passed over until they
-- are built (their lines wait for approval, the social steps for the server); Adam's talk is here while story.adam is
-- on (its export adam: seen() the framing line heard); the optional stops wait for the first story mission, whose
-- record is the SBO server's (first_mission() false until then).
return {
uses={'online.modes.sp','online.entry','story.adam','closet','fight.gunmode'},
exports={'tour','tour_page','tour_spot'},
new=function(M)
local log=function(m) M.print('[SBO][TOUR] '..tostring(m)..'\n') end
local sp=require('main.loader').view(M,'sp_tour')
local me=require('core.where').me
local Lily=require('online.tour.lily')
-- The account's key on the Online save: <SteamID>-online; nil off the Online save.
local function key()
    if not (M.link and (M.slot_line() or ''):find('^slot=online ')) then return nil end
    local id=('\n'..M.link.status()):match('\nmod=[^\r\n]* steamid=([1-9]%d*)')
    return id and id..'-online' or nil
end
local function file(k) return 'sbo-tour-'..k..'.txt' end
-- Lily's intro, once a character slot: seen() and mark() on sbo-tour-intro-<character id>.txt. Off the Online save, or
-- with no Play asked since the Lua load (entry_flow.played() nil), there is no slot: seen() nil, mark() false.
local function slot()
    local id=key() and M.entry_flow and M.entry_flow.played()
    return type(id)=='string' and id:find('^[%w_-]+$') and 'sbo-tour-intro-'..id..'.txt' or nil
end
local intro={
    seen=function()
        local f=slot()
        if f then return (M.link.read_file(f) or ''):find('^v1 seen')~=nil end
    end,
    mark=function()
        local f=slot()
        return f~=nil and M.link.write_file(f,'v1 seen\n')==true
    end,
}
local function on(module) return not M.off_modules[module] end
-- Each quest's system is here (has), and its signal (sees). An off module's stub answers nil.
local has={
    tour=function() return false end, -- shortcut: no stops yet (LILY-06 waits for Lily's lines); give it once built.
    social=function() return false end, -- shortcut: no social steps yet (LILY-07 waits for the server); same.
    adam=function() return on('story.adam') and type(M.adam)=='table' end,
    closet=function() return on('closet') end,
    wheel=function() return M.functions~=nil end,
    gun=function() return on('fight.gunmode') and M.settings.gun_mode~=false end,
    clerk=function() return sp.installed()==true end,
}
local sees={
    adam=function() return M.adam.seen()==true end,
    closet=function() return M.closet_equip.shown()==true end,
    wheel=function() return M.functions.is_open() end,
    gun=function() return M.gun.out()==true end,
    clerk=function() return M.sp_menu.is_open()==true end,
}
-- The player's own key for a quest whose words name one.
local keys={
    wheel=function() return M.settings.closet_key.name end,
    gun=function() return M.gun.key() end,
}
local function say(id,...)
    local a=table.pack(...)
    if id=='quest' and not M.words().tour.quests[a[1]].say then return end -- Her line waits for approval.
    M.tell(function(w)
        local t=w.tour
        local words=id=='quest' and t.quests[a[1]].say or t[id]:format(table.unpack(a,1,a.n))
        return t.says:format(t.lily,words)
    end)
end
local chain=require('online.tour.chain').new({
    save=key,
    read=function(k) return (M.link.read_file(file(k))) end,
    write=function(k,text) return M.link.write_file(file(k),text) end,
    has=function(id) return has[id]() end,
    sees=function(id) return sees[id]() end,
    first_mission=function() return false end, -- shortcut: the mission record is the server's (ESC-4); read it then.
    say=say,log=log,
})
M.tour_page=require('online.tour.ui.page').new({chain=chain,off=function() return M.off end,
    key=function(id) return keys[id] and keys[id]() end})
local Body=require('online.tour.body')
local lily=Lily.new({
    me=me,game=Body,skel=require('core.skeleton_size'),
    shown=function() return key()~=nil end,
    open=function()
        local ok,why,shown,en=M.menu.toggle('modes',M.tour_page)
        if why then M.report(ok,why); M.say(shown or why,en) end
    end,
    store=M.link and M.link.store('sbo-tour-body.txt') or {load=function() end,save=function() end},
    log=log,off=function() return M.off end,
})
M.tour_spot=lily
M.tour={intro=intro,tick=function()
    if not M.off then chain.tick() end
    lily.tick()
end}
return require('online.tour.commands').new({chain=chain,lily=lily,place=function()
    local m=me()
    return m and m.map==Lily.MAP and Body.here() or nil
end})
end,
}
