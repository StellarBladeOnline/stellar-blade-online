-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Lily's guide (online/tour/): Lily stands in SBO Xion (lily.lua, body.lua) and walks the player through
-- SBO's systems one quest at a time (quests.lua, chain.lua). Her page (ui/page.lua, export tour_page) is on the SBO
-- menu's Modes tab; at her spot (export tour_spot) menu_key or View held opens it (main/input.lua's M.SPOTS).
-- main/pass.lua ticks M.tour every 250 ms. It runs on the Online save only (Schizo, 17 Dec: everything SBO goes on the
-- Online save). The tour and the social quest are one file an account, sbo-tour-<SteamID>-online.txt; Lily's intro is
-- one file a character slot, sbo-tour-intro-<character id>.txt, keyed by online.entry's entry_flow.played()
-- (M.tour.intro). Both files are interim: where the server keeps first-hour progress is MotherSphere's Q86. Lily pays
-- nothing here: her gift is the SBO server's. The quests (quests.lua): the tour of SBO Xion walks its stops
-- (stops/stops.lua: a marker leads to each, Lily's radio line plays on arrival) while Survival Protocol is installed;
-- the social quest is passed over until its steps are built (they wait for the server); Adam's talk is here while
-- story.adam is on and the server has the class record (its export adam: seen() the framing line heard); the optional
-- stops wait for the first story mission, whose record is the SBO server's (first_mission() false until then).
-- The objective (objective/objective.lua): M.tour.target() the first hour's next target ('tour', 'social', 'aria',
-- 'adam' or nil) for the map icons; its build step hud draws it as SB's quest line (ui/objective_hud.lua). Aria counts
-- while fight.classes reads a save with no class (M.classes.state() nil with a key) and Aria not met (M.classes.met(),
-- the Online class record's), nothing while that record is unread (state()'s why 'server'), Adam while story.adam's
-- framing line is unheard. The world markers (Q14): one on each of Aria and Adam until the first talk with each, at the
-- place fight.classes' classes.at() and story.adam's adam.at() give. SB draws them as its own quests' through
-- world.markers (M.markers.want). Without it the kit's own do (ui/marker.lua, which the build step hud adds too).
-- Lily's intro (intro/intro.lua drawn by ui/intro_box.lua, its camera intro/pan.lua, export tour_intro: main/base.lua's open_screen gives it the
-- keys): once a character slot, when EVE stands on SBO Xion's map and the loading screen is gone.
-- Lily's voice (voice/voice.lua): each of her lines here plays its wave of zSBO_LilyVoice_P as its text shows; without
-- the pak the text shows alone. Her lines with no wave (tour.finished, tour.again) stay text only. Her mouth moves with
-- each wave (voice/mouth.lua). She has a gesture for each line of her intro (voice/gestures.lua).
return {
uses={'online.modes.sp','online.entry','online.session','story.adam','fight.classes','closet','fight.gunmode',
    'world.markers'},
exports={'tour','tour_page','tour_spot','tour_intro'},
new=function(M)
local log=function(m) M.print('[SBO][TOUR] '..tostring(m)..'\n') end
local sp=require('main.loader').view(M,'sp_tour')
local me=require('core.where').me
local Lily=require('online.tour.lily')
local Voice=require('online.tour.voice.voice')
local voice=Voice.new({log=log})
local Gestures=require('online.tour.voice.gestures')
local U,Keep=require('core.unreal'),require('core.keep')
Keep.want(Gestures.paths())
-- Her parts too. Asked for at the arrival they waited behind the map's own loads: she stood 15 s after EVE (game log of
-- 21 December 2026), after her first line.
for _,p in ipairs(Lily.PARTS) do Keep.want({p.path}) end
local lily -- Lily where she stands (lily.lua), made below.
local names={} -- The engine's name of each text used here, made once.
local function fname(s)
    names[s]=names[s] or FName(s)
    return names[s]
