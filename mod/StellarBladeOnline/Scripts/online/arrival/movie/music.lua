-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Its mute, its wave look-up and its volume are a copy of online/entry/look/engine.lua's. Its switch from the first
-- wave to the loop is a copy of online/modes/sp/audio/player.lua's.
-- online/arrival/movie/music.lua: the music of the arrival, one track in three parts. Arrival_movie holds the film's
-- two parts and part three's first round. Arrival_loop is part three's round, for as long as it goes on. A skip starts
-- it from its beginning. SB's own music is muted from before the movie's second 0 until part three has ended.
-- What ends part three, once the player has control:
--   1. AFTER s after Lily's introduction was over: a crossfade of CROSS s into SB's music.
--   2. LONGEST s without her introduction: the same.
--   3. ends() names a reason, the realm's connection is lost, or EVE left the map: at once, over CUT s.
--   4. sbo off: at once, with no fade.
-- While talks() says that somebody talks, part three plays at DUCK of its volume: at the full one it was 7 dB louder
-- than Lily's voice (measured in the game, 23 December 2026).
-- Without the pak, its waves or the mute nothing plays and SB's music stays.
-- The mute holds through a Lua reload and a map change. The store holds the component that plays from the mute on until
-- it is lifted. The first tick of the next Lua load then stops that component and lifts the mute.
local Music={
    LENGTH=121.8, -- s of Arrival_movie until the loop takes over. The wave goes on for 0.25 s more, the loop's first.
    FILM=57.8, -- s of Arrival_movie: the film's parts end and part three begins. tools/arrival_audio.py reads both.
    AFTER=30, -- s: rule 1.
    LONGEST=300, -- s from the player's control on: rule 2.
    CROSS=4, -- s: the crossfade of rules 1 and 2.
    CUT=1.5, -- s: the fade of rule 3.
    SKIP=1, -- s: part three's fade in after a skip.
    SWITCH=0.03, -- s: the movie wave's fade under the loop, and the first wave's fade in.
    DUCK=0.18, -- Of its volume (-15 dB) under a talk.
    DIP=0.6, -- s: down to DUCK and back up.
    SCAN=2} -- s between two reads of the game's volume.
