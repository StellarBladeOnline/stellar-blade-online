-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/tachyon.lua: what the Tachyon's Counter Window and Surge do when EVE parries, dodges or
-- kills while they run. Two parts, on the game thread:
-- * The hit result of the game's perfect parry step, and with node 4 of its perfect dodge steps, is ours while Counter
--   Window runs (SkillActiveStepTable, SkillResultAlias, an FName at +0xcc on build 26123051). FUN_141bffc30 starts
--   that step and applies its result to exactly the attacker, so our rows need no range and no target.
-- * The mastery of each asks its running rows again with the seconds left and one more. Their Overlap is Change, so the
--   new ones take the place of the old ones.
-- The shipped names are constants, so a Lua reload can put back what the last load wrote. No row is kept.
local Live=require('fight.classes.rows.live')
local Tachyon={
    MOST=20,             -- Seconds a skill runs at most with everything added.
    CHECK=2,             -- Seconds between two looks at steps that should not have changed.
    SEEN=1,              -- Seconds after a start in which the status need not show the row yet.
    BALANCE=6,WINDOW=10, -- The balance our rows may take in so many seconds.
    AFTER=2,             -- What Afterimage may take of it in that time: BossSway, 1 for each of two stopped hits.
}
local COUNTER,SURGE,SPEED=9101061,9101062,9101513
-- The steps by what the player did: {step, its result as shipped}. Tachy Mode's parry takes no balance in the game. It
-- stays so. Her fusion form dodges with steps of its own.
local STEPS={
    parry={{'P_Eve_Sword_Normal_Guard2_1_JustParry1','P_Eve_Sword_Normal_Guard2_1_JustParry1'}},
    dodge={{'P_Eve_Sword_Normal_JustEvade1_1_Cast1','None'},{'P_Eve_Sword_Lockon_JustEvade1_1_Cast1','None'},
        {'P_Eve_Tachy_Normal_JustEvade1_1_Cast1','None'},{'P_Eve_Tachy_Lockon_JustEvade1_1_Cast1','None'},
        {'P_Eve_Fusion_Normal_JustEvade1_1_Cast1','None'},{'P_Eve_Fusion_Lockon_JustEvade1_1_Cast1','None'}},
}
local OURS={parry='SBOClass_ParryResult',dodge='SBOClass_DodgeResult'}
-- By skill: the rows its mastery asks again, with the name of each. The first one is on EVE while the skill runs.
local RUNS={counter_window={{COUNTER,'SBOClass_Counter'}},
    surge={{SURGE,'SBOClass_Surge'},{SPEED,'SBOClass_SurgeSpeed'}}}
