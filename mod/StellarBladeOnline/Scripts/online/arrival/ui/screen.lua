-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Its input hold and give-back are a copy of online/tour/ui/intro_box.lua's.
-- online/arrival/ui/screen.lua: what lies over the picture of the arrival's movie, on the Uplink kit (ui/kit/kit.lua):
-- two black bars, the black over a cut, the name of the place, the splash and the skip hint. While it is up, no other
-- group of SBO draws (kit.alone): no menu hint, no notice, no partner card. They come back as they should be by then.
-- - bars(true): the bars alone, for one held shot. The game keeps its input.
-- - open(o): the movie's screen. It holds the game's input with the mouse cursor (kit.input), so EVE does not move and
--   SB's pause menu cannot open. The game is not paused. The splash starts at o.splash. It ends by itself at o.last.
--   The movie (movie/movie.lua) brings its own clock and its black and ends it with close(). A skip is told to it, and
--   the screen stays up until then.
-- The skip: the hint shows at the bottom right from HINT s on, with SB's own glyph of the button for Back (Esc, or B on
-- a pad: ui/kit/parts.lua). Back once, or a click on the hint: "Press again to skip". The same again within AGAIN s
-- skips. A first press before HINT shows the hint at once. Enter, A, the arrows and a click elsewhere do nothing.
-- The input comes back BACK s after the end. It is asked for at each tick until the game has it, also after a map
-- change.
-- The screen closes when its groups or the input go to something else (the sanction card, photo mode).
local THEME=require('ui.kit.kit').THEME
local Parts=require('ui.kit.parts')
local Screen={HINT=2,AGAIN=3,TWICE=0.2,BACK=0.15, -- s. TWICE: two presses closer than this are one.
    SPLASH=4, -- s: the splash's length.
    PLACE=3, -- s: how long the name of the place shows.
    WIDE=2.39, -- The picture between the bars, its width by its height.
    GROUPS={black='arrival_black',bars='arrival_bars',place='arrival_place',
        lines='arrival_splash',name='arrival_name',flash='arrival_flash',hint='arrival_hint'}}
local G=Screen.GROUPS
local NAMES={}
for _,name in pairs(G) do NAMES[name]=true end
local FULL={x=0,y=0,w=3840,h=2160,fixed=true}
local BLACK,GOLD={R=0,G=0,B=0,A=1},{R=0.73,G=0.49,B=0.16,A=1}
local LINE_W,LINE_H,LINE_UP=2600,4,130 -- A gold line's full width, its height, its distance from the middle.
local HINT_X,HINT_Y,ZONE_W,ZONE_H=2860,1984,900,100 -- The hint, and the box a click on it counts in.
local function ramp(t,from,to) return math.max(0,math.min(1,(t-from)/(to-from))) end
local function soft(p) return p*p*(3-2*p) end
-- The splash t s after its start, each from 0 to 1: how far the bars are open and the lines drawn, the opacity of the
-- lines, the name and the flash. The bars come back while everything fades. nil once it is over.
function Screen.look(t)
    if t<0 or t>=Screen.SPLASH then return nil end
    local out=1-ramp(t,3.3,4)
    return {open=soft(ramp(t,0,0.5))*soft(out),draw=soft(ramp(t,0.3,1.1)),lines=out,name=soft(ramp(t,0.9,1.5))*out,
        flash=ramp(t,1.5,1.56)*(1-soft(ramp(t,1.56,2.2)))*0.85}
