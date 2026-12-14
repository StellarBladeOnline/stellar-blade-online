-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/tree.lua: what the nodes taken make of a tool. Why a node cannot be taken. Pure.
-- taken is how many nodes are taken in each of the class's three branches, {0 to 4, 0 to 4, 0 to 4}; nil for none.
local Classes=require('fight.classes.classes')
local Nodes=require('fight.classes.progress.nodes')
local Tree={}

-- The place of a class's tool in its list.
local function place(class,id)
    for i,t in ipairs(Classes.BY[class].tools) do if t.id==id then return i end end
end

-- Tool i of the class now, nil when there is none: id, row, lock, cooldown, active and near as in classes.lua, charges
-- (the uses it can hold), off {tool id = seconds its cooldown loses}, also (what is asked with it, in order): {row=,
-- lock= and near= as a tool's, after=seconds later or nil, tool= and active= where it is the row of a tool of the
-- class, itself included}. With no nodes it is classes.lua's tool.
function Tree.tool(class,taken,i)
    local t=Classes.BY[class].tools[i]
    if not t then return nil end
    local a={id=t.id,row=t.row,lock=t.lock,cooldown=t.cooldown,active=t.active,near=t.near,charges=1,off={},also={}}
    local again=nil
    for b,branch in ipairs(Nodes.LIST[class]) do
        for n=1,taken and taken[b] or 0 do
            local e=branch[n][t.id] or {}
            a.cooldown=a.cooldown+(e.cooldown or 0)
            a.row,a.lock=e.row or a.row,e.lock or a.lock
            a.active,a.near=e.active or a.active,e.near or a.near
            a.charges,again=e.charges or a.charges,e.again or again
            for id,s in pairs(e.off or {}) do a.off[id]=s end
            if e.also then a.also[#a.also+1]=type(e.also)=='table' and e.also or {row=e.also} end
            if e.start then
                local o=Tree.tool(class,taken,place(class,e.start))
                a.also[#a.also+1]={row=o.row,lock=o.lock,near=o.near,tool=o.id,active=o.active}
            end
        end
    end
    if again then
        a.also[#a.also+1]={row=a.row,lock=a.lock,near=a.near,tool=a.id,active=a.active,after=again}
    end
    return a
end

-- The points the nodes taken cost: 1 for the first of a branch, 2 for the second and so on.
function Tree.spent(taken)
    local sum=0
    for _,d in ipairs(taken) do sum=sum+d*(d+1)//2 end
    return sum
end

-- Why node n of branch b cannot be taken with that many free points at that escalation tier (nil: closed), nil when it
-- can: taken (a fifth node too), before (the node before it is not taken), tier and the tier it needs, points and how
-- many are missing.
function Tree.why(taken,b,n,points,tier)
    if n<=taken[b] or n>4 then return 'taken' end
    if n>taken[b]+1 then return 'before' end
    local need=Nodes.TIER[n]
    if need and (tier or 0)<need then return 'tier',need end
    if points<n then return 'points',n-points end
end
return Tree
