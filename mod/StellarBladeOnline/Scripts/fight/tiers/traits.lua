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
--   dash (tier 2, Rusher): every 8-12 s, from 10-30 m out, it jumps up to 9 m toward EVE (K2_TeleportTo), never while
--     it fights or runs a skill. Off by default until a game test.
--   blink (tier 6, Revenant): every 5-8 s it appears 2.6 m behind EVE, facing her (K2_TeleportTo). Floor tentacles
--     (CH_M_NA_14_*) stay put. Off by default until a game test.
-- The game's parts are reflection names UE4SS resolves (SB-Win64-Shipping.exe, build 26123051, strings): AActor
-- K2_GetActorLocation 0x1464d1560, K2_TeleportTo 0x1464d10e8, GetActorForwardVector 0x1464d16e0; ASBCharacter IsRunningSkill 0x145d96650, IsBattle
-- 0x145d96e38.
-- A trait that moves an enemy is off in a Coop session, whatever its switch: each game would move its copy toward its
-- own EVE. Not ported: Brute's stomp and Juggernaut's quake hurt EVE through SP's zone event rows (RL_HZ_E_Hurt05 and
-- 10) and Splitter spawns SP's RL_SPLIT rows in SP's arenas. Those rows are in SP's pak only.
local Traits={
    NAMES={'frenzy','dash','blink'},
    DEFAULT={frenzy=true,dash=false,blink=false},
    MOVES={dash=true,blink=true},        -- traits that move an enemy: off in a Coop session
    DASH_MIN_M=10,            -- the Rusher dashes only from 10-30 m out
    DASH_MAX_M=30,
    DASH_STEP_M=9,            -- at most 9 m, never closer than 2.5 m
    DASH_GAP={8,12},          -- seconds to the next dash after a move
    DASH_RETRY_S=2,           -- after a refusal (it fights or runs a skill)
    BLINK_FIRST={3,7},        -- seconds to the Revenant's first blink
    BLINK_GAP={5,8},          -- seconds between two blinks
    BLINK_BACK_CM=260,        -- behind EVE
    BLINK_SIDE_CM=140,        -- spread across, -70 to 70 cm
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
    local due={}     -- by address: when its next move may come (dash)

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

    local function busy(actor)
        local ok,r=pcall(function() return actor:IsRunningSkill()==true or actor:IsBattle()==true end)
        return not ok or r
    end
    local function dash(r,now)
        local eve=o.eve()
        local d=due[r.address]
        if not d then due[r.address]=now+1.5+o.random()*2.5 return end
        if now<d or not eve then return end
        local l,e=at(r.actor),at(eve)
        if not (l and e) then return end
        local m=metres(l,e)
        if m<=Traits.DASH_MIN_M or m>=Traits.DASH_MAX_M then due[r.address]=now+1 return end
        if busy(r.actor) then due[r.address]=now+Traits.DASH_RETRY_S return end
        local step=math.min(m-2.5,Traits.DASH_STEP_M)*100
        local dx,dy=(e.X-l.X)/(m*100),(e.Y-l.Y)/(m*100)
        local ok,moved=pcall(function()
            return r.actor:K2_TeleportTo({X=l.X+dx*step,Y=l.Y+dy*step,Z=l.Z+20},
                {Pitch=0.0,Yaw=math.deg(math.atan(dy,dx)),Roll=0.0})
        end)
        if ok and moved then
            due[r.address]=now+Traits.DASH_GAP[1]+o.random()*(Traits.DASH_GAP[2]-Traits.DASH_GAP[1])
            o.log(('world tiers: dash: a tier 2 enemy %.0f m closer'):format(step/100))
        else
            due[r.address]=now+Traits.DASH_RETRY_S
        end
    end

    local function blink(r,now)
        local d=due[r.address]
        if not d then
            local ok,name=pcall(function() return r.actor:GetClass():GetFName():ToString() end)
            if ok and tostring(name):find('^CH_M_NA_14_') then due[r.address]=math.huge return end
            due[r.address]=now+Traits.BLINK_FIRST[1]+o.random()*(Traits.BLINK_FIRST[2]-Traits.BLINK_FIRST[1])
            return
        end
        local eve=o.eve()
        if now<d or not eve then return end
        due[r.address]=now+Traits.BLINK_GAP[1]+o.random()*(Traits.BLINK_GAP[2]-Traits.BLINK_GAP[1])
        local l,e=at(r.actor),at(eve)
        local okf,f=pcall(function() return eve:GetActorForwardVector() end)
        if not (l and e and okf and f) then return end
        local side=(o.random()-0.5)*Traits.BLINK_SIDE_CM
        local back=Traits.BLINK_BACK_CM
        local to={X=e.X-f.X*back-f.Y*side,Y=e.Y-f.Y*back+f.X*side,Z=l.Z}
        local ok,moved=pcall(function()
            return r.actor:K2_TeleportTo(to,{Pitch=0.0,Yaw=math.deg(math.atan(e.Y-to.Y,e.X-to.X)),Roll=0.0})
        end)
        if ok and moved then o.log('world tiers: blink: a tier 6 enemy behind EVE') end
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
            if not r.boss and r.listed and U.valid(r.actor) then
                if r.tier==2 and self.on('dash') then dash(r,now)
                elseif r.tier==6 and self.on('blink') then blink(r,now) end
            end
        end
        for address in pairs(listed) do if not seen[address] then listed[address]=nil end end
        for address in pairs(due) do if not listed[address] then due[address]=nil end end
    end
    -- sbo off, tiers off, a fault: every frenzy ends.
    function self.stop()
        for address in pairs(frenzy) do end_frenzy(address) end
        listed,due={},{}
    end
    return self
end

return Traits
