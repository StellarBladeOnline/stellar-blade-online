-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/wiring.lua through main.lua (fixture.lua): its exports set, sbo difficulty a word and sbo escalation
-- none. Then one save: tier 1 with no file, the reads of the New Game+ count (with EVE in the world only), of ending=
-- and of missions=, its file, a v1 file, tier 1 with world tiers off, a write that stopped beside it, a replay save, a
-- new game with an old file kept, Online, the player's own save and sbo off. The notices name each tier. The way home:
-- what holds her where she is (never quiet on a coop save, in a Survival Protocol run, in a scene, a load, a menu, a
-- fight, photo mode or while she is down), online.entry's entry_home and the mode line between host and members. The
-- result of a mission: given in Online only until it was seen; story.adam's shows_results() asked.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M
local run=Loader.run
Loader.run=function(state,list)
    M=state
    local there=false
    for _,name in ipairs(list) do there=there or name=='story.escalation' end
    if not there then list[#list+1]='story.escalation' end
    return run(state,list)
end
local Online=require('story.escalation.online')
local new,given=Online.new,nil
Online.new=function(o) given=o return new(o) end
load_main(true)
assert(not M.off_modules['story.escalation'],tostring(M.off_modules['story.escalation']))
-- The mission's number and the run reach story.replay: the mission save's arm and the load after a join.
do
    local got={}
    local had=M.story_replay
    M.story_replay={online=function(i,on,run) got[1]=i..' '..run on(true) return true end,
        keep=function(...) got[2]=table.concat({...},' ') return true end}
    assert(given.load(11,function(ok) got[3]=ok end,'h')==true and got[3]==true and given.keep('c','r',4,11)==true and got[1]=='11 h' and got[2]=='c r 4 11',got[2])
    M.story_replay=had
end
assert(type(M.commands.difficulty)=='function' and M.commands.escalation==nil)
local status,online='slot=main index=0 marker=none saves=main\n',false
local files,mine,code={},nil,nil
M.link.status=function() return 'mod=x steamid=7656\n'..status end
M.link.read_file=function(n) if code then return nil,'locked',code end return files[n],'none',files[n]==nil and 2 or nil end
M.link.write_file=function(n,t) files[n]=t return true end
M.link.cycles=function() return mine,{} end
M.online=function() return online end
local said={}
M.tell=function(f)
    said[#said+1]=f({escalation={raised='%s, tier %d now',mission='at %s: %d'},
        difficulty={'Dawn','Dusk','Eclipse','Abyss','Void','Extinction'}})
end
local E=M.escalation
local base=6 -- the difficulty tier the enemies fight at
M.tiers.base=function() return base end
local function settle() E.tick() clock=clock+3.1 E.tick() end
settle(); assert(E.state()=='nosave' and E.tier()==nil)
local NONE,ALL=('0'):rep(15),('1'):rep(15)
local function line(n,fresh,done,cycle)
    return 'v4 tier='..n..' cycle='..(cycle or 1)..' fresh='..fresh..' done='..done..'\n'
end
-- a coop save with no file: tier 1 at once, nothing written. The count is read only with EVE in the world
local COOP='slot=coop index=2 marker=none saves=coop\n'
status=COOP; assert(E.state()=='open' and E.tier()==1 and next(files)==nil)
local eve=bt.me
bt.me=nil; mine={count=0,difficulty=0}; status=COOP..'ending=0\nmissions=1'..NONE:sub(2)..'\n'; settle(); settle()
assert(next(files)==nil and E.missions()[1]=='open','no EVE in the world: not read')
local text=select(2,M.commands.difficulty())
assert(text:find('^difficulty: Dawn, tier 1 of 6, missions 1 open, 2 open,')
    and text:find('(New Game+ count 0, ending 0, missions=1'..NONE:sub(2)..')',1,true),text)