end
local mouth=require('online.tour.voice.mouth').new({log=log,now=os.clock,
    face=function() return U.valid(lily.part('face')) end,
    set=function(face,name,v) face:SetMorphTarget(fname(name),v,true) end,
    loop=function(f) LoopInGameThreadWithDelay(1,f) end})
local gestures=Gestures.new({fname=fname,clip=Keep.get,anim=function() return U.valid(lily.part('anim')) end})
-- A gesture's call of the engine that raises is only logged: it never holds the intro open.
local function gesture(f,...)
    local ok,why=pcall(f,...)
    if not ok then log('gesture: '..tostring(why)) end
end
-- Plays the wave of a line's key (voice/voice.lua's keys) with her mouth and her gesture: its seconds, or nil. nil
-- stops the one playing.
local function speak(k)
    gesture(gestures.line,k)
    if not k then
        voice.stop() mouth.say(nil)
        return
    end
    local wave=Voice.wave(k)
    local secs=voice.play(wave)
    mouth.say(secs and require('online.tour.voice.mouths')[wave] or nil)
    return secs
end
-- The account's key on the Online save: <SteamID>-online; nil off the Online save.
local function key()
    if not (M.link and (M.slot_line() or ''):find('^slot=online ')) then return nil end
    local text=M.link.status() -- Searched as it is, with no copy (main/base.lua's slot_line).
    local id=text:match('^mod=[^\r\n]* steamid=([1-9]%d*)') or text:match('\nmod=[^\r\n]* steamid=([1-9]%d*)')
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
-- The tour's stops: the vending kiosk and Survival Protocol's cabinet, so they are in use while SP is installed.
local stops=require('online.tour.stops.stops').new({me=me,here=function() return sp.installed()==true end,
    say=function(id)
        M.tell(function(w) return w.tour.says:format(w.tour.lily,w.tour.stops[id]) end)
        speak('stop_'..id)
    end})
-- Each quest's system is here (has), and its signal (sees). An off module's stub answers nil.
local has={
    tour=stops.here,
    social=function() return false end, -- shortcut: no social steps yet (LILY-07 waits for the server); same.
    -- Not on a server without the class routes (state()'s why 'online'): Adam sends EVE to Aria first, who is not there.
    adam=function()
        return on('story.adam') and type(M.adam)=='table'
            and not (on('fight.classes') and select(2,M.classes.state())=='online')
    end,
    closet=function() return on('closet') end,
    wheel=function() return M.functions~=nil end,
    gun=function() return on('fight.gunmode') and M.settings.gun_mode~=false end,
    clerk=function() return sp.installed()==true end,
}
local sees={
    tour=stops.done,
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
        local words=id=='quest' and t.quests[a[1]].say or id=='reminder' and t.reminders[a[1]]
            or t[id]:format(table.unpack(a,1,a.n))
        return t.says:format(t.lily,words)
    end)
    if id=='quest' or id=='reminder' then speak(id..'_'..a[1]) end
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
    key=function(id) return keys[id] and keys[id]() end,
    intro_seen=intro.seen,play_intro=function() return M.tour_intro.play() end,voice=speak})
