-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/passives/list.lua: the passive skills of the classes, data only. passives/engine.lua runs them. A new
-- one is one entry in PASSIVES, beside its id in PASSIVE of burst/skills.lua and its numbers in
-- progress/skill_nodes.lua. An entry, by the skill's id:
--   on        the triggers that call run: names of EVENTS or groups of GROUP
--   run(x,name)  what it does. x.v its numbers (Steps.values), x.b the steps bought by node, x.now the clock in
--             seconds, x.p what it can do: heal(percent, over), shield(percent), burst(n), beta(n) (passives/give.lua)
--             and sooner(seconds, id), which makes that active, or every one of the class, ready sooner. x stays while
--             the passive is open, so it may keep counts of its own in it.
--   sum(x,s)  what it adds while it lasts, {guard=, power=, speed=} in percent, asked every 250 ms. s.share: EVE's HP
--             in percent, s.shield: her shield in percent, s.near(metres): the enemies that near and how many of them
--             are bosses, s.now: the clock
--   hold      rows of its own that stay on EVE
--   rest      its hold runs only while its clock owes nothing
--   fires     the trigger that starts its clock with x.v.cooldown and shows its notice: ui/text/'s classes word of
--             that name
--   soon      true, or an active's id: sooner is for every active of the class or for that one (tools/use.lua's soon)
local List={
    -- The triggers by the number of results sbo_tool_burst gives (native/src/fight/classes/passives/passives.h). 1 to 4
    -- are the Burst buttons. LAST: the highest one, so the arguments the export needs.
    EVENTS={[5]='parry',[6]='dodge',[7]='kill',[8]='hit',[9]='hurt',[10]='broken',[11]='potion',[12]='sip',
        [13]='tumbler',[14]='wind',[15]='boss_share',[16]='boss_broken',[17]='elite'},
    LAST=17,
    -- Triggers that count as one. The others are their own group.
    GROUP={parry='just',dodge='just',boss_share='kill',sip='potion',tumbler='potion'},
    -- The row that has to be on EVE for a trigger. The native part sees the others by itself.
    NEEDS={kill=9101300,hit=9101302,elite=9101302,hurt=9101304},
    END=9101316, -- Ends every row of hold, NEEDS and SUMS by its flag.
    -- What give.lua gives, by kind: its row. Its CalculationValue is written before it is asked.
    GIVES={heal=9101306,shield=9101307,burst=9101308,beta=9101309},
    -- What lasts, by name: its rows and what one percent is in their CalculationValue.
    SUMS={guard={rows={9101310},one=1},power={rows={9101311,9101312},one=0.01},speed={rows={9101313},one=1}},
    MOST=60, -- Percent less damage at most from every skill of the class together.
    -- The actives' rows that cut damage or heal while they run: {the skill, its number}. seconds: one heal in so many.
    CUTS={[9101023]={'brace','less'},[9101143]={'barrier','less'},[9101207]={'mending_field','cover'}},
    HEALS={[9101062]={'surge','heal',seconds=0.4},[9101041]={'ricochet','heal',seconds=0.4}},
}
List.PASSIVES={
    -- Its row stops EVE's HP at 5 %, then ends and heals. The heal's start is the trigger wind.
    second_wind={hold={9101002},rest=true,fires='wind'},
}
return List
