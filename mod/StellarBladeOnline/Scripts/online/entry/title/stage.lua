-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online flow's title stage: SB's own loading screen with our two lines. SB's menu stage on the title map for the
-- character creator. online/entry/title/engine.lua makes the game calls; native/src/online/entry/title.h holds
-- the native part (sbo_title_*). Every log line starts with "title:" under the [EN] tag.
-- loading.show(line1, line2): SB's black (LoadingScreenFadeAuto, tag Load, HOLD s at most, FADE s fades), its game tips
-- stopped (sbo_title_loading_quiet), line1 over line2 on its TextBlock_Tip (line2 in SB's Test_Gray rich style). The
-- lines go on again at each tick until a widget took them (SB makes the widget at its next UI tick).
-- loading.hide(): the tips given back, SB's own end fade at its next tick (sbo_title_loading_lift).
-- stage.load(): SB's async load of the stage class and of its light setting (LoadAsset), once; its time and the
-- process memory before and after it in the log (sbo_title_memory). stage.ready(): both loaded through and still in
-- memory (asked again once freed).
-- stage.open_creator(slot, first_time, done): the stage spawned at AT with its light volume, the title's widgets
-- collapsed, then the characters module's creator (M.character_title) opened on it through the native title stage.
-- done(result or nil) gets the creator's result. The creator then leaves the stage. Once the native part answers idle
-- the stage and its volume go and the title's widgets come back (also after stage.close(); at sbo off once the native
-- part holds the stage no more).
-- Leaving the title drops it all: the actors went with the map.
-- menu(hide): the title menu's widgets (online/entry/title/engine.lua's hide_menu) collapsed while the flow's list
-- shows, given back when it goes and at sbo off.
-- While the creator is open, each KEEP s, the title's widgets SB shows again are collapsed again (said once per class
-- and open): WB_Lobby_Background_C is a full-screen black (Border_Background, 000000). PROBE s after the open, one set
-- of probe lines names what the player sees (the creator's black on the title, 2026-12-06): the widgets in the
-- viewport, the view, the world, the stage's lights, SB's global lighting collection, then the camera fades and the
-- world settings' env state (sbo_title_fade, in the worker's next line).
local Title={}
Title.STUDIO='/Game/GameDesign/Level/Studio/BP_Studio_GameMenu.BP_Studio_GameMenu_C'
Title.ENV='/Game/Art/BG/Common/LightingPreset/UIStudio_NEW_ENV.UIStudio_NEW_ENV'
Title.AT={X=0,Y=0,Z=0} -- The title map /Game/Lobby/Lobby holds only a PlayerStart at the origin: nothing to hide.
-- AbyssLab_P's light volume beside its stage (its brush location less the studio root; scale, Priority, VolumeRadius).
Title.ENV_AT={X=-2.6,Y=-4.4,Z=245.1}
Title.ENV_SCALE,Title.ENV_PRIORITY,Title.ENV_RADIUS=15.7,1000,5000
Title.HOLD=120 -- s SB keeps the black at most: SB ends it by itself if nothing lifts it.
Title.FADE=0.5 -- online.entry's copy of online/lobby/arrival.lua's Arrival.FADE, SB's own black fade length.
Title.WAIT=60 -- s after which a load not in is said once.
Title.UUID=0x5B0717 -- The latent action's UUID for LoadAsset.
Title.KEEP=0.5 -- s between two looks for a title widget SB showed again.
Title.PROBE=2 -- s after the open: past the studio's own 1 s fade from black.
-- One probe step a creator open, in this order, then again from the first (the creator's black on the title,
-- 2026-12-07): the open's number and its step in the log, the step undone at the close. back: the camera pulled
-- BACK cm behind and UP cm above its place; meshes: the stage's shown static meshes hidden; exposure: the camera's
-- exposure held at 1 with a bias of BIAS; lamp: a movable point light of our own LAMP cm in front of the camera;
-- env: SB's forced light setting (UIStudio_NEW_ENV) on the scene.
Title.STEPS={'none','back','meshes','exposure','lamp','env'}
Title.BACK,Title.UP,Title.BIAS,Title.LAMP=800,200,3,300
Title.LAMP_INTENSITY,Title.LAMP_RADIUS=50000,3000
Title.ANSWERS={'on','entering','busy','missing','off','leaving','wait','idle'} -- native/src/online/entry/title.h.
-- The two lines in TextBlock_Tip's rich text: line2 in Default_TextStyleSet's Test_Gray row.
function Title.text(line1,line2)
    if not line2 or line2=='' then return line1 end
    return line1..'\n<Test_Gray>'..line2..'</>'
