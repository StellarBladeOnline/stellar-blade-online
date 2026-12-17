-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online.tour's copy of story/adam/talk/talk.lua (Adam's talk), cut to Lily's intro.
-- online/tour/intro/intro.lua: Lily's intro (LILY-02, LILY-04). Her lines in four beats (ui/text's tour.intro.lines),
-- the last one with the choice under it: Show me around or Later. The choice's answer line plays. Then the intro
-- ends: o.done() marks it seen. Show me around also starts the guide (o.tour()). Later leaves the guide on her page.
-- It cannot be skipped (Q11): Back does nothing and a line waits for Select (A, Enter or a left click, Q13). stop()
-- closes it without marking it seen, so it plays again at the next arrival. ui/intro_box.lua draws view().
local Intro={}
-- o: words() (ui/text's table), tour() starts the guide, done() marks the intro seen, voice(key) (optional) plays the
-- wave of the line that shows (voice/voice.lua's keys: intro_NN, answer_<answer>), voice(nil) stops it.
function Intro.new(o)
    local self={}
    local open,at,focus,answer=false,1,1,nil -- The line shown, the row focused, the answer chosen ('tour' or 'later').
    local function I() return o.words().tour.intro end
    local voice=o.voice or function() end
    local function choosing() return open and not answer and at==#I().lines end
    function self.is_open() return open end
    -- Starts the intro: false when it is open already.
    function self.start()
        if open then return false end
        open,at,focus,answer=true,1,1,nil
        voice('intro_01')
        return true
    end
    function self.stop() if open then voice(nil) end open=false end
    -- select (A, Enter, a click on a row), next (a click outside the rows: the next line, never a row), up, down,
    -- point(i) (the mouse on row i). back does nothing.
    function self.nav(word,i)
        if not open then return end
        if choosing() then
            if word=='point' then if i==1 or i==2 then focus=i end
            elseif word=='up' or word=='down' then focus=3-focus
            elseif word=='select' then answer=focus==1 and 'tour' or 'later'; voice('answer_'..answer) end
            return
        end
        if word~='select' and word~='next' then return end
        if not answer then at=at+1; voice(('intro_%02d'):format(at)) return end
        open=false
        voice(nil)
        o.done()
        if answer=='tour' then o.tour() end
    end
    -- What the box shows: {text, rows={2 texts} and focus under the last line}, or nil.
    function self.view()
        if not open then return nil end
        local t=I()
        if answer then return {text=t.answers[answer]} end
        if at<#t.lines then return {text=t.lines[at]} end
        return {text=t.lines[at],rows={t.rows.tour,t.rows.later},focus=focus}
    end
    return self
end
return Intro
