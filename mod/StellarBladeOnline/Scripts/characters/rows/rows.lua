-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The characters batch (native/src/characters/characters_rows.h: an EquipmentTable Body row and an ItemTable suit item
-- SBOChar_<id> per roster row) asked at the title on the coop save files only, never on SB's own saves or the Online
-- save (core/enemy.lua's title_batch, from the characters tick, which main/pass.lua runs before every other title
-- ask). Late rows: when the rows came after the title closed (a save may have loaded before them), the load dropped
-- the SBOChar_ item it named (SB drops an item whose ItemTable row is missing) and slot 5 holds SB's fallback
-- BS_Green_Suit or nothing. The next tick with EVE in the world then gives the item kept for the coop slot back and
-- equips it: one give, one equip, both logged. Without a kept item nothing happens. A run where the rows never come
-- keeps the store as it is for the next run with rows.
local Enemy=require('core.enemy')
local List=require('characters.rows.list')
local Rows={}
Rows.FALLBACK='BS_Green_Suit' -- SB's PlayerDefaultEquipBodySuit (0x145d366e0, READS-SUMMARY R4).
-- o: log(line), ask(line) and status() for core/enemy.lua; kept() the SBOChar_ alias kept for the coop slot played (or
-- nil); slot5() the alias in EVE's slot 5 (or nil when empty); give(alias) and equip(alias), SB's ItemBucketItemAdd
-- and ActorEquipBodySuit requests, each true once sent.
function Rows.new(o)
    local self={}
    local log=o.log
    local e=Enemy.new({log=function(m) log('rows '..m) end,ask=o.ask,status=o.status},
        {word='characters',name='characters',command='sbo character',tag='[CH]',rows=Enemy.rows(List.ROWS),ids={}})
    local shown,late,ok_rows=false,false,nil
    local asking=false -- This Lua load's ask under way: the characters line may read rows before the read-back.
    local title,title_stop=e.title_batch(function()
        asking=true
        return 'the coop save files'
    end,'sbo character',function(ok)
        asking=false
        ok_rows=ok
        late=ok and not shown
    end)
    -- title(at_title, coop): at each characters tick. coop: the game on the coop save files (saves=coop).
    function self.title(at_title,coop)
        shown=at_title==true
        title(at_title,coop)
    end
    function self.stop()
        asking=false
        title_stop()
    end
    -- true once the rows are in: read back, or in from an earlier Lua load of this game run (this load then asks
    -- nothing, as online/lobby/halls_rows.lua). false when an ask failed, nil before any answer.
    function self.ok()
        if ok_rows==nil and not asking then
            local s=Enemy.parse(o.status(),'characters')
            if s and s.state=='rows' then ok_rows=true end
        end
        return ok_rows
    end
    -- Each characters tick: the batch's job (core/enemy.lua's tick), then, after late rows and once her() gives EVE
    -- in the world, the kept item given and equipped once.
    function self.tick(her)
        e.tick()
        if not late or not her() then return end
        late=false
        local alias,worn=o.kept(),o.slot5()
        if not alias then return log('rows came after the load: no SBOChar_ item kept for this slot') end
        if worn and worn~=Rows.FALLBACK then
            return log('rows came after the load: slot 5 holds '..worn..', '..alias..' not given again')
        end
        log('rows came after the load: '..alias..' given back ('..tostring(o.give(alias))..') and equipped ('
            ..tostring(o.equip(alias))..') over '..(worn or 'an empty slot 5'))
    end
    return self
end
return Rows
