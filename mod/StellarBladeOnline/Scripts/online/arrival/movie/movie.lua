-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/movie.lua: the movie at a character's first login, no engine call. It plays shots.lua's MOVIE,
-- 60 s, and says when each part has its turn: the pods fall at FALL, EVE is put at her landing at LAND under black, her
-- own camera blends in from GIVE on.
-- One stay in SBO Xion reads the mark (mark.lua) once. A movie that is due counts as an open screen from then on, so
-- Lily's intro waits. It starts ARRIVE passes after EVE came, once SB's loading screen is gone and nothing else is
-- open. The try is written first. Then it is black with the input held until the pods are made, LOAD s at most.
-- Each end but one leaves EVE at her landing, the pods on the road, the mark written, her camera, her HUD and her input
-- back: the last second, the skip, a part that fails, a camera or a screen that something else took, sbo ui reset. The
-- one is a map change, a Lua reload or sbo off: all is given back, EVE stays, the try stays on the disk, so the
-- movie is due at the next login.
local Shots=require('online.arrival.movie.shots')
local Movie={PLACE=4,SPLASH=47,FALL=51,LAND=56,LIFT=57,GIVE=58.8,END=60, -- s of the movie.
    DIP=0.2,DARK=0.3, -- s: the picture takes DIP to go dark and to come back, and stays dark for DARK over a cut.
    ARRIVE=4,LATE=40, -- 250 ms passes: before the start, then until it goes on without what is not there.
    LOAD=10, -- s: the longest wait for the pods and for the view.
    ROAD=1.5} -- s: the longest wait for the open pod after a skip.
-- The black over the picture at second t, 0 to 1: over each cut between two shots, and from the pod's hit to shot 13.
function Movie.black(t)
    if t<0 then return 1 end
    local function dark(from,to) return math.min(1,(t-from)/Movie.DIP+1,(to-t)/Movie.DIP+1) end
    local most=t>=Movie.LAND and dark(Movie.LAND,Movie.LIFT) or 0 -- At once with the hit.
    for _,c in ipairs(Shots.CUTS) do most=math.max(most,dark(c,c+Movie.DARK)) end
    return math.max(0,most)
