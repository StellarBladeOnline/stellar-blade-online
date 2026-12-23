-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of the arrival (online/arrival/): a new character's first way into SBO Xion. The mark (mark.lua) says
-- which character had it. The key is the played character's id (online.entry's entry_flow.played()) on the Online save
-- only. A character that had Lily's intro (online.tour's M.tour.intro.seen()) is not new. main/pass.lua ticks M.arrival
-- every 250 ms, after sbo off too. main/frame.lua runs its frame. main/base.lua's open_screen asks it for the keys.
-- The movie (movie/movie.lua) plays by itself at a character's first login. Once it is due it counts as an open
-- screen, so online.tour's intro of Lily waits. sbo arrival play plays it again and leaves the mark. sbo arrival shot
-- plays one of its cuts (movie/shots.lua) with the movie's camera (movie/camera.lua) between the bars. A shot counts
-- as an open screen and leaves the game its input, so the console still works. sbo arrival screen plays the title's cut
-- with the movie's screen (ui/screen.lua): the title, the skip hint and the input held. Earth (movie/space.lua) stands
-- while one of them needs it. The movie holds the hour at NIGHT through world.daynight's daynight, read late: off, it
-- plays in the light there is. It holds the city's streamed blocks (movie/city.lua). The screen is made at the first
-- tick with the kit, before the kit's first build. sbo arrival pods lets the arrival pods fall (pods/pods.lua). sbo
-- arrival land puts EVE at her landing (landing.lua), declared through online.mmo's realm_travel, read late: off, no
-- declaration, the put still runs. The landed pods stand on the gate road for every player on the Online save
-- (pods/stand.lua), except while a fall is on. After it they take the place of the fallen ones. sbo arrival pods clear
-- takes them away until the next fall or another map. The movie's music (movie/music.lua) goes on after it, through
-- Lily's introduction. It reads that from online.tour's tour_intro and M.tour.intro.seen(), the connection from
-- online.mmo's realm, a fight or a cutscene from the runtime's M.chat_guard and a travel from the DLL's engine line.
return {
uses={'online.entry','online.tour','online.mmo','world.daynight','world.residents','story.adam','fight.classes'},
exports={'arrival'},
new=function(M)
local MAP='/game/sbo_world/xion_p' -- SBO Xion's map, as core/where.lua reads it.
local NIGHT=23*60 -- The minute of the day at which the city was filmed.
local log=function(m) M.print('[SBO][ARRIVAL] '..tostring(m)..'\n') end
local me=require('core.where').me
local tour=require('main.loader').get(M,'online.tour','tour')
local function id()
    if not (M.link and (M.slot_line() or ''):find('^slot=online ')) then return nil end
    local played=M.entry_flow.played()
    return type(played)=='string' and played:find('^[%w_-]+$') and played or nil
end
local mark=require('online.arrival.mark').new({id=id,met=function()
        local t=tour()
        return t and t.intro.seen()
    end,
    read=function(name) return M.link.read_file(name) end,
    write=function(name,text) return M.link.write_file(name,text) end})
local player=require('core.player')
local camera=require('online.arrival.movie.camera').new({log=log,now=os.clock,actors=require('core.actors'),
    player=player,unreal=require('core.unreal'),
    store=M.link and M.link.store('sbo-arrival-camera.txt')
        or {load=function() end,save=function() end,clear=function() end}})
local load=require('online.arrival.pods.load').engine(player)
local Pods=require('online.arrival.pods.pods')
require('core.keep').want(Pods.paths()) -- In memory before EVE arrives.
local none={load=function() end,save=function() end,clear=function() end}
local fall_store=M.link and M.link.store('sbo-arrival-pods.txt') or none
local stand_store=M.link and M.link.store('sbo-arrival-stand.txt') or none
local Space=require('online.arrival.movie.space')
require('core.keep').want(Space.paths())
local space_store=M.link and M.link.store('sbo-arrival-space.txt') or none
local space=Space.new({log=log,actors=require('core.actors'),player=player,unreal=require('core.unreal'),load=load,
    store=space_store})
local sweep=Pods.sweeper({stores={fall_store,stand_store,space_store},actors=require('core.actors'),player=player,
    marks=Space.MARKS})
local Crater=require('online.arrival.pods.crater')
require('core.keep').want(Crater.paths())
local function crater(d,i,hidden)
    return Crater.new({actors=require('core.actors'),unreal=require('core.unreal'),load=load,log=log,
        d=d,i=i,hidden=hidden})
end
local pods=Pods.new({crater=crater,log=log,now=os.clock,actors=require('core.actors'),player=player,
    unreal=require('core.unreal'),load=load,store=fall_store})
local stand=require('online.arrival.pods.stand').new({crater=crater,log=log,actors=require('core.actors'),player=player,load=load,
    store=stand_store})
local cleared=false -- sbo arrival pods clear.
local swept=false -- No pod of an earlier Lua load is left.
local travel=require('main.loader').get(M,'online.mmo','realm_travel')
local landing=require('online.arrival.landing').new({log=log,player=player,unreal=require('core.unreal'),
    travel=function(...)
        local t=travel()
        if t then return t(...) end
    end})
local function in_xion()
    local m=me()
    return m~=nil and m.map==MAP
end
local screen=nil
local unreal=require('core.unreal')
-- A picture of the title (ui/title/), imported with the engine's ImportFileAsTexture2D as story.adam imports its
-- emblems. nil without a controller yet, false when it did not load.
local function import(name)
    local pc=unreal.controller()
    if not (pc and M.folder) then return nil end
    local ok,got=pcall(function()
        return unreal.valid(unreal.find('/Script/Engine.Default__KismetRenderingLibrary'):ImportFileAsTexture2D(pc,
            M.folder..'\\Scripts\\online\\arrival\\ui\\title\\'..name..'.png'))
    end)
    if ok and got then return got end
    log('title: '..name..'.png did not load ('..tostring(ok and 'no texture' or got)..'), it is plain text')
    return false
end
local function stand_tick()
    if not in_xion() then cleared=false end
    local shown=not cleared and not M.off and in_xion() and M.online()==true and (not pods.is_on() or pods.over())
    if stand.tick(shown and me().at or nil) and pods.over() then pods.clear() end
end
local function movie() return screen~=nil and screen.is_open() end
local cinema=nil -- movie/movie.lua's, made below.
-- Everything down: the view to EVE, Earth, the bars, the title and the hint gone, the input back. The movie hears of it
-- from its screen and puts EVE at her landing.
local function stop()
    camera.stop()
    if screen then screen.stop() end
    space.clear()
end
-- SB's loading screen is gone: it covers the map until SB's warp ends (warp=busy in the DLL's engine line).
local function warp(state)
    local line=('\n'..(M.link and M.link.status() or '')):match('\nengine=([^\r\n]*)') or ''
    return line:find(' warp='..state,1,true)~=nil
end
local function lifted() return warp('idle') end
local function free() return (M.open_screen() or M.arrival)==M.arrival end
local Music=require('online.arrival.movie.music')
local lily=require('main.loader').get(M,'online.tour','tour_intro')
local realm=require('main.loader').get(M,'online.mmo','realm')
local daynight=require('main.loader').get(M,'world.daynight','daynight')
local content=require('core.pak_gate').paks_of(M.folder)
local music=Music.new({log=log,now=os.clock,store=M.link and M.link.store('sbo-arrival-music.txt') or none,
    game=Music.engine(require('core.unreal'),require('core.actors').same),
    pak=function()
        local f=content and io.open(content..'\\~mods\\SBOArrival\\zSBO_Arrival_P.utoc','rb')
        if f then f:close() end
        return f~=nil
    end,
    intro=function()
        local box,t=lily(),tour()
        if box and box.is_open() then return 'on' end
        return t and t.intro.seen() and 'over' or nil
    end,
    joined=function()
        local r=realm()
        return r~=nil and r.state().joined==true
    end,
    talks=function() return M.open_screen()~=nil end, -- Lily's, Aria's and Adam's talks count as screens.
    -- Memories, missions, Survival Protocol and raids leave the city, as a booth's travel does: each is SB's warp.
    ends=function() return warp('busy') and 'a travel or a respawn' or M.chat_guard and M.chat_guard() or nil end})
local shapes={} -- The engine's names of the faces' shapes, each made once.
local function shape(name)
    shapes[name]=shapes[name] or FName(name)
    return shapes[name]
end
-- What the people of the city do in the movie (movie/acts.lua), each through the export of the module that stands them.
local get=require('main.loader').get
local residents=get(M,'world.residents','residents_act')
local resident=get(M,'world.residents','residents_body')
local own={lily=tour,adam=get(M,'story.adam','adam'),aria=get(M,'fight.classes','classes')}
-- The body of one of them while it stands: {actor=, face= its face component or nil, yaw= the way it faces}.
local function body(who)
    if own[who] then
        local x=own[who]()
        return x and x.body()
    end
    local of=resident()
    return of and of(who)
end
local faces=require('online.arrival.movie.faces').new({log=log,
    face=function(who)
        local b=body(who)
        return b and b.face
    end,
    set=function(face,name,v) face:SetMorphTarget(shape(name),v,true) end})
local acts=require('online.arrival.movie.acts').new(function(who,name)
    if own[who] then
        local x=own[who]()
        if x then x.gesture(name) end
        return
    end
    local act=residents()
    if act then act(who,name) end
end,function(who,yaw)
    local b=body(who)
    if b then b.actor:K2_SetActorRotation({Pitch=0,Yaw=yaw or b.yaw,Roll=0},true) end
end)
local Movie=require('online.arrival.movie.movie')
local Stumble=require('online.arrival.movie.stumble')
require('core.keep').want(Stumble.paths())
local targets=require('online.arrival.movie.targets').new({unreal=unreal})
local textures=require('online.arrival.movie.textures').new({unreal=unreal})
cinema=Movie.new({log=log,now=os.clock,mark=mark,camera=camera,music=music,pods=pods,
    space=space,landing=landing,stumble=Stumble.new({log=log,player=player,unreal=unreal,
        at=require('online.arrival.landing').AT,get=load,ask=function(line) return M.link and M.link.request(line) end}),night=function(on)
        local d=daynight()
        if d then d.hold(on and NIGHT or nil) end
    end,city=require('online.arrival.movie.city').new({player=player,unreal=unreal}),
    targets=function(on) textures(on,targets(on)) end,acts=acts,faces=faces,
    screen=function() return screen end,lifted=lifted,
    stands=function() return stand.own() or pods.is_on() end,
    free=function() return free() and not (M.kit.paused() or M.kit.menu_held()) end})
M.arrival={is_open=function() return camera.is_on() or movie() or cinema.is_open() end,stop=stop,
    -- menu_key and View held: they end a held shot, never the movie.
    close=function() if not (movie() or cinema.is_open()) then stop() end end,
    nav=function(word,mouse) if screen then screen.nav(word,mouse) end end,
    frame=function()
        camera.frame()
        cinema.frame() -- Before the screen: its black is up in the frame that moves the view.
        music.frame()
        if screen then screen.frame() end
        pods.frame()
    end,
    tick=function()
        if not screen and M.kit then
            screen=require('online.arrival.ui.screen').new({kit=M.kit,words=M.words,log=log,now=os.clock,
                import=import})
        end
        music.tick(in_xion(),M.off,cinema.is_open()) -- First: it clears an earlier Lua load's before a movie is due.
        cinema.tick(in_xion(),M.off)
        if M.arrival.is_open() and (M.off or not in_xion()) then stop() end
        if cinema.is_open() then cleared=false end
        local looked=camera.tick()
        if pods.is_on() and (M.off or not in_xion()) then pods.clear() end
        if space.is_on() and not (camera.is_on() or cinema.is_open()) then space.clear() end -- A held shot is over.
        if not swept and not looked then -- One look-up a pass (Pods.sweeper).
            local ok,why=pcall(sweep)
            if not ok then log('pods: '..tostring(why)) end
            swept=ok and why
        end
        if swept then
            pods.tick()
            space.tick()
            stand_tick()
        end
        if M.off or not in_xion() then landing.stop() end
        landing.tick()
        if not screen then return end
        if cinema.is_on() then return cinema.guard(screen.tick) end -- Its draw fails here too when a frame's did.
        if movie() and not camera.is_on() then screen.stop() end -- Something else took the view.
        screen.bars(camera.is_on())
        screen.tick()
    end}
local Shots=require('online.arrival.movie.shots')
-- The cuts from one second to another, then held.
local function play(from,to)
    if not in_xion() then return nil,'EVE is not in SBO Xion' end
    if not free() then return nil,'another screen of SBO is open' end
    if movie() or cinema.is_open() then return nil,'the movie is on' end
    local ok,why=camera.play(Shots.CUTS,from,to)
    if ok then space.prepare() space.show() end
    return ok,why
end
return require('online.arrival.commands').new({mark=mark,id=id,state=cinema.state,skip=cinema.skip,play=function(second)
    if not in_xion() then return nil,'EVE is not in SBO Xion' end
    if not free() then return nil,'another screen of SBO is open' end
    if movie() and not cinema.is_on() then return nil,'sbo arrival screen is on' end
    return cinema.play(second)
end,off=function()
    if cinema.is_open() then return nil,'the movie is on: sbo arrival skip' end
    stop()
    return true
end,shot=function(from,to)
    local ok,why=play(from,to)
    if ok and screen then screen.bars(true) end
    return ok,why
end,screen=function(splash,last)
    if not screen then return nil,'the UI is not up' end
    local ok,why=play(Movie.SPLASH,51) -- The title's cut.
    if not ok then return nil,why end
    ok,why=screen.open({splash=splash,last=last,done=function() camera.stop() end})
    if not ok then stop() end
    return ok,why
end,pods=function()
    if not in_xion() then return nil,'EVE is not in SBO Xion' end
    cleared=false
    pods.play()
    return true
end,clear=function()
    cleared=true
    pods.clear()
end,land=function()
    if not in_xion() then return nil,'EVE is not in SBO Xion' end
    local ok,why=landing.land()
    if ok then return true end
    return nil,'landing: '..why..', one more try follows'
end})
end,
}
