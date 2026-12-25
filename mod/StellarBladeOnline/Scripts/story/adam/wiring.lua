-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Adam (story/adam/): the Starfall Squad's mission giver. His talk (talk/talk.lua) is drawn by
-- ui/talk_box.lua, whose screen is the export adam_talk (main/base.lua's open_screen gives it the keys; main/pass.lua
-- ticks it every 250 ms). His spot (spot.lua, export adam_spot) is 7 m from Lieutenant Aria in SBO Xion, Online only:
-- SB's interact button, menu_key or View held there starts his talk (main/input.lua's M.SPOTS). His body stands
-- there (body/stand.lua: SB's own body, face and standing blend space of Adam). The export adam: talk() starts his
-- talk (true, or false and why), seen() whether the framing line was heard on this save (nil off a save of ours),
-- for the guide's objective (online.tour), at() his spot's place for the guide's world marker ({at, feet}, nil off the Online save).
-- Missions in his talk opens his missions screen (ui/missions/view.lua). The results page of a finished mission
-- (ui/results/view.lua) opens by itself once she is home in SBO Xion, from story.escalation's result(). The export
-- adam's shows_results() tells that module that the page can show. Both ride on the export adam_talk: one of the
-- three is open at a time and takes the keys. His missions page (ui/page.lua, export adam_page) is on the SBO menu's Modes
-- tab in Online, from anywhere. Talk opens it instead of the screen while the UI kit cannot show the screen. The class
-- is fight.classes' (M.classes.state(): nil without one, and off a coop save, as classes are). The framing line heard is
-- the SBO server's on the Online save (story.escalation's framing and mark_framing), else one file a save,
-- sbo-adam-<SteamID>-<coop index or online>.txt (an SBO server without the mission record).
-- The page's Start asks the SBO server to start the mission (story.escalation's start). Only a mission story.replay has
-- a start for (has_start()) is asked. Once the server started the run, story.replay's online(mission, on) reads her
-- state again from the server and writes the Online save again as that mission's start. SB reloads it from the zone EVE
-- stands in.
local screens -- new's: makes his talk box and his missions screen with their kit groups, for the build step.
return {
uses={'fight.classes','fight.tiers','online.entry','online.lobby','online.notices','online.saves','online.session','story.escalation',
    'story.replay'},
exports={'adam','adam_talk','adam_page','adam_spot'},
new=function(M)
local log=function(m) M.print('[SBO][ADAM] '..tostring(m)..'\n') end
local Player=require('core.player')
local story_replay=require('main.loader').get(M,'story.replay','story_replay')
-- This save's key (online.tour's key()): the SteamID and the coop index, or online; nil off a save of ours.
local function key()
    if not (M.link and M.sbo_slot('sbo adam',true)) then return nil end
    local id=('\n'..M.link.status()):match('\nmod=[^\r\n]* steamid=([1-9]%d*)')
    local slot=M.slot_line()
    local index=slot:find('^slot=online ') and 'online' or slot:match('^slot=coop index=(%d+)')
    return id and index and id..'-'..index or nil
end
local function file(k) return 'sbo-adam-'..k..'.txt' end
local function seen()
    local online=M.escalation.framing()
    if online~=nil then return online end
    local k=key()
    if not k then return nil end
    return ((M.link.read_file(file(k))) or ''):find('framing=1',1,true)~=nil
end
local function mark()
    if M.escalation.framing()~=nil then return M.escalation.mark_framing() end
    local k=key()
    if k then M.link.write_file(file(k),'framing=1\n') end
end
local FIGHT=3000 -- cm: an engaged enemy that near is a fight (fight.classes' copy of the SBO menu's, main/ui.lua).
local function fighting()
    local read,yes=pcall(function() return Player.engaged(Player.her(),FIGHT) end)
    return read and yes==true
end
-- Whether EVE is down or in a cutscene (fight.classes' copy of main/ui.lua's cutscene read).
local function away()
    local text='\n'..(M.link and M.link.status() or '')
    if text:match('\nengine=[^\r\n]* bike_life=[2-5]%f[%D]') then return true end
    local theater=text:match('theater=(%S+)') -- '-' plays too: its name was not read.
    if theater and theater~='none' and theater~='fault' then return true end
    local read,held=pcall(function() return Player.her():IsAttachedToLevelSequenceWithoutPlayable()==true end)
    return read and held
end
-- His voice (voice/voice.lua), his mouth and his gestures while a line of his shows (talk/mouth.lua, body/gestures.lua),
-- on his body.
local stand -- body/stand.lua's, made below.
local U,Keep=require('core.unreal'),require('core.keep')
local Mouth,Gestures=require('story.adam.talk.mouth'),require('story.adam.body.gestures')
Keep.want(Gestures.paths())
local Voice=require('story.adam.voice.voice')
local voice=Voice.new({log=log})
local names={} -- The engine's name of each text used here, made once.
local function fname(s)
    names[s]=names[s] or FName(s)
    return names[s]
