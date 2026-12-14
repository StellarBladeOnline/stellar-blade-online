-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/nodes.lua and tree.lua: 8 classes x 3 branches x 4 nodes with 96 names of two words at most;
-- the 50 rows; each tool after each node of its own branch and with the full tree; each node changes its own class's
-- tools; every mix of 0 to 4 nodes gives a tool whose rows exist, each with its row on the locked enemy where the
-- batch has one, and whose cooldown keeps 75 %; why a node cannot be taken.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Classes=require('fight.classes.classes')
local Nodes=require('fight.classes.progress.nodes')
local Tree=require('fight.classes.progress.tree')

-- The rows: 50, one of them a filter, each ID once. rows/list.lua has them all, with the same name and table.
local ids,listed,count={[8000117]=true},{},{EffectTable=0,TargetFilterTable=0}
for _,r in ipairs(require('fight.classes.rows.list').ROWS) do ids[r[3]],listed[r[3]]=true,r[1]..' '..r[2] end
local own={}
for tab,rows in pairs(Nodes.ROWS) do
    for name,id in pairs(rows) do
        assert(not own[id] and (id>=9101101 and id<=9101194 or id==9101906),name)
        assert(listed[id]==tab..' SBOClass_'..name,name)
        own[id],ids[id],count[tab]=name,true,count[tab]+1
    end
end
assert(count.EffectTable==49 and count.TargetFilterTable==1)

-- The nodes.
local FIELDS={cooldown=true,row=true,lock=true,active=true,near=true,charges=true,also=true,start=true,again=true,
    off=true}
