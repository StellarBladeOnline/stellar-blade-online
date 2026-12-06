-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- vehicles/bike/sound.lua with lua5.4 alone: the revs through the gears, the layers' cross-fade, the wind and skid,
-- the one-shots of a landing and a hit, and the player's calls (start, pause under 2%, volume, stop) on fake sounds.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Sound=require('vehicles.bike.sound')
local function close(a,b,eps) return math.abs(a-b)<=(eps or 1e-6) end
local function by(mix)
    local t={}
    for _,l in ipairs(mix) do t[l[1]]={vol=l[2],pitch=l[3]} end
    return t
end

-- 1. Standing with the throttle shut: idle revs, the low layer alone at 45% load, no wind, no skid.
do
    local m=by(Sound.mix({},{v=0,top=2306,throttle=0,dt=1/60}))
    assert(close(m.BC_Eng0.vol,0.8*0.45,1e-9) and m.BC_Eng2.vol==0 and m.BC_Eng5.vol==0,m.BC_Eng0.vol)
    assert(close(m.BC_Eng0.pitch,1200/2400,1e-9))
    assert(m.BC_Wind.vol==0 and m.BC_Skid.vol==0)
end
-- 2. Speeding up from 0 to the top with the throttle open: the gears go up one by one to the fifth, the revs stay
-- under 9000, the high layer takes over and the wind grows.
do
    local st,gears={},{}
    local m
    for i=0,600 do
        m=by(Sound.mix(st,{v=2306*i/600,top=2306,throttle=1,dt=1/60}))
        if gears[#gears]~=st.gear then gears[#gears+1]=st.gear end
        assert(st.rpm<=9000+1e-6)
    end
    assert(table.concat(gears,',')=='1,2,3,4,5',table.concat(gears,','))
    assert(m.BC_Eng5.vol>0 and m.BC_Eng0.vol==0,m.BC_Eng0.vol)
    assert(close(m.BC_Wind.vol,0.5*(2306/3000)^1.5,1e-9))
    -- Slowing down shifts back to first.
    for i=600,0,-1 do Sound.mix(st,{v=2306*i/600,top=2306,throttle=0,dt=1/60}) end
    assert(st.gear==1,st.gear)
end
-- 3. In the air with the throttle open the revs climb to 9000; in reverse first gear from the speed.
do
    local st={}
    for _=1,120 do Sound.mix(st,{v=1000,top=2306,throttle=1,air=true,dt=1/60}) end
    assert(close(st.rpm,9000,1))
    st={}
    for _=1,120 do Sound.mix(st,{v=-300,top=2306,throttle=0,reverse=true,dt=1/60}) end
    assert(st.gear==1 and close(st.rpm,2700,1),st.rpm)
end
-- 4. The skid eases toward the model's skid.
do
    local st={}
    local m=by(Sound.mix(st,{v=1000,top=2306,skid=1,dt=1/60}))
    assert(close(m.BC_Skid.vol,0.6*0.2,1e-9),m.BC_Skid.vol)
    for _=1,60 do m=by(Sound.mix(st,{v=1000,top=2306,skid=1,dt=1/60})) end
    assert(close(m.BC_Skid.vol,0.6,1e-3))
end
-- 5. The one-shots: a landing from 250 cm/s down; a hit by its loss and the share kept.
do
    local function names(look)
        local t={}
        for _,x in ipairs(Sound.shots(look)) do t[#t+1]=x[1] end
        return table.concat(t,',')
    end
    assert(names({land=200})=='' and names({land=600})=='BC_Land')
    assert(close(Sound.shots({land=2400})[1][2],1.2,1e-9))
    assert(names({hit={loss=200,kept=0.1}})=='','Under 250 cm/s lost: nothing')
    assert(names({hit={loss=500,kept=0.6}})=='BC_Scrape')
    assert(names({hit={loss=500,kept=0.2}})=='BC_Hit')
    assert(names({hit={loss=1000,kept=0.2}})=='BC_Crash1')
    assert(names({hit={loss=1500,kept=0}})=='BC_Crash3')
    assert(names({land=900,hit={loss=500,kept=0}})=='BC_Land,BC_Hit')
end
-- 6. The player on fake sounds: the start one-shot and five loops; a loop under 2% paused, back on above; one volume
-- call per real change; the one-shots; a stop for each loop. Without the pak: silent, said once.
do
    local calls,logs={},{}
    local function add(...) calls[#calls+1]=table.concat({...},' ') end
    local n=0
    local o={log=function(m) logs[#logs+1]=m end,
        asset=function(p) return p:match('%.(.+)$') end,
        loop=function(w) n=n+1; add('loop',w); return w..'#'..n end,
        shot=function(w,v) add('shot',w) end,
        set=function(c) add('set',c) end,
        pause=function(c,on) add(on and 'pause' or 'unpause',c) end,
        stop=function(c) add('stop',c) end}
    local p=Sound.new(o)
    assert(p.start()==5)
    assert(calls[1]=='shot BC_Start' and #calls==6,#calls)
    calls={}
    p.frame({v=0,top=2306,throttle=0,dt=1/60})
    local paused,set=0,0
    for _,c in ipairs(calls) do
        if c:find('^pause') then paused=paused+1 elseif c:find('^set') then set=set+1 end
    end
    assert(paused==4 and set==1,table.concat(calls,'; ')) -- Eng2, Eng5, wind and skid silent; Eng0 set.
    calls={}
    p.frame({v=0,top=2306,throttle=0,dt=1/60})
    assert(#calls==0,'Nothing changed, nothing called: '..table.concat(calls,'; '))
    p.frame({v=1500,top=2306,throttle=1,dt=1/60,land=800})
    local text=table.concat(calls,'; ')
    assert(text:find('unpause BC_Wind',1,true) and text:find('shot BC_Land',1,true),text)
    calls={}
    p.stop()
    assert(#calls==5,#calls)
    calls={}
    p.frame({v=0,top=2306,dt=1/60})
    assert(#calls==0,'Off the bike: nothing')
    o.asset=function() return nil end
    assert(p.start()==0 and #logs==1 and logs[1]:find('rides silent',1,true),logs[1])
    p.frame({v=0,top=2306,dt=1/60,land=900})
    assert(#logs==1,'Said once a ride')
    o.asset=function(p2) return p2:match('%.(.+)$') end
    o.loop=function() error('boom') end
    assert(p.start()==0 and logs[#logs]:find('failed: ',1,true),'A failing call is caught')
end
print('bike sound_test ok')
