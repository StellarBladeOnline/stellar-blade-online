-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Survival Protocol's own scripts (the copies in this folder) inside SBO's Lua state, in a private environment: SP's
-- globals, its replacements of the UE4SS functions, its timer queue and its print stay in that env, so _G and every
-- other module see no change. Each copy is loaded as Mods\StellarBladeOnline\SurvivalProtocol\Scripts\<file>.lua by
-- its chunk name, so SP's own path code finds SP's folder Mods\StellarBladeOnline\SurvivalProtocol, where its state
-- files and media stay. That folder is made when it is missing. No file is read from its Scripts folder. Before SP
-- loads, the player's files of an old Mods\RoguelikeMode are copied in once (Host.carry). Every callback SP hands to
-- UE4SS returns at once while off() (sbo off or the module off). frame() runs SP's loop (its timer queue) only while
-- on. An installed SP that UE4SS also runs loads nothing.
local Host={}
-- SP's test switch files (lower case), never opened by SP inside SBO.
-- tintflags.txt is read: its tint* words change only this player's look of the tier colours (rlTintNew in main.lua).
Host.REFUSED={['open_tiers.txt']=true,['debugflags.txt']=true,['benchflags.txt']=true,['beta.txt']=true}
-- The copies SP's require and dofile reach by base name. spnet.lua is not one: SP's own online play needs its DLL.
local FILES={announcer=true,coop=true,coopmenu=true,generated=true,hazards=true,main=true,sbo=true,sbonet=true,
    spaudio=true,spmenu=true}
-- SP's spnet.lua as it is without spnet.dll: its net is never available. coopmenu.lua then goes on. With SBO installed
-- it runs SP's co-op on sbonet.lua (SBO's link) and never calls this new().
local SPNET={new=function()
    return {why='spnet.lua is not shipped in SBO',available=function() return false end,
        tick=function() return {loaded=false} end,take=function() return {} end,cmd=function() end}
end}

