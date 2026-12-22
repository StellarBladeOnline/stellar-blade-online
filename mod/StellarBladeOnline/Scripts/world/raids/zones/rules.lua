-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/rules.lua: the open-world raid zones' numbers, as Schizo approved them on 2026-12-09, the pay
-- apart: the review of pull request 67 set it. No entry price. A kill pays 5 x tier for the first kill of that zone
-- on a day, else 2 x tier. A zone rests 900 s of real time after a kill. The boss shows when EVE comes within CORE m
-- of the zone's spot and goes back when she is farther than LEASH m. Spots stand at least APART m from each other
-- (Schizo kept W4 197 m from W1 on 2026-12-09). CORE and LEASH together are APART at most: EVE leaves one zone's
-- leash before she enters another's core. SB updates no actor farther than 100 m from its camera
-- (Actor_UpdateDistance, default 10000 cm at 0x146d32420, build 26123051), so CORE stays below that. Within WARM m
-- the boss's blueprint class loads ahead of the spawn; nearer than CLOSE m the spawn waits for it no more. With a
-- difficulty tier (story.escalation, every coop save it can read) open_reward() pays instead: by the lower of the boss's and EVE's tier, 50 % one
-- tier below her and 20 % further below, CAP x her tier a day from all zones. Pure.
local Z={CAP=100,FIRST=5,LATER=2,REST=900,CORE=90,LEASH=100,APART=190,WARM=160,CLOSE=60}

-- The seeds a kill of raid tier t pays (first: no kill of that zone yet that day), or nil for a bad tier.
function Z.reward(t,first)
    local n=math.type(t) and math.tointeger(t)
    if not n or n<1 or n>6 then return nil end
    return n*(first and Z.FIRST or Z.LATER)
end

-- The seeds a kill of raid tier t pays at difficulty tier own (0 counts as 1), or nil for a bad tier. got:
-- the seeds the zones paid that day already. The last kill of a day pays what the cap leaves, the next ones 0.
function Z.open_reward(t,own,first,got)
    own=math.max(own,1)
    local full=Z.reward(math.min(t,own),first)
    if not full then return nil end
    local below=own-t
    if below==1 then full=full//2 elseif below>=2 then full=full//5 end
    return math.max(0,math.min(math.max(full,1),Z.CAP*own-got))
end

-- Metres between two {x, y, z} places in cm, on the ground plane.
function Z.metres(a,b)
    local dx,dy=(a[1]-b[1])/100,(a[2]-b[2])/100
    return math.sqrt(dx*dx+dy*dy)
end
return Z
