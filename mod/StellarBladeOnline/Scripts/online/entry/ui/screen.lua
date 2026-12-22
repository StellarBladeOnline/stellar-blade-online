-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online flow on the Uplink kit (ui/kit/kit.lua): online/entry/flow.lua's character list drawn over SB's lit menu
-- stage on the Online map in SB's menu look, as the character creator draws its tabs (characters/ui/creator_view.lua):
-- the approved mock (1920x1080 px) doubled to the kit's 3840x2160 units, the centre left free for the stage EVE.
-- Nothing is boxed. Five kit groups:
-- - SHADE (takes the mouse), at the title only (o.title: a message there): the dark shade over the title's picture
--   and the dark top bar. Over the stage they would darken it;
-- - GROUP (takes the mouse): the tab between Q and E and its white bar, the
--   "SBO ID: <id> · 3 slots" line, the ":: Characters" head, the three slots (name, level on the right in orange,
--   then the character and the play time; an empty or deleted slot in grey; the focused one with a white bar on its
--   left over a light tint), the right pane (the slot's name in orange and its rows, label left and value right),
--   the note under the list and the key hints;
-- - NOTE: the pane's ":: " head and its text under the pane's rows, moved to follow them (kit.move);
-- - FIELD: the delete screen's text box (the name typed again) in the pane, with its note.
-- While SB's loading screen is up (the flow's black) and while the creator is open nothing shows: our root would draw
-- over SB's black.
-- Up and down move the cursor, Enter picks, Delete asks to delete, Esc goes back, a left click picks the slot under
-- the mouse. On the delete screen the text box has the keys (typing()). The game's input comes back
-- BACK s after the flow closes, at the next 250 ms pass. The Enter and Esc hints are SB's hint parts (ui/kit/parts.lua),
-- which show the glyphs of the device used last, pad or keyboard; the kit's keyboard icons stand in while a part is not
-- up. Delete keeps the key's name: it has no pad button yet.
local Ban=require('online.entry.ban')
local Place=require('online.entry.place')
local Parts=require('ui.kit.parts')
local Screen={GROUP='entry',SHADE='entry_shade',NOTE='entry_note',FIELD='entry_text',BACK=0.15}
local FULL={x=0,y=0,w=3840,h=2160,hit=true,fixed=true}
local SHADE={R=0,G=0,B=0,A=0.72} -- The mock's dim over the title picture.
local BAR={R=0,G=0,B=0,A=0.35} -- The mock's top bar.
local TINT={R=1,G=1,B=1,A=0.09} -- The focused slot's light tint.
local TAB_X,TAB_Y,TAB_DX,TAB_W=1922,88,378,284 -- The tab, centred; Q and E TAB_DX from it.
local WHO_Y,HEAD_Y=244,368
local LIST_X,LIST_Y,SLOT_W,SLOT_H,SLOT_STEP=200,480,1120,192,224
local PANE_X,PANE_R,PANE_Y,ROW_Y,ROW_STEP,PANE_W=2580,3580,472,624,84,1000
local HINT_Y,ENTER_X,MID_X,ESC_X=1984,2826,3118,3486
local NOTE_Y=1196 -- The note under the list.

-- The pane's rows for slot c ({label, value, colour key or nil}) and its head and text keys, in words w.
function Screen.pane(c,w,model_name,places)
    local date=function(iso) return type(iso)=='string' and iso:sub(1,10) or w.none end
    if c.deleted_at then
        return {{w.character,model_name},{w.level_row,tostring(c.level)},{w.deleted_row,date(c.deleted_at)},
            {w.until_row,date(c.purge_at),'warn'}},w.deletion,
            (c.purging and w.purging or w.deletion_about:format(c.name))
    end
    local h,m=c.play//3600,(c.play%3600)//60
    return {{w.character,model_name},{w.level_row,tostring(c.level)},{w.play_row,w.play_time:format(h,m)},
        {w.place_row,Place.name(c.place,places) or w.none},{w.login_row,date(c.login)}},w.online,w.play_about
end

