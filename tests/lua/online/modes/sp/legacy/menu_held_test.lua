-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- An SB menu held while the world runs on (no_pause: host.lua's menu_held) in SP's run (legacy main.lua, loaded by
-- online/modes/sp/legacy/host.lua). The pause menu plays the title's Menu_Start / UIStudio sequence (lua127): with the
-- menu held the run goes on, as in a pause. With neither a pause nor a held menu 0.5 s later it is an exit to the title
-- and the run stops. rlPauseWatch hides SP's HUD while a menu is held. The hazards and the tier abilities don't wait.
-- Fake clock and fake UE4SS functions; SP's timer queue and its sequence watch run from the host's frame().
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local say=print
local SEP=package.config:sub(1,1)

local function mkdir(path)
    os.execute(SEP=='\\' and ('mkdir "'..path..'"') or ("mkdir -p '"..path.."'"))
end
local function write(path,text)
    local f=assert(io.open(path,'wb'))
    f:write(text)
    f:close()
end
local function mods()
    local root=os.tmpname()
    os.remove(root)
    mkdir(root..SEP..'StellarBladeOnline'..SEP..'SurvivalProtocol'..SEP..'Scripts')
    write(root..SEP..'mods.txt','RoguelikeMode : 0\n')
    return root..SEP..'StellarBladeOnline'
end

local now=0
local real_clock=os.clock
os.clock=function() return now end

-- Fake UE4SS: Eve is the controller's pawn. GameplayStatics answers the pause flag.
local paused=false
local pawn={IsValid=function() return true end,K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end,
    GetFullName=function() return 'Eve' end}
local pc={IsValid=function() return true end,Pawn=pawn,SetControlRotation=function() end}
local GS={IsValid=function() return true end,IsGamePaused=function() return paused end}
local lines={}
RegisterHook=function() return 1,2 end
NotifyOnNewObject=function() end
RegisterKeyBind=function() end
RegisterLoadMapPreHook=function() end
RegisterLoadMapPostHook=function() end
ExecuteWithDelay=function() end
ExecuteInGameThread=function() end
StaticFindObject=function(path) if path=='/Script/Engine.Default__GameplayStatics' then return GS end return nil end
FindFirstOf=function(name) if name=='SBPlayerController' then return pc end return nil end
FindAllOf=function() return nil end
StaticConstructObject=function() return nil end
LoadAsset=function() return nil end
FName=function(s) return s end
FText=function(s) return s end
Key=setmetatable({},{__index=function(_,k) return k end})
ModifierKey=setmetatable({},{__index=function(_,k) return k end})
print=function(...) lines[#lines+1]=table.concat({...},' ') end

-- The level sequence actors host.lua's watch lists: each holds a sequence player playing a sequence of that name.
local function named(n) return {ToString=function() return n end} end
local sequences={}
local function sequence(name)
    local seq={IsValid=function() return true end,GetFName=function() return named(name) end}
    local player={IsValid=function() return true end,Sequence=seq,SetPlayRate=function() end,
        GetAddress=function(self) return self end,GetFName=function() return named('SequencePlayer') end,
        GetClass=function() return {GetFName=function() return named('LevelSequencePlayer') end} end}
    sequences[#sequences+1]={SequencePlayer=player}
end
local function actors(_,name) if name=='LevelSequenceActor' then return sequences end return nil end

local Host=require('online.modes.sp.legacy.host')
local held=false
local legacy=Host.start({folder=mods(),off=function() return false end,log=function() end,
    arrived=function() return true end,menu_held=function() return held end,actors=actors})
assert(legacy.loaded==true,tostring(legacy.why))
local env=legacy.env
local ann,hz=env.require('announcer'),env.require('hazards') -- main.lua's ann and hz: the same loaded files.

local function said(what)
    for _,l in ipairs(lines) do if l:find(what,1,true) then return true end end
    return false
end
local function run(s) local t=now+s; while now<t do now=now+0.05; legacy.frame() end end
local function begin()
    env.rlRunActive,env.rlRunOver,env.rlTitleSeqConfirmed=true,false,nil
    paused,held,sequences,lines=false,false,{},{}
    env.rlLoadCount=(env.rlLoadCount or 0)+1
    env.rlPauseWatch()
    run(0.5)
end

-- a. The pause menu's Menu_Start sequence with an SB menu held (IsGamePaused false): the run goes on.
begin()
held=true
sequence('Menu_Start_UIStudio')
run(1.5)
assert(said('cutscene started: Menu_Start_UIStudio'),'the sequence was not seen')
assert(env.rlRunActive==true and env.rlRunOver==false,'a held SB menu ended the run as an exit to the title')
assert(said('pause menu opened (Menu_Start_UIStudio): the run goes on'))
-- SP's HUD steps aside while the menu is held. The world runs: the hazards and the tier abilities don't wait.
assert(ann.paused==true,'held menu: SP\'s HUD still shown')
assert(hz.paused==false and env.rlGamePausedNow==false,'held menu: the world waits as in a pause')
-- Held for over 30 s she is away (sbo-wave.txt's away=1, rlAwayWatch). The close ends that.
assert(not env.rlAway); run(31); assert(env.rlAway==true,'a held menu never reads as away')
held=false; run(0.5)
assert(not env.rlAway)
assert(ann.paused==false,'SP\'s HUD stays hidden after the menu closed')

-- a2. An SBO run that is won: SP's HUD steps aside for SBO's win screen. SP on its own keeps it.
begin()
env.rlSboRun,env.rlVictory=true,true; run(0.5)
assert(ann.paused==true,'won: SP\'s HUD shines through the win screen')
env.rlSboRun=false; run(0.5)
assert(ann.paused==false,'SP on its own lost its HUD')
env.rlSboRun,env.rlVictory=true,false; run(0.5)
assert(ann.paused==false,'the next run starts without its HUD')
env.rlSboRun=nil

-- b. The same sequence in a real pause: the run goes on.
begin()
paused=true
sequence('Menu_Start_UIStudio')
run(1.5)
assert(env.rlRunActive==true,'the pause menu ended the run')
paused=false; run(0.5)

-- c. Neither a pause nor a held menu: an exit to the title stops the run.
begin()
sequence('Menu_Start_UIStudio')
run(1.5)
assert(env.rlRunActive==false and env.rlRunOver==true,'an exit to the title left the run on')
assert(said('title sequence started: stopping all run loops'))

-- d. Without menu_held (a kit with none): a held menu is never read, the exit to the title stops the run.
local menu_held=env.RL_SBO_MENU_HELD
env.RL_SBO_MENU_HELD=nil
begin()
held=true
sequence('Menu_Start_UIStudio')
run(1.5)
assert(env.rlRunActive==false,'no menu_held: the run went on')
assert(ann.paused==false,'no menu_held: SP\'s HUD hidden')
env.RL_SBO_MENU_HELD=menu_held

os.clock=real_clock
say('online/modes/sp/legacy/menu_held_test ok')
