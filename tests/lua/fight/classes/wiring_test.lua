-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/wiring.lua through main.lua (fixture.lua): the module is on, its exports are set, sbo class is a word
-- and its page is on the SBO menu's Modes tab on a coop save. One file a coop save, kept over a Lua reload. No class
-- and no page on the player's own save, in Online, before the Steam link, after sbo off; with no native link sbo class
-- still answers. The tools' rows (export class_rows) are ticked at each 250 ms pass with sbo off's flag and asked at
-- the title only, with whether the save files are the coop ones.
-- A tool used through main.lua: one effect ID on EVE, its cooldown taken down by the passes unless the game is paused,
-- a refusal said on screen in the menu's words. Off in a race, a match lobby, the SBO lobby, the PvP test, with the
-- rifle out, on the bike, with EVE down, in a warp and in a cutscene. The tier band from world tiers, the raid and the
-- Survival Protocol run. A module of these that is off bars nothing.
-- The class wheel through main.lua on the kit's real wheel: sbo class wheel and classes.open, a tool chosen by mouse
-- and by pad, the seconds on it, closed with the rifle out, EVE down or a cutscene, each refusal said.
-- The grenade button held (wheel/button.lua): asked of the native part only where the tools are on, it opens the wheel
-- and its release uses the slot pointed at; the grenades page with the game's names; the game's own button while SBO's
-- UI is off or its wheel did not build; the locked enemy's row; the Mending field's shows kept.
-- The progress file of a save (fight/classes/progress/): its nodes change the tools, its XP comes from the ledger of
-- Survival Protocol and from tools in a fight, under escalation's tier. No read or write in a frame. A damaged file is
-- never written over. Survival Protocol or escalation off: no tool changes and nothing is lost.
-- The class tree page on the Modes tab under the class page and sbo class tree, take and reset: the file they write.
-- The four Burst buttons (burst/): the class's skills on them, a start, the gauge opened, sbo class burst, EVE's own
-- again wherever the tools are off, after sbo off and with an older native part.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local W=require('ui.text').en
local M
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
local files,status={},''
local function load(link)
    load_main(link)
    assert(not M.off_modules['fight.classes'],tostring(M.off_modules['fight.classes']))
    if not M.link then return end
    M.link.status=function() return status end
    M.link.read_file=function(n) return files[n] end
    M.link.write_file=function(n,text) files[n]=text; return true end
end
local COOP='mod=x steamid=7656\nslot=coop index=2 marker=none saves=coop\n'
status=COOP
load(true)
assert(M.classes~=Loader.STUB and M.classes_page~=Loader.STUB and M.class_tree_page~=Loader.STUB
    and type(M.commands.class)=='function')
