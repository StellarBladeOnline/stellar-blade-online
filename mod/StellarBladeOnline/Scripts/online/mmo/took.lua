-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The realm tick's time by part (issue #226), in the style of main/frame.lua's Lua frame time line. online/mmo/mmo.lua
-- starts and finishes each tick and marks its parts; online/mmo/bodies/bodies.lua marks the bodies' pass's parts and
-- runs its asset loads through timed(). os.clock steps by whole ms in game: over a minute's ticks each part's sum
-- averages out. The longest tick names the parts it spent its time in. frame(spent) takes the time of the bodies' frame
-- work (online/mmo/bodies/frame.lua): main/frame.lua and main/pass.lua guard it and the tick under the same name, realm,
-- so the Lua frame time line's slowest calls cannot tell them apart. finish(on) gives the minute's line once 60 s
-- passed, nil before then and for a minute in which the realm was off at every tick.
local Took={}
Took.MINUTE=60
Took.OVER=0.0165 -- main/input.lua's M.passed: over 16 ms reads 17 or more.
local function nop() end
Took.NONE={start=nop,mark=nop,finish=nop,frame=nop,timed=function(f,path) return f(path) end}
local function ms(v) return string.format('%.1f',v*1000) end
-- clock() -> seconds.
function Took.new(clock)
    local self={}
    local began,last=0,0
    local tick={} -- This tick's parts.
    local names,seen={},{} -- The parts' names in the order they first came.
    local m -- The minute: ticks, over 16 ms, realm on, the longest tick and its parts, each part's sum and longest,
    -- the slowest load and its path, the frame work's longest and its frames over 16 ms.
    local function fresh(t)
        m={since=t,ticks=0,over=0,on=false,longest=0,worst={},sum={},top={},load=0,path=nil,frame=0,frame_over=0}
    end
    local function line()
        local worst={}
        for name,v in pairs(m.worst) do if v>0 then worst[#worst+1]={name,v} end end
        table.sort(worst,function(a,b) return a[2]>b[2] or a[2]==b[2] and a[1]<b[1] end)
        for i,w in ipairs(worst) do worst[i]=w[1]..' '..ms(w[2]) end
        local each={}
        for _,name in ipairs(names) do
            if m.sum[name] then each[#each+1]=name..' '..ms(m.sum[name])..'/'..ms(m.top[name]) end
        end
        return ('realm tick, last 60 s: %d ticks, %d over 16 ms, longest %s ms (%s); each part, its sum/longest in '
            ..'ms: %s; frame work longest %s ms, %d frames over 16 ms%s'):format(m.ticks,m.over,ms(m.longest),
            #worst>0 and table.concat(worst,', ') or 'no part over 0 ms',table.concat(each,', '),ms(m.frame),
            m.frame_over,m.path and ('; slowest load %s ms: %s'):format(ms(m.load),m.path) or '')
    end
    function self.start()
        began=clock()
        last=began
        if not m then fresh(began) end
        for k in pairs(tick) do tick[k]=nil end
    end
    -- The time since the last mark (or the start) goes to part name.
    function self.mark(name)
        local t=clock()
        if not seen[name] then seen[name]=true; names[#names+1]=name end
        tick[name]=(tick[name] or 0)+t-last
        last=t
    end
    -- f(path), its time kept when it is the minute's slowest load.
    function self.timed(f,path)
        local t=clock()
        local got=f(path)
        local spent=clock()-t
        if m and spent>m.load then m.load,m.path=spent,path end
        return got
    end
    function self.frame(spent)
        if not m then return end
        m.frame=math.max(m.frame,spent)
        if spent>Took.OVER then m.frame_over=m.frame_over+1 end
    end
    -- on: the realm is on at this tick.
    function self.finish(on)
        local t=clock()
        local spent=t-began
        m.ticks=m.ticks+1
        m.on=m.on or on==true
        if spent>Took.OVER then m.over=m.over+1 end
        for name,v in pairs(tick) do
            m.sum[name]=(m.sum[name] or 0)+v
            m.top[name]=math.max(m.top[name] or 0,v)
        end
        if spent>m.longest then
            m.longest=spent
            m.worst={}
            for name,v in pairs(tick) do m.worst[name]=v end
        end
        if t-m.since<Took.MINUTE then return nil end
        local said=m.on and line() or nil
        fresh(t)
        return said
    end
    return self
end
return Took
