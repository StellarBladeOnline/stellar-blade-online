-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story.adam's copy of online/tour/voice/mouth.lua (Lily's), with Adam's shapes and a mouth made from the text.
-- story/adam/talk/mouth.lua: Adam's mouth while a line of his shows. Its opening is a digit 0 (shut) to 9 (wide) for
-- each PER s of the line. voice/mouths.lua has the digits of each wave. of() makes them from the letters for a line
-- with no wave: one a byte, as talk.lua gives a line PER s for each byte. Each frame
-- of a line the digits give the opening, eased, and SHAPES the weights of his face's mouth shapes (the morph targets of
-- CH_NPC_Adam_01_Face_Jali). His face follows his body's pose. A following face adds its own weights last
-- (USkeletalMeshComponent::UpdateSlaveComponent 0x144116570, Ghidra on build 26123051, 21 December 2026). The per-frame
-- loop runs from a line's start until his mouth is shut again, never while he is silent.
local Mouth={RATE=1/require('story.adam.talk.talk').PER,OPEN=0.05,SHUT=0.09,BEAT=0.9,DONE=0.01}
-- name, its weight all through a line, what a full opening adds. From SB's own talk clip of him (jaw_open up to 0.6).
Mouth.SHAPES={{'jaw_open',0,0.6},{'jaw_thrust',0,0.1},{'lowerLip_down_left',0.1,0.15},{'lowerLip_down_right',0.1,0.15},
    {'lip_stretch_left',0.05,0.07},{'lip_stretch_right',0.05,0.07}}
Mouth.PUCKER={'lip_pucker',0.2} -- Its own slow beat, BEAT times a second.
-- The digits of a text, one a byte. Latin letters by what the mouth does for them; a letter of another script opens
-- on its first byte and closes over the bytes after it.
local LATIN={a='8',e='6',i='5',o='7',u='4',y='4',b='0',m='0',p='0',f='1',v='1'}
function Mouth.of(text)
    return (text:lower():gsub('[%z\1-\255]',function(c)
        if c:byte()>=0xC0 then return '7' end
        if c:byte()>=0x80 then return '3' end
        return LATIN[c] or c:find('%a') and '2' or '0'
    end))
end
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
-- o: face() his face component while he stands, else nil; set(face,name,weight); loop(f) calls f each frame until it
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
        if not face then -- His body may still come during the line.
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
    -- Starts the line of curve c (nil: no line, his mouth shuts).
    function self.say(c)
        curve,from=c,o.now()
        if running or not c then return end
        running,last=true,from
        o.loop(frame)
    end
    return self
end
return Mouth
