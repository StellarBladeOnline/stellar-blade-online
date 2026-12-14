-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world.raids' copy of fight/tiers/traits.lua's blink, with its test: the boss comes from zones/paint.lua's actors(), no
-- tier check, and a break in the ticks starts the first wait again. That trait copies Survival Protocol's Revenant.
-- world/raids/zones/blink.lua: the boss of a god spot appears 2.6 m behind EVE, facing her, every 5-8 s
-- (K2_TeleportTo), the first time 3-7 s after it is seen. Floor tentacles (CH_M_NA_14_*) stay put. zones/flow.lua
-- ticks it only while that boss is up and the game runs. Not tested in game in the middle of a boss's skill or phase.
-- The game's parts are reflection names UE4SS resolves (SB-Win64-Shipping.exe, build 26123051, strings): AActor
-- K2_GetActorLocation 0x1464d1560, K2_TeleportTo 0x1464d10e8, GetActorForwardVector 0x1464d16e0.
-- SIDE_CM is the whole width: 70 cm to either side. The boss keeps its own height.
local Blink={FIRST={3,7},GAP={5,8},BACK_CM=260,SIDE_CM=140,BREAK_S=2}

-- o: {U=core.unreal, clock() seconds, eve() EVE's pawn or nil, random() in [0, 1), log(m)}.
function Blink.new(o)
    local self={}
    local due={} -- by address: when its next blink may come
    local last=-math.huge
    local function at(actor)
        local ok,l=pcall(function() return actor:K2_GetActorLocation() end)
        return ok and l or nil
    end
    local function wait(range) return range[1]+o.random()*(range[2]-range[1]) end
    local function blink(b,now)
        local d=due[b.address]
        if not d then
            local ok,name=pcall(function() return b.actor:GetClass():GetFName():ToString() end)
            if ok and tostring(name):find('^CH_M_NA_14_') then due[b.address]=math.huge return end
            due[b.address]=now+wait(Blink.FIRST)
            return
        end
        local eve=o.eve()
        if now<d or not eve then return end
        due[b.address]=now+wait(Blink.GAP)
        local l,e=at(b.actor),at(eve)
        local okf,f=pcall(function() return eve:GetActorForwardVector() end)
        if not (l and e and okf and f) then return end
        local side,back=(o.random()-0.5)*Blink.SIDE_CM,Blink.BACK_CM
        local to={X=e.X-f.X*back-f.Y*side,Y=e.Y-f.Y*back+f.X*side,Z=l.Z}
        local ok,moved=pcall(function()
            return b.actor:K2_TeleportTo(to,{Pitch=0.0,Yaw=math.deg(math.atan(e.Y-to.Y,e.X-to.X)),Roll=0.0})
        end)
        if ok and moved then o.log('raid zone: the god spot boss blinks behind EVE') end
    end
    -- bosses: {{address, actor}} (zones/paint.lua's actors()), every 250 ms while they are up.
    function self.tick(bosses)
        local now=o.clock()
        if now-last>Blink.BREAK_S then due={} end -- Another fight: SB uses a pooled address again.
        last=now
        for _,b in ipairs(bosses) do if o.U.valid(b.actor) then blink(b,now) end end
    end
    return self
end
return Blink
