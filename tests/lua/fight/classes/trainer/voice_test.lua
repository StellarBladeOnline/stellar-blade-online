-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- voice_test: trainer/voice.lua plays a wave, gives its length from lengths before Duration, and logs the step that
-- failed once per wave.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Voice=require('fight.classes.trainer.voice')
local function obj(t)
    t=t or {}
    t.IsValid=function() return true end
    t.IsA=function() return true end
    t.type=function() return 'UObject' end
    t.GetFullName=function(x) return 'SoundWave '..tostring(x.path) end
    return t
end
local wave=obj({})
local found,spawned,stopped=true,true,0
local comp=obj({Stop=function() stopped=stopped+1 end})
local statics=obj({SpawnSound2D=function(_,pc,w) assert(pc and w==wave) return spawned and comp or nil end})
local helpers=obj({GetAsset=function(_,data)
    if found then wave.path=data.ObjectPath end
    return found and wave or nil
end})
local pc=obj({})
function FName(s) return s end
function LoadAsset() return nil end
function StaticFindObject(p)
    if p:find('AssetRegistryHelpers') then return helpers end
    if p:find('GameplayStatics') then return statics end
    if p:find('PlayerController') then return obj() end
end
package.loaded.UEHelpers={GetPlayerController=function() return pc end}
local logs={}
local function new(lengths) return Voice.new({log=function(l) logs[#logs+1]=l end,lengths=lengths}) end

local v=new({A=1.5})
assert(v.play('A')==1.5,'the length from lengths')
wave.Duration=2.0
assert(new({}).play('B')==2.0,'else the wave Duration')
wave.Duration=nil
assert(new({}).play('C')==nil and logs[#logs]:find('did not play at length$'),'no length: the step is named')
spawned=false
assert(new({D=1}).play('D')==nil and logs[#logs]:find('at spawn$'),'spawn failed')
spawned=true; found=false
assert(new({E=1}).play('E')==nil and logs[#logs]:find('at asset$'),'asset not found')
found=true
local n=#logs
local w=new({})
w.play('F'); w.play('F')
assert(#logs==n+1,'logged once per wave')
-- The wave went with its map: another object at its address is never played, the wave is found again.
do
    local s=new({A=1})
    assert(s.play('A')==1)
    local real=wave
    real.path='/Game/Map/WB_Other.WB_Other' -- What the kept reference reads now.
    wave=obj({})
    assert(s.play('A')==1 and wave.path:find('%.A$'),'found again')
    assert(s.play('A')==1)
end
local s0=stopped
v.play('A'); v.stop(); assert(stopped>s0,'stop cuts the wave')
-- lengths.lua (written by tools/classes/aria_voice/build.py) holds every wave talk.lua names from en's talk, and no other.
local L=require('fight.classes.trainer.lengths')
local T=require('ui.text').en.classes.trainer.talk
local want={}
for c,l in pairs(T.changed_to) do want[('SBO_Aria_changed_to_%s_%s_VO'):format(c,l[1])]=true end
for k,sets in pairs(T) do
    if k~='who' and k~='rows' and k~='changed_to' then
        for s,set in ipairs(sets) do
            for i,l in ipairs(set) do want[('SBO_Aria_%s_%02d_%02d_%s_VO'):format(k,s,i,l[1])]=true end
        end
    end
end
for name in pairs(want) do assert(type(L[name])=='number' and L[name]>0,'no length for '..name) end
for name in pairs(L) do assert(want[name],'length for a wave no line names: '..name) end
print('voice_test: ok')
