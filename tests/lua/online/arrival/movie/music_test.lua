-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/music.lua with a fake game: the mute before second 0, the switch to the loop, the skip, each end
-- of part three with its fade, the mute lifted once, a missing pak, wave, mute or sound, a Lua reload. Then its engine
-- over fake UE4SS globals: the mix in the root set, found again by its name after a reload, and the calls for sounds.
-- Then through main.lua: what the wiring reads for Lily's introduction, the travel, the fight and the connection.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Music=require('online.arrival.movie.music')
assert(Music.LENGTH==121.8 and Music.FILM==57.8 and Music.AFTER==30 and Music.LONGEST==300)
assert(Music.CROSS==4 and Music.CUT==1.5 and Music.SKIP==1)

local f
local function fake(o)
    o=o or {}
    f={t=100,did={},logs={},pak=true,there=true,joined=true,vol=0.6,stored=o.stored}
    local function did(s) f.did[#f.did+1]=s end
    local function part(name) if f.fails==name then error(name..' broke',0) end end
    local function short(path) return path:match('Arrival_(%a+)$') end
    f.music=Music.new({now=function() return f.t end,log=function(m) f.logs[#f.logs+1]=m end,
        pak=function() return f.pak end,intro=function() return f.intro end,talks=function() part('talks') return f.talks end,joined=function() return f.joined end,
        ends=function() part('ends') return f.why end,
        store={load=function() return f.stored end,save=function(p) f.stored=p end,clear=function() f.stored=nil end},
        game={wave=function(path) part('wave') return f.missing~=short(path) and short(path) or nil end,
            mute=function() part('mute') did('mute') return true end,
            unmute=function(s) did('unmute '..s) end,
            lift=function() part('lift') did('lift') return true end,
            sweep=function(path) did('sweep '..path) return not f.no_eve end,
            play=function(wave,vol,fade,from)
                part('play')
                did(('play %s %g %g %g'):format(wave,vol,fade,math.floor(from*1000+0.5)/1000))
                return {path=wave,wave=wave}
            end,
            alive=function(c) return c~=nil and f.dead~=c.wave end,
            fade=function(c,s) did(('fade %s %g'):format(c.wave,s)) end,
            set_volume=function(c,v) did(('volume %s %g'):format(c.wave,v)) end,
            volume=function() return f.vol end}})
end
local function story() local s=table.concat(f.did,', ') f.did={} return s end
local function tick() f.music.tick(f.there,f.off,f.movie) end
local function go(s) -- Frames of 50 ms with a pass each 250 ms. The volume reads are left out of the story.
    for i=1,math.floor(s*20+0.5) do
        f.t=f.t+0.05
        if i%5==0 then tick() end
        f.music.frame()
    end
    for i=#f.did,1,-1 do if f.did[i]:find('^volume') then table.remove(f.did,i) end end
end
local function start() tick() f.movie=true f.music.prepare() tick() f.music.play() end
local PLAY='play movie 0.6 0.03 0'
local function three() -- Part three with the player in control, after a skip.
    fake() start() f.music.skip() go(1) f.movie=nil go(0.25)
    assert(story()=='mute, '..PLAY..', play loop 0.6 1 0, fade movie 1' and f.stored=='loop')
end

-- from a second of the movie on (sbo arrival play): the wave from there, the loop that much earlier
fake(); tick(); f.movie=true; f.music.prepare(); tick(); f.music.play(44)
assert(story()=='mute, play movie 0.6 0.03 44'); go(77.75); assert(story()==''); go(0.1); assert(story():find('^play loop'))

-- muted before second 0, the first wave from its start, the loop from its end on, for as long as nothing ends it
fake(); tick(); assert(story()==''); f.movie=true; f.music.prepare(); assert(story()=='mute' and f.stored=='-')
tick(); f.music.prepare(); assert(story()=='mute','SB loaded more since'); go(8); assert(story()=='','nothing plays yet')
f.music.play(); assert(story()==PLAY and f.stored=='movie'); go(60); f.movie=nil; go(61.75); assert(story()=='')
go(0.05)
assert(story()=='play loop 0.6 0.03 0, fade movie 0.03' and f.stored=='loop',table.concat(f.logs,'|'))
go(200); assert(story()=='','the loop goes on')
-- a late frame starts the loop that much into itself
fake(); start(); story(); f.t=f.t+Music.LENGTH+0.2; f.music.frame(); assert(story()=='play loop 0.6 0.03 0.2, fade movie 0.03')
-- the game's volume
fake(); start(); story(); f.vol=0.3; f.t=f.t+1.9; tick(); assert(story()==''); f.t=f.t+0.1; tick()
assert(story()=='volume movie 0.3')

-- the skip: while it loads and in the film it starts part three; in part three it changes nothing
fake(); tick(); f.movie=true; f.music.prepare(); f.music.skip(); assert(story()=='mute, play loop 0.6 1 0')
f.music.skip(); go(150); assert(story()=='')
fake(); start(); go(57.7); story(); f.music.skip(); assert(story()=='play loop 0.6 1 0, fade movie 1'); go(100)
assert(story()=='','no second switch')
fake(); start(); go(57.85); story(); f.music.skip(); assert(story()=='')
fake(); start(); go(20); f.music.skip(); go(1); story(); f.music.skip(); assert(story()=='','one skip')

-- rule 1: 30 s after Lily's introduction, a crossfade of 4 s, the mute lifted once
local BACK='fade loop 4, unmute 4'
three(); f.intro='over'; go(40); assert(story()=='','one she had before counts for nothing')
f.intro='on'; go(15); f.intro='over'; go(29.75); assert(story()==''); go(0.5); assert(story()==BACK)
assert(f.stored=='loop'); go(3.5); assert(story()==''); go(0.5); assert(story()=='lift' and f.stored==nil)
go(400); assert(story()=='','once, and it never starts again')
-- played again from her page: counted anew. Closed before its end: not over
three(); f.intro='on'; go(5); f.intro='over'; go(20); f.intro='on'; go(5); f.intro='over'; go(20); assert(story()=='')
go(10.25); assert(story()==BACK)
three(); f.intro='on'; go(5); f.intro=nil; go(60); assert(story()=='')
-- a talk: down to DUCK over DIP s and back, the loop's switch and the game's slider keep it; not in the film
local function level() local v for _,s in ipairs(f.did) do v=s:match('^volume %a+ (.+)$') or v end f.did={} return tonumber(v) end
local function run(s) for _=1,math.floor(s*20+0.5) do f.t=f.t+0.05 if math.floor(f.t*20+0.5)%5==0 then tick() end f.music.frame() end end
local function near(a,b) return a and math.abs(a-b)<1e-6 end
fake() start() f.talks=true run(20) assert(near(level(),0.6),'the film keeps its volume')
f.music.skip() run(1) f.movie=nil story() run(0.6) local half=level() assert(half<0.6 and half>0.6*Music.DUCK,'no jump')
run(0.5) assert(near(level(),0.6*Music.DUCK)) f.vol=0.3 run(2.25) assert(near(level(),0.3*Music.DUCK))
f.talks=nil run(1) assert(near(level(),0.3)) f.fails='talks' run(2.25) assert(near(level(),0.3))
fake() start() run(60) f.movie=nil f.talks=true run(60) story() run(2) assert(table.concat(f.logs,'|'):find('its loop',1,true))
fake() start() run(60) f.movie=nil f.talks=true run(61.7) story() run(0.2) assert(f.did[1]==('play loop %g 0.03 0'):format(0.6*Music.DUCK),f.did[1])
-- rule 2: 5 minutes with the player in control and no introduction; one that is on is heard out
three(); go(299.5); assert(story()==''); go(0.5); assert(story()==BACK); go(4.25); assert(story()=='lift')
three(); go(290); f.intro='on'; go(60); f.intro='over'; go(29.5); assert(story()=='')
go(0.75); assert(story()==BACK)
-- rule 3: at once, over 1.5 s
local CUT='fade loop 1.5, unmute 1.5'
for what,f_does in pairs({why=function() f.why='a fight' end,joined=function() f.joined=false end,
        there=function() f.there=false end}) do
    three(); go(5); f_does(); go(0.25); assert(story()==CUT,what); go(1.25); assert(story()==''); go(0.5)
    assert(story()=='lift',what)
end
three(); f.joined=nil; go(0.25); assert(story()==CUT,'the module of the connection went off')
fake(); f.joined=false; start(); go(60); f.movie=nil; go(5); assert(story()=='mute, '..PLAY,'never connected: no end')
fake(); start(); f.why='a cutscene'; go(50); assert(story()=='mute, '..PLAY,'the movie itself ends for none of these')
f.there=false; go(0.25); assert(story()=='fade movie 1.5, unmute 1.5','but for another map')
-- rule 4: sbo off, also in the middle of a crossfade
three(); f.off=true; go(0.25); assert(story()=='fade loop 0, lift'); go(9); assert(story()=='')
three(); f.why='a fight'; go(0.5); story(); f.off=true; go(0.25); assert(story()=='fade loop 0, lift')

-- a movie that never starts (no UI, the try not written): the mute goes
fake(); tick(); f.movie=true; f.music.prepare(); go(1); f.movie=nil; go(0.25); assert(story()=='mute, lift')
-- played again while part three goes on, and in its crossfade
three(); f.movie=true; f.music.prepare(); assert(story()=='fade loop 1, unmute 1, mute'); go(3); f.music.play()
assert(story()==PLAY..', fade loop 0.03')
three(); f.why='a fight'; go(0.5); f.why=nil; story(); f.movie=true; f.music.prepare(); go(9)
assert(story()=='mute','the old end lifts nothing'); f.music.play(); assert(story():find(PLAY,1,true))

-- no pak, no wave: no mute, one line, nothing later
for _,how in ipairs({'pak','missing'}) do
    fake(); f[how]=how=='missing' and 'movie'; start(); go(10); f.music.skip(); go(10); f.music.prepare()
    assert(story()=='' and #f.logs==1 and f.stored==nil,how..': '..table.concat(f.logs,'|'))
    assert(f.logs[1]:find("no music, SB's stays",1,true),f.logs[1])
end
-- a call that fails: no music without the mute, no mute without the music, never an error
fake(); f.fails='mute'; start(); go(5); assert(story()=='lift' and f.stored==nil)
fake(); f.fails='play'; start(); go(5); assert(story()=='mute, lift')
fake(); start(); f.missing='loop'; go(122); assert(story()=='mute, '..PLAY..', fade movie 0, lift')
fake(); start(); go(5); story(); f.dead='movie'; go(0.25); assert(story()=='fade movie 0, lift','the sound is gone')
three(); f.fails='ends'; go(300); assert(story()==BACK,'a reason that cannot be read: rule 2 still ends it')
-- the mute cannot be lifted yet (the map loads): asked again, said once
three(); f.fails='lift'; f.there=false; go(5); assert(story()==CUT and f.stored=='loop'); local lines=#f.logs; go(5)
assert(#f.logs==lines); f.fails=nil; go(0.25); assert(story()=='lift' and f.stored==nil)

-- a Lua reload: the first tick with EVE there stops what plays and lifts the mute, once, before a new movie
fake({stored='movie'}); f.no_eve=true; tick(); f.music.prepare(); assert(story()=='sweep movie' and f.stored=='movie')
f.no_eve=nil; tick(); assert(story()=='sweep movie' and f.stored==nil); tick(); assert(story()=='')
f.movie=true; f.music.prepare(); assert(story()=='mute')

-- the engine over fake globals
local PUBLIC,ROOT_SET=0x1,0x40000000
local calls,objects,made={},{},{}
local function object(kind,path,t)
    t=t or {}
    function t:IsValid() return t.dead~=true end
    function t:type() return 'UObject' end
    function t:GetFullName() return kind..' '..path end
    objects[path]=t
    return t
end
local pc=object('PC','pc',{K2_GetPawn=function() return object('Pawn','pawn') end})
local game='/Engine/Transient.GameEngine_1:SBGameInstance_1'
local statics=object('S','/Script/Engine.Default__GameplayStatics')
local MIX=game..'.SBO_ArrivalMute'
local function say(...) calls[#calls+1]=table.concat({...},' ') end
function statics:SetSoundMixClassOverride(world,mix,class,vol,pitch,fade,children)
    assert(world==pc and mix==objects[MIX] and pitch==1 and children==false)
    say('class',class:GetFullName():match('%S+$'),vol,fade)
end
function statics:PushSoundMixModifier(world,mix) assert(world==pc and mix==objects[MIX]) say('push') end
function statics:PopSoundMixModifier(world,mix) assert(world==pc and mix==objects[MIX]) say('pop') end
function statics:CreateSound2D(world,wave,_,_,_,_,persist,auto)
    assert(world==pc and persist==false and auto==false)
    local path='/Game/X.X:AudioComponent_'..#made
    made[#made+1]=object('AudioComponent',path,{wave=wave,Stop=function() say('stop') end,
        SetVolumeMultiplier=function(_,v) say('volume',v) end,
        FadeIn=function(_,s,level,from,curve) say('in',s,level,from,curve) end,
        FadeOut=function(_,s,level,curve) say('out',s,level,curve) end})
    return made[#made]
end
local function class(name)
    return object('SoundClass','/Game/'..name,{GetFName=function() return {ToString=function() return name end} end})
end
local all={class('BGM_Field'),class('bgm_event'),class('Voice'),class('BGMX')}
object('Class','/Script/Engine.SoundMix')
local loads=0
object('H','/Script/AssetRegistry.Default__AssetRegistryHelpers',{GetAsset=function(_,a)
    loads=loads+1
    return a.ObjectPath==Music.MOVIE and (objects[Music.MOVIE] or object('SoundWave',Music.MOVIE)) or nil
end})
object('GI',game); local settings=object('Set','settings',{SoundBGMVolume=50,SoundMasterVolume=8})
function FName(name) return name end
function FindFirstOf(what) return what=='GameInstance' and objects[game] or what=='SBGameUserSettings' and settings end
function FindAllOf(what) assert(what=='SoundClass') return all end
function StaticConstructObject(cls,outer,name,flags,internal)
    assert(cls==objects['/Script/Engine.SoundMix'] and outer==objects[game] and flags==PUBLIC and internal==ROOT_SET)
    assert(objects[MIX]==nil,'never made over one that is there')
    say('mix')
    return object('SoundMix',game..'.'..name)
end
local U={controller=function() return pc end,valid=function(x) return x and x:IsValid() and x or nil end,
    find=function(path) return assert(objects[path],path) end,object_at=function(path) return objects[path],true end}
local function same(x,path) return x and x:IsValid() and x:GetFullName():match('^%S+ (.+)$')==path and x or nil end
local function said_calls() local s=table.concat(calls,', ') calls={} return s end
local E=Music.engine(U,same)
assert(E.wave(Music.MOVIE)==objects[Music.MOVIE] and E.wave(Music.MOVIE) and loads==1 and E.wave(Music.LOOP)==nil)
assert(E.mute()); assert(said_calls()=='mix, class /Game/BGM_Field 0.0 0.0, class /Game/bgm_event 0.0 0.0, push')
assert(E.mute()); assert(not said_calls():find('push'),'pushed once')
all[2].GetFullName=function() return 'Other /Game/other' end -- Freed: another object at its address.
E.unmute(4); assert(said_calls()=='class /Game/BGM_Field 1.0 4'); assert(E.lift() and said_calls()=='pop')
assert(E.lift()); E.unmute(4); assert(said_calls()=='','lifted once')
assert(E.volume()==0.4,E.volume())
local c=E.play(objects[Music.MOVIE],0.4,1,0.25); assert(said_calls()=='volume 0.4, in 1 1 0.25 3' and E.alive(c))
E.fade(c,Music.SWITCH); E.fade(c,4); E.fade(c,0); assert(said_calls()=='out 0.03 0 0, out 4 0 3, stop')
made[1].dead=true; E.fade(c,4); E.set_volume(c,1); assert(said_calls()=='' and not E.alive(c))
-- the next Lua load: the same mix by its name, the sound that plays stopped
E.mute(); c=E.play(objects[Music.MOVIE],1,0.03,0); said_calls()
E=Music.engine(U,same)
assert(E.sweep(c.path) and said_calls()=='stop, pop'); assert(E.sweep('-') and said_calls()=='pop')
assert(E.mute() and said_calls():find('^class.*push$'),'no second mix')
objects[MIX]=nil; assert(E.sweep(c.path) and said_calls()=='','another game run: nothing is touched')
pc.K2_GetPawn=function() end; assert(not pcall(E.sweep,c.path),'no EVE yet')

-- main.lua's wiring
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M,o
local run=Loader.run
Loader.run=function(m,list) M=m; return run(m,list) end
local was=Music.new
local ticked,frames
Music.new=function(given)
    o=given
    return {prepare=function() end,play=function() end,skip=function() end,frame=function() frames=(frames or 0)+1 end,
        tick=function(...) ticked=table.pack(...) end}
end
load_main(true)
Music.new=was
local warp='idle'
M.link.status=function() return 'mod=x steamid=7656\nengine=on warp='..warp..' me=764\nslot=online index=0\n' end
bt.me={map='/game/sbo_world/xion_p',at={X=0,Y=0,Z=0}}
loops[1].f(); quarter(); assert(frames==1 and ticked[1]==true and not ticked[2] and ticked[3]==false,'its frame and tick')
bt.me={map='/game/x',at={X=0,Y=0,Z=0}}; quarter(); assert(ticked[1]==false)
local open,seen=false,false
M.tour_intro.is_open=function() return open end
M.tour.intro.seen=function() return seen end
assert(o.intro()==nil); open=true; assert(o.intro()=='on'); open,seen=false,true; assert(o.intro()=='over')
M.off_modules['online.tour']='x'; assert(o.intro()==nil,'Lily is off'); M.off_modules['online.tour']=nil
local joined=true
M.realm.state=function() return {joined=joined} end
assert(o.joined()==true); joined=false; assert(o.joined()==false)
M.off_modules['online.mmo']='x'; assert(not o.joined()); M.off_modules['online.mmo']=nil
local guard=nil
M.chat_guard=function() return guard end
assert(o.ends()==nil); guard='a fight'; assert(o.ends()=='a fight'); warp='busy'; assert(o.ends()=='a travel or a respawn')
M.chat_guard=nil; warp='idle'; assert(o.ends()==nil and o.pak()==false)
sbo('off'); quarter(); assert(ticked[2]==true,'after sbo off too')
print('arrival_music_test ok')
