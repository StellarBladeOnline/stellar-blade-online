-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight.classes' copy of online/modes/sp/audio/player.lua's engine (its asset find and SpawnSound2D).
-- fight/classes/trainer/voice.lua: Lieutenant Aria's talk voiced. Each line is a cooked SoundWave of zSBO_AriaVoice_P
-- (tools/classes/aria_voice/build.py) at /Game/Sound/SBO/Aria/<name>, played as a 2D sound of the player
-- controller's world (UGameplayStatics::SpawnSound2D: WorldContextObject, Sound, VolumeMultiplier, PitchMultiplier,
-- StartTime, ConcurrencySettings, bPersistAcrossLevelTransition, bAutoDestroy). One line at a time: a new one or
-- stop() cuts the one playing. A wave not in the game (the pak missing) is skipped, logged once by name: the talk then
-- shows the line for its text's time.
local Voice={DIR='/Game/Sound/SBO/Aria/',VOLUME=1.0}
local STATICS='/Script/Engine.Default__GameplayStatics'
-- The object itself while it is a live UObject, else nil.
local function valid(x)
    local ok,live=pcall(function() return x~=nil and x:IsValid() end)
    return ok and live and x or nil
end
-- o: log(line).
function Voice.new(o)
    local log=o.log or function() end
    local self={}
    local cache,told,pc,statics,playing={},{},nil,nil,nil
    -- The asset registry helpers' GetAsset first (finds it by name, loads it only when not in memory), then
    -- LoadAsset (sp/audio/player.lua: GetAsset 1 to 4 ms a wave, LoadAsset 35 ms and none found in a mod pak).
    local function asset(name)
        local path=Voice.DIR..name..'.'..name
        local a=valid(cache[path])
        if a then return a end
        local ok,got=pcall(function()
            return StaticFindObject('/Script/AssetRegistry.Default__AssetRegistryHelpers'):GetAsset({ObjectPath=FName(path)})
        end)
        a=ok and valid(got) or nil
        if not a then
            local loaded
            ok,loaded=pcall(LoadAsset,path)
            a=ok and valid(loaded) or valid(StaticFindObject(path))
        end
        cache[path]=a
        return a
    end
    function self.stop()
        local c=valid(playing)
        playing=nil
        if c then pcall(function() c:Stop() end) end
    end
    -- Plays the wave name: its length in seconds, or nil when it cannot play.
    function self.play(name)
        self.stop()
        local ok,secs=pcall(function()
            local wave=asset(name)
            if not wave then return nil end
            statics=valid(statics) or StaticFindObject(STATICS)
            pc=valid(pc) or valid(FindFirstOf('PlayerController'))
            if not (statics and pc) then return nil end
            playing=valid(statics:SpawnSound2D(pc,wave,Voice.VOLUME,1,0,nil,false,true))
            local d=wave.Duration
            return playing and type(d)=='number' and d>0 and d or nil
        end)
        if not (ok and secs) then
            if not told[name] then told[name]=true; log('aria voice: '..name..' did not play'..(ok and '' or ': '..tostring(secs))) end
            return nil
        end
        return secs
    end
    return self
end
return Voice