end
-- o: game (online/entry/title/engine.lua), native(name) (package.loadlib's answers; nil without the native part),
-- creator() (M.character_title or nil), title() (the title shown), log(line), clock() (s).
function Title.new(o)
    local G,log,clock=o.game,o.log,o.clock or os.clock
    local self={loading={},stage={}}
    local exports,said={},{}
    -- The native answer word, or nil and why. A missing export is logged once.
    local function ask(which)
        local name='sbo_title_'..which
        if exports[name]==nil then
            local f,why
            if o.native then f,why=o.native(name) end
            exports[name]=type(f)=='function' and f or false
            if not exports[name] and not said[name] then
                said[name]=true
                log('title: the native part has no '..name..' ('..tostring(why)..')')
            end
        end
        if not exports[name] then return nil,'the native part has no '..name end
        local n=select('#',exports[name](0,0,0,0,0,0,0,0))
        return Title.ANSWERS[n],Title.ANSWERS[n]==nil and name..' answered '..n or nil
    end
    local text=nil -- The lines waiting for a widget.
    local shown=false
    function self.loading.show(line1,line2)
        local ok,up=pcall(G.black,Title.HOLD,Title.FADE)
        if not ok then return false,'SB made no loading screen: '..tostring(up) end
        if up==false then return false,'SB made no loading screen (no UI manager)' end
        shown,text=true,Title.text(line1,line2)
        local q=ask('loading_quiet')
        if q~='on' then log('title: game tips not stopped ('..tostring(q)..')') end
        local set,n=pcall(G.tip,text)
        if set and n>0 then text=nil end
        log('title: loading screen up: '..line1)
        return true
    end
    function self.loading.hide()
        text=nil
        if not shown then return true end
        shown=false
        local a,why=ask('loading_lift')
        log('title: loading screen lifted ('..tostring(a or why)..')')
        return a=='on' or a=='idle',why
    end
    -- The package load: nil not asked, 'loading', 'ready'.
    local load,load_at,late_said=nil,nil,false
    local function memory(what)
        local a=ask('memory')
        log('title: '..what..(a=='on' and ' (memory read in the next "title stage: memory read" line)' or ''))
    end
    function self.stage.load()
        if load then return true,load end
        if G.loaded(Title.STUDIO) and G.loaded(Title.ENV) then
            load='ready'
            log('title: the stage package was already in memory')
            return true,load
        end
        memory('stage package asked')
        local ok,why=pcall(function()
            G.load_async(Title.STUDIO,Title.UUID)
            G.load_async(Title.ENV,Title.UUID+1)
        end)
        if not ok then
            log('title: stage package not asked: '..tostring(why))
            return false,tostring(why)
        end
        load,load_at,late_said='loading',clock(),false
        return true,load
    end
    -- Read live: nothing holds the two objects once the load is done, so the collector may free them. Freed: asked
    -- again.
    function self.stage.ready()
        if load~='ready' then return false end
        if G.loaded(Title.STUDIO) and G.loaded(Title.ENV) then return true end
        load=nil
        log('title: the stage package was freed: asked again')
        self.stage.load()
        return false
    end
    -- The stage on the title: its actors, the widgets kept collapsed, the creator's open.
    local studio,env,lobby,opened,leaving=nil,nil,nil,false,false
    local opened_at,kept_at,probed,held=0,0,false,{} -- The open's clock, the last look, its probes, the classes said.
    local opens,undo=0,nil -- The creator opens this Lua load; the running step's undo.
    -- The step of this open, after the probes; its undo kept for the close.
    local function step()
        local name=Title.STEPS[(opens-1)%#Title.STEPS+1]
        local ok,said=pcall(function()
            if name=='back' then
                local v,at=G.view()
                G.place(v,{X=at.X-Title.BACK,Y=at.Y,Z=at.Z+Title.UP})
                undo=function() G.place(v,at) end
                return ('camera moved from %.0f %.0f %.0f to %.0f %.0f %.0f'):format(at.X,at.Y,at.Z,at.X-Title.BACK,at.Y,
                    at.Z+Title.UP)
            elseif name=='meshes' then
                local hid=G.hide_meshes(studio.a)
                undo=function() G.unhide(hid) end
                return #hid..' meshes hidden'
            elseif name=='exposure' then
                local line=G.exposure(true,Title.BIAS)
                undo=function() G.exposure(false,0) end
                return 'camera exposure held: '..line
            elseif name=='lamp' then
                local _,at=G.view()
                local a,full=G.lamp({X=at.X+Title.LAMP,Y=at.Y,Z=at.Z},Title.LAMP_INTENSITY,Title.LAMP_RADIUS)
                undo=function() G.destroy(a,full) end
                return ('own point light at %.0f %.0f %.0f'):format(at.X+Title.LAMP,at.Y,at.Z)
            elseif name=='env' then
                G.apply_env(G.loaded(Title.ENV))
                undo=function() G.unapply_env() end
                return 'SB light setting applied'
            end
            return 'nothing changed'
        end)
        log(('title: probe step %d (%s): %s'):format(opens,name,ok and said or 'failed: '..tostring(said)))
    end
    local function probe()
        probed=true
        for _,p in ipairs({{'widgets',G.probe_widgets},{'view',G.probe_view},{'world',G.probe_world},
            {'stage',function() return G.probe_studio(studio.a) end},{'light',G.probe_light}}) do
            local ok,line=pcall(p[2])
            log('title: probe '..p[1]..': '..(ok and line or 'not read: '..tostring(line)))
        end
        local a,why=ask('fade')
        log('title: probe fade: '..(a=='on' and 'read in the next "title stage: fade read" line' or tostring(a or why)))
        step()
    end
    local function keep()
        kept_at=clock()
        local ok,again=pcall(G.hold_lobby,lobby)
        if not ok then
            if not held.failed then log('title: title widgets not held: '..tostring(again)) end
            held.failed=true
            return
        end
        for _,class in ipairs(again) do
            if not held[class] then log('title: SB showed '..class..' again: collapsed again') end
            held[class]=true
        end
    end
    local function drop(why)
        if undo then
            local ok,err=pcall(undo)
            undo=nil
            log('title: probe step undone'..(ok and '' or ': '..tostring(err)))
        end
        if studio then pcall(G.destroy,studio.a,studio.full) end
        if env then pcall(G.destroy,env.a,env.full) end
        if lobby then pcall(G.show_lobby,lobby) end
        studio,env,lobby,opened,leaving=nil,nil,nil,false,false
        local c=o.creator()
        if c and c.release then pcall(c.release) end
        log('title: stage removed ('..why..')')
    end
    local function spawn()
        if studio then return end
        local a,full=G.spawn(G.loaded(Title.STUDIO),Title.AT)
        studio={a=a,full=full}
        local at={X=Title.AT.X+Title.ENV_AT.X,Y=Title.AT.Y+Title.ENV_AT.Y,Z=Title.AT.Z+Title.ENV_AT.Z}
        local ok,ea,efull=pcall(G.env,G.loaded(Title.ENV),at,Title.ENV_SCALE,Title.ENV_PRIORITY,Title.ENV_RADIUS)
        if ok then env={a=ea,full=efull} else log('title: no light volume: '..tostring(ea)) end
        memory('stage spawned')
    end
    function self.stage.open_creator(slot,first_time,done)
        if not o.title() then return false,'the title is not shown' end
        if not self.stage.ready() then return false,'the stage package is not loaded yet' end
        if opened or leaving then return false,'the creator is open' end
        local c=o.creator()
        if not (c and c.open) then return false,'the characters module is off' end
        local ok,why=pcall(spawn)
        if not ok then
            drop('spawn failed')
            return false,'the stage could not be spawned: '..tostring(why)
        end
        if not lobby then
            local hid,kept=pcall(G.hide_lobby)
            lobby=hid and kept or {}
            local names={}
            for _,k in ipairs(lobby) do names[#names+1]=tostring(k.full):match('^%S+')..' '..tostring(k.vis) end
            local list=hid and #lobby..' ('..table.concat(names,', ')..')' or tostring(kept)
            log('title: title widgets hidden: '..list)
        end
        opened_at,kept_at,probed,held=clock(),clock(),false,{}
        opens=opens+1
        local opened_ok,line=c.open({slot=slot,first_time=first_time,
            ask=function(which) return ask('studio_'..which) end,
            done=function(result)
                opened,leaving=false,true
                log('title: creator closed ('..(result and 'created '..tostring(result.id) or 'nothing')..')')
                if done then done(result) end
            end})
        if not opened_ok then
            drop('creator refused')
            return false,line or 'the characters module is off'
        end
        opened=true
        log('title: creator open on slot '..tostring(slot)..(first_time and ' (first time)' or ''))
        return true
    end
    function self.stage.close()
        local c=o.creator()
        if opened and c and c.close then c.close() end
        if studio and not opened then leaving=true end
        return true
    end
    -- The title menu collapsed while the flow's list shows (hide true) and given back (false). One line each.
    local menu=nil
    function self.menu(hide)
        if hide and not menu and o.title() then
            local ok,kept=pcall(G.hide_menu)
            menu=ok and kept or {}
            log('title: title menu hidden ('..(ok and #menu..' widgets' or tostring(kept))..')')
        elseif not hide and menu then
            pcall(G.show_lobby,menu)
            menu=nil
            log('title: title menu back')
        end
    end
    function self.tick()
        if menu and not o.title() then menu=nil end -- The widgets went with the map.
        if load=='loading' then
            if G.loaded(Title.STUDIO) and G.loaded(Title.ENV) then
                load='ready'
                log(('title: stage package loaded in %.1f s'):format(clock()-load_at))
                memory('stage package loaded')
            elseif not late_said and clock()-load_at>Title.WAIT then
                late_said=true
                log(('title: stage package not in after %d s'):format(Title.WAIT))
            end
        end
        if text and shown then
            local set,n=pcall(G.tip,text)
            if set and n>0 then text=nil end
        end
        if not (studio or lobby) then return end
        if not o.title() then
            local c=o.creator()
            if opened and c and c.close then pcall(c.close) end
            studio,env,lobby=nil,nil,nil -- The actors and widgets went with the map.
            drop('the title was left')
            return
        end
        if opened and lobby and clock()-kept_at>=Title.KEEP then keep() end
        if opened and studio and not probed and clock()-opened_at>=Title.PROBE then probe() end
        if leaving then
            local a=ask('studio_state')
            if a=='idle' or a=='missing' or a=='off' or a==nil then drop('creator left') end
        end
    end
    -- sbo off: the creator closed, the black lifted, the title's widgets and menu given back. The stage goes at once
    -- only when the native part holds it no more. Else it stays: sbo_tick's title pass sends SB's exit after sbo off.
    -- SB's finalizer (0x1424c6880, at the studio's next Tick) then ends the exit's black, gives the view back and puts
    -- the world flags back. A destroyed studio skips all of it. The tick after the next coop on (or the title left)
    -- drops it; until then the title's movie covers it.
    function self.stop()
        local c=o.creator()
        if opened and c and c.close then pcall(c.close) end
        self.loading.hide()
        self.menu(false)
        if not (studio or lobby) then return end
        local a=studio and ask('studio_state')
        if studio and not (a=='idle' or a=='missing' or a=='off' or a==nil) then
            if lobby then pcall(G.show_lobby,lobby) end
            lobby,opened,leaving=nil,false,true
            log('title: stage kept until SB\'s exit ran ('..a..')')
            return
        end
        drop('sbo off')
    end
    return self
end
return Title
