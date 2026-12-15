-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title look's calls into the game (online/entry/look/look.lua holds the logic;
-- tests/lua/online/entry/look/look_test.lua gives it a fake of this file). Read on build 26123051 (2026-12-15):
-- - UBinkMediaPlayer (/Script/BinkMediaPlayer) has the UFunctions GetUrl, OpenUrl, SetLooping and Play (its function
--   table names at 0x145abac60). OpenUrl (exec 0x1415218f0) writes URL (+0x88) and re-opens the player
--   (0x141511cb0): a path that FPaths::IsRelative (0x142904cc0) calls absolute (X:\, / or \\) is made full and,
--   if the platform file finds it, handed to BinkOpen (0x1415118d0). So an absolute path to a loose .bk2 outside the
--   game's Movies folder plays as well.
-- - SB's music plays through SoundClasses under /Game/Sound/SoundAsset/SoundClass/ (BGM, BGM_SYSTEM, ...).
--   mute is online.entry's copy of online/modes/sp/legacy/main.lua's rlBgmBus: a SoundMix with each class at
--   volume 0, pushed on the world.
-- - The wave plays as a 2D sound (UGameplayStatics::CreateSound2D, then UAudioComponent::FadeIn), as
--   online/modes/sp/audio/player.lua's engine does.
local E={}
local STATICS='/Script/Engine.Default__GameplayStatics'
-- online.entry's copy of online/modes/sp/legacy/main.lua's music class list (rlBgmBus).
E.CLASSES={'BGM','bgm_event_sub','BGM_VendingMachine','BGM_Actor','BGM_Training','BGM_Cinematic',
    'bgm_event_EnyaVocal','BGM_Oasis','BGM_VIP_P','BGM_VIP','BGM_GROUP','BGM_BATTLE','BGM_BOSS','BGM_Field_ActorDuck',
    'BGM_GROUP_SPECIAL','BGM_ActorMute','bgm_event','BGM_BossChallenge','BGM_Filter','BGM_BATTLE_SPECIAL',
    'BGM_BOSS_duckAMB','BGM_Field','BGM_AMBDuck_P','BGM_SYSTEM','BGM_FINISH','BGM_Field_Special','bgm_event_Goodbye',
    'bgm_Event_P'}

local function valid(x)
    local ok,live=pcall(function() return x~=nil and x:IsValid() end)
    return ok and live and x or nil
end
local function pc() return assert(valid(FindFirstOf('PlayerController')),'no player controller') end
local function statics() return assert(valid(StaticFindObject(STATICS)),'no GameplayStatics') end

function E.players() return FindAllOf('BinkMediaPlayer') or {} end
function E.url(p) return p:GetUrl():ToString() end
function E.open(p,url)
    p:OpenUrl(url)
    p:SetLooping(true)
    p:Play()
    return true
end
function E.alive(x) return valid(x)~=nil end

-- In memory, else the asset registry helpers' GetAsset (a mod pak's assets are not in the cooked registry).
function E.asset(path)
    local a=valid(StaticFindObject(path))
    if a then return a end
    local ok,got=pcall(function()
        return StaticFindObject('/Script/AssetRegistry.Default__AssetRegistryHelpers'):GetAsset({ObjectPath=FName(path)})
    end)
    return ok and valid(got) or valid(StaticFindObject(path))
end

local mix=nil
function E.mute(on)
    local gs,world=statics(),pc()
    if not on then
        if valid(mix) then gs:PopSoundMixModifier(world,mix) end
        return true
    end
    if not valid(mix) then
        local cls,outer=StaticFindObject('/Script/Engine.SoundMix'),FindFirstOf('GameInstance')
        assert(valid(cls) and valid(outer),'no SoundMix class or GameInstance')
        mix=assert(valid(StaticConstructObject(cls,outer,FName('SBO_TitleMute_'..tostring(os.time())))),'no SoundMix')
        mix.Duration=-1 mix.FadeInTime=0 mix.FadeOutTime=0 mix.InitialDelay=0
    end
    for _,name in ipairs(E.CLASSES) do
        local sc=valid(StaticFindObject('/Game/Sound/SoundAsset/SoundClass/'..name..'.'..name))
        if sc then gs:SetSoundMixClassOverride(world,mix,sc,0.0,1.0,0.0,false) end
    end
    gs:PushSoundMixModifier(world,mix)
    return true
end

function E.play(wave,vol,fade)
    local c=assert(valid(statics():CreateSound2D(pc(),wave,1,1,0,nil,false,false)),'no audio component')
    c:SetVolumeMultiplier(vol)
    c:FadeIn(fade,1,0,3) -- 3: EAudioFaderCurve::Sin (equal power)
    return c
end
function E.fade(c,fade)
    if not valid(c) then return end
    if fade>0 then c:FadeOut(fade,0,3) else c:Stop() end
end
function E.set_volume(c,vol) if valid(c) then c:SetVolumeMultiplier(vol) end end

-- The game's Music slider times its Master slider (SBGameUserSettings), as 0..1.
local function norm(v)
    v=tonumber(v)
    if not v then return nil end
    if v>10.01 then v=v/100 elseif v>1.01 then v=v/10 end
    return math.max(0,math.min(1,v))
end
function E.volume()
    local s=valid(FindFirstOf('SBGameUserSettings'))
    if not s then return 1 end
    return (norm(s.SoundBGMVolume) or 1)*(norm(s.SoundMasterVolume) or 1)
end
return E
