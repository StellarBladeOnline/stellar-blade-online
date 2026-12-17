-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/notices/board.lua: the SBO staff's announcements from two sources merged by id. The relay's list is
-- online.mmo's realm_announcements (the status file's ann= line); the http list is the last good answer to
-- GET /v1/announcements. Both carry only live ones: an id that leaves a source's list has ended, for good this Lua
-- load. An announcement is live while it is known, not ended and now_ms < to. from is kept, not read: the PC clock may
-- lag the server's.
local Board={MAX_TEXT=200,LEVELS={info=true,warn=true,urgent=true}}
local MAX_ID=4294967295 -- The wire's id is a u32.

local function int(v) return type(v)=='number' and math.tointeger(v) or nil end
-- A record as kept, or nil and why it is skipped.
local function valid(r)
    if type(r)~='table' then return nil,'not a record' end
    local id=int(r.id)
    if not id or id<1 or id>MAX_ID then return nil,'id out of range' end
    if not Board.LEVELS[r.level] then return nil,'unknown level' end
    if type(r.text)~='string' or #r.text<1 or #r.text>Board.MAX_TEXT then
        return nil,'text not 1 to '..Board.MAX_TEXT..' bytes'
    end
    local from,to=int(r.from),int(r.to)
    if not from or not to then return nil,'from or to not an integer' end
    return {id=id,level=r.level,text=(r.text:gsub('[\0-\31\127]','?')),from=from,to=to}
end

-- o: log(line).
function Board.new(o)
    local self={}
    local known={} -- id -> the record last taken.
    local ended={} -- id -> true: it left a source's list.
    local done={} -- id -> true: shown to the end.
    local listed={} -- source -> {id -> true}: its last list.
    local said={} -- Log lines said once.

    -- A source's list ('relay' or 'http'); nil: that source was not read, nothing changes.
    function self.set(source,list)
        if type(list)~='table' then return end
        local now={}
        for _,r in ipairs(list) do
            local rec,why=valid(r)
            if rec then
                known[rec.id],now[rec.id]=rec,true
            else
                local line='announcement '..tostring(type(r)=='table' and r.id or '?')..' from '..source..' skipped: '
                    ..why
                if not said[line] then said[line]=true o.log(line) end
            end
        end
        for id in pairs(listed[source] or {}) do if not now[id] then ended[id]=true end end
        listed[source]=now
    end
    function self.live(id,now_ms) return known[id]~=nil and not ended[id] and now_ms<known[id].to end
    -- The live record not shown to the end with the lowest id, or nil.
    function self.next(now_ms)
        local best=nil
        for id,r in pairs(known) do
            if not done[id] and self.live(id,now_ms) and (not best or id<best.id) then best=r end
        end
        return best
    end
    function self.done(id) done[id]=true end
    -- How many are live, how many were shown to the end.
    function self.counts(now_ms)
        local live,shown=0,0
        for id in pairs(known) do if self.live(id,now_ms) then live=live+1 end end
        for _ in pairs(done) do shown=shown+1 end
        return live,shown
    end
    return self
end
return Board
