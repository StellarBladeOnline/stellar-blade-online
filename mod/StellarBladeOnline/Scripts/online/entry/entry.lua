-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online entry on SB's title menu (online/entry/engine.lua makes the game calls). It shows SB's hidden ShortCut slot
-- with the text Online and logs what reaches it. An accept opens the Online flow (o.accept, online/entry/flow.lua);
-- without one (no kit) it logs a line and says that Online opens in a later build. Every line starts with "entry:"
-- under the [EN] tag.
-- Each 250 ms pass (tick), at the title only:
-- - once a title visit, the classes of the player controller, the pawn and the game mode, with whether the controller
--   is an SBPlayerController (the creator's view switch needs one);
-- - once a Lua load, as soon as the menu's classes are in memory (looked up every TRY passes with a pawn; after TRIES
--   looks that walked every object and missed it gives up), post-hooks on the Set's RefreshMenuItem (which sets
--   the buttons' visibility: the hook shows ShortCut again after it), on the Slot's EventNotification (each event on
--   each slot, with whether SB's last input was a gamepad) and on the Slot's EventWidgetFocusActive (each slot that
--   takes the focus);
-- - once a title visit, the menu looked up once a second (TRIES at most) until ShortCut shows, since SB may have run
--   RefreshMenuItem before the hooks were on.
-- - the left mouse button's presses since the last pass (o.clicks): while ShortCut shows under the mouse and the
--   Online flow is not open, one or more is an accept. Presses made at other times are dropped, the first pass after
--   the flow's close included. SB binds the click of the Button_Action child of 11 lobby slots in 0x141ef3420 (to
--   0x141eeee40, which sends PressAccept to the UI manager's current widget), never ShortCut's, so a click on it
--   reaches no EventNotification. An accept by click and one by PressAccept less than SAME s apart are one accept: the
--   second is dropped with a line. Without a count (nil) it says so once a Lua load.
-- Leaving the title logs the visit's counts. Away from the title nothing is touched. In SBO Xion (a type-5 zone, where
-- SB builds EVE again from the newest save of its list) it logs the native part's newestsave= status line once a
-- stay. stop (sbo off) collapses ShortCut again if it shows it. The hooks stay registered: each asks off() first.
local Entry={TRY=4,TRIES=10,WAIT=20,SAME=0.5}
Entry.BUTTON='WB_Lobby_Menu_Btn_ShortCut'
Entry.ACCEPT='PressAccept'
Entry.XION='/game/sbo_world/xion_p' -- online.entry's copy of world/maps/sboxion/data.lua's D.MAP.

-- The newestsave= line of the status text, or nil.
function Entry.newest(status) return ('\n'..(status or '')):match('\n(newestsave=[^\r\n]*)') end

