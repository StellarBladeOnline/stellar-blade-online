-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/rows/rows.lua: the class tools' table rows (list.lua, the native part's classes batch) asked at the
-- title on the coop save files (core/enemy.lua's title_batch, from main/pass.lua) and read back. They stay for the
-- game run. A Lua reload reads them back again. ready() says whether a tool may use them: a row that reads back other
-- than written could change what a tool does, so all of them are refused then.
local Enemy=require('core.enemy')
local Rows={}
Rows.ROWS=Enemy.rows(require('fight.classes.rows.list').ROWS)
-- rows/rows.h's refusals of a gate that stayed shut (busy, net, unread): the title asks again, so nothing is decided.
local SHUT={busy=true,net=true,unread=true}

-- o: log, status() the native status text, ask(line) its request (ok, message).
function Rows.new(o)
    local log,status=o.log,o.status
    local e=Enemy.new({log=log,ask=o.ask,status=status},
        {word='classes',name='class tool',command='sbo class',tag='[CL]',rows=Rows.ROWS,ids={}})
    local verdict=nil -- true: the rows in; false: refused, faulted or read back wrong; nil: undecided.
    local asking=false
    local judge
    local function from_line()
        local s=Enemy.parse(status(),'classes')
        if not s then return end
        if s.state=='rows' then e.rows(judge,nil,true) -- An earlier Lua load's: only the read-back is left.
        elseif s.state=='fault' or s.state=='refused' and not SHUT[s.why] then
            if verdict~=false then log('class tools: rows refused ('..s.line..'): no tool this game run') end
            verdict=false
        end
    end
    -- How a read-back or an ask ended.
    function judge(fine)
        asking=false
        if fine then verdict=true return end
        local s=Enemy.parse(status(),'classes')
        if s and s.state=='rows' then
            verdict=false
            log('class tools: rows read back other than written: no tool this game run')
        else from_line() end
    end
    local title,title_stop=e.title_batch(function()
        asking=true
        return 'the coop save files'
    end,'the next visit of the title',judge)
    local self={}
    -- title(at_title, coop): at each 250 ms pass while the title shows (main/pass.lua).
    self.title=title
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
