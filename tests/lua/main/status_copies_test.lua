-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- A read of one line of the status text makes no copy of the text. On the Online save each frame asks for the save's
-- line several times. A copy of 6 KB each time made 4 MB of garbage a second, and the Lua GC stopped the picture for
-- 110 to 140 ms every few seconds (in game, 23 December 2026). Measured in KB of new memory with the GC stopped.
dofile('tests/lua/main/fixture.lua')
local Enemy=require('core.enemy')
local Bosses=require('fight.bosses.enemy')
local FILL=('member=1 0 0 nobody\n'):rep(300) -- 6 KB, as the status text is in game.
local function grown(f)
    collectgarbage('collect'); collectgarbage('stop')
    local was=collectgarbage('count')
    for _=1,1000 do f() end
    local kb=collectgarbage('count')-was
    collectgarbage('restart')
    return kb
end
for name,E in pairs({core=Enemy,bosses=Bosses}) do
    -- The line first in the text, last and not there.
    for _,text in ipairs({'lion=rows asks=2\n'..FILL,FILL..'lion=rows asks=2\n'}) do
        assert(E.parse(text,'lion').asks==2,name)
        local kb=grown(function() return E.parse(text,'lion') end)
        assert(kb<2000,name..': 1000 reads of a batch line made '..math.floor(kb)..' KB')
    end
    assert(E.parse('xlion=rows asks=2\n'..FILL,'lion')==nil,'Only from the start of its own line')
    assert(E.parse(FILL,'lion')==nil)
end
-- main/base.lua's M.slot_line and M.online, on their own.
local M={print=function() end,log=function() end,link={status=function() return status_text end},
    settings={},entry_flow={is_open=function() return false end}}
local source=assert(io.open('mod/StellarBladeOnline/Scripts/main/base.lua','rb')):read('a')
assert(load('local M=...\n'..source:match('\n(function M%.slot_line%(%)[^\n]*)\n')))(M)
for _,text in ipairs({'slot=online index=0 saves=online\n'..FILL,FILL..'slot=online index=0 saves=online\r\n'}) do
    status_text=text
    assert(M.slot_line()=='slot=online index=0 saves=online')
    local kb=grown(M.slot_line)
    assert(kb<1000,'1000 reads of the slot line made '..math.floor(kb)..' KB')
end
status_text='name=slot=coop index=2\n'..FILL
assert(M.slot_line()==nil,'A Steam name never starts one')
M.link=nil
assert(M.slot_line()==nil,'No Steam link')
io.stdout:write('status_copies_test ok\n')
