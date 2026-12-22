-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The character creator's screen (sbo character pick): characters/ui/creator.lua's model drawn with ui/kit parts over
-- SB's menu stage, in the layout of the approved mock (1920x1080 px), doubled to the kit's 3840x2160 units. Kit group
-- GROUP holds the tabs between Q and E, the "Username:" line under them, the list of Creator.SHOWN rows from y 452 at
-- a 120-unit pitch (the mock's y 226 and 60 px) with the "more" arrow at y 1912 (the mock's 956), the name between two
-- arrows under the figure with n / N, Lily's outfit row with k / 7, the right pane read from the roster row, the
-- Identity tab's answer line, the "Keep this choice?" question and the key hints. Kit group NAME holds the Identity
-- tab's text box alone, so it shows on that tab only.
-- In title mode (the model's state has field: the Online flow's creator on the Online map) the Identity tab holds two
-- text boxes in the layout of the approved title mock instead: kit group TITLE_ID (the SBO ID, the first time only,
-- its label and the line that it is permanent or the check's answer) over kit group TITLE_NAME (the character's
-- name, its label and its note; moved up in place of the ID when the ID is chosen already). Each box is framed in
-- white. The pane shows "Slot <n>", the SBO ID and the name on Identity, the title's note on Identity and Character,
-- and on Confirm the SBO ID, the name, the character, the outfit and the slot. Up and Down, a left click on a box and
-- Tab (main/keys.lua's next_field) give a box the keys.
-- Open, the screen holds the game's input with the mouse cursor: as NAME on the Identity tab with the sign-in (the
-- text box has the keys), else as GROUP. The game is not paused. The input comes back BACK s after a close. Select
-- does nothing for ARM s after the open: the console's Enter that typed sbo character pick reaches the Enter bind too.
-- o: kit, model (Creator.new's), words() (ui/text's table), log(line), enter() (SB's menu stage entered: ok, why),
-- signed() (signed in to SBO), steam() (the Steam name), stored() (sbo-creator.txt's id or nil), now() (os.clock).
local Creator=require('characters.ui.creator')
local Roster=require('characters.roster')
local THEME=require('ui.kit.kit').THEME
local T=require('ui.text')
local View={}
View.GROUP='character_creator'
View.NAME='character_creator_name'
View.TITLE_ID='character_creator_title_id'
View.TITLE_NAME='character_creator_title_name'
View.TITLE_ZONES='character_creator_title_zones'
View.BACK=0.15 -- s before the game's input comes back after a close (the old closet menu's Menu.BACK).
View.ARM=0.3 -- s after the open while Select does nothing (the old closet menu's Menu.ARM).
View.CHECK=1 -- s between two runs of the model's tick: its guards and the name check's answer.
local TAB_X,TAB_Y,TAB_STEP=1520,88,400 -- The three tab labels, centred; Q and E outside them.
local USER_Y,HEAD_Y=236,356
local LIST_X,LIST_Y,PITCH,LIST_W=200,452,120,416
local MORE_X,MORE_Y=366,1912
local PICK_X,PICK_Y,ARROW_DX=1920,1684,320 -- The name under the figure and its arrows.
local OUTFIT_Y,OUTFIT_DX=1840,300
local PANE_X,PANE_R,PANE_Y,PANE_W,ROW_STEP=2680,3540,452,860,72
local FIELD_X,FIELD_Y,FIELD_W,FIELD_H=200,452,1100,96
local ASK_X,ASK_Y,ASK_W,ASK_H=1420,880,1000,400
local HINT_X,HINT_Y,HINT_STEP=2440,1990,440
-- The title's two boxes (the mock's 430 by 46 px at x 100, y 265 and 409): label 58 above, line 38 under.
local TBOX_X,TBOX_W,TBOX_H,TID_Y,TNAME_Y=200,860,92,530,818
-- The pane's rows for row id ('eve' or a roster id) in words c: the height in metres (c.height takes the metres and
-- the centimetres, '?' for a row with no height_cm) and the outfits (n of them).
function View.facts(c,id,n)
    local row=Roster.get(id)
    local cm=row and row.height_cm or not row and Roster.EVE_HEIGHT_CM
    return {{c.size,cm and c.height:format(cm//100,cm%100) or '?'},{c.outfits,tostring(n)}}
end
function View.new(o)
    local kit,model,log=o.kit,o.model,o.log or function() end
    local now=o.now or os.clock
    local self={}
    local entries=Creator.entries()
    local open,held,back_at,opened,check_at,shown_tab=false,nil,nil,0,0,nil
    local function words() return o.words and o.words() or T.en end
    kit.add(View.GROUP,{x=0,y=0,w=3840,h=2160,hit=true,fixed=true},function(b)
        local v={tabs={},bars={},rows={},pane={}}
        v.q=b.text(TAB_X-300,TAB_Y,'Q','item',THEME.text,{X=0.5,Y=0})
        v.e=b.text(TAB_X+2*TAB_STEP+300,TAB_Y,'E','item',THEME.text,{X=0.5,Y=0})
        for i=1,3 do
            v.tabs[i]=b.text(TAB_X+(i-1)*TAB_STEP,TAB_Y,'','item',THEME.grey,{X=0.5,Y=0})
            v.bars[i]=b.image(TAB_X+(i-1)*TAB_STEP-100,TAB_Y+62,200,6,nil,THEME.white)
        end
        v.user=b.text(LIST_X,USER_Y,'','status',THEME.grey)
        v.mark=b.image(LIST_X,HEAD_Y+6,36,36,'mark',THEME.text)
        v.head=b.text(LIST_X+52,HEAD_Y,'','item',THEME.text)
        for i=1,Creator.SHOWN do v.rows[i]=b.row(LIST_X,LIST_Y+(i-1)*PITCH+12,LIST_W,150) end
        v.more=b.image(MORE_X,MORE_Y,36,22,'chevron',THEME.grey)
        v.more.turn(180)
        v.name=b.text(PICK_X,PICK_Y,'','title',THEME.white,{X=0.5,Y=0})
        v.left=b.image(PICK_X-ARROW_DX,PICK_Y+12,36,36,'chevron',THEME.white)
        v.right=b.image(PICK_X+ARROW_DX-36,PICK_Y+12,36,36,'chevron',THEME.white)
        v.left.turn(-90); v.right.turn(90)
        v.left_zone=b.row(PICK_X-ARROW_DX-20,PICK_Y,80,0)
        v.right_zone=b.row(PICK_X+ARROW_DX-60,PICK_Y,80,0)
        v.count=b.text(PICK_X,PICK_Y+90,'','status',THEME.grey,{X=0.5,Y=0})
        v.outfit=b.text(PICK_X,OUTFIT_Y,'','name',THEME.text,{X=0.5,Y=0})
        v.outfit_left=b.image(PICK_X-OUTFIT_DX,OUTFIT_Y+8,24,24,'chevron',THEME.grey)
        v.outfit_right=b.image(PICK_X+OUTFIT_DX-24,OUTFIT_Y+8,24,24,'chevron',THEME.grey)
        v.outfit_left.turn(-90); v.outfit_right.turn(90)
        v.outfit_left_zone=b.row(PICK_X-OUTFIT_DX-20,OUTFIT_Y-12,70,0)
        v.outfit_right_zone=b.row(PICK_X+OUTFIT_DX-50,OUTFIT_Y-12,70,0)
        v.title=b.text(PANE_X,PANE_Y,'','title',THEME.warn)
        for i=1,5 do -- The fifth row: the title's Confirm only.
            local y=PANE_Y+100+(i-1)*ROW_STEP
            v.pane[i]={b.text(PANE_X,y,'','body',THEME.grey),b.text(PANE_R,y,'','body',THEME.text,{X=1,Y=0})}
        end
        v.online_mark=b.image(PANE_X,PANE_Y+100+4*ROW_STEP+46,36,36,'mark',THEME.text)
        v.online=b.text(PANE_X+52,PANE_Y+100+4*ROW_STEP+40,'','item',THEME.text)
        v.note=b.text(PANE_X,PANE_Y+100+4*ROW_STEP+110,'','status',THEME.grey,nil,{wrap=PANE_W})
        v.line=b.text(FIELD_X,FIELD_Y,'','body',THEME.text,nil,{wrap=FIELD_W})
        v.answer=b.text(FIELD_X,FIELD_Y+FIELD_H+40,'','body',THEME.grey,nil,{wrap=FIELD_W})
        v.ask_back=b.image(ASK_X,ASK_Y,ASK_W,ASK_H,nil,THEME.panel)
        v.ask=b.text(ASK_X+ASK_W/2,ASK_Y+50,'','title',THEME.text,{X=0.5,Y=0})
        v.yes=b.row(ASK_X+100,ASK_Y+170,ASK_W-200,0)
        v.no=b.row(ASK_X+100,ASK_Y+270,ASK_W-200,0)
        v.hints=b.hints(HINT_X,HINT_Y,HINT_STEP,{{'arrows',''},{'enter',''},{'escape',''}})
        return v
    end)
    kit.add(View.NAME,{x=0,y=0,w=3840,h=2160,fixed=true},function(b)
        return {field=b.field(FIELD_X,FIELD_Y,FIELD_W,FIELD_H,'')}
    end)
    -- A title box at y: its label, the box framed in white, the line under it.
    local function title_box(b,y)
        local x,w,h=TBOX_X,TBOX_W,TBOX_H
        for _,r in ipairs({{x,y,w,3},{x,y+h-3,w,3},{x,y,3,h},{x+w-3,y,3,h}}) do
            b.image(r[1],r[2],r[3],r[4],nil,THEME.white)
        end
        return {label=b.text(x,y-58,'','head',THEME.grey),field=b.field(x+3,y+3,w-6,h-6,''),
            line=b.text(x,y+h+38,'','head',THEME.grey,nil,{wrap=w+400})}
    end
    -- The boxes' groups take no mouse: a box that takes it is in Slate's hit grid, and Slate's own arrow and Enter
    -- navigation then moves the keys between the boxes against the model (17 Dec game test: Down did nothing).
    kit.add(View.TITLE_ID,{x=0,y=0,w=3840,h=2160,fixed=true},function(b) return title_box(b,TID_Y) end)
    kit.add(View.TITLE_NAME,{x=0,y=0,w=3840,h=2160,fixed=true},function(b) return title_box(b,TNAME_Y) end)
    -- The click zones over the two box places, in a group of rows alone (nothing Slate can focus) that takes the
    -- mouse: two rows a box (a kit row is 76 units high, the box TBOX_H). A click gives that box the keys (nav).
    kit.add(View.TITLE_ZONES,{x=0,y=0,w=3840,h=2160,hit=true,fixed=true},function(b)
        local function zone(y) return {b.row(TBOX_X,y,TBOX_W,0),b.row(TBOX_X,y+TBOX_H-76,TBOX_W,0)} end
        return {id=zone(TID_Y),name=zone(TNAME_Y)}
    end)
    -- The holder the tab wants: the text box's group on the Identity tab with the sign-in (on the title the box with
    -- the focus), else the screen's.
    local function wanted()
        local s=model.state()
        if s.field then return s.tab==1 and (s.field=='id' and View.TITLE_ID or View.TITLE_NAME) or View.GROUP end
        return s.tab==1 and o.signed() and View.NAME or View.GROUP
    end
    local function hold()
        local s=model.state()
        local want=wanted()
        if s.field then
            kit.show(View.TITLE_ID,s.tab==1 and s.first==true)
            kit.show(View.TITLE_NAME,s.tab==1)
            kit.show(View.TITLE_ZONES,s.tab==1)
            kit.move(View.TITLE_NAME,0,s.first and 0 or TID_Y-TNAME_Y)
        end
        if want==held then return end
        held=want
        kit.show(View.NAME,want==View.NAME) -- Shown first: the input gives the box its keyboard focus.
        kit.input(true,want,true,true)
    end
    -- The text of the box with the keys, given to the model when it changed (the SBO name, or the title's ID or name).
    local function typed(s)
        local box=(held==View.NAME or held==View.TITLE_ID or held==View.TITLE_NAME) and kit.view(held)
        local text=box and box.field.text()
        local now=s.field=='name' and s.name or s.text
        if text and text~=now then model.type(text) end
    end
    -- The title's Identity tab: the two boxes' labels and lines, the boxes filled once on entering it.
    local function title_identity(c,w,s,enter)
        local id,name=kit.view(View.TITLE_ID),kit.view(View.TITLE_NAME)
        if not (id and name) then return end
        if enter then id.field.set(s.text); name.field.set(s.name or '') end
        local answer=s.checking and c.checking or model.answer_text(w.sboname)
        id.label.set(c.id_label)
        -- The check is the ID's, also when Enter on the name's box asked it.
        id.line.set((s.field=='id' or s.checking) and answer or s.free and c.id_free or c.id_warn)
        name.label.set(c.name_label)
        name.line.set(s.field=='name' and not s.checking and answer or c.name_note)
    end
    local function draw()
        local v=open and kit.view(View.GROUP)
        if not v then return end
        local w=words()
        local c=w.characters.creator
        local s=model.state()
        local tab,signed=s.tab,o.signed()
        local char,confirm=tab==2,tab==3
        local title=s.field~=nil
        if title and tab==1 then title_identity(c,w,s,shown_tab~=1)
        elseif tab==1 and shown_tab~=1 then -- The text box shows what the model holds, not what was typed and left.
            local name=kit.view(View.NAME)
            if name then name.field.set(s.text); name.field.hint(c.hint) end
        end
        shown_tab=tab
        for i,key in ipairs({'identity','character','confirm'}) do
            v.tabs[i].set(c[key])
            v.tabs[i].color(i==tab and THEME.white or i<tab and THEME.text or THEME.grey)
            v.bars[i].show(i==tab)
        end
        local user=s.text~='' and s.text or o.steam() or ''
        v.user.set(title and '' or c.user:format(user))
        v.mark.show(char or title and tab==1)
        v.head.set(char and c.head or title and tab==1 and c.identity or '')
        local n,count=model.count()
        local l=model.list()
        for i=1,Creator.SHOWN do
            local e=char and entries[l.top+i]
            if e then -- The mock: names only. An entry SB keeps from her is greyed.
                v.rows[i].set(e.name,'',l.top+i==n and 'focus' or model.locked(l.top+i) and 'disabled' or 'normal')
            else v.rows[i].set('','','normal') end
        end
        v.more.show(char and l.more)
        local e=entries[n]
        v.name.set((char or confirm) and e.name or '')
        v.name.color(char and s.focus=='outfit' and THEME.grey or THEME.white)
        v.left.show(char); v.right.show(char)
        v.count.set((char or confirm) and n..' / '..count or '')
        local k,kk,label=model.outfit(c)
        v.outfit.set((char or confirm) and k and label..'   '..k..' / '..kk or '')
        v.outfit.color(s.focus=='outfit' and THEME.white or THEME.text)
        v.outfit_left.show(char and k~=nil); v.outfit_right.show(char and k~=nil)
        v.title.set(title and tab~=2 and c.slot_row..' '..tostring(s.slot) or (char or confirm) and e.name or '')
        local rows=char and View.facts(c,model.id(),#e.rows)
            or confirm and {{c.name,user},{c.character,k and e.name..' ('..label..')' or e.name}} or {}
        if title and tab==1 then rows={{c.sbo_id,s.sbo},{c.char_name,s.name}}
        elseif title and confirm then
            rows={{c.sbo_id,s.sbo},{c.char_name,s.name},{c.character,e.name},{c.outfit,k and label or c.base},
                {c.slot_row,tostring(s.slot)}}
        end
        for i,p in ipairs(v.pane) do
            p[1].set(rows[i] and rows[i][1] or '')
            p[2].set(rows[i] and rows[i][2] or '')
        end
        local online=char or confirm and not title or title and tab==1 -- The title's Confirm fills five rows.
        v.online_mark.show(online)
        v.online.set(online and c.online or '')
        local dlc=(char or confirm) and model.locked()
        v.note.set(dlc and c.dlc:format(dlc) or online and (title and c.title_note or c.note) or '')
        v.line.set(tab==1 and not signed and not title and c.steam:format(o.steam() or '')..'\n'..c.signin or '')
        local answer=tab==1 and signed and not title and (s.checking and c.checking or model.answer_text(w.sboname))
            or nil
        v.answer.set(answer or '')
        v.ask_back.show(s.asking)
        v.ask.set(s.asking and c.keep or '')
        v.yes.set(s.asking and c.yes or '','','normal')
        v.no.set(s.asking and c.no or '','','normal')
        local h=v.hints
        h[1].set(char and not s.asking and w.lobby.hint.change or '')
        h.icons[1].show(char and not s.asking)
        h[2].set(s.asking and c.yes or w.hint.select)
        h[3].set(w.hint.back)
    end
    -- The model closed (Confirm, Retour, a guard): the screen goes, the input comes back BACK s later.
    local function finish(why)
        open=false
        kit.show(View.GROUP,false)
        kit.show(View.NAME,false)
        kit.show(View.TITLE_ID,false)
        kit.show(View.TITLE_NAME,false)
        kit.show(View.TITLE_ZONES,false)
        kit.sound('close')
        back_at=now()+View.BACK
        log('creator: closed'..(why and ': '..why or ''))
    end
    function self.is_open() return open end
    -- Typing in the text box: the letters, Space, Q and E are the box's (main/keys.lua sends it the arrows only).
    function self.typing() return open and (held==View.NAME or held==View.TITLE_ID or held==View.TITLE_NAME) end
    -- tab: 1 to 3; at: the id shown first (sbo-creator.txt's when nil). The model's guards first, then SB's menu
    -- stage entered: true, or false and why (English, for the log and the console).
    function self.open(tab,at)
        if open then return false,'the character creator is open' end
        if kit.off() or not kit.ready() then return false,'the character creator needs the SBO UI' end
        local ok,why=model.open(tab,at or o.stored())
        if not ok then return false,why end
        local ran,entered,refused=pcall(o.enter)
        if not ran then entered,refused=false,'the menu stage could not be entered: '..tostring(entered) end
        if not entered then
            model.close()
            return false,refused
        end
        open,held,back_at,opened,check_at,shown_tab=true,nil,nil,now(),now()+View.CHECK,nil
        kit.show(View.GROUP,true)
        kit.sound('open')
        hold()
        draw()
        log('creator: open on tab '..(tab or 1)..' with '..model.id())
        return true,'The character creator is open.'
    end
    -- Closed with nothing saved (sbo ui reset, a map change, sbo off).
    function self.close()
        if model.is_open() then model.close() end
        if open then finish('closed') end
    end
    -- sbo off: closed, the input back at once (no tick runs after sbo off).
    function self.stop()
        self.close()
        back_at=nil
        if held then kit.input(false,held) end
        held=nil
    end
    -- The thing under the mouse: 'row' and the entry, or an arrow's or the question's word.
    local function under()
        local v=kit.view(View.GROUP)
        if not v then return nil end
        local s=model.state()
        if s.asking then
            if v.yes.hovered() then return 'yes' end
            if v.no.hovered() then return 'no' end
            return nil
        end
        if s.field and s.tab==1 then -- The title's Identity: the box under the mouse.
            local z=kit.view(View.TITLE_ZONES)
            local function over(rows) return rows[1].hovered() or rows[2].hovered() end
            if not z then return nil end
            -- Not the first time the name's box stands in the ID's place.
            if over(z.id) then return 'field',s.first and 'id' or 'name' end
            if s.first and over(z.name) then return 'field','name' end
            return nil
        end
        if s.tab~=2 then return nil end
        for i,r in ipairs(v.rows) do
            if r.hovered() then return 'row',model.list().top+i end
        end
        if v.left_zone.hovered() then return 'left','up' end
        if v.right_zone.hovered() then return 'right','up' end
        if v.outfit_left_zone.hovered() then return 'left','down' end
        if v.outfit_right_zone.hovered() then return 'right','down' end
    end
    -- The title's Identity: the keys to box f ('id' or 'name'), the text of the box that had them kept (as Up, Down).
    local function to_field(s,f)
        if f==s.field then return end
        typed(s)
        model.press(f=='id' and 'up' or 'down')
    end
    -- A key, the pad or the mouse: up, down, left, right, select, back, tab_left (Q, LB), tab_right (E, RB),
    -- refresh (F, Y: No on the question), click (a left click) or next_field (Tab: the title's other box).
    function self.nav(what)
        if not open then return end
        local s=model.state()
        if what=='next_field' then
            if s.field and s.tab==1 then to_field(s,s.field=='id' and 'name' or 'id') end
        elseif what=='click' then
            local thing,arg=under()
            if thing=='field' then to_field(s,arg)
            elseif thing=='row' then model.pick(arg)
            elseif thing=='yes' or thing=='no' then model.press(thing)
            elseif thing then model.press(arg); model.press(thing) end
            if thing then kit.sound(thing=='no' and 'back' or 'select') end
        elseif what=='select' then
            if now()<opened+View.ARM then return end
            typed(s)
            kit.sound('select')
            model.press('select')
        elseif what=='tab_left' or what=='tab_right' then
            kit.sound('tab')
            model.press(what=='tab_left' and 'prev' or 'next')
        elseif what=='refresh' then
            if s.asking then model.press('no') end
        elseif what=='back' then
            kit.sound('back')
            model.press('back')
        elseif what=='up' or what=='down' or what=='left' or what=='right' then
            if s.field and s.tab==1 then typed(s) end -- The title's box keeps its text when the other takes the keys.
            if s.tab==2 and not s.asking then kit.sound('move') end
            model.press(what)
        end
        if not model.is_open() then return finish() end
        hold()
        draw()
    end
    -- The characters tick (each 250 ms): the input back once due; while open, the model's tick each CHECK s (a failed
    -- guard closes it with nothing saved; the name check's answer), then the screen drawn again.
    function self.tick()
        local t=now()
        if back_at and t>=back_at then
            back_at=nil
            if held then kit.input(false,held) end
            held=nil
        end
        if not open then return end
        if kit.off() then return self.close() end
        if t>=check_at then
            check_at=t+View.CHECK
            local why=model.tick()
            if not model.is_open() then return finish(why) end
        end
        hold()
        draw()
    end
    return self
end
return View
