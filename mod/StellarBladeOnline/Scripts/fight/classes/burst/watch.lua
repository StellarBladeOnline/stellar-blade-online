-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/burst/watch.lua: what the game did with a Burst button of the class. The native part says once when the
-- skill on one started (native/src/fight/classes/burst/burst.h). The game has taken the Burst by then. This starts its
-- effect. The same poll gives the triggers of the passives (passives/list.lua's EVENTS), which go to o.event. This
-- also opens the Burst gauge where the story has not: a closed gauge takes no Burst. The status line is read, so a load
-- or a map change that closes it again is seen too.
local List=require('fight.classes.passives.list')
local Watch={
    OPEN=8000404, -- EffectTable's Eve_ModeOpen_Burst_Eff: UnlockBurstGauge set to 1 until the next load.
    FILL=8000407, -- EffectTable's Eve_ModeOpen_Burst_AddBurstGauge: 2,400 Burst, 3.5 s later.
    AGAIN=2,      -- Seconds at least between two tries to open the gauge.
}
local ZEROS={} -- As many arguments as the export hands back at most.
for i=1,List.LAST do ZEROS[i]=0 end
-- o: native(name) a DLL export, or nil and why; status() the native status text, '\n' first; id(i) the skill on button
-- i, nil for EVE's own (slots.lua's); start(id, i) that skill's effect: true, or false and why; eve() her GUID and her
-- controller, or nil while she cannot use a skill; apply(pc, guid, row); event(name) a passive's trigger; reading()
-- whether the passives need them (both passives/engine.lua's); clock() seconds; log(text).
function Watch.new(o)
    local self={}
    local poll,poll_why=o.native('sbo_tool_burst')
    if type(poll)~='function' then poll=nil end
    if not poll then
        o.log('burst: the Burst buttons stay EVE\'s own: no sbo_tool_burst ('..tostring(poll_why)..')')
    end
    local asked=nil -- When the gauge was last asked to open, nil once it is open.
    local said=nil -- What was last said of it.
    local function ours() return (o.id(1) or o.id(2) or o.id(3) or o.id(4))~=nil end
    -- Whether a start would be seen. Without that no button may be the class's.
    function self.ready()
        local state=o.status():match('\nburst=(%a+)')
        return poll~=nil and state~='fault' and state~='off'
    end
    -- Each frame.
    function self.frame()
        if not (poll and (ours() or o.reading())) then return end
        local i=select('#',poll(table.unpack(ZEROS)))
        if List.EVENTS[i] then return o.event(List.EVENTS[i]) end
        local id=i>0 and o.id(i)
        if not id then return end
        local ok,why=o.start(id,i)
        if not ok then
            o.log(('Burst button %d: %s took its Burst and did not start: %s'):format(i,id,tostring(why)))
        end
    end
    -- One row put on EVE: true, or false and why.
    local function ask(row)
        local read,guid,pc=pcall(o.eve)
        if not (read and guid) then return false,'eve' end
        local ok,e=pcall(o.apply,pc,guid,row)
        return ok,not ok and tostring(e) or nil
    end
    -- Each 250 ms: the gauge.
    function self.tick()
        local open=ours() and o.status():match('\nburst=[^\r\n]* open=(%d)')
        if open=='1' then asked,said=nil,nil end
        if open~='0' or asked and o.clock()-asked<Watch.AGAIN then return end
        local ok,why=ask(Watch.OPEN)
        if why=='eve' then return end
        asked=o.clock()
        local text=ok and 'the gauge is closed: asked the game to open it' or 'the gauge was not opened: '..why
        if text~=said then said=text; o.log('burst: '..text) end
    end
    -- sbo class burst fill.
    function self.fill() return ask(Watch.FILL) end
    -- The native part's line, for sbo class.
    function self.line()
        return not poll and 'no native part' or o.status():match('\n(burst=[^\r\n]*)') or 'no burst line yet'
    end
    return self
end
return Watch
