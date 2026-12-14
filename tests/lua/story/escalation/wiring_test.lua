-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/wiring.lua through main.lua (fixture.lua): its exports set, sbo escalation a word. Then one save:
-- the reads of the New Game+ count, of ending= and of missions=, its file, a v1 file, a write that stopped beside it,
-- a replay save, Online, the player's own save and sbo off.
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
load_main(true)
assert(not M.off_modules['story.escalation'],tostring(M.off_modules['story.escalation']))
assert(type(M.commands.escalation)=='function')
local status,online='slot=main index=0 marker=none saves=main\n',false
local files,mine,code={},nil,nil
M.link.status=function() return 'mod=x steamid=7656\n'..status end
M.link.read_file=function(n) if code then return nil,'locked',code end return files[n],'none',files[n]==nil and 2 or nil end
M.link.write_file=function(n,t) files[n]=t return true end
M.link.cycles=function() return mine,{} end
M.online=function() return online end
local said={}
M.tell=function(f) said[#said+1]=f({escalation={raised='tier %d now',mission='at %d: %d'}}) end
local E=M.escalation
local base=6 -- the escalation tier the enemies fight at
M.tiers.base=function() return base end
local function settle() E.tick() clock=clock+3.1 E.tick() end
settle(); assert(E.state()=='nosave' and E.tier()==nil)
-- the story: not read without both reads, unfinished with count 0 and ending 0, finished by either
local COOP='slot=coop index=2 marker=none saves=coop\n'
for _,c in ipairs({{nil,nil,'wait'},{0,nil,'wait'},{nil,'0','wait'},{0,'0','unfinished'},{1,nil,'ready'},{1,'0','ready'},
    {0,'1','ready'},{nil,'1','ready'}}) do
    mine,status=c[1] and {count=c[1],difficulty=0},COOP..(c[2] and 'ending='..c[2]..'\n' or '')
    settle(); assert(E.state()==c[3],tostring(c[1])..' '..tostring(c[2])..': '..E.state())
    local text=select(2,M.commands.escalation())
    assert(text:find('New Game+ count '..(c[1] or 'not read')..', ending '..(c[2] or 'not read')..', missions not read',1,true),text)
end
local eve=bt.me
bt.me=nil; settle(); assert(E.state()=='wait','no EVE in the world: not read'); bt.me=eve; settle()
local NONE,ALL=('0'):rep(14),('1'):rep(14)
local function line(n,fresh,done,cycle)
    return 'v2 tier='..n..' cycle='..(cycle or 1)..' fresh='..fresh..' done='..done..'\n'
end
assert(M.commands.escalation('open') and E.tier()==1 and files['sbo-escalation-7656-2.txt']==line(1,NONE,NONE,0),'the count is not read: 0')
files['sbo-escalation-7656-2.txt']=line(3,NONE,NONE)
status='slot=coop index=1 marker=none saves=coop\n'; assert(E.tier()==nil)
-- the missions= line: - and no line are not read, 14 digits tick, the last one raises the tier
mine={count=1,difficulty=0}
for _,r in ipairs({'missions=-\n','','missions=100\n'}) do
    status=COOP..r; settle(); assert(E.tier()==3 and files['sbo-escalation-7656-2.txt']==line(3,NONE,NONE),r)
end
local function reads(r) status=COOP..'ending=0\nmissions='..r..'\n' settle() end
reads('1'..NONE:sub(2)); assert(files['sbo-escalation-7656-2.txt']==line(3,ALL,NONE) and #said==0)
reads('21'..NONE:sub(3)); assert(said[1]=='at 3: 1' and E.missions()[1]=='done' and E.missions()[2]=='fresh')
local text=select(2,M.commands.escalation())
assert(text:find('tier 3 of 6, missions 1 done, 2 fresh,',1,true) and text:find('missions=21000000000000)',1,true),text)
reads(('2'):rep(14)); assert(said[2]=='at 3: 14' and said[3]=='tier 4 now' and E.tier()==4)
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
-- a replay save in slot 5: the tier and the file of the save it came from, slot 5's own file untouched
local FIVE='sbo-escalation-7656-4.txt'
local function replayed(from,r)
    status='slot=coop index=4 marker=none saves=coop\nreplay=ready quest=held asks=1 from='..from..'\nending=0\nmissions='..r..'\n'
    settle()
end
files[FIVE],files['sbo-escalation-7656-0.txt']=line(6,ALL,NONE),line(2,NONE,NONE); mine={count=0,difficulty=0}
replayed('0','01000000000000'); assert(E.tier()==2 and E.missions()[2]=='fresh')
assert(select(2,M.commands.escalation()):find(', a replay of coop save 0)',1,true),select(2,M.commands.escalation()))
replayed('0','02000000000000'); assert(E.missions()[2]=='done' and said[#said]=='at 2: 1')
assert(files['sbo-escalation-7656-0.txt']==line(2,'01000000000000','01000000000000') and files[FIVE]==line(6,ALL,NONE))
-- its page: the game's title of each main quest, the story's end by its last chapter's. Asked again only until it is
-- there. The slot is that of the save the replay came from.
local asked,title={},nil
M.game_words=function(k,path) asked[#asked+1]=path..' '..k return title end
local words=setmetatable({areas=setmetatable({},{__index=function() return 'area' end}),mission_open='slot %d',
    mission_replay='slot %d replay %d',mission_end='end %d'},{__index=function(_,k) return k end})
local function shown() return M.escalation_page.rows({escalation=words}) end
assert(shown()[3].label=='1  area' and shown()[3].select()==true and select(2,shown()[3].select())=='slot 1')
local QUESTS='/Game/Local/Localize/QuestStringTable.QuestStringTable Quest_Epic_'
assert(asked[1]==QUESTS..'01_Title' and asked[13]==QUESTS..'13_Title' and asked[14]==QUESTS..'14_1_Title')
title='Chapter'; assert(shown()[16].label=='14  Chapter')
asked={}; assert(shown()[3].label=='1  Chapter' and #asked==0,'each title is looked up once')
-- an old mark names no save: it counts for nobody. Neither for slot 5
replayed('?','01000000000000'); assert(E.tier()==nil and E.state()=='nosave' and files[FIVE]==line(6,ALL,NONE))
assert(select(2,M.commands.escalation()):find(', a replay of an unknown save)',1,true))
-- a save it came from with Escalation closed: nothing is written
replayed('3','01000000000000'); replayed('3','02000000000000')
assert(E.tier()==nil and not M.commands.escalation('open') and not files['sbo-escalation-7656-3.txt'])
-- another game in slot 5 with the mark beside it: its own file
replayed('-','12000000000000'); assert(files[FIVE]==line(6,ALL,NONE)) -- its story is not finished
mine={count=1,difficulty=0}; settle(); assert(E.tier()==6 and files[FIVE]==line(6,ALL,'01000000000000'))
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
assert(E.tier()==4 and M.escalation_page.title({escalation={title='E'}})=='E')
M.off=true; assert(E.tier()==nil and E.missions()==nil); M.off=false
-- a write that stopped after the remove: the whole text beside it counts; a torn one is no file
files['sbo-escalation-7656-3.txt.tmp']=line(2,ALL,NONE)
status='slot=coop index=3 marker=none saves=coop\n'; assert(E.tier()==2)
files['sbo-escalation-7656-4.txt.tmp']='v2 ti'
status='slot=coop index=4 marker=none saves=coop\n'; assert(E.state()=='wait')
-- a file there that cannot be read: kept, then read a second later
code=13; status='slot=coop index=2 marker=none saves=coop\n'; assert(E.state()=='broken'); code=nil
clock=clock+1; assert(E.tier()==4)
-- the file gone and the text beside it held by another program: read again, never taken for no file
local read=M.link.read_file
M.link.read_file=function(n) if n:find('%.tmp$') then return nil,'locked',13 end return nil,'none',2 end
status='slot=coop index=3 marker=none saves=coop\n'; assert(E.state()=='broken')
M.link.read_file=read; clock=clock+1; assert(E.tier()==2)
io.stdout:write('story.escalation wiring_test ok\n')
