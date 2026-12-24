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
-- UI is off or its wheel did not build; the locked enemy's row; what the skills show kept.
-- The progress file of a save (fight/classes/progress/): the steps bought change the skills, its XP comes from the
-- ledger of Survival Protocol, the story missions and from skills in a fight, under escalation's tier. No read or
-- write in a frame. A damaged file is never written over, one of the first format is kept beside. Survival Protocol or
-- escalation off: no skill changes and nothing is lost. A replay save has the files of its real save.
-- The class tree page on the Modes tab under the class page and sbo class tree, take and try: a step bought is in the
-- live row (rows/live.lua) with the next pass, a tried one is not while a friend is linked.
-- Field dressing (passives/engine.lua): under 30 % HP by itself, its notice, its wait over a class change and
-- another save. The passives (passives/): Second wind's row on EVE, the trigger that starts its clock, its notice and
-- its seconds, sbo class events, its row ended with its class and after sbo off.
-- A skill's variant bought with grade points and switched.
-- A class has its own skills alone. The four Burst buttons (burst/): the class's skills on them, a start, the gauge
-- opened, sbo class burst, EVE's own again wherever the tools are off, after sbo off and with an older native part.
-- The looks (looks/): the shows built with the passes, the lights started with a skill, both ended with the module.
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
-- what the skills show is kept loaded, each path once: the Mending field's 13 and the moves' 5 shows, 16 clips, 4
-- materials and 8 lights
local Keep,shows,kinds=require('core.keep'),require('fight.classes.classes').SHOWS,{}
assert(#shows==46)
for _,p in ipairs(shows) do
    assert(Keep.path_ok(p) and Keep.wanted(p) and not kinds[p],p)
    kinds[p]=true
    for _,kind in ipairs({'/Animation/','/MI_','/NS_','/Show/'}) do
        if p:find(kind,1,true) and not p:find('Heal',1,true) then kinds[kind]=(kinds[kind] or 0)+1 end
    end
end
assert(kinds['/Animation/']==16 and kinds['/MI_']==4 and kinds['/NS_']==8 and kinds['/Show/']==5)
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
-- Online: the class record of the SBO server (online/record.lua). Not read yet: server. An SBO server without the
-- routes (404 not_found) leaves classes off there: online.
status='mod=x steamid=7656\nslot=online index=0 marker=none saves=online\n'
local entry_api=M.entry_api
local asked={}
M.entry_api={busy=function() return false end,ready=function() return true end,
    character=function() return '0123456789abcdef' end,
    call=function(verb,path,body,done) asked[#asked+1]=verb..' '..path; done(404,{error='not_found'}) return true end}
refused('server','is refused in Online')
M.classes.tick()
assert(asked[1]=='GET /v1/me/class?character=0123456789abcdef',tostring(asked[1]))
refused('online','is refused in Online')
status=COOP:gsub('saves=coop','saves=online') -- The Online save's name in use until the game restarts.
refused('online','is refused in Online')
M.entry_api=entry_api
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
assert(select(2,M.run('class')):find('^class: lancer %(Scanner 35 s: ready; Long shot 35 s: ready; '
    ..'Field dressing 180 s: ready%), rows in, '.."grenade button: the game's %(not read yet%), Burst buttons: 1 own, 2 own, 3 own, 4 own %(no burst line yet%), "
    ..'passives: no passive line yet, '    ..'band a$'))
-- where the tools are off
local function swap(of,name,value,key)
    local was=of[name]
    of[name]=function() return value end
    no(key)
    of[name]=was
end
swap(M.race,'armed',true,'mode')
swap(M.sbo,'in_lobby',true,'mode')
-- SBO's rifle out bars nothing (Schizo, 15 December), unless sbo class rifle off asked for the old bar.
do
    local out=M.gun.out
    M.gun.out=function() return true end
    assert(M.classes.use(1)==true and M.run('class','ready')==true,'The rifle out')
    assert(M.run('class','rifle','off')==true)
    no('rifle')
    assert(M.run('class','rifle','on')==true)
    assert(M.classes.use(1)==true and M.run('class','ready')==true,'sbo class rifle on')
    M.gun.out=out
end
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
-- Long Shot fires the drone's missile (SBOClass_DroneShot) unless sbo class drone off
assert(not M.wheel.is_open() and #asks==asked+1 and asks[#asks]=='228 SBApplyEffectMe 9101236')
frame(); frame(); assert(not kit_input,'The game has its input again')
assert(M.run('class','drone','off')==true and M.run('class','ready')==true)
assert(M.classes.use(2)==true and asks[#asks]=='228 SBApplyEffectMe 9101053','sbo class drone off')
assert(M.run('class','drone','on')==true and M.run('class','ready')==true)
assert(M.classes.use(2)==true and asks[#asks]=='228 SBApplyEffectMe 9101236','sbo class drone on')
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
assert(M.wheel.is_open() and #asks==asked,'The rifle out keeps the wheel')
M.run('class','rifle','off')
quarter(); frame()
assert(not M.wheel.is_open() and #asks==asked,'sbo class rifle off')
local opened,no_wheel=M.classes.open('pad',held)
assert(opened==false and no_wheel=='rifle' and fed()==W.classes.why_rifle)
M.run('class','rifle','on')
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
-- the rifle out: the button stays ours. After sbo class rifle off it is the game's at once
out=M.gun.out
M.gun.out=function() return true end
quarter(); assert(#tools_asked()==2,tools_asked()[3])
M.run('class','rifle','off')
quarter(); assert(tools_asked()[3]=='tool off')
M.run('class','rifle','on')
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
-- Our rows and the Burst commands in fake tables: what stands in each, by its name.
local Skills=require('fight.classes.burst.skills')
local commands,slot_skills,rows_of={},{},{}
for _,b in ipairs(Skills.BUTTONS) do commands[b.command]={SkillAlias=b.skill,SkillPriorityAlias=b.priority} end
local function data(rows)
    return {type=function() return 'UObject' end,IsValid=function() return true end,
        FindRow=function(_,row) return rows[row] end}
end
local tables={SkillCommandTable=data(commands),SkillTable=data(slot_skills),EffectTable=data(rows_of),
    TargetFilterTable=data(rows_of)}
for _,r in ipairs(require('fight.classes.rows.list').ROWS) do
    if r[1]=='SkillTable' then
        slot_skills[r[2]]={CoolTime=1.0,UseEnergyAmount=600.0,FirstSkillActiveAlias='SBOClass_BurstCast'}
    elseif r[1]~='CharacterTable' then rows_of[r[2]]={} end
end
local looks=0
local real_find=StaticFindObject
StaticFindObject=function(path)
    local t=path:match('^/Game/Local/Data/(%w+)%.')
    if not t then return real_find(path) end
    looks=looks+1
    return tables[t]
end
local function num(row,field,want) -- What a live row holds, as the game's 4 bytes give it.
    local got=rows_of['SBOClass_'..row][field]
    assert(got and math.abs(got-want)<1e-5,row..'.'..field..': '..tostring(got))
end
-- The progress file. No file: no XP, no steps. The first read of the ledger takes its newest line
local FILE='sbo-class-progress-7656-2.txt'
assert(files['sbo-class-7656-2.txt']=='v1 class=lancer\n')
local ledger,esc={{kind='pay',key='wt-1',amount=50,state='done'}},{state='open',tier=1}
local reads,writes,prefix=0,0,nil
local function begin()
    load(true)
    M.class_rows.ready=function() return true end
    M.sp_raid.keys=function(p) reads,prefix=reads+1,p; return ledger end
    M.escalation.state=function() return esc.state end
    M.escalation.tier=function() return esc.state=='open' and esc.tier or nil end
    M.escalation.missions=function()
        if not M.escalation.tier() then return nil end
        local out={}
        for i=1,13 do out[i]=i<=(esc.done or 0) and 'done' or i%2==0 and 'fresh' or 'open' end
        return out
    end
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
local function file(got,used,missions,last,rest)
    return ('v2 day=%s got=%d used=%d missions=%s last=%s\n'):format(os.date('%Y-%m-%d'),got,used,missions,last)
        ..(rest or '')
end
local function holds(...)
    local want=file(...)
    assert(files[FILE]==want,tostring(files[FILE])..' not '..want)
end
local function told(text) -- How often it was said.
    local n=0
    for _,s in ipairs(said) do if s==text then n=n+1 end end
    return n
end
begin()
files[FILE]=nil
quarter(); assert(prefix=='','every line of the ledger'); holds(0,0,'1.0','pay:wt-1')
-- a line counts once, within 10 s; on Dawn (tier 1) a kill of a raid tier 3 boss counts as tier 1
reads,writes=0,0
ledger[2]={kind='pay',key='raidzW1t3@2026-12-14#1',amount=60,state='done'}
for _=1,100 do loops[1].f() end
assert(reads==0 and writes==0,'a frame reads and writes nothing')
seconds(10); holds(100,0,'1.0','pay:raidzW1t3@2026-12-14#1','lancer earned=100 xp=100\n')
assert(reads==1 and writes==1,reads..' '..writes)
-- enough for a skill or a step: said once, in the menu's words
ledger[3]={kind='pay',key='wt-2',amount=40,state='done'}
esc={state='open',tier=1}
seconds(20); holds(500,0,'1.0','pay:wt-2','lancer earned=500 xp=500\n'); assert(told(W.classes.steps.enough)==1)
seconds(20); assert(told(W.classes.steps.enough)==1)
-- a skill in a fight gives 2, out of one nothing; written with the next line or 30 s after the last write
Player.engaged=function() return true end
assert(M.classes.use(1)); Player.engaged=function() return false end
seconds(2); assert(M.classes.use(2))
-- one refused in the fight gives nothing
Player.engaged=function() return true end
for _=1,3 do assert(M.classes.use(1)==false) end
Player.engaged=function() return false end
seconds(40)
holds(502,2,'1.0','pay:wt-2','lancer earned=502 xp=502\n')
-- the difficulty file does not read or its save is not there yet: the lines wait for its tier
for _,state in ipairs({'broken','nosave'}) do
    esc.state=state
    ledger[#ledger+1]={kind='pay',key='raid5@2026-12-14#'..state,amount=60,state='done'}
    local was=files[FILE]
    seconds(20); assert(files[FILE]==was,state)
    esc.state='open'; seconds(10); assert(files[FILE]~=was,state)
end
holds(702,2,'1.0','pay:raid5@2026-12-14#nosave','lancer earned=702 xp=702\n')
-- story missions done at the tier: 400 XP a tier each, once
files[FILE]=file(0,0,'2.3','-','lancer earned=0 xp=0\n'); ledger={}
esc={state='open',tier=2,done=5}; begin()
for _,n in ipairs({0,20}) do quarter(); seconds(n); holds(0,0,'2.5','-','lancer earned=1600 xp=1600\n') end
-- the XP of a day is full: one notice
files[FILE]=file(1990,0,'1.0','pay:wt-9','lancer earned=0 xp=0\n')
esc={state='open',tier=0}; begin()
ledger={{kind='pay',key='wt-9',amount=1,state='done'},{kind='pay',key='wt-10',amount=5,state='done'}}
quarter(); holds(2000,0,'1.0','pay:wt-10','lancer earned=10 xp=10\n')
seconds(20); assert(told(W.classes.day_full)==1)
-- the tier rises with every step of tier 1 bought: one notice
files[FILE]=file(0,0,'1.13','-','lancer earned=15000 xp=5000 scanner=2.2.2.2.2.2 long_shot=2.2.2.2.2.0\n'); ledger={}
esc={state='open',tier=1,done=13}; begin()
local was_told=told(W.classes.steps.enough)
seconds(20); assert(told(W.classes.steps.enough)==was_told)
esc.tier,esc.done=2,0; seconds(20); assert(told(W.classes.steps.enough)==was_told+1)
assert(files[FILE]:find('xp=5000',1,true))
-- the steps bought change the skill: its numbers in the live rows, a second target with it, the locked enemy's row
files[FILE]=file(0,0,'1.0','-','lancer earned=1 xp=1 scanner=10.10.5.10.0.0\n')
begin(); M.run('class','ready'); quarter()
num('Mark','CalculationValue',-30.5); num('Mark','LifeTime',15.26); num('LongShotHit','CalculationValue',-7)
local first=#asks
ct.lock=15; assert(M.classes.use(1)==true)
assert(#asks==first+2 and asks[first+1]=='228 SBApplyEffectMe 9101055' and asks[first+2]=='228 SBApplyEffectMe 9101222')
no('wait',1,35) -- The wheel's own cooldown.
ct.lock=0
-- the tree page and the command buy steps: the file at once, the row with the next pass. The difficulty tier caps
-- them
files[FILE]=file(0,0,'1.0','-','lancer earned=20000 xp=8500 scanner=10.0.0.0.0.0\n')
esc={state='broken',tier=2}
begin(); writes=0; quarter(); num('Mark','LifeTime',10)
local function spot(page,id) for _,row in ipairs(page.rows(W)) do if row.id==id then return row end end end
assert(spot(M.classes_page,'lancer').value=='Chosen' and spot(M.classes_page,'tachyon').value=='')
assert(M.class_tree_page.title(W)=='Class tree' and spot(M.class_tree_page,'xp').value=='8500 / 25000')
assert(spot(M.class_tree_page,'scanner').select()==true and spot(M.class_tree_page,'scanner_1').value=='10 / 10')
clock=clock+1
local ok,note=spot(M.class_tree_page,'scanner_2').select()
assert(ok==false and note:sub(-#W.classes.steps.why_unread)==W.classes.steps.why_unread and writes==0,note)
esc.state='open'
ok,note=spot(M.class_tree_page,'scanner_2').select()
assert(ok and note:find('Now 10.4 s, next step 10.8 s. 500 XP.',1,true) and writes==1,note)
holds(0,0,'1.0','-','lancer earned=20000 xp=8000 scanner=10.1.0.0.0.0\n')
num('Mark','LifeTime',10); quarter(); num('Mark','LifeTime',10.4)
local ran,line=M.run('class','take','long_shot','1')
assert(ran and line:find('lancer, XP 7500; Scanner 10.1.0.0.0.0; Long shot 1.0.0.0.0.0',1,true),line)
holds(0,0,'1.0','-','lancer earned=20000 xp=7500 scanner=10.1.0.0.0.0 long_shot=1.0.0.0.0.0\n')
esc.tier=0; ran,line=M.run('class','take','scanner','3'); esc.tier=2
assert(ran==false and line==W.classes.steps.why_tier:format(W.difficulty[1]),line)
ran,line=M.run('class')
assert(ran and line:find('Scanner 35 s: ready; Long shot 35 s: ready',1,true),line)
-- steps tried: in the rows with the next pass, the page and the file keep the bought ones. With a friend linked the
-- bought ones are back in the rows with the next pass
writes=0
ran,line=M.run('class','try','scanner','3','10'); assert(ran,line)
quarter(); num('Mark','CalculationValue',-35); num('Mark','LifeTime',10.4)
assert(writes==0 and spot(M.class_tree_page,'scanner_3').value=='0 / 10, 1000 XP')
friend_linked=true; quarter(); num('Mark','CalculationValue',-26)
assert(M.run('class','try','scanner','3','9')==false and M.run('class','try','off')==false)
friend_linked=false; quarter(); num('Mark','CalculationValue',-35)
assert(M.run('class','try','off')); quarter(); num('Mark','CalculationValue',-26); num('Mark','LifeTime',10.4)
-- a variant: the page buys it with world.raids' grade points (export raid_grades) out of a fight while the skill is
-- ready, the live row has its numbers with the next pass, sbo class names it, the test word switches it, refused with a
-- friend linked. world.raids off: its stub has no points
local real,points,spent=M.raid_grades,100,{}
M.raid_grades={have=function() return points end,spend=function(key,n)
    if spent[key] then return false,'already spent' end
    points,spent[key]=points-n,n
    return true
end}
assert(M.run('class','ready'))
Player.engaged=function() return true end
ok,note=spot(M.class_tree_page,'scanner_variant').select()
assert(ok==false and note==W.classes.why_fight and points==100,note)
Player.engaged=function() return false end
assert(M.classes.use(1)==true)
ok,note=spot(M.class_tree_page,'scanner_variant').select()
assert(ok==false and note==W.classes.why_wait:format(35) and points==100,note)
assert(M.run('class','ready'))
ok,note=spot(M.class_tree_page,'scanner_variant').select()
assert(ok and note=='Bright mark is on.' and points==40 and spent['class-variant-scanner']==60,note)
holds(0,0,'1.0','-','lancer earned=20000 xp=7500 scanner=10.1.0.0.0.0:on long_shot=1.0.0.0.0.0\n')
assert(spot(M.class_tree_page,'scanner_variant').value=='On')
quarter(); num('Mark','CalculationValue',-36); num('Mark','LifeTime',5.2)
ran,line=M.run('class'); assert(ran and line:find('ready), variants: Bright mark, rows in',1,true),line)
assert(M.run('class','try','scanner','2','2')) -- Steps tried keep the variant bought.
quarter(); num('Mark','CalculationValue',-36); num('Mark','LifeTime',5.4)
assert(M.run('class','try','off')); quarter(); num('Mark','LifeTime',5.2)
friend_linked=true
ran,line=M.run('class','variant','scanner','off')
assert(ran==false and line=='sbo class variant is a test word: not with a friend linked',line)
friend_linked=false
ran,line=M.run('class','variant','scanner','off'); assert(ran and line=='class variant: Bright mark is off.',line)
quarter(); num('Mark','CalculationValue',-26); num('Mark','LifeTime',10.4)
M.raid_grades=require('main.loader').STUB
ran,line=M.run('class','variant','long_shot','buy'); assert(ran==false and line==W.classes.steps.why_grades,line)
M.raid_grades=real
-- a respec of the class being played (Lieutenant Aria): SP's ledger takes 100 + ceil(XP spent / 256) Beta Seeds once,
-- the XP comes back and the tree is cleared. Refused with no class, while a skill cools down, in a fight, with too few
-- seeds (the count missing), with SP off and in Online
local real_class,wallet,ledger_keys=M.sp_class,100,{}
local fake_class={points=function() return wallet end,busy=function() end,spend=function(key,n)
    if ledger_keys[key] then return wallet,'already bought' end
    if wallet<n then return nil,'not enough Beta Seeds' end
    wallet,ledger_keys[key]=wallet-n,n
    return wallet
end}
M.sp_class=fake_class
local TREE='lancer earned=20000 xp=7500 scanner=10.1.0.0.0.0:off long_shot=1.0.0.0.0.0\n'
holds(0,0,'1.0','-',TREE)
assert(M.classes.respec_price()==149 and select(2,M.classes.respec_price())==12500)
ok,why,n=M.classes.respec()
assert(ok==false and why=='seeds' and n==49 and wallet==100,tostring(why)..' '..tostring(n))
holds(0,0,'1.0','-',TREE)
assert(M.classes.use(1)==true)
ok,why,n=M.classes.respec(); assert(ok==false and why=='cooling' and n==35,tostring(why))
assert(M.run('class','ready'))
Player.engaged=function() return true end
ok,why=M.classes.respec(); assert(ok==false and why=='fight',tostring(why))
Player.engaged=function() return false end
M.sp_class=require('main.loader').STUB
ok,why=M.classes.respec(); assert(ok==false and why=='seeds_off',tostring(why))
holds(0,0,'1.0','-',TREE)
-- SP's own refusal with seeds enough (a payout being settled, busy) is one translated word: seeds_busy.
M.sp_class={points=function() return 500 end,busy=function() end,spend=function()
    return nil,'a payout or purchase is still being settled: try again in a moment' end}
ok,why=M.classes.respec(); assert(ok==false and why=='seeds_busy',tostring(why))
holds(0,0,'1.0','-',TREE)
M.sp_class=fake_class
wallet=500
ok,why,n=M.classes.respec()
assert(ok==true and why==149 and n==12500 and wallet==351 and ledger_keys['class-respec-lancer-1']==149,tostring(why))
holds(0,0,'1.0','-','lancer earned=20000 xp=20000 resets=1 scanner=0.0.0.0.0.0:off long_shot=0.0.0.0.0.0\n')
assert(M.classes.respec_price()==nil)
ok,why=M.classes.respec(); assert(ok==false and why=='nothing' and wallet==351)
status=COOP:gsub('index=2','index=6')..READY
ok,why=M.classes.respec(); assert(ok==false and why=='none' and M.classes.respec_price()==nil,tostring(why))
-- A class with an empty tree there: nothing to respec, nothing paid. The store moves to that save.
assert(M.classes.pick('vitalist'))
ok,why=M.classes.respec(); assert(ok==false and why=='nothing' and wallet==351,tostring(why))
status='mod=x steamid=7656\nslot=online index=0 marker=none saves=online\n'..READY
-- Online before the SBO server sent the class record: no respec there.
ok,why=M.classes.respec(); assert(ok==false and why=='server',tostring(why))
files[FILE]=file(0,0,'1.0','-',TREE) -- The tree as before, for the replay save below.
status=COOP..READY
M.sp_class=real_class
-- the class page shows the class and changes nothing: that is Lieutenant Aria's
assert(M.classes_page.title(W)=='Class' and spot(M.classes_page,'lancer').value=='Chosen')
ok,why=spot(M.classes_page,'vitalist').select(); assert(ok==false and why==W.classes.why_trainer and M.classes.state()=='lancer')
local ran,answer=M.run('class','trainer')
assert(ran==false and answer==W.classes.screen.why_off,tostring(answer)) -- No kit yet.
-- her spot (export class_spot): no place read yet, so no hint and no press; sbo class trainer here wants SBO Xion
assert(M.class_spot~=Loader.STUB and M.class_spot.hint()==nil and M.class_spot.press()==false)
ran,answer=M.run('class','trainer','here')
assert(ran==false and answer=='stand in SBO Xion first',tostring(answer))
ran,answer=M.run('class','respec')
assert(ran and answer=='class respec: lancer, 12500 XP spent, 149 Beta Seeds. sbo class respec yes runs it',answer)
-- the Modes tab lists the page: it opens on its first row
local opened
for _,tab in ipairs(M.hub_tabs()) do
    if tab.id=='modes' then tab.enter(M.class_tree_page,function(row) opened=row.id; return true end); tab.enter() end
end
assert(opened=='screen','the tree page is not on the Modes tab') -- Its first row opens the tree screen.
-- the tree screen (export class_tree_screen): the page's first row closes the SBO menu at the next classes tick, then
-- the screen opens with the game's input; Back closes it and goes back one menu: the SBO menu opens again on the tab
-- and page it was opened from once the screen gave the input back. sbo class screen opens it too; Back from there
-- opens no menu
assert(M.class_tree_screen~=Loader.STUB and M.class_tree_screen.is_open()==false)
local real_menu,menu_up,reopened=M.menu,true,{}
M.menu={is_open=function() return menu_up end,close=function() menu_up=false end,
    tab=function() return menu_up and 'modes' or nil end,
    open=function(tab,page) -- The hub's refusal while another screen holds the input.
        if kit_input and kit_holder~='sbo_menu' then return false,'busy' end
        reopened[#reopened+1]={tab,page}; menu_up=true; return true
    end}
kit_ready,kit_off=true,false
local painting=nil -- What the screens ask of the loader (trainer/body.lua's), which never has it here.
require('fight.classes.trainer.body').load=function(part) painting=part return false end
assert(spot(M.class_tree_page,'screen').select()==true and not M.class_tree_screen.is_open() and menu_up)
M.classes.tick()
assert(not menu_up and M.class_tree_screen.is_open() and kit_shown.class_tree and kit_shown.class_tree_lane4
    and not kit_shown.class_choice)
assert(kit_input and kit_holder=='class_tree')
-- the drawings of the mod folder: one read a classes tick, all of them, none again (art.imports has every load's)
local function imports()
    local n,seen=0,{}
    for _,i in ipairs(art.imports) do
        local p=i[2]:match('\\Scripts\\fight\\classes\\(%l+\\[%l_]+)%.png$')
        if p and not seen[p] then n,seen[p]=n+1,true end
    end
    return n,#art.imports
end
local _,n1=imports(); M.classes.tick(); assert(select(2,imports())==n1+1,'one a tick')
for _=1,140 do M.classes.tick() end
local n2,total=imports(); assert(n2==#require('fight.classes.ui.art').pictures(),n2)
for _=1,5 do M.classes.tick() end; assert(select(2,imports())==total,'read again')
-- a new build of the root (a map change) asks for each again: none read while it is still that texture; the engine
-- freed them and another object sits at the address: each read again, once
do
    local function rebuilt() kit_views.class_pictures.held={}; for _=1,n2+5 do M.classes.tick() end end
    rebuilt(); assert(select(2,imports())==total,'still there: read again')
    local freed,named=art.texture,art.texture.GetFullName
    freed.GetFullName=function() return 'SBAIController /Game/Maps/E05.E05:PersistentLevel.SBAIController_3' end
    art.texture={type=freed.type,IsValid=freed.IsValid,GetFullName=named}
    rebuilt(); assert(select(2,imports())==total+n2,'freed drawings: '..select(2,imports()))
    rebuilt(); assert(select(2,imports())==total+n2,'freed drawings: read twice')
    freed.GetFullName,art.texture=named,freed
end
M.class_tree_screen.nav('back'); assert(not M.class_tree_screen.is_open() and not menu_up)
for _=1,4 do clock=clock+0.25; M.classes.tick() end
assert(#reopened==1 and reopened[1][1]=='modes' and reopened[1][2]==M.class_tree_page and menu_up,#reopened)
menu_up=false
ran,answer=M.run('class','screen'); assert(ran and M.class_tree_screen.is_open(),tostring(answer))
M.class_tree_screen.nav('back')
for _=1,4 do clock=clock+0.25; M.classes.tick() end
assert(#reopened==1 and not menu_up,'sbo class screen: Back opened the menu')
-- sbo class screen within the second after a Back from the page's screen: its own Back opens no menu (no stale
-- go-back left from the first)
menu_up=true
assert(spot(M.class_tree_page,'screen').select()==true)
M.classes.tick(); assert(M.class_tree_screen.is_open())
M.class_tree_screen.nav('back')
ran,answer=M.run('class','screen'); assert(ran and M.class_tree_screen.is_open(),tostring(answer))
M.class_tree_screen.nav('back')
for _=1,4 do clock=clock+0.25; M.classes.tick() end
assert(#reopened==1 and not menu_up,'sbo class screen: a stale Back opened the menu')
M.menu=real_menu
ran,answer=M.run('class','screen'); assert(ran and M.class_tree_screen.is_open(),tostring(answer))
M.class_tree_screen.stop(); assert(not M.class_tree_screen.is_open())
-- a replay save has the class, the steps, the variants and the XP of the save it was made from, one of an unknown
-- save none
local source=M.story_replay.source
files['sbo-class-7656-4.txt']=nil
status=COOP:gsub('index=2','index=4')..READY; assert(M.classes.state()==nil and M.classes_page.title(W)=='Class')
-- no class there: the Classes row shows No class and its press says why
local block=M.class_block(W); assert(block.rows[1].shown==W.classes.none)
local row_ok,row_note,row_go=block.rows[1].press(1)
assert(row_ok==false and row_note==require('fight.classes.ui.steps_page').screen_why(W.classes,'class')
    and row_go==nil,tostring(row_note))
M.story_replay.source=function() return 2 end
assert(M.classes.state()=='lancer' and spot(M.class_tree_page,'xp').value=='7500 / 25000')
assert(M.run('class','take','long_shot','1'))
holds(0,0,'1.0','-','lancer earned=20000 xp=7000 scanner=10.1.0.0.0.0:off long_shot=2.0.0.0.0.0\n')
assert(files['sbo-class-progress-7656-4.txt']==nil)
M.story_replay.source=function() return false end
local id,no_key=M.classes.state(); assert(id==nil and no_key=='save' and M.class_tree_page.title(W)==nil)
assert(M.class_block(W)==nil,'no coop save: no Classes entry')
M.story_replay.source=source; status=COOP..READY; assert(M.classes.state()=='lancer')
-- a file of the first format is kept beside, XP and steps start from zero
local old='v1 day=2026-12-14 got=0 last=pay:wt-1\nlancer xp=86070 tree=3.0.2\n'
files[FILE],esc=old,{state='open',tier=1}; begin(); quarter()
assert(files['sbo-class-progress-7656-2.old.txt']==old); holds(0,0,'1.0','-','')
files['sbo-class-progress-7656-2.old.txt']=nil
-- a closed skill: refused on the wheel, in words, its button is EVE's (below)
files['sbo-class-7656-2.txt'],files[FILE]='v1 class=splicer\n',nil
begin(); first=#asks
local fine,why_closed=M.classes.use(3)
assert(fine==false and why_closed=='closed' and #asks==first and said[#said]==W.classes.steps.why_closed)
-- a write that stopped before its rename: the whole text beside it counts. An empty one is no file. A cut one is all
-- that is left of the progress: the skills without steps, nothing written over it
local function shocks(rows,what) -- The rows a Shockwave asks now.
    local from=#asks
    M.run('class','ready'); assert(M.classes.use(2)==true)
    local out={}
    for i=from+1,#asks do out[#out+1]=asks[i]:match('%d+$') end
    assert(table.concat(out,' ')==rows,tostring(what)..': '..table.concat(out,' '))
end
local AFTER='descender earned=90000 xp=0 shockwave=10.10.10.10.0.0\n'
files['sbo-class-7656-2.txt'],files[FILE]='v1 class=descender\n',nil
files[FILE..'.tmp']=file(0,0,'1.0','-',AFTER)
begin(); shocks('9101044 9101219')
files[FILE..'.tmp']='v2 day=2026-12-1'
ledger={{kind='pay',key='wt-1',amount=5,state='done'}}
begin(); writes=0; shocks('9101044')
seconds(12); assert(writes==0 and select(2,M.run('class','tree'))=='class progress: broken')
files[FILE..'.tmp'],ledger='',{}
begin(); writes=0; seconds(12); assert(writes==1 and files[FILE])
files[FILE..'.tmp']=nil
-- a file another program holds: no steps, nothing written, read again a second later. The text beside it likewise
files[FILE]=file(0,0,'1.0','-',AFTER)
for _,held in ipairs({FILE,FILE..'.tmp'}) do
    begin()
    local real,kept=M.link.read_file,files[FILE]
    if held~=FILE then files[FILE..'.tmp'],files[FILE]=files[FILE],nil end
    M.link.read_file=function(n)
        if n==held then return nil,'locked',13 end
        return real(n),'none',files[n]==nil and 2 or nil
    end
    writes=0; seconds(12); assert(writes==0); shocks('9101044',held)
    M.link.read_file=real; seconds(1); shocks('9101044 9101219',held)
    files[FILE],files[FILE..'.tmp']=kept,nil
end
-- a damaged file: the skills without steps, the file the same byte for byte, its ledger lines not lost
local damaged=file(0,0,'1.0','-','descender earned=90000 xp=0 shockwave=10.11.0.0.0.0\n')
files[FILE]=damaged
begin(); ledger={{kind='pay',key='wt-1',amount=5,state='done'}}
Player.engaged=function() return true end
writes=0; shocks('9101044'); seconds(60)
assert(files[FILE]==damaged and writes==0)
Player.engaged=function() return false end
-- Survival Protocol off: skills give their XP all the same. story.escalation off: nothing counts, the lines wait
files[FILE]=file(0,0,'1.0','pay:wt-0')
begin(); M.sp_raid=Loader.STUB
Player.engaged=function() return true end
assert(M.classes.use(2)); seconds(40); holds(2,2,'1.0','pay:wt-0','descender earned=2 xp=2\n')
begin(); M.escalation=Loader.STUB; ledger={{kind='pay',key='wt-0',amount=5,state='done'},
    {kind='pay',key='wt-1',amount=5,state='done'}}
assert(M.classes.use(2)); seconds(40); holds(2,2,'1.0','pay:wt-0','descender earned=2 xp=2\n')
Player.engaged=function() return false end
-- the player's own save and Online: no read, no write
for _,line in ipairs({'slot=main index=2 marker=none saves=main\n','slot=online index=0 marker=none saves=online\n'}) do
    status='mod=x steamid=7656\n'..line
    begin(); reads,writes,looks=0,0,0; seconds(40); assert(reads==0 and writes==0 and looks==0,line)
end
status=COOP..READY
files[FILE]=nil
files['sbo-class-7656-2.txt']='v1 class=lancer\n'
-- The Burst buttons (burst/) over the fake tables: the class's skills on them, their start, the gauge, EVE's own four
-- back. The rows line of the native part says that ours are in the tables.
local BURST='burst=%d/1600 open=%d cool=0.0,0.0,0.0,0.0\n'
local IN='classes=rows added=250/250 asks=1 spawns=0\n'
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
M.class_rows.ready=function() return false end
looks=0; quarter(); points('- - - -'); assert(looks==0)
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
seconds(40); holds(4,4,'1.0','-','vitalist earned=4 xp=4\n')
-- one clock: the button waits for it too, the wheel waits for the button, the button for the wheel, at once
ct.burst={1}; frame(); no('wait',1,12)
quarter(); assert(slot_skills.SBOClass_Burst1.UseEnergyAmount==1000000,'locked after its own use')
seconds(12); assert(slot_skills.SBOClass_Burst1.UseEnergyAmount==500)
ct.burst={1}; frame()
assert(select(2,M.run('class','ready')) and M.classes.use(1)==true)
assert(slot_skills.SBOClass_Burst1.UseEnergyAmount==1000000,'locked with the use')
M.run('class','ready'); quarter(); assert(slot_skills.SBOClass_Burst1.UseEnergyAmount==500)
-- the steps bought: the button's Burst, its cooldown and its charges
files[FILE]=file(0,0,'1.0','-','vitalist earned=9 xp=0 heal_pulse=10.10.10.10.10.0 vital_strike=10.10.10.10.10.0\n')
begin(); quarter()
assert(slot_skills.SBOClass_Burst1.CoolTime==3 and slot_skills.SBOClass_VitalStrike.UseEnergyAmount==450)
num('HealPulse','CalculationValue',49.05)
assert(select(2,M.run('class')):find(
    '1 heal_pulse 500 / 9 s, 2 of 2 left, 2 vital_strike 450 / 6 s, 1 of 1 left, 3 own',1,true))
ct.burst={1}; frame(); seconds(3); assert(slot_skills.SBOClass_Burst1.UseEnergyAmount==500,'a second charge')
ct.burst={1}; frame(); seconds(3); assert(slot_skills.SBOClass_Burst1.UseEnergyAmount==1000000,'none left')
-- each start of Vital Strike writes what its hit fills of the shield, here 15 % and 700 HP over the full bar
local function at_hp(n)
    status=COOP..READY..IN..'burst=1600/1600 open=1 cool=0.0,0.0,0.0,0.0 hp='..n..'/2000\npassive=on shield=0/2000 '
        ..'rows=- near=-\n'
end
files[FILE]=file(0,0,'1.0','-','vitalist earned=9 xp=0 vital_strike=0.10.10.0.0.10\n')
at_hp(1900); begin(); quarter(); num('StrikeShield','CalculationValue',15)
ct.burst={2}; frame(); num('StrikeShield','CalculationValue',50)
at_hp(1000); quarter(); num('StrikeShield','CalculationValue',50)
ct.burst={2}; frame(); num('StrikeShield','CalculationValue',15)
-- Triage makes that heal 40 % stronger: 1,120 HP, of which 100 are over
files[FILE]=file(0,0,'1.0','-','vitalist earned=9 xp=0 vital_strike=0.10.10.0.0.10 triage=10.10.0\n')
at_hp(980); begin(); quarter(); quarter(); num('HealUp','CalculationValue',0.4)
ct.burst={2}; frame(); num('StrikeShield','CalculationValue',20)
-- Purge has button 3 once it is open. SB's rows of what it ends carry our flags while EVE can press it: not while it is
-- closed, for another class, on the bike or after sbo off, nor before our rows are in. Its cast starts its own row. Its
-- mastery gives half of its cost back
do
    for _,r in ipairs(require('fight.classes.tools.harm').ROWS) do rows_of[r[1]]={Flag='None'} end
    local function flags(want)
        quarter(); quarter()
        for _,r in ipairs(require('fight.classes.tools.harm').ROWS) do
            assert(rows_of[r[1]].Flag==(want and r[2] or 'None'),r[1]..' '..rows_of[r[1]].Flag)
        end
    end
    buttons('vitalist'); flags(false); points('Burst1 VitalStrike - -')
    files[FILE]=file(0,0,'1.0','-','vitalist earned=9 xp=0 purge=0.0.0.0.0.10\n')
    at_hp(1000); begin(); local here=status
    status=here:gsub(IN,''); flags(false)
    status=here; flags(true); points('Burst1 VitalStrike Burst3 -')
    assert(slot_skills.SBOClass_Burst3.FirstSkillActiveAlias=='SBOClass_PurgeCast')
    status=here:gsub('bike_life=1','bike_life=1 '); M.riding=function() return true end; flags(false)
    M.riding=function() return false end; flags(true)
    assert(M.classes.pick('exoguard')); flags(false); assert(M.classes.pick('vitalist')); flags(true)
    M.off=true; flags(false); M.off=false; flags(true)
    load(true); M.off=true; flags(false); M.off=false; begin(); flags(true) -- The next Lua load puts them back too.
    -- With Purge closed they stand there once a potion ends the same: at the tenth step of Field medic's node 2
    for steps,on in pairs({['0.9.10']=false,['0.10.0']=true}) do
        files[FILE]=file(0,0,'1.0','-','vitalist earned=9 xp=0 field_medic='..steps..'\n'); begin(); flags(on)
    end
    files[FILE]=file(0,0,'1.0','-','vitalist earned=9 xp=0 purge=0.0.0.0.0.10\n'); begin(); flags(true)
    first=#asks; ct.burst={3}; frame(); assert(#asks==first); quarter()
    assert(#asks==first+1 and asks[#asks]=='228 SBApplyEffectMe 9101308'); num('GiveBurst','CalculationValue',200)
    -- It starts through a stun. While her Burst skills are blocked its button costs nothing, so its price is taken once
    -- it started. Neither for the skills beside it
    local three=slot_skills.SBOClass_Burst3
    local function held(ids,gauge)
        status=COOP..READY..IN..('burst=%d/1600 open=1 cool=0.0,0.0,0.0,0.0 hp=900/1000\n'):format(gauge)
            ..'passive=on shield=0/0 rows=- near=- state='..ids..'\n'
        quarter()
    end
    M.run('class','ready'); held('-',1600); assert(three.bIgnoreBlockSkill==false and three.UseEnergyAmount==400)
    held('2003000',1600); assert(three.bIgnoreBlockSkill==true and three.UseEnergyAmount==400)
    assert(slot_skills.SBOClass_Burst1.bIgnoreBlockSkill==false)
    first=#asks; ct.burst={3}; frame(); assert(#asks==first)
    M.run('class','ready'); held('4100001',399); assert(three.bIgnoreBlockSkill==false and three.UseEnergyAmount==400)
    held('4100001',400); assert(three.UseEnergyAmount==0 and slot_skills.SBOClass_Burst1.UseEnergyAmount==500)
    first=#asks; ct.burst={1}; frame(); assert(#asks==first+1); first=#asks
    ct.burst={3}; frame(); assert(#asks==first+1 and asks[#asks]=='228 SBApplyEffectMe 9101327')
    held('4100001',1600); assert(three.UseEnergyAmount==1000000,'locked after its use')
end
-- Counter Window: the result of EVE's perfect parry is ours while it runs. With its mastery a parry asks its row again.
-- On a bike and after sbo off the shipped name is back
do
    local PARRY='P_Eve_Sword_Normal_Guard2_1_JustParry1'
    for _,s in ipairs({'Sword_Normal','Sword_Lockon','Tachy_Normal','Tachy_Lockon','Fusion_Normal','Fusion_Lockon'}) do
        rows_of['P_Eve_'..s..'_JustEvade1_1_Cast1']={SkillResultAlias='None'}
    end
    rows_of[PARRY]={SkillResultAlias=PARRY}
    local before=tables.SkillActiveStepTable
    tables.SkillActiveStepTable=data(rows_of)
    local function ours(want)
        quarter(); local has=rows_of[PARRY].SkillResultAlias
        assert(has==(want and 'SBOClass_ParryResult' or PARRY),has)
    end
    buttons('tachyon')
    files[FILE]=file(0,0,'1.0','-','tachyon earned=9 xp=0 counter_window=0.0.0.0.0.10\n'); begin()
    status=COOP..READY..IN..BURST:format(1600,1)..'passive=on shield=0/0 rows=9101061 near=- state=-\n'
    ours(false); ct.burst={1}; frame(); ours(true)
    assert(select(2,M.run('class')):find(', tachyon: parry ours, dodge own, balance left 6',1,true))
    num('CounterBalance','CalculationValue',-2)
    first=#asks; ct.burst={5}; frame(); assert(#asks==first+1 and asks[#asks]=='228 SBApplyEffectMe 9101061')
    M.riding=function() return true end; ours(false); M.riding=function() return false end; ours(true)
    M.off=true; ours(false); M.off=false
    tables.SkillActiveStepTable=before
end
-- Slow field is closed: button 3 is EVE's own until it is opened. Second wind has no button
buttons('splicer'); quarter(); points('Burst1 Burst2 - -')
files[FILE]=file(0,0,'1.0','-','splicer earned=1000 xp=1000\n'); begin(); quarter(); points('Burst1 Burst2 - -')
assert(M.run('class','take','slow_field')); quarter(); points('Burst1 Burst2 Burst3 -')
buttons('vitalist'); quarter(); first=#asks
-- no class has a skill of another on its buttons or its wheel, and Second wind opens for the Vitalist alone
for _,c in ipairs(require('fight.classes.classes').LIST) do
    files['sbo-class-7656-2.txt'],files[FILE]='v1 class='..c.id..'\n',
        file(0,0,'1.0','-',c.id..' earned=9000 xp=9000\n')
    begin()
    local opened,told=M.run('class','take','second_wind')
    assert(opened==(c.id=='vitalist') and (opened or told=='class '..c.id..' has no skill second_wind'),told)
    local own=Skills.OF[c.id]
    for i=3,#own do assert(M.run('class','take',own[i])) end -- The first two are open from the start.
    quarter()
    local line=select(2,M.run('class'))
    for i in ipairs(Skills.BUTTONS) do assert(line:find(' '..i..' '..(own[i] or 'own'),1,true),line) end
    for i=1,4 do
        M.run('class','ready')
        local from,used=#asks,M.classes.use(i)
        assert(used==(c.tools[i]~=nil) and (#asks>from)==used,c.id..' '..i)
    end
end
buttons('vitalist'); quarter(); first=#asks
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
quarter(); points('Burst1 VitalStrike Burst3 -'); num('Ricochet','LifeTime',10); num('RicochetStorm','LifeTime',10)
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
-- The test words of a coop save count for nothing in Online: the SBO server decides the steps and the tier there.
do
    local kept,api,near=status,M.entry_api,M.tiers.near
    M.tiers.near=function() return 0 end
    assert(M.classes.pick('lancer') and M.run('class','try','scanner','4','10') and M.run('class','band','c'))
    assert(M.run('class','burst','3','ricochet')); quarter(); points('Burst1 Burst2 Burst3 -')
    status='mod=x steamid=7656\nslot=online index=0 marker=none saves=online\n'..READY..IN..BURST:format(1600,1)
    M.entry_api={busy=function() return false end,ready=function() return true end,
        character=function() return '0123456789abcdef' end,
        call=function(_,_,_,done) done(200,{character='0123456789abcdef',class='lancer',met=true,day='2026-12-22',got=0,
            used=0,trees={{class='lancer',earned=0,xp=0,resets=0,steps=''}}}) return true end}
    M.classes.tick(); quarter(); points('Burst1 Burst2 - -')
    before=#asks; assert(M.classes.use(1))
    local rows={}
    for i=before+1,#asks do rows[#rows+1]=asks[i]:match('%d+$') end
    assert(table.concat(rows,' ')=='9101051','Online asks no tried step\'s row: '..table.concat(rows,' '))
    local _,answer=M.run('class','status')
    assert(answer:find(', band a$'),'Online: the band of the tiers: '..tostring(answer))
    status,M.entry_api,M.tiers.near=kept,api,near
    assert(M.run('class','try','off') and M.run('class','band','auto') and M.classes.pick('vitalist'))
    M.run('class','ready'); quarter(); points('Burst1 VitalStrike - -')
end
before=#asks
assert(M.run('class','burst','fill')==true and asks[#asks]=='228 SBApplyEffectMe 8000407' and #asks==before+1)
-- EVE's own four where the tools are off, within one pass, and the class's again after it. polled: how often a frame
-- asks the native part meanwhile
local function off_and_on(what,off,on,polled)
    off(); quarter(); points('- - - -')
    local polls=ct.burst_polls
    frame(); assert(ct.burst_polls==polls+(polled or 0),what)
    on(); quarter(); points('Burst1 VitalStrike - -')
end
local out=M.gun.out
M.gun.out=function() return true end
quarter(); points('Burst1 VitalStrike - -') -- The rifle out keeps the class's skills on the buttons.
off_and_on('sbo class rifle off',function() M.run('class','rifle','off') end,function() M.run('class','rifle','on') end)
M.gun.out=out
off_and_on('a match',function() link_match={state='playing',mode='ffa'} end,function() link_match=nil end)
off_and_on('another save',function() status=here:gsub('slot=coop','slot=main') end,function() status=here end)
off_and_on('a save with no class',function() status=here:gsub('index=2','index=5') end,function() status=here end)
-- A fault of the Burst buttons leaves the passives their triggers.
off_and_on('a fault',function() status=here:gsub('burst=[^\n]*','burst=fault') end,function() status=here end,1)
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
-- Field dressing
buttons('lancer'); quarter()
local function dressed() local n=0 for _,a in ipairs(asks) do if a:find(' 9101234$') then n=n+1 end end return n end
local function with_hp(n) status=COOP..READY..IN..'burst=- hp='..n..'/1000\n' end
local had,notice=dressed(),W.classes.dressed:format(3,180)
with_hp(300); quarter(); assert(dressed()==had)
with_hp(299)
local photo=M.photo_state
M.photo_state=function() return '1' end; quarter(); assert(dressed()==had,'in photo mode'); M.photo_state=photo
status=status:gsub('\n',' theater=LS_Boss_Intro\n',3); quarter(); assert(dressed()==had,'in a cutscene')
with_hp(299); quarter(); assert(dressed()==had+1 and told(notice)==1)
assert(select(2,M.run('class')):find('; Field dressing 180 s: ready in 180 s, runs 3 s more), rows in',1,true))
-- it holds no tool and no class change back. The other class and another save find the same wait
assert(M.classes.use(1)==true and select(2,M.run('class')):find('Field dressing 180 s: ready in 180 s',1,true))
quarter(); M.run('class','ready'); quarter(); assert(dressed()==had+2)
assert(M.classes.pick('tachyon')==true); seconds(100); assert(dressed()==had+2)
assert(select(2,M.run('class')):find('Field dressing 180 s: ready in 80 s',1,true))
files['sbo-class-7656-4.txt']='v1 class=tachyon\n'
status=status:gsub('index=2','index=4'); assert(M.classes.pick('lancer')); quarter(); assert(dressed()==had+2)
with_hp(299); assert(M.classes.pick('vitalist')); seconds(90); assert(dressed()==had+2)
assert(not select(2,M.run('class')):find('Field dressing',1,true))
assert(M.classes.pick('exoguard')); quarter(); assert(dressed()==had+3)
-- The passives. Second wind's row stays on EVE. The trigger wind of the poll (14 results) starts its clock
do
    local from
    local function asked(row) -- How often since from.
        local n=0
        for i=from+1,#asks do if asks[i]=='228 SBApplyEffectMe '..row then n=n+1 end end
        return n
    end
    local function on_her(rows)
        status=COOP..READY..IN..'burst=1600/1600 open=1 cool=0.0,0.0,0.0,0.0 hp=900/1000\npassive=on shield=0/0 rows='
            ..rows..' near=-\n'
    end
    buttons('vitalist'); from=#asks
    on_her('-'); seconds(3); assert(asked(9101002)==0,'closed')
    files[FILE]=file(0,0,'1.0','-','vitalist earned=1 xp=1 second_wind=10.10.0\n'); begin()
    M.photo_state=function() return '1' end; seconds(3); assert(asked(9101002)==0,'in photo mode'); M.photo_state=photo
    quarter(); quarter(); assert(asked(9101002)==1 and #asks==from+1)
    on_her('9101002'); seconds(5); assert(asked(9101002)==1)
    assert(select(2,M.run('class')):find('Heal pulse 45 s: ready; Second wind 180 s: ready), rows in',1,true))
    assert(select(2,M.run('class')):find(', passives: holds 9101002, guard 0, heal 0, power 0, speed 0, '
        ..'Burst 0 of 400, events: none, band a',1,true),select(2,M.run('class')))
    local notice=W.classes.wind:format(180)
    ct.burst={14}; frame(); assert(told(notice)==1 and #asks==from+1,'The poll starts no button')
    on_her('-'); seconds(10); assert(asked(9101002)==1,'It rests')
    assert(select(2,M.run('class')):find('Second wind 180 s: ready in 170 s), rows in',1,true))
    -- It holds no tool, no class and no variant of another skill back, only its own variant.
    assert(M.classes.use(1)==true and M.run('class','ready')==true)
    ct.burst={14}; frame(); assert(told(notice)==2)
    local points_have=100
    local grades=M.raid_grades
    M.raid_grades={have=function() return points_have end,spend=function(_,n) points_have=points_have-n return true end}
    local ran,line=M.run('class','variant','second_wind','buy')
    assert(ran==false and line==W.classes.why_wait:format(180) and points_have==100,line)
    M.raid_grades=grades
    -- sbo class ready ends its clock. The row comes back
    assert(M.run('class','ready')==true); seconds(1); assert(asked(9101002)==2)
    -- A made-up passive that makes Heal pulse ready sooner: SB's own cooldown of its button is 3 s then, and the button
    -- opens in the frame of the trigger. It reads the clock of the skills on the buttons
    local wind,since=require('fight.classes.passives.list').PASSIVES.second_wind,nil
    quarter(); assert(slot_skills.SBOClass_Burst1.CoolTime==12)
    local wind_on,wind_run=wind.on,wind.run
    wind.soon,wind.on,wind.run='heal_pulse',{'just'},function(x)
        x.p.sooner(20,'heal_pulse')
        x.p.longer('heal_pulse',1,99,0,'none') -- Heal pulse has no effect that runs: nothing to make longer.
        since=x.p.ago('heal_pulse')
    end
    quarter(); assert(slot_skills.SBOClass_Burst1.CoolTime==3)
    ct.burst={1}; frame(); seconds(4); assert(slot_skills.SBOClass_Burst1.UseEnergyAmount==1000000)
    ct.burst={5}; frame(); assert(slot_skills.SBOClass_Burst1.UseEnergyAmount==500)
    assert(since and since>=4 and since<5,tostring(since))
    wind.soon,wind.on,wind.run=nil,wind_on,wind_run
    M.run('class','ready')
    -- sbo class events: the rows of the triggers with no passive that needs them, never with a friend linked
    on_her('9101002'); assert(M.run('class','events','on')==true); seconds(1)
    for _,row in ipairs({9101300,9101302,9101304}) do assert(asked(row)==1,row) end
    on_her('9101002,9101300,9101302,9101304'); ct.burst={7}; frame()
    assert(select(2,M.run('class')):find('events: parry 1, kill 1, wind 2, band a',1,true))
    friend_linked=true; assert(M.run('class','events','off')==false); quarter(); assert(asked(9101316)==1)
    friend_linked=false; assert(M.run('class','events','off')==true)
    -- Another class: her row ends. sbo off: three times more, on the EVE seen last
    on_her('9101002'); seconds(2); from=#asks
    assert(M.classes.pick('exoguard')); quarter(); assert(asked(9101316)==1)
    on_her('-'); assert(M.classes.pick('vitalist')); seconds(3); on_her('9101002'); quarter(); from=#asks
    M.off=true; status=COOP; seconds(6); assert(asked(9101316)==3 and #asks==from+3,asked(9101316)); M.off=false
end
-- The looks (looks/): the shows of the class played with each pass, the lights of a skill with its start from a button or
-- the wheel and those of a passive with its trigger, none where it did not start. Both put away after sbo off and once
-- a kit step has turned the module off. No light while EVE is down, in a cutscene or off
do
    local Shows,Lights=require('fight.classes.looks.shows'),require('fight.classes.looks.lights')
    local new_shows,new_lights=Shows.new,Lights.new
    local did,shows,lights={},nil,nil
    local function note(o,made,name)
        for word,fn in pairs(made) do
            made[word]=function(...) did[#did+1]=name..' '..word..' '..tostring((...)) return fn(...) end
        end
        return made
    end
    Shows.new=function(o) shows=o return note(o,new_shows(o),'shows') end
    Lights.new=function(o) lights=o return note(o,new_lights(o),'lights') end
    local function count(what)
        local n=0
        for _,d in ipairs(did) do if d:find('^'..what) then n=n+1 end end
        did={}
        return n
    end
    buttons('vitalist'); assert(shows and lights)
    count(''); quarter(); assert(count('shows tick vitalist')==1)
    frame(); frame(); assert(count('lights frame')==2)
    ct.burst={2}; frame(); assert(count('lights start vital_strike')==1)
    M.run('class','ready'); count(''); assert(M.classes.use(1)==true and count('lights start heal_pulse')==1)
    assert(M.classes.use(1)==false and count('lights start')==0,'it waits')
    status=status:gsub('bike_life=1','bike_life=3'); ct.burst={2}; frame(); assert(count('lights start')==0)
    assert(lights.off()==true,'EVE down')
    status=COOP..READY:gsub('\n',' theater=LS_Boss_Intro\n'); assert(lights.off()==true,'a cutscene')
    status=COOP..READY..IN; assert(not lights.off() and shows.ready()==true)
    local her,eve=Player.her,{} -- Our own EVE alone: no friend's body, no Online player's.
    Player.her=function() return eve end; assert(lights.eve()==eve); Player.her=her
    M.off=true; assert(lights.off()==true); count(''); quarter(); assert(#did==2)
    assert(did[1]=='lights stop nil' and did[2]=='shows stop nil'); M.off=false
    files[FILE]=file(0,0,'1.0','-','vitalist earned=1 xp=1 second_wind=0.0.0\n'); begin(); quarter(); count('')
    ct.burst={14}; frame(); assert(count('lights start second_wind')==1)
    -- A loop of its own from the first row written on: the exports of a module that is off answer nothing
    local n=#loops
    shows.written(); shows.written(); assert(#loops==n+1 and loops[#loops].ms==1000)
    count(''); loops[#loops].f(); assert(#did==0)
    M.off_modules['fight.classes']='a kit step'; assert(lights.off()==true)
    assert(loops[#loops].f()==nil and count('lights stop')==1); loops[#loops].f(); assert(count('shows stop')==1)
    M.off_modules['fight.classes']=nil
    Shows.new,Lights.new=new_shows,new_lights
end
-- an older native part: no button is ever pointed
ct.missing=true
buttons('vitalist'); seconds(3); points('- - - -'); ct.missing=false
assert(select(2,M.run('class')):find('4 own (no native part)',1,true))
StaticFindObject=real_find
files['sbo-class-7656-2.txt'],files['sbo-class-7656-4.txt'],files[FILE]='v1 class=lancer\n',nil,nil
status=COOP..READY
-- the Online page's Classes entry (export class_block, its own category in the left list): the class as its value,
-- its row's press a function that opens the tree screen once SB closed the pause menu. Back there asks closet's
-- pause_open_equip once the input is back, then enters the Online page on Classes once SB shows a tab; once only.
-- Opened elsewhere (the SBO menu's page, sbo class screen), Back only closes it. A pause menu that does not show in
-- 2 s: one line, nothing entered. Closet off: one line, nothing asked.
do
    begin(); kit_ready,kit_off=true,false
    local block=M.class_block(W)
    assert(block.own and block.id=='classes' and block.label==W.modules['fight.classes'])
    assert(block.rows[1].text==W.classes.screen.row and block.rows[1].shown==W.classes.names.lancer
        and block.rows[1].desc==W.classes.screen.row_note)
    local row_ok,row_note,row_go=block.rows[1].press(1)
    assert(row_ok and row_note==nil and type(row_go)=='function' and not M.class_tree_screen.is_open())
    row_go(); M.classes.tick(); assert(M.class_tree_screen.is_open())
    local opens,entered,shown_tab=0,nil,'none'
    local real_open,real_page=M.pause_open_equip,M.pause_page
    M.pause_open_equip=function() opens=opens+1; return 'opened' end
    M.pause_page=function() return shown_tab end
    M.pause_tab.enter_online=function(_,cat) entered=cat; return true end
    M.class_tree_screen.nav('back')
    assert(not M.class_tree_screen.is_open() and opens==0,'not while the input is held')
    clock=clock+1; M.classes.tick(); assert(opens==1 and entered==nil,'asked once the input is back')
    M.classes.tick(); assert(opens==1 and entered==nil,'no tab shown yet: it waits')
    shown_tab=1; M.classes.tick(); assert(entered=='classes' and opens==1)
    entered=nil; M.classes.tick(); assert(entered==nil,'once')
    assert(M.run('class','screen')); M.class_tree_screen.nav('back'); clock=clock+1; M.classes.tick()
    assert(opens==1,'opened by sbo class screen: Back only closes it')
    local real_busy=M.open_screen
    M.open_screen=function() return M.menu end -- Another screen holds the input: the row's open refused.
    row_go(); clock=clock+2; M.classes.tick(); M.open_screen=real_busy
    assert(not M.class_tree_screen.is_open())
    assert(M.run('class','screen')); M.class_tree_screen.nav('back'); clock=clock+1; M.classes.tick()
    assert(opens==1,'a refused row open, then sbo class screen: Back only closes it')
    shown_tab='none'; row_go(); M.classes.tick(); M.class_tree_screen.nav('back')
    clock=clock+1; M.classes.tick(); assert(opens==2)
    clock=clock+3; M.classes.tick(); shown_tab=1; M.classes.tick(); assert(entered==nil,'given up after 2 s')
    -- sbo off before the ask: the way back is dropped, so a later sbo on opens no pause menu out of nowhere.
    shown_tab='none'; row_go(); M.classes.tick(); M.class_tree_screen.nav('back')
    M.class_rows.tick(true); clock=clock+1; M.classes.tick()
    assert(opens==2,'sbo off drops the way back')
    M.pause_open_equip=Loader.STUB
    row_go(); M.classes.tick(); M.class_tree_screen.nav('back'); clock=clock+1; M.classes.tick(); M.classes.tick()
    assert(entered==nil,'closet off: nothing entered')
    M.pause_open_equip,M.pause_page,M.pause_tab.enter_online=real_open,real_page,nil
end
-- sbo class trainer: Lieutenant Aria's class screen on the class played. Its Class tree button opens the tree over
-- it, Back returns to it, the next Back closes it: no menu opens
do
    begin(); kit_ready,kit_off=true,false; M.classes.tick()
    require('fight.classes.trainer.body').load=function(part) painting=part return false end
    ran,answer=M.run('class','trainer')
    assert(ran and M.class_tree_screen.is_open() and kit_shown.class_choice and kit_holder=='class_choice',tostring(answer))
    -- both cover the whole screen: over the SBO menu, under the host's join question, the banner and the sanction card
    local place={}
    for i,name in ipairs(kit_order) do place[name]=i end
    for _,name in ipairs({'class_choice','class_tree','class_tree_lane4','aria_talk'}) do
        assert(place[name]>place.sbo_menu,name)
        for _,over in ipairs({'ask','ask_popup','notices_banner','sanction','sanction_popup'}) do
            assert(place[name]<place[over],name..' is drawn over '..over)
        end
    end
    -- E and Q on the keyboard: the first class of the pair after, of the pair before
    local shown=kit_views.class_choice.name
    assert(shown.s==W.classes.names.lancer); key('E'); assert(shown.s==W.classes.names.tachyon,shown.s)
    key('Q'); assert(shown.s==W.classes.names.descender,shown.s); key('DOWN_ARROW')
    assert(shown.s==W.classes.names.lancer,shown.s)
    clock=clock+1
    M.class_tree_screen.nav('right'); M.class_tree_screen.nav('select')
    assert(kit_shown.class_tree and kit_holder=='class_tree' and M.class_tree_screen.page_open())
    for _=1,4 do clock=clock+0.25; M.classes.tick(); M.classes.frame() end
    assert(kit_shown.class_tree and not kit_shown.class_choice and kit_holder=='class_tree' and kit_input)
    assert(painting and painting.asset and painting.path==(require('fight.classes.ui.art').painting('lancer')))
    M.class_tree_screen.nav('back')
    assert(kit_shown.class_choice and kit_holder=='class_choice' and M.class_tree_screen.is_open())
    for _=1,4 do clock=clock+0.25; M.classes.tick(); M.classes.frame() end
    assert(kit_shown.class_choice and not kit_shown.class_tree and kit_holder=='class_choice' and kit_input)
    M.class_tree_screen.nav('back'); assert(not M.class_tree_screen.is_open() and not M.class_tree_screen.page_open())
    for _=1,4 do clock=clock+0.25; M.classes.tick(); M.classes.frame() end
    assert(not kit_input and not kit_shown.class_choice and not M.menu.is_open())
    -- a save without classes: refused in the player's words, no drawing read
    local read=#art.imports; M.classes.tick(); assert(#art.imports==read+1)
    status='mod=x steamid=7656\nslot=story index=1\n'..READY
    M.classes.tick(); assert(#art.imports==read+1,'a drawing read without a class')
    ran,answer=M.run('class','trainer')
    assert(ran==false and answer==W.classes.why_save and not M.class_tree_screen.is_open(),tostring(answer))
    status=COOP..READY
end
-- her talk has EVE's lines on a coop save with EVE's look alone: in Online the player is a new squad member
do
    local given
    local Talk=require('fight.classes.trainer.talk')
    local new=Talk.new
    Talk.new=function(o) given=o return new(o) end
    begin(); Talk.new=new
    local real,look=M.character_look,0
    M.character_look=function() return look end
    assert(given.eve()==true and given.online()~=true)
    look=1; assert(given.eve()==false,'another character')
    look=0; status='mod=x steamid=7656\nslot=online index=0 marker=none saves=online\n'..READY
    assert(given.online()==true and given.eve()==false,'Online: not EVE')
    status=COOP..READY; M.character_look=real
end
-- her training ground: one tick a classes tick, one a rows tick after sbo off, so its props leave then
do
    local Ground=require('fight.classes.trainer.ground.ground')
    local new,ticks=Ground.new,0
    Ground.new=function() return {tick=function() ticks=ticks+1 end} end
    begin(); Ground.new=new
    M.classes.tick(); assert(ticks==1,ticks)
    M.class_rows.tick(false); assert(ticks==1,ticks)
    M.class_rows.tick(true); assert(ticks==2,'sbo off: '..ticks)
end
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
