-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Copies Survival Protocol's tier abilities (SurvivalProtocol, here online/modes/sp/legacy/main.lua: TA.frenzy, taTick
-- and the Revenant blink loop). Schizo decided the port (2026-12-10); it falls under the SBO License.
-- fight/tiers/traits.lua: the tier traits of world tiers' raised enemies, each behind its own switch (sbo tiers trait
-- <name> on|off, this game launch). tiers.lua ticks it every 250 ms with paint.lua's records (each raised enemy this
-- game colours: its actor, tier, boss and whether it is still listed).
--   frenzy (tier 1, Swarmer): when one dies, the other tier 1 enemies within 20 m run 35 % faster for 6 s. On by
--     default. In a Coop session each game speeds up its own copies; both games give a spawn the same tier. A death is
--     one the native part saw (life 3) and lists in td= with the character's address: an enemy that leaves the list
--     alive (SB pooled or despawned it, a new group took its tier) starts no frenzy.
--   dash (tier 2, Rusher): every 8-12 s, from 10-30 m out, it jumps up to 9 m toward EVE (K2_TeleportTo), never while
--     it fights or runs a skill. Off by default until a game test.
--   blink (tier 6, Revenant): every 5-8 s it appears 2.6 m behind EVE, facing her (K2_TeleportTo). Floor tentacles
--     (CH_M_NA_14_*) stay put. Off by default until a game test.
--   stomp (tier 3, Brute): every 6-9 s with EVE within 7 m it stomps; EVE within 3.5 m loses 5 % of her HP.
--   quake (tier 5, Juggernaut): every 9-12 s with EVE within 12 m it starts a quake that lands 1.2 s later; EVE
--     within 5 m of it then loses 10 % of her HP. Both hurt through hurt.lua's rows (SP's RL_HZ_E_Hurt05 and
--     RL_HZ_E_Hurt10, copied). The distances are across. Both need the enemy in battle (IsBattle) and EVE's feet within
--     2 m of its feet, up or down (their capsules' bottoms): an idle enemy or one a floor below her does nothing. As in
--     SP, an enemy stuck within 1.5 m of one place for 10 s at its looks does nothing either. SP's warning effect,
--     dust and sound are not ported. Off by default until a game test.
--   split (tier 4, Splitter): one death in five bursts into two bodies at the body, facing EVE (split.lua: SB's own
--     DED_M_ClriketA_01, SP's split character). They stay plain: their key 0 makes EventSpawnId 0, which never rolls
--     (native/src/fight/tiers/tiers.h), so they get no tier colour, stats, speed, size, frenzy or pay. SP gave its
--     split bodies tier 1. A death is one td= lists, as for frenzy. Off by default until a game test.
-- The game's parts are reflection names UE4SS resolves (SB-Win64-Shipping.exe, build 26123051, strings): AActor
-- K2_GetActorLocation 0x1464d1560, K2_TeleportTo 0x1464d10e8, GetActorForwardVector 0x1464d16e0; ASBCharacter IsRunningSkill 0x145d96650, IsBattle
-- 0x145d96e38 (its native 0x14268a770 reads the character's +0x2a38, which 0x14227bb10 writes from
-- FSBActor::SetBattleMode 0x141a7db90); ACharacter CapsuleComponent (params 0x14651b690, name 0x1461471c8);
-- UCapsuleComponent GetScaledCapsuleHalfHeight 0x146510968 (native table entry 0x146511710).
-- dash, blink, stomp, quake and split are off in a Coop session, whatever their switch: each game would move or
-- measure its own copy of the enemy against its own EVE, or spawn bodies the other game does not have.
local Traits={
    NAMES={'frenzy','dash','blink','stomp','quake','split'},
    DEFAULT={frenzy=true,dash=false,blink=false,stomp=false,quake=false,split=false},
    SOLO={dash=true,blink=true,stomp=true,quake=true,split=true}, -- off in a Coop session
    SPLIT_CHANCE=0.2,         -- share of Splitter deaths that burst into two bodies
    DASH_MIN_M=10,            -- the Rusher dashes only from 10-30 m out
    DASH_MAX_M=30,
    DASH_STEP_M=9,            -- at most 9 m, never closer than 2.5 m
    DASH_GAP={8,12},          -- seconds to the next dash after a move
    DASH_RETRY_S=2,           -- after a refusal (it fights or runs a skill)
    BLINK_FIRST={3,7},        -- seconds to the Revenant's first blink
    BLINK_GAP={5,8},          -- seconds between two blinks
    BLINK_BACK_CM=260,        -- behind EVE
    BLINK_SIDE_CM=140,        -- spread across, -70 to 70 cm
    STOMP_M=7,                -- the Brute stomps with EVE this close
    STOMP_HIT_M=3.5,          -- and hurts her this close
    STOMP_GAP={6,9},
    QUAKE_M=12,               -- the Juggernaut starts a quake with EVE this close
    QUAKE_HIT_M=5,            -- and hurts her this close when it lands
    QUAKE_WAIT_S=1.2,         -- from its start to its landing
    QUAKE_GAP={9,12},
    UP_M=2,                   -- stomp and quake reach EVE only with her feet within 2 m of its feet, up or down
    STILL_CM=150,             -- an enemy that stays within 1.5 m of one place
    STILL_S=10,               -- for 10 s at its looks is stuck: no stomp, no quake (SP's rule)
    FRENZY_M=20,              -- metres
    FRENZY_MUL=1.35,
    FRENZY_S=6,
    FRENZY_GAP=1,             -- seconds between two frenzies
    SWARMER_SPEED=1.30,       -- tier 1's speed (body.lua)
}

-- o: {U=core.unreal, body (body.lua's), clock() seconds, coop() true in a Coop session, eve() EVE's pawn or nil,
-- random() in [0, 1), log(m), hurt (hurt.lua's: fire(word) true or false and why; nil: no stomp and no quake),
-- split (split.lua's: burst(at, yaw) the bodies asked (0 to 2) and why when under 2; nil: no split)}.
function Traits.new(o)
    local U=o.U
    local self={}
    local switch={}
    for k,v in pairs(Traits.DEFAULT) do switch[k]=v end
    local listed={}  -- by address: listed at the last tick
    local frenzy={}  -- by address: {actor, till}
    local frenzy_at=-math.huge
    local due={}     -- by address: when its next move may come (dash, blink, stomp, quake)
    local quakes={}  -- by address: {actor, at}: a quake started, landing at at
    local still={}   -- by address: {X, Y, Z, t}: where its stomp or quake looks found it since t
    local taken      -- the newest death number read from td=; nil: none read since the last stop

    function self.on(name)
        if not switch[name] then return false end
        return not (Traits.SOLO[name] and o.coop())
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
            if switch[name] and Traits.SOLO[name] and o.coop() then word=word..' (off in a Coop session)' end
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

    -- A fallen Splitter: one in five bursts, the two facing EVE (or its own way without her).
    local function burst(dead)
        if o.random()>=Traits.SPLIT_CHANCE then
            o.log('world tiers: split: a tier 4 enemy fell without splitting') return
        end
        local l=at(dead)
        if not l then return end
        local eve=o.eve()
        local e=eve and at(eve)
        local yaw=e and math.deg(math.atan(e.Y-l.Y,e.X-l.X)) or 0
        local n,why=o.split.burst(l,yaw)
        o.log('world tiers: split: a tier 4 enemy burst into '
            ..(n==2 and 'two' or n..' of 2 (not spawned: '..tostring(why)..')'))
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

    local function gap(g) return g[1]+o.random()*(g[2]-g[1]) end
    local function hurt(word,why)
        local ok,said=o.hurt.fire(word)
        o.log('world tiers: '..word..': '..why..(ok and '' or ' (not fired: '..tostring(said)..')'))
    end
    -- The height of an actor's feet (its capsule's bottom, cm) with its capsule's centre at l, or nil.
    local function feet(actor,l)
        local ok,h=pcall(function() return actor.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
        return ok and type(h)=='number' and l.Z-h or nil
    end
    -- EVE's distance across in metres from actor, or nil: no EVE, or her feet UP_M or more above or below its feet.
    local function eve_m(actor)
        local eve=o.eve()
        local l,e=at(actor),eve and at(eve)
        if not (l and e) then return nil end
        local a,b=feet(actor,l),feet(eve,e)
        if not (a and b) or math.abs(a-b)>=Traits.UP_M*100 then return nil end
        return metres(l,e)
    end
    local function fighting(actor)
        local ok,r=pcall(function() return actor:IsBattle()==true end)
        return ok and r
    end
    -- How long r's enemy stayed within STILL_CM of one place at its looks (SP's rlStillFor).
    local function still_for(r,now)
        local l=at(r.actor)
        if not l then return 0 end
        local s=still[r.address]
        if not s or (l.X-s.X)^2+(l.Y-s.Y)^2+(l.Z-s.Z)^2>Traits.STILL_CM^2 then
            still[r.address]={X=l.X,Y=l.Y,Z=l.Z,t=now}
            return 0
        end
        return now-s.t
    end
    -- EVE's distance for a stomp or a quake of r's enemy, or nil: stuck, not in battle or EVE out of reach.
    local function reach(r,now)
        if still_for(r,now)>=Traits.STILL_S or not fighting(r.actor) then return nil end
        return eve_m(r.actor)
    end
    local function stomp(r,now)
        local d=due[r.address]
        if not d then due[r.address]=now+1.5+o.random()*2.5 return end
        if now<d then return end
        local m=reach(r,now)
        if not m or m>=Traits.STOMP_M then due[r.address]=now+1 return end
        due[r.address]=now+gap(Traits.STOMP_GAP)
        if m<Traits.STOMP_HIT_M then hurt('stomp',('a tier 3 enemy stomped %.1f m from EVE'):format(m)) end
    end
    local function quake(r,now)
        local d=due[r.address]
        if not d then due[r.address]=now+1.5+o.random()*2.5 return end
        if now<d or quakes[r.address] then return end
        local m=reach(r,now)
        if not m or m>=Traits.QUAKE_M then due[r.address]=now+1 return end
        due[r.address]=now+gap(Traits.QUAKE_GAP)
        quakes[r.address]={actor=r.actor,at=now+Traits.QUAKE_WAIT_S}
    end
    -- A quake lands when due, if its enemy is still listed and there; one whose enemy fell or left does nothing.
    local function land(now)
        for address,q in pairs(quakes) do
            if now>=q.at then
                quakes[address]=nil
                if listed[address] and U.valid(q.actor) and self.on('quake') then
                    local m=eve_m(q.actor)
                    if m and m<Traits.QUAKE_HIT_M then
                        hurt('quake',('a tier 5 enemy quaked %.1f m from EVE'):format(m))
                    end
                end
            end
        end
    end

    -- The addresses of died ({seq, addr} each, tiers.lua's td=) that died since the last tick. The first tick after a
    -- stop takes the deaths listed then as old.
    local function new_deaths(died)
        local out,top={},taken
        for _,d in ipairs(died or {}) do
            if taken and d.seq>taken then out[d.addr]=true end
            if not top or d.seq>top then top=d.seq end
        end
        taken=top or 0
        return out
    end

    -- records: paint.lua's, {address, actor, tier, boss, listed} each; died: tiers.lua's deaths from td=.
    function self.tick(records,died)
        local now=o.clock()
        local dead=new_deaths(died)
        for address,f in pairs(frenzy) do if now>=f.till then end_frenzy(address) end end
        local seen={}
        for _,r in ipairs(records) do
            seen[r.address]=true
            -- A tier 1 enemy listed before and not now, its death read: it fell (a freed actor left out of sight: no
            -- frenzy).
            if r.tier==1 and not r.boss and listed[r.address] and not r.listed and dead[r.address] and U.valid(r.actor)
                and self.on('frenzy') then
                pcall(fell,r.actor,records)
            end
            if r.tier==4 and not r.boss and listed[r.address] and not r.listed and dead[r.address] and U.valid(r.actor)
                and o.split and self.on('split') then
                pcall(burst,r.actor)
            end
            listed[r.address]=r.listed or nil
            if not r.boss and r.listed and U.valid(r.actor) then
                if r.tier==2 and self.on('dash') then dash(r,now)
                elseif r.tier==3 and o.hurt and self.on('stomp') then stomp(r,now)
                elseif r.tier==5 and o.hurt and self.on('quake') then quake(r,now)
                elseif r.tier==6 and self.on('blink') then blink(r,now) end
            end
        end
        for address in pairs(listed) do if not seen[address] then listed[address]=nil end end
        for address in pairs(due) do if not listed[address] then due[address]=nil end end
        for address in pairs(still) do if not listed[address] then still[address]=nil end end
        land(now)
    end
    -- sbo off, tiers off, a fault: every frenzy ends.
    function self.stop()
        for address in pairs(frenzy) do end_frenzy(address) end
        listed,due,quakes,still,taken={},{},{},{},nil
    end
    return self
end

return Traits
