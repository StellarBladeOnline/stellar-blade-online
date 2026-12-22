-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/trainer/talk.lua: Lieutenant Aria's talk, in the shape of Roxanne's in SB (Schizo, 15 December): a
-- short back and forth (a start set), then a choice list (Change class, Class tree, Respec, End Conversation), the
-- answer to the pick, then a short back and forth at the end (an end set) before the talk closes. The words are
-- ui/text's classes.trainer.talk: each set a list of lines {who, text}, who 'aria' or 'eve'. One set of a kind is
-- picked at random. The start set: first (no talk saved yet), none (no class), changed (the class is not the one of
-- the last talk) or common. Change class opens her class screen, Class tree the tree: the talk waits hidden
-- (waiting()) until wiring.lua calls back() once that page or screen closed, then plays changed_ok (the class changed
-- meanwhile; its first line is changed_to's line of the class picked, wave SBO_Aria_changed_to_<class>_<who>_VO) or
-- kept, then the end set. Respec asks in the list (Yes, No); Yes runs the respec, then done and the end
-- set. A line plays its voice (o.voice: trainer/voice.lua, the wave SBO_Aria_<kind>_<set>_<line>_<who>_VO of
-- zSBO_AriaVoice_P) and shows for the wave's length plus GAP s. Without its wave it shows LINE s plus PER s a
-- character, at least MIN s. Select or Back skips it and cuts its voice. Back on the list is End Conversation.
-- Online (Schizo, 17 December): the first talk is first_online. The first class picked with her (none before) plays
-- changed_ok, then handoff in place of the end set, and calls o.handoff() once. EVE's lines play only when the
-- character is EVE. In Online another character gets the <kind>_solo sets where they exist, Aria alone; the new sets
-- are Online only (decision 1), so coop keeps its sets without EVE's lines. ui/talk_box.lua draws view().
local Talk={MIN=2.0,PER=0.055,LINE=0.6,GAP=0.35}
-- o: words() (ui/text's table), state() the class played or nil, price() the respec's price or nil, respec() (ok,
-- why), page() opens the class screen (ok, why), tree() opens the class tree screen (ok, why), store {load(), save(text)}
-- (the class of the last talk, 'none' for none; nothing saved before the first talk), say(f) a notice, now() in s,
-- rand(n) 1..n, voice (optional) {play(name) the wave's seconds or nil, stop()}; online() (optional) true on the Online
-- save; gesture(wave,secs) (optional: trainer/gestures.lua's line) at each line, gesture(nil) once none shows;
-- eve() (optional, absent: true) whether the player is EVE: never in Online; handoff() (optional) called once at the
-- first pick in Online.
function Talk.new(o)
    local self={}
    local now,rand=o.now or os.clock,o.rand or math.random
    local lines,at,until_t=nil,0,0 -- The lines playing, the one shown and when it ends.
    local after=nil -- What runs once the lines are over: 'list' or 'close'.
    local rows,focus=nil,1 -- The list shown, nil while lines play.
    local wait=nil -- 'page' or 'tree' while that is open, with the class at its open.
    local was=nil
    local open=false
    local function T() return o.words().classes.trainer end
    local function online() return o.online~=nil and o.online()==true end
    local function eve() return o.eve==nil or o.eve() end
    -- The kind played: in Online its _solo sets for a character who is not EVE, where there are some.
    local function solo(kind)
        if online() and not eve() and T().talk[kind..'_solo'] then return kind..'_solo' end
        return kind
    end
    -- Set s of kind: its lines {who, text, wave name}, EVE's only when the character is EVE. A line keeps its number
    -- in the set, so its wave name stays.
    local function set(kind,s)
        kind=solo(kind)
        local out={}
        for i,l in ipairs(T().talk[kind][s]) do
            if l[1]~='eve' or eve() then
                out[#out+1]={l[1],l[2],('SBO_Aria_%s_%02d_%02d_%s_VO'):format(kind,s,i,l[1])}
            end
        end
        return out
    end
    local function pick(kind) return set(kind,rand(#T().talk[solo(kind)])) end
    local function hush() if o.voice then o.voice.stop() end end
    local gesture=o.gesture or function() end
    local function stop()
        hush()
        gesture(nil)
        open,lines,rows,after,wait=false,nil,nil,nil,nil
    end
    local function show(i)
        at=i
        local l=lines[i]
        hush()
        local secs=o.voice and o.voice.play(l[3])
        secs=secs and secs+Talk.GAP or math.max(Talk.MIN,Talk.LINE+#l[2]*Talk.PER)
        until_t=now()+secs
        gesture(l[3],secs)
    end
    local function play(list,next_)
        lines,rows,after=list,nil,next_
        show(1)
    end
    local function ending()
        local s=o.state()
        local list={}
        for _,l in ipairs(pick(s and 'end' or 'end_none')) do list[#list+1]=l end
        return list
    end
    -- Lines then the end set: one list, so the talk ends once.
    local function then_end(first)
        local list={}
        for _,l in ipairs(first or {}) do list[#list+1]=l end
        for _,l in ipairs(ending()) do list[#list+1]=l end
        play(list,'close')
    end
    local list_rows
    local function to_list()
        gesture(nil)
        rows,focus,lines=list_rows(),1,nil
    end
    local function main_rows()
        local t=T().talk
        local class=o.state()
        local r={{id='class',text=class and t.rows.class or t.rows.pick}} -- No class yet: a first pick.
        if class then
            r[#r+1]={id='tree',text=t.rows.tree}
            r[#r+1]={id='respec',text=t.rows.respec}
        end
        r[#r+1]={id='end',text=t.rows.close}
        return r
    end
    local asking=false -- The respec's Yes / No shown.
    list_rows=function()
        if not asking then return main_rows() end
        local t=T().talk
        return {{id='yes',text=t.rows.yes},{id='no',text=t.rows.no}}
    end
    local leave=nil -- Called before her class screen or the tree opens: the box gives the input back first.
    function self.on_leave(f) leave=f end
    local function away(kind,fn)
        if leave then leave() end
        local ok,why=fn()
        if ok==false then
            o.say(function() return why end)
            return to_list()
        end
        wait,was,rows,lines=kind,o.state(),nil,nil
    end
    local function chosen(id)
        if id=='end' then return then_end() end
        if id=='class' then return away('page',o.page) end
        if id=='tree' then return away('tree',o.tree) end
        if id=='respec' then
            if not o.price() then return play(set('respec_nothing',1),'list') end
            asking=true
            return play(set('respec_ask',1),'list')
        end
        if id=='no' then asking=false return to_list() end
        if id=='yes' then
            asking=false
            local ok,why=o.respec()
            if not ok then
                if why then o.say(function() return why end) end -- None: the SBO server's answer follows.
                return to_list()
            end
            return then_end(set('respec_done',1))
        end
    end
    function self.is_open() return open and wait==nil end
    function self.waiting() return open and wait or nil end
    -- Starts the talk: false when it is open already.
    function self.start()
        if open then return false end
        local kept=o.store.load()
        local s=o.state()
        local kind=(kept==nil or kept=='') and (online() and 'first_online' or 'first') or not s and 'none'
            or kept~=s and 'changed' or 'common'
        o.store.save(s or 'none')
        open,asking=true,false
        play(pick(kind),'list')
        return true
    end
    -- The page or the screen the talk opened closed.
    function self.back()
        if not (open and wait) then return end
        local s=o.state()
        local first=wait=='page' and set(s~=was and s and 'changed_ok' or 'kept',1) or nil
        local to=first and s~=was and s and (T().talk.changed_to or {})[s]
        if to then first[1]={to[1],to[2],('SBO_Aria_changed_to_%s_%s_VO'):format(s,to[1])} end
        local handoff=first and was==nil and s and online()
        wait=nil
        if s then o.store.save(s) end
        if not handoff then return then_end(first) end
        for _,l in ipairs(set('handoff',1)) do first[#first+1]=l end
        if o.handoff then o.handoff() end
        play(first,'close')
    end
    -- Closed at once: a fight, a cutscene, EVE down, sbo off, the view gone.
    function self.stop() stop() end
    -- up, down, select (Enter, pad A, a click on the focused row), back (Esc, pad B), point(i) (the mouse).
    function self.nav(word,i)
        if not self.is_open() then return end
        if lines then
            if word=='select' or word=='back' then
                if at<#lines then return show(at+1) end
                lines=nil
                hush()
                if after=='close' then return stop() end
                return to_list()
            end
            return
        end
        if word=='point' then if rows[i] then focus=i end return end
        if word=='up' then focus=focus>1 and focus-1 or #rows
        elseif word=='down' then focus=focus<#rows and focus+1 or 1
        elseif word=='back' then
            if asking then asking=false return to_list() end
            return then_end()
        elseif word=='select' then return chosen(rows[focus].id) end
    end
    -- Each tick: a line whose time is up gives way to the next.
    function self.tick()
        if self.is_open() and lines and now()>=until_t then self.nav('select') end
    end
    -- What the box shows: {who, text} of the line, or {rows={texts}, focus}, or nil.
    function self.view()
        if not self.is_open() then return nil end
        if lines then return {who=lines[at][1],text=lines[at][2]} end
        local texts={}
        for k,r in ipairs(rows) do texts[k]=r.text end
        return {rows=texts,focus=focus}
    end
    return self
end
return Talk
