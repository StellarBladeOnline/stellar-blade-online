-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/burst/slots.lua: the game's four Burst buttons pointed at the class skills' rows and put back as
-- shipped. Fields of live rows change, as FindRow gives them, on the game thread. No row is kept between passes.
-- * SkillCommandTable, the button's command row: SkillAlias (an FName at +0x18) names our skill and SkillPriorityAlias
--   (an FName at +0x20) is None. FUN_141d2cce0 on build 26123051 reads both at each press. A priority list there would
--   win over the skill.
-- * SkillTable, our skill's row: FirstSkillActiveAlias (an FName at +0x100) names the skill's cast, its first step. The
--   game reads it at each start (FUN_141ad14a0 hands it to FUN_141beb420), so the skills that share a row have casts of
--   their own.
-- * The same row: CoolTime (a float at +0x124) and UseEnergyAmount (a float at +0x130). The game stores the first at
--   each use (FUN_141d2f750). It refuses a press when the second is above the gauge (FUN_141c77800) and takes nothing
--   then, which is also the lock while the skill cools down or runs (held of tools/use.lua's button). The game's own
--   cooldown is not enough: FUN_141d2a710 fixes its key from the SkillAlias a stance starts with, so a guard after the
--   button was pointed can lose it. The skill exists and has its Burst before its cooldown starts (FUN_141b17900), so
--   the lock never meets a press still to be paid.
-- * The same row: bIgnoreBlockSkill (a bool at +0x174). FUN_141ba3600 leaves out its block test for a skill with it, as
--   for EVE's own quick get-up. It is true only while the skill has to start through a stun or a knockdown (through of
--   tools/use.lua's button). In a block of her Burst skills FUN_141c77800 refuses each one that costs something. So the
--   price is 0 while the skill has to start in one (free). Whoever starts it then takes the price (self.free).
-- The shipped values are constants (skills.lua), so a Lua reload can still put back what the last load wrote.
local U=require('core.unreal')
local Skills=require('fight.classes.burst.skills')
local Live=require('fight.classes.rows.live')
local row_of,number,reads,name=Live.row,Live.number,Live.reads,Live.name
local Slots={
    LOCKED=1000000, -- The Burst a locked skill costs: more than any gauge holds.
    LEAST=require('fight.classes.tools.cooldown').AGAIN, -- The CoolTime of a skill with two charges or soon ready.
    CHECK=2,        -- Seconds between two looks at rows that should not have changed.
}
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
    local ours=U.text(row.SkillAlias):lower():find('^sboclass_')~=nil
    if not (ours or reads(row,'SkillAlias',b.skill)) or not (reads(row,'SkillPriorityAlias',b.priority)
        or ours and reads(row,'SkillPriorityAlias','None')) then return false end
    if not w then
        local skill=ours and U.text(row.SkillAlias)
        ship(row,b)
        if skill then Live.flag(row_of('SkillTable',skill),'bIgnoreBlockSkill',false) end
        return true
    end
    local ok,why=pcall(function()
        local skill=row_of('SkillTable',w.row)
        number(skill,'CoolTime',w.cooldown)
        number(skill,'UseEnergyAmount',w.cost)
        Live.flag(skill,'bIgnoreBlockSkill',w.through)
        if w.cast then name(skill,'FirstSkillActiveAlias',w.cast) end
        name(row,'SkillAlias',w.row)
        name(row,'SkillPriorityAlias','None')
    end)
    if not ok then ship(row,b) error(why,0) end
    return true
end
-- o: button(id) (tools/use.lua's); clock() in seconds; log(text).
function Slots.new(o)
    local self={}
    local asked={} -- By button: what the last put was for.
    local mine={}  -- By button: the w it holds, nil for EVE's own skill.
    local said={}  -- By button: why it could not be done, logged once.
    local checked=nil
    -- Each 250 ms pass. want: by button, the skill it starts; nil: EVE's own, so {} puts all four back as shipped. Rows
    -- are written when the skill, its Burst, its cooldown, its cast, its lock or what it starts through changed. A look
    -- every CHECK s repairs them and tries again what failed.
    function self.tick(want)
        local now=o.clock()
        local due=not checked or now-checked>=Slots.CHECK
        if due then checked=now end
        for i in ipairs(Skills.BUTTONS) do
            local id,w,key=want[i],nil,'own'
            if id then
                local b=o.button(id)
                local own=Skills.ROW[id]
                local free=b.free==true and not b.held
                w={id=id,row=own or 'SBOClass_Burst'..i,cost=b.held and Slots.LOCKED or free and 0 or b.cost,
                    free=free,through=b.through==true,
                    cooldown=(b.charges>1 or b.soon) and Slots.LEAST or b.cooldown,
                    cast=b.cast or Skills.CAST[id] or not own and 'SBOClass_BurstCast' or nil}
                key=('%s %s %s %s %s'):format(id,w.cost,w.cooldown,w.cast,w.through)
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
    -- The skill button i starts, or nil while it is EVE's own.
    function self.id(i) return mine[i] and mine[i].id end
    -- Whether button i takes no Burst now though its skill has a price.
    function self.free(i) return mine[i]~=nil and mine[i].free end
    -- For the console: each button's skill, its Burst / its cooldown in seconds, the charges left and the lock.
    function self.line()
        local out={}
        for i in ipairs(Skills.BUTTONS) do
            local id=self.id(i)
            local b=id and o.button(id)
            out[i]=b and ('%d %s %g / %g s, %d of %d left%s'):format(i,id,b.cost,b.cooldown,b.left,b.charges,
                b.held and ', locked' or '') or i..' own'
        end
        return table.concat(out,', ')
    end
    return self
end
return Slots
