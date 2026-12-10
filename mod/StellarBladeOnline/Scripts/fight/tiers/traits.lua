-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Copies Survival Protocol's tier abilities (SurvivalProtocol, here online/modes/sp/legacy/main.lua: TA.frenzy, taTick
-- and the Revenant blink loop). Schizo decided the port (2026-12-10); it falls under the SBO License.
-- fight/tiers/traits.lua: the tier traits of world tiers' raised enemies, each behind its own switch (sbo tiers trait
-- <name> on|off, this game launch). tiers.lua ticks it every 250 ms with paint.lua's records (each raised enemy this
-- game colours: its actor, tier, boss and whether it is still listed).
--   frenzy (tier 1, Swarmer): when one falls, the other tier 1 enemies within 20 m run 35 % faster for 6 s. On by
--     default. In a Coop session each game speeds up its own copies; both games give a spawn the same tier.
-- A trait that moves an enemy is off in a Coop session, whatever its switch: each game would move its copy toward its
-- own EVE. Not ported: Brute's stomp and Juggernaut's quake hurt EVE through SP's zone event rows (RL_HZ_E_Hurt05 and
-- 10) and Splitter spawns SP's RL_SPLIT rows in SP's arenas. Those rows are in SP's pak only.
local Traits={
    NAMES={'frenzy'},
    DEFAULT={frenzy=true},
    MOVES={},                 -- traits that move an enemy: off in a Coop session
    FRENZY_M=20,              -- metres
    FRENZY_MUL=1.35,
    FRENZY_S=6,
    FRENZY_GAP=1,             -- seconds between two frenzies
    SWARMER_SPEED=1.30,       -- tier 1's speed (body.lua)
}

-- o: {U=core.unreal, body (body.lua's), clock() seconds, coop() true in a Coop session, eve() EVE's pawn or nil,
-- random() in [0, 1), log(m)}.
function Traits.new(o)
    local U=o.U
    local self={}
    local switch={}
    for k,v in pairs(Traits.DEFAULT) do switch[k]=v end
    local listed={}  -- by address: listed at the last tick
    local frenzy={}  -- by address: {actor, till}
    local frenzy_at=-math.huge

    function self.on(name)
        if not switch[name] then return false end
        return not (Traits.MOVES[name] and o.coop())
    end
    function self.set(name,on)
        if switch[name]==nil then return false,'Use: sbo tiers trait <'..table.concat(Traits.NAMES,'|')..'> <on|off>' end
        switch[name]=on==true
        return true
    end
    function self.state()
        local parts={}
        for _,name in ipairs(Traits.NAMES) do
            local word=switch[name] and 'on' or 'off'
            if switch[name] and Traits.MOVES[name] and o.coop() then word=word..' (off in a Coop session)' end
            parts[#parts+1]=name..' '..word
        end
        return 'traits: '..table.concat(parts,', ')
    end

    local function at(actor)
        local ok,l=pcall(function() return actor:K2_GetActorLocation() end)
        return ok and l or nil
    end
    local function metres(a,b) return math.sqrt((a.X-b.X)^2+(a.Y-b.Y)^2)/100 end
    local function end_frenzy(address)
        local f=frenzy[address]
        frenzy[address]=nil
        if f and U.valid(f.actor) then o.body.speed(f.actor,nil) end
    end
    local function fell(dead,records)
        local now=o.clock()
        if now-frenzy_at<Traits.FRENZY_GAP then return end
        local l0=at(dead)
        if not l0 then return end
        frenzy_at=now
        local n=0
        for _,r in ipairs(records) do
            if r.listed and r.tier==1 and r.actor~=dead and U.valid(r.actor) then
                local l=at(r.actor)
                if l and metres(l,l0)<Traits.FRENZY_M then
                    o.body.speed(r.actor,Traits.SWARMER_SPEED*Traits.FRENZY_MUL)
                    frenzy[r.address]={actor=r.actor,till=now+Traits.FRENZY_S}
                    n=n+1
                end
            end
        end
        if n>0 then o.log('world tiers: frenzy: a tier 1 enemy fell, '..n..' nearby faster for '..Traits.FRENZY_S..' s') end
    end

    -- records: paint.lua's, {address, actor, tier, boss, listed} each.
    function self.tick(records)
        local now=o.clock()
        for address,f in pairs(frenzy) do if now>=f.till then end_frenzy(address) end end
        local seen={}
        for _,r in ipairs(records) do
            seen[r.address]=true
            -- A tier 1 enemy listed before and not now: it fell (a freed actor left out of sight: no frenzy).
            if r.tier==1 and not r.boss and listed[r.address] and not r.listed and U.valid(r.actor)
                and self.on('frenzy') then
                pcall(fell,r.actor,records)
            end
            listed[r.address]=r.listed or nil
        end
        for address in pairs(listed) do if not seen[address] then listed[address]=nil end end
    end
    -- sbo off, tiers off, a fault: every frenzy ends.
    function self.stop()
        for address in pairs(frenzy) do end_frenzy(address) end
        listed={}
    end
    return self
end

return Traits
