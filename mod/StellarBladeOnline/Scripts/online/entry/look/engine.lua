-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title look's calls into the game (online/entry/look/look.lua holds the logic;
-- tests/lua/online/entry/look/look_test.lua gives it a fake of this file). Read on build 26123051 (2026-12-15):
-- - SB's music plays through SoundClasses under /Game/Sound/SoundAsset/SoundClass/ (BGM, BGM_SYSTEM, ...).
--   mute is online.entry's copy of online/modes/sp/legacy/main.lua's rlBgmBus (a SoundMix with each music class at
--   volume 0, pushed on the world), with the classes found once a title visit by one FindAllOf('SoundClass') and its
--   rlIsMusicClass name rule (BGM or BGM_*, any case) in place of 28 StaticFindObject calls.
-- - Every object found is cached while it is valid (idle_test counts the lookups), but not SB's movie player.
-- - The wave plays as a 2D sound (UGameplayStatics::CreateSound2D, then UAudioComponent::FadeIn), as
--   online/modes/sp/audio/player.lua's engine does.
-- - SB's title movie: WB_Lobby_C's BinkPlayer is the asset E.PLAYER (a BinkMediaPlayer), loaded with the widget. Its
--   RefreshTitleMovie calls OpenUrl, Rewind and Play on it; its Destruct calls CloseUrl (SB's paks, 2026-12-21). GetUrl
--   (0x141521b60) gives the movie that is open, empty when none is. OpenUrl (0x1415218f0) closes it, opens the new one
--   under SB/Content and says whether that worked. Rewind is 0x1415217d0, Play 0x141521810.
--   The player is looked up at each call: it goes with the widget, and another object can sit at its address after a map
--   change. core/unreal.lua's object_at finds it by the hash of its name: a StaticFindObject for one that is not in
--   memory yet takes 4 to 35 ms, at each tick of the 15 s before the widget loads.
-- - Its picture: WB_Lobby_C's BinkMedia (UMG Image), PICTURE units at render scale STOCK, its middle LOW units under the
--   screen's (SB's paks). On a 16:9 screen of 3840x2160 units that is 1.24 times the screen: SB's movies have a spare
--   edge for wide screens, SBO's has none.
local U,same=require('core.unreal'),require('core.actors').same
local E={}
E.PLAYER='/Game/Art/UI/Widget/Lobby/TitleMediaPlayer.TitleMediaPlayer'
local STATICS='/Script/Engine.Default__GameplayStatics'
local LAYOUT='/Script/UMG.Default__WidgetLayoutLibrary'
local PICTURE,STOCK,LOW={X=4608,Y=2700},1.03,30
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
local function pc() return assert(U.controller(),'no player controller') end
local function statics()
    return assert(kept('statics',function() return StaticFindObject(STATICS) end),'no GameplayStatics')
end

-- With path, whether x is still the asset met there: another object can sit at a freed one's address.
function E.alive(x,path) return (path and same(x,path) or not path and valid(x) or nil)~=nil end

local function player() return (U.object_at(E.PLAYER,U.controller())) end
function E.movie_url()
    local p=player()
    return p and p:GetUrl():ToString()
end
-- SB's title widget (WB_Lobby_C) that holds its live menu: the menu's outer is that widget's tree.
local function lobby(menu) return assert(U.valid(menu:GetOuter():GetOuter()),'no title widget') end
-- on: the picture just covers the screen. Off: as SB has it.
function E.movie_fit(menu,on)
    local picture=assert(U.valid(lobby(menu).BinkMedia),'no BinkMedia in the title widget')
    local scale=STOCK
    if on then
        local lib,pc=U.find(LAYOUT),U.controller()
        local px,dpi=U.value_of(lib:GetViewportSize(pc)),lib:GetViewportScale(pc)
        scale=math.max(px.X/dpi/PICTURE.X,(px.Y/dpi+2*LOW)/PICTURE.Y)
    end
    picture:SetRenderScale({X=scale,Y=scale})
end
-- SB opens its own movie, the one of the ending seen, with its picture as SB has it.
function E.movie_stock(menu) lobby(menu):RefreshTitleMovie() end
-- As SB's RefreshTitleMovie does it.
function E.movie_open(url)
    local p=player()
    if not p or not p:OpenUrl(url) then return false end
    p:Rewind()
    p:Play()
    return true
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

-- RF_Public; EInternalObjectFlags::RootSet, as fight/bosses/tendril.lua. The audio thread reads the mix after the push.
-- A mix the collector took at a world change crashed it there (2026-12-21: FUN_144027b30's copy of the list at +0x70).
local PUBLIC,ROOT_SET=0x1,0x40000000
local mix=nil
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
        mix=assert(valid(StaticConstructObject(cls,outer,FName('SBO_TitleMute_'..tostring(os.time())),PUBLIC,ROOT_SET)),
            'no SoundMix')
        mix.Duration=-1 mix.FadeInTime=0 mix.FadeOutTime=0 mix.InitialDelay=0
    end
    -- Each visit: the mix stays, a class SB loaded again since is another object.
    for _,sc in ipairs(FindAllOf('SoundClass') or {}) do
        if valid(sc) and E.music_class(sc:GetFName():ToString()) then
            gs:SetSoundMixClassOverride(world,mix,sc,0.0,1.0,0.0,false)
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
