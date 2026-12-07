-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online flow's title stage: SB's own loading screen with our two lines, across the connect and the loads to the
-- Online map and to SBO Xion. online/entry/title/engine.lua makes the game calls; native/src/online/entry/title.h holds
-- the native part (sbo_title_loading_*). Every log line starts with "title:" under the [EN] tag.
-- loading.show(line1, line2): SB's black (LoadingScreenFadeAuto, tag Load, HOLD s at most, FADE s fades), its game tips
-- stopped (sbo_title_loading_quiet), line1 over line2 on its TextBlock_Tip (line2 in SB's Test_Gray rich style). The
-- lines go on again at each tick until a widget took them (SB makes the widget at its next UI tick).
-- loading.hide(): the tips given back, SB's own end fade at its next tick (sbo_title_loading_lift).
local Title={}
Title.HOLD=120 -- s SB keeps the black at most: SB ends it by itself if nothing lifts it.
Title.FADE=0.5 -- online.entry's copy of online/lobby/arrival.lua's Arrival.FADE, SB's own black fade length.
Title.ANSWERS={'on','entering','busy','missing','off','leaving','wait','idle'} -- native/src/online/entry/title.h.
-- The two lines in TextBlock_Tip's rich text: line2 in Default_TextStyleSet's Test_Gray row.
function Title.text(line1,line2)
    if not line2 or line2=='' then return line1 end
    return line1..'\n<Test_Gray>'..line2..'</>'
end
-- o: game (online/entry/title/engine.lua), native(name) (package.loadlib's answers; nil without the native part),
-- log(line).
function Title.new(o)
    local G,log=o.game,o.log
    local self={loading={}}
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
    function self.tick()
        if text and shown then
            local set,n=pcall(G.tip,text)
            if set and n>0 then text=nil end
        end
    end
    -- sbo off: the black lifted.
    function self.stop() self.loading.hide() end
    return self
end
return Title
