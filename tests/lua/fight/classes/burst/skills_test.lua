-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/burst/skills.lua: the class skills on the Burst buttons with their cost and cooldown, each one a tool
-- of its own class or one that no wheel has, none twice; the buttons' command rows in the order the native part reports
-- them; those rows' names as SB makes them.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Skills=require('fight.classes.burst.skills')
local Classes=require('fight.classes.classes')
local Nodes=require('fight.classes.progress.skill_nodes')
local WANT={
    vitalist='heal_pulse 500 12, vital_strike 600 8, purge 400 10, revive 1200 60',
    overseer='mending_field 600 15, sentry 500 12',
    exoguard='shield_boost 500 18, brace 400 15, challenge 300 12, guard_slam 600 10',
    mechanist='barrier 500 15, beta_battery 500 20',
    descender='shockwave 500 8, ricochet 500 18, drop_strike 600 10, frenzy 600 20',
    lancer='scanner 400 15, long_shot 600 10',
    tachyon='counter_window 300 15, surge 600 20, blink_strike 500 8, afterimage 400 15',
    splicer='stasis 500 15, shield_breaker 500 10, slow_field 600 18',
}
local seen={}
for _,c in ipairs(Classes.LIST) do
    local vitalist=c.id=='vitalist'
    local tools,got={vital_strike=vitalist,purge=vitalist,revive=vitalist,
        drop_strike=c.id=='descender',frenzy=c.id=='descender',
        blink_strike=c.id=='tachyon',afterimage=c.id=='tachyon'},{} -- On no wheel.
    for _,id in ipairs({'challenge','guard_slam'}) do tools[id]=c.id=='exoguard' end
    for _,t in ipairs(c.tools) do tools[t.id]=true end
    for _,id in ipairs(Skills.OF[c.id]) do
        assert(tools[id] and not seen[id],c.id..' '..id)
        seen[id]=true
        got[#got+1]=('%s %d %d'):format(id,Nodes[id].cost,Nodes[id].cooldown)
    end
    assert(table.concat(got,', ')==WANT[c.id],c.id..': '..table.concat(got,', '))
end
for class in pairs(Skills.OF) do assert(Classes.BY[class],class) end
-- What the class screens show: 4 active and 4 passive skills a class, none twice. The built ones stand in the order of
-- the buttons and on their own side. Every one has a name and a line of its own in English.
local T=require('ui.text').en.classes
local all,built={},0
for _,c in ipairs(Classes.LIST) do
    local list=Skills.ALL[c.id]
    assert(#list==8 and Skills.SIDE==4,c.id)
    local side={{},{}}
    for i,id in ipairs(list) do
        assert(not all[id] and T.tools[id] and T.about[id],id)
        all[id]=true
        if Skills.built(id) then built=built+1; table.insert(side[i<=4 and 1 or 2],id) end
        assert(Skills.built(id)==(Nodes[id]~=nil),id)
    end
    assert(table.concat(side[1],' ')==table.concat(Skills.OF[c.id],' '),c.id)
    assert(table.concat(side[2],' ')==table.concat(Skills.PASSIVE[c.id] or {},' '),c.id)
end
local n=0; for _ in pairs(Nodes) do n=n+1 end; assert(built==n)
-- The commands of native/src/fight/classes/burst/burst.h, in its order.
local f=assert(io.open('native/src/fight/classes/burst/burst.h','rb'))
local list=f:read('a'):match('kCommands%[kButtons%] = (%b{})')
f:close()
n=0
for name in list:gmatch('"([^"]+)"') do
    n=n+1
    local b=Skills.BUTTONS[n]
    assert(b.command==name,name)
    -- SkillCommandTable ships one of the two names: the command's own.
    assert(b.skill==(n==3 and name or 'None') and b.priority==(n==3 and 'None' or name),name)
end
assert(n==4 and #Skills.BUTTONS==4)
-- Their FNames go through bike_name, which splits the trailing _1 as SB does. The whole text is a name SB never made:
-- no cooldown would be read then and no start seen.
f=assert(io.open('native/src/fight/classes/burst/burst_game.inc','rb'))
local game=f:read('a')
f:close()
assert(game:find('bike_name(cb::kCommands[i], 0)',1,true) and not game:find('kMakeName',1,true),'split names')
print('classes burst skills_test ok')
