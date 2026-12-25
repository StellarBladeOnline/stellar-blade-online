-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy/host.lua with the real legacy main.lua and fake UE4SS functions, in a temporary Mods folder:
-- _G keeps its keys and UE4SS functions; SP's folder is StellarBladeOnline\SurvivalProtocol, made when missing; SP's
-- files come from legacy/ and never from a Scripts folder of SP; SP's timer runs from frame() and not while off; every
-- callback handed to UE4SS through the env stops at off; SP's NotifyOnNewObject watches never reach UE4SS and are
-- polled from frame() on the game thread while SP's run is on; mods.txt with RoguelikeMode : 1 or enabled.txt in
-- RoguelikeMode loads nothing; spnet.lua is a stand-in that is never available, so SP's co-op runs on sbonet.lua with
-- SBO installed. main.lua finds UE4SS.log from Mods\RoguelikeMode and from Mods\StellarBladeOnline\SurvivalProtocol.
-- The player's files of the old Mods\RoguelikeMode are copied in once before SP loads (Host.carry).
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local say=print
local SEP=package.config:sub(1,1)
local io_open,lua_loadfile=io.open,loadfile
local NAMES={'announcer','coop','coopmenu','generated','hazards','main','sbo','sbonet','spaudio','spmenu','spnet'}

local function mkdir(path)
    os.execute(SEP=='\\' and ('mkdir "'..path..'"') or ("mkdir -p '"..path.."'"))
end
local function write(path,text)
    local f=assert(io_open(path,'wb'))
    f:write(text)
    f:close()
end
-- A Mods folder with mods.txt, the installed SP's old folder RoguelikeMode and SP's folder
-- StellarBladeOnline\SurvivalProtocol (not made when has_sp is false). The Scripts folder of each holds a decoy of each
-- SP file that raises when it runs. Gives SBO's folder (o.folder), SP's and the old one.
local function mods(line,has_sp)
    local root=os.tmpname()
    os.remove(root)
    local old=root..SEP..'RoguelikeMode'
    local sp=root..SEP..'StellarBladeOnline'..SEP..'SurvivalProtocol'
    for _,at in ipairs(has_sp~=false and {old,sp} or {old}) do
        mkdir(at..SEP..'Scripts')
        for _,name in ipairs(NAMES) do
            write(at..SEP..'Scripts'..SEP..name..'.lua',"error('read from SP\\\\Scripts')")
        end
    end
    write(root..SEP..'mods.txt','Keybinds : 1\n'..line..'\nBPModLoaderMod : 1\n')
    return root..SEP..'StellarBladeOnline',sp,old
end

