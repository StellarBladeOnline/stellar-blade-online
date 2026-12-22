-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/voice/mouth.lua: Lily's mouth while a line of hers plays. mouths.lua holds one string for each wave, a
-- digit 0 (shut) to 9 (wide) for each 1/RATE s, written by tools/tour/lily_voice/build.py from the wave's loudness.
-- Each frame of a line the digits give the opening, eased, and SHAPES the weights of her face's mouth shapes (the
-- morph targets SBO_Lily_Artemis_Face has under SB's names). Her face follows her body's pose. A following face adds
-- its own weights last (USkeletalMeshComponent::UpdateSlaveComponent 0x144116570, Ghidra on build 26123051, 21 December
-- 2026). The per-frame loop runs from a line's start until her mouth is shut again, never while she is silent.
local Mouth={RATE=30,OPEN=0.04,SHUT=0.09,BEAT=0.9,DONE=0.01}
-- name, its weight all through a line, what a full opening adds. The mix is that of SB's own talk clip of her
-- (Lily_Facial_Idle_Chat: jaw_open up to 0.34, the lower lip about 0.11+1.2 jaw, the stretch about 0.14+0.73 jaw). Its
-- jaw is hard to see from EVE's camera (seen in game on 21 December 2026), so the jaw opens as far as in Adam's and
-- EVE's (0.61 and 0.65).
Mouth.SHAPES={{'jaw_open',0,0.6},{'jaw_thrust',0,0.2},{'lowerLip_down_left',0.1,0.5},{'lowerLip_down_right',0.1,0.5},
    {'lip_stretch_left',0.1,0.25},{'lip_stretch_right',0.1,0.25}}
Mouth.PUCKER={'lip_pucker',0.2} -- Its own slow beat, BEAT times a second: in SB's clip it does not follow the jaw.
-- The opening, 0 to 1, at t s of curve: between two digits the part of the way. 0 outside of it.
function Mouth.level(curve,t)
    local x=t*Mouth.RATE
    local i=math.floor(x)
    local a,b=curve:byte(i+1),curve:byte(i+2)
    if t<0 or not a then return 0 end
    a,b=(a-48)/9,b and (b-48)/9 or 0
    return a+(b-a)*(x-i)
end
-- v moved to `to` for dt s with the time constant tau.
local function ease(v,to,dt,tau) return to+(v-to)*math.exp(-dt/tau) end
-- o: face() her face component while she stands, else nil; set(face,name,weight); loop(f) calls f each frame until it
-- returns true; now() in s; log(line).
function Mouth.new(o)
    local self={}
    local curve,from,last=nil,0,0
    local open,lip=0,0 -- The opening, and the weight of what holds all through a line.
    local running,told=false,false
    local function step()
        local t=o.now()
        local dt=math.max(0,t-last)
        last=t
        if curve and (t-from)*Mouth.RATE>=#curve then curve=nil end
        local face=o.face()
        if not face then -- Her body may still come during the line.
            open,lip=0,0
            return not curve
        end
        local to=curve and Mouth.level(curve,t-from) or 0
        open=ease(open,to,dt,to>open and Mouth.OPEN or Mouth.SHUT)
        lip=ease(lip,curve and 1 or 0,dt,Mouth.SHUT)
        local over=not curve and open<Mouth.DONE and lip<Mouth.DONE
        if over then open,lip=0,0 end
        for _,s in ipairs(Mouth.SHAPES) do o.set(face,s[1],s[2]*lip+s[3]*open) end
        o.set(face,Mouth.PUCKER[1],Mouth.PUCKER[2]*lip*(1+math.sin(2*math.pi*Mouth.BEAT*(t-from)))/2)
        return over
    end
    local function frame()
        local ok,over=pcall(step)
        if not ok and not told then
            told=true
            o.log('mouth: '..tostring(over))
        end
        if ok and not over then return false end
        curve,open,lip,running=nil,0,0,false
        return true
    end
    -- Starts the line of curve c (nil: no line, her mouth shuts).
    function self.say(c)
        curve,from=c,o.now()
        if running or not c then return end
        running,last=true,from
        o.loop(frame)
    end
    return self
end
return Mouth