-- SP's NotifyOnNewObject classes. Inside SBO none is handed to UE4SS. UE4SS calls such a callback on the thread that
-- builds the object, FAsyncLoadingThread included. SP's Lua then ran in SBO's Lua state while the game thread ran SBO's
-- (3 crashes in UE4SS on 2026-12-06 with RoguelikeMode : 0, two with the loader thread inside UE4SS's Lua). Instead,
-- frame() lists each class's actors on the game thread while SP's run is on. It hands SP each one it has not seen.
-- class: the actor class listed (subclasses included), name: its short name, field: the property of that actor that is
-- the object SP asked for (a LevelSequenceActor's SequencePlayer, a LevelSequencePlayer). idle: listed every
-- Host.IDLE_POLL_S outside SP's spawn window (see poll()), every Host.POLL_S inside it. waves: also listed
-- every Host.POLL_S once SP counted a wave on this map, until the run is over. The game's own phase chain sends
-- waves 2 and on with no spawn ask of SP's (at a phase's end or by its timer 4-18 s after the count). So only this
-- rate sees their bodies and pooled bodies' new controllers in time for the spawn hide.
Host.POLLED={
    ['/Script/SB.SBCharacter']={class='/Script/SB.SBCharacter',name='SBCharacter',idle=true,waves=true},
    ['/Script/AIModule.AIController']={class='/Script/AIModule.AIController',name='AIController',idle=true,waves=true},
    ['/Script/MovieScene.MovieSceneSequencePlayer']={class='/Script/LevelSequence.LevelSequenceActor',
        name='LevelSequenceActor',field='SequencePlayer',idle=true},
}
-- SP's key binds. Inside SBO none is handed to UE4SS: UE4SS 3.x calls a key bind's callback on its own thread, so Lua
-- ran there in SBO's state while the game thread ran SBO's (two threads in one Lua state crashed UE4SS, 11-17; SP binds
-- W, A, S and D, which fire on every step). frame() reads each bound key with the player controller's IsInputKeyDown on
-- the game thread, as SBO's own modules do. It calls SP's callback once at the press. UE4SS's names of the keys SP
-- binds (Key) that differ from Unreal's. Letters and F1 to F24 are the same in both.
Host.KEY_NAMES={SPACE='SpaceBar',RETURN='Enter',ESCAPE='Escape',BACKSPACE='BackSpace',TAB='Tab',UP_ARROW='Up',
    DOWN_ARROW='Down',LEFT_ARROW='Left',RIGHT_ARROW='Right',ZERO='Zero',ONE='One',TWO='Two',THREE='Three',FOUR='Four',
    FIVE='Five',SIX='Six',SEVEN='Seven',EIGHT='Eight',NINE='Nine',NUM_ZERO='NumPadZero',NUM_ONE='NumPadOne',
    NUM_TWO='NumPadTwo',NUM_THREE='NumPadThree',NUM_FOUR='NumPadFour',NUM_FIVE='NumPadFive',NUM_SIX='NumPadSix',
    NUM_SEVEN='NumPadSeven',NUM_EIGHT='NumPadEight',NUM_NINE='NumPadNine'}
-- UE4SS's modifier names (ModifierKey) and the Unreal keys of each. A bind fires only with its own modifiers held.
Host.MODIFIERS={CONTROL={'LeftControl','RightControl'},SHIFT={'LeftShift','RightShift'},ALT={'LeftAlt','RightAlt'}}
-- The Unreal name of a UE4SS key (a name, or a value of the Key table); nil when it has none.
local function named(name)
    if type(name)~='string' then return nil end
    if Host.KEY_NAMES[name] then return Host.KEY_NAMES[name] end
    if name:match('^%u$') or name:match('^F%d%d?$') then return name end
    return nil
end
local function unreal_key(key)
    if type(key)=='string' then return named(key) end
    -- A value can have two names in Key: the first with an Unreal name wins.
    for k,v in pairs(type(Key)=='table' and Key or {}) do
        if v==key and named(k) then return named(k) end
    end
    return nil
end
-- The UE4SS name of a modifier (a name, or a value of the ModifierKey table).
local function modifier_name(m)
    if type(m)=='string' then return Host.MODIFIERS[m] and m or nil end
    for k,v in pairs(type(ModifierKey)=='table' and ModifierKey or {}) do if v==m then return k end end
    return nil
end
-- Whether SP's coopmenu.lua is on the call stack. Its key binds (C, H, G, J, L and the rest) open its session popup or
-- ask for a host, join, invite or leave, which sbonet.lua drops inside SBO: SBO hosts and joins (sbo host, sbo join).
local function from_coopmenu()
    for level=2,math.huge do
        local info=debug.getinfo(level,'S')
        if not info then return false end
        if info.source:match('[/\\]coopmenu%.lua$') then return true end
    end
end

-- A poll of one class that takes longer than this (ms) is logged with its route and the time of the list and of SP's
-- callbacks, at most once in SLOW_GAP_S seconds for each class.
local SLOW_MS=16
-- core/unreal.lua lists by a walk of every object (25 to 80 ms) until its class hash is proven. A class listed by a walk
-- is listed again only after this many seconds.
Host.WALK_S=1
-- Each class is listed at most once in this many seconds, the classes spread over that time. A class is listed at once
-- after a map load or when SP's run comes on. A list of about 100 actors is 100 new Lua objects: three classes listed
-- each frame
-- made 2 MB of garbage a second and 5.8 s of list time in wave 1 (07:02 run), the GC steps then held frames 25 to 117
-- ms. shortcut: SP sees a new actor up to POLL_S later than UE4SS's NotifyOnNewObject would call it; lower POLL_S if a
-- spawn shows the delay.
Host.POLL_S=0.1
-- SBCharacter, AIController and LevelSequenceActor are listed every IDLE_POLL_S seconds, except for SPAWN_WINDOW_S
-- seconds after SP last asked the game for enemies (main.lua's rlSpawnAskedAt), when they are listed every POLL_S.
-- SBCharacter and AIController are also listed every POLL_S from SP's first counted wave on a map (main.lua's
-- rlWaveCountedAt and rlWaveLoad) to the run's end: the game's own phase chain sends the later waves with no spawn ask.
-- New bodies and controllers come in numbers only at a map load (listed at once), after a spawn ask and in the waves.
-- The poll grew the heap 22.9 MB in wave 1 of run1208m (36 s), most of it SBCharacter listed every POLL_S. So the idle
-- rate saves that garbage only before the first counted wave. shortcut: a body built before the first counted wave and
-- more than SPAWN_WINDOW_S after an ask is seen up to IDLE_POLL_S late. An intro cutscene outside the window is sped up
-- up to IDLE_POLL_S late. Widen SPAWN_WINDOW_S if the AICTRL or SBCHAR lines show some after it.
Host.IDLE_POLL_S=1
Host.SPAWN_WINDOW_S=3
-- SP's bound keys are read at most once in this many seconds (30 a second): SP binds 51 keys, each read a UE4SS
-- call, 1.8 s of key reads in wave 1 of the 07:20 run when they were read every frame. A key press lasts 50 ms or more.
-- shortcut: a tap shorter than KEY_S can be missed; lower KEY_S if a player reports one.
Host.KEY_S=1/30
-- A frame() over this many ms is logged with the time of each part and the Lua heap before and after it, at most once
-- in SLOW_GAP_S seconds. The next frame() logs the heap again: a drop of tens of MB there shows a GC cycle.
Host.SLOW_FRAME_MS=100
Host.SLOW_GAP_S=10
-- The Lua GC of SBO's Lua state while SP's run is on: {mode, a, b} as Lua 5.4's collectgarbage(mode, a, b) takes them
-- ('generational' with its minor and major multipliers, 'incremental' with its pause and step multiplier; 0 keeps a
-- parameter) or nil (left as it is). Set when the run comes on (behind its load screen: entering generational mode
-- runs one full collection) and set back to what it was when the run goes off, at sbo off and with the module off.
-- In the waves SP's poll lists about 104 actors every POLL_S: about 1 MB of young garbage a second, which the
-- incremental GC collected in steps of 25-36 ms inside the frames (run1208m/n). Generational with Lua's own multipliers
-- was the best of four in game (2026-12-08, waves 1-5, per 10000 frames): frames over 33 ms 14.6 -> 3.4, over 50 ms
-- 5.0 -> 1.5, mean frame time unchanged (12.3-12.7 ms). Its minor collections take 17-22 ms about every 9 s, so frames
-- over 16.7 ms went 38 -> 64. A major collection (88 ms) came once in 11 minutes. Incremental with pause 400 let the
-- heap reach 616 MB with 150-257 ms frames; generational with minormul 60 made 120 ms major collections.
Host.RUN_GC={'generational',0,0}
-- Frames longer than each of these many ms are counted for each wave of SP's run: a 'legacy: frames' line after SP's
-- PERF lines. 'legacy: frames wave end' counts the part of a wave before the run ended. A frame is the time between
-- two frame() calls; a gap of a second or more (a load) is not one.
Host.FRAME_MS={16.7,25,33.3,50}
-- SP's NotifyShowEvent hooks (main.lua's hookOnce, one callback a path): rlShowDispatch on SBCharacter, on Tachy's
-- class and on each mob's class, rlNativePhaseCallback on the player's class (rlNativeBindPawn). Inside SBO none is
-- handed to UE4SS. SB sends the event from its logic task too, off the game thread. UE4SS then ran SP's callback there
-- in SBO's Lua state while the game thread ran SBO's: the crash of 2026-12-09 20:17:20 (wave 9, TaskGraphThreadHP 14,
-- luaH_getint in UE4SS's ProcessEvent pre-callbacks). The native part replaces SB's two senders of the event and keeps
-- SP's five show events (online/modes/sp/show.h). frame() reads them on the game thread and hands each to the first
-- callback SP hooked on such a path. That is rlShowDispatch because rlTachyInit hooks SBCharacter with it at SP's
-- load, before any other path. main.lua's later hook of SBCharacter with rlNativePhaseCallback never reaches the host:
-- hookOnce keeps the path's first callback. rlShowDispatch routes all five, SP_WavePhase to rlNativePhaseCallback, the
-- player's class callback. It sees every SP event of every class now, where UE4SS called the hook of the class's own
-- function only.
Host.SHOW_PATH=':NotifyShowEvent$'
-- At most this many show events a frame (a wave spawns about 20 bodies, each sends SP_MobAlive), each line at most
-- SHOW_BYTES long (the native lines are under 80 bytes).
Host.SHOW_LINES=64
Host.SHOW_BYTES=200

-- The actors of class path (short name) in the player's world, the route core/unreal.lua took ('class hash' or 'walk')
-- and the engine call's seconds; nil while there is no player. The player is kept from the last list while it is valid
-- and no map load (SP's rlLoadCount, load) came since: UEHelpers.GetPlayer() on every list made garbage each poll.
local ctx_kept,ctx_load
local function actors(path,name,load)
    local U=require('core.unreal')
    local ctx=ctx_load==load and U.valid(ctx_kept)
    if not ctx then
        ctx=U.valid(require('UEHelpers').GetPlayer())
        ctx_kept,ctx_load=ctx,load
    end
    if not ctx then return nil end
    return U.actors_of(U.find(path),name,ctx)
end
-- An object's address and name (true when it has none). A new object can get the address of one destroyed since the
-- last poll. Its name differs (UE numbers each new name). A plain table in tests without GetAddress is its own key.
-- The poll runs each frame over every listed actor: no closure and no joined string is made per actor. The name is
-- read only for an address that is not in prev (the last list), else prev's name is kept: the poll read each actor's
-- name every frame (about 200 actors, the main part of its 165 ms a second in run1208b). A destroyed actor leaves the
-- list before its memory is used again, so a new one at its address is not in the last list and its name is read.
-- shortcut: an actor destroyed and a new one built at its address between two polls (up to Host.POLL_S) is not seen as
-- new; read every name again if a log shows such a body missed. host_test.lua pins this limit.
-- While SBO or SP's module is off no poll runs: halt marks each watch stale and its first list after reads every name.
local function address(obj) return obj:GetAddress() end
local function fname(obj) return obj:GetFName():ToString() end
local function key_of(obj,prev)
    local ok,a=pcall(address,obj)
    if not ok then return obj,true end
    local n=prev and prev[a]
    if n~=nil then return a,n end
    local named
    named,n=pcall(fname,obj)
    return a,named and n or true
end
-- The object at field of actor while valid, else nil.
local function live_field(actor,field)
    local v=actor[field]
    return v~=nil and v:IsValid() and v or nil
end
local function field_of(actor,field)
    local ok,obj=pcall(live_field,actor,field)
    return ok and obj or nil
end

local function read(path)
    local f=path and io.open(path,'rb')
    if not f then return nil end
    local text=f:read('a')
    f:close()
    return text
end

-- The player's files that SP keeps in its folder, copied once from the old Mods\RoguelikeMode. Its test, crumb and
-- exchange files, its reset_progress_013.txt and its media folders are never copied.
Host.CARRY={'progress.txt','sp_state.lua','sp_state.bak','audio_settings.txt','tachy.txt','font.txt','menu_motion.txt',
    'mods_midleft.txt','no_staged_menu.txt','outfits_all.txt','progress_before_013.txt','sp_state_before_013.lua',
    'sp_state_before_013.bak'}
-- In SP's folder: the names already settled, one a line. A name in it is never copied again, so a file the player
-- deleted stays deleted.
Host.CARRIED='sbo-carried.txt'
-- Copies each file of Host.CARRY from folder from to folder to (separator sep) that is not in to's record. A file is
-- copied only where to has none: through <name>.tmp, its size checked, then renamed. A name is recorded once it was
-- copied or to already had it. The files in from are only read. Gives the number copied and the number that failed.
function Host.carry(from,to,sep)
    local record=to..sep..Host.CARRIED
    local done={}
    for name in (read(record) or ''):gmatch('[^\r\n]+') do done[name]=true end
    local copied,failed,settled=0,0,{}
    for _,name in ipairs(Host.CARRY) do
        local text=not done[name] and read(from..sep..name)
        if text then
            local target=to..sep..name
            if read(target) then
                settled[#settled+1]=name
            else
                local tmp=target..'.tmp'
                local f=io.open(tmp,'wb')
                local wrote=f and f:write(text)~=nil
                if f then f:close() end
                if wrote and #(read(tmp) or '')==#text and os.rename(tmp,target) then
                    copied=copied+1
                    settled[#settled+1]=name
                else
                    failed=failed+1
                    os.remove(tmp)
                end
            end
        end
    end
    if #settled>0 then
        local f=io.open(record,'ab')
        if f then
            f:write(table.concat(settled,'\n')..'\n')
            f:close()
        end
    end
    return copied,failed
end

-- o: folder (M.folder, Mods\StellarBladeOnline), off() true while SP must pause, log(line), words() (main/base.lua's),
-- arrived() true once the run sbo sp start asked has arrived (SB's warp ended), menu_held() true while an SB menu is
-- held with the world running on (no_pause; nil: never), aggro() true once the aggro order's rows are in,
-- foes() the enemies' GUIDs, half health and EVE's frost for the strains (nil: none read), actors(class, name) a class's actors
-- (tests; core/unreal.lua's class hash when nil), controller() the player controller (tests; UEHelpers' when nil).
-- Gives {frame, loaded, why, env}.
function Host.start(o)
    local legacy={frame=function() end,loaded=false}
    local function stop(why)
        legacy.why=why
        o.log('legacy: SP\'s scripts not loaded: '..why)
        return legacy
    end
    local mods,sep=tostring(o.folder):match('^(.*)([/\\])[^/\\]+$')
    if not mods then return stop('the mod folder is unknown') end
    -- The installed SP's folder: read only for the refusal below and for Host.carry.
    local old=mods..sep..'RoguelikeMode'
    local on=read(old..sep..'enabled.txt')~=nil
    for line in (read(mods..sep..'mods.txt') or ''):gsub('^\239\187\191',''):gmatch('[^\n]+') do -- A UTF-8 BOM skipped.
        on=on or line:match('^%s*RoguelikeMode%s*:%s*1%s*$')~=nil
    end
    if on then
        return stop('the installed Survival Protocol is on: set RoguelikeMode : 0 in Mods'..sep..'mods.txt and remove '
            ..old..sep..'enabled.txt if it is there')
    end
    local dir=o.folder..sep..'SurvivalProtocol'
    -- Code 13 (Windows, a file in the folder open, as SP's announcer helper keeps its music) means the folder is there.
    local function there()
        local ok,_,code=os.rename(dir,dir)
        return ok or code==13
    end
    -- At Lua load, as closet/thumbs.lua makes its folder: one cmd.exe on Windows. The platform picks the command, not
    -- sep: a newer UE4SS gives the script path with '/' on Windows too.
    if not there() then
        os.execute(package.config:sub(1,1)=='\\' and ('mkdir "'..dir:gsub('/','\\')..'" 2>nul')
            or ("mkdir -p '"..dir.."'"))
    end
    if not there() then return stop(dir..' is missing and could not be made: SP keeps its state files there') end
    local copied,failed=Host.carry(old,dir,sep)
    if copied+failed>0 then
        o.log('legacy: '..copied..' of the player\'s files carried from '..old..' to '..dir
            ..(failed>0 and (', '..failed..' failed') or ''))
    end
    local off=o.off
    -- game: the callback runs on the game thread (a hook, a map hook, ExecuteInGameThread). One that comes while off
    -- ends SP's shields (halt below): with the module off the loader stubs the relay tick that calls halt otherwise.
    local function guard(f,game)
        if type(f)~='function' then return f end
        return function(...)
            if off() then
                if game then pcall(legacy.halt,'SP off') end
                return
            end
            return f(...)
        end
    end
    local env=setmetatable({},{__index=_G})
    env._G=env
    -- SP's on-screen words in the player's language: ui/text's table (its splegacy words), read at each use.
    env.SBO_WORDS=o.words
    -- Inside SBO: the title menu's ShortCut slot is online/entry's, whatever SP's own SBO check reads (main.lua's
    -- rlSlotIsSbo).
    env.RL_IN_SBO=true
    -- SP's arena load-in holds Eve on the arena floor until a run SBO started has arrived (main.lua's rlArenaLoadIn).
    env.RL_SBO_ARRIVED=o.arrived
    -- SP's pause shield and HUD treat an SB menu held while the world runs on as a pause (main.lua's rlPauseWatch).
    env.RL_SBO_MENU_HELD=o.menu_held
    -- SP sends its aggro order RL_AE_Aggro only while its rows are in (main.lua's rlAggroRows).
    env.RL_SBO_AGGRO_READY=o.aggro
    -- SP's strains give their effects by GUID (main.lua's rlStrainRead). Without it frost, rage and shield stay off.
    env.RL_SBO_FOES=o.foes
    -- SP's arrivals give their digging-out shows by GUID (main.lua's rlArriveBody). Without it no enemy digs itself out.
    env.RL_SBO_ARRIVE=o.arrive
    -- True for the place in GEN.MODS of an upgrade card she was offered in this run (main.lua's rlModInstead).
    env.RL_SBO_CARD_OFFERED=o.card_offered
    -- SP's load calls math.randomseed(os.time()): that would reseed the generator every module shares. Lua 5.4 seeds it
    -- at random when it starts, so SP's numbers stay random.
    env.math=setmetatable({randomseed=function() end},{__index=math})
    -- SP's test switch files are not read inside SBO: a player edits them and they change play (open_tiers.txt opens
    -- tiers and rewards, debugflags.txt and benchflags.txt turn aggro, gates and safety off, beta.txt closes tiers).
    -- The play rules are the SBO server's (main/rules.lua). Each one found is logged once.
    local told={}
    env.io=setmetatable({open=function(path,...)
        local name=tostring(path):match('([^/\\]+)$')
        name=name and name:lower()
        if Host.REFUSED[name] then
            local f=io.open(path,'rb')
            if f then
                f:close()
                if not told[name] then told[name]=true o.log('legacy: '..name..' is not read inside SBO') end
            end
            return nil,name..' is not read inside SBO'
        end
        return io.open(path,...)
    end},{__index=io})
    -- SP's UE4SS registrations, each callback behind the guard (only those this UE4SS has: SP checks their type).
    local function last(f,cb,...) return f(guard(cb,true),...) end
    -- SP's new-object watches (Host.POLLED), polled by frame(): {spec, cb, seen = {key = true} or nil, load}.
    local watched={}
    -- SP's key binds, read by frame(): {name, want = {modifier = true}, cb, down}.
    local bound={}
    -- SP's NotifyShowEvent hooks (Host.SHOW_PATH): the first callback SP hooked on one, read by frame().
    local show_cb
    -- The show events still queued at a map load, dropped by each of SP's map pre-hooks before it runs. SP's pre-hook
    -- counts the load (main.lua's rlLoadCount): an old map's actor address read after it would pass as one of the new
    -- map's. At most what frame() reads in one frame.
    local function drop_shows()
        if not o.show then return end
        local lines=0
        for _=1,Host.SHOW_LINES*Host.SHOW_BYTES do
            local b=o.show()
            if b==0 then break end
            if b==10 then lines=lines+1 end
        end
        if lines>0 then o.log('legacy: '..lines..' show events of the old map dropped at the map load') end
    end
    local coop_keys_said=false
    local wrap={
        RegisterHook=function(f,path,pre,post,...)
            if tostring(path):match(Host.SHOW_PATH) then
                if show_cb==nil and type(pre)=='function' then
                    show_cb=guard(pre,true)
                    o.log("legacy: SP's NotifyShowEvent hooks are not handed to UE4SS ("..tostring(path)..' first): '
                        ..(o.show and "the native part queues SP's show events"
                            or 'this DLL has no sbo_sp_show, so SP sees no show event'))
                end
                return
            end
            return f(path,guard(pre,true),guard(post,true),...)
        end,
        NotifyOnNewObject=function(_,class,cb)
            local spec=Host.POLLED[class]
            if not spec then
                o.log('legacy: SP\'s NotifyOnNewObject '..tostring(class)..' is not kept: only '
                    ..'SBCharacter, AIController and MovieSceneSequencePlayer are polled inside SBO')
                return
            end
            watched[#watched+1]={spec=spec,cb=guard(cb)}
        end,
        RegisterKeyBind=function(_,key,a,b)
            if from_coopmenu() then
                if not coop_keys_said then
                    coop_keys_said=true
                    o.log("legacy: coopmenu.lua's key binds are not kept: SBO hosts and joins (sbo host, sbo join)")
                end
                return
            end
            local cb,mods=a,{}
            if b~=nil then
                cb=b
                for _,m in ipairs(type(a)=='table' and a or {}) do mods[#mods+1]=modifier_name(m) end
            end
            local name=unreal_key(key)
            if not name or #mods~=(b~=nil and type(a)=='table' and #a or 0) then
                o.log("legacy: SP's key bind "..tostring(key)..' is not kept: its key or modifier has no Unreal name')
                return
            end
            local want={}
            for _,m in ipairs(mods) do want[m]=true end
            bound[#bound+1]={name=name,want=want,cb=guard(cb)}
        end,
        RegisterLoadMapPreHook=function(f,cb,...)
            local pre=cb
            if type(cb)=='function' then pre=function(...) drop_shows() return cb(...) end end
            return last(f,pre,...)
        end,
        RegisterLoadMapPostHook=last,
        ExecuteInGameThread=last,
        ExecuteWithDelay=function(f,ms,cb,...) return f(ms,guard(cb),...) end,
        ExecuteInGameThreadWithDelay=function(f,ms,cb,...) return f(ms,guard(cb),...) end,
    }
    for name,call in pairs(wrap) do
        local f=_G[name]
        if type(f)=='function' then env[name]=function(...) return call(f,...) end end
    end
    -- SP's loops run from frame(), never from UE4SS's own (main/frame.lua and main/pass.lua hold the only two). A loop
    -- that returns true stops, as in UE4SS. shortcut: the delay of LoopInGameThreadWithDelay and LoopAsync is not kept,
    -- SP reaches neither while main.lua sets RL_ONELOOP true; keep their delays if a later SP calls them.
    local loops={}
    local function loop(_,f) loops[#loops+1]=f end
    env.LoopInGameThreadAfterFrames,env.LoopInGameThreadWithDelay,env.LoopAsync=loop,loop,loop
    -- Each copy once, as the file SP's path code expects; its results kept for the next require or dofile.
    local done={}
    local function copy(name)
        if not done[name] then
            local path=package.searchpath('online.modes.sp.legacy.'..name,package.path)
            local text=read(path)
            if not text then error(name..'.lua is missing in online/modes/sp/legacy/',0) end
            local chunk=assert(load(text,'@'..dir..'\\Scripts\\'..name..'.lua','t',env))
            done[name]=table.pack(chunk())
        end
        return table.unpack(done[name],1,done[name].n)
    end
    env.require=function(name)
        if name=='spnet' then return SPNET end
        if FILES[name] then return copy(name) end
        return require(name)
    end
    env.dofile=function(path)
        local name=tostring(path):match('([^/\\]+)%.lua$')
        if name=='spnet' then return SPNET end
        if FILES[name] then return copy(name) end
        return assert(loadfile(path,'t',env))()
    end
    legacy.env=env
    -- SP's new-object watches, on the game thread. While SP's run is off nothing is listed (SP's callbacks return at once
    -- then). The first list of a run: when a map load came since the run was off (SP turns the run on in its LoadMap
    -- pre-hook, so the run map's actors were all built while it was on, as UE4SS would have called them), every actor
    -- is new; else what is there was built before and only sets the seen list. After that, an actor is new when it was
    -- not in the last list or when a map load came since (SP's rlLoadCount). A callback's error is logged, the rest go on.
    -- The GC as it was before SP's run set Host.RUN_GC: {mode,pause,stepmul}; nil while the run's GC is not set.
    -- collectgarbage('incremental') gives the mode it replaced and changes no parameter (zeros keep them);
    -- setpause and setstepmul give the value they replaced.
    local gc_was
    local function gc_params()
        local pause=collectgarbage('setpause',100)
        collectgarbage('setpause',pause)
        local stepmul=collectgarbage('setstepmul',100)
        collectgarbage('setstepmul',stepmul)
        return pause,stepmul
    end
    local function gc_name(mode,pause,stepmul)
        if mode=='generational' then return 'generational' end
        return string.format('incremental (pause %d, stepmul %d)',pause,stepmul)
    end
    local function gc_enter()
        local want=Host.RUN_GC
        if gc_was or want==nil then return end
        local t0=os.clock()
        local mode=tostring(collectgarbage('incremental'))
        local pause,stepmul=gc_params()
        gc_was={mode,pause,stepmul}
        collectgarbage(want[1],want[2] or 0,want[3] or 0)
        local now_pause,now_stepmul=gc_params()
        local now=want[1]=='generational' and string.format('generational (minormul %d, majormul %d)',want[2] or 0,
            want[3] or 0) or gc_name(want[1],now_pause,now_stepmul)
        o.log(string.format('legacy: Lua GC %s for the run (was %s), %.0f ms',now,gc_name(mode,pause,stepmul),
            (os.clock()-t0)*1000))
    end
    local function gc_leave(why)
        if not gc_was then return end
        local mode,pause,stepmul=gc_was[1],gc_was[2],gc_was[3]
        gc_was=nil
        collectgarbage('incremental')
        collectgarbage('setpause',pause)
        collectgarbage('setstepmul',stepmul)
        if mode=='generational' then collectgarbage('generational') end
        o.log('legacy: Lua GC '..gc_name(mode,pause,stepmul)..' again ('..tostring(why)..')')
    end
    local idle_load -- SP's rlLoadCount at the last frame its run was off.
    local unlisted_said -- The map load whose failed list was logged.
    local actors_of=o.actors or actors
    local function poll()
        local load=env.rlLoadCount
        if env.rlRunActive~=true then
            idle_load=load
            for _,w in ipairs(watched) do w.seen,w.walk_at,w.due,w.at=nil,nil,nil,nil end
            gc_leave('run off')
            return
        end
        gc_enter()
        local clock=os.clock()
        local asked=env.rlSpawnAskedAt
        local window=type(asked)=='number' and clock-asked<Host.SPAWN_WINDOW_S
        local in_waves=env.rlWaveCountedAt~=nil and env.rlWaveLoad==(load or 0) and env.rlRunOver~=true
        for i,w in ipairs(watched) do
            local fresh=w.seen==nil or w.load~=load
            if fresh or not (w.walk_at and clock<w.walk_at+Host.WALK_S or w.due and clock<w.due) then
                local t0=os.clock()
                -- Each class keeps its own phase: after a long frame the classes stay spread, not all due at once.
                -- tick: the time on that phase this turn stands for.
                local tick=t0
                if fresh or not w.due then
                    w.due=t0+Host.POLL_S*i/#watched
                else
                    tick=w.due
                    repeat w.due=w.due+Host.POLL_S until w.due>t0 or Host.POLL_S<=0
                end
                -- An idle class outside the spawn window skips its turns until IDLE_POLL_S passed since its last list,
                -- on its own phase (half a turn of slack for the float sums). A waves class does so only outside the
                -- waves.
                if fresh or window or in_waves and w.spec.waves or not w.spec.idle or not w.at or tick>=w.at+Host.IDLE_POLL_S-Host.POLL_S/2 then
                    w.at=tick
                    local h0=collectgarbage('count')
                    -- engine: the seconds of the engine's own list call when actors_of gives it (core/unreal.lua's).
                    local ok,list,route,engine=pcall(actors_of,w.spec.class,w.spec.name,load)
                    w.walk_at=ok and route=='walk' and t0 or nil
                    if not ok then
                        if unlisted_said~=load then unlisted_said=load o.log('legacy: '..w.spec.name..' unlisted: '..tostring(list)) end
                    end
                    local t1=os.clock()
                    if ok and list then
                        local all=w.seen==nil and load~=idle_load or w.seen~=nil and w.load~=load
                        local quiet=w.seen==nil and not all
                        -- Two tables kept per watch, swapped each list: no new table a frame. Names are all read after
                        -- a map load (addresses are used again), for a walk's list (a second or more since the
                        -- last) and for the first list after an off (stale).
                        local now=w.spare or {}
                        for k in pairs(now) do now[k]=nil end
                        local prev=not all and route~='walk' and not w.stale and w.seen or nil
                        for _,a in ipairs(list) do
                            local obj=a
                            if w.spec.field then obj=field_of(a,w.spec.field) end
                            if obj~=nil then
                                local k,n=key_of(obj,prev)
                                now[k]=n
                                if not quiet and (all or w.seen[k]~=n) then
                                    local fine,e=pcall(w.cb,obj)
                                    if not fine then o.log('legacy: SP\'s new '..w.spec.name..' callback: '..tostring(e)) end
                                end
                            end
                        end
                        w.spare,w.seen,w.load,w.stale=w.seen,now,load,nil
                    end
                    local t2=os.clock()
                    -- The heap before and after and the list split into the engine call and the Lua around it: a
                    -- pause with neither part slow and the heap dropped is a GC step.
                    if (t2-t0)*1000>SLOW_MS and not (w.slow_at and t2-w.slow_at<Host.SLOW_GAP_S) then
                        w.slow_at=t2
                        local split=ok and type(engine)=='number' and string.format(': engine %.1f ms, Lua wrap %.1f ms',
                            engine*1000,(t1-t0-engine)*1000) or ''
                        o.log(string.format("legacy: %s poll took %.1f ms (list %.1f ms by %s%s, %d listed; SP's "
                            ..'callbacks %.1f ms), Lua heap %.0f KB before, %.0f KB after',w.spec.name,(t2-t0)*1000,(t1-t0)*1000,
                            ok and tostring(route) or 'error',split,ok and list and #list or 0,(t2-t1)*1000,h0,
                            collectgarbage('count')))
                    end
                end
            end
        end
    end
    -- SP's key binds on the game thread: a bind fires when its key goes down with exactly its modifiers held. Each
    -- IsInputKeyDown is a UE4SS call that makes garbage: the key reads grew the heap 13.5 MB in wave 1 of run1208m (36 s,
    -- 51 keys 30 times a second, about 250 B a call). So a pass reads only the keys of binds that can fire. A bind whose
    -- wanted modifiers differ from those held is not read where the modifier was read first (eager). A bind not read counts as
    -- up. The controller is kept between passes while it is valid and no map load (SP's rlLoadCount) came since.
    local controller=o.controller or function() return require('UEHelpers').GetPlayerController() end
    -- No table or closure is made per frame: the read state is kept in held (cleared each frame), mod_held and pc.
    local fkeys,held,mod_held,pc,pc_load={},{},{},nil,nil
    local function is_valid(c) return c:IsValid() end
    local function is_down(c,key) return c:IsInputKeyDown(key) end
    local function down(name)
        local h=held[name]
        if h==nil then
            local key=fkeys[name]
            if not key then key={KeyName=FName(name)} fkeys[name]=key end
            local fine,d=pcall(is_down,pc,key)
            h=fine and d==true
            held[name]=h
        end
        return h
    end
    -- The modifiers read before the binds' keys: each one that alone gates more key names (every bind of the name wants
    -- it) than it has keys, so reading it first saves reads while it is up. Counted again when SP binds a key. SP's
    -- binds: Control (F1 to F10 except F7, I and O are bound with Control only).
    local eager,eager_n={},nil
    local function count_eager()
        eager_n=#bound
        for m in pairs(eager) do eager[m]=nil end
        for m,names in pairs(Host.MODIFIERS) do
            local only={}
            for _,b in ipairs(bound) do
                if only[b.name]~=false then only[b.name]=b.want[m]==true end
            end
            local n=0
            for _,v in pairs(only) do if v then n=n+1 end end
            if n>#names then eager[m]=true end
        end
    end
    local function fits(b)
        for m in pairs(eager) do
            if mod_held[m]~=(b.want[m]==true) then return false end
        end
        return true
    end
    local keys_due -- os.clock() of the next key read; its phase is kept.
    local function keys()
        if #bound==0 then return end
        local now=os.clock()
        if keys_due and now<keys_due then return end
        if not keys_due or Host.KEY_S<=0 then keys_due=now+Host.KEY_S
        else repeat keys_due=keys_due+Host.KEY_S until keys_due>now end
        local load=env.rlLoadCount
        local fine,v=false,false
        if pc~=nil and pc_load==load then fine,v=pcall(is_valid,pc) end
        if not (fine and v==true) then
            pc=nil
            local ok,c=pcall(controller)
            if ok and c~=nil then fine,v=pcall(is_valid,c) end
            if not (fine and v==true) then
                for _,b in ipairs(bound) do b.down=nil end
                return
            end
            pc,pc_load=c,load
        end
        if eager_n~=#bound then count_eager() end
        for k in pairs(held) do held[k]=nil end
        for m in pairs(eager) do
            local names=Host.MODIFIERS[m]
            mod_held[m]=down(names[1]) or down(names[2])
        end
        for _,b in ipairs(bound) do
            local now=false
            if fits(b) then
                now=down(b.name)
                if now then
                    for m,names in pairs(Host.MODIFIERS) do
                        if (down(names[1]) or down(names[2]))~=(b.want[m]==true) then now=false break end
                    end
                end
            end
            if now and not b.down then
                local fine,e=pcall(b.cb)
                if not fine then o.log("legacy: SP's key "..b.name..' callback: '..tostring(e)) end
            end
            b.down=now
        end
    end
    -- SP's PERF line (main.lua's rlLuaBy) gets the time of the key reads and the polls, which run outside SP's own blocks.
    -- Their heap growth in KB goes to main.lua's rlHeapBy. A drop (a GC step inside the block) counts as 0.
    local function count(label,dt,kb)
        local by=rawget(env,'rlLuaBy')
        if type(by)=='table' then by[label]=(by[label] or 0)+dt end
        local heap=rawget(env,'rlHeapBy')
        if type(heap)=='table' and kb>0 then heap[label]=(heap[label] or 0)+kb end
    end
    -- The frames of the wave so far: frames.n, frames.long[i] the frames over Host.FRAME_MS[i], frames.worst (s).
    local frames={n=0,long={},worst=0}
    local frame_at -- os.clock() of the last frame() in SP's run.
    local function frames_line(wave)
        local parts={}
        for i,ms in ipairs(Host.FRAME_MS) do parts[i]=string.format('%d over %g ms',frames.long[i] or 0,ms) end
        o.log(string.format('legacy: frames wave %s: %d frames, %s, worst %.0f ms, Lua GC %s',tostring(wave),frames.n,
            table.concat(parts,', '),frames.worst*1000,tostring(collectgarbage('isrunning') and
            (gc_was and 'set for the run' or 'as at boot') or 'stopped')))
        frames.n,frames.worst=0,0
        for i in pairs(frames.long) do frames.long[i]=0 end
    end
    -- Sets the GC of the next run (Host.RUN_GC): 'generational' or 'incremental' with its two parameters (0 or nil keeps
    -- one), or 'keep'.
    legacy.gc=function(word,a,b)
        if word=='keep' then Host.RUN_GC=nil
        elseif word=='generational' or word=='incremental' then Host.RUN_GC={word,a or 0,b or 0}
        else return false end
        return true
    end
    -- SP's show events from the native queue (o.show, a byte each call), on the game thread: at most Host.SHOW_LINES
    -- a frame, each handed to show_cb as UE4SS handed a hook its context, tag and custom name (get() objects with
    -- GetAddress and ToString). A line that does not parse is logged and dropped.
    local show_bad=0
    local function shows()
        if not o.show then return end
        for _=1,Host.SHOW_LINES do
            local bytes,b={},o.show()
            while b~=0 and b~=10 and #bytes<Host.SHOW_BYTES do
                bytes[#bytes+1]=string.char(b)
                b=o.show()
            end
            if b==0 and #bytes==0 then return end
            local text=table.concat(bytes)
            local tag,actor,custom=text:match('^(SP_%a+) (%d+) (%S+)$')
            actor=tonumber(actor)
            if b~=10 or not (tag and actor) then
                show_bad=show_bad+1
                if show_bad<=5 then o.log('legacy: show event line dropped: '..string.format('%q',text)) end
                if b~=10 then return end
            elseif show_cb then
                local context={GetAddress=function() return actor end}
                local event={ToString=function() return tag end}
                local name={ToString=function() return custom end}
                show_cb({get=function() return context end},{get=function() return event end},
                    {get=function() return name end})
            end
        end
    end
    local slow_at -- os.clock() of the last slow frame logged.
    local heap_after -- The Lua heap (KB) at the end of the slow frame just logged, until the next frame logs the drop.
    legacy.frame=function()
        if off() then return end
        local now=os.clock()
        if env.rlRunActive==true then
            local dt=frame_at and now-frame_at
            if dt and dt<1 then
                frames.n=frames.n+1
                if dt>frames.worst then frames.worst=dt end
                for i,ms in ipairs(Host.FRAME_MS) do
                    if dt*1000>ms then frames.long[i]=(frames.long[i] or 0)+1 end
                end
            end
            frame_at=now
        else
            -- A run that ends inside a wave (death, sbo sp back) has no PERF report for it.
            if frames.n>0 then frames_line('end') end
            frame_at=nil
        end
        local heap0=collectgarbage('count')
        if heap_after then
            o.log(string.format('legacy: Lua heap %.0f MB at the frame after the slow one (%.0f MB at its end)',
                heap0/1024,heap_after/1024))
            heap_after=nil
        end
        local t0,heapk=os.clock(),collectgarbage('count')
        keys()
        local t1,heap1=os.clock(),collectgarbage('count')
        poll()
        local t2,heap2=os.clock(),collectgarbage('count')
        local fine,e=pcall(shows)
        if not fine then o.log("legacy: SP's show event callback: "..tostring(e)) end
        local t2b,heap2b=os.clock(),collectgarbage('count')
        count('host shows',t2b-t2,heap2b-heap2)
        count('host poll',t2-t1,heap2-heap1)
        t2=t2b -- The slow frame's poll time below holds the show events too.
        -- In the order they were added, as in UE4SS. A loop added during the pass first runs at the next frame().
        local stop={}
        for i=1,#loops do
            if loops[i]()==true then stop[#stop+1]=i end
        end
        for j=#stop,1,-1 do table.remove(loops,stop[j]) end
        local t3=os.clock()
        count('host keys',t1-t0,heap1-heapk)
        if (t3-t0)*1000>=Host.SLOW_FRAME_MS and not (slow_at and t3-slow_at<Host.SLOW_GAP_S) then
            slow_at=t3
            heap_after=collectgarbage('count')
            o.log(string.format("legacy: slow frame %.0f ms (keys %.0f, poll %.0f, SP's loop %.0f), Lua heap %.0f MB "
                ..'before, %.0f MB after',(t3-t0)*1000,(t1-t0)*1000,(t2-t1)*1000,(t3-t2)*1000,heap0/1024,heap_after/1024))
        end
    end
    -- While off SP's timers stop, so a damage shield SP has on would never end: the relay's tick calls halt(why) while
    -- off, so does each game-thread callback that comes while off (guard). SP's rlShieldsOff ends every shield on (it
    -- writes nothing when none is). Outside the guard: it runs while off.
    legacy.halt=function(why)
        gc_leave(why)
        -- No poll runs while off: the seen lists go stale (an address can hold a new actor when SP comes back on).
        for _,w in ipairs(watched) do w.stale=true end
        -- SP's spawn hide shows the bodies it still holds (nothing while it holds none).
        local h=rawget(env,'rlHideClear')
        if type(h)=='function' then pcall(h,why,true) end
        -- SP's strain effects end (a poison pool lies on until then).
        local s=rawget(env,'rlStrainClear')
        if type(s)=='function' then pcall(s) end
        local f=rawget(env,'rlShieldsOff')
        if type(f)=='function' then return f(why) end
    end
    -- A raise stops the load there: what SP registered before it stays, behind the guard, as with SP on its own.
    local ok,e=pcall(copy,'main')
    -- coopmenu.lua's session popup (host, find games, invite, leave) is drawn by spmenu.lua's invitePopup. Refused
    -- here, so coopmenu closes it at once ("popup not built"). Its co-op line bridge (rlCoop) stays for SP's run sync.
    local spmenu=done.spmenu and done.spmenu[1]
    if type(spmenu)=='table' then spmenu.invitePopup=function() return false end end
    if not ok then
        legacy.why=tostring(e)
        o.log('legacy: SP\'s main.lua stopped while it loaded: '..legacy.why)
        return legacy
    end
    legacy.loaded=true
    -- After SP's PERF lines of a wave: the frames line of that wave (SP's report counts a frame each 250 ms only).
    local report=rawget(env,'rlPerfReport')
    if type(report)=='function' then
        env.rlPerfReport=function(w,...)
            report(w,...)
            frames_line(type(w)=='number' and w-1 or w)
        end
    end
    o.log('legacy: SP\'s scripts loaded from online/modes/sp/legacy/, its files in '..dir)
    return legacy
end
return Host
