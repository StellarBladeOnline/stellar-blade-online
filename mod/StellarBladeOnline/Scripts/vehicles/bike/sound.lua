-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The bike's sounds while EVE rides: the engine, the wind and the tyre skid as loops whose volume and pitch follow the
-- ride, and one-shots for the start, a landing and a hit. The sounds are the kit pak's (tools/bike/kit_pak.py:
-- zSBO_BikeKit_P, /Game/Mods/SBO_Bike/Sound/), from Eve On Wheels 2.5.0. Without that pak the bike rides silent and
-- the log says so once a ride.
-- The engine: revs from the speed through five gears (up at 8200, down at 3800), eased at 10 a second; at full revs
-- in the air with the throttle open; from the speed alone in reverse. Three loops cross-fade over the revs, each
-- pitched by revs over its own recorded revs; the throttle sets the load (45% shut, 100% open, half for a moment at a
-- shift). The wind grows with the speed up to 39 m/s; the skid follows the model's skid (vehicles/bike/model.lua),
-- eased at 12 a second. A loop under 2% of its volume is paused. A landing faster than 250 cm/s down plays BC_Land,
-- louder with the fall. A hit that loses 250 cm/s or more plays BC_Scrape when the bike kept half of its speed or more
-- (it slid along), else BC_Hit, BC_Crash1 from 900 cm/s lost and BC_Crash3 from 1400.
-- The game calls are the caller's (vehicles/bike/wiring.lua): this file holds the rules, without a game call;
-- tests/lua/vehicles/bike/sound_test.lua covers it with lua5.4 alone.
-- Parts of this file adapt Eve On Wheels 2.5.0 by dCharisma1 (nexusmods.com/stellarblade/mods/4165), used with his
-- written consent (NOTICE). They are licensed here under the SBO License 1.0 or any later version the Licensor
-- publishes.
local Sound={}
Sound.DIR='/Game/Mods/SBO_Bike/Sound/'
-- His engine layers: the loop, the revs it was recorded at, the revs where it fades in (from, full) and out (from,
-- gone).
local LAYERS={{'BC_Eng0',2400,0,0,2800,4600},{'BC_Eng2',4400,2800,4600,5600,7400},
    {'BC_Eng5',6400,5600,7400,99999,99999}}
local GEARS={0.25,0.45,0.65,0.85,1.05} -- Each gear's share of the top speed at full revs.
local IDLE,MAX,UP,DOWN,REVERSE_TOP=1200,9000,8200,3800,300
local ENGINE,WIND,SKID,HIT=0.8,0.5,0.6,0.55 -- His volumes.
local SILENT=0.02
local LAND_FROM,HIT_FROM,CRASH,HARD_CRASH,SLID=250,250,900,1400,0.5
-- Every sound the ride plays, by name.
Sound.NAMES={'BC_Eng0','BC_Eng2','BC_Eng5','BC_Wind','BC_Skid','BC_Start','BC_Land','BC_Hit','BC_Crash1','BC_Crash3',
    'BC_Scrape'}
function Sound.path(name) return Sound.DIR..name..'.'..name end
function Sound.paths()
    local out={}
    for i,n in ipairs(Sound.NAMES) do out[i]=Sound.path(n) end
    return out
end

local function clamp(x,a,b) return math.max(a,math.min(b,x)) end
-- His smoothstep from a to b.
local function smooth(a,b,x)
    if b<=a then return x>=b and 1 or 0 end
    local t=clamp((x-a)/(b-a),0,1)
    return t*t*(3-2*t)
end

