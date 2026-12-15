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
--   mute is online.entry's copy of online/modes/sp/legacy/main.lua's rlBgmBus (a SoundMix with each music class at
--   volume 0, pushed on the world), with the classes found once a Lua load by one FindAllOf('SoundClass') and its
--   rlIsMusicClass name rule (BGM or BGM_*, any case) in place of 28 StaticFindObject calls.
-- - Every object found is cached while it is valid (idle_test counts the lookups).
-- - The wave plays as a 2D sound (UGameplayStatics::CreateSound2D, then UAudioComponent::FadeIn), as
--   online/modes/sp/audio/player.lua's engine does.
local E={}
local STATICS='/Script/Engine.Default__GameplayStatics'
-- online.entry's copy of online/modes/sp/legacy/main.lua's rlIsMusicClass.
function E.music_class(name)
    local n=tostring(name):upper()
    return n=='BGM' or n:match('^BGM_')~=nil
end

local function valid(x)
    local ok,live=pcall(function() return x~=nil and x:IsValid() end)
    return ok and live and x or nil
end
local cache={}
-- The cached object of key while valid, else find() again.
local function kept(key,find)
    local x=valid(cache[key])
    if not x then x=valid(find()) cache[key]=x end
    return x
end
local function pc()
    return assert(kept('pc',function() return FindFirstOf('PlayerController') end),'no player controller')
end
local function statics()
    return assert(kept('statics',function() return StaticFindObject(STATICS) end),'no GameplayStatics')
end

function E.players() return FindAllOf('BinkMediaPlayer') or {} end
function E.url(p) return p:GetUrl():ToString() end
function E.open(p,url)
    p:OpenUrl(url)
    p:SetLooping(true)
    p:Play()
    return true
end
function E.alive(x) return valid(x)~=nil end
-- One line on SB's media objects: each MediaPlayer's URL and each FileMediaSource's FilePath (UE 4.26 MediaAssets).
-- Two FindAllOf: look.lua calls it once a title visit, only when no Bink player plays EVE_Title.
function E.probe()
    local parts={}
    for _,m in ipairs(FindAllOf('MediaPlayer') or {}) do
        local ok,u=pcall(function() return m:GetUrl():ToString() end)
        parts[#parts+1]='MediaPlayer '..m:GetFullName()..' url='..tostring(ok and u or '?')
    end
    for _,f in ipairs(FindAllOf('FileMediaSource') or {}) do
        local ok,u=pcall(function() return f.FilePath:ToString() end)
        parts[#parts+1]='FileMediaSource '..f:GetFullName()..' path='..tostring(ok and u or '?')
    end
    for _,b in ipairs(FindAllOf('BinkMediaPlayer') or {}) do
        local ok,u=pcall(function() return b:GetUrl():ToString() end)
        parts[#parts+1]='BinkMediaPlayer '..b:GetFullName()..' url='..tostring(ok and u or '?')
    end
    return #parts>0 and table.concat(parts,' | ') or 'no MediaPlayer, FileMediaSource or BinkMediaPlayer'
end

-- In memory, else the asset registry helpers' GetAsset (a mod pak's assets are not in the cooked registry).
function E.asset(path)
    local a=valid(StaticFindObject(path))
    if a then return a end
    local ok,got=pcall(function()
        local helpers=kept('helpers',function()
            return StaticFindObject('/Script/AssetRegistry.Default__AssetRegistryHelpers')
        end)
        return helpers:GetAsset({ObjectPath=FName(path)})
    end)
    return ok and valid(got) or nil
end

local mix,classes=nil,nil
function E.mute(on)
    local gs,world=statics(),pc()
    if not on then
        if valid(mix) then gs:PopSoundMixModifier(world,mix) end
        return true
    end
    if not valid(mix) then
        local cls=assert(kept('mixclass',function() return StaticFindObject('/Script/Engine.SoundMix') end),
            'no SoundMix class')
        local outer=assert(valid(FindFirstOf('GameInstance')),'no GameInstance')
        mix=assert(valid(StaticConstructObject(cls,outer,FName('SBO_TitleMute_'..tostring(os.time())))),'no SoundMix')
        mix.Duration=-1 mix.FadeInTime=0 mix.FadeOutTime=0 mix.InitialDelay=0
        classes=nil
    end
    if not classes then
        classes={}
        for _,sc in ipairs(FindAllOf('SoundClass') or {}) do
            if valid(sc) and E.music_class(sc:GetFName():ToString()) then
                gs:SetSoundMixClassOverride(world,mix,sc,0.0,1.0,0.0,false)
                classes[#classes+1]=sc
            end
        end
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
    local s=kept('settings',function() return FindFirstOf('SBGameUserSettings') end)
    if not s then return 1 end
    return (norm(s.SoundBGMVolume) or 1)*(norm(s.SoundMasterVolume) or 1)
end
return E