end
-- o: mark (mark.lua's), camera (camera.lua's), music (music.lua's), pods (pods/pods.lua's), landing (landing.lua's),
-- screen() (ui/screen.lua's or nil while the UI is not up), stands() whether an open pod is on the road, lifted() SB's
-- loading screen is gone, free() no other screen and no menu is open, log(m), now() in s.
function Movie.new(o)
    local self={}
    local here,asked,refused=0,false,0 -- This stay: its passes, whether the mark was read, the starts refused.
    local due=nil -- 'movie', 'again' or 'place' until this stay had it.
    local phase,at=nil,0 -- 'load', 'play', 'leave' (black, EVE is put), 'lift' (the black goes); its start.
    local first,fell,landed,given=false,false,false,false -- first: a first login, so the mark is written.
    local function part(f,...) -- One part's failure never keeps the others from their turn.
        local ok,why=pcall(f,...)
        if not ok then o.log('movie: '..tostring(why)) end
    end
    local function since() return o.now()-at end
    local function go(to) phase,at=to,o.now() end
    local function land()
        landed=true
        part(function()
            local ok,why=o.landing.land()
            if not ok then o.log('movie: landing: '..tostring(why)) end
        end)
        if first and not o.mark.done() then o.log('movie: the mark was not written') end
    end
    -- Her view at once and EVE at her landing, if the movie had not come that far.
    local function home()
        part(o.camera.stop)
        if landed then return end
        part(o.pods.clear) -- The standing pods take their place.
        part(land)
    end
    local function shut() -- The screen down, if it still is up.
        local screen=o.screen()
        if screen and screen.is_open() then part(screen.stop) end
    end
    -- The movie's end before its time, under black.
    local function leave(why)
        o.log('movie: ends early: '..why)
        go('leave')
        part(function() o.screen().mute() end)
        part(o.music.skip)
        home()
    end
    -- The end with no black, for the cases in which the screen is gone or must go.
    local function drop(why)
        if not phase then return end
        phase=nil
        o.log('movie: ends at once: '..why)
        part(o.music.skip)
        home()
        shut()
    end
    local function over()
        phase=nil
        part(function() o.screen().close() end)
        shut()
        o.log('movie: over')
    end
    local function step()
        local t=since()
        if phase=='play' then
            if t>=Movie.FALL and not fell then
                fell=true
                if o.pods.ready() then o.pods.play()
                else
                    o.pods.clear()
                    o.log('movie: no pod falls')
                end
            end
            if t>=Movie.LAND and not landed then land() end
            if t>=Movie.GIVE and not given then
                given=true
                o.camera.stop(Movie.END-Movie.GIVE)
            end
            if t>=Movie.END then return over() end
            if not given and not o.camera.is_on() then leave('the view went to something else') end
        elseif phase=='leave' then
            if t>=Movie.DARK and (o.stands() or t>=Movie.ROAD) then go('lift') end
        elseif phase=='lift' and t>=Movie.DARK then over() end
    end
    -- Runs f, also the screen's tick. An error ends the movie as the skip does, an error in that end at once.
    local function guard(f)
        local ok,why=pcall(f)
        if ok then return end
        if phase=='load' or phase=='play' then leave(tostring(why)) else drop(tostring(why)) end
    end
    self.guard=guard
    local function black()
        if phase=='play' then return Movie.black(since()) end
        return phase=='lift' and math.max(0,1-since()/Movie.DARK) or 1
    end
    -- The movie's second for the screen: before it while it loads, past everything once it ends early.
    local function clock()
        if phase=='play' then return since() end
        return (phase=='leave' or phase=='lift') and math.huge or -1
    end
    -- login: a first login, so the mark is written. True once it is black with the input held; nil and why.
    local function start(login)
        local screen=o.screen()
        if not screen then return nil,'the UI is not up' end
        local ok,why=screen.open({clock=clock,black=black,place=Movie.PLACE,splash=Movie.SPLASH,
            skip=function() leave('skipped') end,done=function(w) drop('the screen is gone ('..w..')') end})
        if not ok then return nil,why end
        first,fell,landed,given=login,false,false,false
        if not login then o.pods.clear() end -- Those of an earlier fall. A login's are being made already.
        o.pods.prepare()
        part(o.music.prepare)
        go('load')
        o.log('movie: '..(login and 'a first login' or 'played again, the mark stays'))
        return true
    end
    -- sbo arrival play.
    function self.play()
        if phase or due then return nil,phase and 'the movie is on' or 'the movie is due and starts by itself' end
        return start(false)
    end
    -- sbo arrival skip.
    function self.skip()
        if phase~='load' and phase~='play' then return nil,'no movie plays' end
        leave('skipped')
        return true
    end
    function self.is_on() return phase~=nil end
    function self.is_open() return phase~=nil or due~=nil end
    function self.state()
        if phase=='play' then return 'second '..math.floor(since())..' of '..Movie.END end
        return phase=='load' and 'loads' or phase and 'ends' or due and 'due' or 'off'
    end
    -- Every frame, before the screen's.
    function self.frame() if phase then guard(step) end end
    -- Everything given back with EVE where she is.
    local function forget(why)
        if phase then
            phase=nil
            o.log('movie: stopped, EVE stays where she is: '..why)
            part(o.camera.stop)
            shut()
        end
        if due then due=nil part(o.pods.clear) end
    end
    local function place() -- No movie: her landing alone.
        due,first=nil,true
        part(o.pods.clear)
        land()
        o.log('movie: none, EVE is put at her landing')
    end
    local function login()
        if due=='place' then return place() end
        local called,ok,why=pcall(start,true)
        if not (called and ok) then
            why=called and why or ok
            phase=nil
            shut()
            refused=refused+1
            if refused<Movie.LATE then return end
            o.log('movie: '..tostring(why))
            return place()
        end
        due=nil
        if o.mark.try() then return end
        phase=nil -- A movie that is not on the disk would play at each login.
        o.log('movie: the try was not written, no movie')
        part(o.pods.clear)
        shut()
    end
    local function load() -- The pods are made and the view is ours: it plays.
        local late=since()>=Movie.LOAD
        if o.pods.is_on() and not o.pods.ready() and not late then return end
        local ok,why=o.camera.play(Shots.MOVIE)
        if ok then
            go('play')
            part(o.music.play)
            o.log('movie: plays'..(o.pods.ready() and '' or o.pods.is_on() and ', its pods still load'
                or ' without falling pods'))
        elseif late then leave(tostring(why)) end
    end
    -- Every 250 ms. there: EVE stands in SBO Xion. off: after sbo off, which ends this stay's movie.
    function self.tick(there,off)
        if off or not there then
            forget(off and 'sbo off' or 'another map')
            here,asked,refused=there and here or 0,there,0
            return
        end
        here=here+1
        if phase=='load' then return guard(load) end
        if phase then return end
        local come=here>=Movie.ARRIVE and (here>=Movie.LATE or o.lifted())
        if not asked then
            local word=o.mark.state()
            asked=word~=nil or come
            if word and word~='seen' then
                due=word
                if word~='place' then
                    o.pods.prepare()
                    part(o.music.prepare) -- SB's music is silent before the picture comes.
                end
            end
        end
        if due and come and o.free() then part(login) end
    end
    return self
end
return Movie
