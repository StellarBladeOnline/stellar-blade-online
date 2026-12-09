-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- SP's pause shield (legacy main.lua's rlPauseWatch, rlPauseShieldOn/Off, loaded by online/modes/sp/legacy/host.lua):
-- with a friend linked, the pause menu pauses only this game while the friend plays on, so Eve can't be hurt
-- (bCanBeDamaged false) while it is open and for 2 s after it closes. Solo pauses write nothing. A boss entrance
-- shield in the grace keeps her unhurtable until its own end. Eve becomes hurtable only when no shield is on: a pause
-- inside a boss entrance or load-in shield ends without voiding the other shield's end.
-- A run that ends in the pause menu puts damage back.
-- An SB menu held while the world runs on (no_pause: host.lua's menu_held) shields Eve and hides SP's HUD as a pause
-- does. The hazards and the tier abilities don't wait and the clocks don't shift. Without menu_held nothing changes.
-- sbo off stops SP's timers: host.lua's halt() ends every shield on (pause, boss entrance), writes nothing with none on
-- and a shield end still pending does nothing once SP runs again. With the module off, SP's next game-thread callback
-- ends them.
-- Fake clock and fake UE4SS functions; SP's timer queue runs from the host's frame().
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

-- Fake UE4SS: Eve is the controller's pawn. GameplayStatics answers the pause flag; writes counts every
-- bCanBeDamaged write.
local paused=false
local writes=0
local pawn=setmetatable({IsValid=function() return true end,
    K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end,GetFullName=function() return 'Eve' end},
    {__newindex=function(t,k,v) if k=='bCanBeDamaged' then writes=writes+1 end rawset(t,k,v) end})
pawn.bCanBeDamaged=true
writes=0
local pc={IsValid=function() return true end,Pawn=pawn,SetControlRotation=function() end}
local GS={IsValid=function() return true end,IsGamePaused=function() return paused end}
local lines={}
local hooked={}
RegisterHook=function(_,pre) hooked[#hooked+1]=pre return 1,2 end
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

local Host=require('online.modes.sp.legacy.host')
local off=false
local held=false
local legacy=Host.start({folder=mods(),off=function() return off end,log=function() end,
    arrived=function() return true end,menu_held=function() return held end,actors=function() return nil end})
assert(legacy.loaded==true,tostring(legacy.why))
local env=legacy.env

local linked=true
env.rlCoop={linked=function() return linked end}
local function run(s) local t=now+s; while now<t do now=now+0.05; legacy.frame() end end
local function begin()
    env.rlRunActive,env.rlRunOver=true,false
    paused=false; pawn.bCanBeDamaged=true; writes=0
    env.rlPauseWatch()
    run(0.5)
end

-- a. Linked: off while the menu is open, still off 1.9 s after it closes, back on by 2.1 s (plus the 0.25 s poll).
begin()
paused=true; run(1)
assert(pawn.bCanBeDamaged==false,'linked pause: Eve can still be hurt')
paused=false; run(0.3)
local closed=now
run(1.6)
assert(pawn.bCanBeDamaged==false,'linked pause: damage came back before the 2 s grace')
run(0.6)
assert(pawn.bCanBeDamaged==true,'linked pause: damage did not come back after the grace ('..(now-closed)..' s)')

-- b. Solo: the pause writes nothing.
linked=false
begin()
paused=true; run(1); paused=false; run(3)
assert(writes==0,'solo pause wrote bCanBeDamaged '..writes..' times')
linked=true

-- c. A boss entrance shield in the grace keeps Eve unhurtable until its own end (6 s).
begin()
paused=true; run(1); paused=false; run(0.5)
local name={ToString=function() return 'CH_M_NA_05_Blueprint_C' end}
env.rlBossEntranceShield({IsValid=function() return true end,GetAddress=function() return 5 end,
    GetClass=function() return {GetFName=function() return name end} end})
run(3)
assert(pawn.bCanBeDamaged==false,'the pause grace ended the boss entrance shield early')
run(3.5)
assert(pawn.bCanBeDamaged==true,'damage never came back after the boss entrance shield')

-- d. The run ends while the menu is open: damage comes back.
begin()
paused=true; run(1)
assert(pawn.bCanBeDamaged==false)
env.rlRunActive=false; run(1)
assert(pawn.bCanBeDamaged==true,'the run ended in the pause menu with Eve unhurtable')

-- e. sbo off with the pause menu open: SP's frame() does nothing, so the grace never ends. halt() ends the shield.
begin()
paused=true; run(1)
assert(pawn.bCanBeDamaged==false)
off=true; paused=false; run(5)
assert(pawn.bCanBeDamaged==false,'test setup: SP ran while off')
assert(legacy.halt('sbo off')==true,'halt ended no shield')
assert(pawn.bCanBeDamaged==true,'sbo off left Eve unhurtable')
writes=0
assert(not legacy.halt('sbo off'),'halt with no shield on')
assert(writes==0,'halt with no shield on wrote bCanBeDamaged')
off=false; run(1)

-- f. sbo off inside a boss entrance shield: halt() ends it, its pending end changes nothing after sbo on.
begin()
env.rlBossEntranceShield({IsValid=function() return true end,GetAddress=function() return 6 end,
    GetClass=function() return {GetFName=function() return name end} end})
run(1)
assert(pawn.bCanBeDamaged==false)
off=true; run(8)
legacy.halt('sbo off')
assert(pawn.bCanBeDamaged==true,'sbo off left the boss entrance shield on')
off=false; writes=0; run(8)
assert(writes==0,'a shield end still pending wrote bCanBeDamaged after sbo on')
env.rlRunActive=false; run(1)

-- h. The pause menu inside a boss entrance shield: the pause shield's end leaves Eve unhurtable while the entrance
-- shield is due, and the entrance shield keeps its own end.
begin()
env.rlBossEntranceShield({IsValid=function() return true end,GetAddress=function() return 7 end,
    GetClass=function() return {GetFName=function() return name end} end})
run(0.5)
paused=true; run(1); paused=false; run(0.5)
run(2.5)
assert(pawn.bCanBeDamaged==false,'the pause shield end made Eve hurtable inside the boss entrance shield')
run(2)
assert(pawn.bCanBeDamaged==true,'the pause shield voided the boss entrance shield end')
env.rlRunActive=false; run(1)

-- i. The pause menu inside the arena load-in shield: Eve stays unhurtable until the load-in shield ends.
begin()
env.rlLoadInShield=true; pawn.bCanBeDamaged=false
paused=true; run(1); paused=false; run(3)
assert(pawn.bCanBeDamaged==false,'the pause shield end made Eve hurtable inside the load-in shield')
env.rlLoadInShield=false
assert(env.rlShieldEnd()==true and pawn.bCanBeDamaged==true,'the last shield to end puts damage back')
env.rlRunActive=false; run(1)

-- g. SP off (the module off: the loader stubs the relay tick, so no halt comes from it). A game-thread callback of SP
-- that comes while off ends the shield.
begin()
paused=true; run(1)
assert(pawn.bCanBeDamaged==false)
env.RegisterHook('/Script/Engine.Actor:Test',function() end)
off=true; paused=false; run(5)
assert(pawn.bCanBeDamaged==false,'test setup: SP ran while off')
hooked[#hooked]()
assert(pawn.bCanBeDamaged==true,'SP off left Eve unhurtable')
off=false; run(1)
env.rlRunActive=false; run(1)

-- j. An SB menu held while the world runs on (IsGamePaused false): Eve is unhurtable and SP's HUD hidden while it is
-- held and for 2 s after. The hazards and the tier abilities run on. The stuck-enemy clocks don't shift.
local ann,hz=env.require('announcer'),env.require('hazards') -- main.lua's ann and hz: the same loaded files.
begin()
env.rlLimboSince={[1]=0}
held=true; run(1)
assert(pawn.bCanBeDamaged==false,'held menu: Eve can still be hurt')
assert(ann.paused==true,'held menu: SP\'s HUD still shown')
assert(hz.paused==false and env.rlGamePausedNow==false,'held menu: the world waits as in a pause')
held=false; run(0.3)
run(1.6)
assert(pawn.bCanBeDamaged==false,'held menu: damage came back before the 2 s grace')
run(0.6)
assert(pawn.bCanBeDamaged==true,'held menu: damage did not come back after the grace')
assert(ann.paused==false,'held menu: SP\'s HUD stays hidden after the menu closed')
assert(env.rlLimboSince[1]==0,'held menu: the stuck-enemy clock shifted')
-- A real pause still shifts the clocks.
paused=true; run(1); paused=false; run(0.3)
assert(env.rlLimboSince[1]>0,'pause: the stuck-enemy clock did not shift')
run(3)
-- The pause menu opened while a menu is held: one shield, still on until 2 s after both closed.
held=true; run(1); paused=true; run(1); held=false; run(1)
assert(pawn.bCanBeDamaged==false,'held then paused: the shield ended inside the pause')
paused=false; run(2.5)
assert(pawn.bCanBeDamaged==true,'held then paused: damage did not come back')
-- Solo: a held menu writes nothing.
linked=false
begin()
held=true; run(1); held=false; run(3)
assert(writes==0,'solo held menu wrote bCanBeDamaged '..writes..' times')
linked=true
-- Without menu_held (a kit with none): a held menu is never read.
local menu_held=env.RL_SBO_MENU_HELD
env.RL_SBO_MENU_HELD=nil
begin()
held=true; run(1)
assert(pawn.bCanBeDamaged==true and writes==0,'no menu_held: Eve was shielded')
held=false
env.RL_SBO_MENU_HELD=menu_held
env.rlRunActive=false; run(1)

-- h2. The arena load-in shield (inside SP's load-in, read from the source): its 3.8 s end belongs to its own load-in
-- (rlLoadInGen), so an older end never ends a newer load-in's shield, and sbo off voids a pending end. A load-in that
-- stops early ends its shield, or rlShieldEnd would refuse every later end.
do
    local f=assert(io.open('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua','rb')); local src=f:read('a'); f:close()
    assert(src:find('rlLoadInShield = true; rlLoadInGen = (rlLoadInGen or 0) + 1',1,true),'the load-in shield takes a generation')
    assert(src:find('if not rlLoadInShield or lg ~= rlLoadInGen then return end',1,true),'the load-in end checks its generation')
    assert(src:find('rlLoadInGen = (rlPauseGen or 0) + 1, (rlEntranceGen or 0) + 1, (rlLoadInGen or 0) + 1',1,true),'sbo off voids a pending load-in end')
    assert(src:find('if shielded and rlLoadInShield then rlLoadInShield = false; rlShieldEnd() end',1,true),'an early stop ends the load-in shield')
end

os.clock=real_clock
say('online.modes.sp.legacy.pause_shield_test ok')
