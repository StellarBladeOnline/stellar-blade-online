-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title mute (online/entry/look/engine.lua) over fake UE4SS globals. Its SoundMix must outlive every world change:
-- the audio thread reads it after the push, so a collected one crashed the game (2026-12-21). It is made once, in the
-- root set. Each title visit mutes the music classes loaded then and pushes the same one; it is popped after.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local ROOT_SET=0x40000000 -- EInternalObjectFlags::RootSet
local function object(t)
    t=t or {}
    function t:IsValid() return true end
    function t:IsA() return true end
    function t:type() return 'UObject' end
    return t
end
local calls,made={},{}
local statics=object()
function statics:PushSoundMixModifier(_,mix) calls[#calls+1]={'push',mix} end
function statics:PopSoundMixModifier(_,mix) calls[#calls+1]={'pop',mix} end
function statics:SetSoundMixClassOverride(_,mix,class) calls[#calls+1]={'class',mix,class} end
local mix_class=object()
local function sound_class(name)
    return object({GetFName=function() return {ToString=function() return name end} end})
end
local bgm,voice=sound_class('BGM_SYSTEM'),sound_class('Voice')
function FName(name) return name end
function FindFirstOf() return object() end
package.loaded.UEHelpers={GetPlayerController=function() return object() end}
function FindAllOf(class) assert(class=='SoundClass') return {bgm,voice} end
function StaticFindObject(path) return path=='/Script/Engine.SoundMix' and mix_class or statics end
function StaticConstructObject(class,_,_,_,internal)
    assert(class==mix_class)
    made[#made+1]=object({internal=internal})
    return made[#made]
end

local E=require('online.entry.look.engine')
assert(E.mute(true))
assert(#made==1 and made[1].internal==ROOT_SET,'the SoundMix is made in the root set')
assert(#calls==2 and calls[1][1]=='class' and calls[1][3]==bgm and calls[2][1]=='push' and calls[2][2]==made[1],
    'the music class alone, then the push')
assert(E.mute(false))
assert(#calls==3 and calls[3][1]=='pop' and calls[3][2]==made[1])
local reloaded=sound_class('BGM_SYSTEM')
bgm=reloaded
assert(E.mute(true))
assert(#made==1 and #calls==5 and calls[5][1]=='push' and calls[5][2]==made[1],'the second visit pushes the same one')
assert(calls[4][1]=='class' and calls[4][3]==reloaded,'and mutes the music class SB loaded again')
-- A kept wave is ours only while its path is: after a map change another object can sit at its address.
local WAVE='/Game/Sound/SBO/Title/Music/Title_loop.Title_loop'
local wave=object({GetFullName=function(x) return 'SoundWave '..x.path end,path=WAVE})
assert(E.alive(wave,WAVE) and E.alive(wave))
wave.path='/Game/Map/WB_Other.WB_Other'
assert(not E.alive(wave,WAVE) and E.alive(wave),'another object at the address of the wave')
print('engine_test ok')
