-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight.classes' copy of online/modes/sp/audio/player.lua's engine (its asset find and SpawnSound2D).
-- fight/classes/trainer/voice.lua: Lieutenant Aria's talk voiced. Each line is a cooked SoundWave of zSBO_AriaVoice_P
-- (tools/classes/aria_voice/build.py) at /Game/Sound/SBO/Aria/<name>, played as a 2D sound of the player
-- controller's world (UGameplayStatics::SpawnSound2D: WorldContextObject, Sound, VolumeMultiplier, PitchMultiplier,
-- StartTime, ConcurrencySettings, bPersistAcrossLevelTransition, bAutoDestroy). One line at a time: a new one or
-- stop() cuts the one playing. Its length comes from lengths.lua (written by the build from each wav), else from
-- the wave's Duration. A line that cannot play is logged once with the step that failed (asset, statics, pc, spawn,
-- length): the talk then shows it for its text's time.
local Voice={DIR='/Game/Sound/SBO/Aria/',VOLUME=1.0}
local U,same=require('core.unreal'),require('core.actors').same
local STATICS='/Script/Engine.Default__GameplayStatics'
-- The object itself while it is a live UObject, else nil.
local function valid(x)
    local ok,live=pcall(function() return x~=nil and x:IsValid() end)
    return ok and live and x or nil
end
-- o: log(line), lengths (optional) {name=seconds}, by default lengths.lua.
function Voice.new(o)
    local log=o.log or function() end
    local lengths=o.lengths
    if not lengths then
        local ok,t=pcall(require,'fight.classes.trainer.lengths')
        lengths=ok and type(t)=='table' and t or {}
    end
    local self={}
    local cache,told,statics,playing={},{},nil,nil
    -- The asset registry helpers' GetAsset first (finds it by name, loads it only when not in memory), then
    -- LoadAsset (sp/audio/player.lua: GetAsset 1 to 4 ms a wave, LoadAsset 35 ms and none found in a mod pak).
    local function asset(name)
        local path=Voice.DIR..name..'.'..name
        local a=same(cache[path],path) -- A map change frees it: another object can sit at its address.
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
        local step='asset'
        local ok,secs=pcall(function()
            local wave=asset(name)
            if not wave then return nil end
            step='statics'
            statics=valid(statics) or valid(StaticFindObject(STATICS))
            if not statics then return nil end
            step='pc'
            local pc=U.controller()
            if not pc then return nil end
            step='spawn'
            playing=valid(statics:SpawnSound2D(pc,wave,Voice.VOLUME,1,0,nil,false,true))
            if not playing then return nil end
            step='length'
            local d=lengths[name]
            if type(d)~='number' then
                local got,dur=pcall(function() return wave.Duration end)
                d=got and dur or nil
            end
            return type(d)=='number' and d>0 and d or nil
        end)
        if not (ok and secs) then
            if not told[name] then
                told[name]=true
                log('aria voice: '..name..' did not play at '..step..(ok and '' or ': '..tostring(secs)))
            end
            return nil
        end
        return secs
    end
    return self
end
return Voice