Music.MOVIE='/Game/Sound/SBO/Arrival/Music/Arrival_movie.Arrival_movie'
Music.LOOP='/Game/Sound/SBO/Arrival/Music/Arrival_loop.Arrival_loop'
-- o: game (Music.engine's or a fake), store (core/link.lua's store), log(m), now() in s, pak() the pak is installed,
-- intro() Lily's introduction ('on' while it shows, 'over' once this character had it, else nil), joined() the realm's
-- connection stands, talks() a talk or a screen of ours is open, ends() why part three must end at once, or nil.
function Music.new(o)
    local self={}
    local g=o.game
    local swept,said=false,{} -- swept: nothing of an earlier Lua load is left.
    local muted,lift_at=false,nil -- lift_at: the music has ended, the mute goes then.
    local part,at=nil,0 -- 'movie' or 'loop' while it plays; the movie wave's start.
    local playing=nil -- The component, also while it fades out at the end.
    local control,met,over,joined,scan=nil,false,nil,false,0
    local level,goal,drawn=1,1,nil -- The part of its volume it has, the one it goes to, the last frame's time.
    local function once(line) if not said[line] then said[line]=true o.log('music: '..line) end end
    -- What f gives, or nil after an error.
    local function call(what,f,...)
        local ok,r=pcall(f,...)
        if ok then return r end
        once(what..' failed: '..tostring(r))
    end
    local function lift()
        if o.now()<lift_at or not call('lifting the mute',g.lift) then return end -- Asked again at the next tick.
        muted,lift_at,playing=false,nil,nil
        o.store.clear()
        o.log("music: SB's music is back")
    end
    local function finish(fade,why)
        if part then o.log(('music: ends over %g s: %s'):format(fade,why)) end
        if playing then call('fade',g.fade,playing,fade) end
        if fade>0 then call('unmute',g.unmute,fade) end
        part,lift_at=nil,o.now()+fade
        lift()
    end
    local function volume() return (call('volume',g.volume) or 1)*level end
    local function start(path,fade,from)
        local wave=call('wave',g.wave,path)
        local c=wave and call('play',g.play,wave,volume(),fade,from)
        if not c then return false end
        if playing then call('fade',g.fade,playing,fade) end
        playing=c
        o.store.save(c.path)
        return true
    end
    local function fresh()
        control,met,over,joined,scan=nil,false,nil,false,o.now()
        level,goal,drawn=1,1,nil
    end
    local function dip() -- A step towards the goal, by the time since the last frame.
        local now=o.now()
        local step=(now-(drawn or now))*(1-Music.DUCK)/Music.DIP
        drawn=now
        if not part or level==goal or step<=0 then return end
        level=goal<level and math.max(goal,level-step) or math.min(goal,level+step)
        call('volume',g.set_volume,playing,volume())
    end
    local function loop(fade,from)
        if start(Music.LOOP,fade,from) then part='loop' return true end
        finish(0,'its loop does not play')
    end
    -- The movie is due or starts: its wave in memory and SB's music muted. The second call mutes the classes that SB
    -- loaded since.
    function self.prepare()
        if not swept then return end
        if not o.pak() then return once("zSBO_Arrival_P is not installed: no music, SB's stays") end
        if not call('wave',g.wave,Music.MOVIE) then return once(Music.MOVIE.." not found: no music, SB's stays") end
        if part then finish(Music.SKIP,'the movie plays again') end
        lift_at=nil
        muted=true -- Also when the mute fails half way: the tick lifts it.
        o.store.save('-')
        if not call('mute',g.mute) then finish(0,'no mute') end
    end
    -- The movie starts, with this second of it (0 without one).
    function self.play(from)
        if not muted or lift_at then return end
        fresh()
        if not start(Music.MOVIE,Music.SWITCH,from or 0) then return finish(0,'its wave does not play') end
        part,at='movie',o.now()-(from or 0)
        o.log('music: plays')
    end
    -- The movie ends early: part three from its beginning. Already in it, it goes on.
    function self.skip()
        if not muted or lift_at or part=='loop' or part and o.now()-at>=Music.FILM then return end
        fresh()
        if loop(Music.SKIP,0) then o.log('music: part three, the movie ended early') end
    end
    -- Every frame: the volume on its way, the loop takes over from the movie wave, as late into itself as this frame is.
    function self.frame()
        dip()
        if part~='movie' then return end
        local late=o.now()-at-Music.LENGTH
        if late>=0 and loop(Music.SWITCH,late) then o.log(('music: its loop, %.0f ms late'):format(late*1000)) end
    end
    -- Every 250 ms, before the movie's tick, after sbo off too. there: EVE stands in SBO Xion. off: after sbo off.
    -- movie: the movie is due or plays.
    function self.tick(there,off,movie)
        if not swept then
            swept=call('the look for an earlier music',function()
                local left=o.store.load()
                if left and not g.sweep(left) then return false end
                if left then o.store.clear() end
                return true
            end)==true
        end
        if not muted then return end
        if off and (not lift_at or lift_at>o.now()) then return finish(0,'sbo off') end
        if lift_at then return lift() end
        if not there then return finish(Music.CUT,'EVE left the map') end
        if not part then
            if not movie then finish(0,'no movie') end
            return
        end
        local now=o.now()
        if not call('the look at the sound',g.alive,playing) then return finish(0,'its sound is gone') end
        if now-scan>=Music.SCAN then
            scan=now
            call('volume',g.set_volume,playing,volume())
        end
        local on=call('the connection',o.joined)
        joined=joined or on
        if movie then return end
        goal=call('the look for a talk',o.talks) and Music.DUCK or 1
        control=control or now
        local why=joined and not on and 'the connection is lost' or call('the look for an end',o.ends)
        if why then return finish(Music.CUT,why) end
        local intro=call("Lily's introduction",o.intro)
        if intro=='on' then met,over=true,nil
        elseif met and intro=='over' then over=over or now end
        if over and now-over>=Music.AFTER then return finish(Music.CROSS,"Lily's introduction is over") end
        if not over and intro~='on' and now-control>=Music.LONGEST then
            finish(Music.CROSS,"no introduction of Lily's")
        end
    end
    return self
end

