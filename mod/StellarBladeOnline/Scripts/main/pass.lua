-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The 250 ms loop, with the Steam link only: each module's pass work, guarded, in a fixed order.
return function(M)
local print,log=M.print,M.log
local T=require('ui.text')
-- The chat alone in the SBO lobby said its notice (chat.alone) in this alone stretch.
local alone_told=false
-- A member of the Steam lobby past the handshake, in any ghost slot: link.chatting() reads the slot-0 member only,
-- and a match lobby's other members hear our lines too.
local function heard_by_member()
    for _,m in ipairs(M.link.members()) do if m.linked then return true end end
    return false
end
if M.link then
    -- The ghost turns on when a session starts (none to host or guest): once, so sbo puppet off holds until the next.
    -- A status read with no mode (before Steam, or unreadable) is no leave.
    local last_mode='none'
    -- Our CNS packs, once a Lua load, in the log (sbo status shows them too).
    local cns_said=false
    local shared_seen=0 -- link.shared_version() as last acted on.
    -- An on or off setting the native part takes through its own ask (hide_popups: popups on or off), asked at the
    -- first pass of a Lua load and at each change of the setting. A request that cannot be written is asked again at
    -- each pass and logged once, as hud_pass does. switch_asked: the value last asked, by key. want, when given,
    -- stands for the setting (the pad's D-pad Left tap: always off).
    local switch_asked,switch_refused={},{}
    local function switch_pass(key,word,want)
        if want==nil then want=M.settings[key]==true end
        if want==switch_asked[key] then return end
        local line=word..(want and ' on' or ' off')
        local ok,why=M.link.request(line)
        if ok then switch_asked[key],switch_refused[key]=want,nil; return end
        local text=word..': '..line..' not asked: '..tostring(why)
        if text~=switch_refused[key] then switch_refused[key]=text; log(text) end
    end
    -- no_pause's ask: on while the setting is on and online.session's nopause_shared holds (a member on our map, Online
    -- or no session). While that module is off it reads nil, which asks off.
    local function nopause_pass()
        switch_pass('no_pause','nopause',M.settings.no_pause==true and M.nopause_shared()==true)
    end
    LoopInGameThreadWithDelay(250,function()
        local began=os.clock()
        M.took.slow,M.took.booth=0,0 -- Neither may run in this pass.
        if M.off and not M.blocked then M.blocked=M.native_off() end
        for _,line in ipairs(M.link.changes()) do log('link: '..line) end
        M.guarded('rules',M.play_rules.tick) -- The play rules (main/boot.lua), before every module's pass reads them.
        M.guarded('keep',require('core.keep').slow) -- After sbo off too: the status's sbo_off turns it off.
        M.guarded('daynight',M.daynight.slow,M.off) -- After sbo off too: it asks sky off once.
        -- After day/night, whose reason it reads; after sbo off too: it asks none once.
        M.guarded('weather',M.weather.slow,M.off)
        M.guarded('pause tab',M.pause_tab.slow) -- Asks pausetab on or off; nothing after sbo off.
        if not M.off then M.guarded('popups',switch_pass,'hide_popups','popups') end -- Asks popups on or off.
        -- Asks nopause on or off: SB's own pauses in a Coop session. After sbo off the native part restores them.
        if not M.off then M.guarded('nopause',nopause_pass) end
        -- Asks closet off, once a load: a tap of D-pad Left opens nothing in the world (SB binds CrossKey_Left to it).
        -- The pad opens the chat with LB + D-pad Left (main/input.lua) or the function wheel's Chat.
        if not M.off then M.guarded('menu tap',switch_pass,'closet','closet',false) end
        -- sbo character's watchdog (characters/wear.lua): a new EVE, a cutscene, a body the game puts on.
        if not M.off and M.characters then M.guarded('characters',M.characters.tick) end
        if not M.off then M.guarded('nightop',M.night.tick) end -- Night Operation's run, if any: it logs its own lines.
        -- Roxanne's Night Operation choices: likewise; after sbo off, only her two choices and the rows back.
        M.guarded('roxanne',M.roxanne.tick,M.off)
        M.guarded('lily',M.lily.tick,M.off) -- Lily's signal: likewise.
        if not M.off then M.guarded('guard',M.guard_text.tick) end -- The Xion guard's lines: it logs its own lines.
        M.chat_clock=M.chat_clock+0.25
        -- The friend's revive: it logs its own lines.
        if not M.off then M.guarded('revive',M.group.tick,M.chat_clock) end
        if not M.off then M.guarded('travel',M.travel.tick,M.chat_clock) end -- The follow: likewise.
        if not M.off then M.guarded('gift',M.mailbox.tick) end -- sbo gift: likewise.
        if not M.off then M.guarded('sbo',M.sbo.tick,os.clock()) end -- The SBO lobby: likewise.
        if not M.off then M.guarded('halls',M.halls.tick) end -- The hall rows' wait and read-back: likewise.
        -- The team shop rows' wait and read-back, then its open's answer: likewise.
        if not M.off then M.guarded('teamshop',M.teamshop.tick) end
        -- SBO Xion's rows' wait and read-back, then its watch while EVE is there: likewise.
        if not M.off then M.guarded('sboxion',M.sboxion.tick) end
        -- Outlands' rows' wait and read-back, then its watch while EVE is there: likewise.
        if not M.off and M.outlands then M.guarded('outlands',M.outlands.tick) end
        -- The Xion lift's ends, its cabin near EVE and its arrivals after a map change: likewise.
        if not M.off and M.lift then M.guarded('lift',M.lift.tick) end
        -- Gun mode's rounds: their rows asked once a coop save has loaded (never at the title), their wait and
        -- read-back, then the inventory reads: likewise. None with gun_mode=off.
        if not M.off and M.gunrounds then M.guarded('gun rounds',M.gunrounds.tick) end
        if not M.off then M.guarded('recruiter',M.recruiter.auto) end -- The recruiter at each Xion load, on any save.
        local chatting=M.link.chatting() -- nil: the status was not read, which ends no session.
        local heard=chatting or heard_by_member()
        -- In the SBO lobby (a hall or Xion's room), or hosting or joined with nobody heard yet, the chat holds a session
        -- alone too.
        local online=M.link.mode()
        local alone=not M.off and chatting~=nil and not heard
            and (online=='host' or online=='guest' or M.guarded('sbo',M.sbo.in_lobby)==true)
        if M.off or chatting~=nil then M.guarded('chat',M.chat.session,not M.off and (heard or alone)) end
        if not M.guarded('race',M.race.armed) then M.guarded('inbox',M.inbox) end -- Each frame while one is.
        -- The score attack's round and run, after the inbox, which keeps its score lines apart: it logs its own lines.
        if not M.off then M.guarded('scoreattack',M.scoreattack.tick) end
        -- The fishing tournament's round and book reads, after the inbox, which keeps its mode lines apart: it logs its
        -- own lines.
        if not M.off then M.guarded('fishing',M.fishing.tick) end
        -- The photo hunt's round and photo checks, after the inbox, which keeps its mode lines apart: it logs its own
        -- lines.
        if not M.off then M.guarded('photohunt',M.photohunt.tick) end
        -- What Steam and Discord friends see (online/presence/presence.lua): sbo-presence.txt when it changed, else
        -- every 5 s. After sbo off it writes nothing and the native part drops the state after 15 s.
        if not M.off then M.guarded('presence',M.presence.tick) end
        -- Survival Protocol's relay (online/modes/sp/coop.lua), after the inbox keeps its mode lines apart.
        -- It logs its own lines. After sbo off it only tells SP that the session ended.
        M.guarded('sp',M.sp.tick)
        -- World tiers (fight/tiers/tiers.lua) and the raid flow (world/raids/raid.lua), after SP's relay: both read
        -- its exports. Each handles sbo off itself. The tiers still take the kills the native ring holds into this
        -- save's journal. The raid finishes a money step that was under way.
        M.guarded('tiers',M.tiers.tick)
        M.guarded('tiers',M.tiers_hurt.tick,M.off) -- The tier traits' rows: their wait and read-back.
        M.guarded('classes',M.class_rows.tick,M.off) -- The class tools' rows: their wait and read-back.
        if not M.off then M.guarded('classes',M.classes.tick) end -- The class tools' cooldowns.
        -- The difficulty tier (story/escalation/tier.lua) before the raid flow, which reads it. World tiers read it at their
        -- next tick.
        M.guarded('escalation',M.escalation.tick)
        M.guarded('raid',M.raid.tick)
        M.guarded('online arrival',M.arrival.tick) -- A new character's arrival: after sbo off too, before Lily's intro.
        M.guarded('tour',M.tour.tick) -- Lily's guide: after sbo off too, her body leaves.
        M.guarded('areas',M.areas_tick) -- Lily's radio line in a closed area (world/areas/lines.lua).
        M.guarded('adam',M.adam_talk.tick) -- Adam's talk box: after sbo off too, it closes.
        M.guarded('mapmarks',M.mapmarks_tick) -- SBO's places on SB's map in SBO Xion (world/mapmarks/).
        M.guarded('residents',M.residents_tick) -- The people of SBO Xion (world/residents/): after sbo off too, they leave.
        -- Enemy scaling (fight/scaling/scaling.lua), after SP's relay: it reads its party export. It asks nothing after
        -- sbo off.
        M.guarded('scaling',M.scaling.tick)
        -- One of ours for the native part, two a second at most; never logged. Alone in the lobby it stays on our
        -- screen only, with one notice until someone is linked.
        local typed=M.guarded('chat',M.chat.take,M.chat_clock)
        if not alone then alone_told=false end
        if typed and alone then
            if not alone_told then alone_told=true; M.tell(function(w) return w.chat.alone end) end
        elseif typed and not M.link.say(typed) then M.guarded('chat',M.chat.fail) end
        -- The menu's shared_enemies and same_place rows, sbo fight on once a load (fight/enemies/wiring.lua).
        M.guarded('fight',M.fight_asks)
        -- The menu's shared_quests row, sbo quests on once a load (story/quests/wiring.lua).
        M.guarded('quests',M.quests_asks)
        -- The menu's shared_world row, sbo world on once a load (world/objects/wiring.lua).
        M.guarded('world',M.world_asks)
        -- The menu's shared_story row, sbo scenes on or off once a load (story/together/wiring.lua).
        M.guarded('scenes',M.scenes_asks)
        M.guarded('fight',M.fight_notices)
        M.guarded('pilot',M.pilot_notices)
        M.guarded('quests',M.quest_notices)
        M.guarded('world',M.world_notices)
        M.guarded('scenes',M.story_notices)
        M.guarded('paks',M.paks_notice)
        M.guarded('dlcs',M.dlcs_notice)
        M.guarded('cycle',M.cycle_notice)
        -- The menu shield (online/session/shield.lua), after SP's relay: it reads its party export. After sbo off too,
        -- which lifts it.
        M.guarded('menu shield',M.menu_shield)
        M.guarded('auth',M.auth_notice)
        -- The SBO shared world: the map's hash, EVE's place while realm is on, its notices. Nothing after sbo off: the
        -- native part leaves the session then.
        if not M.off then M.guarded('realm',M.realm.tick) end
        M.guarded('staff',M.staff_tick) -- The staff tools' answers (online/staff/).
        -- Online announcements and notices (online/notices/); after sbo off it only hides its banner.
        M.guarded('notices',M.notices_tick,M.off)
        if not cns_said and M.link.cns() then
            cns_said=true
            log(M.link.cns())
        end
        local mode=M.link.mode()
        if mode then
            if last_mode=='none' and mode~='none' and not M.off and not M.guarded('ghost',M.puppet.active) then
                M.guarded('ghost',M.ghost_start)
            end
            last_mode=mode
        end
        -- A join Steam refused in the menu's words, a player who joined or left in SB's (its English for the line
        -- above EVE), any other as it came.
        for _,text in ipairs(M.link.notices()) do
            local build=T.join_refused(text)
            if build then M.tell(build) else M.say(require('core.line').feed(text,M.game_words) or text,text) end
        end
        if not M.off then -- Whether a save is loaded (an accepted invite waits for one), the send rate, the photo mode.
            local world,title=M.guarded('ghost',require('core.where').world)
            -- Each title visit: the rows as shipped.
            if title==true and not M.at_title then M.guarded('sbo',M.sbo.title) end
            M.at_title=title==true
            -- The Online entry on the title menu and its probe's lines: at the title and in SBO Xion only.
            if M.entry then M.guarded('entry',M.entry.tick) end
            local asked,why=M.guarded('story',M.story.poll,world==true) -- sbo-story.txt, in a loaded world only.
            if why then M.report(asked,why) end
            local photo=world and M.photo_state() or '0'
            local own=photo~='0' -- Our photo or selfie mode: nothing of ours in the shot unless the settings say so.
            M.guarded('notice',M.notice.veil,own)
            M.guarded('ghost',M.puppet.photo,own and not M.settings.photo_ghost,own and not M.settings.photo_name_tag)
            -- The solid partner, as the SBO menu last set it; never in an SBO session (design-lobby 12.7). The
            -- native part pushes enemies out of a ghost under the same rule (collide=0 in the state when false).
            local solid=M.settings.collide and not M.guarded('sbo',M.sbo.active)
            M.guarded('ghost',M.puppet.collide,solid)
            -- The host's cutscene rides the photo state as 'c', and the guest asks for its pause
            -- (online/group/group.lua).
            local line=M.link.state(world,M.settings.send_rate,M.guarded('revive',M.group.photo,photo) or photo,
                M.settings.photo_sync,M.settings.photo_freeze_max,title,M.guarded('revive',M.group.cut),
                M.settings.mod_names,M.look.sounds,solid)
            if line then log('state: '..line) end
            local shown=world~=nil and world~=false and not own -- Our HUD: in a world, out of our own photos.
            M.hud_shown=shown
            -- The root on the title screen too: the coop saves' question, and the feed for its notices.
            local ok,message=M.peaked('slow','kit',M.kit.slow,shown or title==true,title==true)
            if message then M.report(ok,message) end
            -- UE4SS-settings.ini's notices, the crash sentinel's and one for each module that failed to load
            -- (main/loader.lua), once: in the feed once the UI is up, or above EVE once a save is loaded.
            if (M.ue4ss_notes[1] or M.aside_note or M.off_notes[1]) and (M.kit.ready() or world==true) then
                for _,word in ipairs(M.ue4ss_notes) do M.tell(function(w) return w.ue4ss[word] end) end
                if M.aside_note then
                    local name=M.aside_note
                    M.tell(function(w) return w.ghost.aside:format(name) end)
                end
                for _,name in ipairs(M.off_notes) do
                    M.tell(function(w) return w.module_off:format(w.modules[name] or name) end)
                end
                M.ue4ss_notes,M.aside_note,M.off_notes={},nil,{}
            end
            -- The focus watchdog fired: as sbo ui reset, nothing said on screen.
            local dropped,who=M.guarded('kit',M.kit.lost)
            if dropped then
                M.ui_reset('focus watchdog: '..who..' lost the focus for 1 s: SBO UI closed, the game has its input '
                    ..'back')
            end
            -- SB's camp phone screen at a booth (online/session/phone.lua): read near one, its hint over the screen.
            local where=require('core.where').me()
            M.guarded('phone',M.phone.pass,os.clock(),M.guarded('booth',M.booth.near,where)~=nil)
            -- SB's loading screen covers the world until its warp ends: no hint over it. Read on the engine line only:
            -- the peer and member lines carry Steam names the players choose.
            local loading=('\n'..(M.link.status() or '')):find('\nengine=[^\r\n]* warp=busy')
            M.guarded('menu',M.menu.slow,shown,not loading and (M.guarded('phone',M.phone.hint)
                or not (M.guarded('chat',M.box.is_open)
                or M.guarded('join',M.code_box.is_open) or M.guarded('join',M.approval.is_open)
                or M.guarded('saves',M.saves_ui.is_open) or M.open_screen())
                and (M.guarded('booth',M.booth.near,where) or M.guarded('sbo',M.seat_hint)
                    or M.lift and M.guarded('lift',M.lift.hint)
                    or M.spot_hint())) -- The modules' spots (main/input.lua).
                or nil)
            M.guarded('wheel',M.wheel.slow,shown)
            M.guarded('lobby',M.lobby.slow)
            M.guarded('sessions',M.sessions.slow,shown)
            M.guarded('create',M.create.slow,shown)
            M.guarded('arrival',M.arrival_pass) -- After sbo.tick and kit.slow above: this pass's arrival and look.
            M.guarded('lobby',M.lobby_pass) -- After sbo.tick above: this pass's arrival and round lines.
            M.guarded('lobby',M.hud_pass) -- After lobby_pass and ui_reset above: the screens as this pass left them.
            M.peaked('booth','booth',M.booth.tick,os.clock(),
                shown and M.kit.ready() and not M.kit.off() and not M.kit.paused()
                and not M.kit.menu_held() and not M.menu.is_open() and require('core.where').me() or nil)
            M.guarded('chat',M.box.slow,M.chat_clock)
            M.guarded('join',M.code_box.slow,shown)
            M.guarded('join',M.approval.slow,shown) -- After the chat's: it waits while the box is open.
            M.guarded('hud',M.hud.slow)
            M.guarded('saves',M.saves_ui.slow,world==true,title==true)
            -- Matrix XIII's rows at the title with the coop save files, so a coop save that names its camp loads
            -- with them (world/maps/matrix13/level/travel.lua: once a game run, with the test pak only).
            M.guarded('mxiii',M.mxiii.title,title==true and world~=true,(M.link.saves() or {}).saves=='coop')
            -- Lily's signal's rows likewise (test pak only), so a coop save that holds the quest keeps it.
            M.guarded('lily',M.lily.title,title==true and world~=true,(M.link.saves() or {}).saves=='coop')
            -- The hall lobby maps' rows likewise (lobby pak only), so an SBO lobby can warp to them.
            M.guarded('halls',M.halls.title,title==true and world~=true,(M.link.saves() or {}).saves=='coop')
            -- The team shop's rows likewise, so sbo teamshop on a coop save finds its ShopTable row.
            M.guarded('teamshop',M.teamshop.title,title==true and world~=true,(M.link.saves() or {}).saves=='coop')
            -- The tier traits' rows likewise, so a tier 3 or 5 enemy's stomp or quake finds its row.
            M.guarded('tiers',M.tiers_hurt.title,title==true and world~=true,(M.link.saves() or {}).saves=='coop')
            -- The class tools' rows likewise, so a class tool on a coop save finds its row.
            M.guarded('classes',M.class_rows.title,title==true and world~=true,(M.link.saves() or {}).saves=='coop')
            -- The raid zones' gap rows likewise, so a boss above EVE's difficulty tier finds them.
            M.guarded('raid',M.raid.title,title==true and world~=true,(M.link.saves() or {}).saves=='coop')
            -- SBO Xion's rows likewise (its test pak only), so sbo xion's warp finds its zone.
            M.guarded('sboxion',M.sboxion.title,title==true and world~=true,(M.link.saves() or {}).saves=='coop')
            -- Her marker carries her name: the ghost's tag is its fallback.
            M.guarded('ghost',M.puppet.marker,M.guarded('hud',M.hud.marking))
            if world or title then M.guarded('photo',M.photo_pause,M.settings.photo_pause=='scenery' and 1 or 0,
                M.settings.photo_pause) end
            -- The race's session and map checks, from the ghost's world read just above.
            local raced,why=M.guarded('race',M.race.slow)
            if why then M.report(raced,why) end
            -- The bike: the preload as bike says, her part, the ride's checks; an end said on screen.
            local rode,ended=M.guarded('bike',M.bike.slow)
            if ended then M.report(rode,ended); M.say(ended) end
            M.guarded('bike',M.others.slow) -- Then the other players' parked bikes on our map.
        else -- After sbo off, whether a save is loaded or the title is shown, and no photo mode: the native part's
            -- check of the SBO session records at each title visit still runs then (design-lobby 12.8).
            local world,title=M.guarded('ghost',require('core.where').world)
            local line=M.link.state(world,M.settings.send_rate,'0',M.settings.photo_sync,M.settings.photo_freeze_max,
                title,false,M.settings.mod_names,M.look.sounds,M.settings.collide and not M.guarded('sbo',M.sbo.active))
            if line then log('state: '..line) end
        end
        -- Withdrawn when the ghost is off, sbo off included.
        local ok,message=M.guarded('capture',M.capture.tick,M.guarded('ghost',M.puppet.active))
        if message then M.report(ok,message) end
        ok,message=M.guarded('ghost',M.puppet.remote,M.link.remote())
        if message then M.report(ok,message) end
        if not M.off then M.report_each(M.guarded('ghost',M.ghosts.sync)) end -- None made or fed after sbo off.
        -- A new list of mods both players have: the ghost built again with what it may now load (or no longer may).
        if M.link.shared_version()~=shared_seen then
            shared_seen=M.link.shared_version()
            message=M.guarded('ghost',M.puppet.rebuild,'shared mods changed')
            if message then M.report(true,message) end
        end
        M.pass_ended=os.clock()
        M.pass_took,M.pass_slow,M.pass_booth=M.pass_ended-began,M.took.slow,M.took.booth
        M.passed(M.timed.pass,M.pass_took)
        M.link.settle() -- From here on, status() reads sbo-status.txt again (core/link.lua's pass).
    end)
end
end
