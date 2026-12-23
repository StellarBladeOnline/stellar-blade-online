-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/talk_box.lua: Lieutenant Aria's talk (trainer/talk.lua) drawn with ui/kit parts where SB draws
-- Roxanne's: the speaker and the line low in the middle, as SB's subtitles; the choice list's rows lower right of the
-- middle, as SB's choice list (Schizo's screenshot, 15 December). Kit group GROUP. Open, the box holds the game's input
-- with the mouse cursor (pad and keyboard move and pick; the mouse points and clicks). The game is not paused: Coop and
-- Online never wait on it. The input comes back BACK s after the talk closed, at once before it opens her screen or the
-- class tree screen (an SBO screen does not open while another one holds the input). It closes in a fight,
-- in a cutscene or with EVE down, when its view goes and on stop() (sbo off). Its key hints are SB's hint parts at SB's
-- place, bottom right (ui/kit/parts.lua): they show the glyphs of the device used last, pad or keyboard.
local THEME=require('ui.kit.kit').THEME
local Parts=require('ui.kit.parts')
local Box={GROUP='aria_talk',BACK=0.15,HOVER=0.05,ROWS=4,
    LINE_Y=1880,WHO_Y=1820,LIST_X=1770,LIST_Y=1640,ROW_W=900,ROW_STEP=80,
    HINT_LAST=3300,HINT_Y=1990,HINT_STEP=370} -- The hint row as the class tree's: the last hint at HINT_LAST.
-- The key hints' resource actions in SB's hint widget (as fight/classes/ui/tree/view.lua's): move, select, back.
local ACTIONS={move={'UI_DPad_Up','UI_DPad_Down'},select={'Positive'},back={'Negative'}}
-- o: kit, talk (trainer/talk.lua's), words() (ui/text's table), log(line), now() in s, fighting(), away().
function Box.new(o)
    local kit,talk=o.kit,o.talk
    local now,log=o.now or os.clock,o.log or function() end
    local self={}
    local back_at,hover_at=nil,0
    local hover=false -- The row under the mouse at the last look; false: not looked yet since the box showed.
    local P,hint_parts=Parts.new(kit,log,'aria talk'),{} -- SB's key hints, by slot.
    kit.warm_part(Parts.ASSET.hint)
    local function drop_hints()
        for _,rec in pairs(hint_parts) do kit.drop(rec) end
        hint_parts={}
    end
    kit.add(Box.GROUP,{x=0,y=0,w=3840,h=2160,hit=true,fixed=true},function(b)
        local v={rows={}}
        b.image(-1920,1500,7680,660,'shade_bottom') -- SB's subtitle shade: the line reads over a bright picture.
        v.who=b.text(1920,Box.WHO_Y,'','name',THEME.teal,{X=0.5,Y=0})
        v.line=b.text(1920,Box.LINE_Y,'','body',THEME.white,{X=0.5,Y=0},{wrap=2400,shadow={2,2,0,0,0,0.8}})
        for i=1,Box.ROWS do v.rows[i]=b.row(Box.LIST_X,Box.LIST_Y+(i-1)*Box.ROW_STEP,Box.ROW_W,0) end
        return v
    end)
    local function release()
        back_at=now()+Box.BACK
    end
    local function draw()
        local v,s=kit.view(Box.GROUP),talk.view()
        if not (v and s) then return end
        local w=o.words().classes.trainer.talk
        v.who.set(s.who and w.who[s.who] or '')
        v.line.set(s.text or '')
        for i=1,Box.ROWS do
            local t=s.rows and s.rows[i]
            v.rows[i].set(t or '','',t and (i==s.focus and 'focus' or 'normal') or 'normal')
        end
        -- Move only while the choice list shows; Select (the next line or the focused row) and Back always.
        local h=o.words().hint
        local keys=s.rows and s.rows[1] and {'move','select','back'} or {'select','back'}
        local specs={}
        for i,k in ipairs(keys) do
            specs[i]=Parts.hint(Box.HINT_LAST-(#keys-i)*Box.HINT_STEP,Box.HINT_Y,h[k],ACTIONS[k][1],ACTIONS[k][2])
        end
        P.sync(hint_parts,Box.GROUP,specs,3)
    end
    local shown=false
    talk.on_leave(function()
        if shown then shown=false; kit.show(Box.GROUP,false); drop_hints() end
        back_at=nil
        kit.input(false,Box.GROUP)
    end)
    -- The talk's state onto the screen: shown and the input held while it is open, hidden and given back otherwise.
    local function sync()
        local on=talk.is_open()
        if on and not shown then
            if kit.off() or not kit.view(Box.GROUP) then talk.stop() return log('aria talk: no view') end
            shown,back_at,hover=true,nil,false
            kit.show(Box.GROUP,true)
            kit.input(true,Box.GROUP,true,true)
            kit.sound('open')
        elseif not on and shown then
            shown=false
            kit.show(Box.GROUP,false)
            drop_hints()
            release()
        end
        if shown then draw() end
    end
    function self.is_open() return shown end
    function self.close() talk.stop(); sync() end
    -- sbo off: closed, the input back at once.
    function self.stop()
        talk.stop(); sync()
        back_at=nil
        kit.input(false,Box.GROUP)
    end
    -- up, down, left, right, select, back or click (a left click: the row under the mouse, then Select).
    function self.nav(word)
        if not shown then return end
        if word=='click' then
            local v=kit.view(Box.GROUP)
            for i=1,Box.ROWS do
                if v and v.rows[i].hovered() then talk.nav('point',i) talk.nav('select') kit.sound('select') return sync() end
            end
            word='select' -- A click outside the rows skips the line.
        end
        if word=='left' or word=='right' or word=='tab_left' or word=='tab_right' then return end
        kit.sound(word=='back' and 'back' or word=='select' and 'select' or 'move')
        talk.nav(word)
        sync()
    end
    -- The classes tick (250 ms): the input back once due; the guards; the line's time; the screen drawn.
    function self.tick()
        if back_at and now()>=back_at then back_at=nil end
        -- Asked at each tick, as ui/kit/hub.lua does: with no player controller (a map change) the kit gives nothing
        -- back.
        if not (talk.is_open() or shown or back_at) then kit.input(false,Box.GROUP) end
        if talk.is_open() then
            if kit.off() or (shown and not kit.view(Box.GROUP)) then talk.stop() log('aria talk: closed: its view went')
            elseif o.fighting() then talk.stop() log('aria talk: closed: a fight')
            elseif o.away() then talk.stop() log('aria talk: closed: a cutscene or EVE down')
            else talk.tick() end
        end
        sync()
        -- The host's join question (online/session/join.lua) took the input over the box, then gave it to the game.
        if shown and not kit.holding() then kit.input(true,Box.GROUP,true,true) end
    end
    -- Each frame: every HOVER s, a row the mouse moved onto takes the focus. A mouse at rest on a row leaves the focus
    -- where the D-pad or the arrows put it (Schizo, 18 December: the D-pad could not move through her rows).
    function self.frame()
        if not shown or now()<hover_at then return end
        hover_at=now()+Box.HOVER
        local v,s=kit.view(Box.GROUP),talk.view()
        if not (v and s and s.rows) then return end
        local slot=nil
        for i=1,#s.rows do if v.rows[i].hovered() then slot=i break end end
        local moved=hover~=false and slot~=hover
        hover=slot
        if moved and slot and s.focus~=slot then talk.nav('point',slot) draw() end
    end
    return self
end
return Box
