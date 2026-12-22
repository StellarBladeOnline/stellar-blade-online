-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online.tour's copy of story/adam/ui/talk_box.lua (Adam's talk box), cut to Lily's intro.
-- online/tour/ui/intro_box.lua: Lily's intro (intro/intro.lua) drawn with ui/kit parts as SB's subtitles: her name and
-- the line low in the middle, the two choice rows lower right of the middle. Kit group GROUP. Open, the box holds the
-- game's input with the mouse cursor (kit.input: UI-only input mode), so EVE does not move and the camera does not
-- turn; pad and keyboard move and pick, the mouse clicks. The game is not paused: Coop and Online never wait on it.
-- A press, the menu key and View held do nothing while a camera pan plays (o.busy, intro/pan.lua's). The input comes
-- back BACK s after the intro closed. It closes when its view goes and on stop() (sbo off).
local THEME=require('ui.kit.kit').THEME
local Box={GROUP='tour_intro',BACK=0.15,ROWS=2,
    LINE_Y=1880,WHO_Y=1820,LIST_X=1770,LIST_Y=1640,ROW_W=900,ROW_STEP=80}
-- o: kit, intro (intro/intro.lua's), words() (ui/text's table), log(line), now() in s, busy() (optional).
function Box.new(o)
    local kit,intro=o.kit,o.intro
    local now,log,busy=o.now or os.clock,o.log or function() end,o.busy or function() return false end
    local self={}
    local held,back_at,shown=false,nil,false
    kit.add(Box.GROUP,{x=0,y=0,w=3840,h=2160,hit=true,fixed=true},function(b)
        local v={rows={}}
        v.who=b.text(1920,Box.WHO_Y,'','name',THEME.teal,{X=0.5,Y=0})
        v.line=b.text(1920,Box.LINE_Y,'','body',THEME.white,{X=0.5,Y=0},{wrap=2400,shadow={2,2,0,0,0,0.8}})
        for i=1,Box.ROWS do v.rows[i]=b.row(Box.LIST_X,Box.LIST_Y+(i-1)*Box.ROW_STEP,Box.ROW_W,0) end
        return v
    end)
    local function draw()
        local v,s=kit.view(Box.GROUP),intro.view()
        if not (v and s) then return end
        v.who.set(o.words().tour.lily)
        v.line.set(s.text or '')
        for i=1,Box.ROWS do
            local t=s.rows and s.rows[i]
            v.rows[i].set(t or '','',t and (i==s.focus and 'focus' or 'normal') or 'normal')
        end
    end
    -- The intro's state onto the screen: shown and the input held while it is open, hidden and given back otherwise.
    local function sync()
        local on=intro.is_open()
        if on and not shown then
            if kit.off() or not kit.view(Box.GROUP) then intro.stop() return log('lily intro: no view') end
            shown,back_at=true,nil
            kit.show(Box.GROUP,true)
            if not held then kit.input(true,Box.GROUP,true,true) end
            held=true
            kit.sound('open')
        elseif not on and shown then
            shown=false
            kit.show(Box.GROUP,false)
            back_at=now()+Box.BACK
        end
        if shown then draw() end
    end
    function self.is_open() return shown end
    function self.close()
        if busy() then return end
        intro.stop(); sync()
    end
    -- sbo off: closed, the input back at once.
    function self.stop()
        intro.stop(); sync()
        back_at=nil
        if held then kit.input(false,Box.GROUP) end
        held=false
    end
    -- up, down, left, right, select, back or click (a left click: the row under the mouse, else the next line).
    function self.nav(word)
        if not shown or busy() then return end
        if word=='click' then
            local v=kit.view(Box.GROUP)
            for i=1,Box.ROWS do
                if v and v.rows[i].hovered() then
                    intro.nav('point',i) intro.nav('select') kit.sound('select')
                    return sync()
                end
            end
            word='next'
        end
        if word=='left' or word=='right' or word=='back' then return end
        kit.sound((word=='select' or word=='next') and 'select' or 'move')
        intro.nav(word)
        sync()
    end
    -- Every 250 ms: the input back once due; the guard; the screen drawn.
    function self.tick()
        if back_at and now()>=back_at and not busy() then back_at=nil end
        -- Asked at each tick, as ui/kit/hub.lua does: the kit gives nothing back with no player controller (a map change).
        if not (back_at or shown or intro.is_open()) then kit.input(false,Box.GROUP) held=false end
        if intro.is_open() and (kit.off() or (shown and not kit.view(Box.GROUP))) then
            intro.stop() log('lily intro: closed: its view went')
        end
        if shown then intro.tick() end
        sync()
    end
    return self
end
return Box
