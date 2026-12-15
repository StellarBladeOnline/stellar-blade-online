-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/dressing.lua: Field dressing, the self-heal of every class but the Vitalist (classes.lua's
-- DRESSING). It puts its row on EVE by itself once she lives with too little HP, then cools down. No button starts it
-- and no step changes it. It does not stop a deadly hit. Her HP is the hp= word of the native status
-- (native/src/fight/classes/burst/burst_game.inc).
local Classes=require('fight.classes.classes')
local D=Classes.DRESSING
local Dressing={}
-- o: off() why no tool may be used where EVE is, or nil and the class (tools/use.lua's); photo() whether she is in photo
-- mode; status() the native status text, '\n' first; target() her GUID and her controller, or nil while she is down or
-- in a cutscene; apply(pc, guid, row); cooldown one of its own (cooldown.lua's), so it neither holds a tool nor a class
-- change back and another class finds the same wait; say() the notice; log(text).
function Dressing.new(o)
    local self={}
    local failed=nil -- The last reason the game did not take the row, logged once.
    -- Each 250 ms pass.
    function self.tick()
        o.cooldown.tick()
        if o.cooldown.owed(D.id)>0 then return end
        local hp,max=o.status():match('\nburst=[^\r\n]* hp=(%d+)/(%d+)')
        hp,max=tonumber(hp),tonumber(max)
        if not hp or hp==0 or hp*100>=max*D.under then return end
        local off,class=o.off()
        if off or not Classes.dresses(class) or o.photo() then return end
        local read,guid,pc=pcall(o.target)
        if not (read and guid) then return end
        local ok,why=pcall(o.apply,pc,guid,D.row)
        why=not ok and tostring(why) or nil
        if why and why~=failed then o.log(D.id..': row '..D.row..' not asked: '..why) end
        failed=why
        if why then return end
        o.cooldown.start(D.id,D.cooldown,D.active)
        o.log(('%s: row %d asked at %d of %d HP'):format(D.id,D.row,hp,max))
        o.say()
    end
    -- The seconds until it may start again, then those it still runs.
    function self.left() return o.cooldown.left(D.id) end
    return self
end
return Dressing
