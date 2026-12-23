-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/movie.lua with fake parts: the order of its seconds, the black at the start and over the landing,
-- the waits before the start, the look at Earth until the frames are quick, Earth and the night gone at each end, the skip in each shot, each part that fails, the second try, the third login without a movie, another map,
-- sbo off, sbo ui reset. Then through main.lua with the real screen: a first login holds Lily's intro back until its
-- end, Esc twice, B twice and a click on the hint, sbo arrival play, skip and status, a second login shows nothing.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
FText,FName=function(s) return s end,function(s) return s end
local Movie=require('online.arrival.movie.movie')
local Shots=require('online.arrival.movie.shots')
local Fall=require('online.arrival.pods.fall')

-- the table: each part has its turn on a cut or under black
local function cut(t) for i,c in ipairs(Shots.CUTS) do if c.t==t then return i end end end
assert(cut(0) and cut(Movie.SPLASH) and cut(Fall.LIT+Fall.GROW) and cut(Fall.START) and Movie.END==Shots.CUTS.ends)
local city=Shots.CUTS[cut(7)+1].t
assert(Movie.PLACE>7 and Movie.PLACE+require('online.arrival.ui.screen').PLACE<=city,'the name over the first city shot')
local own=Fall.PODS[1]
assert(own.opens and math.abs(own.hit-Movie.LAND)<0.03 and own.hit<Movie.LAND,'black on the hit of the own pod')
for i,p in ipairs(Fall.PODS) do assert(p.hit>54.81 and (i==1 or p.hit<own.hit),'pod '..i..' hits before the own one') end
assert(cut(54.81) and own.hit+Fall.OPEN>Movie.LAND and own.hit+Fall.OPEN<Movie.LIFT,'it opens under the black')
local count=#Shots.CUTS
assert(Shots.CUTS[count-2].t<Movie.LIFT and Shots.CUTS[count-1].t>Movie.LIFT
    and Shots.CUTS[count].t==Movie.GIVE and Movie.GIVE<Movie.END,'EVE from the front, from behind, her own camera')
local black=Movie.black
assert(black(-1)==1 and black(0)==1 and math.abs(black(0.4)-0.5)<1e-9 and black(0.8)==0,'it fades in')
for t=0.8,56.04,0.01 do assert(black(t)==0,'no black over a cut') end
assert(black(Movie.LAND)==1 and black(Movie.RETURN)==1 and black(Movie.LIFT)==1 and black(Movie.LIFT+Movie.DIP/2)==0.5
    and black(Movie.LIFT+Movie.DIP)==0,'at once and completely over the landing, then slowly out of it')
local Motion=require('online.arrival.ui.title.motion')
assert(Movie.RETURN>Movie.LAND and Movie.RETURN+Motion.AWAY>=Movie.LIFT
    and Movie.RETURN+Motion.BUILT>Movie.LIFT and Movie.RETURN+Motion.BACK<=Movie.GIVE,'the title builds on the black, the picture crawls in behind it')
assert(Movie.LAND==56.05 and Movie.DIP>=8,'on the hardest hit; a slow crawl')