-- One frame of the loops' mix. st: the caller's table for the ride. look: vehicles/bike/drive.lua's ({v, top,
-- throttle, skid, air, reverse, dt}). Returns {{name, volume, pitch}, ...} for the three engine layers, the wind and
-- the skid. Adapted from Eve On Wheels' SoundUpdate (handling.lua).
function Sound.mix(st,look)
    local dt=look.dt or 0
    local av,top,thr=math.abs(look.v or 0),math.max(look.top or 1,1),look.throttle or 0
    local gear=st.gear or 1
    local function revs(g) return IDLE+(MAX-IDLE)*av/(top*GEARS[g]) end
    local target
    if look.reverse then
        gear,target=1,IDLE+av/REVERSE_TOP*1500
    elseif look.air and thr>0.3 then
        target=MAX
    else
        target=revs(gear)
        if target>UP and gear<#GEARS then gear,st.shift=gear+1,0.15
        elseif target<DOWN and gear>1 then gear,st.shift=gear-1,0.1 end
        target=math.min(revs(gear),MAX)
    end
    st.gear=gear
    st.rpm=(st.rpm or IDLE)+(target-(st.rpm or IDLE))*math.min(10*dt,1)
    st.shift=math.max((st.shift or 0)-dt,0)
    local load=(0.45+0.55*thr)*(st.shift>0 and 0.5 or 1)
    local out={}
    for _,l in ipairs(LAYERS) do
        out[#out+1]={l[1],ENGINE*load*smooth(l[3],l[4],st.rpm)*(1-smooth(l[5],l[6],st.rpm)),st.rpm/l[2]}
    end
    local sp=clamp(av/3000,0,1.3)
    out[#out+1]={'BC_Wind',WIND*sp^1.5,0.8+0.5*sp}
    st.skid=(st.skid or 0)+((look.skid or 0)-(st.skid or 0))*math.min(12*dt,1)
    out[#out+1]={'BC_Skid',SKID*st.skid,0.9+0.2*sp}
    return out
end
-- The one-shots of a frame's events: {{name, volume, pitch}, ...}. look.land: the fall speed at a landing (cm/s);
-- look.hit: {loss (cm/s), kept (the share of the speed left)}. Adapted from Eve On Wheels' landing and obstacle
-- sounds (handling.lua's H.Frame and ObstacleHit).
function Sound.shots(look)
    local out={}
    local fall=look.land
    if fall and fall>LAND_FROM then out[#out+1]={'BC_Land',clamp(fall/1200,0.3,1.2),1} end
    local hit=look.hit
    if hit and hit.loss>=HIT_FROM then
        local k=clamp(hit.loss/2000,0.3,1)
        if hit.kept>=SLID then out[#out+1]={'BC_Scrape',HIT*clamp(hit.loss/1000,0.2,0.8),1}
        elseif hit.loss>=HARD_CRASH then out[#out+1]={'BC_Crash3',HIT*k,0.65}
        elseif hit.loss>=CRASH then out[#out+1]={'BC_Crash1',HIT*0.6*k,0.65}
        else out[#out+1]={'BC_Hit',HIT*(0.4+0.6*k),1.2-0.3*k} end
    end
    return out
end

-- o: asset(path) (the sound in memory, or nil), loop(wave) (a 2D sound component that keeps playing), shot(wave,
-- volume, pitch) (a 2D sound that frees itself), set(component, volume, pitch), pause(component, on), stop(component),
-- log. Each call of o may raise: the player catches it.
function Sound.new(o)
    local self={}
    local st,loops,told=nil,{},false
    local function try(what,f,...)
        local ok,e=pcall(f,...)
        if not ok then o.log('bike sound: '..what..' failed: '..tostring(e)) end
        return ok and e
    end
    local function wave(name)
        local w=try('the asset '..name,o.asset,Sound.path(name))
        if not w and not told then
            told=true
            o.log('bike sound: '..name..' is not in memory (is zSBO_BikeKit_P in ~mods?): the bike rides silent')
        end
        return w or nil
    end
    -- At a mount: the start one-shot, then each loop at near-silence. Returns how many loops play.
    function self.start()
        self.stop()
        st,told={},false
        local w=wave('BC_Start')
        if w then try('the start',o.shot,w,ENGINE,1) end
        local n=0
        for _,l in ipairs(Sound.mix({},{dt=0})) do
            local lw=wave(l[1])
            local c=lw and try('the loop '..l[1],o.loop,lw)
            if c then
                loops[l[1]]={c=c,vol=-1,pitch=-1}
                n=n+1
            end
        end
        return n
    end
    -- Each frame of the ride with the drive's look.
    function self.frame(look)
        if not st then return end
        for _,l in ipairs(Sound.mix(st,look)) do
            local s=loops[l[1]]
            if s then
                local vol,pitch=l[2],clamp(l[3],0.4,3)
                if vol<SILENT then
                    if not s.paused then
                        s.paused=true
                        try('a pause',o.pause,s.c,true)
                    end
                elseif s.paused or math.abs(vol-s.vol)>0.02 or math.abs(pitch-s.pitch)>0.01 then
                    if s.paused then
                        s.paused=false
                        try('an unpause',o.pause,s.c,false)
                    end
                    s.vol,s.pitch=vol,pitch
                    try('a volume',o.set,s.c,vol,pitch)
                end
            end
        end
        for _,x in ipairs(Sound.shots(look)) do
            local w=wave(x[1])
            if w then try('the one-shot '..x[1],o.shot,w,x[2],x[3]) end
        end
    end
    -- Off the bike: every loop stopped.
    function self.stop()
        for _,s in pairs(loops) do try('a stop',o.stop,s.c) end
        loops,st={},nil
    end
    return self
end
return Sound
