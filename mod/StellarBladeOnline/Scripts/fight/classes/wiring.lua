-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Classes (fight/classes/): one class a save, chosen on Lieutenant Aria's class screen (ui/choice/) or
-- with sbo class pick. The class page (ui/page.lua, export classes_page, on the SBO menu's Modes tab) shows them.
-- Classes work on a coop save, alone or in a Coop
-- session and on the Online save, never on the player's own saves: the SBO server decides on the Online save.
-- The choice is one file a coop save, sbo-class-<SteamID>-<coop index>.txt. classes (choice.lua) answers state() for
-- the other modules. The XP and the steps bought of its classes are a second file, sbo-class-progress-<SteamID>-<coop
-- index>.txt (progress/store.lua). A file of the first format is kept beside it as <the same>.old.txt. A replay save
-- (story.replay) has the files of the save it was made from. XP comes from Survival Protocol's Beta Seeds ledger, the
-- story missions Difficulty (story.escalation) counts and the skills used in a fight (progress/xp.lua). The difficulty
-- tier opens the nodes. Every coop save has one, Dawn (1) from its first moment.
-- The class tree page (ui/steps_page.lua, export class_tree_page, under the class page) and sbo class buy their steps.
-- The class tree screen (ui/tree/view.lua, export class_tree_screen) shows the class's skills as lanes in the look of
-- SB's own pages and buys them too: the page's first row asks it, the next classes tick closes the SBO menu
-- and opens it, Back (Esc, pad Circle, a right click) opens the menu again on that page; sbo class screen opens it at
-- once, its Back opens no menu. The class screen (ui/choice/) is part of the same export: its Class tree button opens
-- the tree over it, Back returns to it. SB's art (ui/art.lua) is wanted from the keep when the module is made, SBO's
-- drawings are read one a tick (ui/pictures.lua), the kit groups added by the build step screens, under the host's
-- question and the sanction card. The classes tick and frame drive both; class_rows.tick stops them after sbo off.
-- The page also buys a skill's variant (progress/skill_variants.lua) with world.raids' grade points (export
-- raid_grades) and switches it out of a fight.
-- The skills have their data (classes.lua, progress/skill_nodes.lua) and their table rows (rows/rows.lua, export
-- class_rows, with the native link only: main/pass.lua asks them at the title and ticks them). classes.tick writes the
-- numbers of the steps bought into the live rows (rows/live.lua).
-- classes.use(i) uses tool i of the class (tools/use.lua) and says a refusal on screen. main/pass.lua runs
-- classes.tick for the cooldowns (tools/cooldown.lua) and the XP while SBO is on. The tools are off in a race, a match
-- lobby, the SBO lobby and the PvP test and on the bike. They run with SBO's rifle out (fight.gunmode), unless sbo
-- class rifle off asked otherwise. They run in raids, world tiers, Survival Protocol and Night Operation. The tier band
-- is the highest of world tiers', the raid boss's and the Survival Protocol run's.
-- A module of these that is off answers nothing, so it bars nothing and has no tier.
-- classes.open(device, held) opens the class wheel (ui/wheel.lua) and says a refusal on screen. It refuses and closes
-- where the tools are off, while EVE is down and in a cutscene. Whether a wheel is up: M.wheel.is_open().
-- The grenade button held opens it too (wheel/button.lua): classes.tick asks the native part for the button where the
-- tools are on, main/frame.lua runs classes.frame each frame. With no class or with SBO's UI off the button is the
-- game's.
-- The game's four Burst buttons start the class's open skills where the tools are on (burst/): classes.tick puts them
-- there or puts EVE's own back, classes.frame asks the native part for a start. class_rows.tick puts EVE's own back
-- after sbo off, since main/pass.lua runs no classes.tick then.
-- What a skill looks like (looks/): classes.tick builds the shows of the class played, one a pass, and writes them into
-- the live rows. classes.frame starts and ends the lights of a skill that started. class_rows.tick puts the game's
-- shows back after sbo off. Once a kit step has turned this module off a loop of its own does that.
-- classes.tick also runs the passives of the class and Field dressing, the self-heal of every class but the Vitalist
-- (passives/engine.lua). Their triggers come with the Burst poll of classes.frame. class_rows.tick ends their rows on
-- EVE after sbo off.
-- On the Online save the SBO server keeps the class record of the played character (online/record.lua, through
-- online.entry's entry_api): the key is <SteamID>-online-<character>, choice.lua and progress/store.lua read and write
-- the record in place of files, a pick and a respec wait for the server's answer (a notice), skill use and step buys
-- go through its pending file. The ledger and the story missions give no XP there: the server grants mission XP.
-- Aria's first talk heard (met) is the record's: classes.met(). classes.spent() is the XP spent in the active class's
-- tree (the recommended level, Q114). An SBO server without the routes leaves classes off in Online, as before.
-- classes.respec() clears the tree of the class being played for Beta Seeds through Survival Protocol's ledger (export
-- sp_class) and gives its XP back (progress/respec.lua). Lieutenant Aria offers it; SP off refuses it as seeds_off.
-- Lieutenant Aria (trainer/aria.lua) stands in SBO Xion on a coop save and in Online with its record: a display body
-- painted navy and teal (trainer/paint.lua). Her spot (export class_spot: hint and press, for main/input.lua's
-- M.SPOTS) starts her talk, whose first row opens the class screen, as sbo class trainer does. classes.tick ticks her;
-- class_rows.tick ticks her after sbo off, so the body leaves. class_rows is there with the native link only: without
-- it the body is swept at the next Lua load or map change. Her place is Aria.AT (Schizo's, 15 December): sbo class
-- trainer here moves her until the mod reloads. The pause menu's Online page lists Classes in its left list (export
-- class_block, main/input.lua): its row opens the class tree screen once SB closed the pause menu, on any map, so steps
-- and variants are bought anywhere; the class still changes only at Aria. Back on a screen opened there asks the
-- closet's pause_open_equip for the pause menu again, then enters the Online page on Classes (ui/kit/pause_tab.lua's
-- enter_online) once SB shows a tab. SB's own Skills page (the pause menu's tab 5) shows a 'Class Tree' key hint beside
-- SB's hints while a class is played (ui/skills_entry.lua, built with the screen): C (main/keys.lua through the export
-- class_skills_key) or R3 (the closet's pad_bits) closes the pause menu and opens the screen. Back on a screen opened
-- there opens the pause menu on the Skills page again through the native part's sbo_class_open_skills
-- (native/src/fight/classes/skills_open.h).
local screens -- new's: makes the screens and their kit groups, for the build step.
return {
uses={'characters','closet','fight.gunmode','fight.tiers','online.entry','online.lobby','online.modes.race',
    'online.modes.sp','story.escalation','story.replay','world.raids'},
exports={'classes','classes_page','class_tree_page','class_rows','class_spot','class_tree_screen','class_block',
    'class_skills_key'},
new=function(M)
local function steamid()
    -- Asked several times a frame: the text is searched as it is, with no copy (main/base.lua's slot_line).
    local text=M.link and M.link.status() or ''
    return text:match('^mod=[^\r\n]* steamid=([1-9]%d*)') or text:match('\nmod=[^\r\n]* steamid=([1-9]%d*)')
end
-- The class record of the Online save (online/record.lua).
local record=require('fight.classes.online.record').new({api=require('main.loader').get(M,'online.entry','entry_api'),
    steamid=steamid,
    read=function(name) return (M.link.read_file(name)) end,
    write=function(name,text) return M.link.write_file(name,text) end,
    tell=M.tell,clock=os.clock,log=function(m) M.print('[SBO][CL] '..tostring(m)..'\n') end})
local function online_key(key) return key:find('-online-',1,true)~=nil end
-- This save's key: the SteamID and the coop index, in a replay save that of the save it was made from; nil and why
-- where classes are off. A replay of an unknown save has none.
local function save()
    if M.off then return nil,M.OFF end
    if not M.link then return nil,'link' end
    if M.online() then return record.key() end
    local index=(M.slot_line() or ''):match('^slot=coop index=(%d+)')
    local from=M.story_replay.source()
    if index and from~=nil then index=from end
    if not index then return nil,'save' end
    local id=('\n'..(M.link.status() or '')):match('\nmod=[^\r\n]* steamid=([1-9]%d*)')
    if not id then return nil,'link' end
    return id..'-'..index
end
local function file(key) return 'sbo-class-'..key..'.txt' end
local U=require('core.unreal')
local log=function(m) M.print('[SBO][CL] '..tostring(m)..'\n') end
local Player,Effect=require('core.player'),require('core.effect')
local Classes=require('fight.classes.classes')
local Nodes=require('fight.classes.progress.skill_nodes')
local FIGHT=3000 -- cm: an engaged enemy that near is a fight (the SBO menu's, main/ui.lua).
local use,passives
-- An EVE who cannot be read bars nothing.
local function fighting()
    local read,yes=pcall(function() return Player.engaged(Player.her(),FIGHT) end)
    return read and yes==true
end
local function cooling() return use.cooling() end
M.classes=require('fight.classes.choice').new({
    save=save,
    read=function(key)
        if online_key(key) then return record.choice_text() end
        return (M.link.read_file(file(key)))
    end,
    write=function(key,text)
        if online_key(key) then return record.write_choice(text) end
        return M.link.write_file(file(key),text)
    end,
    rev=record.rev,
    cooling=cooling,fighting=fighting, -- Read at a choice only.
})
-- The difficulty tier (story.escalation's), 1 to 6, or false while it cannot be told (its file does not read, its save
-- is not there yet, its module is off). The ledger's lines wait then, so no XP is lost under a lower cap.
local function tier()
    if M.escalation.state()~='open' then return false end
    return M.escalation.tier()
end
local function progress_file(key) return 'sbo-class-progress-'..key..'.txt' end
local store=require('fight.classes.progress.store').new({
    save=save,tier=tier,clock=os.clock,log=log,online_free=M.online,rev=record.rev,
    day=function() return os.date(M.online() and '!%Y-%m-%d' or '%Y-%m-%d') end, -- The server's day is UTC.
    read=function(key) -- fight.classes' copy of story/escalation/wiring.lua's read.
        if online_key(key) then return record.store_text() end
        local name=progress_file(key)
        local text,_,code=M.link.read_file(name)
        if text then return text end
        if code and code~=2 then return nil,true end -- 2: there is none.
        -- A write that stopped between its remove and its rename (core/link.lua's put) left the only copy here. Cut
        -- short it is a damaged file, which is never written over. Empty it holds nothing to keep.
        local beside,_,held=M.link.read_file(name..'.tmp')
        if not beside and held and held~=2 then return nil,true end
        return beside~='' and beside or nil
    end,
    write=function(key,text)
        if online_key(key) then return record.write_store(text) end
        return M.link.write_file(progress_file(key),text)==true
    end,
    keep=function(key,text) return not online_key(key) and M.link.write_file(progress_file(key..'.old'),text)==true end,
    say=function() M.tell(function(w) return w.classes.day_full end) end, -- Its only notice: day.
    grades=function() return M.raid_grades end, -- The stub of an off world.raids has no points: refused.
    busy=function(id) -- A variant changes out of a fight, while its skill neither cools down nor runs.
        if fighting() then return 'fight' end
        local left,runs=(Nodes[id].passive and passives or use).left(id)
        if left>0 or runs>0 then return 'wait',math.ceil(math.max(left,runs)) end
    end,
})
local StepsPage=require('fight.classes.ui.steps_page')
local xp=require('fight.classes.progress.xp').new({store=store,tier=tier,fighting=fighting,clock=os.clock,log=log,
    class=function() return (M.classes.state()) end,
    ledger=function() if not M.online() then return M.sp_raid.keys('') end end, -- Online: the server's XP alone.
    done=function()
        if M.online() then return nil end
        local list=M.escalation.missions()
        if not list then return nil end
        local n=0
        for _,state in ipairs(list) do if state=='done' then n=n+1 end end
        return n
    end,
    say=function() M.tell(function(w) return w.classes.steps.enough end) end})
local Page=require('fight.classes.ui.page')
M.classes_page=Page.new({state=M.classes.state,online=M.online})
-- The class tree screen asked by the page: opened at the next classes tick, again until this clock while another
-- screen holds the input. screen_from: where the screen asked last was asked from, back_to: that of the open screen,
-- where its Back goes: {tab,page} of the SBO menu (the class tree page), 'choice' (the class screen), 'online' (the
-- Online page's Classes row), 'skills' (the hint on SB's Skills page) or nil (sbo class screen: Back only closes it).
-- going_back: the way back after a Back, {to=back_to, at=clock to start at, till=clock to give up at}; for the Online
-- page ask=true until the closet's pause_open_equip was asked.
local screen_until,screen_from,back_to,going_back=nil,nil,nil,nil
-- Opens Lieutenant Aria's class screen: true, or false and why in the player's language.
local function open_trainer()
    local ok,why=M.class_tree_screen.choice()
    if ok then back_to,going_back=nil,nil return true end
    return false,StepsPage.screen_why(M.words().classes,why)
end
local function ask_screen(from)
    if not M.kit or M.kit.off() then return false,'off' end
    if not M.classes.state() then return false,'class' end
    screen_until,screen_from=os.clock()+1,from
    return true
end
M.class_tree_page=StepsPage.new({state=M.classes.state,store=store,tier=tier,clock=os.clock,
    screen=function() return ask_screen({M.menu.tab(),M.class_tree_page}) end})
-- The Online page's Classes category: the class played as its value; its row opens the tree screen once SB closed the
-- pause menu. Nil where classes are off (not a coop save, Online).
function M.class_block(w)
    local id,why=M.classes.state()
    if not id and why then return nil end
    local t=w.classes
    return {id='classes',own=true,label=w.modules['fight.classes'],rows={{id='tree',text=t.screen.row,
        shown=id and t.names[id] or t.none,desc=t.screen.row_note,press=function()
            if not M.classes.state() then return false,StepsPage.screen_why(t,'class') end
            return true,nil,function()
                local ok,no=ask_screen('online')
                if not ok then M.tell(function(x) return StepsPage.screen_why(x.classes,no) end) end
            end
        end}}}
end
-- Back on the screen: the way back to where it was opened from. The SBO menu is opened again at each classes tick
-- for 1 s while the screen still holds the input (its late give-back); the pause menu is asked once the input is back
-- (Shell.BACK). The class screen comes back at once, under the tree's fade.
local function back()
    if not back_to then return end
    local now=os.clock()
    if back_to=='choice' then
        back_to=nil
        M.class_tree_screen.choice(true)
        return
    end
    if back_to=='online' or back_to=='skills' then
        local at=now+require('fight.classes.ui.shell').BACK
        going_back={to=back_to,at=at,till=at+2,ask=true}
    else
        going_back={to=back_to,at=now,till=now+1}
    end
    back_to=nil
end
-- The way back, at each classes tick once the screen is shut. The SBO menu: opened on the tab and page it was asked
-- from. The Online page: the closet's pause_open_equip asked once (its stub, closet off, answers nothing), then the
-- Online page entered on Classes once SB shows a tab. SB's Skills page: the native part's sbo_class_open_skills
-- asked once (SB opens its menu on that tab at its next UI tick). One line when it ends without it.
local open_skills=nil -- The native part's sbo_class_open_skills, loaded at its first use; false: none.
local function go_back()
    local g,now=going_back,os.clock()
    if now<g.at or M.class_tree_screen.is_open() then return end
    if g.to=='skills' then
        going_back=nil
        if open_skills==nil then -- As native() below does.
            open_skills=M.link and M.folder
                and package.loadlib(M.folder..'\\StellarBladeOnline.dll','sbo_class_open_skills') or false
        end
        -- Its answer is its result count of 4 arguments: 1 SB took the request, 2 the menu is open (now on Skills).
        local n=open_skills and select('#',open_skills(0,0,0,0))
        if n~=1 and n~=2 then log('class tree: no way back to the Skills page: '..tostring(n or 'no native part')) end
        return
    end
    if g.to~='online' then
        local ok,why=M.menu.open(g.to[1],g.to[2])
        if ok or now>=g.till then
            going_back=nil
            if not ok then log('class tree: the SBO menu did not open again: '..tostring(why)) end
        end
        return
    end
    if g.ask then
        g.ask=nil
        local word,why=M.pause_open_equip()
        if word~='opened' and word~='shown' then
            going_back=nil
            return log('class tree: no way back to the Online page: '..tostring(word or why or 'the closet is off'))
        end
    end
    if type(M.pause_page())=='number' and M.pause_tab.enter_online(now,'classes') then going_back=nil; return end
    if now>=g.till then
        going_back=nil
        log('class tree: the Online page did not show within 2 s')
    end
end
-- What the skills show, loaded off the frame: the first Mending field of a session gave a 280 ms frame (classes.lua).
if M.link then require('core.keep').want(Classes.SHOWS) end
-- SB's art of the class screen and the class tree.
local Art=require('fight.classes.ui.art')
if M.link then
    require('core.keep').want(Art.paths())
    require('core.keep').want({require('fight.classes.ui.skills_entry').KEY})
end
M.class_rows=M.link and require('fight.classes.rows.rows').new({log=log,
    status=function() return M.link.status() end,ask=function(line) return M.ask(line)() end}) or nil
local NEAR=30 -- Metres within which an enemy of world tiers sets the band.
local BODY=3  -- Metres added to a tool's range: SB measures to an enemy's side (TargetFilterRadius, 2.91 m at most).
-- The native status text. The tools read the link only past state(), which needs it.
-- Made once for each new text: the tools ask about 30 times a second.
local read,lines
local function status()
    local text=M.link.status() or ''
    if text~=read then read,lines=text,'\n'..text end
    return lines
end
-- Her life state on the engine line: 2 (Coma) to 5 (Destroy) is down, as gun mode reads it.
local function down(text) return text:match('\nengine=[^\r\n]* bike_life=[2-5]%f[%D]')~=nil end
-- Whether EVE cannot use a tool: she is down or in a cutscene (fight.classes' copy of main/ui.lua's cutscene read).
local function away(text)
    if down(text) then return true end
    local theater=text:match('theater=(%S+)') -- '-' plays too: its name was not read.
    if theater and theater~='none' and theater~='fault' then return true end
    local read,held=pcall(function() return Player.her():IsAttachedToLevelSequenceWithoutPlayable()==true end)
    return read and held
end
-- EVE's GUID and her controller, or nil while she cannot use a tool.
local function target()
    local text=status()
    if away(text) then return nil end
    return Effect.target(text)
end
local function linked() return M.link~=nil and M.link.others()>0 end
-- Whether the test words count for nothing: a friend is linked, or Online, where the SBO server decides.
local function no_tests() return linked() or M.online() end
-- The class tree screen: closed until the build step screens adds its groups (none without the kit).
local function noop() end
M.class_tree_screen={is_open=function() return false end,open=function() return false,'off' end,
    choice=function() return false,'off' end,page_open=function() return false end,close=noop,stop=noop,nav=noop,
    tick=noop,frame=noop}
local talk -- trainer/talk.lua's, made below beside Aria: the tree screen's tick comes later.
-- SBO's drawings of the mod folder (Scripts\fight\classes\<folder>\<name>.png, ui/art.lua's pictures()), drawn with
-- Gemini for SBO, white on alpha. Each is imported with the engine's ImportFileAsTexture2D as ui/kit/guide.lua imports
-- its art, once (again once the engine freed it: another object can then sit at its address, so the name is compared
-- too). nil without a controller yet, false when it did not load, which is logged once a picture; its place stays empty
-- then.
local pictures,picture_told={},{} -- pictures: {t= the texture, full= its full name} by key.
local function picture(folder,name)
    local key=folder..'\\'..name
    local had=pictures[key]
    local t=had and U.valid(had.t)
    if t and U.text(t:GetFullName())==had.full then return t end
    if picture_told[key] then return false end
    local ok,got=pcall(function()
        local pc=U.controller()
        if not (pc and M.folder) then return nil end
        return U.valid(U.find('/Script/Engine.Default__KismetRenderingLibrary'):ImportFileAsTexture2D(pc,
            M.folder..'\\Scripts\\fight\\classes\\'..key..'.png'))
    end)
    if ok and got then pictures[key]={t=got,full=U.text(got:GetFullName())}; return got end
    if ok and not got and not U.controller() then return nil end -- No controller yet: tried again on a later frame.
    picture_told[key]=true
    log('class tree: '..key..'.png did not load ('..tostring(ok and 'no texture' or got)..')')
    return false
end
local function skill_icon(id) return picture('icons',id) or nil end
local drawings=nil -- ui/pictures.lua's, made with the screens.
local game -- trainer/body.lua's loader, below beside Aria.
local entry=nil -- The hint on SB's Skills page (ui/skills_entry.lua), made with the screen.
-- C on the keyboard (main/keys.lua): true when it opened the screen from SB's Skills page.
function M.class_skills_key() return entry~=nil and entry.key() end
function screens()
    drawings=require('fight.classes.ui.pictures').new({kit=M.kit,list=Art.pictures(),import=picture})
    local function shared(o) -- What ui/shell.lua asks of both screens.
        o.kit,o.keep,o.pictures,o.words,o.log,o.now,o.say=M.kit,require('core.keep'),drawings,M.words,log,os.clock,M.tell
        o.load=function(path) return game().load({path=path,asset=true}) end
        o.fighting=fighting
        o.away=function() return away(status()) end
        o.busy=function()
            local s=M.open_screen()
            return s~=nil and s~=M.class_tree_screen
        end
        return o
    end
    local tree
    -- The class screen's group first: the tree is drawn over it.
    local choice=require('fight.classes.ui.choice.view').new(shared({state=M.classes.state,back=noop,
        model=require('fight.classes.ui.choice.model').new({words=M.words,state=M.classes.state,pick=M.classes.pick,
            store=store,tier=tier,online=M.online,points=function() return (M.sp_class.points()) end,
            price=function() return M.classes.respec_price() end,respec=function() return M.classes.respec() end,
            tree=function()
                local ok,why=tree.open()
                if ok then back_to,going_back='choice',nil end
                return ok,why
            end})}))
    tree=require('fight.classes.ui.tree.view').new(shared({back=back,
        model=require('fight.classes.ui.tree.model').new({state=M.classes.state,store=store,tier=tier,clock=os.clock})}))
    local box=require('fight.classes.ui.talk_box').new({kit=M.kit,talk=talk,words=M.words,log=log,now=os.clock,
        fighting=fighting,away=function() return away(status()) end})
    -- The class screen and Aria's talk box ride on the class tree screen's export (main/base.lua's open_screen and
    -- main/input.lua's nav know that one): open while any is, the input to the one open.
    local all={box,tree,choice}
    local function each(name) return function() for _,s in ipairs(all) do s[name]() end end end
    M.class_tree_screen={open=tree.open,choice=choice.open,
        is_open=function() return box.is_open() or tree.is_open() or choice.is_open() end,
        page_open=function() return tree.is_open() or choice.is_open() end,
        close=each('close'),stop=each('stop'),tick=each('tick'),frame=each('frame'),
        nav=function(w) for _,s in ipairs(all) do if s.is_open() then return s.nav(w) end end end}
    entry=require('fight.classes.ui.skills_entry').new({kit=M.kit,words=M.words,keep=require('core.keep'),log=log,
        page=function() return (M.pause_page()) end,bits=function() return M.pad_bits and M.pad_bits() end,
        pad=function() local d=M.link and M.link.uidev and M.link.uidev(); return d~=nil and d>=3 and d<=6 end,
        playing=function() return M.classes.state()~=nil end,
        open=function()
            M.pause_close() -- SB's own close, as its Back: the screen opens at the next classes tick.
            local ok,no=ask_screen('skills')
            if not ok then M.tell(function(x) return StepsPage.screen_why(x.classes,no) end) end
        end})
end
-- By skill: the steps sbo class try gave its nodes, {[node]=steps}, until the mod reloads. Never while a friend is
-- linked nor in Online.
local tried_steps={}
-- The steps of a skill as it works now, nil while it is closed.
local function bought(id)
    local own,tried=store.bought(id),not no_tests() and tried_steps[id]
    if not tried then return own end
    local out={variant=own and own.variant}
    for i in ipairs(Nodes[id].nodes) do out[i]=tried[i] or own and own[i] or 0 end
    return out
end
local button
-- sbo class rifle off: the skills are off while SBO's rifle is out, as before 15 December. Until sbo class rifle on or
-- the mod reloads.
local rifle_bar=false
-- sbo class drone off: Long Shot hits with nothing seen, as before 15 December, in place of the drone's missile. Until
-- sbo class drone on or the mod reloads.
local drone_off=false
local cooldown=require('fight.classes.tools.cooldown').new({clock=os.clock,paused=M.logic_paused})
-- The looks of the skills. class_rows as it is now: once this module is off the export answers nothing.
local rows=M.class_rows
local lights=require('fight.classes.looks.lights').new({get=require('core.keep').get,log=log,clock=os.clock,
    paused=M.logic_paused,eve=function() return Player.her() end,
    off=function() return M.off or M.off_modules['fight.classes']~=nil or away(status()) end})
local shows,guarded,tachyon=nil,false,nil
-- From the first change to a row of the game on: a kit step that raises turns this module off after its load
-- (main/loader.lua). None of its ticks run then.
local function guard()
    if guarded then return end
    guarded=true
    LoopInGameThreadWithDelay(1000,function()
        if not M.off_modules['fight.classes'] then return end
        lights.stop()
        shows.stop()
        tachyon.stop()
    end)
end
shows=require('fight.classes.looks.shows').new({get=require('core.keep').get,log=log,
    ready=function() return rows~=nil and rows.ready()==true end,written=guard})
-- A skill started. The blow of Vital Strike comes after this, so its shield row gets the number of this strike.
local function started(id)
    lights.start(id)
    if id~='vital_strike' then return end
    local ok,why=pcall(function()
        require('fight.classes.rows.live').value(9101202,require('fight.classes.tools.over').percent(
            require('fight.classes.progress.steps').values(id,bought(id)),passives.stronger(),passives.vitals()))
    end)
    if not ok then log('vital_strike: its shield is not written: '..tostring(why)) end
end
use=require('fight.classes.tools.use').new({state=M.classes.state,cooldown=cooldown,log=log,
    bought=bought,
    rows=function() return M.class_rows.ready()==true end,
    barred=function()
        local match=M.link.match() -- Score attack, the Doro races and the PvP modes: one match lobby each.
        if match and match.state~='searching' or M.race.armed()==true or M.sbo.in_lobby()==true
            or status():find('\nfight=%a+ mode=pvp ') then return 'mode' end
        if rifle_bar and M.gun.out()==true then return 'rifle' end
        if M.riding()==true then return 'bike' end
    end,
    target=target,
    enemy=function(metres) return Player.enemy(Player.her(),(metres+BODY)*100) end,
    locked=function(metres) return button.locked(metres) end, -- From side to side already: no BODY.
    tier=function()
        local tier=math.max(M.tiers.near(NEAR) or 0,M.raid.tier() or 0)
        if M.sp_party.in_run()==true then tier=math.max(tier,M.sp_party.tier() or 6) end -- Unread: the shortest.
        return tier
    end,
    linked=no_tests,
    drone=function() return not drone_off end,soon=function(id) return passives.soon(id) end,
    apply=Effect.apply,started=started,back=function(n) passives.burst(n) end,
    harms=function() return passives.harms() end,
    gauge=function() return tonumber(status():match('\nburst=(%d+)/')) or 0 end})
-- Why no tool may be used where EVE is, or nil and the class.
local function off()
    local why,id=use.off()
    if why then return why end
    if away(status()) then return 'eve' end
    -- Off until the mod reloads: the kit's UI, or a wheel that did not build (main/ui.lua's stub answers nothing).
    if M.kit.off() or M.wheel.is_open()==nil then return 'wheel' end
    return nil,id
end
-- A grenade's name in the player's language, from the game's item names. Looked up once a language: names[words].
local names={}
local function named(alias)
    local words=M.words()
    local of=names[words] or {}
    names[words]=of
    if of[alias]==nil then
        of[alias]=U.game_text('Item_'..alias..'_Name','/Game/Local/Localize/ItemStringTable.ItemStringTable') or false
    end
    return of[alias] or nil
end
local function native(name)
    if not (M.link and M.folder) then return nil,'no native part' end
    return package.loadlib(M.folder..'\\StellarBladeOnline.dll',name)
end
button=require('fight.classes.wheel.button').new({native=native,
    ask=function(line) return M.ask(line)() end,status=function() return M.link and status() or '' end,off=off,
    page=function() return (M.pause_page()) end,open=function(device,held) return M.classes.open(device,held) end,
    named=named,clock=os.clock,log=log})
local wheel=require('fight.classes.ui.wheel').new({wheel=function() return M.wheel end,words=M.words,left=use.left,
    log=log,off=off,use=function(i) return M.classes.use(i) end,grenades=button.grenades,grenade=button.grenade,
    hint=button.hint})
-- The Burst buttons.
local Skills=require('fight.classes.burst.skills')
local slots=require('fight.classes.burst.slots').new({button=use.button,clock=os.clock,log=log})
local watch=require('fight.classes.burst.watch').new({native=native,status=status,id=slots.id,
    start=function(id,i)
        local ok,why=use.burst(id,slots.free(i))
        if ok then xp.used() end
        return ok,why
    end,
    event=function(name) passives.event(name) end,reading=function() return passives.reading() end,
    eve=target,apply=Effect.apply,clock=os.clock,log=log})
-- By button: the skill sbo class burst put there, for one class of one save.
local tried,tried_of={},nil
local function chosen()
    local id,why,key=M.classes.state()
    local of=key and key..' '..tostring(id)
    if of and of~=tried_of then tried,tried_of={},of end
    return id,why
end
-- The skill of each button: none where no tool may be used or no start would be seen. A closed one leaves its button to
-- EVE.
local function wanted()
    chosen()
    local off,id=use.off()
    if off or not watch.ready() then return {} end
    local own,list=no_tests() and {} or tried,{}
    for i in ipairs(Skills.BUTTONS) do
        local skill=Skills.OF[id][i]
        list[i]=own[i] or skill and bought(skill) and skill
    end
    return list
end
-- The numbers of the steps in our rows: every skill of the class, then those sbo class burst put on a button.
local live=require('fight.classes.rows.live').new({clock=os.clock,log=log,
    ready=function() return M.class_rows~=nil and M.class_rows.ready()==true end})
local function write_steps()
    local id=chosen()
    if not id then return end
    local list={}
    for _,skill in ipairs(Skills.list(id)) do list[#list+1]={skill,bought(skill) or {}} end
    if not no_tests() then
        for i in ipairs(Skills.BUTTONS) do
            if tried[i] then list[#list+1]={tried[i],bought(tried[i]) or {}} end
        end
    end
    live.tick(list)
end
-- No button can be ours before our rows are in the tables, by this Lua load or an earlier one. Nothing is looked up
-- until then: a table that is not in memory costs 25 to 35 ms a look (core/unreal.lua).
local rows_in=false
local function point(want)
    rows_in=rows_in or status():find('\nclasses=rows ',1,true)~=nil
    if rows_in then slots.tick(want) end
end
-- The flags by which Purge finds what it ends stand in SB's rows while she can press it or while a potion of hers ends
-- the same (Field medic). ended: after sbo off.
local harm=require('fight.classes.tools.harm').new({clock=os.clock,log=log})
local function mark(ended)
    if not rows_in then return end
    local _,id=use.off() -- No id while the tools are off.
    local medic=bought('field_medic')
    harm.tick(not ended and id=='vitalist' and (bought('purge')~=nil
        or medic~=nil and require('fight.classes.progress.steps').values('field_medic',medic).clear==true))
end
-- The passives and Field dressing run where a tool may be used. Their clocks outlive a change of the class or the save.
local rests=require('fight.classes.tools.cooldown').new({clock=os.clock,paused=M.logic_paused})
passives=require('fight.classes.passives.engine').new({off=use.off,bought=bought,paused=M.logic_paused,status=status,
    target=target,controller=Player.controller,apply=Effect.apply,cooldown=rests,clock=os.clock,linked=no_tests,log=log,
    sooner=function(ids,seconds)
        for _,id in ipairs(ids) do cooldown.sooner(id,seconds) end
        point(wanted()) -- A button that is ready again opens now, not with the next pass.
    end,
    ago=cooldown.ago,longer=cooldown.longer,
    say=function(word,...)
        local numbers={...}
        M.tell(function(w) return w.classes[word]:format(table.unpack(numbers)) end)
    end})
passives.power('look',lights.start)
-- What the Tachyon's Counter Window and Surge do at a perfect parry, a perfect dodge or a kill.
tachyon=require('fight.classes.tools.tachyon').new({
    ready=function() return rows~=nil and rows.ready()==true end,
    values=function(id)
        local why,class=use.off()
        local own=not why and class=='tachyon' and bought(id)
        return own and require('fight.classes.progress.steps').values(id,own) or nil
    end,
    runs=function(id) return select(2,cooldown.left(id)) end,longer=cooldown.longer,shown=passives.shown,
    ask=function(row)
        local guid,pc=target()
        if guid then Effect.apply(pc,guid,row) end
    end,
    clock=os.clock,log=log,pointing=guard})
passives.power('tachyon',tachyon.event)
-- SBO's drawn icons on SB's Burst slots of the HUD (burst/hud_icons.lua), for the class skills on the buttons.
local hud_icons=require('fight.classes.burst.hud_icons').new({id=slots.id,picture=skill_icon,keep=require('core.keep'),
    hook=function(path,cb)
        RegisterHook(path..':Construct',function(ctx)
            if M.off_modules['fight.classes'] then return end
            if M.off then return end
            cb(ctx)
        end)
    end,
    find=function(class) return FindAllOf and FindAllOf(class) or {} end,valid=U.valid,now=os.clock,log=log})
-- Lieutenant Aria's gestures while she speaks (trainer/gestures.lua), on her body (aria, made below).
local aria
local Gestures=require('fight.classes.trainer.gestures')
local Keep=require('core.keep')
Keep.want(Gestures.paths())
local slot -- The engine's name of the gestures' slot, made once.
local gestures=Gestures.new({clip=Keep.get,anim=function() return U.valid(aria.anim()) end,
    fname=function(s) slot=slot or FName(s) return slot end})
M.classes.greet=function() return gestures.show('arms') end -- For the camera of Lily's intro (online.tour).
-- Lieutenant Aria's talk (trainer/talk.lua): her press starts it; Change class opens the class screen, Class tree the
-- class tree screen (Back only closes it); once they closed, classes.tick calls back() for the closing talk.
talk=require('fight.classes.trainer.talk').new({words=M.words,state=M.classes.state,
    price=function() return M.classes.respec_price() end,
    respec=function()
        local ok,why,n=M.classes.respec()
        -- asked: online/record.lua says it as a notice, then the answer.
        if not ok then return false,why~='asked' and Page.why(M.words().classes,why,n) or nil end
        return true
    end,
    page=open_trainer,tree=function() return ask_screen(nil) end,
    store=(function()
        local kept=M.link and M.link.store('sbo-class-trainer-talk.txt') or {load=function() return 'none' end,
            save=function() end}
        -- Online: her first talk heard is the record's (met); the class of the last talk stays in the file.
        return {load=function()
                local met=M.online() and record.met()
                if met==false then return nil end
                local text=kept.load()
                if met and (text==nil or text=='') then return 'none' end -- Met on another PC.
                return text
            end,
            save=function(text)
                if M.online() then record.meet() end
                kept.save(text)
            end}
    end)(),
    say=M.tell,now=os.clock,voice=require('fight.classes.trainer.voice').new({log=log}),
    gesture=function(wave,secs) -- A call of the engine that raises is only logged: it never holds her talk open.
        local ok,why=pcall(gestures.line,wave,secs)
        if not ok then log('gesture: '..tostring(why)) end
    end,
    -- The player of the Online save is a new squad member, whatever the look: EVE's lines are for a coop save.
    -- An off characters module: EVE.
    online=M.online,eve=function() return not M.online() and (M.character_look() or 0)==0 end})
-- Lieutenant Aria's body and spot.
local Aria=require('fight.classes.trainer.aria')
local me=require('core.where').me
local body=nil -- trainer/body.lua, loaded at her first build: it reads the engine (UEHelpers).
function game() body=body or require('fight.classes.trainer.body') return body end
local paint=require('fight.classes.trainer.paint').new({U=U,log=log})
aria=Aria.new({me=me,skel=require('core.skeleton_size'),
    game={load=function(p) return game().load(p) end,spawn=function(...) return game().spawn(...) end,
        same=function(d) return game().same(d) end,remove=function(d) return game().remove(d) end,
        sweep=function(...) return game().sweep(...) end},
    shown=function() return (save())~=nil end, -- A coop save or Online's record: never the player's own saves.
    open=function() talk.start() end,
    store=M.link and M.link.store('sbo-class-trainer-body.txt') or {load=function() end,save=function() end},
    log=log,off=function() return M.off end,
    paint=function(d) return paint.apply(d.mesh) end})
-- Her training ground (trainer/ground/ground.lua).
local yard=nil -- trainer/ground/game.lua, loaded at its first prop: it reads the engine (UEHelpers).
local function ground_game() yard=yard or require('fight.classes.trainer.ground.game') return yard end
local ground=require('fight.classes.trainer.ground.ground').new({at=function() return aria.place() end,
    talking=function() return talk.is_open() or talk.waiting()~=nil end,
    game={load=function(p) return ground_game().load(p) end,start=function(...) return ground_game().start(...) end,
        add=function(...) return ground_game().add(...) end,same=function(d) return ground_game().same(d) end,
        show=function(...) return ground_game().show(...) end,
        remove=function(d) return ground_game().remove(d) end,sweep=function(...) return ground_game().sweep(...) end},
    store=M.link and M.link.store('sbo-class-trainer-ground.txt') or {load=function() end,save=function() end},
    log=log})
M.class_spot={hint=aria.hint,press=aria.press}
M.classes.at=aria.at -- Her place, for online.tour's marker and its intro's camera.
if M.class_rows then
    local tick=M.class_rows.tick
    function M.class_rows.tick(off)
        if off then
            M.class_tree_screen.stop()
            if entry then entry.stop() end
            hud_icons.stop()
            back_to,going_back=nil,nil -- No menu asked after a later sbo on.
            point({})
            mark(true)
            passives.stop()
            lights.stop()
            shows.stop()
            tachyon.stop()
            aria.tick() -- After sbo off main/pass.lua runs no classes.tick: her body goes here.
            ground.tick()
        end
        tick(off)
    end
end
function M.classes.tick()
    if M.online() then record.tick() end
    if talk.waiting() and not screen_until and not M.class_tree_screen.page_open() then talk.back() end
    if drawings and not M.kit.off() and save() then drawings.step() end -- No class on this save: no drawing read.
    if screen_until then
        if M.menu.is_open() then M.menu.close() end
        local ok,why=M.class_tree_screen.open()
        if ok then back_to,going_back=screen_from,nil end
        if ok or why~='busy' or os.clock()>=screen_until then
            screen_until=nil
            if not ok then
                M.tell(function(w) return StepsPage.screen_why(w.classes,why) end)
            end
        end
    end
    M.class_tree_screen.tick()
    if going_back then go_back() end
    aria.tick()
    ground.tick()
    use.tick()
    if M.link then passives.tick() end
    write_steps()
    shows.tick((chosen()))
    point(wanted())
    mark()
    if rows_in then tachyon.tick() end -- After write_steps: its mastery writes a LifeTime of the steps.
    hud_icons.tick()
    watch.tick()
    wheel.tick()
    button.tick()
    xp.tick()
end
-- The respec of the class being played: true, the price and the XP back, or false, why and its number: the state's
-- why or none, cooling and the seconds, fight, seeds and the count missing, seeds_off (SP off or its wallet unread),
-- seeds_busy (SP refused with seeds enough, its reason in the log), or store.respec's.
function M.classes.respec()
    local id,why=M.classes.state()
    if not id then return false,why or 'none' end
    local left=cooling()
    if left then return false,'cooling',math.ceil(left) end
    if fighting() then return false,'fight' end
    local ok,no,n=store.respec(id,function(key,price)
        if online_key(select(3,M.classes.state()) or '') then return true end -- The SBO server takes the seeds.
        local sp=M.sp_class -- Read now: the stub of an off online.modes.sp answers nothing.
        local total,said=sp.spend(key,price) -- A key already spent answers the total: paid.
        if total then return true end
        local have=sp.points()
        if not have then return false,'seeds_off' end
        if have<price then return false,'seeds',price-have end
        if not said then return false,'seeds_off' end
        log('respec not paid: '..tostring(said)) -- SP's own words, English: the player sees seeds_busy.
        return false,'seeds_busy'
    end)
    if ok then tried_steps,tried={},{} end -- Steps tried or put on a button over the old tree go.
    return ok,no,n
end
-- The XP spent in the tree of the class played on the Online save (the recommended level, Q114), nil without one.
-- Aria's first talk heard: the Online class record's met, nil while unread and off the Online save.
function M.classes.met() if M.online() then return record.met() end end
function M.classes.spent()
    if M.online() then return record.spent() end
end
-- The Beta Seeds a respec of the class being played costs and the XP it gives back, or nil.
function M.classes.respec_price()
    local id=M.classes.state()
    if not id then return nil end
    return store.respec_price(id)
end
function M.classes.frame()
    M.class_tree_screen.frame()
    if entry then entry.frame() end
    button.frame()
    watch.frame()
    lights.frame()
end
function M.classes.open(device,held)
    local ok,why=wheel.open(device,held)
    if not ok then M.tell(function(w) return Page.why(w.classes,why) end) end
    return ok,why
end
function M.classes.use(i)
    local ok,why,n=use.use(i)
    if ok then
        xp.used()
        point(wanted()) -- Its Burst button refuses from now on, not from the next pass.
    else M.tell(function(w) return StepsPage.why(w.classes,why,n) end) end
    return ok,why,n
end
return require('fight.classes.commands').new({state=M.classes.state,pick=M.classes.pick,use=M.classes.use,
    open=function() return M.classes.open('key') end,left=use.left,store=store,bought=bought,
    try=function(id,node,steps)
        if linked() then return false end
        if not id then tried_steps={} return true end
        tried_steps[id]=tried_steps[id] or {}
        tried_steps[id][node]=steps
        return true
    end,
    band=use.band,fix=use.fix,button=button.line,rest=passives.left,
    passives=function()
        return passives.line()..(M.classes.state()=='tachyon' and ', '..tachyon.line() or '')
    end,
    events=function(on)
        if linked() then return false end
        passives.events(on)
        return true
    end,
    rifle=function(on) rifle_bar=not on end,
    drone=function(on) drone_off=not on end,
    variant=function(id,want)
        if linked() then return false end
        local class,why=M.classes.state()
        if not class then return false,why or 'class' end
        return store.variant(class,id,want)
    end,
    ready=function()
        if not use.ready() then return false end
        rests.reset()
        return true
    end,
    burst={line=function() return slots.line()..' ('..watch.line()..')' end,
        put=function(i,id)
            if linked() then return false end
            local now,why=chosen()
            if not now then return false,why or 'class' end
            tried[i]=id
            return true
        end,
        fill=function()
            if linked() then return false end
            local why=use.off()
            if why then return false,why end
            return watch.fill()
        end},
    rows=function() return M.class_rows~=nil and M.class_rows.ready()==true end,
    respec=M.classes.respec,respec_price=M.classes.respec_price,trainer=open_trainer,gesture=gestures.show,
    screen=function()
        local ok,why=M.class_tree_screen.open()
        if ok then back_to,going_back=nil,nil end -- No menu to go back to, nor a go-back left from a Back before.
        return ok,why
    end,
    look={cape=paint.cape,grey=paint.grey,skin=paint.skin},
    here=function()
        local m=me()
        if not (m and m.map==Aria.MAP) then return nil,'stand in SBO Xion first' end
        local place=game().here()
        if not place then return nil,'EVE cannot be read now' end
        return aria.here(place)
    end})
end,
build={
screens=function(M,Ui) screens() end,
},
}
