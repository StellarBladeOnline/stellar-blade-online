-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/draw.lua: which boss a zone holds, and at which raid tier. The same seed gives the same boss each
-- time, so a zone keeps its boss until a kill moves the seed. The tier: the zone's max 40 %, one below 35 %, the
-- tiers under that share the last 25 % (all 60 % to one below when there is none). A fixed zone's tier is its max. The
-- body: weight FAR[d+1] by d, the tiers between the rolled tier and its home tier; Scarlet (no home) weighs FLAT at
-- every tier. Revision 6 of the raid zone proposal (Bridge) has the odds per zone. Pure.
local Bodies=require('world.raids.zones.bodies')
local D={FAR={1,0.5,0.2,0.08,0.04,0.02},FLAT=0.1,TOP=40,NEXT=35}

-- The tier weights of a zone whose max is m: {[tier]=percent}. fixed: a known zone.
function D.tiers(m,fixed)
    if fixed then return {[m]=100} end
    if m<=1 then return {[1]=100} end
    local w={[m]=D.TOP}
    if m==2 then w[1]=100-D.TOP; return w end
    w[m-1]=D.NEXT
    for t=1,m-2 do w[t]=(100-D.TOP-D.NEXT)/(m-2) end
    return w
end

-- Body weights at raid tier t: {{key, weight}} in Bodies.LIST order.
function D.bodies(t)
    local out={}
    for _,b in ipairs(Bodies.LIST) do
        out[#out+1]={b.key,b.home and D.FAR[math.abs(t-b.home)+1] or D.FLAT}
    end
    return out
end

-- A number 0 <= r < 1 from a whole-number seed and a step (splitmix-style, the same on every Lua 5.4).
local function unit(seed,step)
    local x=(seed*0x9E3779B97F4A7C15+step*0xBF58476D1CE4E5B9)&0xFFFFFFFFFFFFFFFF
    x=((x~(x>>30))*0xBF58476D1CE4E5B9)&0xFFFFFFFFFFFFFFFF
    x=((x~(x>>27))*0x94D049BB133111EB)&0xFFFFFFFFFFFFFFFF
    x=x~(x>>31)
    return ((x>>11)&0x1FFFFFFFFFFFFF)/0x20000000000000
end
D.unit=unit

-- The pick in {{key, weight}} for r in [0, 1).
local function pick(list,r)
    local sum=0
    for _,e in ipairs(list) do sum=sum+e[2] end
    local at=r*sum
    for _,e in ipairs(list) do
        at=at-e[2]
        if at<0 then return e[1] end
    end
    return list[#list][1]
end

-- The boss of zone z (list.lua's) for a whole-number seed: body key and raid tier.
function D.draw(z,seed)
    local w={}
    for t,p in pairs(D.tiers(z.max,z.fixed)) do w[#w+1]={t,p} end
    table.sort(w,function(a,b) return a[1]<b[1] end)
    local t=pick(w,unit(seed,1))
    return pick(D.bodies(t),unit(seed,2)),t
end

-- The seed of a zone's boss: one per zone and rest period (the host's seed in Coop, the PC's own in single play),
-- so a zone's boss stays the same until it is killed and its rest is over. n: the kills of that zone so far.
function D.seed(base,zone_id,n)
    local h=base
    for i=1,#zone_id do h=(h*31+zone_id:byte(i))&0x7FFFFFFFFFFFFFFF end
    return (h*1000003+n)&0x7FFFFFFFFFFFFFFF
end
return D
