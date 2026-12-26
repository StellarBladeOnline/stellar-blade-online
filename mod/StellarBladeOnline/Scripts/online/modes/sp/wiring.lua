-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Survival Protocol (online/modes/sp/): the relay (coop.lua) of SP's lines on mode line word sp and of
-- SBO's offer of the host's run (words spoffer and spstate). SP is a mode played inside SBO's one Coop session: it
-- hosts, joins, invites and leaves nothing of its own (sbo host, join, invite and leave do).
-- Ghosts, revive and shared enemies stay in online.partner, online.group and fight.enemies.
-- main/pass.lua ticks M.sp every 250 ms, also after sbo off (the relay then writes link=down once).
-- The economy (economy/economy.lua) pays SP's runs in Beta Seeds and sells SP's rewards. The run (run/run.lua) ticks
-- after the bridge and runs the economy's payout while no trip is on.
-- The page (ui/page.lua, export sp_page) is a page on the SBO menu's Modes tab (main/ui.lua hands it over). Its first
-- row closes the SBO menu and opens SP's own menu.
-- SP's own menu (ui/menu.lua drawn by ui/menu_view.lua, export sp_menu): main/base.lua's open_screen hands it the keys
-- and pad words while it is open. The spots, the clerk, the page's first row and sbo sp menu open it.
-- After a won run it opens itself as the win screen (run.state().won) until a confirm (run.confirm) or 30 s.
-- The function wheel's slot 6 (export sp_wheel, main/functions.lua): Survival Protocol opens SP's menu on PROTOCOL.
-- The spots (xion/spots.lua, export sp_spots): the cabinet and vending kiosk in SBO Xion open SP's menu on its
-- PROTOCOL or REWARDS tab (main/pass.lua shows their hint, main/keys.lua and main/input.lua take the press).
-- The world export (sp_world): SP's world tier lines and their pay through this save's ledger, for fight.tiers.
-- The raid export (sp_raid): SP's raid lines, the one ledger, the way out of SBO Xion and the arena trip, for
-- world.raids.
-- The class export (sp_class): the wallet and the spend of a class respec through the one ledger, for fight.classes.
-- The waiting notice (ui/notice.lua) is a line on the screen's right edge in a solo run while we host with no one linked.
-- The upgrade cards (cards/cards.lua, ui/cards.lua) after waves 4, 10 and 14: legacy/main.lua says where the run is and
-- puts a card on, the relay carries the team vote. Their row is ticked with the relay and reads its keys in sp_frame.
-- The party export (sp_party): the player count (a fake one from sbo sp players), the run's phase and SP's wave file.
-- The SP clerk (xion/clerk.lua): a Xion guard at SBO Xion's vending kiosk whose choices open SP's menu on its
-- PROTOCOL or REWARDS tab or world.raids' page (its raid_page export) on its raid rows. Ticked after SP's relay, after
-- sbo off too.
-- SP's rows (rows/rows.lua): the native part's batches sp1 to sp7, then spaggro and strains, asked at the title on the coop save files while SP is
-- installed, from the relay's tick below (also before any save loads), never after sbo off.
-- Online (DESIGN 2026-12-08; M.online()): the economy calls go to economy/online.lua (the SBO server keeps the Beta
-- Seeds, the unlocks and the owned rewards, through online.entry's entry_api), the start waits for the server's run id
-- and the way back ends with world.maps.sboxion's warp (its sboxion export). Solo and Coop keep the local economy.
-- SP's own scripts (legacy/, loaded by legacy/host.lua in an env of their own) with SP's state and media in
-- Mods\StellarBladeOnline\SurvivalProtocol (the player's files of an old Mods\RoguelikeMode copied in once): the frame
-- export (sp_frame) runs their timer queue from main/frame.lua, then SP's menu's tick.
-- Their hooks, keys and timers pause at sbo off and while this module is off. Nothing loads while UE4SS also runs the
-- installed SP.
return {
uses={'online.entry','online.modes.nightop','online.lobby','online.session','world.maps.sboxion','world.raids'},
exports={'sp','sp_page','sp_spots','sp_world','sp_raid','sp_class','sp_tour','sp_party','sp_frame','sp_menu',
    'sp_wheel'},
new=function(M)
local print=M.print
local log=function(m) print('[SBO][SP] '..tostring(m)..'\n') end
-- The SBO lobby (online.lobby's sbo export): its active() is true while the session record is not closed. nil while
-- that module is off or has no Steam link: no record then.
local lobby=require('main.loader').get(M,'online.lobby','sbo')
local sboxion=require('main.loader').get(M,'world.maps.sboxion','sboxion') -- nil while that module is off.
local sp_folder=M.folder and M.folder..'\\SurvivalProtocol'
-- SB\Content\Paks\~mods, five folders up from SBO's. SP's condition pak (its 39 condition assets) is
-- SurvivalProtocolConditions\zSBO_SPConditions_P there: the run's tables().
local mods_at=M.folder and M.folder..'\\..\\..\\..\\..\\..\\Content\\Paks\\~mods\\'
local pak_at=mods_at and mods_at..'SurvivalProtocolConditions\\zSBO_SPConditions_P.'
-- SP's own RoguelikeMode_P with its 14 full tables: its ucas is several MB. Its rows would be refused as duplicates of
-- SBO's. The condition-only one SBO once installed under that name is 253514 bytes and harmless.
local OLD_PAK_BYTES=1024*1024
local OLD_PAK="SP's old tables pak RoguelikeMode_P is in ~mods: set it aside (SBO adds SP's rows itself)"
local run -- Made after the economy, which asks it whether a trip is on.
local local_economy=require('online.modes.sp.economy.economy').new({
    status=function() return M.link and M.link.status() end,
    -- Night Operation's wallet; nil while that module is off: no Beta Seeds are paid or spent.
    seeds=require('main.loader').get(M,'online.modes.nightop','seeds'),
    files=require('core.link').files,
    folder=M.folder,
    sp_folder=sp_folder,
    lobby=function()
        local s=lobby()
        return s~=nil and s.active()
    end,
    trip=function() return run~=nil and run.state().phase~='idle' end,
    tell=M.tell,
    log=log,
    clock=os.clock,
})
-- Online's economy: the SBO server's, through online.entry's API client (nil while that module is off).
local entry_api=require('main.loader').get(M,'online.entry','entry_api')
local Online=require('online.modes.sp.economy.online')
local online_economy=Online.new({
    api=entry_api,
    local_=local_economy,
    files=require('core.link').files,
    folder=M.folder,
    sp_folder=sp_folder,
    status=function() return M.link and M.link.status() end,
    trip=function() return run~=nil and run.state().phase~='idle' end,
    tell=M.tell,
    log=log,
    clock=os.clock,
})
-- Every reader of the economy goes through this: Online's in Online, the local one otherwise. A call Online has no
-- answer for (the raids, the world tiers, the local wallet: DESIGN 5.10) answers nil and why.
local economy={}
for _,k in ipairs({'ids','tick','pay','busy','world_pay','points','raid_pay','raid_spend','ledger_keys','raid_result',
    'seeds','catalogue','tiers','world','raids','installed','list','shelf','won','shop','buy','check','run_id','request',
    'requested','ended','unrequest','ask','abandon','opened','class_spend','tour_pay'}) do
    economy[k]=function(...)
        local e=M.online() and online_economy or local_economy
        if not e[k] then return nil,Online.NOT_HERE end
        return e[k](...)
    end
end
-- SP's rows: each batch added by the native part at the title, one after the other.
local rows=require('online.modes.sp.rows.rows').new({
    log=log,
    status=function() return M.link and M.link.status() end,
    ask=function(line) return M.ask(line)() end,
    installed=economy.installed,
})
-- sbo sp start <tier> and sbo sp back: SP's run from the coop save through the native part's sprun words. Its tick
-- runs the economy's payout only while no trip is on.
local party -- ui/party.lua, made below.
run=require('online.modes.sp.run.run').new({
    members=function() return party.members() end, -- The end page's other players.
    host_left=function() return M.sp.host_left() end,
    status=function() return M.link and M.link.status() end,
    ask=function(line) return M.ask(line)() end,
    slot=function(what) return M.sbo_slot(what,M.online()) end, -- slot=online passes in Online only.
    mode=function() return M.link and M.link.mode() end,
    off=function() return M.off end,
    -- What SP's data lacks: its rows batches not all in (the first line that is not), the condition pak's files. Also
    -- SP's old full tables pak in ~mods, which the player must set aside.
    tables=function()
        local gone={}
        local fine,why=rows.ready()
        if not fine then gone[#gone+1]='the rows ('..why..') missing' end
        for _,ext in ipairs({'pak','ucas','utoc'}) do
            local f=pak_at and io.open(pak_at..ext,'rb')
            if f then f:close() else gone[#gone+1]='zSBO_SPConditions_P.'..ext..' missing' end
        end
        local old=mods_at and io.open(mods_at..'RoguelikeMode_P.ucas','rb')
        if old then
            local size=old:seek('end')
            old:close()
            if size and size>OLD_PAK_BYTES then gone[#gone+1]=OLD_PAK end
        end
        if #gone>0 then return gone end
    end,
    me=require('core.where').me,
    economy=economy,
    tell=M.tell, -- The tiers a won run opened when no win screen showed.
    log=log,
    clock=os.clock,
    online=function() return M.online() end,
    -- The way back in Online: SBO Xion's warp to its city point, as the Online flow's after its load.
    home=function()
        local x=sboxion()
        if not x then return false,'SBO Xion is off until the mod reloads' end
        local ok,why=x.enter('city')
        if ok==nil and why==nil then return false,'SBO Xion is off' end
        return ok==true,why
    end,
})
-- The group of the run, for the lines on screen and the end page. Ticked with the relay below.
party=require('online.modes.sp.ui.party').new({
    clock=os.clock,
    run=function()
        local st=run.state()
        if st.phase=='run' then return st.party end
    end,
    party=function() return run.party() end,
    members=function() return M.link.members() end,
    vitals=function(m) return M.sp.vitals(m) end,
    word=function(id,shared) return M.sp.word(id,shared) end,
})
-- The waiting notice and the group's lines on the screen's right edge (ui/notice.lua): ticked with the relay below; its group joins the kit at
-- the first tick (M.kit exists once main/ui.lua has run).
local notice=require('online.modes.sp.ui.notice').new({
    kit=function() return M.kit end,
    theme=require('ui.kit.kit').THEME,
    settings=M.settings or {},
    cap=require('online.modes.sp.coop').CAP,
    status=function() return M.sp.status end,
    installed=economy.installed,
    off=function() return M.off==true end,
    door=function() return M.sp.open() end,
    party=party.lines,
    world=function() return M.hud_shown==true end,
    log=log,
})
local cards,card_row -- The upgrade cards and their row, made after SP's own scripts, which they read.
local card_error -- The cards' last error, logged once until another one: it never stops the relay's pass.
local function card_pass(pass,...)
    local ok,e=pcall(pass,...)
    if not ok and e~=card_error then card_error=e; log('cards: '..tostring(e)) end
end
local find -- Quick join, made after the relay, which ticks it.
-- The relay: SP's lines through SP's sbo-link-out.txt and our sbo-sp-link-in.txt; sbo sp start's role (solo or
-- host) and the host's offer of his run to the linked guests.
M.sp=require('online.modes.sp.coop').new({
    link=M.link,
    files=require('core.link').files,
    folder=M.folder,
    sp_folder=sp_folder,
    run=run,
    off=function() return M.off end,
    log=log,
    tell=M.tell, -- Why a guest waits, or is out of the run.
    me=online_economy.ids, -- Our SteamID, in Coop too.
    done=function(run) return M.online() and online_economy.done(run) end,
    invites=function() return M.online() and online_economy.invites() end,
    invite=online_economy.invite,
    online=function() return M.online() end,
    card_line=function(word,from,text) card_pass(cards.line,word,from,text) end,
    after=function() party.tick(); run.tick(); find.tick(); notice.tick(); card_pass(cards.tick); card_row.tick() end,
    after_off=function() notice.tick(); card_row.tick() end, -- The pass after sbo off skips after(): the lines must still go.
    installed=economy.installed, -- Without SP its two files are neither read nor written.
})
-- The SBO lobby's B screen shows its Survival Protocol row only while this is true (online/lobby/wiring.lua).
M.sp.installed=economy.installed
-- Quick join (run/find.lua) and the list of the public runs: Online only, while public runs are open (coop.lua's C.PUBLIC).
local menu
local Coop=require('online.modes.sp.coop')
find=require('online.modes.sp.run.find').new({
    link=M.link,
    last=Coop.LAST_JOIN,
    on=function() return Coop.PUBLIC and M.off~=true and M.online()==true and economy.installed()==true end,
    ready=run.ready,
    host=function(tier) return M.sp.start(tier,'public') end,
    hosting=M.sp.opening,
    unhost=M.sp.close_opening,
    tell=function(build) -- EVE travels next: SP's menu closes.
        if menu.is_open() then menu.close('quick join') end
        M.tell(build)
    end,
    log=log,
})
-- The Sessions screen of online.session (nil while that module is off).
local sessions=require('main.loader').get(M,'online.session','sessions')
local list_due -- Find a run: the screen opens once SP's menu gave the input back, within 1 s.
local function list_runs()
    if not sessions() then return false,'sbo sp find: the Coop sessions are off until the mod reloads' end
    if M.link.mode()~='none' then return false,'sbo sp find: leave the session first (sbo leave)' end
    list_due=os.clock()+1
    return true,'Survival Protocol: the list of the open runs'
end
-- SP's own scripts (legacy/host.lua's result, started below): the menu reads their env (nil while they are not loaded).
local legacy
-- online.modes.sp's copy of main/ui.lua's cutscene() for the SBO menu.
-- A cutscene: the native part's theater state, or EVE held by a level sequence; read in pcall.
local U,UE=require('core.unreal'),require('UEHelpers')
local function cutscene()
    local ok,yes=pcall(function()
        local theater=(M.link.status() or ''):match('theater=(%S+)')
        if theater and theater~='none' and theater~='fault' then return true end
        local eve=U.her(UE.GetPlayer())
        return eve~=nil and eve:IsAttachedToLevelSequenceWithoutPlayable()==true
    end)
    return ok and yes==true
end
-- SP's own menu: its view and kit group are made at its first tick once M.kit exists (main/ui.lua has run), never at an
-- open. Its rows run the sbo sp words through M.run.
menu=require('online.modes.sp.ui.menu').new({
    kit=function() return M.kit end,
    view=function(kit) return require('online.modes.sp.ui.menu_view').new({kit=kit,log=log,sp_folder=sp_folder}) end,
    words=M.words,
    list=economy.list,
    state=run.state,
    who=function() return M.sp.who() end, -- The row Who can join and its left and right.
    step_who=function(dir) return M.sp.step_who(dir) end,
    -- Quick join and Find a run: not in a session, a list is refused there. A search under way can be ended.
    find=function()
        local step=find.step()
        if find.on() and (step or M.link.mode()=='none') then return {step=step} end
    end,
    confirm=run.confirm, -- The win screen's confirm: the way back after a won run.
    shown=function() -- The end page came on screen: SP's fail screen goes. The way back adds no notice of the opened tiers.
        local clear=legacy and legacy.env and rawget(legacy.env,'rlEndPageShown')
        if clear then pcall(clear) end
        run.shown()
    end,
    run=function(...) return M.run(...) end,
    legacy=function() return legacy and legacy.env end,
    world=function() return M.hud_shown==true end,
    photo=function() return M.photo_state()~='0' end,
    cutscene=cutscene,
    clock=os.clock,
    log=log,
})
M.sp_menu=menu
-- An open of SP's menu on tab ('protocol', 'rewards'...); a refusal logged and said as F5's.
local function open_menu(tab)
    local ok,why,shown=menu.open(tab)
    if why then M.report(ok,why); M.say(shown or why,why) end
    return ok,why
end
-- The page's open: SP's menu opens once the SBO menu has closed and given the input back (its give-back comes 0.15 s
-- after its close), within 1 s; after that it opens or says why.
local due
-- SP's page: its rows run the sbo sp words through M.run (the console's checks and log line). Its first row closes the
-- SBO menu and opens SP's menu on PROTOCOL.
M.sp_page=require('online.modes.sp.ui.page').new({
    close=function() M.menu.close() end,
    open=function() due=os.clock()+1; return true end,
    installed=economy.installed,
    list=economy.list,
    state=run.state,
    run=function(...) return M.run(...) end,
    clock=os.clock,
})
-- The function wheel's entry: SP's menu on PROTOCOL, opened as the page's (the wheel holds the input 0.15 s after its
-- release). shown false: nothing said; a later refusal is said by open_menu.
M.sp_wheel={title=function(w) if economy.installed() then return w.row.sp end end,
    run=function() due=os.clock()+1; return true,'sp menu: opens on PROTOCOL',false end}
-- SP's spots in SBO Xion: SP's menu, on PROTOCOL at the cabinet and on REWARDS at the vending kiosk.
M.sp_spots=require('online.modes.sp.xion.spots').new({
    me=require('core.where').me,
    installed=economy.installed,
    open=function(_,name) open_menu(name=='cabinet' and 'protocol' or 'rewards') end,
})
-- fight.tiers' view: installed() as SP's row; lines() the world tier lines or nil and why; tiers() SP's tier lines (the
-- highest open one picks the boss lines); pay(key, amount) a wt-<n> batch through the ledger, refused while busy() (an
-- SP trip or Night Operation's busy why).
M.sp_world={installed=economy.installed,lines=economy.world,tiers=economy.tiers,pay=economy.world_pay,
    busy=economy.busy}
-- world.raids' view: list() SP's raid lines or nil and why; points() the wallet or nil and why; keys(prefix) the
-- ledger lines of that key prefix; pay and spend(key, amount) through the one ledger (a key already done gives the
-- total and already paid or bought); busy() as sp_world's; leave_xion() and left() the way out of SBO Xion (left() also
-- true once an arena trip ended; false and why after a leave that failed); arena(tier)
-- SP's raid trip: its run id, or nil and why; result(run id) SP's kind=raid result of that run or nil.
M.sp_raid={list=economy.raids,points=economy.points,keys=economy.ledger_keys,pay=economy.raid_pay,
    spend=economy.raid_spend,busy=economy.busy,leave_xion=run.leave,left=run.left,
    arena=function(tier)
        local ok,why,id=run.start(tier,'solo','raid')
        if not ok then return nil,why end
        return id,why
    end,
    result=economy.raid_result}
-- fight.classes' view: points() the wallet or nil and why; spend(key, amount) a respec's class-respec-<class>-<n>
-- line through the one ledger (a key already done gives the total and already bought); busy() as sp_world's.
M.sp_class={points=economy.points,spend=economy.class_spend,busy=economy.busy}
-- The guide's view (online.tour): installed() SP with its SBO mode is here, pay(amount) Lily's one gift on this save.
M.sp_tour={installed=function() return economy.installed()==true end,pay=economy.tour_pay}
-- The party's view (online.group reads it): n() the players, in_run() true while the run's phase is run, wave() SP's
-- sbo-wave.txt as {run, wave, seq, state, down} or nil, party() our party id while in a run (FNV-1a 32 of the run id
-- its players share, as a member's vitals carry hers: core/link.lua's party), else 0, all_down(on) online.group's
-- all-down on the host (the head's fail=alldown), revived() online.group's teammate revive of us (the head's rev=<k>).
-- fight.classes reads in_run() and tier(), the run's tier (nil out of a run or unread).
-- absent(id): on the host, she waits for the next wave or is away in her pause menu. online.session reads public_run()
-- (no question about a player at the door), online.group list_word() (the end of our row's rules word, or nil).
M.sp_party={n=M.sp.n,in_run=function() return run.state().phase=='run' end,wave=M.sp.wave,party=run.party,
    tier=function() local s=run.state() return s.phase=='run' and s.tier or nil end,all_down=M.sp.all_down,revived=M.sp.revived,
    absent=M.sp.absent,public_run=M.sp.public,list_word=M.sp.list_word}
-- The SP clerk, logging [SP] lines: each 250 ms after the relay's pass (main/pass.lua ticks M.sp), after sbo off too.
local Clerk=require('online.modes.sp.xion.clerk')
local raid_page=require('main.loader').get(M,'world.raids','raid_page')
local open=function(page,rows)
    local ok,why,shown,en=M.menu.toggle(nil,page,function(row) return row.id~=nil and row.id:match(rows)~=nil end)
    if why then M.report(ok,why); M.say(shown or why,en) end
end
local clerk=Clerk.new({
    game=Clerk.game(log),
    -- The game paused, or one of its menus held while the world runs on (no_pause: kit.menu_held), counts as a screen.
    watcher=require('core.picks').watcher({log=log,
        paused=function() return M.kit~=nil and (M.kit.paused(true) or M.kit.menu_held(true)) end}),
    log=log,
    status=function() return M.link and M.link.status() end,
    ask=function(line) return M.ask(line)() end,
    me=require('core.where').me,
    installed=economy.installed,
    words=M.words,
    -- The spots' rows (xion/spots.lua) and the raid kiosk's (world/raids/kiosk.lua's raid rows).
    open=function(kind)
        if kind=='raid' then
            local page=raid_page()
            if not page then return log('clerk: raid page: world.raids is off until the mod reloads') end
            return open(page,'^raid%d')
        end
        open_menu(kind=='sp' and 'protocol' or 'rewards')
    end,
    paused=function() return M.kit~=nil and (M.kit.paused(true) or M.kit.menu_held(true)) end,
    off=function() return M.off end,
    clock=os.clock,
})
-- The title as core/where.lua sees it (no world loaded) and the native part's saves (coop: the coop save files).
local Where=require('core.where')
local relay_tick=M.sp.tick
-- SP's living enemies and EVE's frost for its strains and arrivals, from the native part's spfoes line (native
-- online/modes/sp/foes.h): {frost=, foes={[character address]={guid=,char=,low=,spawn=,index=}}}. nil while the native
-- part reads none. Read in the 250 ms pass below, where the status text is already in memory.
local living
local frost_glow=require('online.modes.sp.rows.frost_glow').new(log)
local function read_foes(status)
    local frost,list=('\n'..(status or '')):match('\nspfoes=in frost=(%d)([^\r\n]*)')
    if not frost then return nil end
    local foes={}
    for at,guid,char,low,spawn,index in list:gmatch(' (%x+)%.(%d+)%.(%d+)%.(%d)%.(%d+)%.(%d+)') do
        foes[tonumber(at,16)]={guid=math.tointeger(tonumber(guid)),char=math.tointeger(tonumber(char)),low=low=='1',
            spawn=math.tointeger(tonumber(spawn)),index=math.tointeger(tonumber(index))}
    end
    return {frost=frost=='1',foes=foes}
end
M.sp.tick=function()
    local ok,e=pcall(relay_tick) -- The clerk ticks even when the relay raises; the error still reaches M.guarded.
    clerk.tick()
    living=nil
    if M.off==true then pcall(rows.stop)
    elseif M.link then
        local world,title=Where.world()
        local fine,why=pcall(function()
            -- The rows go in at the title on the coop save files, or once the Online flow is open (its load files them
            -- again: Ghidra gate G3).
            rows.title(title==true and world~=true,(M.link.saves() or {}).saves=='coop' or M.online())
            rows.tick()
            living=read_foes(M.link.status())
            if rows.strains_ready() then frost_glow.tick() end
        end)
        if not fine then log('sp rows: '..tostring(why)) end
    end
    -- Out of Online the server's state and its file for SP's menu go (SP reads progress.txt again).
    if not M.online() then pcall(online_economy.forget) end
    -- sbo off: SP's menu stops here, as main/frame.lua no longer runs M.sp_frame then.
    if M.off==true then pcall(menu.stop) end
    -- sbo off: SP's damage shields end here, as SP's own timers no longer run then.
    if M.off==true and legacy and legacy.halt then
        local fine,why=pcall(legacy.halt,'sbo off')
        if not fine then log('sp shields: '..tostring(why)) end
    end
    if not ok then error(e,0) end
end
-- SP's own scripts, after the clerk: their hooks and timers stop at sbo off or with this module off.
legacy=require('online.modes.sp.legacy.host').start({folder=M.folder,log=log,words=M.words,
    off=function() return M.off==true or M.off_modules['online.modes.sp']~=nil end,
    -- The run sbo sp start asked has arrived: the native part's sprun line says arrived=1 (SB's warp ended).
    arrived=function()
        local s=require('core.enemy').parse(M.link and M.link.status(),'sprun')
        return s~=nil and s.arrived=='1'
    end,
    -- The kit's menu_held (an SB menu held while the world runs on, no_pause), also with the kit off. False while the
    -- kit has none.
    menu_held=function() return M.kit~=nil and M.kit.menu_held~=nil and M.kit.menu_held(true)==true end,
    -- The aggro order's rows are in (rows/rows.lua): SP sends its enemies at EVE through them.
    aggro=function() return rows.aggro_ready() end,
    -- The enemies' GUIDs and half health and EVE's frost, for the strains (read_foes above). nil without their rows.
    foes=function() return rows.strains_ready() and living or nil end,
    -- The same enemies for the arrivals, nil without the arrivals' rows.
    arrive=function() return rows.arrive_ready() and living or nil end,
    -- The upgrade cards she was offered: SP gives her none of them by itself.
    card_offered=function(place) return cards~=nil and cards.offered(place) end,
    -- SP's show events (the native online/modes/sp/show.h): the next byte of their lines out of sbo_sp_show, 0 once
    -- none waits. The DLL links no Lua: the byte is how many of 127 arguments it hands back. nil without the DLL or
    -- with an older one.
    show=(function()
        local f=M.folder and package and package.loadlib
            and package.loadlib(M.folder..'\\StellarBladeOnline.dll','sbo_sp_show')
        if type(f)~='function' then return nil end
        local zeros={}
        for i=1,127 do zeros[i]=0 end
        return function() return select('#',f(table.unpack(zeros,1,127))) end
    end)()})
-- The upgrade cards. SP's scripts run in an env of their own: their functions are read from it at each call.
local function sp_call(name,...)
    local f=legacy.env and legacy.env[name]
    if f then return f(...) end
end
cards=require('online.modes.sp.cards.cards').new({
    mods=require('online.modes.sp.legacy.generated').MODS,
    run=function()
        local st=run.state()
        if M.off or st.phase~='run' then return nil end
        local r=sp_call('rlCardRun')
        if not r then return nil end
        r.role,r.me=st.role or 'solo',(online_economy.ids())
        r.frozen=#M.sp.voters()==0 and r.role~='guest' and M.kit~=nil and M.kit.paused(true)==true
        return r
    end,
    fits=function(team) return sp_call('rlCardFits',team) end,
    take=function(place,wave,team,on) return sp_call('rlTakeCard',place,wave,team==true,on) end,
    caught=function() return sp_call('rlHostCard')==true end,
    voters=function() return M.sp.voters() end,
    may=function(id)
        for _,v in ipairs(M.sp.voters()) do if v==id then return true end end
        return false
    end,
    send=function(word,text) return M.link.mode_line(word,text) end,
    clock=os.clock,
    log=log,
})
-- The cards' key read, as legacy/host.lua's: each key's FKey table is made once, the controller is kept while it is valid
-- and no map load came since.
local card_key,card_pc,card_load={},nil,nil
local function card_valid(pc) return pc:IsValid() end
local function card_down(name)
    local key=card_key[name]
    if not key then key={KeyName=FName(name)}; card_key[name]=key end
    return card_pc:IsInputKeyDown(key)==true
end
card_row=require('online.modes.sp.ui.cards').new({
    kit=function() return M.kit end,
    theme=require('ui.kit.kit').THEME,
    settings=M.settings or {},
    cards=cards,
    off=function() return M.off==true end,
    world=function() return M.hud_shown==true end,
    down=function()
        local load=legacy.env and legacy.env.rlLoadCount
        local ok,fine=false,false
        if card_pc and card_load==load then ok,fine=pcall(card_valid,card_pc) end
        if ok and fine then return card_down end
        card_pc=nil
        local got,pc=pcall(UE.GetPlayerController)
        if got and pc then ok,fine=pcall(card_valid,pc) else ok=false end
        if not (ok and fine) then return nil end
        card_pc,card_load=pc,load
        return card_down
    end,
    log=log,
})
-- SP's menu each frame (not after sbo off: M.sp.tick stops it then); the page's open once the SBO menu gave the input
-- back.
local function menu_tick()
    local now=os.clock()
    if due and (now>=due or not M.menu.is_open() and not (M.kit and M.kit.holding())) then
        due=nil
        open_menu('protocol')
    end
    if list_due and (now>=list_due or not menu.is_open() and not (M.kit and M.kit.holding())) then
        list_due=nil
        local screen=sessions()
        local ok,why=false,'the Coop sessions are off until the mod reloads'
        if screen then ok,why=screen.open('sp') end
        if not ok then log('sp find: '..tostring(why)) end
    end
    menu.tick(now)
end
local said -- The menu's last error, logged once until another one.
M.sp_frame=function()
    local ok,e=pcall(legacy.frame)
    card_row.frame(os.clock())
    local done,why=pcall(menu_tick) -- A menu error is logged here and never stops SP's loops.
    if not done and why~=said then log('sp menu: '..tostring(why)) end
    said=not done and why or nil
    if not ok then error(e,0) end
end
return require('online.modes.sp.commands').new({sp=M.sp,economy=economy,run=run,clerk=clerk,menu=menu,gc=legacy.gc,find=find,
    list=list_runs})
end,
}
