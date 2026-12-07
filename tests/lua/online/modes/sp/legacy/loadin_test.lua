-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- SP's arena load-in (legacy main.lua's rlArenaLoadIn, loaded by online/modes/sp/legacy/host.lua) in a run SBO started:
-- Eve is held on the arena's start spot and the load-in does not end until host.lua's RL_SBO_ARRIVED says SB's warp
-- ended. In the game test of 2026-12-06 the load-in ended at 8.6 s and the warp's end at 11.6 s then put Eve back on
-- the stage's own spawn point, outside the arena. A run SP started (no SBO start) ends as before. Fake clock and
-- fake UE4SS functions; SP's timer queue runs from the host's frame().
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
-- A Mods folder with SP's folder StellarBladeOnline\SurvivalProtocol and mods.txt with RoguelikeMode : 0; gives SBO's
-- folder.
local function mods()
    local root=os.tmpname()
    os.remove(root)
    mkdir(root..SEP..'StellarBladeOnline'..SEP..'SurvivalProtocol'..SEP..'Scripts')
    write(root..SEP..'mods.txt','RoguelikeMode : 0\n')
    return root..SEP..'StellarBladeOnline'
end

-- The clock SP's timer queue and the load-in read (SP keeps os.clock when it loads).
local now=0
local real_clock=os.clock
os.clock=function() return now end

-- Fake UE4SS: the player controller's pawn is Eve, who stands where the last teleport put her.
local eve={X=8200,Y=0,Z=0}
local pawn={IsValid=function() return true end,K2_GetActorLocation=function() return {X=eve.X,Y=eve.Y,Z=eve.Z} end,
    K2_TeleportTo=function(_,at) eve.X,eve.Y,eve.Z=at.X,at.Y,at.Z end}
local pc={IsValid=function() return true end,Pawn=pawn,SetControlRotation=function() end}
local lines={}
RegisterHook=function() return 1,2 end
NotifyOnNewObject=function() end
RegisterKeyBind=function() end
RegisterLoadMapPreHook=function() end
RegisterLoadMapPostHook=function() end
ExecuteWithDelay=function() end
ExecuteInGameThread=function() end
StaticFindObject=function() return nil end
FindFirstOf=function(name) if name=='SBPlayerController' then return pc end return nil end
FindAllOf=function() return nil end
StaticConstructObject=function() return nil end
LoadAsset=function() return nil end
FName=function(s) return s end
FText=function(s) return s end
Key=setmetatable({},{__index=function(_,k) return k end})
ModifierKey=setmetatable({},{__index=function(_,k) return k end})
print=function(...) lines[#lines+1]=table.concat({...},' ') end

local Host=require('online.modes.sp.legacy.host')
local arrived=false
local legacy=Host.start({folder=mods(),off=function() return false end,log=function() end,
    arrived=function() return arrived end,actors=function() return nil end})
assert(legacy.loaded==true,tostring(legacy.why))
local env=legacy.env

local function said(what)
    for _,l in ipairs(lines) do if l:find(what,1,true) then return true end end
    return false
end
-- Frames of 0.05 s until t seconds after the load-in's start; at warp_at (if given) SB's warp ends: Eve back on the
-- stage's spawn point, 82 m out. The arrival is said from then on.
local function run(t,t0,warp_at)
    while now<t0+t do
        now=now+0.05
        if warp_at and not arrived and now>=t0+warp_at then
            arrived=true
            eve.X,eve.Y=8200,0
        end
        legacy.frame()
    end
end
local function start_loadin(sbo)
    lines={}
    env.rlLoadCount=(env.rlLoadCount or 0)+1
    env.rlArena={name='Test arena',start={X=0,Y=0,Z=0,yaw=0}}
    env.rlRunActive,env.rlRunOver,env.rlSboRun=true,false,sbo
    eve.X,eve.Y=8200,0
    local t0=now
    env.rlArenaLoadIn(env.rlLoadCount)
    return t0
end

-- a. A run SBO started: held on the spot past SP's 8 s and SB's warp end at 11.6 s, ended 2 s after the arrival with
-- Eve on the spot.
arrived=false
local t0=start_loadin(true)
run(11.5,t0)
assert(not said('ARENA LOAD-IN: Eve on the arena floor'),'the load-in ended before SBO\'s arrival')
assert(said("ARENA LOAD-IN: waiting for SBO's arrival"),'the wait is not logged')
run(16,t0,11.6)
assert(said("ARENA LOAD-IN: SBO's arrival at"),'the arrival is not logged')
assert(said('ARENA LOAD-IN: Eve on the arena floor'),'the load-in did not end after the arrival: '..table.concat(lines,' | '))
assert(math.abs(eve.X)<250 and math.abs(eve.Y)<250,'Eve is not on the start spot after the warp: X='..eve.X)

-- b. A run SP started on its own: it ends after SP's 8 s as before, whatever the arrival says.
arrived=false
t0=start_loadin(false)
run(10.5,t0)
assert(said('ARENA LOAD-IN: Eve on the arena floor'),'a run SP started waited: '..table.concat(lines,' | '))
assert(not said("waiting for SBO's arrival"),'a run SP started waited for SBO')

-- c. A run SBO started whose arrival never comes: the load-in ends at its 45 s timeout.
arrived=false
t0=start_loadin(true)
run(44,t0)
assert(not said('ARENA LOAD-IN: timeout'),'timed out before 45 s')
run(46,t0)
assert(said('ARENA LOAD-IN: timeout'),'no timeout after 45 s')

-- d. A hold longer than 30 s: wave 1 stays held (rlWave1HoldUntil) while the screen is up.
arrived=false
t0=start_loadin(true)
run(40,t0)
assert(env.rlWave1HoldUntil and env.rlWave1HoldUntil>now,'wave 1 can be counted under the loading screen at 40 s')

-- e. SB's warp moves Eve off the spot on every frame for 15 s: those moves are not placement tries, so the load-in
-- still ends on the spot after the arrival instead of giving up after 40 tries.
arrived=false
t0=start_loadin(true)
while now<t0+15 do
    now=now+0.05
    eve.X,eve.Y=8200,0
    legacy.frame()
end
run(22,t0,15.05)
assert(not said('could not be placed'),'the warp\'s moves used up the placement tries: '..table.concat(lines,' | '))
assert(said('ARENA LOAD-IN: Eve on the arena floor'),'the load-in did not end on the spot: '..table.concat(lines,' | '))

os.clock=real_clock
say('online.modes.sp.legacy.loadin_test ok')
