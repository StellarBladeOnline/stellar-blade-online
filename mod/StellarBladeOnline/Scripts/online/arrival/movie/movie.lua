-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/movie.lua: the movie at a character's first login, no engine call. It plays shots.lua's CUTS
-- and says when each part has its turn: the pods are in it from second 0 on, EVE is put at her landing at LAND under
-- black, her own camera blends in from GIVE on. From the start to LAND the city is held at night.
-- One stay in SBO Xion reads the mark (mark.lua) once. A movie that is due counts as an open screen from then on, so
-- Lily's intro waits. It starts ARRIVE passes after EVE came, once SB's loading screen is gone and nothing else is
-- open. The try is written first. Then it is black with the input held until the pods and Earth are made, LOAD s at
-- most. Then the camera goes through the end of every cut before the landing, VISIT frames each, still under black: the game
-- stalls when it first draws Earth (1.3 s) or a block of the city. It looks at Earth until STEADY frames in a row came
-- quickly. Only then second 0 begins.
-- Each end but one leaves EVE at her landing, the pods on the road, the mark written, her camera, her HUD and her input
-- back: the last second, the skip, a part that fails, a camera or a screen that something else took, sbo ui reset. The
-- one is a map change, a Lua reload or sbo off: all is given back, EVE stays, the try stays on the disk, so the
-- movie is due at the next login.
local Shots=require('online.arrival.movie.shots')
local Movie={PLACE=7.3,SPLASH=47,LAND=56.05,RETURN=58.6,LIFT=61,GIVE=74.5,END=Shots.CUTS.ends, -- s of the movie.
    FADE=0.8,DIP=8, -- s: the picture comes out of the first black, and out of the landing's.
    DARK=0.3, -- s: after a skip it stays black this long at least and comes back over the same.
    ARRIVE=4,LATE=40, -- 250 ms passes: before the start, then until it goes on without what is not there.
    LOAD=10, -- s: the longest wait for the pods, for Earth and for the view.
    VISIT=3, -- Frames.
    QUICK=0.05,STEADY=10,SETTLE=4, -- A quick frame's s, how many in a row, and the longest wait for them in s.
    ROAD=1.5} -- s: the longest wait for the open pod after a skip.
-- The black over the picture at second t, 0 to 1: at the start and over the landing. Every other cut is open. LAND
-- is the hardest hit of the music (measured on the wave), which rings out over the black. From RETURN on, as the
-- music's third part swells, the title puts itself together again. The picture crawls out of the black behind it.
function Movie.black(t)
    if t<Movie.LAND then return math.max(0,math.min(1,1-t/Movie.FADE)) end
    local left=1-math.max(0,math.min(1,(t-Movie.LIFT)/Movie.DIP))
    return left*left*(3-2*left)
end
-- How much of the black bars is there at second t: they open while her own camera takes over.
function Movie.bars(t)
    local left=1-math.max(0,math.min(1,(t-Movie.GIVE)/(Movie.END-Movie.GIVE)))
    return left*left*(3-2*left)
