-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online.tour' copy of tests/lua/fight/classes/trainer/voice_test.lua.
-- voice_test: online/tour/voice/voice plays a wave, gives its length from lengths before Duration, logs the step that
-- failed once per wave (a missing pak: the text shows alone), and lengths.lua has a length for every key it speaks.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Voice=require('online.tour.voice.voice')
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
local played
local comp=obj({Stop=function() stopped=stopped+1 end})
function comp:Play(at) played={at=at,class=self.SoundClassOverride} end
local classes=true
local statics=obj({CreateSound2D=function(_,pc,w)
    assert(pc and w==wave)
    comp.SoundClassOverride=nil
    return spawned and comp or nil
end})
local helpers=obj({GetAsset=function(_,data)
    local class=data.ObjectPath:match('/SoundClass/.*%.([%w_]+)$')
    if class then return classes and obj({class=class,path=data.ObjectPath}) or nil end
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
-- The radio effect is SB's own sound class, set on the clean wave before it plays.
-- Beside EVE Lily has her own voice class.
assert(new({SBO_Lily_quest_tour_VO=1}).play('SBO_Lily_quest_tour_VO')==1 and played.at==0)
assert(played.class.class=='DroneVoice_Lily_EN','a radio line')
for _,k in ipairs({'intro_01','answer_tour','skip_line','quest_social'}) do
    new({}).play(Voice.wave(k))
    assert(played.class.class=='Dialog_Lily_En',k..' is beside EVE')
end
-- No such class: the line still plays, plain, with one log line.
classes=false
local plain=new({G=1})
assert(plain.play('G')==1 and played.class==nil and logs[#logs]:find('no sound class'))
local told=#logs
assert(plain.play('G')==1 and #logs==told)
classes=true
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
assert(Voice.wave('x')=='SBO_Lily_x_VO','the wave name')
-- lengths.lua (written by tools/tour/lily_voice/build.py) holds every wave of a key the module speaks, and no other.
local L=require('online.tour.voice.lengths')
local keys=Voice.keys(require('ui.text').en)
assert(#keys==22,'22 lines of the guide')
local want={}
for _,k in ipairs(keys) do want[Voice.wave(k)]=true end
for name in pairs(want) do assert(type(L[name])=='number' and L[name]>0,'no length for '..name) end
for name in pairs(L) do assert(want[name],'length for a wave no line names: '..name) end
print('online.tour voice_test: ok')
