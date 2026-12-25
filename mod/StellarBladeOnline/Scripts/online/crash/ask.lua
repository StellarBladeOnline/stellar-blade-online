-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The crash reports' question at the title, on the Uplink kit (ui/kit/kit.lua). It shows once a Lua load while
-- crash_reports=ask, after the first-launch guide and before the coop saves' question, which waits for it (waiting).
-- Two choices: Don't send (the cursor starts there; Esc and B are the same) writes crash_reports=off, Send crash
-- reports writes on, as one line of sbo-settings.txt. Any other end (60 s with no key, the title left, sbo ui reset,
-- the focus watchdog, sbo off) writes nothing: the setting stays ask and the next Lua load asks again. The watchdog
-- before any key was pressed: it shows again 5 s later, three times in all. This is all Lua does. The
-- native part reads the line itself, makes the report and sends it (online/crash/report.h, glue/crash.h).
-- The panel, the keys, the click and the 1 s before a choice counts are online.crash's copy of the coop saves'
-- question (online/saves/saves.lua, December 2026): online.saves owns its own; a fix there does not reach it.
local T=require('ui.text')
local Chat=require('core.line')
local SF=require('core.settings_file')
local Ask={}
-- Seconds before the game's input comes back; 250 ms ticks with no key; seconds before it takes a choice.
local BACK,IDLE,ARM=0.15,240,1
local AGAIN,SHOWS=5,3 -- Seconds before it shows again after a close from outside with no key pressed; shows at most.
Ask.WIDE,Ask.BODY=74,10 -- Columns a body row (18 layout units each, as the feed's); body rows.
local ROWS={'no','yes'}
-- o: {kit=ui.kit.kit's, link=, settings= (main.lua's, changed in place: crash_reports), theme=ui.THEME, words=function()
-- -> the player's words, say=function(text,en) (a notice, en: the same in English), log=function(line),
-- wait=function() -> true while the guide is open or still to open, busy=function() -> true while another of our
-- screens is open}.
function Ask.new(o)
    local kit,link,settings,log=o.kit,o.link,o.settings,o.log
    local self={}
    local open,cursor,back_at,ready_at,idle=false,1,nil,0,0
    local asked,stopped=false,false -- asked: shown in this Lua load, not to be shown again.
    local shows,again_at,touched=0,0,false -- touched: a key was pressed on it.
    -- Over the whole screen, scaled from its centre; the shade reaches past any screen, ui_scale 75 included.
    kit.add('crash',{x=0,y=0,w=3840,h=2160,hit=true,pivot={X=0.5,Y=0.5}},function(b)
        b.shade(-1920,-1080,7680,4320,o.theme.shade)
        b.panel(1170,620,1500,920)
        local v={title=b.text(1218,656,'','title'),body={},rows={}}
        for i=1,Ask.BODY do v.body[i]=b.text(1218,740+(i-1)*46,'','body') end
        for i=1,#ROWS do v.rows[i]=b.row(1194,1230+(i-1)*76,1452) end
        v.hints=b.hints(1218,1430,400,{{'move',''},{'enter',''},{'escape',''}})
        return v
    end)
    local function draw()
        local v=open and kit.view('crash')
        if not v then return end
        local w,rows=o.words(),{}
        for _,line in ipairs(w.crash.lines) do
            for _,row in ipairs(Chat.wrap(line,Ask.WIDE)) do rows[#rows+1]=row end
        end
        v.title.set(w.crash.title)
        for i,t in ipairs(v.body) do t.set(rows[i] or '') end
        for i,r in ipairs(v.rows) do r.set(w.crash[ROWS[i]],'',i==cursor and 'focus' or 'normal') end
        v.hints[1].set(w.hint.move)
        v.hints[2].set(w.hint.select)
        v.hints[3].set(w.crash.no)
    end
    local function due() return settings.crash_reports=='ask' and not (asked or stopped) end
    local function shut()
        if not open then return end
        open=false
        kit.show('crash',false,os.clock())
        kit.sound('close')
        back_at=os.clock()+BACK
    end
    -- sbo ui reset and the focus watchdog: closed with nothing written. SB's title menu takes the focus as it comes up,
    -- about 2 s after its map: a question no key was pressed on shows again.
    function self.close()
        if not open then return end
        shut()
        if not touched and shows<SHOWS then asked,again_at=false,os.clock()+AGAIN end
    end
    local function answer(id)
        local value=id=='yes' and 'on' or 'off'
        local file,new,why=link.settings_text(),nil,'sbo-settings.txt cannot be read'
        if file then new,why=SF.set(file,'crash_reports',value) end
        local saved=new~=nil
        if saved then saved,why=link.write_settings(new) end
        if saved then settings.crash_reports=value
        else o.say(o.words().not_saved:format(tostring(why)),T.en.not_saved:format(tostring(why))) end
        log('crash reports: crash_reports='..value..(saved and ' saved in sbo-settings.txt'
            or ' not saved: '..tostring(why)))
        shut()
    end
    function self.is_open() return open end
    -- Open or still to open: the coop saves' question waits meanwhile.
    function self.waiting() return open or due() end
    -- Each 250 ms: whether a save is loaded (world) and whether the title screen shows (title), as the coop saves'
    -- question takes them.
    function self.slow(world,title)
        if stopped then return end
        if not (open or back_at) then kit.input(false,'crash') end -- Still due (no player controller at the close).
        if open then
            idle=idle+1
            if world or not title or kit.off() then shut()
            elseif idle>=IDLE then
                log('crash reports: no key in 60 s: asked again at the next start')
                shut()
            end
        elseif title and not world and due() and os.clock()>=again_at and kit.whole() and not o.wait()
            and not o.busy() then
            asked,open,cursor,back_at,idle,ready_at=true,true,1,nil,0,os.clock()+ARM
            shows,touched=shows+1,false
            kit.show('crash',true,os.clock())
            kit.input(true,'crash')
            kit.sound('open')
        end
        draw() -- The kit may have built its root again meanwhile: on change only.
    end
    -- A navigation key while open: 'up', 'down', 'select', 'back' (Esc, B: Don't send) or 'click' (the left mouse
    -- button: the choice under the mouse, if any). select and click from ARM after it showed.
    function self.nav(what)
        if not open or kit.off() then return end -- Unseen: the next slow closes it.
        if (what=='select' or what=='click') and os.clock()<ready_at then return end
        idle,touched=0,true
        if what=='click' then
            local v=kit.view('crash')
            for i,r in ipairs(v and v.rows or {}) do
                if r.hovered() then
                    kit.sound('select')
                    return answer(ROWS[i])
                end
            end
        elseif what=='up' or what=='down' then
            cursor=#ROWS+1-cursor -- Two rows.
            kit.sound('move')
            draw()
        elseif what=='select' then
            kit.sound('select')
            answer(ROWS[cursor])
        elseif what=='back' then
            kit.sound('back')
            answer('no')
        end
    end
    -- Each frame: the game's input back, once due.
    function self.tick(now)
        if back_at and now>=back_at then
            back_at=nil
            kit.input(false,'crash')
        end
    end
    -- sbo off: nothing more (kit.stop gives the game its input back).
    function self.stop() stopped,open,back_at=true,false,nil end
    -- This question in front of the coop saves' (with the guide before it), for main.lua, which routes one object's
    -- keys, pad events, clicks, ticks, slows, closes and stops: a key goes here while this one is open, else on.
    -- online.crash's copy of ui/kit/guide.lua's Guide:front.
    function self.front(next)
        return {is_open=function() return open or next.is_open() end,
            nav=function(what) if open then return self.nav(what) end return next.nav(what) end,
            tick=function(now) self.tick(now); next.tick(now) end,
            slow=function(world,title) self.slow(world,title); next.slow(world,title) end,
            close=function(keep) self.close(); next.close(keep) end,
            stop=function() self.stop(); next.stop() end}
    end
    return self
end
return Ask