end
local mouth=Mouth.new({log=log,now=os.clock,face=function() return U.valid(stand.part('face')) end,
    set=function(face,name,v) face:SetMorphTarget(fname(name),v,true) end,
    loop=function(f) LoopInGameThreadWithDelay(1,f) end})
local gestures=Gestures.new({fname=fname,now=os.clock,clip=Keep.get,
    anim=function() return U.valid(stand.part('anim')) end})
-- A gesture's call of the engine that raises is only logged: it never holds his talk open.
local function gesture(f,...)
    local ok,why=pcall(f,...)
    if not ok then log('gesture: '..tostring(why)) end
end
-- His mouth follows the wave when it plays, else the letters of the text.
local function speak(line,text,secs)
    if not line then voice.stop() end
    local wave=line and Voice.wave(line)
    local voiced=wave and voice.play(wave)
    mouth.say(line and (voiced and require('story.adam.voice.mouths')[wave] or Mouth.of(text)) or nil)
    gesture(gestures.line,line,voiced or secs)
    return voiced
end
local screen=nil -- ui/missions/view.lua's, made with the talk box below.
local talk=require('story.adam.talk.talk').new({speak=speak,words=M.words,class=function() return M.classes.state() end,
    seen=function() return seen()==true end,mark=mark,
    missions=function()
        if screen and screen.open() then return true end
        local ok,why,shown=M.menu.toggle('modes',M.adam_page)
        if ok then return true end
        return false,shown or why
    end,
    squad=function() return false,M.words().adam.talk.squad_off end,
    say=M.tell,now=os.clock})
local box=nil -- ui/talk_box.lua's, made by the build step screens (none without the kit).
local function noop() end
local results=nil -- ui/results/view.lua's, made with the talk box too.
local function missions_open() return screen~=nil and screen.is_open() end
local function results_open() return results~=nil and results.is_open() end
M.adam_talk={is_open=function() return missions_open() or results_open() or box~=nil and box.is_open() end,
    close=function()
        if screen then screen.close() end
        if results then results.close() end
        if box then box.close() end
    end,
    stop=function()
        if screen then screen.stop() end
        if results then results.stop() end
        if box then box.stop() else talk.stop() end
    end,
    nav=function(w)
        if missions_open() then return screen.nav(w) end
        if results_open() then return results.nav(w) end
        if box then box.nav(w) end
    end,
    tick=function()
        if M.off then return M.adam_talk.stop() end
        if screen then screen.tick() end
        if box then box.tick() end
        if results then results.tick() end
    end,
    frame=noop}
M.adam={
    -- Starts his talk: true, or false and why. His spot (adam_spot) and the page's Talk to Adam row call it.
    talk=function()
        if M.off then return false,M.OFF end
        if not box then return false,'the UI is not up yet' end
        if talk.start() then return true end
        return false,'his talk is open already'
    end,
    seen=seen,
    -- True while the results page can show: story.escalation then keeps its notice of a mission done to itself.
    shows_results=function() return results~=nil and M.off~=true and not M.kit.off() end,
    greet=function() return gestures.show('notice') end, -- For the camera of Lily's intro (online.tour).
    -- His place for the guide's world marker and its intro's camera (online.tour): his spot's at() with the way his body
    -- faces (yaw, nil without one). nil off the Online save.
    at=function()
        local p=M.adam_spot.at()
        if p then p.yaw=stand.yaw() end
        return p
    end,
}
M.adam_spot=require('story.adam.spot').new({me=require('core.where').me,
    shown=function() return M.off~=true and M.online()==true end, -- Adam is Online's (Q113).
    open=function()
        local ok,why=M.adam.talk()
        if not ok then M.report(ok,why); M.say(why) end
    end})
-- His body at his spot (body/stand.lua), ticked with his talk box: after sbo off too, so it leaves.
local game=nil -- body/game.lua, loaded at his first build: it reads the engine (UEHelpers).
local function body_game() game=game or require('story.adam.body.game') return game end
stand=require('story.adam.body.stand').new({me=require('core.where').me,
    game={load=function(p) return body_game().load(p) end,spawn=function(...) return body_game().spawn(...) end,
        same=function(d) return body_game().same(d) end,remove=function(d) return body_game().remove(d) end,
        sweep=function(...) return body_game().sweep(...) end,holo=function(...) return body_game().holo(...) end,
        pod=function(...) return body_game().pod(...) end},
    shown=function() return M.off~=true and M.online()==true end,
    store=M.link and M.link.store('sbo-adam-body.txt') or {load=function() end,save=function() end},
    pod_store=M.link and M.link.store('sbo-adam-pod.txt') or {load=function() end,save=function() end},
    log=log,off=function() return M.off end})