-- the first story run counts at tier 1
bt.me=eve; settle(); assert(files['sbo-escalation-7656-2.txt']==line(1,ALL,NONE,0) and E.missions()[1]=='fresh')
files['sbo-escalation-7656-2.txt']=line(3,NONE,NONE)
status='slot=coop index=1 marker=none saves=coop\n'; assert(E.tier()==1)
-- the missions= line: -, no line and a line of 16 are not read, 15 digits tick, the last one
-- raises the tier
mine={count=1,difficulty=0}
for _,r in ipairs({'missions=-\n','','missions=100\n','missions=1'..NONE..'\n'}) do
    status=COOP..r; settle(); assert(E.tier()==3 and files['sbo-escalation-7656-2.txt']==line(3,NONE,NONE),r)
end
local function reads(r) status=COOP..'ending=0\nmissions='..r..'\n' settle() end
reads('1'..NONE:sub(2)); assert(files['sbo-escalation-7656-2.txt']==line(3,ALL,NONE) and #said==0)
reads('21'..NONE:sub(3)); assert(said[1]=='at Eclipse: 1' and E.missions()[1]=='done' and E.missions()[2]=='fresh')
text=select(2,M.commands.difficulty())
assert(text:find('Eclipse, tier 3 of 6, missions 1 done, 2 fresh,',1,true) and text:find('missions=210000000000000)',1,true),text)
reads(('2'):rep(15)); assert(said[2]=='at Eclipse: 13' and said[3]=='Abyss, tier 4 now' and E.tier()==4)
assert(files['sbo-escalation-7656-2.txt']==line(4,NONE,NONE))
-- enemies below the tier (a guest of a host at tier 3, or world tiers off): a mission done there is never ticked
reads('1'..NONE:sub(2)); assert(E.missions()[1]=='fresh'); base=3
reads('21'..NONE:sub(3)); assert(E.missions()[1]=='open' and files['sbo-escalation-7656-2.txt']==line(4,NONE,NONE))
base=4; settle(); assert(E.missions()[1]=='open' and E.missions()[2]=='fresh' and #said==3)
M.off_modules['fight.tiers'],M.tiers='off',require('main.loader').STUB; settle(); assert(E.missions()[2]=='open')
M.off_modules['fight.tiers'],M.tiers=nil,{base=function() return base end}; base=6
files['sbo-escalation-7656-2.txt']=line(4,NONE,NONE)
-- a v1 file: tier 1, kept beside the new one
files['sbo-escalation-7656-5.txt']='v1 tier=2 last=-\n'
status='slot=coop index=5 marker=none saves=coop\n'; settle(); assert(E.tier()==1)
assert(files['sbo-escalation-7656-5.txt']==line(1,NONE,NONE) and files['sbo-escalation-7656-5.old.txt']=='v1 tier=2 last=-\n')
-- tier 1: nothing fights below it, so its missions count with world tiers off too
M.off_modules['fight.tiers'],M.tiers='off',require('main.loader').STUB
status='slot=coop index=5 marker=none saves=coop\nending=0\nmissions=1'..NONE:sub(2)..'\n'; settle()
assert(files['sbo-escalation-7656-5.txt']==line(1,ALL,NONE))
M.off_modules['fight.tiers'],M.tiers=nil,{base=function() return base end}
-- a replay save in slot 5: the tier and the file of the save it came from, slot 5's own file untouched
local FIVE='sbo-escalation-7656-4.txt'
local function replayed(from,r)
    status='slot=coop index=4 marker=none saves=coop\nreplay=ready quest=held asks=1 from='..from..'\nending=0\nmissions='..r..'\n'
    settle()
end
files[FIVE],files['sbo-escalation-7656-0.txt']=line(6,ALL,NONE),line(2,NONE,NONE); mine={count=0,difficulty=0}
replayed('0','111000000000000'); assert(E.tier()==2 and E.missions()[1]=='fresh' and E.missions()[3]=='fresh')
assert(select(2,M.commands.difficulty()):find(', a replay of coop save 0)',1,true),select(2,M.commands.difficulty()))
replayed('0','211000000000000'); assert(E.missions()[1]=='done' and said[#said]=='at Dusk: 1')
assert(files['sbo-escalation-7656-0.txt']==line(2,'100000000000000','100000000000000') and files[FIVE]==line(6,ALL,NONE))
-- its page: the game's title of each mission that is one whole quest, SBO's name of the others. Asked again only until
-- it is there. The slot is that of the save the replay came from.
local asked,title={},nil
M.game_words=function(k,path) asked[#asked+1]=path..' '..k return title end
local words=setmetatable({names=setmetatable({},{__index=function() return 'area' end}),mission_open='slot %d',
    mission_replay='slot %d replay %d',mission_end='end %d'},{__index=function(_,k) return k end})
local function shown() return M.escalation_page.rows({escalation=words,difficulty={'Dawn','Dusk','Eclipse','Abyss','Void','Extinction'}}) end
assert(shown()[1].label=='tier' and shown()[3].label=='1  area' and shown()[3].select()==true)
assert(select(2,shown()[3].select())=='is_done' and select(2,shown()[6].select())=='slot 1')
local QUESTS='/Game/Local/Localize/QuestStringTable.QuestStringTable Quest_Epic_'
assert(#asked%4==0 and asked[1]==QUESTS..'04_Title' and asked[2]==QUESTS..'08_Title')
assert(asked[3]==QUESTS..'Hidden' and asked[4]==QUESTS..'12_Title')
title='Chapter'; assert(#shown()==17 and shown()[6].label=='4  Chapter' and shown()[14].label=='12  Chapter')
assert(shown()[3].label=='1  area' and shown()[7].label=='5  area' and shown()[17].label=='15  area','the parts and the finales: SBO names')
asked={}; assert(shown()[11].label=='9  Chapter' and #asked==0,'each title is looked up once')
-- the name export: the game's title where there is one, else SBO's name in the player's language
assert(E.name(12)=='Chapter' and E.name(1)==M.words().escalation.names[1] and E.name(1):find('Abaddon',1,true))
-- an old mark names no save: it counts for nobody. Neither for slot 5
replayed('?','111000000000000'); assert(E.tier()==nil and E.state()=='nosave' and files[FIVE]==line(6,ALL,NONE))
assert(select(2,M.commands.difficulty()):find(', a replay of an unknown save)',1,true))
-- a save it came from with no file: tier 1, the mission done writes its first file
replayed('3','111000000000000'); assert(E.tier()==1 and not files['sbo-escalation-7656-3.txt'])
replayed('3','211000000000000')
assert(files['sbo-escalation-7656-3.txt']==line(1,'100000000000000','100000000000000',0))
files['sbo-escalation-7656-3.txt']=nil
-- another game in slot 5 with the mark beside it: its own file. A new game there (count 0, mission 1 held and not
-- done): tier 1 again, the old file kept as .old.txt, or as .old2.txt when that one is there
files['sbo-escalation-7656-4.old.txt']='x\n'
replayed('-','120000000000000')
assert(files['sbo-escalation-7656-4.old2.txt']==line(6,ALL,NONE) and files['sbo-escalation-7656-4.old.txt']=='x\n')
assert(E.tier()==1 and files[FIVE]==line(1,'10'..('1'):rep(13),NONE,0))
files[FIVE]=nil
status=COOP
-- Online, sbo off and the player's own save: nil
-- The page: none without SP or without world.raids, shown without SP's raid lines, none in Online.
local function title() return M.escalation_page.title({escalation={title='E'}}) end
assert(title()==nil,'no SP: no page')
M.sp.installed=function() return true end
assert(title()=='E' and M.raid_page.title({raids={title='R'}})==nil,'this catalogue has no raid line')
M.off_modules['world.raids']='off'; assert(title()==nil); M.off_modules['world.raids']=nil
online=true; assert(E.tier()==nil and M.escalation_page.title({escalation={title='E'}})==nil); online=false
-- Online with the SBO server's mission record (online.lua): its tier and marks, a start; never the coop file's, no
-- missions() (the server grants mission XP). Off Online the coop file's again; start refuses there.
do
    local entry_api,calls=M.entry_api,{}
    M.entry_api={busy=function() return false end,ready=function() return true end,
        character=function() return '0123456789abcdef' end,
        call=function(verb,path,body,done) calls[#calls+1]={path=path,body=body,done=done} return true end}
    online=true
    E.tick()
    assert(calls[1] and calls[1].path=='/v1/me/missions?character=0123456789abcdef')
    calls[1].done(200,{tier=3,marks={ALL,ALL,NONE,NONE,NONE,NONE},open={1,2},framing=false})
    assert(E.tier()==3 and E.top()==3 and E.state()=='open' and E.done_at(5,2)==true and E.done_at(5,3)==false)
    assert(E.open(2)==true and E.open(3)==false and E.missions()==nil and E.framing()==false)
    assert(E.start(1,3,function() end)==true and calls[2].path=='/v1/me/missions/start')
    -- The result of a mission: the record's here, nothing off Online.
    local entry_home=M.entry_home
    M.entry_home={plays=function() return 1 end}
    calls[2].done(201,{run='00000000000000aa',mission=1,tier=3})
    for _,r in ipairs({'1','2'}) do
        status='missions='..r..NONE:sub(2)..'\n' clock=clock+3 E.tick()
        local c=calls[#calls]
        if c.path:find('character=',1,true) then
            c.done(200,{tier=3,marks={ALL,ALL,NONE,NONE,NONE,NONE},open={1,2},framing=false,
                run={run='00000000000000aa',mission=1,tier=3,step=0}})
        end
    end
    assert(calls[#calls].path=='/v1/me/missions/done',calls[#calls].path)
    calls[#calls].done(200,{verdict='ok',tier=3,run_tier=3,xp=1200,first=true,open={1,2},framing=false,
        marks={ALL,ALL,'1'..NONE:sub(2),NONE,NONE,NONE}})
    assert(E.result().run=='00000000000000aa' and E.result().xp==1200)
    online=false assert(E.result()==nil) online=true
    assert(E.result()) E.result_seen('00000000000000aa') assert(E.result()==nil)
    M.entry_home,status=entry_home,COOP
    online=false
    assert(E.tier()==4 and E.framing()==nil and select(2,E.start(1,1,function() end))=='online')
    M.entry_api=entry_api
end
assert(E.tier()==4 and M.escalation_page.title({escalation={title='E'}})=='E')
-- The way home: what holds her.
do
    local kept={M.sp_party,M.sp_world,M.kit,M.hud_shown,M.open_screen,status}
    local Player=require('core.player')
    local her,engaged=Player.her,Player.engaged
    local now
    Player.her=function() return {IsAttachedToLevelSequenceWithoutPlayable=function() return now.held end} end
    Player.engaged=function(_,r) assert(r==3000) return now.fight end
    M.sp_party={in_run=function() return now.run end}
    M.sp_world={busy=function() return now.trip end}
    M.kit={paused=function() return now.paused end,menu_held=function() return now.menu end}
    M.open_screen=function() return now.screen end
    local ONLINE='slot=online index=0 marker=none saves=online\n'
    local function quiet(t)
        now=t
        M.hud_shown=not t.photo
        status=(t.slot or ONLINE)..'engine='..(t.engine or 'on fight=waiting warp=idle me=1 bike_life=1 theater=none')..'\n'
            ..(t.over and 'mission_end=held\n' or 'mission_end=none\n')
        assert(given.held()==(t.over==true))
        return given.quiet()
    end
    assert(quiet({})==true)
    assert(quiet({engine='on warp=idle theater=fault'})==true,'an unread theater holds nobody for ever')
    for name,t in pairs({coop={slot='slot=coop index=2 marker=none saves=coop\n'},
        own={slot='slot=main index=0 marker=none saves=main\n'},run={run=true},trip={trip='a trip is on'},
        warp={engine='on warp=busy theater=none'},unread={engine='off'},photo={photo=true},
        down={engine='on warp=idle bike_life=2 theater=none'},scene={engine='on warp=idle theater=MV_Outro'},
        unnamed={engine='on warp=idle theater=-'},held={held=true},paused={paused=true},menu={menu=true},
        screen={screen={}},fight={fight=true}}) do
        local ok,why=quiet(t)
        assert(ok==false and type(why)=='string',name)
    end
    -- After an ending its paused film, the hidden HUD and the fight do not hold her. The rest does.
    assert(quiet({over=true,photo=true,paused=true,held=true,fight=true,
        engine='on warp=idle bike_life=2 theater=MV_Outro'})==true)
    for name,t in pairs({coop={slot='slot=coop index=2 marker=none saves=coop\n'},run={run=true},trip={trip='a trip is on'},
        warp={engine='on warp=busy theater=none'},menu={menu=true},screen={screen={}}}) do
        t.over=true
        assert(quiet(t)==false,name)
    end
    M.off=true assert(quiet({})==false and quiet({over=true})==false) M.off=false
    Player.her=function() error('no EVE') end
    assert(quiet({})==false)
    Player.her,Player.engaged=her,engaged
    M.sp_party,M.sp_world,M.kit,M.hud_shown,M.open_screen,status=table.unpack(kept,1,6)
    -- online.entry's entry_home, nil while that module is off. The host's word goes to the session and comes from it.
    local entry_home=M.entry_home
    M.entry_home={}
    assert(given.home()==M.entry_home)
    M.off_modules['online.entry']='off' assert(given.home()==nil) M.off_modules['online.entry']=nil
    M.entry_home=entry_home
    -- story.adam's answer whether his results page can show: none while that module is off or has none.
    local adam=M.adam
    M.adam=require('main.loader').STUB assert(not given.shows())
    M.adam={} assert(not given.shows())
    M.adam={shows_results=function() return true end} assert(given.shows()==true)
    M.adam=adam
    local line,take=M.link.mode_line,M.link.take_mode
    local sent
    M.link.mode_line=function(...) sent=table.concat({...},' ') return true end
    M.link.take_mode=function(word) return {{from='1',text=word}} end
    assert(given.send('00000000000000aa')==true and sent=='missionhome 00000000000000aa')
    assert(given.heard()[1].text=='missionhome')
    M.link.mode_line,M.link.take_mode=line,take
end
M.off=true; assert(E.tier()==nil and E.missions()==nil); M.off=false
-- a write that stopped after the remove: the whole text beside it counts; a torn one is no file
files['sbo-escalation-7656-3.txt.tmp']=line(2,ALL,NONE)
status='slot=coop index=3 marker=none saves=coop\n'; assert(E.tier()==2)
files['sbo-escalation-7656-4.txt.tmp']='v2 ti'
status='slot=coop index=4 marker=none saves=coop\n'; assert(E.state()=='open' and E.tier()==1)
-- a file there that cannot be read: kept, then read a second later
code=13; status='slot=coop index=2 marker=none saves=coop\n'; assert(E.state()=='broken'); code=nil
clock=clock+1; assert(E.tier()==4)
-- the file gone and the text beside it held by another program: read again, never taken for no file
local read=M.link.read_file
M.link.read_file=function(n) if n:find('%.tmp$') then return nil,'locked',13 end return nil,'none',2 end
status='slot=coop index=3 marker=none saves=coop\n'; assert(E.state()=='broken')
M.link.read_file=read; clock=clock+1; assert(E.tier()==2)
io.stdout:write('story.escalation wiring_test ok\n')