-- o: kit, flow (online/entry/flow.lua), theme (the kit's THEME), words() -> the menu's language table, roster() ->
-- {{id=, name=}, ...}, log(line), clock() -> s (os.clock by default), title() -> the title shows (optional: the
-- shade's group).
function Screen.new(o)
    local kit,flow,theme=o.kit,o.flow,o.theme
    local clock=o.clock or os.clock
    local self={}
    local P,hint_parts=Parts.new(kit,o.log or function() end,'entry'),{} -- SB's key hints: 1 Enter, 2 Esc.
    kit.warm_part(Parts.ASSET.hint)
    local shown,back_at,holder=false,nil,nil
    local on={} -- The groups the last sync showed.
    local last_kind=nil
    kit.add(Screen.SHADE,FULL,function(b)
        b.shade(-1920,-1080,7680,4320,SHADE)
        b.image(0,0,3840,208,nil,BAR)
        return {}
    end)
    kit.add(Screen.GROUP,FULL,function(b)
        local v={slots={},rows={}}
        v.q=b.text(TAB_X-TAB_DX,TAB_Y,'Q','item',theme.grey,{X=0.5,Y=0})
        v.tab=b.text(TAB_X,TAB_Y,'','item',theme.white,{X=0.5,Y=0})
        v.e=b.text(TAB_X+TAB_DX,TAB_Y,'E','item',theme.grey,{X=0.5,Y=0})
        b.image(TAB_X-TAB_W/2,TAB_Y+62,TAB_W,6,nil,theme.white)
        v.who=b.text(LIST_X,WHO_Y,'','status',theme.grey)
        v.mark=b.image(LIST_X,HEAD_Y+6,36,36,'mark',theme.text)
        v.head=b.text(LIST_X+52,HEAD_Y,'','item',theme.text)
        for i=1,3 do
            local y=LIST_Y+(i-1)*SLOT_STEP
            v.slots[i]={tint=b.image(LIST_X,y,SLOT_W,SLOT_H,nil,TINT),bar=b.image(LIST_X,y,6,SLOT_H,nil,theme.white),
                name=b.text(LIST_X+36,y+20,'','item',theme.text),
                level=b.text(LIST_X+SLOT_W-36,y+28,'','name',theme.warn,{X=1,Y=0}),
                sub=b.text(LIST_X+36,y+108,'','status',theme.grey),
                zone=b.row(LIST_X,y+58,SLOT_W,0)} -- The slot's mouse zone; its own look never shows.
        end
        v.note=b.text(LIST_X,NOTE_Y,'','status',theme.warn,nil,{wrap=SLOT_W})
        v.title=b.text(PANE_X,PANE_Y,'','title',theme.warn)
        for i=1,5 do
            local y=ROW_Y+(i-1)*ROW_STEP
            v.rows[i]={b.text(PANE_X,y,'','body',theme.grey),b.text(PANE_R,y,'','body',theme.text,{X=1,Y=0})}
        end
        v.enter=b.hints(ENTER_X,HINT_Y,0,{{'enter',''}})
        v.enter2=b.hints(MID_X,HINT_Y,0,{{'enter',''}})
        v.del=b.text(MID_X,HINT_Y+9,'','hint',theme.text) -- No Delete key icon in the kit: the key's name in words.
        v.esc=b.hints(ESC_X,HINT_Y,0,{{'escape',''}})
        return v
    end)
    kit.add(Screen.NOTE,{x=0,y=0,w=3840,h=600,fixed=true},function(b)
        return {mark=b.image(PANE_X,6,36,36,'mark',theme.text),head=b.text(PANE_X+52,0,'','item',theme.text),
            text=b.text(PANE_X,72,'','status',theme.grey,nil,{wrap=PANE_W})}
    end)
    kit.add(Screen.FIELD,{x=0,y=0,w=3840,h=2160,fixed=true},function(b)
        return {field=b.field(PANE_X,ROW_Y+260,PANE_W,96,''),
            note=b.text(PANE_X,ROW_Y+380,'','status',theme.warn,nil,{wrap=PANE_W})}
    end)
    local function words() return o.words().entry end
    local function model_name(id)
        for _,r in ipairs(o.roster()) do if r.id==id then return r.name end end
        return id
    end
    local function fmt(w,n)
        if not n then return '' end
        local s=w[n[1]] or n[1]
        return n[2]~=nil and s:format(n[2]) or s
    end
    local function give(who)
        if holder==who then return end
        holder=who
        -- With the mouse cursor and the retake: SB takes the input back when the player returns from another window. The
        -- focus watchdog (ui/kit) would close the flow 1 s later.
        kit.input(true,who,true,true)
    end
    local function show_group(name,want)
        if on[name]==want then return end
        on[name]=want
        kit.show(name,want,name==Screen.GROUP and want and clock() or nil)
    end
    -- The hints: Enter's word, Delete's (nil: none) and Esc's.
    local function hints(v,enter,del,esc)
        local one=del==nil
        P.sync(hint_parts,Screen.GROUP,{enter~='' and Parts.hint(one and MID_X or ENTER_X,HINT_Y,enter,'Positive') or false,
            Parts.hint(ESC_X,HINT_Y,esc,'Negative')},2)
        local game_enter,game_esc=kit.alive(hint_parts[1]),kit.alive(hint_parts[2])
        v.enter[1].set((one or game_enter) and '' or enter); v.enter.icons[1].show(not one and not game_enter)
        v.enter2[1].set(one and not game_enter and enter or ''); v.enter2.icons[1].show(one and enter~='' and not game_enter)
        v.del.set(del or '')
        v.esc[1].set(game_esc and '' or esc); v.esc.icons[1].show(not game_esc)
    end
    local function draw(f)
        local v,nv,fv=kit.view(Screen.GROUP),kit.view(Screen.NOTE),kit.view(Screen.FIELD)
        if not (v and nv) then return end
        local w=words()
        local kind=f.kind
        local list=kind~='message'
        v.tab.set(w.slots_title)
        v.who.set(list and w.who:format(f.account or w.none,3) or '')
        v.mark.show(list)
        v.head.set(list and w.slots_title or '')
        for i,s in ipairs(v.slots) do
            local c=list and f.slots[i]
            local focus=list and f.cursor==i
            s.tint.show(focus); s.bar.show(focus)
            local grey=not c or c.deleted_at
            s.name.color(grey and theme.dim or theme.text)
            s.sub.color(grey and theme.dim or theme.grey)
            s.level.color(grey and theme.dim or theme.warn)
            if not list then s.name.set(''); s.level.set(''); s.sub.set('')
            elseif not c then s.name.set(w.empty); s.level.set(''); s.sub.set(w.create_sub)
            elseif c.deleted_at then
                s.name.set(c.name); s.level.set(w.deleted_tag)
                s.sub.set(model_name(c.model)..' \u{B7} '..w.restore_by:format((c.purge_at or ''):sub(1,10)))
            else
                local h,m=c.play//3600,(c.play%3600)//60
                s.name.set(c.name); s.level.set(w.level_short:format(c.level))
                s.sub.set(model_name(c.model)..' \u{B7} '..w.play_time:format(h,m))
            end
        end
        v.note.set(list and kind~='delete' and fmt(w,f.note) or '')
        local c=f.slots[f.cursor]
        local rows,head,text={},'',''
        if kind=='message' and f.body[1]=='ban' then -- The banned pane: the ban's card (online/entry/ban.lua).
            v.title.set(o.words().card.title_ban)
            text=Ban.lines(o.words(),f.body[2])
        elseif kind=='message' then
            v.title.set(w.online)
            text=fmt(w,f.body)
        elseif kind=='delete' then
            v.title.set(w.delete_title:format(c and c.name or ''))
            head,text=w.deletion,w.delete_about:format(c and c.name or '')
        elseif c then
            v.title.set(c.name)
            rows,head,text=Screen.pane(c,w,model_name(c.model),w.places)
        else
            v.title.set(w.empty)
            head,text=w.online,w.create_about
        end
        for i,r in ipairs(v.rows) do
            local row=rows[i]
            r[1].set(row and row[1] or '')
            r[2].set(row and row[2] or '')
            r[2].color(row and row[3]=='warn' and theme.warn or theme.text)
        end
        kit.move(Screen.NOTE,0,(#rows>0 and ROW_Y+#rows*ROW_STEP+38 or ROW_Y+38))
        nv.mark.show(head~='')
        nv.head.set(head)
        nv.text.set(text)
        if fv then
            if kind~=last_kind then fv.field.set(''); fv.field.hint(c and c.name or '') end
            fv.note.set(fmt(w,f.note))
        end
        last_kind=kind
        if kind=='message' then hints(v,w.retry,nil,w.back)
        elseif kind=='delete' then hints(v,w.delete,nil,w.back)
        elseif not c then hints(v,w.create,nil,w.back)
        elseif c.purging then hints(v,'',nil,w.back)
        elseif c.deleted_at then hints(v,w.restore,nil,w.back)
        else hints(v,w.play,w.del_key..'  '..w.delete,w.back) end
    end
    local waited=false -- The wait for the UI look said, once a Lua load.
    local function sync()
        local open=flow.is_open()
        -- Up with its whole look only (online/saves/saves.lua waits the same): a partial root, in the default font and
        -- with no key icons, is never built again while a screen holds the input (fresh title, 2026-12-07).
        if open and not kit.whole() and kit.ready() and not waited then
            waited=true
            o.log('entry: screen waits for the UI look')
        end
        if open and kit.whole() then
            local f=flow.view()
            -- Nothing over SB's black nor over the creator; a call's wait keeps the list once it was read.
            local list=not f.black and f.kind~='creator' and (f.kind~='wait' or f.listed)
            if not shown then
                shown=true
                kit.sound('open')
            end
            show_group(Screen.SHADE,list and o.title~=nil and o.title()==true)
            show_group(Screen.GROUP,list)
            show_group(Screen.NOTE,list)
            show_group(Screen.FIELD,list and f.kind=='delete')
            back_at=nil
            if f.kind=='creator' then holder=nil -- The creator took the input with its own group.
            elseif f.black and o.title and not o.title() then
                -- A map load under SB's black: SB gives its viewport the focus there, and the focus watchdog (ui/kit)
                -- closed the list 0.26 s after it showed on the Online map (2026-12-07). The input goes back to the
                -- game. The list on the map takes it anew, so the watchdog counts from that take.
                if holder then
                    kit.input(false,holder)
                    holder=nil
                end
            else give(f.field and Screen.FIELD or Screen.GROUP) end
            if list then draw(f) end
        elseif shown and not open then
            shown,last_kind=false,nil
            for _,rec in pairs(hint_parts) do kit.drop(rec) end
            hint_parts={}
            for _,name in ipairs({Screen.SHADE,Screen.GROUP,Screen.NOTE,Screen.FIELD}) do
                on[name]=nil
                kit.show(name,false)
            end
            kit.sound('close')
            back_at=clock()+Screen.BACK
        end
    end
    local function field_text()
        local fv=kit.view(Screen.FIELD)
        return fv and fv.field.text() or nil
    end
    function self.is_open() return flow.is_open() end
    -- The id of the slot's character whose load was asked last, or nil (the flow's; online.tour keys its intro by it).
    function self.played() return flow.played() end
    function self.typing() return flow.is_open() and flow.view().field==true end
    function self.open() local ok=flow.open(); sync(); return ok end
    -- A load of the flow runs, under SB's loading screen: Play's, or Back's way to the title.
    function self.loading() return flow.loading() end
    -- A key or pad word: up, down, select, back, delete; or 'click' (the slot under the mouse). Until the screen shows
    -- (the UI look still warming) only Back reaches the flow: the other keys would drive a list nobody sees.
    function self.nav(what)
        if not flow.is_open() or (not shown and what~='back') then return end
        if what=='click' then
            local v=kit.view(Screen.GROUP)
            local pick=nil
            for i,s in ipairs(v and v.slots or {}) do if s.zone.hovered() then pick=i end end
            if not pick then return end
            kit.sound('select')
            flow.nav('pick',field_text(),pick)
        elseif what=='up' or what=='down' then
            kit.sound('move')
            flow.nav(what,field_text())
        elseif what=='select' or what=='delete' then
            kit.sound('select')
            flow.nav(what,field_text())
        elseif what=='back' then
            kit.sound('back')
            flow.nav('back',field_text())
        else return end
        sync()
    end
    -- Each 250 ms pass: the flow's tick, the screen shown or hidden, the game's input back once due.
    function self.tick()
        flow.tick()
        sync()
        if back_at and clock()>=back_at then
            back_at=nil
            local who=holder
            holder=nil
            if who then kit.input(false,who) end
        end
    end
    -- sbo ui reset, the pad's menu and the focus watchdog: closed as Back.
    function self.close()
        flow.close()
        sync()
    end
    function self.stop()
        flow.stop()
        if holder then kit.input(false,holder) end
        holder=nil
    end
    return self
end
return Screen
