-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Survival Protocol's music mute (rlBgmBus in online/modes/sp/legacy/main.lua), read from the source and run over fake
-- UE4SS globals. The audio thread reads the SoundMix after the push. A mix collected at a world change crashes the game
-- there, so it is made once, in the root set, then the same one is pushed at each mute.
local PATH='mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/main.lua'
local file=assert(io.open(PATH,'rb'))
local source=file:read('a'):gsub('\r\n','\n')
file:close()
local bus=assert(source:match('\n(function rlBgmBus%(on%)\n.-\nend)\n'),'rlBgmBus not found')
local ROOT_SET=0x40000000 -- EInternalObjectFlags::RootSet
local function object(t)
    t=t or {}
    t.live=true
    function t:IsValid() return self.live end
    function t:GetAddress() return self end
    return t
end
local made,pushes,pops,muted={},{},{},0
local statics=object()
function statics:PushSoundMixModifier(_,mix) pushes[#pushes+1]=mix end
function statics:PopSoundMixModifier(_,mix) pops[#pops+1]=mix end
function statics:SetSoundMixClassOverride() muted=muted+1 end
local mix_class,sound_class=object(),object()
local env=setmetatable({rlLoadCount=1},{__index=_G})
function env.valid(x) return x~=nil and x:IsValid() end
function env.getPawn() return object() end
function env.FindFirstOf() return object() end
function env.FName(name) return name end
function env.StaticFindObject(path)
    if path=='/Script/Engine.SoundMix' then return mix_class end
    if path:find('/SoundClass/',1,true) then return path:find('/BGM.BGM',1,true) and sound_class or nil end
    return statics
end
function env.StaticConstructObject(class,_,_,_,internal)
    assert(class==mix_class)
    made[#made+1]=object({internal=internal})
    return made[#made]
end
assert(load(bus,'=rlBgmBus','t',env))()

assert(env.rlBgmBus(true)==true)
assert(#made==1 and made[1].internal==ROOT_SET,'the SoundMix is made in the root set')
assert(muted==1 and #pushes==1 and pushes[1]==made[1])
-- The same load again: nothing more.
assert(env.rlBgmBus(true)==true and #pushes==1 and muted==1)
-- After a map change: popped, the classes muted again, pushed again.
env.rlLoadCount=2
assert(env.rlBgmBus(true)==true)
assert(#pops==1 and #pushes==2 and muted==2 and #made==1)
-- Off: popped once and RL_BGM_MIX is nil, which stops the music pump.
assert(env.rlBgmBus(false)==true and #pops==2 and env.RL_BGM_MIX==nil)
assert(env.rlBgmBus(false)==true and #pops==2)
-- The next mute pushes the same mix: a rooted one is never collected, so a new one a mute would pile up.
assert(env.rlBgmBus(true)==true)
assert(#made==1 and #pushes==3 and pushes[3]==made[1],'the next mute uses the same SoundMix')
-- A mix that is no longer valid is replaced.
env.rlBgmBus(false)
made[1].live=false
assert(env.rlBgmBus(true)==true and #made==2 and pushes[#pushes]==made[2])
print('music_mute_test ok')