local names,n,asked={},0,{}
for id,branches in pairs(Nodes.LIST) do
    local class,tools=assert(Classes.BY[id],id),{}
    for _,t in ipairs(class.tools) do tools[t.id]=t end
    assert(#branches==3,id)
    for b,branch in ipairs(branches) do
        -- A branch for each tool in the class's order, then the one of both.
        assert(#branch==4 and branch.tool==(class.tools[b] and class.tools[b].id),id..' '..b)
        for _,node in ipairs(branch) do
            n=n+1
            assert(not names[node.id] and (node.id:match('^%l+$') or node.id:match('^%l+_%l+$')),node.id)
            names[node.id]=true
            local changes=0
            for tool,e in pairs(node) do
                if tool~='id' then
                    changes=changes+1
                    assert(tools[tool] and (not branch.tool or branch.tool==tool),node.id..': '..tool)
                    assert(next(e),node.id)
                    for field in pairs(e) do assert(FIELDS[field],node.id..': '..field) end
                    for other in pairs(e.off or {}) do assert(tools[other] and other~=tool,node.id) end
                    assert(e.start==nil or tools[e.start] and e.start~=tool,node.id)
                    local also=e.also
                    if type(also)=='table' then also=also.row end
                    asked[e.row or false],asked[e.lock or false],asked[also or false]=true,true,true
                end
            end
            assert(changes>0,node.id..' changes nothing')
        end
    end
end
assert(n==96)
-- Every row of the list is asked by a node, or only serves another row.
for _,name in ipairs({'SecondWindHeal3','SecondWindHeal4','SentryHit3','RicochetArea3','ShockHit2','Mark2','Mark3',
        'ShotHit2','SurgeHeal4','BreakerHit2','BreakerBoss2'}) do
    local id=Nodes.ROWS.EffectTable[name]
    assert(not asked[id],name); asked[id]=true
end
for id,name in pairs(own) do assert(asked[id] or id==9101906,name..': no node asks it') end

-- A tool in one line: id row cooldown/active, near, charges, what it takes off, what it asks with it.
local function list(v) return type(v)=='table' and table.concat(v,',') or tostring(v) end
local function line(class,taken,i)
    local t=Tree.tool(class,taken,i)
    if not t then return nil end
    local out={t.id,list(t.row),t.cooldown..'/'..list(t.active)}
    if t.near then out[#out+1]='near '..t.near end
    if t.charges>1 then out[#out+1]='x'..t.charges end
    local off={}
    for id,s in pairs(t.off) do off[#off+1]='-'..s..' '..id end
    table.sort(off)
    for _,s in ipairs(off) do out[#out+1]=s end
    for _,a in ipairs(t.also) do
        out[#out+1]='+'..list(a.row)..(a.after and '@'..a.after or '')
            ..(a.tool and a.tool~=t.id and '='..a.tool..'/'..a.active or '')
    end
    return table.concat(out,' ')
end
-- Each tool with no node, then after each node of its own branch. The first is classes.lua's.
local STEPS={
    vitalist={{'9101001 45/0','9101001 40/0','9101111 40/0','9101111 40/0 +9101102','9101111 40/0 x2 +9101102'},
        {'9101002 240/90','9101002 220/90','9101113 220/120','9101115 220/120','9101117 220/120'}},
    overseer={{'8000117 60/15','8000117 54/15','8000117 54/15 +9101102','8000117 54/15 +9101102 +9101096',
            '8000117 54/15 x2 +9101102 +9101096'},
        {'9101011 45/12 near 15','9101011 40/12 near 15','9101121 40/16 near 15','9101123 40/16 near 15',
            '9101124 40/16 near 15'}},
    exoguard={{'9101021 45/15','9101021 40/15','9101131 40/20','9101132 40/20','9101132 40/20 +9101022@10'},
        {'9101023 40/8','9101023 36/8','9101133 36/10','9101134 36/10','9101134 36/10 x2'}},
    mechanist={{'9101031 60/0','9101031 54/0','9101141 54/0','9101141 54/0 +9101102','9101141 54/0 x2 +9101102'},
        {'9101032 45/10','9101032 40/10','9101142 40/14','9101142 40/14 +9101143','9101142 40/14 +9101143 +9101096'}},
    descender={{'9101041 40/10','9101041 36/10','9101151 36/14','9101154 36/14','9101154 36/14 +9101044=shockwave/0'},
        {'9101044 30/0 near 6','9101044 27/0 near 6','9101156 27/0 near 6','9101157 27/0 near 9',
            '9101157 27/0 near 9 +9101157@2'}},
    lancer={{'9101051 35/10 near 15','9101051 31/10 near 15','9101162 31/14 near 15','9101164 31/14 near 15',
            '9101164 31/14 near 15 +9101053=long_shot/1'},
        {'9101053 35/1 near 40','9101053 31/1 near 40','9101166 31/1 near 40','9101167 31/0.4 near 40',
            '9101167 31/0.4 near 40 +9101167@2'}},
    tachyon={{'9101061 30/8','9101061 27/8','9101171 27/11','9101172 27/11','9101172 27/11 +9101096'},
        {'9101062 60/10','9101062 54/10','9101173 54/13','9101174 54/13','9101176 54/13'}},
    splicer={{'9101071,9101072,9101073 45/4,3,2 near 15','9101071,9101072,9101073 40/4,3,2 near 15',
            '9101071,9101072,9101073 40/4,3,2 near 15 +9101103','9101071,9101071,9101072 40/4,4,3 near 15 +9101103',
            '9101071,9101071,9101072 40/4,4,3 near 15 x2 +9101103'},
        {'9101091 30/0 near 6','9101091 27/0 near 6','9101183 27/0 near 6','9101184 27/0 near 6',
            '9101184 27/0 near 6 +9101102'},
        {'9101094,9101095,9101096 50/8,6,4 near 9','9101094,9101095,9101096 45/8,6,4 near 9',
            '9101094,9101095,9101096 45/8,6,4 near 9 +9101101','9101094,9101094,9101095 45/8,8,6 near 9 +9101101',
            '9101094,9101094,9101095 45/8,8,6 near 9 +9101101 +9101051'}},
}
for class,tools in pairs(STEPS) do
    for i,steps in ipairs(tools) do
        local id=Classes.BY[class].tools[i].id
        for d=0,4 do
            local taken={0,0,0}
            taken[i]=d
            local got=line(class,taken,i)
            assert(got==id..' '..steps[d+1],class..' '..d..': '..got)
        end
        assert(line(class,nil,i)==id..' '..steps[1])
    end
    assert(Tree.tool(class,{4,4,4},#tools+1)==nil,class)
end
-- The branch of both tools, node by node, then the full tree: what is started has the player's own row.
local BOTH={
    vitalist={{'9101001 45/0 -10 second_wind','9101002 240/90'},{'9101001 45/0 -10 second_wind',
            '9101002 240/90 -inf heal_pulse'},
        {'9101001 45/0 -10 second_wind +9101103','9101002 240/90 -inf heal_pulse'},
        {'9101001 45/0 -10 second_wind +9101103 +9101112','9101002 240/90 -inf heal_pulse'},
        {'9101111 40/0 x2 -10 second_wind +9101102 +9101103 +9101112','9101117 220/120 -inf heal_pulse'}},
    overseer={{'8000117 60/15','9101011 45/12 near 15 -8 mending_field'},
        {'8000117 60/15 -8 sentry','9101011 45/12 near 15 -8 mending_field'},
        {'8000117 60/15 -8 sentry','9101011 45/12 near 15 -8 mending_field +9101032'},
        {'8000117 60/15 -8 sentry +9101011=sentry/12','9101011 45/12 near 15 -8 mending_field +9101032'},
        {'8000117 54/15 x2 -8 sentry +9101102 +9101096 +9101124=sentry/16',
            '9101124 40/16 near 15 -8 mending_field +9101032'}},
    exoguard={{'9101021 45/15','9101023 40/8 +9101102'},
        {'9101021 45/15 -6 brace','9101023 40/8 -6 shield_boost +9101102'},
        {'9101021 45/15 -6 brace','9101023 40/8 -6 shield_boost +9101102 +9101032'},
        {'9101021 45/15 -6 brace +9101044','9101023 40/8 -6 shield_boost +9101102 +9101032'},
        {'9101132 40/20 -6 brace +9101022@10 +9101044','9101134 36/10 x2 -6 shield_boost +9101102 +9101032'}},
    mechanist={{'9101031 60/0','9101032 45/10 +9101103'},
        {'9101031 60/0 -6 barrier','9101032 45/10 -6 beta_battery +9101103'},
        {'9101031 60/0 -6 barrier +9101101','9101032 45/10 -6 beta_battery +9101103'},
        {'9101031 54/0 -6 barrier +9101101','9101032 39/10 -6 beta_battery +9101103'},
        {'9101141 48/0 x2 -6 barrier +9101102 +9101101',
            '9101142 34/14 -6 beta_battery +9101143 +9101096 +9101103'}},
    descender={{'9101041 40/10','9101044 30/0 near 6 -5 ricochet'},
        {'9101041 40/10','9101044 30/0 near 6 -5 ricochet +9101101'},
        {'9101041 40/10 +9101158','9101044 30/0 near 6 -5 ricochet +9101101'},
        {'9101041 40/10 +9101158','9101044 30/0 near 6 x2 -5 ricochet +9101101'},
        {'9101154 36/14 +9101157=shockwave/0 +9101158','9101157 27/0 near 9 x2 -5 ricochet +9101101 +9101157@2'}},
    lancer={{'9101051 35/10 near 15','9101053 35/1 near 40 -5 scanner'},
        {'9101051 35/10 near 15 +9101101','9101053 35/1 near 40 -5 scanner'},
        {'9101051 35/10 near 15 +9101101 +9101103','9101053 35/1 near 40 -5 scanner'},
        {'9101051 35/10 near 15 +9101101 +9101103','9101053 35/1 near 40 x2 -5 scanner'},
        {'9101164 31/14 near 15 +9101167=long_shot/0.4 +9101101 +9101103',
            '9101167 31/0.4 near 40 x2 -5 scanner +9101167@2'}},
    tachyon={{'9101061 30/8 -6 surge','9101062 60/10'},{'9101061 30/8 -6 surge','9101062 60/10 +9101102'},
        {'9101061 30/8 -6 surge','9101062 60/10 +9101102 +9101061=counter_window/8'},
        {'9101061 30/8 -6 surge','9101062 60/10 x2 +9101102 +9101061=counter_window/8'},
        {'9101172 27/11 -6 surge +9101096','9101176 54/13 x2 +9101102 +9101172=counter_window/11'}},
}
for class,steps in pairs(BOTH) do
    for d=1,5 do
        for i,want in ipairs(steps[d]) do
            local got=line(class,d==5 and {4,4,4} or {0,0,d},i)
            assert(got==Classes.BY[class].tools[i].id..' '..want,class..' both '..d..': '..got)
        end
    end
end
-- The row on the enemy EVE is locked on to of each row that has one (rows/list.lua's names).
local lock_of={}
do
    local by={}
    for _,r in ipairs(require('fight.classes.rows.list').ROWS) do by[r[2]]=r[3] end
    for name,id in pairs(by) do lock_of[id]=by[name..'Lock'] end
end
local function locks(t,at) -- t's lock (a tool's or an also's) is the one of its row, with its range.
    if type(t.row)=='table' then
        for k,row in ipairs(t.row) do assert((t.lock or {})[k]==lock_of[row],at) end
    else assert(t.lock==lock_of[t.row],at..': the locked row of '..t.row) end
    assert(t.lock==nil or t.near,at)
end
-- Every mix: rows that exist, no cooldown under 75 % of the first, ready again only after it ended, at most one more
-- charge, no row asked with two tools. Nothing in classes.lua changed.
local lowest=1
for _,class in ipairs(Classes.LIST) do
    for m=0,124 do
        local with={}
        for i,base in ipairs(class.tools) do
            local taken={m//25,m//5%5,m%5}
            local t=Tree.tool(class.id,taken,i)
            local at=t.id..' '..table.concat(taken,'.')
            assert(t.cooldown>=0.75*base.cooldown and t.cooldown<=base.cooldown,at)
            lowest=math.min(lowest,t.cooldown/base.cooldown)
            locks(t,at)
            assert(type(t.row)==type(base.row) and type(t.active)==type(base.active),at)
            for k,row in ipairs(type(t.row)=='table' and t.row or {t.row}) do
                assert(ids[row] and t.cooldown>(type(t.active)=='table' and t.active[k] or t.active),at)
            end
            assert(t.charges==1 or t.charges==2,at)
            for _,a in ipairs(t.also) do
                assert(math.type(a.row)=='integer' and ids[a.row] and a.off==nil and a.also==nil,at)
                assert((a.tool==nil)==(a.active==nil),at)
                locks(a,at)
                if a.tool==t.id then assert(a.after and a.row==t.row and a.active==t.active,at) -- Asked again.
                else -- The tool's own wait keeps two starts of the row apart (tools/cooldown.lua), so it has the one.
                    assert(not with[a.row],at)
                    with[a.row]=true
                end
            end
        end
    end
end
assert(lowest==34/45 and Classes.BY.mechanist.tools[2].cooldown==45)

-- The cost: 1, 2, 3 and 4 points, 10 a branch, 30 a tree.
assert(Tree.spent({0,0,0})==0 and Tree.spent({1,0,0})==1 and Tree.spent({3,2,0})==9 and Tree.spent({4,4,4})==30)
-- Why a node cannot be taken: the one before it, then the tier, then the points.
local function why(taken,b,node,points,tier)
    local w,x=Tree.why(taken,b,node,points,tier)
    return x and w..' '..x or w
end
assert(why({0,0,0},1,1,1)==nil and why({0,0,0},1,1,0)=='points 1')
assert(why({1,0,0},1,1,9)=='taken' and why({4,0,0},1,5,9,6)=='taken')
assert(why({0,1,0},1,2,9,6)=='before' and why({0,1,0},2,2,2)==nil and why({1,0,0},1,4,0)=='before')
assert(why({2,0,0},1,3,0)=='tier 2' and why({2,0,0},1,3,9,1)=='tier 2' and why({2,0,0},1,3,1,2)=='points 2')
assert(why({2,0,0},1,3,3,2)==nil)
assert(why({0,0,3},3,4,9,3)=='tier 4' and why({0,0,3},3,4,3,4)=='points 1' and why({0,0,3},3,4,4,4)==nil)
print('classes tree_test ok')
