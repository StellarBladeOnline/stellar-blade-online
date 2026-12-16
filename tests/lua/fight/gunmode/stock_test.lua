-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Gun mode's free magazines (fight/gunmode/ammo.lua) against a fake of SB's own NIKKE shot, which keeps a copy of the
-- shot's cool time: no round while reloading or with the spares spent comes from the lock on the shot's row, never from
-- a long cool time. So SB never stores a long one, whatever keeps its first shot after a refill waiting.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local clock=100
os.clock=function() return clock end
FindAllOf=function() return {} end
local Ammo=require('fight.gunmode.ammo')

local CFG={mag_size=30,spare_mags=2,reload_time=1.5,fire_interval=0.1,round_name='N',reload_text='R',empty_text='E',
    round_color={1,1,1},reload_color={1,0,0}}
local g={log=function() end,valid=function(x) return x~=nil end,
    try=function(f) local ok,v=pcall(f); if ok then return v end end}
local locked=false
local function new()
    locked=false
    return Ammo.new(g,CFG,function(on) locked=on end,function() end)
end

-- SB's own NIKKE shot, built on SB's rule as read in Ghidra on 26123051: a skill start copies the row's CoolTime into the
-- skill component (FUN_141d2f750, from FSBSkillStart::Execute). Each tick counts that copy down by the frame time
-- (FUN_141d2e4c0). FUN_141d2cce0 refuses a start while the row's CoolTime and the copy are both above 0, or while the
-- row's AcquisitionSkillAlias is a skill she has not learnt (the lock). A refused start stores nothing.
-- Each start drops the game's aim for the next frame (bTPSMode, seen in the game), so that frame fires nothing.
-- sb_first: SB's check runs before gun mode's tick in the frame, else after it. dt: the frame time (1/60 s). late: SB
-- starts from the frame after this many frames of the trigger held (0: from the press's frame).
local function sb_fire(a,sb,n,held,sb_first,dt,late)
    dt,late=dt or 1/60,late or 0
    for _=1,n do
        clock=clock+dt
        sb.stored=math.max(0,sb.stored-dt)
        sb.held=held and (sb.held or 0)+1 or 0
        local tps=not sb.dropped
        sb.dropped=false
        local function try()
            if held and tps and sb.held>late and not locked and sb.stored<=0 then
                sb.starts,sb.stored,sb.dropped=sb.starts+1,CFG.fire_interval,true
            end
        end
        if sb_first then try() end
        a.tick(true,held and tps,clock)
        if not sb_first then try() end
    end
end
-- The rounds gun mode counted from the magazine and the spares.
local function fired(a) return CFG.mag_size*(1+CFG.spare_mags)-a.left-a.reserve end

-- 1. The magazine fired empty with the trigger held through the reload: no round until it ends, then the rate of fire at
--    once, as many rounds as gun mode counts.
for _,sb_first in ipairs({true,false}) do
    local how=sb_first and 'SB first' or 'gun mode first'
    local a=new()
    a.sync()
    local sb={starts=0,stored=0}
    for _=1,600 do if a.reload_until then break end; sb_fire(a,sb,1,true,sb_first) end
    sb_fire(a,sb,Ammo.LOCK_FRAMES,true,sb_first)
    assert(locked,how..': locked while reloading')
    local starts=sb.starts
    for _=1,600 do if not a.reload_until then break end; sb_fire(a,sb,1,true,sb_first) end
    assert(sb.starts<=starts+1,how..': no round while reloading: '..sb.starts-starts)
    assert(a.left==CFG.mag_size and not locked,how..': the reload ends unlocked')
    local counted=fired(a)
    starts=sb.starts
    sb_fire(a,sb,60,true,sb_first)
    local got=sb.starts-starts
    assert(got>=8 and got<=14,how..': '..got..' SB rounds in 1 s after the reload, about 10 wanted')
    assert(math.abs(got-(fired(a)-counted))<=2,
        how..': SB fired '..got..', gun mode counted '..(fired(a)-counted))
end

-- 2. Every magazine fired dry with the trigger held: no round after it, SB keeps no long cool time. After a refill SB
--    fires at the rate of fire, also when its first start comes late: she was hit or dodged as the trigger went down
--    (2026-12-13 test: aimed rounds hit nothing). A hip shot cured it there. That is not explained, as it stores no cool
--    time.
local function dry(sb_first,how)
    local a=new()
    a.sync()
    local sb={starts=0,stored=0}
    for _=1,6000 do if a.left<=0 and a.reserve<=0 then break end; sb_fire(a,sb,1,true,sb_first) end
    sb_fire(a,sb,Ammo.LOCK_FRAMES,true,sb_first)
    local starts=sb.starts
    sb_fire(a,sb,60,true,sb_first)
    assert(locked and sb.starts==starts and sb.stored<=CFG.fire_interval,how..': dry, stored '..sb.stored)
    a.sync(); assert(locked,how..': the rifle out again with no round stays locked')
    a.refill()
    assert(not locked,how..': the refill unlocks')
    sb_fire(a,sb,1,false,sb_first)
    return a,sb
end
for _,late in ipairs({0,1,8,30}) do
    for _,sb_first in ipairs({true,false}) do
        local how=(sb_first and 'SB first' or 'gun mode first')..', '..late..' frames late'
        local a,sb=dry(sb_first,how)
        sb_fire(a,sb,late,true,sb_first,nil,late)
        local starts=sb.starts
        sb_fire(a,sb,60,true,sb_first,nil,late)
        local got=sb.starts-starts
        assert(got>=8 and got<=14,how..': '..got..' SB rounds in 1 s after the refill, about 10 wanted')
    end
end

-- 3. Put away in a reload and with every round spent: the first unlocks, the second stays locked until a refill.
do
    local a=new()
    local function wait() for _=1,Ammo.LOCK_FRAMES do clock=clock+1/60; a.tick(false,false,clock) end end
    a.left=1; assert(a.spend(clock) and a.reload_until); wait(); assert(locked,'the last round starts the reload')
    a.stop(); assert(not locked and a.left==CFG.mag_size,'put away mid-reload')
    a.left,a.reserve=1,0; assert(a.spend(clock)); wait(); assert(locked,'the last round of all')
    a.stop(); assert(locked,'still no round')
    a.refill(); assert(not locked)
    a.left,a.reserve=1,0; a.spend(clock); a.refill(); wait(); assert(not locked,'a refill drops a lock on its way')
end

-- 4. The last round, aimed (one tap) and gun mode's own (spend): the shot is still free 2 frames later, when SB may
--    start it. One frame later it is locked. With spares (a reload) and without.
for _,reserve in ipairs({0,CFG.mag_size}) do
    for _,own in ipairs({false,true}) do
        local a=new()
        local how=(own and 'own' or 'aimed')..', '..reserve..' spare'
        a.left,a.reserve=1,reserve
        if own then a.spend(clock) else a.tick(true,true,clock) end
        assert(a.left==0,how)
        for i=1,6 do
            assert(locked==(i>3),how..': '..(i-1)..' frames after the last round')
            clock=clock+1/60; a.tick(not own,false,clock)
        end
    end
end

print('fight/gunmode/stock_test: ok')
