-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story.adam's copy of fight/classes/trainer/talk.lua (Lieutenant Aria's talk, branch aria-talk), cut down for Adam.
-- story/adam/talk/talk.lua: Adam's talk. Lines first, then a choice list. The words are ui/text's adam.talk: each set a
-- list of lines, each line one text (Adam speaks alone). Without a class (o.class() nil) the set none plays, then the
-- list holds End Conversation only. With a class the first talk plays the set first (the framing line) once:
-- o.seen() false, then o.mark(). A later talk opens the list at once: the repeat sets wait for approved lines.
-- The list: Missions (o.missions(): his missions page), Raid bosses (o.raids(): world.raids' page), Squad (o.squad(): the Starfall Squad's ready check) and End
-- Conversation. A refusal (false, why) is said with o.say and the list stays. A voiced line shows for its wave's
-- length plus GAP s. Without its wave it shows LINE s plus PER s a character, at least MIN s. Select or Back skips it.
-- Back on the list ends the talk. ui/talk_box.lua draws view().
local Talk={MIN=2.0,PER=0.055,LINE=0.6,GAP=0.35}
-- o: words() (ui/text's table), class() the class played or nil, seen() whether the framing line was heard, mark()
-- marks it heard, missions() (ok, why), raids() (ok, why), squad() (ok, why), say(f) a notice, now() in s; speak(key,text,secs) (optional)
-- at each line, its key <set>_<number>: his voice, his mouth and his gesture. It returns the wave's seconds, or nil
-- when no wave plays. speak(nil) once none shows.
function Talk.new(o)
    local self={}
    local now=o.now or os.clock
    local speak=o.speak or function() end
    local kind=nil -- The set that plays.
    local lines,at,until_t=nil,0,0 -- The lines playing, the one shown and when it ends.
    local rows,focus=nil,1 -- The list shown, nil while lines play.
    local open=false
    local leave=nil -- Called before a page opens: the box gives the input back first.
    local function T() return o.words().adam.talk end
    local function stop()
        speak(nil)
        open,lines,rows=false,nil,nil
    end
    local function show(i)
        at=i
        local secs=math.max(Talk.MIN,Talk.LINE+#lines[i]*Talk.PER)
        local voiced=speak(('%s_%02d'):format(kind,i),lines[i],secs)
        until_t=now()+(voiced and voiced+Talk.GAP or secs)
    end
    local function list_rows()
        local t=T().rows
        if not o.class() then return {{id='end',text=t.close}} end
        return {{id='missions',text=t.missions},{id='raids',text=o.words().raids.title},
            {id='squad',text=t.squad},{id='end',text=t.close}}
    end
    local function to_list()
        speak(nil)
        rows,focus,lines=list_rows(),1,nil
    end
    local function away(fn)
        if leave then leave() end
        local ok,why=fn()
        if ok==false then
            o.say(function() return why end)
            return to_list()
        end
        stop()
    end
    local function chosen(id)
        if id=='end' then return stop() end
        if id=='missions' then return away(o.missions) end
        if id=='raids' then return away(o.raids) end
        if id=='squad' then
            local ok,why=o.squad()
            if ok==false then o.say(function() return why end) end
            return
        end
    end
    function self.on_leave(f) leave=f end
    function self.is_open() return open end
    -- Starts the talk: false when it is open already.
    function self.start()
        if open then return false end
        open=true
        local set=not o.class() and 'none' or not o.seen() and 'first' or nil
        if set=='first' then o.mark() end
        if not set then to_list() return true end
        kind,lines=set,T()[set]
        show(1)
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
