-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/burst/slots.lua: the game's four Burst buttons pointed at the class skills' rows and put back as
-- shipped. Fields of live rows change, as FindRow gives them, on the game thread. No row is kept between passes.
-- * SkillCommandTable, the button's command row: SkillAlias (an FName at +0x18) names our skill and SkillPriorityAlias
--   (an FName at +0x20) is None. FUN_141d2cce0 on build 26123051 reads both at each press. A priority list there would
--   win over the skill.
-- * SkillTable, our skill's row: CoolTime (a float at +0x124) and UseEnergyAmount (a float at +0x130). The game stores
--   the first at each use (FUN_141d2f750). It refuses a press when the second is above the gauge (FUN_141c77800) and
--   takes nothing then, which is also the lock while the skill cools down (tools/use.lua's held). The game's own
--   cooldown is not enough: FUN_141d2a710 fixes its key from the SkillAlias a stance starts with, so a guard after the
--   button was pointed can lose it. The skill exists and has its Burst before its cooldown starts (FUN_141b17900), so
--   the lock never meets a press still to be paid.
-- The shipped values are constants (skills.lua), so a Lua reload can still put back what the last load wrote.
local U=require('core.unreal')
local Skills=require('fight.classes.burst.skills')
local TAIL=require('fight.classes.tools.cooldown').TAIL
local Slots={
    LOCKED=1000000, -- The Burst a locked skill costs: more than any gauge holds.
    CHECK=2,        -- Seconds between two looks at rows that should not have changed.
}
local VITAL='SBOClass_VitalStrike'
local function row_of(t,key)
    return assert(U.value_of(U.find('/Game/Local/Data/'..t..'.'..t):FindRow(key)),'no '..t..' row '..key)
end
-- Names are compared in any case: the game keeps the case it saw first.
local function reads(row,field,name) return U.text(row[field]):lower()==name:lower() end
local function name(row,field,value)
    if reads(row,field,value) then return end
    row[field]=FName(value)
    assert(reads(row,field,value),field..' reads '..tostring(U.text(row[field])))
end
local function number(row,field,value)
    if row[field]==value then return end
    row[field]=value
    assert(row[field]==value,field..' reads '..tostring(row[field]))
end
-- As shipped. SkillAlias last: while it is ours the row is known as ours, should the second write fail.
local function ship(row,b)
    name(row,'SkillPriorityAlias',b.priority)
    name(row,'SkillAlias',b.skill)
end
-- Button i's command row for w (tick's), nil for EVE's own skill. Raises when it did not work. The row is as shipped
-- then, unless that write fails too. False for a row another mod changed, which is left alone.
local function put(i,w)
    local b=Skills.BUTTONS[i]
    local row=row_of('SkillCommandTable',b.command)
    local ours=reads(row,'SkillAlias','SBOClass_Burst'..i) or reads(row,'SkillAlias',VITAL)
    if not (ours or reads(row,'SkillAlias',b.skill)) or not (reads(row,'SkillPriorityAlias',b.priority)
        or ours and reads(row,'SkillPriorityAlias','None')) then return false end
    if not w then ship(row,b) return true end
    local ok,why=pcall(function()
        local skill=row_of('SkillTable',w.row)
        number(skill,'CoolTime',w.cooldown)
        number(skill,'UseEnergyAmount',w.held and Slots.LOCKED or w.cost)
        name(row,'SkillAlias',w.row)
        name(row,'SkillPriorityAlias','None')
    end)
    if not ok then ship(row,b) error(why,0) end
    return true
end
-- o: held(id) and active(id) (tools/use.lua's); clock() in seconds; log(text).
function Slots.new(o)
    local self={}
    local asked={} -- By button: what the last put was for.
    local mine={}  -- By button: the w it holds, nil for EVE's own skill.
    local said={}  -- By button: why it could not be done, logged once.
    local checked=nil
    -- Each 250 ms pass. want: by button, the skill it starts; nil: EVE's own, so {} puts all four back as shipped. Rows
    -- are written when the skill, its Burst, its cooldown or its lock changed. A look every CHECK s repairs
    -- them and tries again what failed.
    function self.tick(want)
        local now=o.clock()
        local due=not checked or now-checked>=Slots.CHECK
        if due then checked=now end
        for i in ipairs(Skills.BUTTONS) do
            local id,w,key=want[i],nil,'own'
            if id then
                local cost,cooldown=Skills.values(id)
                -- Never ready before its effect ended: the game would take the Burst and refuse the second effect.
                w={id=id,row=id=='vital_strike' and VITAL or 'SBOClass_Burst'..i,cost=cost,
                    cooldown=math.max(cooldown,o.active(id)+TAIL),held=o.held(id)}
                key=id..' '..cost..' '..w.cooldown..' '..tostring(w.held)
            end
            if key~=asked[i] or due and (w or said[i]) then
                asked[i]=key
                local ok,fine=pcall(put,i,w)
                local why=not ok and tostring(fine) or not fine and 'another mod changed its row' or nil
                if why and why~=said[i] then
                    o.log(('Burst button %d not set to %s: %s'):format(i,id or "EVE's own skill",why))
                end
                said[i]=why
                local was=mine[i] and mine[i].id
                mine[i]=not why and w or nil
                if not why and was~=id then o.log(('Burst button %d: %s'):format(i,id or "EVE's own skill")) end
            end
        end
    end
    -- The skill button i starts and the CoolTime in its row, or nil while it is EVE's own.
    function self.id(i)
        local w=mine[i]
        if w then return w.id,w.cooldown end
    end
    -- For the console: each button's skill, its Burst / its cooldown in seconds.
    function self.line()
        local out={}
        for i in ipairs(Skills.BUTTONS) do
            local w=mine[i]
            out[i]=w and ('%d %s %g / %g%s'):format(i,w.id,w.cost,w.cooldown,
                w.held and ' locked while it cools down' or '') or i..' own'
        end
        return table.concat(out,', ')
    end
    return self
end
return Slots
