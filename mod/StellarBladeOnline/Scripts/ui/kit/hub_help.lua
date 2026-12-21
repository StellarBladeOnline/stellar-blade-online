-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The SBO menu's Help tab (the TAB CONTRACT of ui/kit/hub.lua): the first-launch guide (the menu closes, then the guide
-- opens through actions.away), Write a bug report (runs in place, its note in the detail line), Report a problem while
-- the bug report form and its view are there (o.form, o.box: online.bugreport's), then one row per test-tool page
-- that has a title (o.pages). In Online (o.online, her decision of 2026-12-21) Report a problem is its only row; with
-- no form there the tab does not show. Report a problem opens the form as a page that the form's own view draws
-- (o.box.draw) over the cleared rows, with the mock's key hints: the focus goes through Reason (it steps on left and
-- right), Description and Send to staff, never the headers and the log lines. Select on Description or a click on its
-- box gives the box the keys (o.box.type). While it types, back (Esc) ends it. A click off the box ends it too and acts
-- as a click. The other words and the mouse look do nothing. Each frame its text goes to the form (o.box.tick). Leaving
-- the page closes the form and hides its view; a drop hides it. A page row opens the page: its rows run select (and
-- step on left and right) and show the note they answer; its headings (head=true) show as headers that the focus
-- skips. A list longer than SLOTS rows scrolls with the focus. Back closes an open page, with no page open it closes
-- the menu. The mouse: a click presses the hovered row. Each HOVER s a row the mouse moved onto takes the focus.
-- o: {rows=ui/kit/rows.lua's, words=function() -> ui/text words, guide_words=function() -> ui/text/guide words,
-- actions=main's {act, away}, pages=function() -> the pages ({title=function(words) -> text or nil,
-- rows=function(words) -> {{id=, label=, value=, select=function() -> ok, note, step=function(dir) -> ok, note}}}),
-- close=function() the menu's close, sound=function(name) the kit's or nil, version=the mod's version (on the status
-- line, as the old F5 panel showed it) or nil, log=}. Sounds as the old F5 panel's:
-- move, select, change (a page row stepped), back.
-- o.online: function() -> true in Online, or nil (never).
-- o.form, o.box: functions answering online/bugreport/ui/form.lua's form and online/bugreport/ui/hub_box.lua's view,
-- or nil (the module off).
-- o.id: the tab's id and its word in words.hub.tabs (default 'help'). o.plain: no Guide and bug report rows, the tab
-- shown only while a page has a title, the open page's title on the status line. The Modes tab is a plain one: the
-- modules' MODES pages (main/ui.lua).
local HubHelp={HOVER=0.1}
HubHelp.SLOTS=11 -- The rows shown at once (main/ui.lua's layout count for the main rows): a longer page scrolls.

function HubHelp.new(o)
    local tab={id=o.id or 'help'}
    local function sound(name) if o.sound then o.sound(name) end end
    local page,focus,note,back=nil,1,nil,1 -- page: the open page; back: the list's focus to return to.
    local hover,acc,active=false,0,false
    local top=0 -- The rows above the first slot.
    local typing=false -- The form's text box has the keys.
    local function form() return not o.plain and o.form and o.box and o.box() and o.form() or nil end
    -- The bug report form as a page with its view: its sections' rows for the focus and the presses. The headers and the
    -- lines that only show are headings.
    local function form_page(f)
        return {form=f,view=o.box(),rows=function(w)
            local out={}
            for _,sec in ipairs(f.sections(w)) do
                out[#out+1]={id='head '..sec.id,head=true}
                for _,r in ipairs(sec.rows) do
                    out[#out+1]={id=r.id,head=r.kind=='line',
                        select=function() return f.press(r.id,1) end,
                        step=r.kind=='rolling' and function(dir) return f.press(r.id,dir) end or nil}
                end
            end
            return out
        end}
    end
    local function view() return page and page.form and page.view end -- The form's, while its page is open.
    -- The typing ends: the box gives the keys back to the menu, the form told.
    local function stop()
        if not typing then return end
        typing=false
        page.view.stop()
        page.form.stop()
    end
    -- The open page left: the typing ended, the form hidden and closed.
    local function close_page()
        stop()
        if view() then page.view.hide(); page.form.close() end
    end
    local function online() return not o.plain and o.online~=nil and o.online()==true end
    -- The rows now: the open page's, else guide and report (not plain) and the titled pages (Online: the form's row
    -- alone); the focus kept inside them.
    local function list()
        local words,out=o.words(),{}
        if page then
            for _,r in ipairs(page.rows(words)) do out[#out+1]=r end
        else
            local alone=online()
            if not (o.plain or alone) then
                out[1]={id='guide',label=o.guide_words().row}
                out[2]={id='report',label=words.row.report}
            end
            if form() then out[#out+1]={id='bug_form',label=words.row.bug_form} end
            for _,p in ipairs(alone and {} or o.pages()) do
                local title=p.title(words)
                if title then out[#out+1]={id='page',label=title,page=p} end
            end
        end
        focus=math.max(1,math.min(focus,math.max(#out,1)))
        for _=1,#out do if out[focus].head then focus=focus%#out+1 end end -- Off a heading (the next row down).
        return out
    end
    -- What the mouse is over: a slot, or a row's id on the form's page; nil: nothing.
    local function hovered() if view() then return page.view.hovered() end return o.rows.hovered() end
    -- The index in the list of the row there (hovered's answer); nil for a heading or nothing.
    local function index(at)
        for i,r in ipairs(list()) do if at==(view() and r.id or i-top) and not r.head then return i end end
    end
    function tab.title(words)
        if not o.plain then return (form() or not online()) and words.hub.tabs[tab.id] or nil end
        for _,p in ipairs(o.pages()) do if p.title(words) then return words.hub.tabs[tab.id] end end
    end
    -- p: a page to open as Select on its row opens it (a module's spot); pick: the focus on its first row pick is true
    -- for. A page not listed: the list.
    function tab.enter(p,pick)
        close_page()
        page,focus,note,back,hover,acc,top=nil,1,nil,1,false,0,0
        for i,r in ipairs(p and list() or {}) do
            if r.page==p then page,back=p,i; break end
        end
        for i,r in ipairs(page and pick and list() or {}) do
            if not r.head and pick(r) then focus=i; break end
        end
    end
    function tab.leave(done) done(true) end
    function tab.draw()
        active=true
        local all,specs,n=list(),{},HubHelp.SLOTS
        if view() then -- The versions line of the form says the mod's version.
            o.rows.draw({},0,'','')
            return page.view.draw(all[focus].id)
        end
        -- Scrolled to keep the focused row and the ones above and below it in view (ui/kit/menu.lua's rule).
        top=math.max(0,math.min(top,#all-n))
        if focus<=top+1 then top=math.max(0,focus-2) elseif focus>=top+n then top=math.min(#all-n,focus-n+1) end
        for i=1,n do
            local r=all[top+i]
            if r then
                specs[i]=r.head and {kind='header',label=r.label} or {kind='option',label=r.label,value=r.value or ''}
            end
        end
        o.rows.draw(specs,focus-top,note or '',o.version or page and o.plain and page.title(o.words()) or '')
    end
    function tab.drop()
        stop()
        if view() then page.view.hide() end
        active=false
        o.rows.drop()
    end
    -- The form's page: the mock's Change, Select and Back.
    function tab.hints()
        if not view() then return nil end
        local w=o.words()
        return {{w.bugreport.form.change,'UI_DPad_Left','UI_DPad_Right'},{w.hint.select,'Positive'},
            {w.hint.back,'Negative'}}
    end
    local function press(word)
        local r=list()[focus]
        if not r then return end
        note=nil
        if page then
            local f=word=='select' and r.select or r.step
            local how
            if f then note,how=select(2,f(word=='left' and -1 or 1)) end
            if how=='type' and view() then -- The description: its text box has the keys.
                typing=page.view.type()==true
                if not typing then page.form.stop() end
            end
        elseif word~='select' then return
        elseif r.id=='guide' then o.close(); o.actions.away('guide')
        elseif r.id=='report' then note=select(2,o.actions.act('report'))
        elseif r.id=='bug_form' then
            local f=form()
            if f and f.open() then page,back,focus,hover=form_page(f),focus,1,false end
        else page,back,focus=r.page,focus,1 end
    end
    function tab.nav(word)
        if typing then -- The box has the keys: back ends the typing, a click off the box too and goes on.
            local off=word=='click' and page.view.hovered()~='description'
            if word=='back' then sound('back') end
            if word=='back' or off then stop() end
            if not off then return end
        end
        if word=='back' then
            sound('back')
            if not page then return 'close' end
            close_page()
            page,focus,note,hover=nil,back,nil,false
        elseif word=='up' or word=='down' then
            local rows=list()
            for _=1,#rows do
                focus=(focus-1+(word=='up' and -1 or 1))%#rows+1
                if not rows[focus].head then break end
            end
            note=nil
            sound('move')
        elseif word=='select' or (page and (word=='left' or word=='right')) then
            sound(word=='select' and 'select' or 'change')
            press(word)
        elseif word=='click' then
            local i=index(hovered())
            if i then focus=i; sound('select'); press('select') end
        end
    end
    function tab.tick(dt)
        if not active then return end
        if typing then -- Its text to the form each frame; the form's own end (the pad's) ends it here too.
            if not page.form.typing() then stop(); return tab.draw() end
            if page.view.tick() then tab.draw() end
            return
        end
        acc=acc+dt
        if acc<HubHelp.HOVER then return end
        acc=0
        local at=hovered()
        local moved=hover~=false and at~=hover
        hover=at
        local i=moved and index(at)
        if i then
            focus,note=i,nil
            sound('move')
            tab.draw()
        end
    end
    return tab
end
return HubHelp