-- The calls into the game. unreal: core/unreal.lua, same: core/actors.lua's.
function Music.engine(U,same)
    local E={}
    local NAME='SBO_ArrivalMute' -- The mix's name under the GameInstance: the next Lua load finds it by that.
    local PUBLIC,ROOT_SET=0x1,0x40000000 -- RF_Public, EInternalObjectFlags::RootSet: the audio thread reads the mix.
    local function pc() return assert(U.controller(),'no player controller') end
    local function statics() return U.find('/Script/Engine.Default__GameplayStatics') end
    local function path_of(x) return x:GetFullName():match('^%S+ (.+)$') end
    local function music_class(name)
        local n=tostring(name):upper()
        return n=='BGM' or n:match('^BGM_')~=nil
    end
    -- The GameInstance and our mix under it, nil while this game run has none.
    local function find_mix()
        assert(U.valid(pc():K2_GetPawn()),'no EVE yet') -- Before the walk of FindFirstOf: object_at needs her too.
        local outer=assert(U.valid(FindFirstOf('GameInstance')),'no GameInstance')
        local path=path_of(outer)
        path=path..(path:find(':',1,true) and '.' or ':')..NAME
        local found,known=U.object_at(path,pc())
        assert(known,'no EVE yet')
        return outer,found
    end
    local waves,mix,classes,settings={},nil,{},nil
    -- The asset registry helpers' GetAsset: it finds the wave in memory, else loads it in 1 to 4 ms.
    function E.wave(path)
        local helpers=U.find('/Script/AssetRegistry.Default__AssetRegistryHelpers')
        waves[path]=same(waves[path],path) or U.valid(helpers:GetAsset({ObjectPath=FName(path)}))
        return waves[path]
    end
    -- SetSoundMixClassOverride (exec 0x144761580, build 26123051) takes the volume, the pitch and the fade's seconds.
    -- For a class the mix has already, it puts the new three in its entry and marks that as changed.
    local function volume_of_music(v,fade)
        for _,c in ipairs(classes) do
            if same(c.class,c.path) then statics():SetSoundMixClassOverride(pc(),mix,c.class,v,1.0,fade,false) end
        end
    end
    local pushed=false
    function E.mute()
        if not U.valid(mix) then
            local outer,found=find_mix()
            mix=found or assert(U.valid(StaticConstructObject(U.find('/Script/Engine.SoundMix'),outer,FName(NAME),PUBLIC,
                ROOT_SET)),'no SoundMix')
            mix.Duration=-1 mix.FadeInTime=0 mix.FadeOutTime=0 mix.InitialDelay=0
        end
        classes={}
        for _,sc in ipairs(FindAllOf('SoundClass') or {}) do
            if U.valid(sc) and music_class(sc:GetFName():ToString()) then
                classes[#classes+1]={class=sc,path=path_of(sc)}
            end
        end
        volume_of_music(0.0,0.0)
        if not pushed then statics():PushSoundMixModifier(pc(),mix) end
        pushed=true
        return true
    end
    -- SB's music comes back over fade s. The mix stays on until lift().
    function E.unmute(fade) if pushed then volume_of_music(1.0,fade) end end
    function E.lift()
        if pushed then statics():PopSoundMixModifier(pc(),mix) end
        pushed=false
        return true
    end
    -- What an earlier Lua load of this game run left: the component at path ('-': none played) stopped, the mute
    -- lifted. Without our mix it is another game run's and nothing is touched.
    function E.sweep(path)
        local _,found=find_mix()
        if not found then return true end
        local c=path~='-' and U.object_at(path,pc())
        if c then c:Stop() end
        statics():PopSoundMixModifier(pc(),found)
        return true
    end
    -- A 2D sound of this world: {c, path}.
    function E.play(wave,vol,fade,from)
        local c=assert(U.valid(statics():CreateSound2D(pc(),wave,1,1,0,nil,false,false)),'no audio component')
        c:SetVolumeMultiplier(vol)
        c:FadeIn(fade,1,from,fade>Music.SWITCH and 3 or 0) -- EAudioFaderCurve: 3 Sin (equal power), 0 Linear.
        return {c=c,path=path_of(c)}
    end
    function E.alive(p) return same(p.c,p.path)~=nil end
    function E.fade(p,fade)
        if not E.alive(p) then return end
        if fade>0 then p.c:FadeOut(fade,0,fade>Music.SWITCH and 3 or 0) else p.c:Stop() end
    end
    function E.set_volume(p,vol) if E.alive(p) then p.c:SetVolumeMultiplier(vol) end end
    -- The game's Music slider times its Master slider (SBGameUserSettings), as 0..1.
    local function norm(v)
        v=tonumber(v)
        if not v then return 1 end
        if v>10.01 then v=v/100 elseif v>1.01 then v=v/10 end
        return math.max(0,math.min(1,v))
    end
    function E.volume()
        settings=U.valid(settings) or U.valid(FindFirstOf('SBGameUserSettings'))
        return settings and norm(settings.SoundBGMVolume)*norm(settings.SoundMasterVolume) or 1
    end
    return E
end
return Music
