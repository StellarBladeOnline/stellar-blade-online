-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/home.lua: a raid boss that strays comes back to the spot it was first seen at. The Elder Naytiba's
-- phase change (its skill M_ElderPhase2_KillRoutine) flies it to a place of its story arena: 824 m away on the
-- Wasteland, where it stands for good. A boss farther than FAR_M from its spot, on the ground plan, for STAY s in a row
-- is put back with K2_TeleportTo (0x1464d10e8, build 26123051, as zones/blink.lua), LIFT_CM over the spot, again every
-- AGAIN s while the game refuses. EVE more than 100 m from the spot ends the fight (rules.lua's LEASH), so no boss in
-- her reach is that far.
local Home={FAR_M=150,STAY=5,AGAIN=3,LIFT_CM=150,BREAK_S=2}

-- o: {U=core.unreal, clock() seconds, log(m)}.
function Home.new(o)
    local self={}
    local spots={} -- by address: {at, due: when it goes back, nil while it is near}
    local last=-math.huge
    local function tick(b,now)
        local ok,l=pcall(function() return b.actor:K2_GetActorLocation() end)
        if not ok or not l then return end
        local s=spots[b.address]
        if not s then spots[b.address]={at={X=l.X,Y=l.Y,Z=l.Z+Home.LIFT_CM}} return end
        local far=math.sqrt((l.X-s.at.X)^2+(l.Y-s.at.Y)^2)/100
        if far<=Home.FAR_M then s.due=nil return end
        s.due=s.due or now+Home.STAY
        if now<s.due then return end
        s.due=now+Home.AGAIN
        local okt,moved=pcall(function() return b.actor:K2_TeleportTo(s.at,{Pitch=0.0,Yaw=0.0,Roll=0.0}) end)
        o.log(string.format('raid zone: the boss strayed %d m: %s',math.floor(far),
            okt and moved and 'put back at its spot' or 'the game refused to put it back'))
    end
    -- bosses: {{address, actor}} (zones/paint.lua's actors()), each pass.
    function self.tick(bosses)
        local now=o.clock()
        if #bosses==0 then return end
        if now-last>Home.BREAK_S then spots={} end -- Another fight: SB uses a pooled address again.
        last=now
        for _,b in ipairs(bosses) do if o.U.valid(b.actor) then tick(b,now) end end
    end
    return self
end
return Home