local Body=require('online.tour.body')
lily=Lily.new({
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
-- Lily, Aria and Adam stand on SBO Xion's map: on another map their places mean nothing.
local function in_xion()
    local m=me()
    return m~=nil and m.map==Lily.MAP
end
-- Lily's intro: the logic. Its box is made at the first tick with the kit (main/ui.lua makes it after every new).
-- Its camera shows Lily where she stands (lily.at()), Adam and Aria at the places their modules export (M.adam.at(),
-- M.classes.at()).
local pan=require('online.tour.intro.pan').new({log=log,now=os.clock,me=me,actors=require('core.actors'),
    player=require('core.player'),unreal=require('core.unreal'),
    place=function(id)
        if not in_xion() then return nil end
        if id=='lily' then return lily.at() end
        local e=id=='adam' and M.adam or id=='aria' and M.classes
        return type(e)=='table' and type(e.at)=='function' and e.at() or nil
    end,
    store=function(id)
        return M.link and M.link.store('sbo-tour-pan-'..id..'.txt')
            or {load=function() end,save=function() end,clear=function() end}
    end})
local looked=nil -- Whom the camera shows: 'adam', 'aria', 'lily' or nil for EVE.
local arrival=false -- The intro starts as the loading screen lifts: its first shot is a cut under the black.
local talk=require('online.tour.intro.intro').new({words=M.words,
    tour=function() chain.start() end,
    done=function() if not intro.mark() then log('intro: not marked seen') end end,voice=speak,
    look=function(id)
        pan.look(id,arrival)
        if id==looked then return end -- Two lines on the same one: one greeting.
        looked=id
        local shown=id=='adam' and M.adam or id=='aria' and M.classes -- The camera shows them close: they greet.
        if shown and shown.greet then gesture(shown.greet) end
    end})
local box=nil
local function noop() end
M.tour_intro={is_open=function() return box~=nil and box.is_open() end,
    close=function() if box then box.close() end end,
    stop=function() if box then box.stop() else talk.stop() end end,
    nav=function(w) if box then box.nav(w) end end,
    -- Lily's page (Q10): the SBO menu closes, so the intro gets the keys (open_screen asks the menu first).
    play=function()
        if not (box and talk.start()) then return false end
        if M.menu then M.menu.close() end
        log('intro: plays again')
        return true
    end,
    tick=noop,frame=noop}
local ARRIVE=4 -- 250 ms passes on SBO Xion's map before the intro: the entry's black is down then.
local LATE=40 -- Passes the intro waits for the loading screen and for Lily's body, some seconds each. Then it plays.
-- SB's loading screen is gone: it covers the map until SB's warp ends (warp=busy in the DLL's engine line).
local function engine_line() return ('\n'..(M.link and M.link.status() or '')):match('\nengine=([^\r\n]*)') or '' end
local function lifted() return engine_line():find(' warp=idle',1,true)~=nil end
local here=0 -- Passes EVE has stood on SBO Xion's map since she came.
local came=false -- This arrival had its intro or its reminder.
-- Each tick: the box. Once an arrival is ARRIVE passes old and the loading screen lifted: the intro when this slot's is
-- not seen, once Lily stands and neither a screen of ours nor a menu of the game is open, else Lily's one reminder line
-- for the first hour's next target (Aria, Adam or the social quest) when there is one.
local function intro_tick()
    if not box and M.kit then
        box=require('online.tour.ui.intro_box').new({kit=M.kit,intro=talk,words=M.words,log=log,now=os.clock,
            busy=pan.busy})
    end
    pan.tick()
    gesture(gestures.tick)
    if M.off then speak(nil) return M.tour_intro.stop() end
    here=in_xion() and here+1 or 0
    if here==0 then came=false end
    local late=here>=LATE
    if here>=ARRIVE and not came and (late or lifted()) then
        local seen=intro.seen()
        came=seen~=false or box~=nil and M.open_screen()==nil and not (M.kit.paused() or M.kit.menu_held())
            and (late or lily.at()~=nil)
        arrival=true
        local plays=came and seen==false and talk.start()
        arrival=false
        if plays then log('intro: plays')
        elseif seen==true then
            local t=M.tour.target()
            if t=='aria' or t=='adam' or t=='social' then say('reminder',t) end
        end
    end
    if box then box.tick() end
end
-- The first hour's next target, or nil off the Online save and after sbo off. Skip the guide drops only Lily's own
-- targets (a skipped chain has no current quest): Aria and Adam stay (Q4, Q14, Q93).
-- The objective's inputs ({at, class, adam}, as objective.lua's target() takes them), or nil off the Online save and
-- after sbo off.
local function state()
    if M.off or not key() then return nil end
    local v=chain.view()
    if not v then return nil end
    local class,wait,adam=nil,nil,nil
    if on('fight.classes') and type(M.classes)=='table' then
        -- state(): the class, nil, the save's key; nil and why without a key: 'server' while the Online class record is
        -- unread, 'online' with no record on this server (classes off in Online). met(): Aria's first talk heard.
        local id,why,k=M.classes.state()
        if k then class=id~=nil or M.classes.met()==true else wait=why=='server' end
    end
    if has.adam() then adam=M.adam.seen()~=true end
    return {at=v.at,class=class,wait=wait,adam=adam}
end
local function target()
    local v=state()
    return v and require('online.tour.objective.objective').target(v) or nil
end
-- The world markers (Q14): Aria and Adam until the first talk with each, at the place their module exports
-- (M.classes.at(), M.adam.at(): {at=the anchor over the NPC, feet=its place} or nil). Adam's is his talk spot's in
-- SBO Xion (story/adam/spot.lua), Aria's where she stands (fight/classes/trainer/aria.lua).
local function marks()
    local v,out=state(),{}
    if not v or not in_xion() then return out end
    if v.at=='tour' then out.stop=stops.mark() end
    local from={aria=v.class==false and M.classes,adam=v.adam==true and M.adam}
    for _,id in ipairs(require('online.tour.objective.objective').marks(v)) do
        local e=from[id]
        local ok,p=pcall(function() return type(e.at)=='function' and e.at() or nil end)
        if ok and type(p)=='table' and p.at then out[id]=p end
    end
    return out
end
-- marks() as world.markers takes them: target()'s first with the main quest's icon, the others with a side quest's.
local function quests(places)
    local out,main={},target()
    if main=='tour' then main='stop' end
    for _,id in ipairs({main or false,'stop','aria','adam'}) do
        if places[id] and (id~=main or not out[1]) then out[#out+1]={type=id==main and 0 or 1,at=places[id].at} end
    end
    return out
end
-- The objective in words w (M.words() when nil, read only when there is a target), or nil.
local function objective(w)
    local t=target()
    if not t then return nil end
    local o=(w or M.words()).tour
    return t=='aria' and o.objective.aria or o.quests[t].name
end
local touring=false -- The tour was Lily's current quest at the last tick.
M.tour={gesture=gestures.show,body=lily.body,intro=intro,target=target,marks=marks,objective=objective,tick=function()
    if not M.off then
        chain.tick()
        local v=chain.view()
        local now=v~=nil and v.at=='tour'
        if now and not touring then stops.reset() end -- Given or played again: from the first stop.
        touring=now
        if now then stops.tick() end
    end
    lily.tick()
    intro_tick()
    -- The line and the markers show in the world only: not at the title, on the entry flow's screens (Characters,
    -- Identity...) or another of our screens (main/base.lua's open_screen), nor while the game is paused or SB's
    -- loading screen still covers the map. An engine line without warp= (its read faulted) hides nothing. No target
    -- while Lily's intro plays: SB shows them anew after it.
    local map=M.at_title~=true and not engine_line():find(' warp=busy',1,true)
    local world=map and M.open_screen()==nil
    local places=map and not M.tour_intro.is_open() and marks() or {}
    local ours,shown=M.markers.want(quests(places),not world) -- nil: SB does not draw them.
    if M.tour.hud then
        -- SB's quest line comes and goes with its markers. The chat's open box covers its place.
        local line=world and (not ours or shown) and not (M.box and M.box.is_open()) and objective()
        M.tour.hud.draw(line and not (M.kit and M.kit.paused()==true) and M.words().tour.title or nil,line or nil)
    end
    -- shortcut: placed every 250 ms, so a marker trails a fast camera turn; only without SB's own.
    if M.tour.marker then
        local m=me()
        M.tour.marker.draw(world and not ours and places or {},m and m.at,os.clock())
    end
end}
return require('online.tour.commands').new({chain=chain,lily=lily,gesture=gestures.show,place=function()
    local m=me()
    return m and m.map==Lily.MAP and Body.here() or nil
end})
end,
build={
hud=function(M,Ui)
    if not (M.kit and M.tour) then return end
    M.tour.hud=require('online.tour.ui.objective_hud').new({kit=M.kit})
    M.tour.hud.build()
    M.tour.marker=require('online.tour.ui.marker').new({kit=M.kit,theme=Ui.THEME})
    M.tour.marker.build()
end,
},
}