-- o: ready() whether our rows are in; values(id) the numbers of a skill the class may use now, nil else; runs(id) the
-- seconds its effect still runs; longer(id, by, most) (cooldown.lua's) adds to them, the seconds left then or nil;
-- shown(row) whether the status shows the row on EVE; ask(row) one row put on her, raises when the game does not take
-- it; clock() seconds; log(text); pointing() when a step becomes ours, nil without.
function Tachyon.new(o)
    local self={}
    local now={}      -- By skill, while it runs: at (its start), base (its seconds), more (whether some were added).
    local pointed={}  -- By kind: true while its steps are ours, nil until the first look.
    local checked=nil -- The last look at the steps.
    local spent={}    -- {when, balance} of our rows.
    local dry=nil     -- What CounterBalance held before its limit made it 0, nil while it holds that.
    local after=nil   -- When Afterimage last ran.
    local said={}     -- By step: why its result is not written, logged once.
    local function point(kind,on)
        for _,s in ipairs(STEPS[kind]) do
            local ok,why=pcall(function()
                local row=Live.row('SkillActiveStepTable',s[1])
                assert(Live.reads(row,'SkillResultAlias',s[2]) or Live.reads(row,'SkillResultAlias',OURS[kind]),
                    'another mod changed it')
                Live.name(row,'SkillResultAlias',on and OURS[kind] or s[2])
            end)
            why=not ok and tostring(why) or nil
            if why and why~=said[s[1]] then o.log('step '..s[1]..' not changed: '..why) end
            said[s[1]]=why
        end
        pointed[kind]=on
        if on and o.pointing then o.pointing() end
    end
    -- At the limit a perfect parry still strikes back: only the row that takes balance holds 0 until there is room.
    local function dries(v)
        if (v~=nil)==(dry~=nil) then return end
        local ok,why=pcall(function()
            Live.number(Live.row('EffectTable','SBOClass_CounterBalance'),'CalculationValue',v and 0 or -dry)
        end)
        if not ok then o.log('its balance is not written: '..tostring(why)) return end
        dry=v and v.balance or nil
    end
    -- The balance left to our rows now.
    local function left(t)
        while spent[1] and t-spent[1][1]>=Tachyon.WINDOW do table.remove(spent,1) end
        local sum=0
        for _,x in ipairs(spent) do sum=sum+x[2] end
        if after and t-after<Tachyon.WINDOW then sum=sum+Tachyon.AFTER end
        return Tachyon.BALANCE-sum
    end
    -- Whether the skill's row is on EVE. A death or a map change ends it. The clock runs on.
    local function on_her(id)
        return now[id]~=nil and (o.shown(RUNS[id][1][1]) or o.clock()-now[id].at<Tachyon.SEEN)
    end
    -- due: look at steps that should stand, and try again what failed.
    local function aim(due)
        local v=on_her('counter_window') and o.values('counter_window')
        local room=v and left(o.clock()) or 0
        local strikes=v and v.strike>0 and room<v.balance
        dries(strikes and v or nil)
        for kind,want in pairs({parry=v and (room>=v.balance or strikes and dry~=nil) or false,dodge=v and v.dodge and room>=1 or false}) do
            if pointed[kind]~=want or due and (want or next(said)) then point(kind,want) end
        end
    end
    -- The seconds of its rows as the steps make them (rows/live.lua wrote them and does not look again).
    local function life(id,seconds)
        for _,r in ipairs(RUNS[id]) do Live.number(Live.row('EffectTable',r[2]),'LifeTime',seconds) end
    end
    local function ended(id)
        local s,v=now[id],o.values(id)
        now[id]=nil
        if s.more then
            local ok,why=pcall(life,id,v and v.time or s.base)
            if not ok then o.log(id..': its time was not put back: '..tostring(why)) end
        end
    end
    -- Each 250 ms, after the clock's tick.
    function self.tick()
        if not o.ready() then return end
        local t=o.clock()
        for id in pairs(RUNS) do
            local run,v=o.runs(id),o.values(id)
            if now[id] and not (run>0 and v) then ended(id) end
            if run>0 and v and not now[id] then now[id]={at=t,base=v.time} end
        end
        if o.runs('afterimage')>0 then after=t end
        local due=not checked or t-checked>=Tachyon.CHECK
        if due then checked=t end
        aim(due)
    end
    -- An event of an active (passives/list.lua): name parry, dodge or kill.
    function self.event(id,name)
        local v=o.values(id)
        if id=='counter_window' and pointed[name] then
            if name~='parry' or not dry then spent[#spent+1]={o.clock(),name=='parry' and v and v.balance or 1} end
            aim(false)
        end
        if name=='dodge' or not (v and v.extend and on_her(id)) then return end
        local seconds=o.longer(id,1,Tachyon.MOST)
        if not seconds then return end
        now[id].more=true
        life(id,seconds)
        for _,r in ipairs(RUNS[id]) do o.ask(r[1]) end
    end
    -- After sbo off: all as shipped.
    function self.stop()
        for id in pairs(RUNS) do if now[id] then ended(id) end end
        -- nil: this Lua load has not looked yet. The names of the last one may stand there.
        if o.ready() then
            dries(nil)
            for kind in pairs(STEPS) do if pointed[kind]~=false then point(kind,false) end end
        end
        spent,after={},nil
    end
    -- For sbo class.
    function self.line()
        return ('tachyon: parry %s, dodge %s, balance left %d'):format(pointed.parry and 'ours' or 'own',
            pointed.dodge and 'ours' or 'own',left(o.clock()))
    end
    return self
end
return Tachyon
