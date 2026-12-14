-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world.raids' copy of fight.classes' ask and read-back of its rows (fight/classes/rows/rows.lua).
-- world/raids/zones/gap_rows.lua: the gap rule's EffectTable rows (gap.lua names them by ID) as
-- native/src/world/raids/gap_rows.h writes them. tests/lua/world/raids/zones/gap_rows_test.lua checks that both say the
-- same. They are asked at the title on the coop save files (core/enemy.lua's title_batch, from main/pass.lua) and read
-- back. They stay for the game run. A Lua reload reads them back again. ready() says whether the gap rule may use them:
-- a row that reads back other than written could do anything to EVE, so all of them are refused then.
-- SP's raid lines are no condition: the raid zones run without them.
-- The ask waits for its turn: the other title batches asked in the same pass fill the request queue (core/link.lua),
-- which drops its oldest line when one more comes.
local Enemy=require('core.enemy')
local Rows={}
-- Each check {field, kind, value, changed} (core/enemy.lua's kinds). Every one is a patch of the header.
local function row(name,id,checks)
    checks[#checks+1]={'LifeTime','f',4}
    for _,c in ipairs(checks) do c[4]=true end
    return {'EffectTable','SBORaid_'..name,id,checks}
end
local function take(name,id,percent)
    return row(name,id,{{'Flag','n','SBO_RaidGapTake'},{'StatType','e',71},{'StatCalculationType','e',7},
        {'CalculationValue','f',percent}})
end
local function melee(name,id,rate)
    return row(name,id,{{'Flag','n','SBO_RaidGapMelee'},{'CalculationValue','f',rate}})
end
local function range(name,id,rate)
    return row(name,id,{{'Flag','n','SBO_RaidGapRange'},{'StatType','e',31},{'CalculationValue','f',rate}})
end
Rows.LIST={take('Take1',9103001,-50),melee('Melee1',9103002,-0.25),range('Range1',9103003,-0.25),
    take('Take2',9103004,-500),melee('Melee2',9103005,-0.5),range('Range2',9103006,-0.5)}
Rows.ROWS=Enemy.rows(Rows.LIST)
-- rows/rows.h's refusals of a gate that stayed shut (busy, net, unread): the title asks again, so nothing is decided.
local SHUT={busy=true,net=true,unread=true}
local TURN=5 -- s at the title after which the rows are asked without their turn.

-- o: log, status() the native status text, ask(line) its request (ok, message), turn() true once the batch asked just
-- before this one is in, so its place in the request queue is free.
function Rows.new(o)
    local log,status=o.log,o.status
    local e=Enemy.new({log=log,ask=o.ask,status=status},
        {word='raidgap',name='raid gap',command='sbo raid',tag='[RAID]',rows=Rows.ROWS,ids={}})
    local verdict=nil -- true: the rows in; false: refused, faulted or read back wrong; nil: undecided.
    local asking=false
    local judge
    local function from_line()
        local s=Enemy.parse(status(),'raidgap')
        if not s then return end
        if s.state=='rows' then e.rows(judge,nil,true) -- An earlier Lua load's: only the read-back is left.
        elseif s.state=='fault' or s.state=='refused' and not SHUT[s.why] then
            if verdict~=false then log('raid gap: rows refused ('..s.line..'): no gap rule this game run') end
            verdict=false
        end
    end
    -- How a read-back or an ask ended.
    function judge(fine)
        asking=false
        if fine then verdict=true return end
        local s=Enemy.parse(status(),'raidgap')
        if s and s.state=='rows' then
            verdict=false
            log('raid gap: rows read back other than written: no gap rule this game run')
        else from_line() end
    end
    local title,title_stop=e.title_batch(function()
        asking=true
        return 'the coop save files'
    end,'the next visit of the title',judge)
    local self={}
    -- title(at_title, coop): at each 250 ms pass while the title shows (main/pass.lua).
    local since=nil -- When the title first showed, on this visit.
    function self.title(at_title,coop)
        since=at_title and coop and (since or os.clock()) or nil
        if since and not o.turn() and os.clock()-since<TURN then return end
        title(at_title,coop)
    end
    -- Each 250 ms pass: the title's wait and read-back. After sbo off (off true) that wait ends once. The rows
    -- already in stay for the game run.
    local stopped=false
    function self.tick(off)
        if off then
            if not stopped then
                title_stop()
                e.stop()
                asking=false
            end
            stopped=true
            return
        end
        stopped=false
        e.tick()
        if verdict==nil and not asking then from_line() end
    end
    -- Whether the rows are in this game run (an earlier Lua load's included) and read back as written.
    function self.ready() return verdict==true end
    return self
end
return Rows
