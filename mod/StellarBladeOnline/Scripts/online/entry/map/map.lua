-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online map (online/entry/map/data.lua): SBO's map with SB's menu studio, where the Online flow shows its list
-- and its creator after the connect. Two things the flow (online/entry/flow.lua) asks before the load:
-- - gate(): the zSBO_Online pak (core/pak_gate.lua), once a Lua load: its .utoc must name SBO_Online and
--   Online_Studio.umap, with its .pak and .ucas beside it.
-- - rows(done): the native part's onlinemap batch (native/src/online/entry/map/map_rows.h: the world, zone and arrival
--   rows), asked through core/enemy.lua's rows with no EVE needed (at the title, whatever the save files: the main
--   ones, the coop ones or the Online shell), then read back by name, ID and patched fields. done(true) once they are
--   in and read back, done(false, why) on a refusal. A shut gate (rows/rows.h's busy, net or unread: SP's or Matrix
--   XIII's title batches may hold it) is asked again RETRY s later, TRIES asks at most. Rows in memory write nothing
--   to a save; they stay for the game run, and a later ask only reads them back.
local Enemy=require('core.enemy')
local PakGate=require('core.pak_gate')
local D=require('online.entry.map.data')
local Map={}
Map.ROWS=Enemy.rows(D.ROWS)
Map.TRIES,Map.RETRY=4,2
local SHUT={busy=true,net=true,unread=true}

-- o: log(m), ask(line) the native request (ok, why), status() the native status text, paks (SB/Content/Paks, or nil)
-- and read (core/link.lua's files.read) for the pak gate.
function Map.new(o)
    local log=o.log
    local e=Enemy.new({log=function(m) log('onlinemap '..m) end,ask=o.ask,status=o.status},
        {word='onlinemap',name='Online map',command='Online',tag='[EN]',rows=Map.ROWS,ids={}})
    local pak,pak_why=nil,nil -- The pak's version (false: none, with why), looked for once a Lua load.
    local want=nil -- The ask under way: {done=, tries=, again=<os.clock when asked again, or nil while it waits>}.
    local self={}
    -- The pak's version, or nil and why there is none.
    function self.gate()
        if pak==nil then
            pak,pak_why=PakGate.find(o.paks,o.read,D.PAK,{D.UMAP})
            pak=pak or false
        end
        return pak or nil,pak_why
    end
    local ask
    -- How one ask ended: a shut gate is asked again while tries are left; anything else goes to done.
    local function ended(w,ok,message)
        if want~=w then return end
        if not ok then
            local s=Enemy.parse(o.status(),'onlinemap')
            if s and s.state=='refused' and SHUT[s.why] and w.tries<Map.TRIES then
                log('onlinemap rows: the gate stayed shut ('..s.line..'): asked again in '..Map.RETRY..' s')
                w.again=os.clock()+Map.RETRY
                return
            end
        end
        want=nil
        log('onlinemap rows: '..(ok and #Map.ROWS..'/'..#Map.ROWS..' in and read back' or 'not in: '..tostring(message)))
        w.done(ok==true,ok and nil or tostring(message))
    end
    function ask(w)
        w.tries,w.again=w.tries+1,nil
        e.rows(function(ok,message) ended(w,ok,message) end,nil,true)
    end
    -- The rows asked (see the top); done(ok, why) follows, at once or from tick(). false when an ask runs already.
    function self.rows(done)
        if want then return false end
        want={done=done,tries=0}
        ask(want)
        return true
    end
    -- Each 250 ms: the ask's wait and read-back, or its next try.
    function self.tick()
        e.tick()
        if want and want.again and os.clock()>=want.again then ask(want) end
    end
    -- sbo off or a closed flow: the wait ends with no done (the rows already in stay for the game run).
    function self.stop()
        want=nil
        e.stop()
    end
    return self
end
return Map
