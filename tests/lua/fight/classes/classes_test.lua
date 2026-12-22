-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/classes.lua: 8 classes in 4 pairs, 16 tools, one to three a class; each id and row once, the rows
-- SBO's own (9101001 to 9101099, 9101203 for the mending field); a tool is ready again only after it ended; a tool with
-- tier bands has three rows and shorter times for each. The words of ui/text/ name each class, pair and tool and
-- nothing else, a tool in two words at most.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Classes=require('fight.classes.classes')
local w=require('ui.text').en.classes
assert(#Classes.LIST==8)
local pairs_of,tools,rows,ids={},{},{},{}
local function row(r)
    assert(not rows[r] and (r==9101203 or r>=9101001 and r<=9101099),tostring(r))
    rows[r]=true
end
for i,c in ipairs(Classes.LIST) do
    assert(Classes.BY[c.id]==c and c.id:match('^%l+$') and c.id~='none' and not ids[c.id],c.id)
    ids[c.id]=true
    pairs_of[c.pair]=(pairs_of[c.pair] or 0)+1
    assert(i%2==1 or Classes.LIST[i-1].pair==c.pair,c.id..': the two classes of a pair stand together')
    assert(type(w.names[c.id])=='string' and type(w.notes[c.id])=='string',c.id)
    assert(#c.tools==(c.id=='vitalist' and 1 or c.id=='splicer' and 3 or 2),c.id)
    for _,t in ipairs(c.tools) do
        assert(not tools[t.id],t.id)
        tools[t.id]=t
        local active=t.active
        if type(t.row)=='table' then
            assert(#t.row==3 and #active==3 and active[1]>active[2] and active[2]>active[3] and active[3]>0,t.id)
            for _,r in ipairs(t.row) do row(r) end
            active=active[1]
        else row(t.row) end
        -- The rows on the enemy locked on to: as many as the nearest one's, on a tool that needs an enemy.
        if t.lock then
            assert(type(t.lock)==type(t.row) and t.near,t.id)
            for _,r in ipairs(type(t.lock)=='table' and t.lock or {t.lock}) do row(r) end
        end
        assert(active>=0 and t.cooldown>active,t.id)
        assert(t.near==nil or t.near>0 and t.near<=40,t.id)
        assert(w.tools[t.id] and not w.tools[t.id]:find('%S+%s+%S+%s+%S'),t.id)
    end
end
local n=0
for _,count in pairs(pairs_of) do n=n+1; assert(count==2) end
assert(n==4)
n=0
for _ in pairs(tools) do n=n+1 end
assert(n==16 and not tools.second_wind)
-- the named tools: those and all 8 skills of each class (burst/skills.lua), each skill with its line
local named={}
for id in pairs(tools) do named[id]=true end
for class in pairs(ids) do
    for _,id in ipairs(require('fight.classes.burst.skills').ALL[class]) do named[id]=true end
end
local lines={field_dressing=true}
for id in pairs(named) do lines[id]=true end
for group,known in pairs({pairs=pairs_of,names=ids,notes=ids,tools=named,about=lines}) do
    for id in pairs(w[group]) do assert(known[id],group..'.'..id..': no such one') end
    for id in pairs(known) do assert(w[group][id],group..'.'..id..': missing') end
end
-- the banded tools and the tools that need an enemy
assert(tools.stasis.row[1]==9101071 and tools.slow_field.row[3]==9101096)
local near={}
for id,t in pairs(tools) do if t.near then near[#near+1]=id end end
table.sort(near)
assert(table.concat(near,' ')=='long_shot scanner sentry shield_breaker shockwave slow_field stasis',
    table.concat(near,' '))
assert(tools.scanner.lock and tools.long_shot.lock and #tools.stasis.lock==3 and not tools.sentry.lock,
    'the sentry takes the nearest')
print('classes_test ok')