-- Every path io.open and loadfile are asked for.
local opened={}
io.open=function(path,...) opened[#opened+1]=tostring(path) return io_open(path,...) end
loadfile=function(path,...) opened[#opened+1]=tostring(path) return lua_loadfile(path,...) end

-- Fake UE4SS: each registration kept with its callback.
local hooks,news,binds,maps,raw={},{},{},{},{}
local printed={}
RegisterHook=function(path,pre,post) hooks[#hooks+1]={path,pre,post} return 1,2 end
NotifyOnNewObject=function(class,f) news[#news+1]={class,f} end
RegisterKeyBind=function(key,a,b) binds[#binds+1]={key,b or a} end
RegisterLoadMapPreHook=function(f) maps[#maps+1]=f end
RegisterLoadMapPostHook=function(f) maps[#maps+1]=f end
ExecuteWithDelay=function(_,f) raw[#raw+1]=f end
ExecuteInGameThread=function(f) raw[#raw+1]=f end
StaticFindObject=function() return nil end
FindFirstOf=function() return nil end
FindAllOf=function() return nil end
StaticConstructObject=function() return nil end
LoadAsset=function() return nil end
FName=function(s) return s end
FText=function(s) return s end
Key=setmetatable({},{__index=function(_,k) return k end})
ModifierKey=setmetatable({},{__index=function(_,k) return k end})
print=function(...) printed[#printed+1]=table.concat({...},' ') end

-- SP's load calls math.randomseed: SBO's random numbers must not be reseeded.
local randomseed,reseeded=math.randomseed,0
math.randomseed=function() reseeded=reseeded+1 end

local Host=require('online.modes.sp.legacy.host')
-- Each frame() lists every class here; the intervals of Host.POLL_S and Host.IDLE_POLL_S have their own test (k3).
Host.POLL_S=0
Host.IDLE_POLL_S=0
Host.KEY_S=0 -- Likewise each frame() reads the keys; Host.KEY_S has its own test (k5).
local off=false
-- The player controller: IsInputKeyDown reads pressed (Unreal key names).
local pressed={}
local test_pc={IsValid=function() return true end,IsInputKeyDown=function(_,k) return pressed[k.KeyName]==true end}
local function start(folder,extra)
    local logs={}
    local o={folder=folder,off=function() return off end,log=function(m) logs[#logs+1]=m end,
        controller=function() return test_pc end}
    for k,v in pairs(extra or {}) do o[k]=v end
    local legacy=Host.start(o)
    return legacy,logs
end
-- The first path opened in the Scripts folder of one of the folders given; nil when none was.
local function from_sp_scripts(...)
    for _,sp in ipairs({...}) do
        for _,p in ipairs(opened) do
            if p:sub(1,#sp+8)==sp..'\\Scripts' or p:sub(1,#sp+8)==sp..'/Scripts' then return p end
        end
    end
    return nil
end

-- a. _G as before: the same keys, the same UE4SS functions.
local before={}
for k,v in pairs(_G) do before[k]=v end
local folder,sp,old_sp=mods('RoguelikeMode : 0')
local legacy,logs=start(folder)
for k,v in pairs(_G) do assert(before[k]==v,'_G.'..tostring(k)..' is new or changed') end
for k in pairs(before) do assert(rawget(_G,k)~=nil,'_G.'..tostring(k)..' is gone') end
for _,name in ipairs({'RegisterHook','NotifyOnNewObject','RegisterKeyBind','ExecuteWithDelay','ExecuteInGameThread',
    'print','StaticFindObject'}) do
    assert(_G[name]==before[name],name..' replaced in _G')
    assert(rawget(legacy.env,name)~=nil and legacy.env[name]~=_G[name],name..' not SP\'s own in its env')
end

-- b. The whole legacy main.lua ran; SP's folder is StellarBladeOnline\SurvivalProtocol; its siblings came from legacy/.
-- The old folder holds none of the player's files: no carry line.
assert(legacy.loaded==true and legacy.why==nil,tostring(legacy.why))
local env=legacy.env
assert(env.RL_MOD_DIR==sp,'RL_MOD_DIR '..tostring(env.RL_MOD_DIR)..' is not '..sp)
assert(env._G==env,'env._G is not env')
assert(env.rlBossHpHoldTick~=nil,'main.lua stopped before its end')
assert(type(env.RL_SBO)=='table' and type(env.RL_AUDIO)=='table','sbo.lua or spaudio.lua not loaded')
assert(type(env.modIcon)=='function','announcer.lua not loaded in the env')
assert(env.RL_TIMER_MODE:find('every frame',1,true),env.RL_TIMER_MODE)
assert(not from_sp_scripts(sp,old_sp),'read from a Scripts folder of SP: '..tostring(from_sp_scripts(sp,old_sp)))
for _,line in ipairs(printed) do assert(not line:find('read from SP',1,true),line) end
assert(reseeded==0,'SP reseeded SBO\'s random numbers')
assert(#raw==0,'SP handed '..#raw..' callbacks to UE4SS\'s own timers')
assert(#news==0,'SP handed '..#news..' new-object callbacks to UE4SS')
assert(#binds==0,'SP handed '..#binds..' key binds to UE4SS')
-- Three lines: coopmenu.lua's key binds refused (g2), SP's NotifyShowEvent hooks kept from UE4SS (k7), then the load.
assert(#logs==3 and logs[1]:find('coopmenu',1,true) and logs[2]:find('NotifyShowEvent hooks are not handed',1,true)
    and logs[3]:find('loaded',1,true),table.concat(logs,' | '))
-- SB sends NotifyShowEvent off the game thread: none of SP's hooks on it reaches UE4SS (k7).
for _,h in ipairs(hooks) do
    assert(not tostring(h[1]):find(':NotifyShowEvent',1,true),'SP hooked '..tostring(h[1])..' through UE4SS')
end

-- c. A timer SP queues runs at the next frame(), not while off.
local ran=0
env.ExecuteWithDelay(0,function() ran=ran+1 end)
off=true
legacy.frame()
assert(ran==0,'the timer ran while off')
off=false
legacy.frame()
assert(ran==1,'the timer ran '..ran..' times')
legacy.frame()
assert(ran==1,'the timer ran again')

-- c2. A callback of SP's queue that holds the frame RL_TQ_SLOW_MS or more is logged with where it was written; a quick
-- one is not. The queue swaps two tables: no new table each frame.
local function slow() local t=os.clock() while os.clock()-t<(env.RL_TQ_SLOW_MS+4)/1000 do end end
local first_print=#printed+1
env.ExecuteWithDelay(0,slow)
env.ExecuteWithDelay(0,function() end)
legacy.frame()
local said={}
for i=first_print,#printed do if printed[i]:find('SLOW TIMER',1,true) then said[#said+1]=printed[i] end end
assert(#said==1,'slow timer lines: '..#said)
assert(said[1]:find('SLOW TIMER tm host_test:',1,true),'the slow timer is not named: '..said[1])
local tables={}
for _=1,6 do
    env.ExecuteWithDelay(0,function() end)
    env.ExecuteWithDelay(60000,function() end)
    legacy.frame()
    tables[env.RL_TQ]=true
end
local kinds=0
for _ in pairs(tables) do kinds=kinds+1 end
assert(kinds<=2,'the queue made '..kinds..' tables in 6 frames')
-- c3. Each callback's heap growth goes to rlHeapBy under its tag (a drop counts as 0); SP's PERF report names the 6
-- blocks that grew the heap most and starts the next wave's sums empty.
env.rlHeapBy={}
collectgarbage('stop')
env.ExecuteWithDelay(0,function() local t={} for i=1,2000 do t[i]={} end end)
legacy.frame()
collectgarbage('restart')
local garbage_tag,garbage_kb
for k,v in pairs(env.rlHeapBy) do if k:find('tm host_test:',1,true) then garbage_tag,garbage_kb=k,v end end
assert(garbage_tag and garbage_kb>50,'the heap growth of a callback is not in rlHeapBy: '..tostring(garbage_kb))
env.rlPerf.n,env.rlPerf.sum,env.rlPerf.worst=1,0.016,0.016
first_print=#printed+1
env.rlPerfReport(2)
said={}
for i=first_print,#printed do if printed[i]:find('PERF lua heap growth by block (KB this wave): ',1,true) then said[#said+1]=printed[i] end end
assert(#said==1 and said[1]:find(garbage_tag,1,true),'no heap growth line with the callback: '..table.concat(said,' | '))
assert(next(env.rlHeapBy)==nil,'rlHeapBy not emptied for the next wave')
-- c4. Fresh closures that each grow the heap a little are summed under one name without a tag of their own: building
-- a tag per closure made more garbage than the closures did. Crumbs are off here, so only the pump's own work counts.
-- The frame's growth is compared with a frame of 400 callbacks that make nothing; the difference is the 400 small
-- tables (56 bytes each) and what the pump adds for them.
local crumbs_before=env.rlCrumbAll
env.rlCrumbAll=false
local function frame_growth(make)
    for _=1,400 do env.ExecuteWithDelay(0,make()) end
    collectgarbage('collect')
    collectgarbage('stop')
    local h=collectgarbage('count')
    legacy.frame()
    local g=(collectgarbage('count')-h)*1024
    collectgarbage('restart')
    return g
end
local grew_none=frame_growth(function() return function() end end)
env.rlHeapBy={}
local tags_made,cb_tag=0,env.rlCbTag
env.rlCbTag=function(...) tags_made=tags_made+1 return cb_tag(...) end
local grew_small=frame_growth(function() return function() local t={} end end)
env.rlCbTag=cb_tag
env.rlCrumbAll=crumbs_before
assert(tags_made==0,'the pump made '..tags_made..' tags for 400 small callbacks')
assert(grew_small-grew_none<400*120,'400 small callbacks grew the heap '..(grew_small-grew_none)..' bytes more than 400 empty ones')
assert((env.rlHeapBy['tm small'] or 0)>0,'the small callbacks are not summed under tm small')
env.rlHeapBy={}

-- d. While off, no callback handed to UE4SS through the env reaches SP: neither SP's own (its queue stays as it is)
-- nor one of ours; once on, ours do (a key's through SP's queue at the next frame).
local n=#env.RL_TQ
off=true
for _,h in ipairs(hooks) do h[2]() if h[3] then h[3]() end end
for _,o in ipairs(news) do o[2]({}) end
for _,b in ipairs(binds) do b[2]() end
for _,f in ipairs(maps) do f() end
assert(#env.RL_TQ==n,'SP queued '..(#env.RL_TQ-n)..' callbacks while off')
local reached={}
local function spy(name) return function() reached[name]=(reached[name] or 0)+1 end end
local first=#hooks+1
env.RegisterHook('/Script/Engine.Actor:Test',spy('pre'),spy('post'))
env.RegisterKeyBind(Key.F12,spy('key'))
env.RegisterKeyBind(Key.F11,{ModifierKey.CONTROL},spy('key with modifiers'))
local map=#maps+1
env.RegisterLoadMapPreHook(spy('map pre'))
env.RegisterLoadMapPostHook(spy('map post'))
local function fire()
    hooks[first][2]()
    hooks[first][3]()
    pressed={F12=true}
    legacy.frame()
    pressed={LeftControl=true,F11=true}
    legacy.frame()
    pressed={}
    maps[map]()
    maps[map+1]()
    legacy.frame()
end
fire()
assert(next(reached)==nil,'reached while off: '..tostring(next(reached)))
off=false
fire()
for _,name in ipairs({'pre','post','key','key with modifiers','map pre','map post'}) do
    assert(reached[name]==1,name..' reached '..tostring(reached[name])..' times once on')
end

-- d2. SP's key binds are read on the game thread (frame()): once at the press, held or not; only with exactly the
-- bind's modifiers; none without a controller; a key with no Unreal name is refused with a line.
local kp,kp_logs=start((mods('RoguelikeMode : 0')))
local hits={}
kp.env.RegisterKeyBind(Key.SPACE,function() hits[#hits+1]='space' end)
kp.env.RegisterKeyBind(Key.K,{ModifierKey.CONTROL},function() hits[#hits+1]='ctrl k' end)
kp.env.RegisterKeyBind(Key.NUM_LOCK,function() hits[#hits+1]='num lock' end)
local function frames(keys,n) pressed=keys for _=1,n do kp.frame() end end
frames({SpaceBar=true},3)
frames({},1)
frames({SpaceBar=true},1)
frames({SpaceBar=true,LeftShift=true},1)
frames({K=true},2)
frames({K=true,RightControl=true},2)
frames({K=true,RightControl=true,LeftAlt=true},1)
frames({},1)
assert(table.concat(hits,' ')=='space space ctrl k','key binds fired as '..table.concat(hits,' '))
local refused=0
for _,l in ipairs(kp_logs) do if l:find('key bind NUM_LOCK is not kept',1,true) then refused=refused+1 end end
assert(refused==1,'NUM_LOCK was not refused once: '..table.concat(kp_logs,' | '))
-- The kept controller gone and none to read.
local pc_was,valid_was=test_pc,test_pc.IsValid
pc_was.IsValid=function() return false end
test_pc=nil
hits={}
frames({SpaceBar=true},2)
test_pc,pc_was.IsValid=pc_was,valid_was
assert(#hits==0,'a key fired with no controller')
assert(#binds==0,'a key bind went to UE4SS')
pressed={}

-- e. The installed SP on (RoguelikeMode : 1 in mods.txt or enabled.txt in RoguelikeMode): nothing loads, one line,
-- frame() does nothing.
for _,case in ipairs({{'RoguelikeMode : 1','RoguelikeMode : 0'},{'RoguelikeMode:1','RoguelikeMode : 0'},
    {'RoguelikeMode : 0','RoguelikeMode : 0',true}}) do
    local f,_,o=mods(case[1])
    if case[3] then write(o..SEP..'enabled.txt','') end
    local counts={#hooks,#news,#binds,#maps}
    local l,said=start(f)
    assert(l.loaded==false and l.why,'loaded with '..case[1])
    assert(#said==1 and said[1]:find(case[2],1,true),case[1]..': '..table.concat(said,' | '))
    l.frame()
    assert(#hooks==counts[1] and #news==counts[2] and #binds==counts[3] and #maps==counts[4],
        'registered with '..case[1])
end
-- No SP folder: it is made and SP loads from it.
local made_folder,made_sp=mods('RoguelikeMode : 0',false)
assert(not os.rename(made_sp,made_sp),'SP\'s folder is there')
local made=start(made_folder)
assert(made.loaded==true,'not loaded without SP\'s folder: '..tostring(made.why))
-- Code 13: SP keeps a file in its folder open.
local there,_,code=os.rename(made_sp,made_sp)
assert(there or code==13,made_sp..' not made')
assert(made.env.RL_MOD_DIR==made_sp,'RL_MOD_DIR '..tostring(made.env.RL_MOD_DIR)..' is not '..made_sp)

-- f. spnet.lua is not shipped: SP's dofile and require of it give a stand-in whose net is never available, so
-- coopmenu.lua goes on and sets SP's co-op up; nothing came from a Scripts folder of SP.
for _,N in ipairs({env.dofile(sp..'\\Scripts\\spnet.lua'),env.require('spnet')}) do
    local net=N.new({dir=sp,log=function() end})
    assert(net.available()==false and tostring(net.why):find('spnet.lua is not shipped in SBO',1,true),tostring(net.why))
    assert(#net.take()==0 and net.tick().loaded==false,'the stand-in net has a state')
    net.cmd('host public')
end
assert(env.rlCoop~=nil and env.rlCoopSbo==false,'SP\'s coop not set up without SBO')
assert(not from_sp_scripts(sp,old_sp),'read from a Scripts folder of SP: '..tostring(from_sp_scripts(sp,old_sp)))

-- g. With SBO installed (StellarBladeOnline.dll and StellarBladeOnline : 1), SP's co-op runs on sbonet.lua over SBO's
-- link.
local sbo_folder=mods('RoguelikeMode : 0\nStellarBladeOnline : 1')
write(sbo_folder..SEP..'StellarBladeOnline.dll','')
local sbo_legacy,sbo_logs=start(sbo_folder)
assert(sbo_legacy.loaded==true,tostring(sbo_legacy.why))
assert(sbo_legacy.env.rlCoopSbo==true and sbo_legacy.env.rlCoop~=nil,'SP\'s coop is not on sbonet.lua with SBO')

-- g2. coopmenu.lua's session popup and keys are not the player's: SBO hosts and joins, sbonet.lua drops SP's own host,
-- join, invite and leave. None of coopmenu's key binds is kept (one line says so): C on SP's menu opens no popup.
-- spmenu.lua's popup drawer is SBO's refusal. SP's co-op line bridge (rlCoop) stays.
local coop_said=0
for _,l in ipairs(sbo_logs) do
    if l:find("coopmenu.lua's key binds are not kept",1,true) then coop_said=coop_said+1 end
end
assert(coop_said==1,'coopmenu.lua\'s key binds not refused once: '..table.concat(sbo_logs,' | '))
local sp_menu=sbo_legacy.env.require('spmenu')
sp_menu.visible=function() return true end
for _,keys in ipairs({{C=true},{},{},{G=true},{},{}}) do pressed=keys sbo_legacy.frame() end
pressed={}
assert(sbo_legacy.env.rlCoopPop==nil and sbo_legacy.env.rlCoopPopClosedAt==nil,'a coopmenu key opened its popup')
assert(not debug.getinfo(sp_menu.invitePopup,'S').source:find('spmenu.lua',1,true),'spmenu.lua draws coopmenu\'s popup')
assert(sp_menu.invitePopup({{name='HOST A PUBLIC GAME',tag=''}},'','CO-OP')==false,'the popup is drawn')
assert(sbo_legacy.env.rlCoop~=nil,'SP\'s co-op line bridge is gone')

-- h. On Windows os.rename(dir,dir) fails with code 13 while a file in SP's folder is open (SP's announcer helper
-- plays its music from there across a Lua reload): the folder is there, it is not made again and SP loads.
local busy_folder,busy_sp=mods('RoguelikeMode : 0')
local rename,execute=os.rename,os.execute
local made_again=0
os.rename=function(a,b)
    if a==busy_sp then return nil,busy_sp..': Permission denied',13 end
    return rename(a,b)
end
os.execute=function(...) made_again=made_again+1 return execute(...) end
local busy=start(busy_folder)
os.rename,os.execute=rename,execute
assert(busy.loaded==true,'not loaded with a file open in SP\'s folder: '..tostring(busy.why))
assert(made_again==0,'SP\'s folder made again while a file in it is open')

-- h2. The platform picks the mkdir command, not the separator of the script path: a newer UE4SS gives that path with
-- '/' on Windows too. cmd.exe gets the folder with '\' in double quotes. Nothing is made here (os.execute stubbed).
local config=package.config
local commands={}
os.rename=function() return nil,'missing',2 end
os.execute=function(c) commands[#commands+1]=c end
for _,platform in ipairs({'\\\n;\n?\n!\n-\n','/\n;\n?\n!\n-\n'}) do
    package.config=platform
    local made=start('C:/Games/Mods/StellarBladeOnline')
    assert(made.loaded==false and made.why:find('could not be made',1,true),tostring(made.why))
end
package.config,os.rename,os.execute=config,rename,execute
assert(#commands==2 and commands[1]=='mkdir "C:\\Games\\Mods\\StellarBladeOnline\\SurvivalProtocol" 2>nul'
    and commands[2]=="mkdir -p 'C:/Games/Mods/StellarBladeOnline/SurvivalProtocol'",
    'mkdir commands: '..table.concat(commands,' | '))

-- i. mods.txt saved with a UTF-8 BOM and RoguelikeMode : 1 on its first line: nothing loads.
local bom_folder=mods('')
write(bom_folder:gsub('StellarBladeOnline$','mods.txt'),'\239\187\191RoguelikeMode : 1\r\nKeybinds : 1\r\n')
local bom,bom_said=start(bom_folder)
assert(bom.loaded==false and #bom_said==1 and bom_said[1]:find('RoguelikeMode : 0',1,true),
    'loaded with a BOM before RoguelikeMode : 1: '..table.concat(bom_said,' | '))

-- j. SP's loops run in the order they were added, as in UE4SS; one that returns true stops.
local order={}
env.LoopInGameThreadAfterFrames(1,function() order[#order+1]='a' return true end)
env.LoopInGameThreadAfterFrames(1,function() order[#order+1]='b' end)
legacy.frame()
legacy.frame()
assert(table.concat(order,' ')=='a b b','loops ran as '..table.concat(order,' '))

-- k. SP's new-object watches inside SBO: nothing goes to UE4SS (its callbacks ran on the loader thread in SBO's Lua
-- state); frame() lists each polled class's actors while SP's run is on and hands SP each one it has not seen. A class
-- that is not polled is refused with a line. The first list of a run with no map load since the run was off only sets
-- the seen list; after a map load every actor is new. A callback's error is logged and the others still run.
local lists,listed={},{}
local function actor(n) return {GetAddress=function() return n end,n=n} end
local function seq(n)
    return {SequencePlayer={IsValid=function() return true end,GetAddress=function() return n end,n=n}}
end
local polled,poll_logs=start((mods('RoguelikeMode : 0')),{actors=function(class,name)
    listed[#listed+1]=name
    return lists[class]
end})
assert(polled.loaded==true,tostring(polled.why))
local pe=polled.env
local news_before=#news
local got={}
local function watch(class,tag)
    pe.NotifyOnNewObject(class,function(obj)
        got[#got+1]=tag..obj.n
        if obj.n==99 then error('boom') end
    end)
end
-- SP's own three watches (main.lua's) stay in the list; these are the test's own, on the same classes. SP's callbacks
-- return at once here: its run is over (rlRunOver).
watch('/Script/SB.SBCharacter','c')
watch('/Script/MovieScene.MovieSceneSequencePlayer','s')
pe.NotifyOnNewObject('/Script/Engine.Actor',function() got[#got+1]='actor' end)
assert(#news==news_before,'a watch went to UE4SS')
local refused=0
for _,l in ipairs(poll_logs) do if l:find('/Script/Engine.Actor is not kept',1,true) then refused=refused+1 end end
assert(refused==1,'the unpolled class was not refused once: '..table.concat(poll_logs,' | '))
pe.rlRunOver=true
lists['/Script/SB.SBCharacter']={actor(1),actor(2)}
lists['/Script/LevelSequence.LevelSequenceActor']={seq(10)}
pe.rlLoadCount,pe.rlRunActive=5,false
polled.frame()
assert(#listed==0,'listed while the run is off')
pe.rlRunActive=true -- On with no map load: what is there only sets the seen list.
polled.frame()
assert(#got==0,'actors already there reached SP: '..table.concat(got,' '))
lists['/Script/SB.SBCharacter']={actor(1),actor(2),actor(3)}
polled.frame()
assert(table.concat(got,' ')=='c3','a new actor reached SP as '..table.concat(got,' '))
polled.frame()
assert(#got==1,'the same actor reached SP twice')
pe.rlLoadCount=6 -- A map load: every actor is new.
lists['/Script/SB.SBCharacter']={actor(1),actor(99),actor(4)}
lists['/Script/LevelSequence.LevelSequenceActor']={seq(11),{SequencePlayer=nil}}
polled.frame()
assert(table.concat(got,' ')=='c3 c1 c99 c4 s11','after a map load: '..table.concat(got,' '))
local errs=0
for _,l in ipairs(poll_logs) do
    if l:find("SP's new SBCharacter callback",1,true) and l:find('boom',1,true) then errs=errs+1 end
end
assert(errs==1,'a callback error was not logged once: '..table.concat(poll_logs,' | '))
-- Off, then on after a map load: the run map's actors were all built while the run was on.
pe.rlRunActive=false
polled.frame()
pe.rlLoadCount,pe.rlRunActive=7,true
got={}
lists['/Script/SB.SBCharacter']={actor(5)}
lists['/Script/LevelSequence.LevelSequenceActor']={}
polled.frame()
assert(table.concat(got,' ')=='c5','the run map\'s actors: '..table.concat(got,' '))
-- sbo off: nothing listed.
local n_listed=#listed
off=true
polled.frame()
off=false
assert(#listed==n_listed,'listed while off')
-- A new actor at the address of one destroyed since the last poll: a destroyed actor leaves the list first, so the
-- address is not in the last list, its name is read and differs: it is new. An actor that stays at its address
-- (a pooled body) is not new and its name is read only once, when its address first comes.
local reads=0
local function named(n,name)
    return {GetAddress=function() return n end,
        GetFName=function() reads=reads+1 return {ToString=function() return name end} end,n=n}
end
got={}
lists['/Script/SB.SBCharacter']={named(20,'BP_Enemy_C_1')}
polled.frame()
lists['/Script/SB.SBCharacter']={}
polled.frame()
lists['/Script/SB.SBCharacter']={named(20,'BP_Enemy_C_2')}
polled.frame()
polled.frame()
assert(table.concat(got,' ')=='c20 c20','an address used again was not new once: '..table.concat(got,' '))
-- The accepted limit (host.lua key_of's shortcut): a new actor at an address of the last list, between two polls, keeps
-- the old name and is not new. This pins the limit: a fix of it changes this assert.
lists['/Script/SB.SBCharacter']={named(20,'BP_Enemy_C_3')}
polled.frame()
assert(table.concat(got,' ')=='c20 c20','the shortcut changed: an address used again between two polls was new: '
    ..table.concat(got,' '))
-- sbo off or the module off: no poll runs, so the seen list goes stale. The first poll after it reads every name again
-- and an address used again while off is new.
lists['/Script/SB.SBCharacter']={named(21,'BP_Enemy_C_4')}
polled.frame()
got={}
off=true
polled.halt('sbo off')
polled.frame()
off=false
lists['/Script/SB.SBCharacter']={named(21,'BP_Enemy_C_5')}
polled.frame()
assert(table.concat(got,' ')=='c21','an address used again while off was not new: '..table.concat(got,' '))
reads=0
polled.frame()
assert(reads==0 and table.concat(got,' ')=='c21','the poll after the first one read names again: '..reads)
got={'c20','c20'}
-- Back with its old name after a list without it: new, as before (only the last list is kept).
lists['/Script/SB.SBCharacter']={}
polled.frame()
lists['/Script/SB.SBCharacter']={named(20,'BP_Enemy_C_2')}
polled.frame()
assert(table.concat(got,' ')=='c20 c20 c20','an actor back in the list was not new: '..table.concat(got,' '))
reads=0
for _=1,5 do polled.frame() end
assert(reads==0,'a kept address had its name read '..reads..' times')
assert(table.concat(got,' ')=='c20 c20 c20','a kept actor reached SP again: '..table.concat(got,' '))
-- After a map load every name is read again (once for SP's own SBCharacter watch, once for the test's): an address of
-- the old map can hold a new actor.
pe.rlLoadCount=8
polled.frame()
assert(reads==2 and table.concat(got,' ')=='c20 c20 c20 c20','after a map load: reads '..reads..', '..table.concat(got,' '))
-- A class core/unreal.lua listed by a walk (its class hash not proven) is listed again only after Host.WALK_S seconds of
-- os.clock, or at once after a map load.
local t,walks=100,0
local real_clock=os.clock
os.clock=function() return t end
local walked=start((mods('RoguelikeMode : 0')),{actors=function(class,name)
    if name=='SBCharacter' then walks=walks+1 end
    return {},'walk'
end})
local we=walked.env
we.rlRunOver=true
we.rlLoadCount,we.rlRunActive=1,true
walked.frame()
walked.frame()
t=t+Host.WALK_S/2
walked.frame()
assert(walks==1,'a walk ran '..walks..' times in less than Host.WALK_S')
t=t+Host.WALK_S
walked.frame()
assert(walks==2,'no walk after Host.WALK_S: '..walks)
we.rlLoadCount=2
walked.frame()
assert(walks==3,'no walk at once after a map load: '..walks)
-- A class whose poll takes over 16 ms is logged with its route, at most once in Host.SLOW_GAP_S seconds per class. The
-- line splits the list into the engine call (actors_of's third value) and the Lua around it and gives the Lua heap.
local slowpoll,slowpoll_logs=start((mods('RoguelikeMode : 0')),{actors=function(class,name)
    if name=='AIController' then t=t+0.020 return {},'class hash',0.005 end
    return {},'class hash'
end})
local se=slowpoll.env
se.rlRunOver=true
se.rlLoadCount,se.rlRunActive=1,true
local function poll_lines()
    local n,last=0,nil
    for _,l in ipairs(slowpoll_logs) do if l:find('poll took',1,true) then n,last=n+1,l end end
    return n,last
end
slowpoll.frame()
local n_slow,line=poll_lines()
assert(n_slow>=1 and line:find('AIController poll took',1,true) and line:find('by class hash',1,true),
    'a slow poll is not logged with its class and route: '..table.concat(slowpoll_logs,' | '))
assert(line:find('engine 5.0 ms, Lua wrap 15.0 ms',1,true) and line:find('Lua heap %d+ KB before, %d+ KB after'),line)
slowpoll.frame()
assert(poll_lines()==n_slow,'a slow poll logged again within Host.SLOW_GAP_S')
t=t+Host.SLOW_GAP_S+1
slowpoll.frame()
assert(poll_lines()>n_slow,'a slow poll not logged again after Host.SLOW_GAP_S')
-- k6. Host.RUN_GC is set when SP's run comes on and the GC before it is set back when the run goes off and at halt
-- (sbo off). nil changes nothing. A wave's frames over each of Host.FRAME_MS are logged after SP's PERF report.
do
local real_gc=collectgarbage
local function gc_now() local p=real_gc('setpause',100) real_gc('setpause',p) local m=real_gc('setstepmul',100)
    real_gc('setstepmul',m) return p,m end
real_gc('incremental') real_gc('setpause',200) real_gc('setstepmul',100)
local probed,probed_logs=start((mods('RoguelikeMode : 0')),{actors=function() return {},'class hash' end})
local pre=probed.env
pre.rlRunOver=true
pre.rlLoadCount,pre.rlRunActive=1,false
Host.RUN_GC=nil
pre.rlRunActive=true
probed.frame()
local p0,m0=gc_now()
assert(p0==200 and m0==100,'RUN_GC nil changed the GC')
pre.rlRunActive=false
probed.frame()
assert(probed.gc('incremental',120,200) and not probed.gc('fast'))
pre.rlRunActive=true
probed.frame()
local p1,m1=gc_now()
assert(p1==120 and m1==200,'the run GC not set: '..p1..' '..m1)
probed.frame()
pre.rlRunActive=false
probed.frame()
local p2,m2=gc_now()
assert(p2==200 and m2==100,'the GC not set back at run off: '..p2..' '..m2)
assert(probed.gc('generational',60))
pre.rlRunActive=true
probed.frame()
assert(real_gc('incremental')=='generational','generational not set for the run') real_gc('generational')
probed.halt('sbo off')
assert(real_gc('incremental')=='incremental','generational left on after halt')
local p3,m3=gc_now()
assert(p3==200 and m3==100,'the GC not set back at halt')
probed.halt('sbo off') -- Twice: nothing more.
local set,back=0,0
for _,l in ipairs(probed_logs) do
    if l:find('^legacy: Lua GC .* for the run %(was incremental %(pause 200, stepmul 100%)%)') then set=set+1 end
    if l:find('^legacy: Lua GC incremental %(pause 200, stepmul 100%) again') then back=back+1 end
end
local gen_line=false
for _,l in ipairs(probed_logs) do gen_line=gen_line or l:find('^legacy: Lua GC generational %(minormul 60, majormul 0%) for')~=nil end
assert(gen_line,'no generational line with its multipliers')
assert(set==2 and back==2,'GC lines '..set..' '..back..': '..table.concat(probed_logs,' | '))
assert(probed.gc('keep') and Host.RUN_GC==nil)
-- The frames line: frames of the run only, each counted over every limit it passes, a gap of 1 s or more skipped.
local fclock=0
local real_clock=os.clock
os.clock=function() return fclock end
pre.rlRunActive=false
probed.frame()
pre.rlRunActive=true
for _,dt in ipairs({0,0.010,0.020,0.040,0.060,2.0,0.030}) do fclock=fclock+dt probed.frame() end
os.clock=real_clock
local n_logs=#probed_logs
pre.rlPerfReport(3)
local fl=probed_logs[#probed_logs]
assert(#probed_logs>n_logs and fl:find('^legacy: frames wave 2: 5 frames, 4 over 16.7 ms, 3 over 25 ms, 2 over 33.3 ms, '
    ..'1 over 50 ms, worst 60 ms'),'frames line: '..tostring(fl))
pre.rlPerfReport(4)
assert(probed_logs[#probed_logs]:find('^legacy: frames wave 3: 0 frames, 0 over 16.7 ms'),probed_logs[#probed_logs])
pre.rlRunActive=true
probed.frame()
probed.frame()
pre.rlRunActive=false
probed.frame()
assert(probed_logs[#probed_logs]:find('^legacy: frames wave end: 1 frames'),'no end line: '..probed_logs[#probed_logs])
local n_end=#probed_logs
probed.frame()
assert(#probed_logs==n_end,'the end line logged twice')
end
-- k3. Each class is listed at most once in Host.POLL_S seconds, the classes spread over that time: never all in one
-- frame after the first. SBCharacter, AIController and LevelSequenceActor are listed every Host.IDLE_POLL_S, except
-- for Host.SPAWN_WINDOW_S after SP's last spawn ask (rlSpawnAskedAt), when they are listed every Host.POLL_S. Every
-- class is listed at once after a map load and when SP's run comes on.
Host.POLL_S,Host.IDLE_POLL_S,Host.SPAWN_WINDOW_S=0.1,1,3
local per={}
local paced=start((mods('RoguelikeMode : 0')),{actors=function(class,name)
    per[#per+1]=name
    return {},'class hash'
end})
local pce=paced.env
pce.rlRunOver=true
pce.rlLoadCount,pce.rlRunActive=1,true
t=1000
paced.frame()
local first=#per
assert(first==3,'the first frame of a run did not list every class: '..first)
local function lists_in(frames,step)
    local n0=#per
    local most=0
    for _=1,frames do
        local before=#per
        t=t+step
        paced.frame()
        if #per-before>most then most=#per-before end
    end
    local by={}
    for i=n0+1,#per do by[per[i]]=(by[per[i]] or 0)+1 end
    return by,most
end
local function rates(by,what)
    local c,a,l=by.SBCharacter or 0,by.AIController or 0,by.LevelSequenceActor or 0
    return string.format('%s: SBCharacter %d, AIController %d, LevelSequenceActor %d',what,c,a,l),c,a,l
end
-- Idle: 1.05 s at 100 frames a second (the idle classes' first turn after the run came on is up to Host.POLL_S past 1 s,
-- on their phase).
local by,most=lists_in(105,0.01)
local said,c,a,l=rates(by,'idle')
assert(c==1 and a==1 and l==1,said)
assert(most<first,'a frame after the first listed '..most..' classes')
-- Two seconds idle: each class about every second, not every Host.POLL_S.
by=lists_in(200,0.01)
said,c,a,l=rates(by,'idle 2 s')
assert(c>=2 and c<=3 and a>=2 and a<=3 and l>=2 and l<=3,said)
-- SP asked the game for enemies: every class every Host.POLL_S, at the next turn of its phase.
pce.rlSpawnAskedAt=t
local b=#per
for _=1,10 do t=t+0.01 paced.frame() end
local seen_in={}
for i=b+1,#per do seen_in[per[i]]=true end
assert(seen_in.SBCharacter and seen_in.AIController,'SBCharacter or AIController not listed within Host.POLL_S of a spawn ask')
by=lists_in(190,0.01)
said,c,a,l=rates(by,'in the window')
assert(c>=18 and c<=20 and a>=18 and a<=20 and l>=18 and l<=20,said)
-- After the window: idle again.
lists_in(100,0.01)
by=lists_in(100,0.01)
said,c,a,l=rates(by,'after the window')
assert(c>=1 and c<=2 and a>=1 and a<=2 and l>=1 and l<=2,said)
-- SP counted a wave on this map (rlWaveCountedAt, rlWaveLoad): SBCharacter and AIController every Host.POLL_S with no
-- spawn ask (the game's phase chain sends the later waves), LevelSequenceActor idle. A wave of an older map, the run's
-- end: idle again.
-- (The lists are empty: SP's callbacks get nothing while its run is not over here.)
pce.rlRunOver,pce.rlWaveCountedAt,pce.rlWaveLoad=false,t-30,pce.rlLoadCount
lists_in(10,0.01)
by=lists_in(100,0.01)
said,c,a,l=rates(by,'in the waves')
assert(c>=9 and c<=11 and a>=9 and a<=11 and l>=1 and l<=2,said)
pce.rlRunOver=true
lists_in(100,0.01)
by=lists_in(100,0.01)
said,c,a,l=rates(by,'in the waves, run over')
assert(c>=1 and c<=2 and a>=1 and a<=2,said)
pce.rlRunOver,pce.rlWaveLoad=false,pce.rlLoadCount-1
lists_in(100,0.01)
by=lists_in(100,0.01)
said,c,a,l=rates(by,'a wave of an older map')
assert(c>=1 and c<=2 and a>=1 and a<=2,said)
pce.rlRunOver,pce.rlWaveCountedAt,pce.rlWaveLoad=true,nil,nil
-- A long frame (a stall over Host.POLL_S) in the window lists each class once; after it the classes are spread again.
pce.rlSpawnAskedAt=t
lists_in(1,0.15)
by,most=lists_in(100,0.01)
said,c=rates(by,'after a long frame')
assert(c>=9 and c<=11,said)
assert(most<first,'after a long frame a frame listed '..most..' classes')
pce.rlLoadCount=2
b=#per
t=t+0.001
paced.frame()
assert(#per-b==first,'not every class listed at once after a map load: '..(#per-b))
pce.rlRunActive=false
paced.frame()
pce.rlRunActive=true
b=#per
t=t+0.001
paced.frame()
assert(#per-b==first,'not every class listed at once when the run came on: '..(#per-b))
Host.POLL_S,Host.IDLE_POLL_S=0,0
-- k7. SP's AIController notice logs, for each new controller, the seconds since SP's last spawn ask (AICTRL), only
-- within RL_AICTRL_AGE_S of an ask, not during a map load or on a map loaded after the ask, and at most RL_AICTRL_MAX
-- lines a Lua load. Its deferred part is kept out here.
local ctrls={}
local aic=start((mods('RoguelikeMode : 0')),{actors=function(class,name)
    if name=='AIController' then return ctrls,'class hash' end
    return {},'class hash'
end})
local ae=aic.env
ae.ExecuteInGameThread=function() end
ae.rlHideController=function() end
ae.rlLoadCount,ae.rlRunActive,ae.rlRunOver=1,true,false
ae.RL_AICTRL_MAX=2
local function aictrl()
    local n,last=0,nil
    for _,l in ipairs(printed) do if l:find('AICTRL new controller',1,true) then n,last=n+1,l end end
    return n,last
end
local a0=aictrl()
aic.frame()
t=3000
ae.rlSpawnAskedAt,ae.rlSpawnAskedLoad=t-0.75,1
ctrls[#ctrls+1]=actor(501)
aic.frame()
local a1,aline=aictrl()
assert(a1==a0+1 and aline:find('AICTRL new controller 0.75 s after the last spawn ask',1,true),tostring(aline))
ae.rlSpawnAskedAt=t-ae.RL_AICTRL_AGE_S-1
ctrls[#ctrls+1]=actor(502)
aic.frame()
assert(aictrl()==a1,'a controller long after the ask was logged')
ae.rlSpawnAskedAt=t-0.5
ae.rlLoadInProgress=true
ctrls[#ctrls+1]=actor(506)
aic.frame()
assert(aictrl()==a1,'a controller during a map load was logged')
ae.rlLoadInProgress,ae.rlLoadCount=false,2
ctrls[#ctrls+1]=actor(507)
aic.frame()
assert(aictrl()==a1,'a controller of a map loaded after the ask was logged')
ae.rlSpawnAskedLoad=2
ae.rlSpawnAskedAt=t
for k=503,505 do ctrls[#ctrls+1]=actor(k) aic.frame() end
local a2,aline2=aictrl()
assert(a2==a0+2 and aline2:find('no more AICTRL lines',1,true),'AICTRL past its cap: '..(a2-a0)..' '..tostring(aline2))
ae.rlRunOver=true
-- k9. SP's SBCharacter notice logs, for each new body, its class and the seconds since SP's last spawn ask (SBCHAR), at
-- any age, or that no ask came on this map (before any ask, on a map loaded after the ask). Not during a map load, at
-- most RL_SBCHAR_MAX lines a Lua load. The spawn hide and its deferred part are kept out here. In a block: the file is
-- near Lua's 200 locals.
do
local bodies={}
local sbc=start((mods('RoguelikeMode : 0')),{actors=function(class,name)
    if name=='SBCharacter' then return bodies,'class hash' end
    return {},'class hash'
end})
local se=sbc.env
se.ExecuteInGameThread=function() end
se.rlHideOnSight=function() end
se.rlLoadCount,se.rlRunActive,se.rlRunOver=1,true,false
se.RL_SBCHAR_MAX=4
local function sbchar()
    local n,last=0,nil
    for _,l in ipairs(printed) do if l:find('SBCHAR new body',1,true) then n,last=n+1,l end end
    return n,last
end
local s0=sbchar()
bodies[#bodies+1]=actor(600)
sbc.frame()
local sn,snline=sbchar()
assert(sn==s0+1 and snline:find('SBCHAR new body ? with no spawn ask on this map',1,true),
    'a body before any spawn ask: '..tostring(snline))
t=4000
se.rlSpawnAskedAt,se.rlSpawnAskedLoad=t-0.25,1
bodies[#bodies+1]=actor(601)
sbc.frame()
local s1,sline=sbchar()
assert(s1==s0+2 and sline:find('SBCHAR new body ? 0.25 s after the last spawn ask',1,true),tostring(sline))
se.rlLoadInProgress=true
bodies[#bodies+1]=actor(602)
sbc.frame()
assert(sbchar()==s1,'a body during a map load was logged')
-- The new map's only body (after a map load every listed body is new).
se.rlLoadInProgress,se.rlLoadCount=false,2
for i=#bodies,1,-1 do bodies[i]=nil end
bodies[#bodies+1]=actor(603)
sbc.frame()
local s3,sline3=sbchar()
assert(s3==s1+1 and sline3:find('with no spawn ask on this map',1,true),
    'a body of a map loaded after the ask: '..tostring(sline3))
se.rlSpawnAskedLoad=2
se.rlSpawnAskedAt=t-40
bodies[#bodies+1]=actor(604)
sbc.frame()
local s2,sline2=sbchar()
assert(s2==s0+4 and sline2:find('40.00 s after',1,true) and sline2:find('no more SBCHAR lines',1,true),
    'SBCHAR at its cap or long after the ask: '..(s2-s0)..' '..tostring(sline2))
bodies[#bodies+1]=actor(605)
sbc.frame()
assert(sbchar()==s2,'SBCHAR past its cap')
se.rlRunOver=true
end
-- k8. Without o.actors the host lists through core/unreal.lua's actors_of in the player's world. The player is read
-- from UEHelpers once and kept while it is valid and no map load came; a new one is read after a map load or once the
-- kept one is gone.
local loaded_before={core=package.loaded['core.unreal'],ue=package.loaded['UEHelpers']}
local pawn_ok,gets,ctxs=true,0,{}
local pawn={IsValid=function() return pawn_ok end}
package.loaded['UEHelpers']={GetPlayer=function() gets=gets+1 return pawn end}
package.loaded['core.unreal']={
    valid=function(x) return x~=nil and x:IsValid() and x or nil end,
    find=function(path) return path end,
    actors_of=function(_,_,ctx) ctxs[#ctxs+1]=ctx return {},'class hash',0 end}
local real=start((mods('RoguelikeMode : 0')))
local re=real.env
re.rlRunOver=true
re.rlLoadCount,re.rlRunActive=1,true
for _=1,5 do real.frame() end
assert(#ctxs>=15 and ctxs[#ctxs]==pawn,'not listed in the world of the player: '..#ctxs)
assert(gets==1,'the player read '..gets..' times in 5 frames')
re.rlLoadCount=2
real.frame()
assert(gets==2,'the player not read again after a map load: '..gets)
pawn_ok=false
real.frame()
assert(gets>=3,'the player not read again once gone: '..gets)
package.loaded['core.unreal'],package.loaded['UEHelpers']=loaded_before.core,loaded_before.ue
-- k4. The key read makes no table a frame once its keys were read once.
local kpc={IsValid=function() return true end,IsInputKeyDown=function() return false end}
local keyed=start((mods('RoguelikeMode : 0')),{controller=function() return kpc end,actors=function() return {} end})
keyed.env.RegisterKeyBind(Key.F12,function() end)
keyed.env.RegisterKeyBind(Key.F11,{ModifierKey.CONTROL},function() end)
keyed.frame()
collectgarbage('stop')
local k0=collectgarbage('count')
for _=1,200 do keyed.frame() end
local grew=collectgarbage('count')-k0
collectgarbage('restart')
assert(grew<16,'200 frames of key reads made '..grew..' KB')
-- k5. The keys are read at most once in Host.KEY_S seconds (F12's reads count the passes); a press held 50 ms still
-- fires its bind once.
Host.KEY_S=1/30
local reads_k,held_k,fired=0,false,0
local rpc={IsValid=function() return true end,IsInputKeyDown=function(_,k)
    if k.KeyName=='F12' then reads_k=reads_k+1 end
    return held_k and k.KeyName=='F12'
end}
local rated=start((mods('RoguelikeMode : 0')),{controller=function() return rpc end,actors=function() return {} end})
rated.env.RegisterKeyBind(Key.F12,function() fired=fired+1 end)
t=2000
rated.frame()
local r0=reads_k
for _=1,100 do t=t+0.01 rated.frame() end -- one second at 100 frames a second
assert(reads_k-r0>=28 and reads_k-r0<=32,'key reads in 1 s at Host.KEY_S 1/30: '..(reads_k-r0))
held_k=true
for _=1,5 do t=t+0.01 rated.frame() end
held_k=false
for _=1,5 do t=t+0.01 rated.frame() end
-- The bind fires through SP's queue at the next frame().
assert(fired==1,'a 50 ms press fired its bind '..fired..' times')
Host.KEY_S=0
os.clock=real_clock
-- k10. A key pass reads only the keys of binds that can fire. SP's own binds: every key but those bound with Control
-- only, Control read first. coopmenu.lua's keys (C and the rest) are not kept at all. The fake call makes 200 B of garbage, about what one UE4SS call made in run1208m. The
-- controller is read once and kept while it is valid and no map load came; a gone one is read again.
do
local calls,names_read,gets=0,{},0
local ue={IsValid=function() calls=calls+1 return true end,IsInputKeyDown=function(_,k)
    calls=calls+1
    names_read[k.KeyName]=true
    local junk=string.rep('x',200) -- 200 B, not interned
    return pressed[k.KeyName]==true and #junk>0
end}
local sp=start((mods('RoguelikeMode : 0')),{controller=function() gets=gets+1 return ue end,actors=function() return {} end})
local spe=sp.env
pressed={}
sp.frame()
local function pass()
    calls,names_read=0,{}
    collectgarbage('stop')
    local h0=collectgarbage('count')
    sp.frame()
    local kb=collectgarbage('count')-h0
    collectgarbage('restart')
    return calls,kb
end
local out,out_kb=pass()
assert(out<=43 and not names_read.F1 and not names_read.I and names_read.LeftControl and not names_read.C,
    'UE4SS calls a key pass outside a run: '..out)
spe.rlRunArmed=true
local armed=pass()
spe.rlRunArmed,spe.rlRunActive=nil,true
local inrun,in_kb=pass()
assert(armed==inrun and inrun<=17 and not names_read.C and not names_read.One and names_read.W and names_read.Escape,
    'UE4SS calls a key pass in a run: '..inrun..' (armed '..armed..')')
assert(in_kb<5,'a key pass in a run made '..in_kb..' KB (outside a run '..out_kb..' KB)')
spe.rlRunActive=nil
assert(gets==1,'the controller read '..gets..' times')
spe.rlLoadCount=(spe.rlLoadCount or 0)+1
sp.frame()
assert(gets==2,'the controller not read again after a map load: '..gets)
-- With three names bound with Control only, Control is read first
-- and those names are read only while it is held; a key bound plain and with Control fires the bind of what is held.
local hits={}
local kb=start((mods('RoguelikeMode : 0')),{controller=function() return ue end,actors=function() return {} end})
local ke=kb.env
local function hit(what) return function() hits[#hits+1]=what end end
ke.RegisterKeyBind(Key.F11,hit('f11'))
for _,k in ipairs({'F11','F13','F14','F15'}) do ke.RegisterKeyBind(Key[k],{ModifierKey.CONTROL},hit('ctrl '..k:lower())) end
local function frames(keys,n) pressed=keys for _=1,n do kb.frame() end end
frames({},1)
names_read={}
frames({F13=true},2)
assert(not names_read.F13,'F13 read with Control up')
frames({F13=true,LeftControl=true},2) frames({},1)
frames({F11=true},2) frames({},1)
frames({F11=true,RightControl=true},2) frames({},1)
frames({F11=true,RightControl=true,LeftShift=true},2) frames({},1)
assert(table.concat(hits,' ')=='ctrl f13 f11 ctrl f11','key binds fired as '..table.concat(hits,' '))
pressed={}
end
-- The arrival SBO reads for SP's load-in.
local arrived=function() return true end
local with_arrival=start((mods('RoguelikeMode : 0')),{arrived=arrived})
assert(with_arrival.env.RL_SBO_ARRIVED==arrived,'RL_SBO_ARRIVED is not o.arrived')
-- k2. The time of the key reads and the polls goes to SP's PERF line (rlLuaBy). A frame() over Host.SLOW_FRAME_MS is
-- logged with each part's time and the Lua heap, at most once in Host.SLOW_GAP_S seconds.
t=500
os.clock=function() return t end
local aggro,foes,arrive=function() return true end,function() end,function() end
local timed,timed_logs=start((mods('RoguelikeMode : 0')),{actors=function() t=t+0.002 return {} end,aggro=aggro,foes=foes,arrive=arrive})
local te=timed.env
assert(te.RL_SBO_AGGRO_READY==aggro and te.rlAggroRows()==true,'SP does not hear that the aggro rows are in')
assert(te.RL_SBO_FOES==foes,'SP does not get the enemies of the native line')
assert(te.RL_SBO_ARRIVE==arrive,'SP does not get the enemies for its arrivals')
te.rlRunOver=true
te.rlLoadCount,te.rlRunActive=1,true
te.rlLuaBy={}
te.rlHeapBy={}
collectgarbage('stop')
timed.frame()
collectgarbage('restart')
assert((te.rlLuaBy['host poll'] or 0)>=0.002,'the poll time is not in rlLuaBy: '..tostring(te.rlLuaBy['host poll']))
assert(te.rlLuaBy['host keys']~=nil,'the key time is not in rlLuaBy')
-- The poll's heap growth (its list tables at least) goes to rlHeapBy.
assert((te.rlHeapBy['host poll'] or 0)>0,'the poll heap growth is not in rlHeapBy: '..tostring(te.rlHeapBy['host poll']))
local function slow_lines()
    local n=0
    for _,l in ipairs(timed_logs) do if l:find('legacy: slow frame',1,true) then n=n+1 end end
    return n
end
assert(slow_lines()==0,'a fast frame logged as slow')
te.LoopInGameThreadAfterFrames(1,function() t=t+Host.SLOW_FRAME_MS/1000 end)
timed.frame()
assert(slow_lines()==1,'a slow frame not logged: '..table.concat(timed_logs,' | '))
assert(timed_logs[#timed_logs]:find("SP's loop 100",1,true) and timed_logs[#timed_logs]:find('MB before, ',1,true)
    and timed_logs[#timed_logs]:find('MB after',1,true),timed_logs[#timed_logs])
local function heap_lines()
    local n=0
    for _,l in ipairs(timed_logs) do if l:find('at the frame after the slow one',1,true) then n=n+1 end end
    return n
end
assert(heap_lines()==0,'the heap of the next frame logged before it came')
timed.frame()
assert(slow_lines()==1,'a second slow frame logged within Host.SLOW_GAP_S')
assert(heap_lines()==1,'the heap at the frame after the slow one not logged once: '..table.concat(timed_logs,' | '))
timed.frame()
assert(heap_lines()==1,'the heap after a slow frame logged twice')
t=t+Host.SLOW_GAP_S
timed.frame()
assert(slow_lines()==2,'a slow frame after Host.SLOW_GAP_S not logged')
os.clock=real_clock

-- l. SP's zone events pass RL_ZONE.allowed before the one guarded call (matchmaking_scan_test): kind 2 on 89 of the
-- effect rows SP's scripts name and the game's heal row, 13 on SP's refill and LP rows, 32 on an arena's finish row, 22
-- on SP's 318 RL phase rows, 0 on SP's 150 split and Tachy spawn rows. Kind 0 or 22 on any other name (the arena
-- starter rows too), the matchmaking kinds and any other RL row never fire. RL_AE_RavenPhase2 and RL_AE_ScarletPhase2
-- stay refused: the game effect rows they attach could not be read.
-- A refused row logs one line, once.
local fired={}
local lib={IsValid=function() return true end,GetAddress=function() return nil end,
    CreateSBZoneEvent=function(_,kind,name) fired[#fired+1]=kind..' '..tostring(name) end}
env.RL_SFO_ORIG=function(path) if path=='/Script/SB.Default__SBBlueprintLibrary' then return lib end end
env.rlQuiesced,env.rlLoadInProgress=false,false
local want={{2,'SE_10_E_ActorEff_011'},{2,'RL_HZ_E_Hurt05'},{2,'RL_MX_P_002'},{2,'RL_MX_M_082'},{2,'RL_AE_KillMobs'},{2,'RL_AE_Aggro'},
    {2,'RL_TA_Tag'},{13,'RL_ItemA_Refill_001'},{13,'RL_ZE_Refill_012'},{13,'RL_ItemA_LP_omega_a'},
    {32,'NK_Boss_Scarlet_ZoneE_011'},{22,'RL_Phase_001'},{22,'RL2_PB1_Gigas'},{22,'RL6_Phase_018'},{22,'RL4_Phase_010'},
    {22,'RL3_PB2_RoyalGuards'},{22,'RL5_PB1_DoubleTrouble'},{0,'RL_SPLIT_01_E_CharS_001'},{0,'RL3_TACHY_E_CharS_001'},
    {0,'RL6_SPLIT_12_E_CharS_002'},{0,'RL2_SPLIT_07_E_CharS_001'},{0,'RL_TACHY_E_CharS_001'}}
local phases,spawns=0,0
for _ in pairs(env.RL_ZONE.ROWS[22]) do phases=phases+1 end
assert(phases==318,'kind 22 rows: '..phases)
for _ in pairs(env.RL_ZONE.ROWS[0]) do spawns=spawns+1 end
assert(spawns==150,'kind 0 rows: '..spawns)
-- A spawn row (kind 0) or a phase (kind 22) that went out stamps SP's spawn ask (rlSpawnAskedAt, host.lua's spawn
-- window). An effect row or a refused row does not.
env.rlSpawnAskedAt=nil
assert(env.rlRunZoneEvent(0,'RL_ZE_StartWaves')==false and env.rlSpawnAskedAt==nil,'a refused row stamped a spawn ask')
assert(env.rlRunZoneEvent(2,'RL_AE_KillMobs')==true and env.rlSpawnAskedAt==nil,'an effect row stamped a spawn ask')
assert(env.rlRunZoneEvent(22,'RL_Phase_001')==true and type(env.rlSpawnAskedAt)=='number','a phase did not stamp')
env.rlSpawnAskedAt=nil
assert(env.rlRunZoneEvent(0,'RL_TACHY_E_CharS_001')==true and type(env.rlSpawnAskedAt)=='number','a spawn row did not stamp')
for i=#fired,1,-1 do fired[i]=nil end
env.RL_ZONE.said={}
for _,e in ipairs(want) do assert(env.rlRunZoneEvent(e[1],e[2])==true,e[1]..' '..e[2]..' not sent') end
local said=#printed
for _,e in ipairs({{22,'RL_Phase_009'},{22,'RL_Phase_009'},{22,'RL_Phase_000'},{22,'RL4_Phase_019'},{22,'RL6_Phase_020'},
    {22,'RL7_Phase_001'},{22,'RL_PB3_Gigas'},{22,'RL_PB1_Foo'},{22,'RL_ZE_StartWaves'},{22,'MultiplayTest_ZoneE_059'},
    {22,nil},{15,'MultiplayTest_ZoneE_059'},{16,'RL_Phase_001'},
    {19,'RL_Phase_001'},{2,'MultiplayTest_ZoneE_059'},{32,'RL_Phase_001'},{13,'SE_10_E_ActorEff_011'},{0,'RLX_Foo'},
    {0,nil},{0,'Xion_Boss_Mann_E_CharS_001'},{0,'NK_Boss_Scarlet_E_CharS_001'},{0,'RL_SPLIT_13_E_CharS_001'},
    {0,'RL_SPLIT_01_E_CharS_003'},{0,'RL7_SPLIT_01_E_CharS_001'},{0,'RL_TACHY_E_CharS_002'},{0,'RL_ZE_StartWaves'},
    {0,'RL_Phase_001'},{0,'Test_Dialogue_01_E_CharS_022'},{2,'RL_MX_P_001'},{2,'RL_MX_P_999'},
    {2,'RL_AE_RavenPhase2'},{2,'RL_AE_ScarletPhase2'},{2,'RL_ZE_StartWaves'},{13,'RL_ItemA_LP_x'},{13,'RL_ItemA_Refill_013'},{2,'RL_ItemA_Refill_001'}}) do
    assert(env.rlRunZoneEvent(e[1],e[2])==false,e[1]..' '..tostring(e[2])..' was not refused')
end
assert(#fired==#want,'fired: '..table.concat(fired,', '))
for i,e in ipairs(want) do assert(fired[i]==e[1]..' '..e[2],'fired '..tostring(fired[i])) end
local function logged(what)
    local n=0
    for i=said+1,#printed do if printed[i]:find(what,1,true) then n=n+1 end end
    return n
end
assert(logged('zone event kind 22 (RL_Phase_009)')==1,'RL_Phase_009 refusal logged '..logged('zone event kind 22 (RL_Phase_009)')..' times')
assert(logged('zone event kind 22 (RL_Phase_000)')==1,'each refused row logs once')
assert(logged('zone event kind 22 ')==10,'kind 22 refusals logged '..logged('zone event kind 22 ')..' times')
assert(logged("not one of SP's 150 split and Tachy spawn rows")==11,'kind 0 refusal text')
assert(logged('zone event kind 0 (Xion_Boss_Mann_E_CharS_001)')==1,'a starter row is refused')

-- l2. SP's StaticFindObject cache keeps a miss too: a path not found is looked up again only after RL_SFO_MISS_S
-- seconds or after a map load (rlSfoForgetMap). A real lookup over RL_SFO_SLOW_MS is logged with its path.
local sfo_t,sfo_calls=1000,{}
local clock_before=os.clock
os.clock=function() return sfo_t end
local thing={IsValid=function() return true end,GetAddress=function() return nil end}
env.RL_SFO_ORIG=function(path)
    sfo_calls[path]=(sfo_calls[path] or 0)+1
    if path=='/Game/Slow' then sfo_t=sfo_t+0.02 end
    if path=='/Game/Found' then return thing end
end
local function calls(path) return sfo_calls[path] or 0 end
assert(env.StaticFindObject('/Game/Missing')==nil and env.StaticFindObject('/Game/Missing')==nil,'a missing path found')
assert(calls('/Game/Missing')==1,'a miss looked up again at once: '..calls('/Game/Missing'))
sfo_t=sfo_t+env.RL_SFO_MISS_S-1
env.StaticFindObject('/Game/Missing')
assert(calls('/Game/Missing')==1,'a miss looked up again before RL_SFO_MISS_S')
sfo_t=sfo_t+2
env.StaticFindObject('/Game/Missing')
assert(calls('/Game/Missing')==2,'a miss not looked up again after RL_SFO_MISS_S')
env.StaticFindObject('/Game/Missing')
assert(calls('/Game/Missing')==2,'a second miss not kept')
env.rlSfoForgetMap()
env.StaticFindObject('/Game/Missing')
assert(calls('/Game/Missing')==3,'a miss kept over a map load')
assert(env.StaticFindObject('/Game/Found')==thing and env.StaticFindObject('/Game/Found')==thing,'a found path lost')
assert(calls('/Game/Found')==1,'a found path looked up twice')
said=#printed
env.StaticFindObject('/Game/Slow')
assert(logged('path lookup took 20 ms (not found): /Game/Slow')==1,'a slow lookup not logged with its path')
assert(logged('path lookup took')==1,'a fast lookup logged')
os.clock=clock_before

-- m. SP's test switch files in its folder (open_tiers.txt, debugflags.txt, benchflags.txt, beta.txt) are not read
-- inside SBO: aggro and gates stay on, no tier opens without the clear before it, D3 is no beta teaser. Each found
-- one is logged once.
local flags_folder,flags_sp=mods('RoguelikeMode : 0')
for _,sep in ipairs({'\\','/'}) do
    write(flags_sp..sep..'debugflags.txt','noaggro nogates nosafety\n')
    write(flags_sp..sep..'benchflags.txt','nosafety nogates\n')
    write(flags_sp..sep..'open_tiers.txt','6 all\n')
    write(flags_sp..sep..'beta.txt','beta\n')
end
local flagged,flag_logs=start(flags_folder)
assert(flagged.loaded==true,tostring(flagged.why))
local fe=flagged.env
assert(fe.RL_AGGRO==true and not fe.RL_FLAGS.noaggro and not fe.RL_FLAGS.nogates and not fe.RL_FLAGS.nosafety,
    'debugflags.txt or benchflags.txt read inside SBO')
assert(fe.RL_GATES~=1 and not fe.RL_BENCH.nogates,'the gates removed inside SBO')
local spm=fe.require('spmenu')
spm.load()
assert(spm.TEST_ALL==false and spm.TEST_UNLOCK==false and spm.BETA==false and spm.OPEN_MAX==6,
    'open_tiers.txt or beta.txt read inside SBO')
assert(spm.unlocked(2)==false,'tier 2 open without a clear of tier 1')
for _,name in ipairs({'debugflags.txt','benchflags.txt','open_tiers.txt','beta.txt'}) do
    local n=0
    for _,l in ipairs(flag_logs) do if l=='legacy: '..name..' is not read inside SBO' then n=n+1 end end
    assert(n==1,name..' logged '..n..' times: '..table.concat(flag_logs,' | '))
end

-- UE4SS's folder (its UE4SS.log) found from main.lua's chunk name in SP's folder Mods\StellarBladeOnline\
-- SurvivalProtocol, as from Mods\RoguelikeMode. main.lua joins with a backslash: on Linux the log's name holds one.
local log_legacy=start((mods('RoguelikeMode : 0')))
assert(log_legacy.loaded==true,tostring(log_legacy.why))
local ue4ss=os.tmpname()
os.remove(ue4ss)
mkdir(ue4ss)
write(ue4ss..'\\UE4SS.log','[UE4SS] Git SHA #9a61a393\n')
local main_file=assert(io_open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','r'))
local main_text=main_file:read('a')
main_file:close()
for _,at in ipairs({'\\Mods\\RoguelikeMode','\\Mods\\StellarBladeOnline\\SurvivalProtocol'}) do
    local le=log_legacy.env
    le.RL_SHA_EARLY,le.RL_UE4SS_SHA=nil,nil
    assert(load(main_text,'@'..ue4ss..at..'\\Scripts\\main.lua','t',le))()
    assert(le.RL_SHA_EARLY=='9a61a393' and le.RL_UE4SS_SHA=='9a61a393',
        'UE4SS.log not found from '..at..': '..tostring(le.RL_SHA_EARLY)..' '..tostring(le.RL_UE4SS_SHA))
end
os.remove(ue4ss..'\\UE4SS.log')
os.execute((SEP=='\\' and 'rmdir /s /q "%s"' or "rm -rf '%s'"):format(ue4ss))

-- n. The player's files of the old Mods\RoguelikeMode are copied into SP's folder once, before SP loads.
local function bytes(path)
    local f=io_open(path,'rb')
    if not f then return nil end
    local text=f:read('a')
    f:close()
    return text
end
local _,carry_sp,carry_old=mods('RoguelikeMode : 0',false)
local OLD={['progress.txt']='tier=3\r\nwins=2\0\255\n',['sp_state.lua']='return {wave=4}\n',
    ['sp_state_before_013.bak']='old state\n',['audio_settings.txt']='music=10\n',
    -- Never copied: the 0.1.3 reset switch, crumbs, an exchange file, the media folders.
    ['reset_progress_013.txt']='',['crumbs.txt']='a crumb\n',['sbo-result.txt']='seq=1\n'}
for name,text in pairs(OLD) do write(carry_old..SEP..name,text) end
mkdir(carry_old..SEP..'Icons')
write(carry_old..SEP..'Icons'..SEP..'sp_icon.png','png')
-- The player's own file already in SP's folder stays as it is.
mkdir(carry_sp)
write(carry_sp..SEP..'audio_settings.txt','music=3\n')
local n_copied,n_failed=Host.carry(carry_old,carry_sp,SEP)
assert(n_copied==3 and n_failed==0,'carried '..n_copied..', failed '..n_failed)
for _,name in ipairs({'progress.txt','sp_state.lua','sp_state_before_013.bak'}) do
    assert(bytes(carry_sp..SEP..name)==OLD[name],name..' not carried as it is')
    assert(bytes(carry_sp..SEP..name..'.tmp')==nil,name..'.tmp left behind')
end
assert(bytes(carry_sp..SEP..'audio_settings.txt')=='music=3\n','the player\'s audio_settings.txt overwritten')
for _,name in ipairs({'reset_progress_013.txt','crumbs.txt','sbo-result.txt'}) do
    assert(bytes(carry_sp..SEP..name)==nil,name..' carried')
end
assert(bytes(carry_sp..SEP..'Icons'..SEP..'sp_icon.png')==nil,'the Icons folder carried')
-- The old folder is only read.
for name,text in pairs(OLD) do assert(bytes(carry_old..SEP..name)==text,name..' changed in the old folder') end
assert(bytes(carry_old..SEP..'Icons'..SEP..'sp_icon.png')=='png','the old Icons folder changed')
assert(bytes(carry_old..SEP..Host.CARRIED)==nil,'the record written in the old folder')
-- A file the player deleted after the carry is never copied back; nothing else is copied either.
os.remove(carry_sp..SEP..'progress.txt')
n_copied,n_failed=Host.carry(carry_old,carry_sp,SEP)
assert(n_copied==0 and n_failed==0,'carried again: '..n_copied..', failed '..n_failed)
assert(bytes(carry_sp..SEP..'progress.txt')==nil,'progress.txt copied back after the player deleted it')
-- No old folder: nothing is copied or written.
local _,lone_sp,lone_old=mods('RoguelikeMode : 0',false)
os.execute((SEP=='\\' and 'rmdir /s /q "%s"' or "rm -rf '%s'"):format(lone_old))
mkdir(lone_sp)
n_copied,n_failed=Host.carry(lone_old,lone_sp,SEP)
assert(n_copied==0 and n_failed==0 and bytes(lone_sp..SEP..Host.CARRIED)==nil,'a carry without the old folder')
-- Host.start carries before SP's scripts load and logs it once (its other lines: coopmenu's keys, the show hooks).
local start_folder,start_sp,start_old=mods('RoguelikeMode : 0',false)
write(start_old..SEP..'tachy.txt','1\n')
local carried,carry_logs=start(start_folder)
assert(carried.loaded==true,tostring(carried.why))
assert(#carry_logs==4 and carry_logs[1]==('legacy: 1 of the player\'s files carried from '..start_old..' to '..start_sp)
    and carry_logs[4]:find('loaded',1,true),
    'the carry is not logged once before the load: '..table.concat(carry_logs,' | '))
assert(bytes(start_sp..SEP..'tachy.txt')=='1\n','tachy.txt not carried at the start')
local again,again_logs=start(start_folder)
assert(again.loaded==true and #again_logs==3,'carried at the second start: '..table.concat(again_logs,' | '))

-- k7. SP's NotifyShowEvent hooks (Host.SHOW_PATH): none reaches UE4SS (SB sends the event off the game thread). The
-- native queue's lines (o.show, a byte each call, 0 once none waits) reach SP's first show callback in frame(), as
-- UE4SS handed it the context, tag and custom name; at most Host.SHOW_LINES a frame; none while off; a bad line is
-- logged and dropped. A function of its own: the main chunk is at Lua's 200 locals.
;(function()
    local pending={}
    local function queue(...) for _,l in ipairs({...}) do for i=1,#l do pending[#pending+1]=l:byte(i) end end end
    local function show() return table.remove(pending,1) or 0 end
    local show_folder=mods('RoguelikeMode : 0')
    local hooked=#hooks
    local s,s_logs=start(show_folder,{show=show})
    assert(s.loaded==true,tostring(s.why))
    for i=hooked+1,#hooks do
        assert(not tostring(hooks[i][1]):find(':NotifyShowEvent',1,true),'k7: '..tostring(hooks[i][1])..' reached UE4SS')
    end
    local said=false
    for _,l in ipairs(s_logs) do said=said or l:find('the native part queues SP\'s show events',1,true)~=nil end
    assert(said,'k7: no line for the show hooks: '..table.concat(s_logs,' | '))
    -- SP's later class hooks (rlMobHook, rlNativeBindPawn) stay out of UE4SS too.
    s.env.RegisterHook('/Game/Monster/CH_M_NA_03_Var01.CH_M_NA_03_Var01_C:NotifyShowEvent',function() end)
    assert(#hooks==hooked or not tostring(hooks[#hooks][1]):find(':NotifyShowEvent',1,true),'k7: a class hook reached UE4SS')
    -- So SP does not look for a class's own NotifyShowEvent either: a miss walked every object, 32 to 58 ms in a fight.
    local looked,find_before,class={},s.env.RL_SFO_ORIG,'BlueprintGeneratedClass /Game/Monster/CH_M_NA_07.CH_M_NA_07_C'
    s.env.RL_SFO_ORIG=function(path) looked[#looked+1]=path end
    local mob={IsValid=function() return true end,GetAddress=function() return 71 end,
        GetFName=function() return {GetComparisonIndex=function() return 7 end,ToString=function() return 'mob' end} end,
        GetClass=function() return {GetFullName=function() return class end} end}
    s.env.rlMobHook(mob)
    s.env.rlNativeBindPawn(mob)
    for _,path in ipairs(looked) do assert(not path:find('NotifyShowEvent',1,true),'k7: looked up '..path) end
    assert(s.env.RL_NATIVE_PLAYER==71,"k7: the player's address is still kept")
    s.env.RL_NATIVE_PLAYER,s.env.RL_SFO_ORIG=nil,find_before
    local got={}
    s.env.RL_TACHY.recoveryCallback=function(context,tag,custom)
        got[#got+1]={context:get():GetAddress(),tag:get():ToString(),custom:get():ToString()}
    end
    off=true
    queue('SP_MobAlive 1234567890123 None\n')
    s.frame()
    assert(#got==0 and #pending>0,'k7: read while off')
    off=false
    queue('SP_WavePhase 77 c05\n','junk line\n','SP_TachyDown 88 None\n')
    s.frame()
    assert(#got==3 and #pending==0,'k7: '..#got..' events, '..#pending..' bytes left')
    assert(got[1][1]==1234567890123 and got[1][2]=='SP_MobAlive' and got[1][3]=='None','k7: first event')
    assert(got[2][1]==77 and got[2][2]=='SP_WavePhase' and got[2][3]=='c05','k7: wave phase event')
    assert(got[3][1]==88 and got[3][2]=='SP_TachyDown','k7: event after the bad line')
    local dropped=false
    for _,l in ipairs(s_logs) do dropped=dropped or l:find('show event line dropped: "junk line"',1,true)~=nil end
    assert(dropped,'k7: the bad line is not logged')
    got={}
    for i=1,Host.SHOW_LINES+6 do queue('SP_MobDead '..i..' None\n') end
    s.frame()
    assert(#got==Host.SHOW_LINES and got[Host.SHOW_LINES][1]==Host.SHOW_LINES,'k7: '..#got..' events in one frame')
    s.frame()
    assert(#got==Host.SHOW_LINES+6 and got[#got][1]==Host.SHOW_LINES+6 and #pending==0,'k7: the rest at the next frame')
    -- A map load: the lines still queued are dropped before SP's map pre-hook runs (it counts the load, rlLoadCount),
    -- so an old map's address never reaches SP after it. A line queued after the load does.
    local pre,left=#maps+1,nil
    s.env.RegisterLoadMapPreHook(function() left=#pending end)
    got={}
    queue('SP_MobAlive 4242 None\n','SP_MobDead 4343 None\n')
    maps[pre]()
    assert(left==0 and #pending==0,'k7: '..tostring(left)..' bytes of the old map kept at the map load')
    local told_load=false
    for _,l in ipairs(s_logs) do told_load=told_load or l:find('2 show events of the old map dropped',1,true)~=nil end
    assert(told_load,'k7: the drop at the map load is not logged: '..table.concat(s_logs,' | '))
    queue('SP_MobAlive 4444 None\n')
    s.frame()
    assert(#got==1 and got[1][1]==4444,'k7: '..#got..' events after the map load')
    -- Without sbo_sp_show (an older DLL): said once, frame() runs.
    local none_folder=mods('RoguelikeMode : 0')
    local none,none_logs=start(none_folder)
    local told=false
    for _,l in ipairs(none_logs) do told=told or l:find('no sbo_sp_show',1,true)~=nil end
    assert(none.loaded==true and told,'k7: no line without sbo_sp_show: '..table.concat(none_logs,' | '))
    none.frame()
end)()

io.open,loadfile,math.randomseed=io_open,lua_loadfile,randomseed
say('online.modes.sp.legacy.host_test ok')