local talk_tick=M.adam_talk.tick
M.adam_talk.tick=function()
    stand.tick()
    talk_tick()
    gesture(gestures.tick)
end
-- His missions page. The mission record is story.escalation's (open, done_at, top and name: nil in Online and off a
-- coop save, so in Online the page says the record is not there yet; ESC-4 moves it to the Online save). shortcut: the
-- squad is the player alone until the Online party exists (Q52); then members() lists each member's top.
local function has_start(i)
    local replay=story_replay()
    return replay~=nil and replay.has_start(i)
end
local tiers=require('main.loader').get(M,'fight.tiers','tiers')
-- Why a mission cannot be played at tier t now, else nil: the enemies of every tier above Dawn need fight.tiers. After
-- a fault of it they would stay plain until the game restarts while the mission counts for its tier.
local function no_tier(t)
    local on=tiers()
    if t>1 and not (on and on.state().native~='faulted') then return M.words().adam.page.no_tier end
end
local calls={
    hidden=function() return M.off==true or M.online()~=true end, -- Adam is Online's (Q113).
    members=function() return {M.escalation.top(),n=1} end,
    open=function(i) return M.escalation.open(i) end,
    done_at=function(i,t) return M.escalation.done_at(i,t) end,
    name=function(i) return M.escalation.name(i) end,
    talk=function()
        M.menu.close()
        return M.adam.talk()
    end,
    start=function(i,t)
        local p=M.words().adam.page
        if not M.classes.state() then return false,p.no_class end
        if not has_start(i) then return false,p.no_instance end -- Before the server opens a run (MIS-1).
        if no_tier(t) then return false,no_tier(t) end
        local ok,why=M.escalation.start(i,t,function(run)
            if not run then return end -- The refusal is said by story.escalation.
            local function loads(went,said)
                log('run '..run..': mission '..i..' in Online '..(went and 'asked: ' or 'refused: ')..tostring(said))
                local key=went and 'started' or 'no_load'
                M.tell(function(w) return w.adam.page.server[key]:format(i,w.difficulty[t]) end)
            end
            local replay=story_replay()
            local asked,why=false,'story.replay is off'
            if replay then asked,why=replay.online(i,loads) end
            if not asked then loads(false,why) end
        end)
        if ok then return true,p.server.asked:format(i) end
        return false,why=='wait' and p.server.wait or p.no_instance
    end,
    -- Mid-mission play (story.escalation's): her open run plays on from its mission save on this PC, else its mission's
    -- start again; Give up ends it; Join takes the invite of her Coop session's host.
    run=function() return M.escalation.run() end,
    invite=function() return M.escalation.invite() end,
    resume=function()
        local w=M.words()
        local p=w.adam.page
        local r=M.escalation.run()
        if not r then return false,p.mid.no_run end
        if no_tier(r.tier) then return false,no_tier(r.tier) end
        local replay=story_replay()
        if not replay then return false,'story.replay is off' end
        local kept=M.escalation.resumable()
        -- Not looked for yet: her mission's start would replace the copy of a run she is in the middle of.
        if kept==nil and has_start(r.mission) then return false,p.server.wait end
        local function loads(went,said)
            log('run '..r.run..': mission '..r.mission..(kept and ' resume' or ' again')
                ..(went and ' asked: ' or ' refused: ')..tostring(said))
            if went then M.escalation.resumed() end
        end
        local went,said
        if kept then
            went,said=replay.resume(r.mission)
        else -- Her state is read from the server first: a refusal after that comes as a notice.
            went,said=replay.online(r.mission,function(ok,why)
                loads(ok,why)
                if not ok then M.tell(function(v) return v.adam.page.mid.no_resume:format(r.mission) end) end
            end)
        end
        if kept or not went then loads(went,said) end
        if not went then return false,p.mid.no_resume:format(r.mission) end
        return true,p.mid[kept and 'resumed' or 'restarted']:format(r.mission,w.difficulty[r.tier])
    end,
    giveup=function()
        local p=M.words().adam.page
        local r=M.escalation.run()
        local ok,why=M.escalation.giveup()
        if ok then return true,p.mid.giveup_asked:format(r.mission) end
        return false,why=='wait' and p.server.wait or p.mid.no_run
    end,
    join=function()
        local p=M.words().adam.page
        local i=M.escalation.invite()
        if i and not has_start(i.mission) then return false,p.no_instance end -- Before the join: it could not load.
        if i and no_tier(i.tier) then return false,no_tier(i.tier) end
        local ok,why=M.escalation.join()
        if ok then return true,p.mid.join_asked:format(i.mission) end
        return false,why=='wait' and p.server.wait or p.server.refused:format(p.mid.words.no_invite)
    end,
}
M.adam_page=require('story.adam.ui.page').new(calls)
-- His missions screen over the same calls. Its emblems are SBO's drawings of the mod folder (ui/missions/emblems, and
-- the classes' in ui/results/emblems, story.adam's copy of fight/classes/emblems), imported with the engine's
-- ImportFileAsTexture2D as fight.classes imports its own, once (again once the engine freed one: another object can then
-- sit at its address, so the name is compared too). A failed import is said once: its image stays empty.
local emblems={} -- {t= the texture, full= its full name} by name, false once an import failed.
local function emblem(name,folder)
    local had=emblems[name]
    if had==false then return false end
    local t=had and U.valid(had.t)
    if t and U.text(t:GetFullName())==had.full then return t end
    local pc=U.controller()
    if not (pc and M.folder) then return nil end
    local ok,got=pcall(function()
        return U.valid(U.find('/Script/Engine.Default__KismetRenderingLibrary'):ImportFileAsTexture2D(pc,
            M.folder..'\\Scripts\\story\\adam\\ui\\'..(folder or 'missions')..'\\emblems\\'..name..'.png'))
    end)
    if ok and got then emblems[name]={t=got,full=U.text(got:GetFullName())} return got end
    emblems[name]=false
    log('missions: '..name..'.png did not load ('..tostring(ok and 'no texture' or got)..')')
    return false
