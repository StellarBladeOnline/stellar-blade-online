-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/rows/live.lua: the numbers of the steps bought (progress/steps.lua) in our live table rows, as FindRow
-- gives them, on the game thread. The game reads a row when an effect starts, so a change counts from the next use.
-- No row is kept between passes. burst/slots.lua and looks/shows.lua write their fields with row, name and number too.
local U=require('core.unreal')
local Steps=require('fight.classes.progress.steps')
local Live={
    MOST=20, -- Rows looked up in one pass.
    AGAIN=2, -- Seconds until a row that failed is tried again.
}
local TABLES={} -- By row: its table. No step changes a field of a CharacterTable row, which shares an effect's name.
local NAMES={}  -- By ID: the row.
for _,r in ipairs(require('fight.classes.rows.list').ROWS) do
    if r[1]~='CharacterTable' then TABLES[r[2]]=r[1] end
    NAMES[r[3]]=r[2]
end
-- The live row key of the table t. Raises without one.
function Live.row(t,key)
    return assert(U.value_of(U.find('/Game/Local/Data/'..t..'.'..t):FindRow(key)),'no '..t..' row '..key)
end
-- A row of ours by its name alone.
function Live.ours(name) return Live.row(TABLES[name],name) end
-- Names are compared in any case: the game keeps the case it saw first.
function Live.reads(row,field,name) return U.text(row[field]):lower()==name:lower() end
-- Writes an FName field unless it reads that name already. Raises when it does not hold.
function Live.name(row,field,value)
    if Live.reads(row,field,value) then return end
    row[field]=FName(value,1)
    assert(Live.reads(row,field,value),field..' reads '..tostring(U.text(row[field])))
end
-- Writes a float field unless it holds the number already. The game keeps it in 4 bytes, so 0.14 reads back as
-- another number. Raises when it does not hold.
function Live.number(row,field,value)
    value=string.unpack('f',string.pack('f',value))
    if row[field]==value then return end
    row[field]=value
    assert(row[field]==value,field..' reads '..tostring(row[field]))
end
-- Writes a bool field unless it holds the value already. Raises when it does not hold.
function Live.flag(row,field,value)
    if row[field]==value then return end
    row[field]=value
    assert(row[field]==value,field..' reads '..tostring(row[field]))
end
-- The value of an effect row of ours by its ID, for the passives (passives/).
function Live.value(id,value) Live.number(Live.ours(NAMES[id]),'CalculationValue',value) end
-- o: ready() whether our rows are in; clock() in seconds; log(text).
function Live.new(o)
    local self={}
    local holds={} -- By row and field: the number last written or read there.
    local done=nil -- The list that stands in the rows in full.
    local again,said={},{} -- By row: when a failed one is tried again, and its last reason, logged once.
    -- Each 250 ms pass. list: {{skill, its steps}, ...}, the steps with their variant (progress/steps.lua).
    function self.tick(list)
        if not o.ready() then return end
        local key={}
        for i,s in ipairs(list) do key[i]=s[1]..'='..table.concat(s[2],'.')..(s[2].variant and '+' or '') end
        key=table.concat(key,' ')
        if key==done then return end
        local rows,order={},{}
        for _,s in ipairs(list) do
            for _,e in ipairs(Steps.rows(s[1],s[2])) do
                local row,field,value=e[1],e[2],e[3]
                if holds[row..'.'..field]~=value then
                    if not rows[row] then rows[row],order[#order+1]={},row end
                    rows[row][field]=value
                end
            end
        end
        local now,looked,whole=o.clock(),0,true
        for _,name in ipairs(order) do
            if looked==Live.MOST or now<(again[name] or now) then whole=false
            else
                looked=looked+1
                local ok,why=pcall(function()
                    local row=Live.ours(name)
                    for field,value in pairs(rows[name]) do
                        Live.number(row,field,value)
                        holds[name..'.'..field]=value
                    end
                end)
                why=not ok and tostring(why) or nil
                if why and why~=said[name] then o.log('steps not written to '..name..': '..why) end
                said[name],again[name]=why,why and now+Live.AGAIN
                whole=whole and ok
            end
        end
        done=whole and key or nil
    end
    return self
end
return Live
