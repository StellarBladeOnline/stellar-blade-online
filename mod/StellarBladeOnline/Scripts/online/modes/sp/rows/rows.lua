-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Survival Protocol's rows: the native part's batches sp1 to sp7 (native/src/online/modes/sp/sp_rows.h, listed for
-- the read-back in online/modes/sp/rows/list.lua), added by the native part through SB's own row add on the game
-- thread in place of the 14 full tables of SP's old RoguelikeMode_P pak. Asked at the title on the coop save files (core/enemy.lua's
-- title_batch, from online/modes/sp/wiring.lua's 250 ms tick), once a game run. Only while Survival Protocol is
-- installed. The EventSpawnTable rows must be in before a save loads: SB files every EventSpawn row under its zone
-- once, in FSBGameWorld::Init. One batch at a time, in order (each asked once the one before it is in): the native
-- request queue holds 32 lines, which the other title batches share. ready() tells the run whether every batch is in.
-- The aggro order's batch spaggro (aggro_rows.h, listed in rows/aggro.lua) is asked after them. ready() leaves it out:
-- a run or a raid starts without it and SP keeps its older pushes. aggro_ready() tells SP whether it is in.
-- The strains' batch strains (strain_rows.h, rows/strains.lua) is asked next, also after a refused spaggro. ready()
-- leaves it out too: without it the Rushers' frost, the Brutes' rage and the Juggernauts' shield stay off.
-- The arrivals' batch arrive (arrive_rows.h, rows/arrive.lua) follows it, also after a refused strains. ready() leaves
-- it out as well: without it no enemy digs itself out with a show of its own.
local Enemy=require('core.enemy')
local List=require('online.modes.sp.rows.list')
local Aggro=require('online.modes.sp.rows.aggro')
local Strains=require('online.modes.sp.rows.strains')
local Arrive=require('online.modes.sp.rows.arrive')
local Rows={}
Rows.LIST=List
Rows.AGGRO=Aggro
Rows.STRAINS=Strains
Rows.ARRIVE=Arrive

-- o: log(m), status() the native status text, ask(line) its request (ok, message), installed() true while Survival
-- Protocol is installed (economy.installed).
function Rows.new(o)
    local self={}
    local function batch(b)
        local e=Enemy.new({log=function(m) o.log(b.word..' '..m) end,ask=o.ask,status=o.status},
            {word=b.word,name='Survival Protocol '..b.word,command='sbo sp',tag='[SP]',rows=Enemy.rows(b.rows),ids={}})
        local title,stop=e.title_batch(function()
            if o.installed() then return 'the coop save files and Survival Protocol installed' end
        end,'the next visit of the title')
        return {word=b.word,count=#b.rows,e=e,title=title,stop=stop}
    end
    local batches={}
    for i,b in ipairs(List) do batches[i]=batch(b) end
    local aggro,aggro_in=batch(Aggro),false
    local strains,strains_in=batch(Strains),false
    local arrive,arrive_in=batch(Arrive),false
    -- A batch's line, parsed: in when it reads rows with every row added.
    local function line(b) return Enemy.parse(o.status(),b.word) end
    local function is_in(b)
        local s=line(b)
        return s~=nil and s.state=='rows' and s.added==b.count..'/'..b.count
    end
    local function settled(b)
        local s=line(b)
        return s~=nil and (s.state=='rows' or s.state=='refused')
    end
    -- title(at_title, coop): at each 250 ms pass. The first batch not in yet goes on with its title flow.
    function self.title(at_title,coop)
        for _,b in ipairs(batches) do
            if not is_in(b) then return b.title(at_title,coop) end
        end
        aggro.title(at_title,coop)
        if not settled(aggro) then return end
        strains.title(at_title,coop)
        if settled(strains) then arrive.title(at_title,coop) end
    end
    -- Each 250 ms pass: the waits and read-backs.
    function self.tick()
        for _,b in ipairs(batches) do b.e.tick() end
        aggro.e.tick()
        aggro_in=aggro_in or is_in(aggro)
        strains.e.tick()
        strains_in=strains_in or is_in(strains)
        arrive.e.tick()
        arrive_in=arrive_in or is_in(arrive)
    end
    -- sbo off: the title's waits end (the rows already in stay for the game run).
    function self.stop()
        for _,b in ipairs(batches) do b.stop(); b.e.stop() end
        aggro.stop(); aggro.e.stop()
        strains.stop(); strains.e.stop()
        arrive.stop(); arrive.e.stop()
    end
    -- true when every batch of the list is in; else false and the first batch's line that is not (or 'no <word> line').
    function self.ready()
        for _,b in ipairs(batches) do
            if not is_in(b) then
                local s=line(b)
                return false,s and s.line or 'no '..b.word..' line'
            end
        end
        return true
    end
    -- true once a tick saw the aggro order's rows in (they stay for the game run). SP asks for each enemy, outside the
    -- 250 ms pass, where a status read is a file read.
    function self.aggro_ready() return aggro_in end
    -- The same for the strains' rows.
    function self.strains_ready() return strains_in end
    -- And for the arrivals'.
    function self.arrive_ready() return arrive_in end
    return self
end
return Rows
