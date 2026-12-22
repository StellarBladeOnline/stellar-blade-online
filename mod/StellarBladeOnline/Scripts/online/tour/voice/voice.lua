-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online.tour' copy of fight/classes/trainer/voice.lua (Lieutenant Aria's voice), for Lily's lines.
-- online/tour/voice/voice.lua: Lily's lines of the guide voiced (intro, tour stops, quests, reminders, skip line). Each
-- line is a cooked SoundWave of zSBO_LilyVoice_P (tools/tour/lily_voice/build.py) at /Game/Sound/SBO/Lily/<wave>,
-- played as a 2D sound of the player controller's world (UGameplayStatics::CreateSound2D). One line at
-- a time: a new one or stop() cuts the one playing. Its length comes from lengths.lua (written by the build), else from
-- the wave's Duration. A line that cannot play (no pak installed) is logged once with the step that failed: its text
-- shows as before.
-- The waves are clean. SB's sound classes for Lily's English voice add the sound of the place, as in SB: over the radio
-- DroneVoice_Lily_EN (its submix DroneVoiceSubmix_High holds SB's radio filter and compressor), beside EVE
-- Dialog_Lily_En. The component's SoundClassOverride takes it before Play. Without the class the line plays plain.
local Voice={DIR='/Game/Sound/SBO/Lily/',VOLUME=1.0,CLASSES='/Game/Sound/SoundAsset/SoundClass/'}
-- The wave of a line's key: SBO_Lily_<key>_VO, as tools/tour/lily_voice/build.py names it.
function Voice.wave(key) return 'SBO_Lily_'..key..'_VO' end
-- The sound class of the wave name: Lily stands beside EVE in the intro and at the chat lesson. Else she is on the
-- radio.
function Voice.class(name)
    local key=name:match('^SBO_Lily_(.*)_VO$') or name
    local here=key:find('^intro_') or key:find('^answer_') or key=='skip_line' or key=='quest_social'
    return here and 'Dialog_Lily_En' or 'DroneVoice_Lily_EN'
end
-- Every key the guide speaks, from words w (ui/text's table): its intro lines, their answers, each quest's line, the
-- tour's stops, the reminders and the skip line.
function Voice.keys(w)
    local t,out=w.tour,{}
    for i in ipairs(t.intro.lines) do out[#out+1]=('intro_%02d'):format(i) end
    for k in pairs(t.intro.answers) do out[#out+1]='answer_'..k end
    for k,q in pairs(t.quests) do if q.say then out[#out+1]='quest_'..k end end
    for k in pairs(t.stops) do out[#out+1]='stop_'..k end
    for k in pairs(t.reminders) do out[#out+1]='reminder_'..k end
    out[#out+1]='skip_line'
    table.sort(out)
    return out
end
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
        local ok,t=pcall(require,'online.tour.voice.lengths')
        lengths=ok and type(t)=='table' and t or {}
    end
    local self={}
    local cache,told,statics,playing={},{},nil,nil
    -- The asset registry helpers' GetAsset first (finds it by name, loads it only when not in memory), then
    -- LoadAsset (sp/audio/player.lua: GetAsset 1 to 4 ms a wave, LoadAsset 35 ms and none found in a mod pak).
    local function asset(dir,name)
        local path=dir..name..'.'..name
        local a=same(cache[path],path) -- A map change frees it: another object can sit at its address.
        if a then return a end
        local ok,got=pcall(function()
            local helpers=StaticFindObject('/Script/AssetRegistry.Default__AssetRegistryHelpers')
            return helpers:GetAsset({ObjectPath=FName(path)})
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
            local wave=asset(Voice.DIR,name)
            if not wave then return nil end
            step='statics'
            statics=valid(statics) or valid(StaticFindObject(STATICS))
            if not statics then return nil end
            step='pc'
            local pc=U.controller()
            if not pc then return nil end
            step='spawn'
            playing=valid(statics:CreateSound2D(pc,wave,Voice.VOLUME,1,0,nil,false,true))
            if not playing then return nil end
            local class=Voice.class(name)
            local over=asset(Voice.CLASSES,class)
            if over then playing.SoundClassOverride=over
            elseif not told[class] then
                told[class]=true
                log('lily voice: no sound class '..class..': the line plays plain')
            end
            playing:Play(0)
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
                log('lily voice: '..name..' did not play at '..step..(ok and '' or ': '..tostring(secs)))
            end
            return nil
        end
        return secs
    end
    return self
end
return Voice