-- o: log(line), engine (online/entry/engine.lua), hook(path, callback) (RegisterHook with the off check),
-- title() (the title shown), map() (EVE's map or nil), status() (the status text), off() (sbo off or the module off),
-- text() (Online in the menu's words), later() (the notice that Online opens in a later build), accept() (the Online
-- flow opened: true; optional), busy() (the Online flow is open: a click is its own; optional), clicks() (the left
-- mouse button's presses since the last call, or nil; optional), clock() (seconds; os.clock when not given).
function Entry.new(o)
    local E,log=o.engine,o.log
    local hooked=nil -- nil: not tried this Lua load; true; or why not.
    local walks=0 -- The class looks this Lua load that walked every object and missed: TRIES at most.
    local at_title,visit,passes,classes_said,found,tries=false,0,0,false,false,0
    local touched=nil -- The ShortCut slot shown, until the visit ends.
    local menu=nil -- SB's live title menu, until the visit ends.
    local was_busy=false -- The Online flow was open at the last click pass.
    local counts={}
    local stay_said,stay_waits,stopped=false,0,false
    local clock=o.clock or os.clock
    local last=nil -- The last accept on Online: {how='click' or 'event', at=clock()}.
    local missed_said=false -- A click at the title not on Online, logged once a visit.
    local no_clicks_said=false -- No click count, logged once a Lua load.
    local function reset_counts() counts={refresh=0,events=0,accepts=0,focus=0,mine=0} end
    reset_counts()
    local function show(set,why)
        local b=E.button(set)
        if not b then log('entry: '..why..': the menu has no '..Entry.BUTTON); return false end
        local was=E.visibility(b)
        E.show(b,o.text())
        touched,menu=b,set
        log(('entry: %s: ShortCut shown as "%s" (its visibility was %s)'):format(why,o.text(),tostring(was)))
        return true
    end
    local function gamepad()
        local ok,yes=pcall(E.gamepad)
        return ok and (yes and 'yes' or 'no') or '?'
    end
    local function guard(what,f,...)
        local ok,e=pcall(f,...)
        if not ok then log('entry: '..what..': '..tostring(e)) end
    end
    local function on_refresh(ctx)
        if stopped or o.off() then return end
        counts.refresh=counts.refresh+1
        guard('RefreshMenuItem',function() show(assert(E.object(ctx),'no menu'),'RefreshMenuItem') end)
    end
    -- An accept on Online, by PressAccept (event) or by a click: the Online flow, or the later notice.
    local function accept(how)
        local now=clock()
        if last and last.how~=how and now-last.at<Entry.SAME then
            log(('entry: Online accepted by %s %.2f s after the %s: the same accept (dropped)'):format(how,now-last.at,
                last.how))
            return
        end
        last={how=how,at=now}
        counts.accepts=counts.accepts+1
        if o.accept and o.accept() then log('entry: Online accepted: the Online flow opens')
        else
            log('entry: Online accepted; it opens in a later build (no action)')
            o.later()
        end
    end
    local function on_event(ctx,param)
        if stopped or o.off() then return end
        guard('EventNotification',function()
            local name,text=E.name(ctx),E.text(param)
            counts.events=counts.events+1
            local mine=name==Entry.BUTTON
            log(('entry: event %s on %s%s (last input gamepad: %s)'):format(tostring(text),tostring(name),
                mine and ' (the Online entry)' or '',gamepad()))
            if mine and text==Entry.ACCEPT then accept('event') end
        end)
    end
    local function on_focus(ctx)
        if stopped or o.off() then return end
        guard('EventWidgetFocusActive',function()
            local name=E.name(ctx)
            counts.focus=counts.focus+1
            if name==Entry.BUTTON then counts.mine=counts.mine+1 end
            log(('entry: focus on %s%s (last input gamepad: %s)'):format(tostring(name),
                name==Entry.BUTTON and ' (the Online entry)' or '',gamepad()))
        end)
    end
    -- The left clicks since the last pass: an accept when ShortCut shows under the mouse. Read at every title pass, so
    -- the presses made before ShortCut shows or while the flow is open are dropped. So are those the first pass after
    -- its close reads: a click made while it was still open can be one of them.
    local function clicks_pass()
        if not o.clicks then return end
        local busy=o.busy~=nil and o.busy()==true
        local closing=was_busy
        was_busy=busy
        local ok,n=pcall(o.clicks)
        if not ok or n==nil then
            if not no_clicks_said then
                no_clicks_said=true
                log('entry: no left click count (the game window is not in front, the closet module is off or the '
                    ..'DLL is older): a click on Online does nothing until there is one'..(ok and '' or ': '..tostring(n)))
            end
            return
        end
        local b=touched
        if n<1 or not b or busy or closing then return end
        guard('click',function()
            if not (E.object(b) and E.shown(b)) then return end
            if E.hovered(b) then
                log('entry: click on '..Entry.BUTTON..' (the Online entry)')
                accept('click')
            elseif not missed_said then
                missed_said=true
                log('entry: a click at the title, not on Online (said once a visit)')
            end
        end)
    end
    local function title_pass()
        passes=passes+1
        clicks_pass()
        if not classes_said then
            local ok,c=pcall(E.classes)
            if ok and (c.pawn or passes>=Entry.WAIT) or not ok and passes>=Entry.WAIT then
                classes_said=true
                if ok then
                    log(('entry: title classes: controller %s (SBPlayerController: %s), pawn %s, game mode %s')
                        :format(tostring(c.pc),c.sb and 'yes' or 'no',tostring(c.pawn),tostring(c.mode)))
                else
                    log('entry: title classes not read: '..tostring(c))
                end
            end
        end
        if hooked==nil and passes%Entry.TRY==1 then
            local ok,ready,walked=pcall(E.ready)
            if ok and walked and not ready then walks=walks+1 end
            if not ok or walks>=Entry.TRIES then
                hooked=ok and 'the menu classes were not found in '..walks..' looks' or tostring(ready)
                log('entry: hooks not on until the mod reloads: '..hooked)
            elseif ready then
                local fine,e=pcall(E.hook,o.hook,on_refresh,on_event,on_focus)
                hooked=fine or tostring(e)
                log(fine and 'entry: hooks on: RefreshMenuItem, EventNotification, EventWidgetFocusActive'
                    or 'entry: hooks not on until the mod reloads: '..tostring(e))
            end
        end
        if hooked==true and not found and tries<Entry.TRIES and passes%Entry.TRY==0 then
            tries=tries+1
            local ok,set=pcall(E.menu)
            if ok and set then
                -- Found only once ShortCut shows: a menu without it or a failing show is looked up again.
                local fine,shown=pcall(show,set,'title menu found')
                if not fine then log('entry: title menu: '..tostring(shown)) end
                found=fine and shown==true
            end
            if not found and tries==Entry.TRIES then
                log('entry: ShortCut not shown in '..Entry.TRIES..' looks: '..(not ok and tostring(set)
                    or set and 'the last look found the menu' or 'no title menu found'))
            end
        end
    end
    local function xion_pass()
        local map=o.map()
        if map~=Entry.XION then stay_said,stay_waits=false,0; return end
        if stay_said then return end
        local line=Entry.newest(o.status())
        stay_waits=stay_waits+1
        if line then
            stay_said=true
            log('entry: SBO Xion: '..line)
        elseif stay_waits>=Entry.WAIT then
            stay_said=true
            log('entry: SBO Xion: no newestsave= line in the status (the DLL is older than this Lua)')
        end
    end
    local self={}
    function self.tick()
        if stopped or o.off() then return end
        local title=o.title()==true
        if title and not at_title then
            visit,passes,classes_said,found,tries,touched,missed_said=visit+1,0,false,false,0,nil,false
            reset_counts()
            log('entry: title visit '..visit)
        elseif at_title and not title then
            log(('entry: title visit %d left: %d RefreshMenuItem, %d events, %d accepts on Online, %d focus changes '
                ..'(%d on Online)'):format(visit,counts.refresh,counts.events,counts.accepts,counts.focus,counts.mine))
            touched,menu=nil,nil
        end
        at_title=title
        if title then title_pass() else xion_pass() end
    end
    -- sbo off: ShortCut collapsed again when this visit showed it; nothing after.
    function self.stop()
        stopped=true
        local b=touched
        touched=nil
        if b and E.object(b) and E.shown(b) then
            E.hide(b)
            log('entry: sbo off: ShortCut collapsed again')
        end
    end
    -- SB's live title menu for the title look, or nil.
    function self.menu() return menu and E.object(menu) end
    function self.state()
        return ('entry: hooks %s, title visit %d (%s), menu %s, %d RefreshMenuItem, %d events, %d accepts on Online, '
            ..'%d focus changes (%d on Online)'):format(hooked==nil and 'not tried' or hooked==true and 'on' or 'off ('..hooked..')',visit,
            at_title and 'shown' or 'left',found and 'found' or 'not found',counts.refresh,counts.events,
            counts.accepts,counts.focus,counts.mine)
    end
    return self
end
return Entry
