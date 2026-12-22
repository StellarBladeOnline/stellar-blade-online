-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/missions/pick.lua: the mission pick of Adam's page, pure. The tier the squad can play is the lowest of the
-- members' highest open tiers (common_tier). A mission at tier t is done, open or locked; locked names the mission to
-- finish first: the one before it, mission 12 for the finales (story.escalation's rule, read through its open()).
local Pick={COUNT=15,FINALE=13}
-- tops: each member's highest open tier, n members (tops.n, else #tops). nil when one has none or there is none.
function Pick.common_tier(tops)
    local low=nil
    for i=1,tops.n or #tops do
        local t=tops[i]
        if not t then return nil end
        low=math.min(low or t,t)
    end
    return low
end
-- Tier t stepped by dir within 1..max: the new tier, or nil and 'low' or 'high'.
function Pick.step(t,dir,max)
    local n=t+dir
    if n<1 then return nil,'low' end
    if n>max then return nil,'high' end
    return n
end
-- Mission i at tier t: 'done', 'open' or 'locked' and the mission to finish first. o: open(i) (true, or false and why),
-- done_at(i,t).
function Pick.state(i,t,o)
    if o.done_at(i,t) then return 'done' end
    if o.open(i) then return 'open' end
    return 'locked',i>=Pick.FINALE and Pick.FINALE-1 or i-1
end
-- What counts at tier t: missions 1 to 12 done, and one for the finales however many are done. FINALE clears a tier.
function Pick.clears(t,o)
    local n,finale=0,0
    for i=1,Pick.COUNT do
        if o.done_at(i,t) then
            if i<Pick.FINALE then n=n+1 else finale=1 end
        end
    end
    return n+finale
end
return Pick