end
-- The opacity of the place's name t s after it came.
function Screen.place(t) return soft(ramp(t,0,0.6))*(1-soft(ramp(t,Screen.PLACE-0.6,Screen.PLACE))) end
-- The height of one bar on a screen of w by h.
function Screen.bar(w,h) return math.max(0,(h-w/Screen.WIDE)/2) end
-- o: kit, words() (ui/text's table), log(line), now() in s.
function Screen.new(o)
    local kit,now,log=o.kit,o.now or os.clock,o.log or function() end
    local self={}
    local P,hint_parts=Parts.new(kit,log,'arrival'),{} -- SB's key hint.
    kit.warm_part(Parts.ASSET.hint)
    local shot=false -- bars(true).
    -- open()'s: {at= its start, what it was given, words=, city=, armed= the first press, hint=, label=, mute=}.
    local run=nil
    local held,back_at=false,nil
    local pressed_at=-math.huge
    kit.add(G.black,FULL,function(b) b.image(-1920,-1080,7680,4320,nil,BLACK) return {} end)
    kit.add(G.bars,FULL,function(b)
        return {top=b.image(-1920,0,7680,0,nil,BLACK),bottom=b.image(-1920,2160,7680,0,nil,BLACK)}
    end)
    kit.add(G.place,FULL,function(b) -- At the left, over the lower bar.
        return {text=b.text(200,1800,'','display',THEME.white,{X=0,Y=1},{shadow={3,3,0,0,0,0.6}})}
    end)
    kit.add(G.lines,FULL,function(b)
        return {b.image(1920,1080-LINE_UP,0,LINE_H,nil,GOLD),b.image(1920,1080+LINE_UP,0,LINE_H,nil,GOLD)}
    end)
    kit.add(G.name,FULL,function(b)
        return {text=b.text(1920,1080,'','splash',THEME.white,{X=0.5,Y=0.5},{shadow={3,3,0,0,0,0.6}})}
    end)
    kit.add(G.flash,FULL,function(b) b.image(-1920,-1080,7680,4320,nil,THEME.white) return {} end)
    kit.add(G.hint,{x=0,y=0,w=3840,h=2160,fixed=true,hit=true},function(b)
        return {zone=b.zone(HINT_X-20,HINT_Y-20,ZONE_W,ZONE_H),own=b.hints(HINT_X,HINT_Y,0,{{'escape',''}})}
    end)
    local function draw_bars(open)
        local v,s=kit.view(G.bars),kit.screen() or {w=3840,h=2160}
        if not v then return s end
        local high=Screen.bar(s.w,s.h)*(1-open)
        v.top.size(7680,high)
        v.bottom.size(7680,high)
        v.bottom.move(-1920,s.h-high)
        return s
    end
    local function draw_splash(look,s)
        if look then -- Before they show: a group shows at its opacity.
            kit.fade(G.lines,look.lines)
            kit.fade(G.name,look.name)
            kit.fade(G.flash,look.flash)
        end
        for _,name in ipairs({G.lines,G.name,G.flash}) do
            kit.show(name,look~=nil)
            if look then kit.move(name,(s.w-3840)/2,(s.h-2160)/2) end
        end
        if not look then return end
        local lines,name=kit.view(G.lines),kit.view(G.name)
        if not (lines and name) then return end
        for i,line in ipairs(lines) do
            line.size(LINE_W*look.draw,LINE_H)
            line.move(1920-LINE_W*look.draw/2,1080+(i==1 and -LINE_UP or LINE_UP))
        end
        name.text.set(run.words.name)
    end
    local function draw_place(t,s)
        local a=run.place and Screen.place(t-run.place) or 0
        kit.fade(G.place,a)
        kit.show(G.place,a>0)
        if a<=0 then return end
        kit.move(G.place,0,s.h-2160)
        local v=kit.view(G.place)
        if v then v.text.set(run.city) end
    end
    local function draw_black(s)
        local a=run.black and run.black() or 0
        kit.fade(G.black,a)
        kit.show(G.black,a>0)
        kit.move(G.black,(s.w-3840)/2,(s.h-2160)/2)
    end
    -- On a new label, and at each tick (a part that went is made again).
    local function draw_hint(s,again)
        local v,w=kit.view(G.hint),run.words
        local label=run.hint and not run.mute and (run.armed and w.again or w.skip) or nil
        if not v or (label==run.label and not again) then return end
        run.label=label
        kit.move(G.hint,s.w-3840,s.h-2160)
        P.sync(hint_parts,G.hint,{label and Parts.hint(HINT_X,HINT_Y,label,'Negative') or false},1)
        local game=kit.alive(hint_parts[1]) -- Without SB's part the kit's own Esc shows.
        v.own[1].set(label and not game and label or '')
        v.own.icons[1].show(label~=nil and not game)
    end
    -- One frame of what is up. again: from the tick.
    local function draw(again)
        local t=run and run.clock()
        local look=run and run.splash and Screen.look(t-run.splash) or nil
        local s=draw_bars(look and look.open or 0)
        draw_splash(look,s)
        if not run then return end
        draw_place(t,s)
        draw_black(s)
        run.hint=run.hint or t>=Screen.HINT
        if run.armed and now()-run.armed>Screen.AGAIN then run.armed=nil end
        draw_hint(s,again)
    end
    local function hide()
        for _,name in pairs(G) do kit.show(name,false) end
        for i,rec in pairs(hint_parts) do kit.drop(rec) hint_parts[i]=nil end
        kit.alone(nil)
    end
    -- The movie's screen down, the input back BACK s later, or at once. why: 'skip', 'end' or 'lost'.
    local function finish(why,at_once)
        local was=run
        run,shot=nil,false
        back_at=not at_once and now()+Screen.BACK or nil
        if at_once and held then kit.input(false,G.hint) held=false end
        hide()
        log('screen: '..why)
        if was.done then was.done(why) end
    end
    function self.is_open() return run~=nil end
    -- The bars alone (a held shot), or off again. Nothing while the movie's screen is up.
    function self.bars(on)
        if run or on==shot then return end
        shot=on
        if not on then return hide() end
        kit.alone(NAMES)
        kit.show(G.bars,true)
        draw()
    end
    -- p: splash and place, the seconds they start at, or nil; last, the second it ends at, or nil; done(why) after its
    -- end. The movie's: clock() its second in place of the time since now, black() the black over the picture from 0
    -- to 1, skip() in place of the end by the skip. True once it is up with the input held; nil and why.
    function self.open(p)
        if run then return nil,'the screen is open already' end
        if kit.off() or not kit.view(G.hint) then return nil,'the UI is not up' end
        kit.input(true,G.hint,true,true)
        if not kit.holding(G.hint) then return nil,'the input was not given' end
        held,back_at,pressed_at,shot=true,nil,-math.huge,false
        local at,words=now(),o.words()
        run={splash=p.splash,place=p.place,last=p.last or math.huge,done=p.done,black=p.black,skip=p.skip,
            clock=p.clock or function() return now()-at end,words=words.arrival,city=words.weather.regions.xion}
        kit.alone(NAMES)
        kit.show(G.bars,true)
        kit.show(G.hint,true)
        draw()
        return true
    end
    -- The movie's end came early: no more skip and no hint, what is left is its black.
    function self.mute()
        if not run then return end
        run.mute=true
        draw()
    end
    -- The movie is over.
    function self.close() if run then finish('end') end end
    -- sbo off, sbo ui reset, a map change: down now, the input back at once.
    function self.stop()
        if run then return finish('stopped',true) end
        self.bars(false)
        back_at=nil
        if held then kit.input(false,G.hint) held=false end
    end
    local function press()
        local t=now()
        local again=t-pressed_at<Screen.TWICE
        pressed_at=t
        if again then return end
        if run.armed and t-run.armed<=Screen.AGAIN then
            kit.sound('select')
            if run.skip then return run.skip() end
            return finish('skip')
        end
        kit.sound('move')
        run.armed,run.hint=t,true
        draw()
    end
    -- A key, a pad button or a mouse button, as main/keys.lua and main/input.lua give them. mouse: the right button.
    function self.nav(word,mouse)
        if not run or run.mute or mouse then return end
        if word=='back' then return press() end
        if word~='click' or not run.hint then return end
        local v=kit.view(G.hint)
        if v and v.zone.hovered() then press() end
    end
    -- Each frame while something is up.
    function self.frame()
        if not (run or shot) then return end
        draw()
        if run and run.clock()>=run.last then finish('end') end
    end
    -- Every 250 ms: the guard and the input back once due.
    function self.tick()
        if run and (kit.off() or not kit.view(G.hint) or not kit.holding(G.hint)) then finish('lost') end
        if run or shot then draw(true) end
        if back_at and now()>=back_at then back_at=nil end
        -- Asked at each tick: the kit gives nothing back with no player controller (a map change).
        if held and not (back_at or run) then
            kit.input(false,G.hint)
            held=kit.holding(G.hint)
        end
    end
    return self
end
return Screen
