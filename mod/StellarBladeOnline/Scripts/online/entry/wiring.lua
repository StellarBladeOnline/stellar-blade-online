-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The online entry's wiring (online/entry/): with the Steam link only, the Online entry on SB's title menu and its
-- probe lines (online/entry/entry.lua over online/entry/engine.lua), logging [EN] lines; sbo entry. A left click on
-- the shown entry accepts it as Enter does: the clicks come from the closet's left_clicks export (the game window's
-- left button presses, nil while that window is not in front, while the closet module is off or with an older DLL).
-- main/pass.lua ticks it each 250 ms while coop is on; main/commands.lua stops it at sbo off. Its hooks stay registered while the module is
-- off: each callback returns at once then.
-- Its build step flow (main/ui.lua) builds the Online flow (online/entry/flow.lua, its server calls through
-- online/entry/api.lua, the load to the Online map through online/entry/map/map.lua: the zSBO_Online pak gate and the
-- onlinemap rows) and its screens on the kit (online/entry/ui/screen.lua) as M.entry_flow: the entry's accept
-- opens it; M.entry's tick ticks it; main/base.lua lists it among the open screens (keys, pad, clicks, sbo ui reset).
-- The same step asks the SBO server's play rules through the flow's API client (online/entry/rules.lua, ticked with
-- the flow): entry_rules() gives the last answer ({values=, version=}) or nil, for main/rules.lua.
-- The same step shares that API client as entry_api (online.modes.sp's Survival Protocol calls in Online;
-- online.notices' announcements, notices and appeals): call(verb, path, body, done) and busy() as
-- online/entry/api.lua's; ready() true once the sign-in holds, no ban is known and no flow call can come (as the rules'
-- idle: the flow closed, no load, the title not shown); character() the played character's id or nil; null, the value
-- a body gives for JSON null. The same client sends her outfit in Online to the server (online/entry/equip.lua, ticked
-- with the flow) and the played character's closet look (online/entry/closet_look.lua, ticked with the flow). The rules,
-- the outfit and the look wait too while the flow holds a ban (online/entry/flow.lua's banned): only the flow asks the
-- server then. entry_card() gives the card of the last 403 banned to a call of the flow, with n= the
-- count of them, or nil (online.notices shows each new one).
-- entry_home brings EVE home from a mission (story.escalation asks it once the SBO server marked the mission done):
-- go(still, on) is the flow's home() while entry_api would be ready. fresh(on) is its fresh(), the same way:
-- story.replay asks it before a mission's start is made from sbo-online.txt. plays() counts the Plays.
-- The native part runs one call at a time: a second API client would not know of this one's call.
-- Its late reads, each at call time: the title stage (M.entry_title: SB's loading screen), the characters' creator and
-- menu stage on the Online map (M.character_title), the characters' roster (M.character_roster, the characters' names
-- on the list; EVE alone while the characters module is off), the characters' take (M.character_take: the played
-- slot's
-- character, worn after the load), the closet's Online looks (M.closet_online_character: the played slot's id;
-- M.closet_wear_look: the server's look of that slot kept and worn; M.closet_studio_look: the map's stage dressed in
-- the slot under the cursor's look; M.closet_online_look: the look EVE wears, for the server), online.mmo's realm (realm on) and realm_travel (each map load declared) and SBO
-- Xion's enter (world.maps.sboxion). An off module's stub answers nothing: the step logs that it was not done.
-- The title look (online/entry/look/): SBO's title movie (SB/Content/Movies/SBO_Title.bk2) in SB's title player and
-- SBO's title music (the zSBO_Title_P pak) over SB's muted music, ticked with M.entry; M.entry's stop stops it.
-- M.entry_title is the title stage (online/entry/title/stage.lua over online/entry/title/engine.lua and the native
-- part's sbo_title_* exports), with the Steam link only: SB's loading screen with our lines. M.entry's tick ticks it;
-- its stop stops it.
return {
uses={'characters','closet','online.mmo','world.maps.sboxion'},
exports={'entry','entry_flow','entry_title','entry_rules','entry_api','entry_card','entry_home'},
new=function(M)
local log=function(m) M.print('[SBO][EN] '..tostring(m)..'\n') end
M.entry=M.link and require('online.entry.entry').new({log=log,engine=require('online.entry.engine'),
    hook=function(path,cb)
        RegisterHook(path,function(...)
            if M.off_modules['online.entry'] then return end
            if not M.off then cb(...) end
        end)
    end,
    off=function() return M.off==true or M.off_modules['online.entry']~=nil end,
    title=function() return M.at_title end,
    map=function()
        local me=require('core.where').me()
        return me and me.map
    end,
    status=function() return M.link.status() end,
    text=function() return M.words().entry.online end,
    later=function() M.tell(function(w) return w.entry.later end) end,
    accept=function() return type(M.entry_flow)=='table' and M.entry_flow.open()==true end,
    busy=function() return type(M.entry_flow)=='table' and M.entry_flow.is_open()==true end,
    clicks=function() return M.left_clicks and M.left_clicks() end})
M.entry_title=M.link and require('online.entry.title.stage').new({game=require('online.entry.title.engine'),
    log=log,native=M.folder and function(name) return package.loadlib(M.folder..'\\StellarBladeOnline.dll',name) end})
-- The title look (online/entry/look/look.lua): SBO's title movie and music on SB's title screen, ticked with the entry.
local content=(require('core.pak_gate').paks_of(M.folder) or ''):match('^(.*)\\Paks$')
local look=M.entry and require('online.entry.look.look').new({game=require('online.entry.look.engine'),log=log,
    title=function() return M.at_title==true end,menu=M.entry.menu,
    pak=content and content..'\\Paks\\~mods\\zSBO_Title_P.utoc',
    movie=content and content..'\\Movies\\SBO_Title.bk2',
    exists=function(path) local f=io.open(path,'rb') if f then f:close() end return f~=nil end})
if M.entry then
    local tick,stop=M.entry.tick,M.entry.stop
    function M.entry.tick()
        tick()
        M.guarded('entry look',look.tick)
        if M.entry_title then M.guarded('entry title',M.entry_title.tick) end
        if M.entry_flow then M.entry_flow.tick() end
    end
    function M.entry.stop()
        if M.entry_flow then pcall(M.entry_flow.stop) end
        pcall(look.stop)
        if M.entry_title then pcall(M.entry_title.stop) end
        return stop()
    end
end
return require('online.entry.commands').new({entry=M.entry})
end,
build={
flow=function(M,Ui)
    if not M.link then return end
    local log=function(m) M.print('[SBO][EN] '..tostring(m)..'\n') end
    local link=M.link
    local function line(word)
        local l=('\n'..(link.status() or '')):match('\n'..word..'=([^\r\n]*)')
        return l and (l:match('^local (.*)$') or l)
    end
    -- The characters' roster, EVE first; EVE alone while the characters module is off.
    local function roster() return M.character_roster() or {{id='eve',name='EVE'}} end
    local flow
    local api=require('online.entry.api').new({request=link.request,read=link.read_file,clock=os.clock,log=log,
        banned=function(v) if flow then flow.refused(v) end end})
    local function signin()
        local s=(line('realm') or ''):match(' signin=(%d)')
        if s then return s=='1' end
    end
    local function may_call() return signin()==true and not flow.banned() end -- The sign-in holds, no ban is known.
    -- The Online map (online/entry/map/map.lua): its pak gate and its rows, asked by the flow after the connect.
    local studio=require('online.entry.map.map').new({log=log,ask=link.request,status=link.status,
        paks=require('core.pak_gate').paks_of(M.folder),read=require('core.link').files.read})
    flow=require('online.entry.flow').new({log=log,api=api,signin=signin,studio=function() return studio end,
        status=link.status,write=link.write_file,request=link.request,
        stage=function() return M.entry_title end,words=function() return M.words().entry end,
        creator=function() return M.character_title end,
        pawn=function(on,here)
            local ok,done,why=pcall(require('online.entry.engine').pawn,on,here)
            if not ok then return false,tostring(done) end
            return done,why
        end,
        moving=function()
            local ok,moving=pcall(require('online.entry.engine').moving)
            return ok and moving==true
        end,
        wear=function(id) return M.character_take(id) end,
        -- The closet's Online looks: nil while it is off or older than its look exports.
        played=function(id) return M.closet_online_character and M.closet_online_character(id) end,
        keep=function(id,look) if M.closet_wear_look then return M.closet_wear_look(id,look) end end,
        look=function(look) if M.closet_studio_look then return M.closet_studio_look(look) end end,
        saves=function() return (link.saves() or {}).saves end,
        continue=function()
            local ok,done,why=pcall(require('online.entry.engine').continue)
            if not ok then return false,tostring(done) end
            return done,why
        end,
        world=function()
            local ok,world=pcall(require('core.where').world)
            return ok and world==true
        end,
        title=function() return M.at_title==true end,
        map=function()
            local me=require('core.where').me()
            return me and me.map
        end,
        area=function()
            local _,area=link.zone()
            return area
        end,
        xion=require('online.entry.entry').XION,
        zone_index=function(alias)
            local ok,index,number=pcall(require('online.entry.engine').zone_index,alias)
            if ok then return index,number end
        end,
        enter_xion=function()
            local ok,why=M.sboxion.enter('city')
            if ok==nil and why==nil then return false,'SBO Xion is off' end
            return ok==true,why
        end,
        realm_on=function()
            local ok,why=M.realm.command('on')
            if ok==nil and why==nil then return false,'the shared world is off' end
            return ok==true,why
        end,
        travel=function(what) return M.realm_travel(what) end})
    M.entry_flow=require('online.entry.ui.screen').new({kit=M.kit,flow=flow,theme=Ui.THEME,words=M.words,
        roster=roster,log=log,title=function() return M.at_title==true end})
    local function idle() return not flow.is_open() and not flow.loading() and M.at_title~=true end
    local rules=require('online.entry.rules').new({api=api,signin=may_call,clock=os.clock,log=log,idle=idle})
    -- Her outfit in Online goes to the server (online/entry/equip.lua), ticked with the flow.
    local equip=require('online.entry.equip').new({api=function() return api end,
        ready=function() return may_call() and idle() end,online=function() return M.online()==true end,
        character=flow.played,known=flow.equipped,status=link.status,tell=M.tell,log=log,clock=os.clock})
    -- The played character's closet look in Online goes to the server (online/entry/closet_look.lua), ticked with the
    -- flow. It reads the look while EVE stands in a world off the Online map.
    local closet_look=require('online.entry.closet_look').new({api=function() return api end,
        ready=function() return may_call() and idle() end,
        -- The Online save loaded, not only its name in use: after Quit to Title a coop save may load with
        -- saves=online still in the slot line (main/base.lua's M.online). Its look is no Online look.
        online=function() return (M.slot_line() or ''):find('^slot=online ')~=nil end,
        character=flow.played,known=flow.look,log=log,clock=os.clock,
        worn=function()
            if M.off_modules['closet'] or not M.closet_online_look then return false end
            return M.closet_online_look()
        end,
        world=function()
            local ok,world=pcall(require('core.where').world)
            local me=require('core.where').me()
            return ok and world==true and me~=nil and me.map~=nil and me.map~=require('online.entry.map.data').MAP
        end})
    local tick=M.entry_flow.tick
    function M.entry_flow.tick()
        tick()
        rules.tick()
        equip.tick()
        closet_look.tick()
    end
    M.entry_rules=rules.get
    M.entry_api={call=api.call,busy=api.busy,ready=function() return may_call() and idle() end,
        character=flow.played,null=require('online.entry.api').null}
    M.entry_card=flow.card
    local function when_ready(ask)
        return function(...)
            if not (may_call() and idle()) then return false,'the sign-in or the Online flow is not ready' end
            return ask(...)
        end
    end
    M.entry_home={plays=flow.plays,go=when_ready(flow.home),out=when_ready(flow.out),fresh=when_ready(flow.fresh)}
end,
},
}