local f
local function fake(word)
    f={seen={},t=100,word=word or 'movie',did={},heard={},logs={},lifted=true,free=true,pods_ready=true,space_ready=true,try=true,
        stands=true}
    local function did(s) f.did[#f.did+1]=s end
    local function part(name) if f.fails==name then error(name..' broke',0) end end
    f.screen={open=function(p)
            if f.no_screen then return nil,'the UI is not up' end
            part('open')
            f.up=p did('open') return true
        end,is_open=function() return f.up~=nil end,mute=function() part('mute') f.muted=true end,
        close=function() part('close') local p=f.up f.up=nil did('close') p.done('end') end,
        stop=function() local p=f.up f.up=nil did('screen stop') p.done('stopped') end}
    f.movie=Movie.new({now=function() return f.t end,log=function(m) f.logs[#f.logs+1]=m end,
        mark={state=function() f.reads=(f.reads or 0)+1 return f.word end,
            try=function() did('try') return f.try end,done=function() did('done') return true end},
        camera={play=function(p,from,hold)
                part('camera')
                if f.no_view then return nil,'another camera has the view' end
                assert(p==Shots.CUTS and (hold==nil or hold==from)) f.view=true
                if hold and hold>0 then f.seen[#f.seen+1]=hold else did(hold and 'look' or 'play '..from) end
                return true
            end,stop=function(blend) did('view '..tostring(blend)) f.view=nil part('view') end,
            is_on=function() return f.view==true end},
        music={prepare=function() part('music') f.heard[#f.heard+1]='prepare' end,
            play=function(from) part('music') f.heard[#f.heard+1]='play '..from end,
            skip=function() part('music') f.heard[#f.heard+1]='skip' end},
        pods={prepare=function() f.pods=true did('prepare') end,ready=function() return f.pods and f.pods_ready end,
            show=function() f.warm=f.view end,
            play=function(from) part('fall') did('pods '..from) end,is_on=function() return f.pods==true end,
            clear=function() f.pods=nil did('clear') part('clear') end},
        space={prepare=function() f.space=f.space or 'made' end,is_on=function() return f.space~=nil end,
            ready=function() return f.space~=nil and f.space_ready end,show=function() part('show') f.space='shown' end,
            clear=function() f.space=nil end},
        acts={play=function(from) f.acts=from part('acts') end,frame=function(s) assert(s<Movie.LAND) f.acted=s end,
            stop=function() part('stand') end},
        faces={play=function(from) f.faced=from end,frame=function(s) assert(s<Movie.LAND) f.face=s end,
            stop=function() part('faces') f.rests=(f.rests or 0)+1 end},
        stumble={play=function() f.trips=true part('trip') end,frame=function(s) assert(s>=Movie.LAND) f.tripped=s end,
            stop=function() f.trips=nil part('up') end},
        night=function(on) f.night=on part('night') end,city=function(on) f.city=on part('city') end,
        targets=function(on) f.targets=on part('targets') end,
        landing={land=function() assert(not f.space and not f.night and not f.city) did('land') part('land') if f.refuses then return false,'refused' end return true end},
        screen=function() return not f.no_ui and f.screen or nil end,stands=function() return f.stands end,
        lifted=function() return f.lifted end,free=function() return f.free end})
end
local function story() local s=table.concat(f.did,', ') f.did={} return s end
local function ticks(n) for _=1,n or 1 do f.movie.tick(not f.away,f.off) end end
local function go(s) -- Frames of 1/32 s with a pass each 250 ms.
    for i=1,math.floor(s*32+0.5) do
        f.t=f.t+1/32
        if i%8==0 then ticks() end
        f.movie.frame()
    end
end
local function frames(n,s) for _=1,n do f.t=f.t+(s or 1/64) f.movie.frame() end end
local VISITS=#Shots.CUTS-3 -- The three last cuts begin after the landing.
local READY=(VISITS+1)*Movie.VISIT+10 -- Frames: each visit, the way back to Earth, ten quick ones.
local function start()
    ticks(5) frames(READY) assert(f.up and f.movie.state()=='second 0 of 76',f.movie.state())
    assert(f.space=='shown' and f.night==true and f.city==true and f.targets==true and f.acts==0)
    return story()
end
local FIRST='prepare, open, prepare, try, look, look, play 0, pods 0'
local GONE='view nil, clear, land, done' -- An end before the landing.
local GIVES='view '..tostring(Movie.END-Movie.GIVE)

-- the whole movie at a first login: the order, its clock and its black for the screen, EVE's place before her camera
fake(); ticks(1); assert(f.movie.is_open() and not f.movie.is_on() and story()=='prepare','due from the first pass on')
assert(f.space=='made' and not f.night)
assert(f.movie.state()=='due'); ticks(2); assert(story()=='' and f.reads==1,'EVE stands four passes'); ticks(1)
assert(story()=='open, prepare, try' and f.up.clock()==-1 and f.up.black()==1 and f.movie.state()=='loads' and f.night)
assert(f.up.place==Movie.PLACE and f.up.splash==47 and f.up.again==Movie.RETURN and f.up.last==nil)
f.pods_ready=false; f.t=f.t+3; ticks(3); assert(story()=='','black until the pods are made')
f.pods_ready,f.space_ready=true,false; ticks(3); assert(story()=='','and Earth')
f.space_ready=true; ticks(1); assert(story()=='look' and f.space=='shown' and f.warm and f.up.clock()==-1 and f.up.black()==1)
-- Earth's first picture stalls the game: the clock waits for ten quick frames in a row
frames(READY-10)
assert(story()=='look' and #f.seen==VISITS and f.seen[1]==Shots.CUTS[2].t and f.seen[VISITS]==Movie.LAND,'every cut before the landing')
frames(4); frames(1,1.3); frames(5); frames(1,0.06); frames(9); ticks(1)
assert(story()=='' and f.movie.state()=='loads' and f.up.black()==1); frames(1)
assert(story()=='play 0, pods 0' and f.up.clock()==0 and f.up.black()==1)
go(5); assert(f.up.black()==0 and f.up.clock()==5 and f.movie.state()=='second 5 of 76')
go(51); assert(story()=='' and f.face>55.9 and not f.rests and f.space and f.night,'nothing until the landing')
go(0.125); assert(f.rests==1,'the faces rest'); assert(story()=='land, done' and f.up.black()==1 and not f.space and not f.night,'the landing under black')
assert(f.tripped==f.up.clock(),'EVE stumbles from the landing on'); go(18.25); assert(story()==''); assert(f.up.bars()==1); go(0.25); assert(story()==GIVES,'a blend to her camera')
assert(f.up.bars()<1 and f.up.bars()>0.8 and math.abs(Movie.bars(75.5)-0.5)<0.01 and Movie.bars(Movie.END)==0,'the bars open with it')
go(1.5); assert(f.movie.is_open() and story()==''); go(0.5)
assert(story()=='close' and not f.movie.is_open() and not f.up and f.movie.state()=='off' and not f.trips)
go(5); assert(story()=='' and f.reads==1,'once a stay')
-- frames that never get quick: 4 s, then it plays
fake(); ticks(5); story(); frames(READY-10,0.1); story(); frames(39,0.1); assert(story()==''); frames(2,0.1); assert(story()=='play 0, pods 0')

-- the skip: in every shot, while it loads, after the landing
for _,at in ipairs({-2,-1,2,10,16,23,32,35,38,41,46,52,55}) do
    fake()
    if at==-2 then f.pods_ready=false ticks(5) story() elseif at<0 then ticks(5) frames(3) story() else start() go(at) story() end
    f.up.skip()
    assert(not f.space and not f.night,'Earth and the night go')
    assert(story()==GONE and f.muted and f.up.black()==1 and f.up.bars()==0 and f.up.clock()>Movie.END and f.movie.is_open(),'skip at '..at)
    f.up.skip=nil; go(0.2); assert(f.up.black()==1); go(0.2); local a=f.up.black(); assert(a<1 and a>0,tostring(a))
    go(0.4); assert(story()=='close' and not f.movie.is_open() and f.movie.state()=='off')
end
fake(); start(); go(57.25); story(); assert(f.trips); f.up.skip(); assert(story()=='view nil' and not f.trips,'EVE is there already'); go(1)
assert(story()=='close')
-- the open pod is late: black until it stands, 1.5 s at most
fake(); start(); f.stands=false; f.up.skip(); go(1); assert(f.up.black()==1); f.stands=true; go(0.1); assert(f.up.black()<1)
fake(); start(); f.stands=false; f.up.skip(); go(1.4); assert(f.up.black()==1); go(0.5); assert(not f.up)

-- a part that fails, or a view that something else took: the same end
local function ended(why)
    assert(not f.movie.is_open() and not f.up and not f.view and not f.space and not f.night and not f.city and not f.targets,why)
    return story()
end
for _,name in ipairs({'fall','camera','show','night','city','view','clear','land','close','mute','music','acts','targets','faces','stand','trip','up'}) do
    fake(); f.fails=name; ticks(5); frames(READY); f.movie.skip(); go(3)
    local s=ended(name); assert(s:find('clear, land, done',1,true) and s:find('view',1,true),name..': '..s)
end
fake(); ticks(5); story(); f.fails='fall'; frames(READY); assert(story()=='look, play 0, '..GONE and f.muted and f.logs[#f.logs]:find('fall broke')); go(1)
assert(ended()=='close')
fake(); start(); go(20); f.view=nil; go(0.25); assert(story()==GONE); go(1); assert(ended()=='close')
fake(); start(); go(20); f.movie.guard(function() error('the splash broke',0) end); assert(story()==GONE)
f.movie.guard(function() error('again',0) end); assert(ended()=='view nil, screen stop','an error in the end: at once')
fake(); start(); f.fails='view'; go(74); assert(story():find('land, done')); go(3); ended('no blend')
-- the landing is refused: the movie ends as ever and the mark is written
fake(); start(); f.refuses=true; go(57); assert(not f.trips,'no stumble in the city'); go(20); assert(ended()=='land, done, '..GIVES..', close')
-- the screen went (the sanction card, photo mode, sbo ui reset): at once
fake(); start(); go(20); f.screen.stop(); assert(ended()=='screen stop, '..GONE)
-- the view is not ours at first: tried again, then the landing alone
fake(); f.no_view=true; ticks(9); assert(f.up and story()=='prepare, open, prepare, try'); f.no_view=nil; ticks(1)
assert(story()=='look')
-- it goes while the frames settle
f.no_view=true; frames(10); assert(story()==''); ticks(1); assert(story()==GONE); go(1); assert(ended()=='close')
fake(); f.no_view=true; ticks(5); f.t=f.t+Movie.LOAD; ticks(1); story(); go(1); assert(not f.movie.is_open())
-- pods that are late: it plays and they join it; missing ones and an Earth that is late: it plays without them
local function told(what) return table.concat(f.logs,'|'):find(what,1,true) end
fake(); f.pods_ready=false; ticks(9); story(); f.t=f.t+Movie.LOAD; ticks(1); frames(READY)
assert(story()=='look, look, play 0, pods 0' and told('its pods still load'))
go(77); assert(ended():find('land, done'))
fake(); ticks(4); f.pods=nil; story(); ticks(1); frames(READY); assert(story()=='look, look, play 0' and told('without pods'))
fake(); f.space_ready=false; ticks(9); assert(not told('no Earth')); f.t=f.t+Movie.LOAD; ticks(1); frames(READY)
assert(not f.space and f.night and told('no Earth in it') and f.movie.state()=='second 0 of 76')

-- another map, sbo off: all given back, EVE stays, the try stays
for _,how in ipairs({'away','off'}) do
    fake(); start(); go(20); f[how]=true; ticks(1)
    assert(ended()=='view nil, screen stop',how); f[how]=nil; f.word='again'; ticks(6)
    assert((f.movie.is_open())==(how=='away'),'the next stay plays it again, sbo on does not')
    fake(); ticks(1); story(); f[how]=true; ticks(1); assert(story()=='clear' and not f.movie.is_open(),'due only')
end

-- the map takes the camera with it some frames before a tick knows: the same, at each part of the movie
for _,at in ipairs({'look',5,Movie.LAND-0.05,57.25}) do
    fake()
    if at=='look' then ticks(5) frames(3) f.no_view=true else start() go(at) end
    story(); f.view=nil; frames(12); assert(story()=='','no mark and no landing at '..at)
    f.away=true; ticks(1); assert(ended()=='view nil, screen stop',at)
end

-- the marks: the second try plays, the third login puts EVE at her landing, a seen one gets nothing, neither does one
-- without an answer
fake('again'); assert(start()==FIRST,FIRST)
fake('place'); ticks(3); assert(f.movie.is_open() and story()==''); ticks(1)
assert(story()=='clear, land, done' and not f.movie.is_open() and not f.up)
fake('seen'); ticks(9); assert(story()=='' and f.reads==1 and not f.movie.is_open())
fake(); f.word=nil; f.lifted=false; ticks(20); f.word='movie'; ticks(1); assert(f.movie.is_open(),'the answer came late')
fake(); f.word=nil; ticks(9); assert(f.reads==4); f.word='movie'; ticks(9); assert(not f.movie.is_open())
-- the try is not on the disk: no movie
fake(); f.try=false; ticks(9); assert(story()=='prepare, open, prepare, try, clear, screen stop' and not f.movie.is_open())

-- the waits: SB's loading screen, 10 s at most; another screen or menu; the UI, then the landing alone
fake(); f.lifted=false; ticks(39); assert(not f.up); ticks(1); assert(f.up)
fake(); f.free=false; ticks(99); assert(not f.up and f.movie.is_open()); f.free=true; ticks(1); assert(f.up)
for _,how in ipairs({'no_ui','no_screen','open'}) do
    fake(); f[how],f.fails=true,how; ticks(42); assert(story()=='prepare' and f.movie.is_open(),how); ticks(1)
    assert(story()=='clear, land, done' and not f.movie.is_open(),how)
end

-- sbo arrival play and skip: the mark stays
fake('seen'); ticks(9); story(); assert(f.movie.play() and story()=='open, clear, prepare'); ticks(1); frames(READY); go(77)
assert(ended()=='look, look, play 0, pods 0, land, '..GIVES..', close','no mark')
local ok,why=f.movie.skip(); assert(not ok and why=='no movie plays')
f.movie.play(); ticks(1); ok,why=f.movie.play(); assert(not ok and why=='the movie is on'); story()
assert(f.movie.skip() and story()=='view nil, clear, land'); assert(not f.movie.skip(),'once')
fake(); ticks(1); ok,why=f.movie.play(); assert(not ok and why:find('due'))
-- from a second on: Earth is looked at first all the same, then every part starts there
fake('seen'); ticks(9); story(); f.movie.play(44); ticks(1); frames(READY)
assert(story()=='open, clear, prepare, look, look, play 44, pods 44' and f.up.clock()==44 and f.up.black()==0)
assert(f.heard[#f.heard]=='play 44'); go(12); assert(story()==''); go(0.125); assert(story()=='land')

-- the music: made ready as soon as the movie is due and again as it loads, started with second 0, part three at each
-- end before its time; none for a third login or a seen character
local function heard() local s=table.concat(f.heard,' ') f.heard={} return s end
fake(); ticks(1); assert(heard()=='prepare'); ticks(3); assert(heard()=='prepare'); ticks(1); frames(READY); assert(heard()=='play 0')
go(77); assert(ended() and heard()=='','the whole movie: no word at its end')
fake(); start(); heard(); f.up.skip(); go(1); assert(heard()=='skip','the skip')
fake(); f.pods_ready=false; ticks(5); heard(); f.up.skip(); assert(heard()=='skip','the skip while it loads')
fake(); start(); heard(); f.screen.stop(); assert(heard()=='skip','the screen is gone')
for _,word in ipairs({'place','seen'}) do fake(word); ticks(9); assert(heard()=='',word) end
fake('seen'); f.movie.play(); ticks(1); frames(READY); assert(heard()=='prepare play 0','sbo arrival play')

-- main.lua's wiring, with the real screen
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M
local run=Loader.run
Loader.run=function(m,list) M=m; return run(m,list) end
local view,points,falls,made,lands,stood=false,nil,0,false,0,false
local earth=false
local late=false -- The open pod is not on the road yet.
require('online.arrival.movie.camera').new=function()
    return {play=function(p) view,points=true,p return true end,is_on=function() return view end,frame=function() end,
        tick=function() end,stop=function() view=false end}
end
require('online.arrival.pods.pods').new=function()
    return {prepare=function() made=true end,ready=function() return made end,show=function() end,
        play=function() falls=falls+1 end,
        is_on=function() return made end,over=function() return false end,clear=function() made=false end,
        frame=function() end,tick=function() end}
end
require('online.arrival.movie.space').new=function()
    return {prepare=function() earth='made' end,ready=function() return earth end,show=function() earth='shown' end,
        is_on=function() return earth~=false end,clear=function() earth=false end,tick=function() end}
end
require('online.arrival.pods.stand').new=function()
    return {tick=function(at) stood=at~=nil return stood end,own=function() return stood and not late end}
end
require('online.arrival.landing').new=function()
    return {land=function() lands=lands+1 return true end,tick=function() end,stop=function() end}
end
load_main(true)
in_world,kit_ready=true,true
local files,played,warp={},'c-1','idle'
M.link.status=function()
    return 'mod=x steamid=7656\nengine=on fight=waiting warp='..warp..' me=764\n'
        ..'slot=online index=0 marker=none saves=online\n'
end
M.link.read_file=function(n) return files[n],'none',2 end
M.link.write_file=function(n,t) files[n]=t; return true end
M.entry_flow.played=function() return played end
M.tour_spot.at=function() return {feet={X=0,Y=0,Z=0},yaw=0} end
local MARK,LILY='sbo-arrival-c-1.txt','sbo-tour-intro-c-1.txt'
local G=require('online.arrival.ui.screen').GROUPS
local function pass(s) for _=1,(s or 0.25)*4 do clock=clock+0.25 loops[1].f() loops[2].f() end end
local function frame() clock=clock+0.016 loops[1].f() end
local function settle() for _=1,READY+1 do frame() end end -- The frames before second 0.
local function arrive() bt.me=nil pass() bt.me={map='/game/sbo_world/xion_p',at={X=0,Y=0,Z=0}} end
local function state() return select(2,M.commands.arrival()):match('movie ([^,]*)$') end
warp='busy'; arrive(); pass()
assert(M.open_screen()==M.arrival and state()=='due' and not kit_input and files[MARK]==nil,'due under the loading screen')
key('F5'); assert(state()=='due','the menu key leaves it')
pass(2); assert(not kit_input); warp='idle'; pass(); assert(kit_input and kit_shown[G.black] and kit_alone)
assert(files[MARK]=='v1 try=1\n'); pass(); assert(view and points==Shots.CUTS and state()=='loads' and earth=='shown')
assert(dn.held==1380,'the city at night'); settle(); assert(state()=='second 0 of 76')
pass(8.25); assert(kit_shown[G.place] and not kit_shown[G.black] and not kit_shown[G.name] and kit_shown[G.hint])
assert(kit_views[G.place].text.s=='Xion',kit_views[G.place].text.s)
local acted,faced,turned={},{},{}
local function actor(who) return {K2_SetActorRotation=function(_,r,teleport) assert(teleport==true) turned[#turned+1]=who..' '..r.Yaw end} end
local function face(who) return {SetMorphTarget=function(_,name,v,keep) assert(keep==true) faced[who..' '..name]=v end} end
M.residents_body=function(who) return who=='kaya' and {actor=actor(who),face=face(who),yaw=90} or nil end
M.adam.body=function() return nil end -- He does not stand: nothing is asked of him.
M.tour.body=function() return {actor=actor('lily'),face=face('lily'),yaw=130} end
M.residents_act=function(who,name) acted[#acted+1]=who..' '..name end
M.adam.gesture=function(name) acted[#acted+1]='adam '..name end
M.off_modules['fight.classes']=true
pass(2); assert(not kit_shown[G.place]); pass(37); M.off_modules['fight.classes']=nil
assert(table.concat(acted,', '):find('^kasim proud, kaya laugh, adam talk, kaya think, adam raise'),table.concat(acted,', '))
assert(kit_shown[G.name],'the name from second 47 on')
assert(#turned==1 and turned[1]=='lily 8' and faced['lily jaw_open']>0 and faced['kaya jaw_open']>0 and not faced['adam jaw_open'])
pass(4); assert(falls==1 and not kit_shown[G.name] and lands==0 and earth); pass(5.75)
assert(#turned==2 and turned[2]=='lily 130' and faced['lily jaw_open']==0 and faced['kaya jaw_open']==0,'back as they stood')
assert(lands==1 and not earth and dn.held==nil and files[MARK]=='v1 seen\n' and kit_shown[G.black] and not M.tour_intro.is_open())
pass(1.75); assert(kit_shown[G.name] and kit_shown[G.black],'the name again, on the black')
pass(16); assert(view==false and M.arrival.is_open() and not kit_shown[G.name] and not kit_shown[G.black])
pass(2); assert(state()=='off')
pass(1); assert(not kit_shown[G.bars] and not kit_shown[G.black] and kit_holder~=G.hint,'the input is given back')
assert(M.tour_intro.is_open() and M.open_screen()==M.tour_intro,"then Lily's intro has its turn")
M.tour_intro.stop()
-- a second login: nothing
files[LILY]='v1 seen\n'; arrive(); pass(3); assert(not M.arrival.is_open() and lands==1 and not view)
-- the skip by each input, each on a new character
local n=1
local from=0 -- The log before this login.
local function login() n,from=n+1,#printed played='c-'..n arrive() pass(1.5) settle() pass(3) assert(view and M.arrival.is_open() and state():find('^second')) end
local function skipped(how)
    assert(M.arrival.is_open() and not view and lands==n and kit_shown[G.black] and not earth and not dn.held,how)
    for _=1,3 do frame() assert(M.arrival.is_open() and kit_shown[G.black] and state()=='ends',how..': still black') end
    pass(1.5); assert(not M.arrival.is_open() and kit_holder~=G.hint and not kit_alone,how)
    local said=table.concat(printed,'',from+1)
    assert(said:find('movie: over',1,true) and not said:find('ends at once',1,true),said)
    assert(files['sbo-arrival-c-'..n..'.txt']=='v1 seen\n',how); M.tour_intro.stop()
end
login(); key('ESCAPE'); assert(view,'once is not enough'); clock=clock+1; key('ESCAPE'); skipped('Esc twice')
login(); M.pad_event('select'); M.pad_event('back'); clock=clock+1; M.pad_event('back'); skipped('B twice')
login(); kit_views[G.hint].zone.hovered=function() return true end
M.arrival.nav('click'); assert(view); clock=clock+1; M.arrival.nav('click'); skipped('a click on the hint')
login(); assert(M.commands.arrival('skip')); skipped('sbo arrival skip')
-- the open pod is late: black until it stands
login(); late=true; M.commands.arrival('skip'); pass(1); assert(kit_shown[G.black] and M.arrival.is_open())
late=false; pass(0.75); assert(not M.arrival.is_open() and not kit_shown[G.black]); M.tour_intro.stop()
login(); M.ui_reset(); assert(lands==n and not view and not kit_input and files['sbo-arrival-c-'..n..'.txt']=='v1 seen\n')
pass(1); M.tour_intro.stop()
-- the map goes in the middle: try=1 stays, EVE is not put
login(); assert(earth and dn.held); bt.me=nil; pass(); assert(not earth and not dn.held)
assert(not M.arrival.is_open() and lands==n-1 and not kit_input and not kit_alone)
assert(files['sbo-arrival-c-'..n..'.txt']=='v1 try=1\n')
-- the screen breaks: EVE at her landing, all given back
arrive(); pass(3); assert(view and files['sbo-arrival-c-'..n..'.txt']=='v1 try=2\n')
local text=kit_views[G.bars].top.size
kit_views[G.bars].top.size=function() error('no bar') end; pass()
kit_views[G.bars].top.size=text; pass(2)
assert(lands==n and not view and not M.arrival.is_open() and kit_holder~=G.hint and not kit_alone)
assert(files['sbo-arrival-c-'..n..'.txt']=='v1 seen\n'); M.tour_intro.stop()
-- sbo arrival play: no mark is written; not with another screen open, not on another map
files={[LILY]='v1 seen\n'}; played='c-1'; arrive(); pass(2); assert(stood)
M.commands.arrival('pods','clear'); pass(); assert(not stood)
ok,why=M.commands.arrival('play'); assert(ok and why=='arrival: the movie plays once its pods are made, the mark stays',why)
pass(2); assert(view and M.open_screen()==M.arrival)
ok,why=M.commands.arrival('shot','off'); assert(not ok and why=='the movie is on: sbo arrival skip' and view)
ok,why=M.commands.arrival('play'); assert(not ok and why=='the movie is on')
assert(not M.commands.arrival('play','x') and not M.commands.arrival('play','61') and not M.commands.arrival('screen') and not M.commands.arrival('shot','1'))
M.commands.arrival('skip'); pass(2); assert(files[MARK]==nil and lands==n+1 and not M.arrival.is_open())
assert(stood,'the pods are on the road after it, also after sbo arrival pods clear')
local menu=M.menu.is_open
M.menu.is_open=function() return true end
ok,why=M.commands.arrival('play'); assert(not ok and why=='another screen of SBO is open'); M.menu.is_open=menu
assert(M.commands.arrival('play','44')); pass(0.5); settle(); assert(state()=='second 44 of 76',state())
M.commands.arrival('skip'); pass(2)
bt.me.map='/game/x'; ok,why=M.commands.arrival('play'); assert(not ok and why=='EVE is not in SBO Xion')
print('arrival_movie_test ok')