assert(M.classes.state()==nil and M.classes_page.title(W)=='Class' and M.class_tree_page.title(W)==nil)
assert(M.run('class','pick','lancer')==true and M.classes.state()=='lancer')
assert(files['sbo-class-7656-2.txt']=='v1 class=lancer\n')
-- the Mending field's shows are kept loaded
local Keep,shows=require('core.keep'),require('fight.classes.classes').SHOWS
assert(#shows==13)
for _,p in ipairs(shows) do assert(Keep.path_ok(p) and Keep.wanted(p),p) end
assert(not table.concat(printed,'|'):find('paths kept already',1,true),'The keep has room for them')
-- the page stands on the Modes tab
local modes
for _,tab in ipairs(M.hub_tabs()) do if tab.id=='modes' then modes=tab end end
assert(modes.title(W)==W.hub.tabs.modes and M.class_tree_page.title(W)=='Class tree')
-- another coop save, then the first again after a Lua reload
status=COOP:gsub('index=2','index=0')
assert(M.classes.state()==nil and M.run('class','pick','tachyon')==true)
assert(files['sbo-class-7656-0.txt']=='v1 class=tachyon\n')
status=COOP
load(true)
assert(M.classes.state()=='lancer')
-- where classes are off: the state says why, the page has no title and nothing is written
local function refused(why,text)
    local id,no=M.classes.state()
    assert(id==nil and no==why,tostring(no))
    assert(M.classes_page.title(W)==nil and M.class_tree_page.title(W)==nil)
    local ok,no2=M.classes.pick('vitalist')
    assert(ok==false and no2==why)
    local ran,said=M.run('class','pick','vitalist')
    assert(ran==false and said:find(text,1,true),said)
end
status='mod=x steamid=7656\nslot=main index=2 marker=none saves=main\n'
refused('save','coop save only')
status='mod=x steamid=7656\nslot=online index=0 marker=none saves=online\n'
refused('online','is refused in Online')
status=COOP:gsub('saves=coop','saves=online') -- The Online save's name in use until the game restarts.
refused('online','is refused in Online')
status='slot=coop index=2 marker=none saves=coop\n'
refused('link','Steam link')
assert(files['sbo-class-7656-2.txt']=='v1 class=lancer\n')
status=COOP
M.off=true
refused(M.OFF,M.OFF)
M.off=false
-- The tools' rows
load(true)
local rows=M.class_rows
assert(rows and rows~=Loader.STUB and rows.ready()==false)
local ticks,titles={},{}
rows.tick=function(off) ticks[#ticks+1]=off end
rows.title=function(shown,coop) titles[#titles+1]={shown,coop} end
quarter()
assert(#ticks==1 and ticks[1]==false,tostring(ticks[1]))
assert(#titles==0 or titles[#titles][1]==false,'no title')
at_title,saves_info=true,{saves='coop'}
quarter()
assert(#ticks==2 and titles[#titles][1]==true and titles[#titles][2]==true)
saves_info={saves='main'}
quarter()
assert(titles[#titles][1]==true and titles[#titles][2]==false)
local before=#titles
M.off=true
quarter()
assert(ticks[#ticks]==true and #titles==before,'asked after sbo off')
M.off=false
at_title,saves_info=false,{}
-- The tools, over EVE, her controller and the characters about her (core/player.lua)
local Player=require('core.player')
local asks,metres={},nil
local enemy_near,in_sequence=true,false
Player.her=function() return {IsAttachedToLevelSequenceWithoutPlayable=function() return in_sequence end} end
Player.controller=function()
    return {ServerRequest_Cheat=function(_,guid,_,word,id) asks[#asks+1]=guid..' '..word..' '..id end}
end
Player.enemy=function(_,cm) metres=cm; return enemy_near end
local READY='engine=on peers=0 warp=idle me=228 bike_life=1\n'
status=COOP..READY
friend_linked=false
load(true)
M.class_rows.ready=function() return true end
local function no(why,i,n)
    local count,ask_count=#said,#asks
    local ok,key,seconds=M.classes.use(i or 1)
    assert(ok==false and key==why and seconds==n,tostring(key)..' '..tostring(seconds))
    assert(#asks==ask_count,why..': asked')
    assert(#said==count+1 and said[#said]==W.classes['why_'..why]:format(n),tostring(said[#said]))
end
assert(M.classes.pick('descender')==true)
assert(M.run('class','tool','2')==true)
assert(#asks==1 and asks[1]=='228 SBApplyEffectMe 9101044' and metres==900,tostring(metres))
no('wait',2,30); no('wait',1,1)
local ok,why,left=M.classes.pick('lancer')
assert(ok==false and why=='cooling' and left==30)
for _=1,8 do quarter() end
no('wait',2,28)
kit_paused=true
for _=1,8 do quarter() end
kit_paused=false
no('wait',2,28)
assert(M.run('class','ready')==true and M.classes.pick('lancer')==true)
enemy_near=false; no('enemy'); enemy_near=true
-- no other class in a fight within 30 m, from the console or the page; an EVE who cannot be read bars nothing
Player.engaged=function(_,cm) assert(cm==3000); return true end
local ran,words=M.run('class','pick','vitalist')
assert(ran==false and words:find(W.classes.why_fight,1,true) and M.classes.state()=='lancer',words)
Player.engaged=function() error('unread') end
assert(M.classes.pick('vitalist')==true)
Player.engaged=function() return false end
assert(M.classes.pick('lancer')==true)
-- another coop save: the cooldowns of this one do not hold back a first class there
assert(M.classes.use(1)==true and select(2,M.run('class')):find('Scanner 35 s: ready in 35 s',1,true))
status=COOP:gsub('index=2','index=4')..READY
assert(M.classes.state()==nil and M.classes.pick('lancer')==true and M.classes.use(1)==true)
status=COOP..READY -- The first save again, read by sbo class alone.
assert(select(2,M.run('class')):find('Scanner 35 s: ready;',1,true))
assert(select(2,M.run('class')):find('^class: lancer %(Scanner 35 s: ready; Long shot 35 s: ready%), rows in, '
    .."grenade button: the game's %(not read yet%), Burst buttons: 1 own, 2 own, 3 own, 4 own %(no burst line yet%), "
    ..'band a$'))
-- where the tools are off
local function swap(of,name,value,key)
    local was=of[name]
    of[name]=function() return value end
    no(key)
    of[name]=was
end
swap(M.race,'armed',true,'mode')
swap(M.sbo,'in_lobby',true,'mode')
swap(M.gun,'out',true,'rifle')
swap(M,'riding',true,'bike')
swap(M.class_rows,'ready',false,'rows')
for _,state in ipairs({'open','countdown','playing'}) do
    link_match={state=state,mode='scoreattack'}; no('mode')
end
link_match=nil
status=COOP..READY..'fight=on mode=pvp proxy=1\n'; no('mode')
for _,line in ipairs({'engine=on warp=busy me=228 bike_life=1\n','engine=on warp=idle me=228 bike_life=3\n',
        'engine=on warp=idle me=0\n',''}) do
    status=COOP..line; no('eve')
end
-- a cutscene: SB's theater, named or not, or EVE held by a level sequence. A theater read that faulted bars nothing.
for _,scene in ipairs({'LS_Boss_Intro','-'}) do
    status=COOP..READY:gsub('\n',' theater='..scene..'\n'); no('eve')
end
status=COOP..READY
in_sequence=true; no('eve'); in_sequence=false
for _,scene in ipairs({'none','fault'}) do
    status=COOP..READY:gsub('\n',' theater='..scene..'\n')
    assert(M.classes.use(1)==true and M.run('class','ready')==true,scene)
end
status=COOP..READY
-- searching for a match changes nothing
link_match={state='searching',mode='ffa'}
assert(M.classes.use(1)==true and asks[#asks]=='228 SBApplyEffectMe 9101051')
link_match=nil
-- the tier band: world tiers near, the raid boss, the run of Survival Protocol (no tier read: band c)
M.run('class','ready')
local function band(letter)
    local _,line=M.run('class')
    assert(line:find(', band '..letter..'$'),line)
end
local near,raid,run_in,run_tier=M.tiers.near,M.raid.tier,M.sp_party.in_run,M.sp_party.tier
M.tiers.near=function(m) assert(m==30); return 3 end; band('b')
M.raid.tier=function() return 5 end; band('c')
M.tiers.near,M.raid.tier=near,raid; band('a')
M.sp_party.in_run=function() return true end
M.sp_party.tier=function() return 4 end; band('b')
M.sp_party.tier=function() end; band('c')
M.sp_party.in_run,M.sp_party.tier=run_in,run_tier
-- a friend linked: the test words are refused, the tools run
friend_linked=true
assert(M.run('class','ready')==false and M.run('class','band','c')==false and M.classes.use(2)==true)
friend_linked=false
-- the class wheel
M.run('class','ready')
in_world,kit_ready=true,true
quarter()
local function frame() clock=clock+0.2; loops[1].f() end
local function ring(i) return kit_views.wheel.sets[3].names[i].s end
local function wheel_up() return M.wheel.is_open() and kit_shown.wheel==true end
assert(M.run('class','wheel')==true and wheel_up() and kit_views.wheel.name.s=='Lancer')
assert(ring(1)=='Scanner: ready' and ring(2)=='Long shot: ready' and not kit_views.wheel.sets[3].names[3].on)
assert(kit_views.wheel.labels[1].s=='','No release hint from the console')
assert(M.run('class','wheel')==false and wheel_up(),'Open once')
-- no button holds it: it stays, then a left click uses the tool under the mouse
frame(); frame()
assert(wheel_up())
local asked=#asks
wh.mouse={1920+200,1080+150}; frame()
assert(kit_views.wheel.name.s=='Long shot: ready',kit_views.wheel.name.s)
key('LEFT_MOUSE_BUTTON')
assert(not M.wheel.is_open() and #asks==asked+1 and asks[#asks]=='228 SBApplyEffectMe 9101053')
frame(); frame(); assert(not kit_input,'The game has its input again')
-- the opener's button: the seconds move, the stick points, its release uses; the input waits for the button
for _=1,8 do quarter() end
local down=true
local function held() return down end
assert(M.classes.open('pad',held)==true)
local seconds=tonumber(ring(2):match('^Long shot: (%d+) s$'))
assert(seconds>20 and seconds<35,ring(2))
for _=1,4 do quarter() end
assert(wheel_up() and ring(2)==('Long shot: %d s'):format(seconds-1),ring(2))
wh.stick=1; frame(); down=false; frame()
assert(not M.wheel.is_open() and asks[#asks]=='228 SBApplyEffectMe 9101051')
wh.stick=0; frame(); frame()
-- a tool that cools down: chosen, it says so and asks nothing
down,asked=true,#asks
assert(M.classes.open('pad',held)==true)
wh.stick=1; frame()
pd.q[#pd.q+1]=5; loops[1].f() -- A
assert(not M.wheel.is_open() and #asks==asked and fed():find('^This tool is ready again in'),fed())
frame(); assert(kit_input,'The button is still down')
down=false; frame(); frame(); assert(not kit_input)
wh.stick=0
-- closed by what stops the tools, nothing used
down=true
assert(M.classes.open('pad',held)==true)
local out=M.gun.out
M.gun.out=function() return true end
quarter(); frame()
assert(not M.wheel.is_open() and #asks==asked,'The rifle out')
local opened,no_wheel=M.classes.open('pad',held)
assert(opened==false and no_wheel=='rifle' and fed()==W.classes.why_rifle)
M.gun.out=out
down=false; frame(); frame(); down=true
assert(M.classes.open('pad',held)==true)
status=COOP..'engine=on peers=0 warp=idle me=228 bike_life=3\n'
quarter(); frame()
assert(not M.wheel.is_open() and #asks==asked,'EVE down')
opened,no_wheel=M.classes.open('pad',held)
assert(opened==false and no_wheel=='eve')
status=COOP..READY
down=false; frame(); frame(); down=true
assert(M.classes.open('pad',held)==true)
wh.stick=1; frame()
status=COOP..READY:gsub('\n',' theater=LS_Boss_Intro\n')
quarter(); frame()
assert(not M.wheel.is_open() and #asks==asked,'A cutscene')
opened,no_wheel=M.classes.open('pad',held)
assert(opened==false and no_wheel=='eve')
wh.stick,status=0,COOP..READY
down=false; frame(); frame()
kit_paused=true
opened,no_wheel=M.classes.open('pad',held)
assert(opened==false and no_wheel=='wheel' and fed()==W.classes.why_wheel)
kit_paused=false
-- the grenade button: no class, the button is the game's; a class, the native part is asked for the player's buttons
local Keys=require('fight.classes.wheel.keys')
Keys.read=function() return {pad=2,keys={82,0},no={}} end
load(true)
M.class_rows.ready=function() return true end
in_world,kit_ready=true,true
local function tools_asked()
    local list={}
    for _,line in ipairs(_G.asked) do if line:find('^tool ') then list[#list+1]=line end end
    return list
end
files['sbo-class-7656-2.txt']=nil
quarter(); frame()
assert(M.classes.state()==nil and #tools_asked()==0)
assert(M.classes.pick('lancer')==true)
quarter(); quarter()
assert(#tools_asked()==1 and tools_asked()[1]=='tool on 2 82 0')
-- held on the pad it opens the wheel on the tools; LB or RB turns to the grenades; the release selects the one pointed
-- at, by its index in the game's wheel
status=COOP..READY..'tool=armed sel=0 items=0:PulseGrenade:3,4:B_Grenade:1\n'
local Unreal,named=require('core.unreal'),{} -- The game's item names; one it does not know shows its row's name.
Unreal.game_text=function(key,path)
    if path~='/Game/Local/Localize/ItemStringTable.ItemStringTable' then return nil end -- The feed's words.
    named[#named+1]=key
    return key=='Item_PulseGrenade_Name' and 'Pulse Grenade' or nil
end
assert(select(2,M.run('class')):find(', grenade button: opens the class wheel, ',1,true))
ct.tool={1}; frame()
assert(wheel_up() and ring(1)=='Scanner: ready')
ct.tool={3}; pd.q={9}; loops[1].f()
assert(ring(1)=='Pulse Grenade x3' and ring(2)=='B_Grenade x1',ring(1))
wh.stick=25; ct.tool={3}; frame() -- Slot 2 of 3, right of the bottom.
ct.tool={4}; frame()
assert(not M.wheel.is_open() and tools_asked()[2]=='tool grenade 4' and #tools_asked()==2,tools_asked()[2])
-- a release with nothing pointed at uses nothing; a lost hold uses nothing
wh.stick=0; frame(); frame()
local used=#asks
ct.tool={2}; frame(); assert(wheel_up())
ct.tool={4}; frame(); assert(not M.wheel.is_open() and #asks==used and #tools_asked()==2)
frame(); frame()
ct.tool={1}; frame(); wh.stick=1; ct.tool={3}; frame()
ct.tool={5}; frame(); assert(not M.wheel.is_open() and #asks==used)
assert(table.concat(named,' ')=='Item_PulseGrenade_Name Item_B_Grenade_Name','Each name is looked up once')
wh.stick=0; frame(); frame()
-- the locked enemy within the tool's range is taken first, else the nearest one
ct.lock=15; assert(M.classes.use(1)==true and asks[#asks]=='228 SBApplyEffectMe 9101055')
M.run('class','ready')
ct.lock=16; assert(M.classes.use(1)==true and asks[#asks]=='228 SBApplyEffectMe 9101051')
M.run('class','ready')
ct.lock=0
-- the rifle out: the button is the game's at once
out=M.gun.out
M.gun.out=function() return true end
quarter(); assert(tools_asked()[3]=='tool off')
M.gun.out=out
quarter(); assert(tools_asked()[4]=='tool on 2 82 0')
-- a cutscene, SBO's UI off and a wheel that did not build: the button is the game's
status=COOP..READY:gsub('\n',' theater=LS_Boss_Intro\n')
quarter(); assert(tools_asked()[5]=='tool off')
status=COOP..READY
quarter(); assert(tools_asked()[6]=='tool on 2 82 0')
kit_off=true
quarter(); assert(tools_asked()[7]=='tool off')
assert(select(2,M.run('class')):find(", grenade button: the game's (wheel), ",1,true))
kit_off=false
quarter(); assert(tools_asked()[8]=='tool on 2 82 0')
local built=M.wheel
M.wheel=setmetatable({open=function() return false,'off' end},{__index=Loader.STUB}) -- main/ui.lua's.
quarter(); assert(tools_asked()[9]=='tool off')
M.wheel=built
kit_ready=false -- A map load is no reason.
quarter(); assert(tools_asked()[10]=='tool on 2 82 0' and #tools_asked()==10)
kit_ready=true
-- each module it reads off: its stub bars nothing
M.run('class','ready')
for _,x in ipairs({'race','sbo','gun','bike','tiers','raid','sp_party'}) do M[x]=Loader.STUB end
assert(M.classes.use(1)==true); band('a')
-- The progress file. No file: every class at level 1. The first read of the ledger takes its newest line
local FILE='sbo-class-progress-7656-2.txt'
assert(files['sbo-class-7656-2.txt']=='v1 class=lancer\n')
local ledger,esc={{kind='pay',key='wt-1',amount=50,state='done'}},{state='ready'}
local reads,writes,prefix=0,0,nil
local function begin()
    load(true)
    M.class_rows.ready=function() return true end
    M.sp_raid.keys=function(p) reads,prefix=reads+1,p; return ledger end
    M.escalation.state=function() return esc.state end
    M.escalation.tier=function() return esc.state=='open' and esc.tier or nil end
    for _,name in ipairs({'read_file','write_file'}) do
        local real=M.link[name]
        M.link[name]=function(n,text)
            if n:find('progress',1,true) then
                if text then writes=writes+1 else reads=reads+1 end
            end
            return real(n,text)
        end
    end
end
local function seconds(n) for _=1,n*4 do quarter() end end
local function day_line() return 'v1 day='..os.date('%Y-%m-%d')..' got=%d last=%s\n' end
local function holds(got,last,rest)
    local want=day_line():format(got,last)..(rest or '')
    assert(files[FILE]==want,tostring(files[FILE])..' not '..want)
end
local function told(text) -- How often it was said.
    local n=0
    for _,s in ipairs(said) do if s==text then n=n+1 end end
    return n
end
begin()
files[FILE]=nil
quarter(); assert(prefix=='','every line of the ledger'); holds(0,'pay:wt-1')
-- a line counts once, within 10 s; closed escalation: level 3 at most. A new level is said in the menu's words
reads,writes=0,0
ledger[2]={kind='pay',key='raidzW1t3@2026-12-14#1',amount=60,state='done'}
for _=1,100 do loops[1].f() end
assert(reads==0 and writes==0,'a frame reads and writes nothing')
seconds(10); holds(100,'pay:raidzW1t3@2026-12-14#1','lancer xp=100 tree=0.0.0\n')
assert(reads==1 and writes==1,reads..' '..writes)
ledger[3]={kind='pay',key='wt-2',amount=2,state='done'}
seconds(20); holds(120,'pay:wt-2','lancer xp=120 tree=0.0.0\n')
assert(told('Lancer: level 2. Points to spend: 2.')==1)
ledger[4]={kind='pay',key='wt-3',amount=90,state='done'}
seconds(10); holds(390,'pay:wt-3','lancer xp=390 tree=0.0.0\n')
-- a tool in a fight gives 2, out of one nothing; written with the next line or 30 s after the last write
esc={state='open',tier=6}
Player.engaged=function() return true end
assert(M.classes.use(1)); Player.engaged=function() return false end
seconds(2); assert(M.classes.use(2))
-- a tool refused in the fight gives nothing
Player.engaged=function() return true end
for _=1,3 do assert(M.classes.use(1)==false) end
Player.engaged=function() return false end
seconds(40)
holds(392,'pay:wt-3','lancer xp=392 tree=0.0.0\n')
-- escalation's file does not read or its save is not there yet: the lines wait for its tier
for _,state in ipairs({'broken','nosave'}) do
    esc.state=state
    ledger[#ledger+1]={kind='pay',key='raid5@2026-12-14#'..state,amount=60,state='done'}
    local was=files[FILE]
    seconds(20); assert(files[FILE]==was,state)
    esc.state='open'; seconds(10); assert(files[FILE]~=was,state)
end
holds(1392,'pay:raid5@2026-12-14#nosave','lancer xp=1392 tree=0.0.0\n')
-- the XP of a day is full: one notice
esc.tier=0
files[FILE]=day_line():format(1990,'pay:wt-9')..'lancer xp=0 tree=0.0.0\n'
begin(); esc.tier=0
ledger={{kind='pay',key='wt-9',amount=1,state='done'},{kind='pay',key='wt-10',amount=5,state='done'}}
quarter(); holds(2000,'pay:wt-10','lancer xp=10 tree=0.0.0\n')
seconds(20); assert(told(W.classes.day_full)==1)
-- its nodes change the tools: Quick scan, Shot feed, Calm breath. The cooldown of the tree, the locked enemy's row
ledger={}
files[FILE]=day_line():format(0,'-')..'lancer xp=86070 tree=3.0.2\n'
begin(); M.run('class','ready')
local first=#asks
ct.lock=15; assert(M.classes.use(1)==true)
assert(#asks==first+2 and asks[first+1]=='228 SBApplyEffectMe 9101192' and asks[first+2]=='228 SBApplyEffectMe 9101101')
no('wait',1,31)
ct.lock=0
-- the tree page and the command take the nodes, the class page shows the level. Escalation's tier opens the late ones
files[FILE]=day_line():format(0,'-')..'lancer xp=86070 tree=2.0.0\n'
esc={state='broken',tier=2}
begin(); writes=0
local function spot(page,id) for _,row in ipairs(page.rows(W)) do if row.id==id then return row end end end
assert(spot(M.classes_page,'lancer').value=='Chosen, level 20' and spot(M.classes_page,'tachyon').value=='Level 1')
assert(M.class_tree_page.title(W)=='Class tree' and spot(M.class_tree_page,'long_mark').value=='Taken')
local ok,note=spot(M.class_tree_page,'deep_mark').select()
assert(ok==false and note:sub(-#W.classes.tree.why_unread)==W.classes.tree.why_unread,note)
esc.state='open'
ok,note=spot(M.class_tree_page,'deep_mark').select()
assert(ok and note:find('Select again to take it. Cost: 3.',1,true) and writes==0,note)
ok,note=spot(M.class_tree_page,'deep_mark').select()
assert(ok and note=='Deep mark taken. Points left: 14.' and writes==1,note)
holds(0,'-','lancer xp=86070 tree=3.0.0\n')
local ran,line=M.run('class','take','2')
assert(ran and line:find('2 Long shot: Quick reload, next Heavy shot (Cost: 2); ',1,true),line)
holds(0,'-','lancer xp=86070 tree=3.1.0\n')
ran,line=M.run('class','take','1')
assert(ran==false and line=='It needs Escalation tier 4.',line)
ran,line=M.run('class')
assert(ran and line:find('Scanner 31 s: ready; Long shot 31 s: ready',1,true),line)
Player.engaged=function() return true end
ran,line=M.run('class','reset')
assert(ran==false and line==W.classes.why_fight,line)
Player.engaged=function() return false end
M.run('class','ready')
assert(M.run('class','reset')); holds(0,'-','lancer xp=86070 tree=0.0.0\n')
esc={state='open',tier=0}
-- the Modes tab lists it: it opens on its level
local opened
for _,tab in ipairs(M.hub_tabs()) do
    if tab.id=='modes' then tab.enter(M.class_tree_page,function(row) opened=row.id; return true end); tab.enter() end
end
assert(opened=='level','the tree page is not on the Modes tab')
-- the later cast runs with the passes
files[FILE]=day_line():format(0,'-')..'descender xp=283620 tree=0.4.0\n'
files['sbo-class-7656-2.txt']='v1 class=descender\n'
begin()
first=#asks; assert(M.classes.use(2)==true and #asks==first+1); quarter(); assert(#asks==first+1)
seconds(2); assert(#asks==first+2 and asks[#asks]=='228 SBApplyEffectMe 9101157')
-- a write that stopped before its rename: the whole text beside it counts. An empty one is no file. A cut one is all
-- that is left of the progress: the tools without nodes, nothing written over it
files[FILE..'.tmp'],files[FILE]=files[FILE],nil
begin(); first=#asks; assert(M.classes.use(2) and asks[#asks]=='228 SBApplyEffectMe 9101157' and #asks==first+1)
files[FILE..'.tmp']='v1 day=2026-12-1'
ledger={{kind='pay',key='wt-1',amount=5,state='done'}}
begin(); writes=0; assert(M.classes.use(2) and asks[#asks]=='228 SBApplyEffectMe 9101044')
seconds(12); assert(writes==0 and select(2,M.run('class','tree'))=='class progress: broken')
files[FILE..'.tmp'],ledger='',{}
begin(); writes=0; seconds(12); assert(writes==1 and files[FILE])
files[FILE..'.tmp']=nil
-- a file another program holds: no nodes, nothing written, read again a second later. The text beside it likewise
files[FILE]=day_line():format(0,'-')..'descender xp=283620 tree=0.4.0\n'
for _,held in ipairs({FILE,FILE..'.tmp'}) do
    begin()
    local real,kept=M.link.read_file,files[FILE]
    if held~=FILE then files[FILE..'.tmp'],files[FILE]=files[FILE],nil end
    M.link.read_file=function(n)
        if n==held then return nil,'locked',13 end
        return real(n),'none',files[n]==nil and 2 or nil
    end
    writes=0; seconds(12); assert(writes==0)
    assert(M.classes.use(2) and asks[#asks]=='228 SBApplyEffectMe 9101044',held)
    M.link.read_file=real; seconds(1); M.run('class','ready')
    assert(M.classes.use(2) and asks[#asks]=='228 SBApplyEffectMe 9101157',held)
    files[FILE],files[FILE..'.tmp']=kept,nil
end
-- a damaged file: the tools without nodes, the file the same byte for byte, its ledger lines not lost
local damaged=day_line():format(0,'-')..'descender xp=283620 tree=0.9.0\n'
files[FILE]=damaged
begin(); ledger={{kind='pay',key='wt-1',amount=5,state='done'}}
Player.engaged=function() return true end
writes=0; assert(M.classes.use(2) and asks[#asks]=='228 SBApplyEffectMe 9101044'); seconds(60)
assert(files[FILE]==damaged and writes==0)
Player.engaged=function() return false end
-- Survival Protocol off: tools give their XP all the same. Escalation off: nothing counts, the lines wait
files[FILE]=day_line():format(0,'pay:wt-0')
begin(); M.sp_raid=Loader.STUB
Player.engaged=function() return true end
assert(M.classes.use(2)); seconds(40); holds(2,'pay:wt-0','descender xp=2 tree=0.0.0\n')
begin(); M.escalation=Loader.STUB; ledger={{kind='pay',key='wt-0',amount=5,state='done'},
    {kind='pay',key='wt-1',amount=5,state='done'}}
assert(M.classes.use(2)); seconds(40); holds(2,'pay:wt-0','descender xp=2 tree=0.0.0\n')
Player.engaged=function() return false end
-- the player's own save and Online: no read, no write
for _,line in ipairs({'slot=main index=2 marker=none saves=main\n','slot=online index=0 marker=none saves=online\n'}) do
    status='mod=x steamid=7656\n'..line
    begin(); reads,writes=0,0; seconds(40); assert(reads==0 and writes==0,line)
end
status=COOP..READY
files[FILE]=nil
files['sbo-class-7656-2.txt']='v1 class=lancer\n'
-- The Burst buttons (burst/) over fake tables: the class's skills on them, their start, the gauge, EVE's own four back.
-- The rows line of the native part says that ours are in the tables.
local Skills=require('fight.classes.burst.skills')
local BURST='burst=%d/1600 open=%d cool=0.0,0.0,0.0,0.0\n'
local IN='classes=rows added=111/111 asks=1 spawns=0\n'
local real_find=StaticFindObject
local commands,slot_skills={},{}
for _,b in ipairs(Skills.BUTTONS) do commands[b.command]={SkillAlias=b.skill,SkillPriorityAlias=b.priority} end
for _,n in ipairs({'Burst1','Burst2','Burst3','Burst4','VitalStrike'}) do
    slot_skills['SBOClass_'..n]={CoolTime=1.0,UseEnergyAmount=600.0}
end
local function data(rows)
    return {type=function() return 'UObject' end,IsValid=function() return true end,
        FindRow=function(_,row) return rows[row] end}
end
local tables={SkillCommandTable=data(commands),SkillTable=data(slot_skills)}
local looks=0
StaticFindObject=function(path)
    local t=path:match('^/Game/Local/Data/(%w+)%.')
    if not t then return real_find(path) end
    looks=looks+1
    return tables[t]
end
local function points(want) -- The four buttons, - for EVE's own as shipped.
    local out={}
    for i,b in ipairs(Skills.BUTTONS) do
        local row=commands[b.command]
        local own=row.SkillAlias==b.skill and row.SkillPriorityAlias==b.priority
        out[i]=own and '-' or row.SkillPriorityAlias=='None' and row.SkillAlias:gsub('SBOClass_','') or '?'
    end
    out=table.concat(out,' ')
    assert(out==want,out..' not '..want)
end
local function buttons(class)
    files['sbo-class-7656-2.txt']=class and 'v1 class='..class..'\n' or nil
    files[FILE],ledger=nil,{}
    status=COOP..READY..IN..BURST:format(1600,1)
    begin()
end
-- before the rows are in the tables nothing is looked for. No class: the four as shipped, no poll
buttons('vitalist')
status=COOP..READY..BURST:format(1600,1)
quarter(); points('- - - -'); assert(looks==0)
buttons(nil)
quarter(); frame(); points('- - - -'); assert(ct.burst_polls==0)
assert(select(2,M.run('class')):find('Burst buttons: 1 own, 2 own, 3 own, 4 own (burst=1600/1600 open=1',1,true))
assert(M.classes.pick('vitalist')==true)
quarter(); points('Burst1 VitalStrike - -')
assert(slot_skills.SBOClass_Burst1.CoolTime==12 and slot_skills.SBOClass_VitalStrike.UseEnergyAmount==600)
-- a start: Heal Pulse gets its row, Vital Strike needs none, EVE's own nothing. Each gives its XP in a fight
Player.engaged=function() return true end
local first=#asks
ct.burst={2}; frame(); assert(ct.burst_polls==1 and #asks==first)
ct.burst={1}; frame(); assert(#asks==first+1 and asks[#asks]=='228 SBApplyEffectMe 9101001')
ct.burst={3}; frame(); ct.burst={4}; frame(); frame(); assert(#asks==first+1)
Player.engaged=function() return false end
seconds(40); holds(4,'-','vitalist xp=4 tree=0.0.0\n')
-- one clock: the button waits for it too, the wheel waits for the button, the button for the wheel, at once
ct.burst={1}; frame(); no('wait',1,12)
quarter(); assert(slot_skills.SBOClass_Burst1.UseEnergyAmount==1000000,'locked after its own use')
seconds(12); assert(slot_skills.SBOClass_Burst1.UseEnergyAmount==500)
ct.burst={1}; frame()
assert(select(2,M.run('class','ready')) and M.classes.use(1)==true)
assert(slot_skills.SBOClass_Burst1.UseEnergyAmount==1000000,'locked with the use')
M.run('class','ready'); quarter(); assert(slot_skills.SBOClass_Burst1.UseEnergyAmount==500)
-- a closed gauge: the game's own row opens it, every 2 s until it is open, not in a cutscene
local function opened()
    local n=0
    for i=first+1,#asks do if asks[i]=='228 SBApplyEffectMe 8000404' then n=n+1 end end
    return n
end
assert(opened()==0)
local closed=COOP..READY..IN..BURST:format(0,0)
status=closed:gsub('\n',' theater=LS_Boss_Intro\n',3); seconds(3); assert(opened()==0)
status=closed; quarter(); assert(opened()==1)
seconds(1); assert(opened()==1)
seconds(1); assert(opened()==2)
status=COOP..READY..IN..BURST:format(0,1); seconds(6); assert(opened()==2)
-- a start while EVE is down: the Burst is gone, one line, no effect
local before=#asks
status=closed:gsub('bike_life=1','bike_life=3'); ct.burst={1}; frame()
assert(#asks==before and table.concat(printed,'|'):find('heal_pulse took its Burst and did not start: eve',1,true))
status=COOP..READY..IN..BURST:format(1600,1)
-- the test words: any built skill on a button, gone at auto, another class or another save
assert(M.run('class','burst','3','ricochet')==true)
quarter(); points('Burst1 VitalStrike Burst3 -')
before=#asks; ct.burst={3}; frame(); assert(asks[#asks]=='228 SBApplyEffectMe 9101041' and #asks==before+1)
M.run('class','ready')
M.run('class','burst','1','vital_strike'); quarter(); points('VitalStrike VitalStrike Burst3 -')
M.run('class','burst','1','auto'); quarter(); points('Burst1 VitalStrike Burst3 -')
friend_linked=true; quarter(); points('Burst1 VitalStrike - -')
assert(M.run('class','burst','4','surge')==false and M.run('class','burst','fill')==false)
friend_linked=false; quarter(); points('Burst1 VitalStrike Burst3 -')
assert(M.classes.pick('lancer')); quarter(); points('Burst1 Burst2 - -')
assert(M.classes.pick('vitalist')); quarter(); points('Burst1 VitalStrike - -')
M.run('class','burst','3','ricochet'); quarter(); points('Burst1 VitalStrike Burst3 -')
local here=status
files['sbo-class-7656-4.txt']='v1 class=vitalist\n'
status=here:gsub('index=2','index=4'); quarter(); points('Burst1 VitalStrike - -')
status=here; quarter(); points('Burst1 VitalStrike - -')
before=#asks
assert(M.run('class','burst','fill')==true and asks[#asks]=='228 SBApplyEffectMe 8000407' and #asks==before+1)
-- EVE's own four where the tools are off, within one pass, and the class's again after it
local function off_and_on(what,off,on)
    off(); quarter(); points('- - - -')
    local polls=ct.burst_polls
    frame(); assert(ct.burst_polls==polls,what)
    on(); quarter(); points('Burst1 VitalStrike - -')
end
local out=M.gun.out
off_and_on('the rifle',function() M.gun.out=function() return true end end,function() M.gun.out=out end)
off_and_on('a match',function() link_match={state='playing',mode='ffa'} end,function() link_match=nil end)
off_and_on('another save',function() status=here:gsub('slot=coop','slot=main') end,function() status=here end)
off_and_on('a save with no class',function() status=here:gsub('index=2','index=5') end,function() status=here end)
off_and_on('a fault',function() status=here:gsub('burst=[^\n]*','burst=fault') end,function() status=here end)
off_and_on('no class',function() assert(M.classes.pick(nil)) end,function() assert(M.classes.pick('vitalist')) end)
-- sbo off: all four back in the next pass. A write that fails then is tried again
M.off=true; quarter(); points('- - - -'); M.off=false
quarter(); points('Burst1 VitalStrike - -')
local find_row=tables.SkillCommandTable.FindRow
tables.SkillCommandTable.FindRow=function() end
M.off=true; quarter(); points('Burst1 VitalStrike - -')
tables.SkillCommandTable.FindRow=find_row
for _=1,8 do quarter() end
points('- - - -'); M.off=false
-- a Lua reload with the buttons ours, then sbo off
quarter(); points('Burst1 VitalStrike - -')
load(true); M.off=true; quarter(); points('- - - -'); M.off=false
-- an older native part: no button is ever pointed
ct.missing=true
buttons('vitalist'); seconds(3); points('- - - -'); ct.missing=false
assert(select(2,M.run('class')):find('4 own (no native part)',1,true))
StaticFindObject=real_find
files['sbo-class-7656-2.txt'],files['sbo-class-7656-4.txt'],files[FILE]='v1 class=lancer\n',nil,nil
status=COOP..READY
-- after sbo off nothing is asked and the cooldowns stand still
load(true)
M.class_rows.ready=function() return true end
M.off=true
local before=#asks
assert(M.classes.use(1)==false and #asks==before)
local ticked=0
M.classes.tick=function() ticked=ticked+1 end
quarter(); assert(ticked==0)
M.off=false
quarter(); assert(ticked==1)
status=COOP
load(false)
assert(M.link==nil)
local id,off=M.classes.state()
assert(id==nil and off=='link' and M.classes_page.title(W)==nil)
assert(M.run('class')==true)
local count=#asks
assert(M.run('class','wheel')==false)
assert(M.run('class','tool','1')==false and M.run('class','ready')==true and M.run('class','band','a')==true
    and #asks==count)
io.stdout:write('classes wiring_test ok\n')
