-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world.raids' copy of story/adam/talk/talk.lua (Adam's talk), cut down for Nova.
-- world/raids/nova/talk.lua: Nova's talk at the raid kiosk. The words are ui/text's nova.talk, each line one text (Nova
-- speaks alone). The first talk (o.met() false) plays the set first and marks Nova met at once (o.mark(): the
-- Wasteland unlock event is done). A return visit plays one line of the set back, picked by o.random(n). Then the
-- list: Find a party (o.party(): the party finder) and Not now (the set later, then the talk ends). A refusal
-- (false, why) is said with o.say and the list stays. Nova has no voice (subtitles only): a line shows LINE s plus
-- PER s a character, at least MIN s. Select or Back skips it. Back on the list ends the talk. ui/talk_box.lua draws
-- view().
local Talk={MIN=2.0,PER=0.055,LINE=0.6}
-- o: words() (ui/text's table), met() whether Nova was met, mark() marks her met, party() (ok, why), say(f) a notice,
-- now() in s, random(n) a number from 1 to n.
function Talk.new(o)
    local self={}
    local now,random=o.now or os.clock,o.random or math.random
    local lines,at,until_t=nil,0,0 -- The lines playing, the one shown and when it ends.
    local rows,focus=nil,1 -- The list shown, nil while lines play.
    local open,ending=false,false -- ending: the lines playing are the last ones (Not now).
    local leave=nil -- Called before a screen opens: the box gives the input back first.
    local function T() return o.words().nova.talk end
    local function stop() open,lines,rows,ending=false,nil,nil,false end
    local function show(i)
        at=i
        until_t=now()+math.max(Talk.MIN,Talk.LINE+#lines[i]*Talk.PER)
    end
    local function play(list,last)
        lines,rows,ending=list,nil,last
        show(1)
    end
    local function to_list()
        local t=T().rows
        rows,focus,lines={{id='party',text=t.party},{id='later',text=t.later}},1,nil
    end
    local function chosen(id)
        if id=='later' then return play(T().later,true) end
        if leave then leave() end
        local ok,why=o.party()
        if ok==false then
            o.say(function() return why end)
            return to_list()
        end
        stop()
    end
    function self.on_leave(f) leave=f end
    function self.is_open() return open end
    -- Starts the talk: false when it is open already.
    function self.start()
        if open then return false end
        open=true
        if o.met() then
            local back=T().back
            play({back[random(#back)]},false)
        else
            o.mark()
            play(T().first,false)
        end
        return true
    end
    -- Closed at once: a fight, a cutscene, EVE down, sbo off, the view gone.
    function self.stop() stop() end
    -- up, down, select (Enter, pad A, a click on the focused row), back (Esc, pad B), point(i) (the mouse).
    function self.nav(word,i)
        if not open then return end
        if lines then
            if word=='select' or word=='back' then
                if at<#lines then return show(at+1) end
                if ending then return stop() end
                return to_list()
            end
            return
        end
        if word=='point' then if rows[i] then focus=i end return end
        if word=='up' then focus=focus>1 and focus-1 or #rows
        elseif word=='down' then focus=focus<#rows and focus+1 or 1
        elseif word=='back' then return stop()
        elseif word=='select' then return chosen(rows[focus].id) end
    end
    -- Each tick: a line whose time is up gives way to the next.
    function self.tick()
        if open and lines and now()>=until_t then self.nav('select') end
    end
    -- What the box shows: {text} of the line, or {rows={texts}, focus}, or nil.
    function self.view()
        if not open then return nil end
        if lines then return {text=lines[at]} end
        local texts={}
        for k,r in ipairs(rows) do texts[k]=r.text end
        return {rows=texts,focus=focus}
    end
    return self
end
return Talk