end
local Art=require('story.adam.ui.missions.art')
Keep.want(Art.paths())
-- Whether nothing keeps the results page from opening: EVE stands in SBO Xion with the loading screen gone and our HUD
-- shown, no Play loads, no screen of ours and no menu of the game is up, no scene and no fight.
local function may()
    local m=require('core.where').me()
    if not (m and m.map==require('story.adam.spot').MAP) or M.hud_shown~=true or M.entry_flow.loading()==true
        or not ('\n'..(M.link and M.link.status() or '')):find('\nengine=[^\r\n]* warp=idle') then return false end
    if M.approval.is_open() or M.lobby.is_open() or M.code_box.is_open() or M.box.is_open() or M.saves_ui.is_open()
        or M.sanction_card.is_open() or M.wheel and M.wheel.is_open() then return false end
    return M.open_screen()==nil and not (M.kit.paused(true) or M.kit.menu_held(true)) and not (away() or fighting())
end
function screens()
    box=require('story.adam.ui.talk_box').new({kit=M.kit,talk=talk,words=M.words,log=log,now=os.clock,
        fighting=fighting,away=away})
    calls.words,calls.me=M.words,function() return M.link and M.link.me() end
    calls.class=function() return M.classes.state() end
    screen=require('story.adam.ui.missions.view').new({kit=M.kit,keep=Keep,words=M.words,log=log,now=os.clock,
        model=require('story.adam.ui.missions.model').new(calls),fighting=fighting,away=away,say=M.tell,emblem=emblem,
        warm=function() return M.off~=true and M.online()==true end,
        load=function(path) return body_game().load({path=path,asset=true}) end,
        loop=function(f) LoopInGameThreadWithDelay(1,f) end,
        busy=function()
            local s=M.open_screen()
            return s~=nil and s~=M.adam_talk
        end})
    results=require('story.adam.ui.results.view').new({kit=M.kit,keep=Keep,words=M.words,log=log,now=os.clock,
        fighting=fighting,away=away,say=M.tell,emblem=emblem,may=may,
        load=function(path) return body_game().load({path=path,asset=true}) end,
        loop=function(f) LoopInGameThreadWithDelay(1,f) end,busy=function() return M.open_screen()~=nil end,
        result=function() return M.escalation.result() end,seen=function(run) M.escalation.result_seen(run) end,
        open=calls.open,done_at=calls.done_at,name=calls.name,class=calls.class})
end
return require('story.adam.commands').new({
    here=function()
        local m=require('core.where').me()
        if not m then return nil,'adam here: EVE is not in the world' end
        return stand.here(m.at)
    end,
    pod=function()
        local m=require('core.where').me()
        if not m then return nil,'adam pod: EVE is not in the world' end
        return stand.pod_here(m.at,U.value_of(Player.her():K2_GetActorRotation()).Yaw)
    end,
    gesture=gestures.show,
    results=function(i)
        if not results then return false,'the UI is not up yet' end
        return results.open(require('story.adam.ui.results.model').made(i))
    end,
    probe=function()
    return require('story.adam.probe').run({find_all=function(n) return FindAllOf and FindAllOf(n) end,
        each=U.each,text=U.text,
        her=function() local ok,p=pcall(Player.her); return ok and p or nil end,
        spot=function() local s=M.adam_spot.at(); return s and s.feet end,log=log})
end})
end,
build={
screens=function(M,Ui) screens() end,
},
}
