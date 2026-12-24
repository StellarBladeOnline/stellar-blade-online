-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/steps.lua: what the steps bought make of a skill (skill_nodes.lua), what a step costs and why
-- it cannot be bought. Pure. bought is a list with the steps of each node, 0 to 10, nil for none. Steps past the ones
-- a node sells give nothing. bought.variant true: the skill's variant (skill_variants.lua) is on.
local Classes=require('fight.classes.classes')
local Nodes=require('fight.classes.progress.skill_nodes')
local Variants=require('fight.classes.progress.skill_variants')
local Steps={
    STEPS=10, -- The steps of a node.
    CAPS={2,4,5,7,9,10}, -- The steps of each node that can be bought at the difficulty tiers 1 to 6.
    PRICES={500,500,1000,800,1600},PASSIVE={300,600}, -- The XP of a step of nodes 1 to 5, of a passive's 1 and 2.
    VARIANT=60,VARIANT_PASSIVE=90, -- The grade points of a variant of an active, of a passive.
    SOONEST=3, -- An active's cooldown is never shorter, its variant's neither.
}
local TOOLS={}
for _,c in ipairs(Classes.LIST) do
    for _,t in ipairs(c.tools) do TOOLS[t.id]=t end
end

-- How many steps of a node can be bought.
local function sold(node) return node.sold or Steps.STEPS end
-- fn(v), or fn(each of its items, the item's place) for a value with one item a tier band.
local function map(v,fn)
    if type(v)~='table' then return fn(v) end
    local out={}
    for i,x in ipairs(v) do out[i]=fn(x,i) end
    return out
end
-- The steps of each node that count: see(node, steps).
local function walk(id,bought,see)
    for i,node in ipairs(Nodes[id].nodes) do see(node,math.min(bought and bought[i] or 0,sold(node))) end
end

-- The skill's numbers by name, with cost (nil for a passive), cooldown, charges and near (nil: it needs no enemy). What
-- a node's last holds is among them once its ten steps are bought, all but also.
function Steps.values(id,bought)
    local e=Nodes[id]
    local v,filled={cost=e.cost,cooldown=e.cooldown,charges=1},0
    for name,n in pairs(e.numbers) do v[name]=n[1] end
    -- A node adds its own part, from what the node before makes of the number to its own: the nodes are bought in any
    -- order and a step gives the same in each.
    local from={}
    for name,x in pairs(v) do from[name]=x end
    walk(id,bought,function(node,s)
        for name,to in pairs(node.to or {}) do
            local was=from[name]
            v[name]=map(v[name],function(x,i) return x+((i and to[i] or to)-(i and was[i] or was))*s/Steps.STEPS end)
            from[name]=to
        end
        if not node.to then filled=filled+math.min(s,Steps.STEPS-1) end
        for name,x in pairs(s==Steps.STEPS and node.last or {}) do
            if name~='also' then v[name]=x end
        end
    end)
    for _,name in ipairs(type(e.more)=='table' and e.more or {e.more}) do
        v[name]=map(v[name],function(x) return x*(1+filled/100) end)
    end
    if bought and bought.variant then
        for _,c in ipairs(Variants[id]) do
            for _,name in ipairs(type(c[1])=='table' and c[1] or {c[1]}) do
                v[name]=map(v[name],function(x)
                    x=x*(c.times or 1)+(c.plus or 0)
                    return c.most and math.min(x,c.most) or x
                end)
            end
        end
        if not e.passive then v.cooldown=math.max(v.cooldown,Steps.SOONEST) end
    end
    v.near=v[e.near] or TOOLS[id] and TOOLS[id].near
    return v
end

-- Every live field of the skill: {row, field, value}, the row as rows/list.lua names it.
function Steps.rows(id,bought)
    local v,out=Steps.values(id,bought),{}
    for name,n in pairs(Nodes[id].numbers) do
        for i=2,#n do
            local row,field=n[i]:match('^(%w+)%.([%w_]+)$')
            local x=v[name]
            if type(x)=='table' then x=x[i-1] end
            out[#out+1]={'SBOClass_'..row,field,x*(n.factor or 1)}
        end
    end
    return out
end

-- The skill for tools/use.lua: id, row, lock and shot as in classes.lua (one that is no tool there has the row of its
-- entry, or none: the game starts all of Vital Strike, Purge, Challenge, Guard Slam, Blink Strike and Afterimage. It
-- starts Drop Strike too, whose row is only its glow), near, active and charges now, renew, also (the rows asked with
-- it, {row=}), third (a row asked with every third start). cooldown is the wheel's. For a passive it is the one its
-- steps give.
function Steps.tool(id,bought)
    local e,v,t=Nodes[id],Steps.values(id,bought),TOOLS[id] or {active=0}
    local also={}
    walk(id,bought,function(node,s)
        if s>0 and node.also then also[#also+1]={row=node.also} end
        if s==Steps.STEPS and node.last and node.last.also then also[#also+1]={row=node.last.also} end
    end)
    return {id=id,row=t.row or e.row,lock=t.lock,shot=t.shot,cooldown=e.passive and v.cooldown or t.cooldown,
        near=v.near,active=v[e.active] or t.active,charges=v.charges,renew=e.renew,also=also,third=v.third}
end

-- The numbers that the words of a variant show, in order: for each change its times as a percentage more or less (none
-- for times 0), its plus without a sign, its most.
function Steps.says(id)
    local out={}
    for _,c in ipairs(Variants[id]) do
        if c.times and c.times~=0 then out[#out+1]=math.floor(math.abs(c.times-1)*100+0.5) end
        if c.plus then out[#out+1]=math.abs(c.plus) end
        if c.most then out[#out+1]=c.most end
    end
    return out
end
-- The grade points of a skill's variant.
function Steps.variant_price(id) return Nodes[id].passive and Steps.VARIANT_PASSIVE or Steps.VARIANT end

-- The XP of a step.
function Steps.price(id,node,step)
    local list=Nodes[id].passive and Steps.PASSIVE or Steps.PRICES
    return list[node] or 3000+1000*(step-1) -- A mastery.
end
-- The XP of opening a skill, by how many of its kind were opened before: the two free ones do not count.
function Steps.open_price(passive,opened)
    return (passive and {1000,1500,2500,3000} or {1000,2000})[opened+1]
end

-- How many steps of each node can be bought at a difficulty tier: 0 without one.
function Steps.cap(tier) return Steps.CAPS[math.min(tier or 0,#Steps.CAPS)] or 0 end

-- Why the next step of a node cannot be bought with that XP at that difficulty tier (nil: none, false: it cannot be
-- told), nil when it can: later (it does not exist yet), full (no such node either), unread, tier and the tier that
-- lets it be bought, xp and the XP missing. Every node is open from the first tier. Steps bought past a tier's cap
-- stay.
function Steps.why(id,bought,node,tier,xp)
    local n=Nodes[id].nodes[node]
    if not n then return 'full' end
    local has=bought and bought[node] or 0
    if has>=sold(n) then return sold(n)<Steps.STEPS and 'later' or 'full' end
    if tier==false then return 'unread' end
    if has>=Steps.cap(tier) then
        local need=1
        while Steps.CAPS[need]<=has do need=need+1 end
        return 'tier',need
    end
    local price=Steps.price(id,node,has+1)
    if xp<price then return 'xp',price-xp end
end
return Steps
