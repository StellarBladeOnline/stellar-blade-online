-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The title's Online flow on the Uplink kit (ui/kit/kit.lua): online/entry/flow.lua's screens drawn over the title, a
-- shade over the whole screen that takes the mouse. Three kit groups:
-- - GROUP: the title, the body lines, the note under the field, up to four rows (Try again, Confirm, Play, Delete,
--   Restore, Create, the character, Back) and the key hints;
-- - SLOTS: the three character slots in the layout of SB's Load Game list (WB_LoadGame in SB's paks of build 26123051:
--   WB_LoadGame_Slot_C boxes 1888 by 290 units, 10 apart, its title TextLoadTitle in Bold 60 of the linear colour
--   0.716, 0.246, 0.034; a slot's area line in Bold 42 and its other lines in Bold 36). A slot shows the character's
--   name and level, the character and the play time, the last place (online/entry/place.lua: the server's map hash
--   as its region's name, else -) and the last login date, or Empty slot, or its restore deadline, or past it that it
--   is being deleted;
-- - FIELD: the one text box (the account ID, the character's name, the name typed again to delete).
-- Up and down move the cursor, left and right change the character, Enter, Space or A picks, Esc or B goes back, a left
-- click picks the row or slot under the mouse. While the cursor is on the text box it has the keys (typing()). The
-- game's input comes back BACK s after the flow closes, at the next 250 ms pass.
local Chat=require('core.line')
local Place=require('online.entry.place')
local Screen={GROUP='entry',SLOTS='entry_slots',FIELD='entry_text',BACK=0.15}
local ORANGE={R=0.715694,G=0.246201,B=0.03434,A=1} -- WB_LoadGame's TextLoadTitle colour (linear).
local X,W=976,1888 -- WB_LoadGame's list: centred, 1888 wide.
local SLOT_Y,SLOT_H,SLOT_GAP=420,290,10
local ROW_Y,ROWS,BODY,WIDE=1340,4,5,96 -- WIDE: the body's columns (18 layout units each, as the feed's).
local FULL={x=0,y=0,w=3840,h=2160,hit=true,pivot={X=0.5,Y=0.5}}

-- o: kit, flow (online/entry/flow.lua), theme (the kit's THEME), words() -> the menu's language table, log(line),
-- clock() -> s (os.clock by default).
function Screen.new(o)
    local kit,flow,theme=o.kit,o.flow,o.theme
    local clock=o.clock or os.clock
    local self={}
    local shown,back_at,holder=false,nil,nil
    local slots_on,field_on,last_kind=nil,nil,nil -- What the last sync showed.
    kit.add(Screen.GROUP,FULL,function(b)
        b.shade(-1920,-1080,7680,4320,theme.shade)
        local v={title=b.text(X,236,'','title',ORANGE),body={},rows={}}
        for i=1,BODY do v.body[i]=b.text(X,380+(i-1)*50,'','body') end
        v.note=b.text(X,760,'','body',theme.warn)
        for i=1,ROWS do v.rows[i]=b.row(X-24,ROW_Y+(i-1)*76,W+48) end
        v.hints=b.hints(X,1720,420,{{'move',''},{'enter',''},{'escape',''}})
        return v
    end)
    kit.add(Screen.SLOTS,FULL,function(b)
        local v={}
        for i=1,3 do
            local y=SLOT_Y+(i-1)*(SLOT_H+SLOT_GAP)
            b.panel(X,y,W,SLOT_H)
            v[i]={row=b.row(X,y+24,W,420),lines={}}
            for k=1,3 do v[i].lines[k]=b.text(X+36,y+112+(k-1)*52,'','name',theme.grey) end
        end
        return v
    end)
    kit.add(Screen.FIELD,{x=0,y=0,w=3840,h=2160,pivot={X=0.5,Y=0.5}},function(b)
        return {field=b.field(X,640,W,80,'')}
    end)
    local function words() return o.words().entry end
    local function fmt(key,arg)
        local w=words()
        local s=w[key] or key
        if key=='banned' and not arg then arg=o.words().auth.no_reason end
        return arg~=nil and s:format(arg) or s
    end
    local function date(iso) return type(iso)=='string' and iso:sub(1,10) or nil end
    local function slot_lines(c,w)
        if not c then return w.empty,'',{'','',''} end
        local h,m=c.play//3600,(c.play%3600)//60
        local who=c.model
        for _,r in ipairs(o.roster()) do if r.id==c.model then who=r.name end end
        if c.purging then return c.name,'',{who,w.purging,''} end
        if c.deleted_at then
            return c.name,'',{who,w.deleted:format(date(c.purge_at) or '?'),''}
        end
        return c.name,w.level:format(c.level),{who..'   '..w.play_time:format(h,m),
            w.last_place:format(Place.name(c.place,w.places) or w.none),w.last_login:format(date(c.login) or w.none)}
    end
    local LABELS={retry='retry',back='back',confirm='confirm',play='play',delete='delete',restore='restore',
        create='create',character='character'}
    local function give(who)
        if holder==who then return end
        holder=who
        kit.input(true,who)
    end
    local function draw()
        local v=flow.view()
        local main,sv,fv=kit.view(Screen.GROUP),kit.view(Screen.SLOTS),kit.view(Screen.FIELD)
        if not main then return v end
        local w=words()
        local kind=v.kind
        local titles={wait='online',message='online',account='account_title',slots='slots_title',choose='slots_title',
            create='create_title',delete='delete_title'}
        local c=v.slots[v.slot]
        main.title.set(kind=='delete' and w.delete_title:format(c and c.name or '') or w[titles[kind] or 'online'])
        local text=''
        if kind=='account' then text=w.account_about
        elseif kind=='delete' then text=w.delete_about:format(c and c.name or '')
        elseif kind=='create' then text=w.create_about
        elseif v.body then text=fmt(v.body[1],v.body[2]) end
        local lines=Chat.wrap(text,WIDE)
        for i,t in ipairs(main.body) do t.set(lines[i] or '') end
        main.note.set(v.note and fmt(v.note[1],v.note[2]) or '')
        -- The rows: every item but the slots and the field, in order.
        local r=0
        for i,it in ipairs(v.items) do
            if it.id~='slot' and it.id~='field' then
                r=r+1
                local row=main.rows[r]
                if row then
                    local value=it.id=='character' and (v.model and v.model.name or '') or ''
                    row.set(w[LABELS[it.id]] or it.id,value,i==v.cursor and 'focus' or 'normal')
                    row.item=i
                end
            end
        end
        for k=r+1,ROWS do main.rows[k].set('','','normal'); main.rows[k].item=nil end
        main.hints[1].set(o.words().hint.move)
        main.hints[2].set(o.words().hint.select)
        main.hints[3].set(w.back)
        if sv then
            for i=1,3 do
                local name,level,more=slot_lines(v.slots[i],w)
                local focus=(kind=='slots' and v.items[v.cursor] and v.items[v.cursor].n==i)
                    or (kind=='choose' and v.slot==i)
                sv[i].row.set(name,level,focus and 'focus' or 'normal')
                for k=1,3 do sv[i].lines[k].set(more[k]) end
            end
        end
        if fv and kind~=last_kind then fv.field.set('') end
        if fv then fv.field.hint(kind=='account' and w.account_hint or kind=='create' and w.name_hint
            or kind=='delete' and (c and c.name or '') or '') end
        last_kind=kind
        return v
    end
    local function sync()
        local open=flow.is_open()
        if open and kit.ready() then
            local v=flow.view()
            local want_slots=v.kind=='slots' or v.kind=='choose'
            local want_field=v.kind=='account' or v.kind=='create' or v.kind=='delete'
            if not shown then
                shown=true
                kit.sound('open')
                kit.show(Screen.GROUP,true,clock())
            end
            if want_slots~=slots_on then slots_on=want_slots; kit.show(Screen.SLOTS,want_slots) end
            if want_field~=field_on then field_on=want_field; kit.show(Screen.FIELD,want_field) end
            back_at=nil
            give(v.field and Screen.FIELD or Screen.GROUP)
            draw()
        elseif shown and not open then
            shown,slots_on,field_on,last_kind=false,nil,nil,nil
            kit.show(Screen.GROUP,false,clock())
            kit.show(Screen.SLOTS,false)
            kit.show(Screen.FIELD,false)
            kit.sound('close')
            back_at=clock()+Screen.BACK
        end
    end
    local function field_text()
        local fv=kit.view(Screen.FIELD)
        return fv and fv.field.text() or nil
    end
    function self.is_open() return flow.is_open() end
    function self.typing() return flow.is_open() and flow.view().field==true end
    function self.open() local ok=flow.open(); sync(); return ok end
    -- A key or pad word, or 'click' (the row or slot under the mouse).
    function self.nav(what)
        if not flow.is_open() then return end
        if what=='click' then
            local main,sv=kit.view(Screen.GROUP),kit.view(Screen.SLOTS)
            local v=flow.view()
            local pick=nil
            for _,row in ipairs(main and main.rows or {}) do if row.item and row.hovered() then pick=row.item end end
            if sv and (v.kind=='slots') then
                for i=1,3 do if sv[i].row.hovered() then pick=i end end
            end
            if not pick then return end
            kit.sound('select')
            flow.nav('pick',field_text(),pick)
        elseif what=='up' or what=='down' or what=='left' or what=='right' then
            kit.sound('move')
            flow.nav(what,field_text())
        elseif what=='select' then
            kit.sound('select')
            flow.nav('select',field_text())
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
    -- coop ui reset, the pad's menu and the focus watchdog: closed as Back.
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