end
-- o: mark (mark.lua's), camera (camera.lua's), music (music.lua's), pods (pods/pods.lua's), space (space.lua's),
-- landing (landing.lua's), acts (acts.lua's), faces (faces.lua's), stumble (stumble.lua's), night(on) the city held at night or let go, city(on) its blocks held or let
-- go, targets(on) the engine's render targets kept or not, screen() (ui/screen.lua's or nil while the UI is not up),
-- stands() whether an open pod is on the road, lifted() SB's loading screen is gone, free() no other screen and no menu
-- is open, log(m), now() in s.
function Movie.new(o)
    local self={}
    local here,asked,refused=0,false,0 -- This stay: its passes, whether the mark was read, the starts refused.
    local due=nil -- 'movie', 'again' or 'place' until this stay had it.
    local phase,at=nil,0 -- 'load', 'play', 'leave' (black, EVE is put), 'lift' (the black goes); its start.
    local first,landed,given=false,false,false -- first: a first login, so the mark is written.
    local from=0 -- The second it starts with (sbo arrival play).
    local lost=nil -- Why the view is not ours any more. The next tick ends the movie: it knows a map that went first.
    -- While it loads and looks: {cut= the one it visits, nil after the last, at= since when it looks at Earth, last= the
    -- last frame, n= frames of this visit, then quick ones so far}.
    local settle=nil
    local function part(f,...) -- One part's failure never keeps the others from their turn.
        local ok,why=pcall(f,...)
        if not ok then o.log('movie: '..tostring(why)) end
    end
    local function since() return o.now()-at end
    local function go(to) phase,at,settle,lost=to,o.now(),nil,nil end
    local function hold(on) -- The hour and the blocks of the city, the engine's render targets.
        part(o.night,on)
        part(o.city,on)
        part(o.targets,on)
    end
    local function strike() -- What only the picture needs: Earth gone, the city let go.
        part(o.acts.stop)
        part(o.faces.stop)
        part(o.space.clear)
        part(o.stumble.stop)
        hold(false)
    end
    local function land()
        landed=true
        strike()
        local there=false
        part(function()
            local ok,why=o.landing.land()
            there=ok
            if not ok then o.log('movie: landing: '..tostring(why)) end
        end)
        if first and not o.mark.done() then o.log('movie: the mark was not written') end
        return there
    end
    -- Her view at once and EVE at her landing, if the movie had not come that far.
    local function home()
        part(o.camera.stop)
        part(o.stumble.stop)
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
        phase,settle=nil,nil
        o.log('movie: ends at once: '..why)
        part(o.music.skip)
        home()
        shut()
    end
    local function over()
        phase=nil
        part(o.stumble.stop)
        part(function() o.screen().close() end)
        shut()
        o.log('movie: over')
    end
    local function begin() -- Second 0, or the one asked for.
        local ok,why=o.camera.play(Shots.CUTS,from)
        if not ok then lost=tostring(why) return end
        go('play')
        at=at-from
        o.log('movie: plays'..(o.pods.ready() and '' or o.pods.is_on() and ', its pods still load' or ' without pods'))
        if o.pods.is_on() then o.pods.play(from) end
        part(o.music.play,from)
        part(o.acts.play,from)
        part(o.faces.play,from)
    end
    local function visit() -- The next cut's view, after the last one Earth's again.
        settle.n=settle.n+1
        if settle.n<Movie.VISIT then return end
        settle.cut=settle.cut+1
        local more=Shots.CUTS[settle.cut].t<Movie.LAND
        local ends=more and math.min(Shots.CUTS[settle.cut+1].t,Movie.LAND) or 0
        local ok,why=o.camera.play(Shots.CUTS,ends,ends)
        if not ok then lost=tostring(why) return end
        settle={cut=more and settle.cut or nil,at=o.now(),last=o.now(),n=0}
    end
    local function look() -- Each frame while it looks.
        if settle.cut then return visit() end
        local now=o.now()
        settle.n=now-settle.last<=Movie.QUICK and settle.n+1 or 0
        settle.last=now
        if settle.n>=Movie.STEADY or now-settle.at>=Movie.SETTLE then begin() end
    end
    local function step()
        local t=since()
        if lost then return end
        if settle then look()
        elseif phase=='play' then
            if not given and not o.camera.is_on() then lost='the view went to something else' return end
            if t<Movie.LAND then
                part(o.acts.frame,t)
                part(o.faces.frame,t)
            end
            if t>=Movie.LAND and not landed then
                if land() then part(o.stumble.play) end -- Not in the city, if the game refused her landing.
            end
            if t>=Movie.LAND then part(o.stumble.frame,t) end
            if t>=Movie.GIVE and not given then
                given=true
                o.camera.stop(Movie.END-Movie.GIVE)
            end
            if t>=Movie.END then return over() end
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
    local function bars() -- After a skip they go under the black.
        if phase=='play' then return Movie.bars(since()) end
        return phase=='load' and 1 or 0
    end
    -- login: a first login, so the mark is written. second: what it starts with. True once it is black
    -- with the input held; nil and why.
    local function start(login,second)
        local screen=o.screen()
        if not screen then return nil,'the UI is not up' end
        local ok,why=screen.open({clock=clock,black=black,bars=bars,place=Movie.PLACE,splash=Movie.SPLASH,
            again=Movie.RETURN,
            skip=function() leave('skipped') end,done=function(w) drop('the screen is gone ('..w..')') end})
        if not ok then return nil,why end
        first,landed,given,from=login,false,false,second or 0
        if not login then o.pods.clear() end -- Those of an earlier fall. A login's are being made already.
        o.pods.prepare()
        o.space.prepare()
        hold(true)
        part(o.music.prepare)
        go('load')
        o.log('movie: '..(login and 'a first login' or 'played again, the mark stays'))
        return true
    end
    -- sbo arrival play. second: the one it starts with, nil for the first.
    function self.play(second)
        if phase or due then return nil,phase and 'the movie is on' or 'the movie is due and starts by itself' end
        return start(false,second)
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
        if phase=='play' then return 'second '..math.floor(since())..' of '..math.floor(Movie.END) end
        return phase=='load' and 'loads' or phase and 'ends' or due and 'due' or 'off'
    end
    -- Every frame, before the screen's.
    function self.frame() if phase then guard(step) end end
    -- Everything given back with EVE where she is.
    local function forget(why)
        if phase or due then strike() end
        if phase then
            phase,settle=nil,nil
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
            hold(false)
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
        strike()
        part(o.pods.clear)
        shut()
    end
    local function load() -- The pods and Earth are made and the view is ours: a look at it all under the black.
        if settle then return end
        local late=since()>=Movie.LOAD
        local function waits(x) return x.is_on() and not x.ready() end
        if (waits(o.pods) or waits(o.space)) and not late then return end
        local ok,why=o.camera.play(Shots.CUTS,0,0)
        if ok then
            if o.space.ready() then o.space.show()
            else -- One that came later would stall the picture.
                o.space.clear()
                o.log('movie: no Earth in it')
            end
            o.pods.show()
            settle={cut=0,n=0}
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
        if lost and phase then return leave(lost) end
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
                    o.space.prepare()
                    part(o.music.prepare) -- SB's music is silent before the picture comes.
                end
            end
        end
        if due and come and o.free() then part(login) end
    end
    return self
end
return Movie
