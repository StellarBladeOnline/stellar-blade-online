-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/flow.lua: approach, spawn ask, leash, kill, pay and rest of an open-world raid zone.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local F=require('world.raids.zones.flow')
local Bodies=require('world.raids.zones.bodies')
local MAP='/game/art/bg/worldmap/e05_greatdesert_p/e05_greatdesert_p'

-- from: an earlier world whose ledger and disk this one keeps, as a Lua reload does.
local function world(from)
    local w={clock=0,unix=1765300000,status='raid=idle why=none tier=0',asks={},told={},logs={},
        ledger=from and from.ledger or {},disk=from and from.disk or {},path='sbo-raidz-made-up.txt',
        me={map=MAP,at={X=0,Y=0,Z=0}},mode='none',online=false,photo=nil,busy=false,titles={},
        seed=42, -- the save: its SteamID and coop index
        blinks=0,words={},rows={}, -- say's keys and apply's calls; tier: EVE's difficulty tier, nil without one
        warms={},warm='ready'} -- warm: what the native part's raid_warm= line says of the last raid warm
    w.o={
        sp={keys=function(prefix)
                local out={}
                for _,e in ipairs(w.ledger) do if e.key:sub(1,#prefix)==prefix then out[#out+1]=e end end
                return out
            end,
            pay=function(key,amount)
                for _,e in ipairs(w.ledger) do if e.key==key then return 500,'already paid' end end
                w.ledger[#w.ledger+1]={kind='pay',key=key,amount=amount,state='done'}
                return 500+amount
            end},
        me=function() return w.me end,
        status=function()
            local last=w.warms[#w.warms]
            if not last then return w.status end
            return w.status..'\nraid_warm='..(last=='off' and 'none -' or w.warm..' '..last)
        end,
        ask=function(line)
            local paths=line:match('^raid warm (.+)')
            if paths then w.warms[#w.warms+1]=paths else w.asks[#w.asks+1]=line end
            return true
        end,
        off=function() return false end,slot=function() return true end,mode=function() return w.mode end,
        online=function() return w.online end,
        say=function(key) w.words[#w.words+1]=key end,apply=function(ids) w.rows[#w.rows+1]={w.clock,ids} end,
        paused=function() return w.paused end,blink=function() w.blinks=w.blinks+1 end,tier=function() return w.tier end,
        beaten=function() error('a raid kill tells escalation nothing') end,
        blocked=function() return w.photo end,busy=function() return w.busy end,seed=function() return w.seed end,
        title=function(n) w.titles[#w.titles+1]=n end,
        tell=function(id,...) w.told[#w.told+1]={id,...} end,log=function(m) w.logs[#w.logs+1]=m end,
        clock=function() return w.clock end,unix=function() return w.unix end,
        path=function() return w.path end,
        files={read=function(p) return w.disk[p] end,write=function(p,text) w.disk[p]=text; return true end,
            remove=function(p) w.disk[p]=nil; return true end,
            rename=function(a,b) w.disk[b],w.disk[a]=w.disk[a],nil; return true end},
        zones={{id='G6',world='WasteLandB',max=6,at={0,0,0},yaw=90},{id='G3',world='WasteLandB',max=6,at={100000,0,0}}},
    }
    w.f=F.new(w.o)
    return w
end
local function walk(w,x) w.me.at.X=x end

-- keys
assert(F.key('G6',3,1765300000):match('^raidzG6t3@%d+%-%d+%-%d+#1765300000$'))
local id,tier,_,u=F.parts(F.key('W1',5,1765300000))
assert(id=='W1' and tier==5 and u==1765300000 and F.parts('raid3@2026-12-09#1')==nil)

-- far from every zone: nothing asked
local w=world()
walk(w,10000) -- 100 m
w.f.tick(); assert(#w.asks==0)
-- in Coop, in photo mode or during a raid of raid.lua: nothing asked
walk(w,1000)
w.mode='host'; w.f.tick(); w.mode='none'
w.photo='photo mode is on'; w.f.tick(); w.photo=nil
w.busy=true; w.f.tick(); w.busy=false
assert(#w.asks==0)
-- past 90 m: nothing. Within: raid spawn with the drawn body's first row, the spot, the yaw and the tier's rates
walk(w,9100); w.f.tick(); assert(#w.asks==0)
walk(w,8900); w.f.tick()
assert(#w.asks==1,#w.asks)
local tier_s,char=w.asks[1]:match('^raid spawn (%d) (%d+) 0 0 0 0 0 90 ')
assert(tier_s and char,w.asks[1])
local st=w.f.state()
assert(st.phase=='spawn' and st.zone=='G6' and Bodies.of(st.key).rows[1][2]==math.tointeger(tonumber(char)))
assert(w.asks[1]:match(' '..F.HP[st.tier]..' '..F.ATK[st.tier]..'$') or Bodies.of(st.key).rows[2])
-- a pair fight's second row is the eleventh field; one boss has ten
assert(F.spawn_line({rows={{'a',11},{'b',12}}},2,{1,2,3},90)
    =='raid spawn 2 11 0 0 1 2 3 90 '..F.HP[2]..' '..F.ATK[2]..' 12')
assert(F.spawn_line({rows={{'a',11}}},2,{1,2,3},90)=='raid spawn 2 11 0 0 1 2 3 90 '..F.HP[2]..' '..F.ATK[2])
-- the same save draws the same boss again (same seed, no kill yet)
local w2=world(); walk(w2,1000); w2.f.tick(); assert(w2.asks[1]==w.asks[1])
-- the native part answers up: near notice, the boss bar's name once a second
w.status='raid=up why=none tier='..st.tier..' guid=7'
w.f.tick(); assert(w.f.state().phase=='up' and w.told[1][1]=='near')
w.f.tick(); assert(w.titles[1]==Bodies.name(st.key,st.tier))
-- the boss bar's title in the screen's language (words()), the log in English
local T=require('ui.text')
w.o.words=function() return T.de end
w.clock=w.clock+1; w.f.tick(); assert(w.titles[2]==Bodies.name(st.key,st.tier,T.de) and w.titles[2]~=w.titles[1])
w.o.words=nil
-- EVE past 100 m: raid drop, back to idle; the boss comes back at the next visit
walk(w,9900); w.f.tick(); assert(w.f.state().phase=='up')
walk(w,10100); w.f.tick()
assert(w.asks[#w.asks]=='raid drop' and w.f.state().phase=='idle')
walk(w,0); w.status='raid=gone why=drop tier=1'; w.f.tick()
assert(w.asks[#w.asks]==w.asks[1])
-- a kill by EVE pays 5 x tier, the first of that zone today
w.status='raid=up why=none tier=1 guid=8'; w.f.tick()
w.status='raid=killed why=none tier=1 guid=8 hp=0 killer=1'; w.f.tick()
assert(#w.ledger==1 and w.ledger[1].amount==5*st.tier and w.told[#w.told][1]=='paid')
assert(w.f.state().phase=='idle')
-- the zone rests 900 s: nothing asked, then a new draw (the kill count moved the seed)
local n=#w.asks
w.clock=w.clock+100; w.unix=w.unix+899; w.f.tick(); assert(#w.asks==n)
w.unix=w.unix+1; w.f.tick(); assert(#w.asks==n+1)
-- a second kill that day pays 2 x tier
local t2=w.f.state().tier
w.status='raid=up why=none tier=1 guid=9'; w.f.tick()
w.status='raid=killed why=none tier=1 guid=9 hp=0 killer=1'; w.f.tick()
assert(w.ledger[2].amount==2*t2)
-- a kill not by EVE pays nothing
w.unix=w.unix+1000; w.f.tick()
w.status='raid=up why=none tier=1 guid=10'; w.f.tick()
w.status='raid=killed why=none tier=1 guid=10 hp=0 killer=0'; w.f.tick()
assert(#w.ledger==2 and w.f.state().phase=='idle')
-- a refused spawn is not asked again for 30 s
local w3=world(); walk(w3,0); w3.f.tick()
w3.status='raid=refused why=nospot tier=1'; w3.f.tick()
assert(w3.f.state().phase=='idle')
w3.clock=10; w3.f.tick(); assert(#w3.asks==1)
w3.clock=31; w3.f.tick(); assert(#w3.asks==2)
-- refused because EVE stands in another of SB's zones (90 m out she can be): asked again after 2 s. The second
-- refusal differs from the first by the native line's asks= only.
local wz=world(); walk(wz,8900); wz.f.tick()
wz.status='raid=refused why=zone tier=1 asks=1'; wz.f.tick()
assert(wz.f.state().phase=='idle')
wz.clock=1; wz.f.tick(); assert(#wz.asks==1)
wz.clock=2.1; wz.f.tick(); assert(#wz.asks==2,#wz.asks)
wz.status='raid=refused why=zone tier=1 asks=2'; wz.f.tick()
assert(wz.f.state().phase=='idle')
wz.clock=4.2; wz.f.tick(); assert(#wz.asks==3)
-- no answer in 10 s: raid drop
local w4=world(); walk(w4,0); w4.f.tick(); w4.clock=11; w4.f.tick()
assert(w4.asks[2]=='raid drop' and w4.f.state().phase=='idle')
-- a boss that ends by a map load or EVE's death is not asked again for 30 s: a warp away reads the old spot a while
local w5=world(); walk(w5,0); w5.f.tick()
w5.status='raid=up why=none tier=1 guid=11'; w5.f.tick()
w5.status='raid=gone why=world tier=1 guid=11'; w5.f.tick()
assert(w5.f.state().phase=='idle')
w5.clock=10; w5.f.tick(); assert(#w5.asks==1,#w5.asks)
w5.clock=31; w5.f.tick(); assert(#w5.asks==2)
-- a Coop session begins with the boss up: raid drop, nothing paid, the zone waits 30 s as after a map load
local w7=world(); walk(w7,0); w7.f.tick()
w7.status='raid=up why=none tier=1 guid=12'; w7.f.tick()
w7.mode='host'; w7.f.tick()
assert(w7.asks[#w7.asks]=='raid drop' and w7.f.state().phase=='idle',w7.asks[#w7.asks])
w7.status='raid=killed why=none tier=1 guid=12 hp=0 killer=1'; w7.f.tick()
assert(#w7.ledger==0)
w7.mode='none'; w7.status='raid=gone why=drop tier=1 guid=12'
w7.clock=10; w7.f.tick(); assert(#w7.asks==2,#w7.asks)
w7.clock=31; w7.f.tick(); assert(#w7.asks==3)
-- the same while the spawn is asked; a nil mode (no native link) counts as not single play
local w8=world(); walk(w8,0); w8.f.tick()
w8.mode=nil; w8.f.tick()
assert(w8.asks[#w8.asks]=='raid drop' and w8.f.state().phase=='idle')
-- no EVE read for a pass (me() nil): the boss stays up with its HP, nothing asked
local w9=world(); walk(w9,0); w9.f.tick()
w9.status='raid=up why=none tier=1 guid=13'; w9.f.tick()
local me9=w9.me
w9.me=nil; w9.f.tick()
assert(#w9.asks==1 and w9.f.state().phase=='up',w9.asks[#w9.asks])
w9.me=me9; w9.f.tick(); assert(#w9.asks==1 and w9.f.state().phase=='up')
-- SP's ledger refuses the pay (a Night Operation run, its shop, a line pending): the kill waits in phase pay, no
-- respawn of the same boss, the pay is tried each pass under the kill's key and lands once the ledger takes it
local w10=world(); walk(w10,0); w10.f.tick()
local refuse='a run is on'
local pay10=w10.o.sp.pay
w10.o.sp.pay=function(key,amount) if refuse then return nil,refuse end return pay10(key,amount) end
w10.status='raid=up why=none tier=1 guid=14'; w10.f.tick()
w10.status='raid=killed why=none tier=1 guid=14 hp=0 killer=1'; w10.f.tick()
local st10=w10.f.state()
assert(st10.phase=='pay' and #w10.ledger==0)
local kill10=w10.unix
w10.unix=w10.unix+5; w10.clock=w10.clock+5; w10.f.tick(); w10.f.tick()
assert(w10.f.state().phase=='pay' and #w10.asks==1,#w10.asks)
-- sbo raid try off and sbo raid try keep the unpaid kill: both refuse, say it waits for its pay, ask nothing
local off10,why10=w10.f.try('off')
assert(not off10 and why10:find('waits for its pay') and w10.f.state().phase=='pay' and #w10.asks==1,why10)
local try10,tw10=w10.f.try('raven',2)
assert(not try10 and tw10:find('waits for its pay') and not tw10:find('try off') and #w10.asks==1,tw10)
refuse=nil; w10.f.tick()
assert(w10.f.state().phase=='idle' and #w10.ledger==1 and w10.ledger[1].key==F.key('G6',st10.tier,kill10))
w10.f.tick(); assert(#w10.asks==1,'the zone rests after the paid kill')
-- SP's ledger as it is: a refused pay can leave the kill's line pending. The retry finds the key held (already paid)
-- once SP settles the line. The kill's own line is not a kill of that day: the retry pays 5 x tier as the first try
-- asked. The paid notice comes once, when the line is done. An unclear line is not told.
for _,settled in ipairs({'done','unclear'}) do
    local wr=world(); walk(wr,0); wr.f.tick()
    local fail=true
    wr.o.sp.pay=function(key,amount)
        for _,e in ipairs(wr.ledger) do
            if e.key==key then e.state=settled; return 500+e.amount,'already paid' end
        end
        wr.ledger[#wr.ledger+1]={kind='pay',key=key,amount=amount,state=fail and 'pending' or 'done'}
        if fail then return nil,'seeds not written' end
        return 500+amount
    end
    wr.status='raid=up why=none tier=1 guid=18'; wr.f.tick()
    wr.status='raid=killed why=none tier=1 guid=18 hp=0 killer=1'; wr.f.tick()
    local str,kr=wr.f.state(),wr.unix
    assert(str.phase=='pay' and #wr.ledger==1 and wr.ledger[1].state=='pending' and #wr.told==1)
    fail=false; wr.unix=wr.unix+5; wr.f.tick(); wr.f.tick()
    assert(wr.f.state().phase=='idle' and #wr.ledger==1 and wr.ledger[1].amount==5*str.tier)
    local key=F.key('G6',str.tier,kr)
    local logged={}
    for _,m in ipairs(wr.logs) do if m:find('^raid zone: raidz') then logged[#logged+1]=m end end
    assert(#logged==1 and logged[1]=='raid zone: '..key..' paid '..5*str.tier,logged[1])
    local told={}
    for _,e in ipairs(wr.told) do if e[1]=='paid' then told[#told+1]=e end end
    if settled=='done' then
        assert(#told==1 and told[1][2]==5*str.tier and told[1][3]==500+5*str.tier,#told)
    else
        assert(#told==0,#told)
    end
end
-- An unpaid zone kill waits on disk in the pending file (raid.lua's way): a Lua reload or a game restart pays it
-- under the same key. SP's ledger keeps it from paying twice. The file goes once the kill is paid.
local refusing=true
local function settling(w) -- SP's ledger: a refused pay leaves the kill's line pending, a retry settles it
    w.o.sp.pay=function(key,amount)
        for _,e in ipairs(w.ledger) do
            if e.key==key then e.state='done'; return 500+e.amount,'already paid' end
        end
        w.ledger[#w.ledger+1]={kind='pay',key=key,amount=amount,state=refusing and 'pending' or 'done'}
        if refusing then return nil,'seeds not written' end
        return 500+amount
    end
end
local wp=world(); settling(wp); walk(wp,0); wp.f.tick()
wp.status='raid=up why=none tier=1 guid=19'; wp.f.tick()
wp.status='raid=killed why=none tier=1 guid=19 hp=0 killer=1'; wp.f.tick()
local stp=wp.f.state()
local keyp=F.key('G6',stp.tier,wp.unix)
assert(stp.phase=='pay' and wp.disk[wp.path]==keyp and #wp.ledger==1,tostring(wp.disk[wp.path]))
refusing=false
local wq=world(wp); settling(wq); wq.unix=wp.unix+30; wq.f.tick()
local paidq=0
for _,e in ipairs(wq.told) do if e[1]=='paid' then paidq=paidq+1 end end
assert(wq.f.state().phase=='idle' and #wq.ledger==1 and wq.ledger[1].amount==5*stp.tier and paidq==1)
assert(wq.disk[wq.path]==nil and next(wq.disk)==nil)
local wq2=world(wq); wq2.f.tick(); assert(#wq2.ledger==1 and #wq2.told==0 and #wq2.asks==0)
-- SP's own tick (every 2 s; first in main/pass.lua after a restart) can settle the pending line before the retry.
-- It tells its own notice for each line its settle makes done. The retry then finds the line done before its pay: it
-- tells nothing. One notice in all, in session and after a reload.
local function sptick(w)
    for _,e in ipairs(w.ledger) do
        if e.state=='pending' then e.state='done'; w.told[#w.told+1]={'sp',e.amount,500+e.amount} end
    end
end
local function notices(w)
    local n={paid=0,sp=0}
    for _,e in ipairs(w.told) do if n[e[1]] then n[e[1]]=n[e[1]]+1 end end
    return n
end
for _,reload in ipairs({false,true}) do
    local ws=world(); settling(ws); refusing=true; walk(ws,0); ws.f.tick()
    ws.status='raid=up why=none tier=1 guid=20'; ws.f.tick()
    ws.status='raid=killed why=none tier=1 guid=20 hp=0 killer=1'; ws.f.tick()
    local tiers,keys=ws.f.state().tier,F.key('G6',ws.f.state().tier,ws.unix)
    assert(ws.f.state().phase=='pay' and ws.ledger[1].state=='pending' and notices(ws).paid==0)
    refusing=false
    local wr2=reload and world(ws) or ws
    if reload then settling(wr2) end
    sptick(wr2); wr2.unix=ws.unix+5; wr2.f.tick()
    local n=notices(wr2)
    assert(n.paid==0 and n.sp==1,'paid '..n.paid..', sp '..n.sp)
    assert(wr2.f.state().phase=='idle' and #wr2.ledger==1 and wr2.ledger[1].amount==5*tiers and next(wr2.disk)==nil)
    assert(wr2.logs[#wr2.logs]=='raid zone: '..keys..' paid '..5*tiers,wr2.logs[#wr2.logs])
end
-- a kill paid at once leaves no file
assert(next(w.disk)==nil and #w.ledger==2)
-- sbo raid try reads the file first: a waiting kill refuses it, the next tick pays the kill
local wt=world(); wt.disk[wt.path]=F.key('G6',2,wt.unix-10); walk(wt,500000)
local okt,whyt=wt.f.try('raven',2)
assert(not okt and whyt:find('waits for its pay') and #wt.asks==0,whyt)
wt.f.tick(); assert(#wt.ledger==1 and wt.ledger[1].amount==10 and wt.disk[wt.path]==nil)
-- a bad file is logged and removed; no file path yet (off a coop save): the flow waits
local wb=world(); wb.disk[wb.path]='raidzG6t9@2025-12-09#1'; walk(wb,500000); wb.f.tick()
assert(wb.disk[wb.path]==nil and wb.f.state().phase=='idle' and wb.logs[1]:find('bad pending file'),wb.logs[1])
local wn=world(); wn.path=nil; walk(wn,0); wn.f.tick(); assert(#wn.asks==0)
wn.path='sbo-raidz-made-up.txt'; wn.f.tick(); assert(#wn.asks==1)
-- The pay rule: 5 x tier for the first kill of a zone on a day. A later kill of that zone that day pays 2 x tier. A
-- kill of another zone or on another day does not count.
local function paid(lines,id,tier,unix)
    local p=world(); p.ledger=lines
    assert(p.f.pay(id,tier,unix))
    return p.ledger[#p.ledger].amount
end
local U=1765300000
local function line(id,unix) return {kind='pay',key=F.key(id,3,unix),amount=15,state='done'} end
assert(paid({},'G6',3,U)==15,'first kill of the zone today')
assert(paid({line('G6',U)},'G6',3,U+60)==6,'second kill of the zone that day')
assert(paid({line('G3',U)},'G6',3,U+60)==15,'a kill of another zone')
assert(paid({line('G6',U)},'G6',3,U+86400)==15,'the zone on the next day')
-- a kill not by EVE: the same boss is not asked again for 30 s
local w11=world(); walk(w11,0); w11.f.tick()
w11.status='raid=up why=none tier=1 guid=15'; w11.f.tick()
w11.status='raid=killed why=none tier=1 guid=15 hp=0 killer=0'; w11.f.tick()
w11.clock=10; w11.f.tick(); assert(#w11.asks==1,#w11.asks)
w11.clock=31; w11.f.tick(); assert(#w11.asks==2)
-- Online (a realm joined on a coop save, D5: Online pays from the server wallet): no zone asks; a boss asked or up
-- when Online begins goes with no pay, as when a Coop session begins
local w12=world(); walk(w12,0); w12.online=true
w12.f.tick(); w12.f.tick()
assert(#w12.asks==0 and w12.f.state().phase=='idle',w12.asks[1])
w12.online=false; w12.f.tick(); assert(#w12.asks==1)
w12.status='raid=up why=none tier=1 guid=16'; w12.f.tick()
w12.online=true; w12.f.tick()
assert(w12.asks[#w12.asks]=='raid drop' and w12.f.state().phase=='idle',w12.asks[#w12.asks])
w12.status='raid=killed why=none tier=1 guid=16 hp=0 killer=1'; w12.f.tick()
assert(#w12.ledger==0 and #w12.asks==2)
-- the test boss of sbo raid try (a staff word in Online, never paid) stays in Online
local w13=world(); walk(w13,500000); w13.online=true
assert(w13.f.try('mann',6)); w13.status='raid=up why=none tier=6 guid=17'; w13.f.tick(); w13.f.tick()
assert(w13.f.state().phase=='up' and #w13.asks==1)
-- status lists every zone
assert(select(2,w.f.status():gsub('\n',''))==1)
-- and says which zone is fixed at its max
local w14=world()
w14.o.zones[2]={id='W3',world='WasteLandA',max=1,fixed=true,at={100000,0,0}}
assert(w14.f.status()=='zone G6 WasteLandB max 6 kills 0: ready\nzone W3 WasteLandA max 1 fixed kills 0: ready',
    w14.f.status())

-- sbo raid try: any body beside EVE, never paid; try off drops it
local w5=world(); walk(w5,500000)
local ok,m=w5.f.try('mann',6); assert(ok,m)
assert(w5.asks[1]:match('^raid spawn 6 205901000 0 0 501000 0 0 0 10 1.5$'),w5.asks[1])
assert(not w5.f.try('mann',6) and not w5.f.try('nope',1) and not w5.f.try('raven',7))
w5.status='raid=up why=none tier=6 guid=3'; w5.f.tick()
w5.status='raid=killed why=none tier=6 guid=3 hp=0 killer=1'; w5.f.tick()
assert(#w5.ledger==0 and w5.f.state().phase=='idle')
assert(w5.f.try('raven',2)); assert(w5.f.try('off')); assert(w5.asks[#w5.asks]=='raid drop')
assert(not w5.f.try('off'))
w5.me.map='/game/lobby/lobby'; assert(not w5.f.try('raven',2))
-- off a coop save (the player's own SB save): try refuses with the slot's why, nothing asked
local w6=world(); walk(w6,500000)
w6.o.slot=function() return false,'sbo raid runs only on a coop save' end
local ok6,m6=w6.f.try('scarlet',6)
assert(not ok6 and m6=='sbo raid runs only on a coop save' and #w6.asks==0,tostring(m6))

-- The drawn body's classes load ahead (raid warm): asked once from 160 m on, nothing spawned there. Within 90 m the
-- spawn waits for the answer, within 60 m it does not.
local v=world(); v.warm='loading'
walk(v,17000); v.f.tick(); assert(#v.warms==0 and #v.asks==0)
walk(v,15000); v.clock=2; v.f.tick(); v.clock=4; v.f.tick()
assert(#v.warms==1 and #v.asks==0,#v.warms)
assert(v.warms[1]:match('^/Game/%S+_C'),v.warms[1])
walk(v,8900); v.f.tick(); v.f.tick(); assert(#v.asks==0 and #v.warms==1)
v.warm='ready'; v.f.tick(); assert(#v.asks==1 and v.f.state().phase=='spawn')
assert(v.warms[1]==Bodies.warm(v.f.state().key))
-- a failed load spawns as before: SB loads the class at the spawn
local v2=world(); v2.warm='failed'; walk(v2,8900); v2.f.tick(); assert(#v2.asks==1)
-- a raid_warm line of another body is no answer
local v3=world(); local status3=v3.o.status
v3.o.status=function() return (status3():gsub('raid_warm=ready .*','raid_warm=ready /Game/A/B.B_C')) end
walk(v3,8900); v3.f.tick(); v3.f.tick(); assert(#v3.asks==0 and #v3.warms==1)
walk(v3,5900); v3.f.tick(); assert(#v3.asks==1)
-- nor is one of a body whose first class is the same: the Corrupter's, a class of the Corrupter Pair
assert(Bodies.warm('corrupter'):match('%S+')==Bodies.warm('corrupter_pack'):match('%S+'))
for _,stale in ipairs({'ready','failed'}) do
    local v10=world(); walk(v10,500000)
    local status10=v10.o.status
    v10.o.status=function() return (status10():gsub('raid_warm=.*','raid_warm='..stale..' '..Bodies.warm('corrupter'))) end
    assert(v10.f.try('corrupter_pack',2)); v10.f.tick()
    assert(#v10.warms==1 and #v10.asks==0 and v10.f.state().phase=='warm')
    v10.o.status=status10; v10.f.tick(); assert(#v10.asks==1)
end
-- EVE past 160 m of every zone lets the classes go, once; so does a Coop session
walk(v2,0); v2.status='raid=up why=none tier=1 guid=1'; v2.f.tick()
walk(v2,50000); v2.f.tick(); assert(v2.asks[2]=='raid drop' and #v2.warms==1)
v2.status='raid=gone why=drop tier=1'; v2.clock=40; v2.f.tick(); v2.clock=42; v2.f.tick()
assert(#v2.warms==2 and v2.warms[2]=='off')
local v4=world(); walk(v4,15000); v4.f.tick(); v4.mode='host'; v4.f.tick(); v4.f.tick()
assert(#v4.warms==2 and v4.warms[2]=='off')
-- a link that refuses the ask: asked again
local v5=world(); local ask5=v5.o.ask
v5.o.ask=function() return false,'busy' end
walk(v5,15000); v5.f.tick(); v5.o.ask=ask5; v5.clock=2; v5.f.tick(); assert(#v5.warms==1)
-- a resting zone: no load. The classes of the dead boss stay until EVE leaves.
local v6=world(); walk(v6,0); v6.f.tick(); v6.status='raid=up why=none tier=1 guid=1'; v6.f.tick()
v6.status='raid=killed why=none tier=1 guid=1 hp=0 killer=1'; v6.f.tick(); v6.clock=5; v6.f.tick(); v6.f.tick()
assert(#v6.ledger==1 and #v6.warms==1 and #v6.asks==1)
-- sbo raid try: the load first, the spawn once it answers or after 5 s
local v7=world(); v7.warm='loading'; walk(v7,500000)
assert(v7.f.try('raven',2)); v7.f.tick()
assert(#v7.warms==1 and #v7.asks==0 and v7.f.state().phase=='warm')
assert(not v7.f.try('raven',2))
v7.warm='ready'; v7.f.tick(); assert(v7.asks[1]:match('^raid spawn 2 985040119 ') and v7.f.state().phase=='spawn')
local v8=world(); v8.warm='loading'; walk(v8,500000)
assert(v8.f.try('raven',2)); v8.clock=4.9; v8.f.tick(); assert(#v8.asks==0)
v8.clock=5; v8.f.tick(); assert(#v8.asks==1)
-- dropped while it loads, or a Coop session begins: no spawn
local v9=world(); v9.warm='loading'; walk(v9,500000)
assert(v9.f.try('raven',2) and v9.f.try('off') and v9.f.state().phase=='idle')
v9.f.try('raven',2); v9.mode='host'; v9.f.tick(); assert(v9.f.state().phase=='idle')

-- The gap rule: with escalation open, a boss above EVE's tier says so once when it is up, then has its rows put on her
-- every 2 s while it is up. Not in photo mode or a pause, not after it, not at her tier and never while closed.
local Gap=require('world.raids.zones.gap')
local function up(tier,body_tier)
    local g=world(); walk(g,500000); g.tier=tier
    assert(g.f.try('raven',body_tier)); g.status='raid=up why=none tier='..body_tier..' guid=1'
    g.f.tick(); assert(g.f.state().phase=='up')
    return g
end
local function run(g,s) for _=1,s*4 do g.clock=g.clock+0.25 g.f.tick() end end
local g=up(2,3)
assert(#g.words==1 and g.words[1]=='gap1' and #g.rows==0)
run(g,6)
assert(#g.rows==3 and g.rows[1][2]==Gap.ONE and g.rows[2][1]-g.rows[1][1]==2 and #g.words==1,#g.rows)
g.photo='photo mode is on'; run(g,6); g.photo=nil; g.paused=true; run(g,6); g.paused=false
assert(#g.rows==3)
run(g,1); assert(#g.rows==4)
g.tier=3; run(g,6); assert(#g.rows==4) -- she reached the boss's tier
g.tier=1; run(g,1); assert(#g.rows==5 and g.rows[5][2]==Gap.FAR)
g.status='raid=killed why=none tier=3 guid=1 hp=0 killer=1'; g.f.tick(); run(g,6); assert(#g.rows==5)
g=up(0,6); assert(g.words[1]=='gap2'); g.f.try('off'); run(g,6); assert(#g.rows==0)
for _,c in ipairs({{nil,6},{3,3},{6,1}}) do
    g=up(c[1],c[2]); run(g,10); assert(#g.rows==0 and #g.words==0,tostring(c[1])..' '..c[2])
end
-- a world with none of escalation's functions (the module is not there)
g=up(nil,6); g.o.tier,g.o.apply,g.o.say,g.o.paused=nil,nil,nil,nil; run(g,10)
assert(g.f.state().phase=='up')

-- sbo raid gap: that gap's rows every 2 s in place of the rule, without a difficulty tier too and with no boss for 30 s.
local function rows_of(x,from)
    local ids={}
    for i=from+1,#x.rows do ids[#ids+1]=x.rows[i][2]==Gap.ONE and '1' or x.rows[i][2]==Gap.FAR and '2' or '?' end
    return table.concat(ids)
end
local c=world(); walk(c,500000)
assert(c.f.gap('1') and rows_of(c,0)=='1'); run(c,29); assert(rows_of(c,0)==('1'):rep(15),rows_of(c,0))
run(c,10); assert(#c.rows==15 and c.logs[#c.logs]=='raid gap 1 ended: no raid boss is up',c.logs[#c.logs])
-- with a boss up it goes on, for 30 s after it too; not in photo mode or a pause
c=up(nil,3); c.f.gap('2'); run(c,100); assert(rows_of(c,0)==('2'):rep(51),#c.rows)
c.photo='photo mode is on'; run(c,6); c.photo=nil; c.paused=true; run(c,6); c.paused=false; assert(#c.rows==51)
c.f.try('off'); c.status='raid=gone why=drop tier=3'; run(c,60); assert(#c.rows==51+15,#c.rows)
-- in place of the rule: gap 1 under a boss of gap two, no rows with 0, the rule again with auto
c=up(0,6); c.f.gap('1'); run(c,6); assert(rows_of(c,0)=='1111',rows_of(c,0))
c.f.gap('0'); run(c,40); assert(#c.rows==4)
local n4=#c.rows; assert(c.f.gap('auto')); run(c,4); assert(rows_of(c,n4)=='22',rows_of(c,n4))
-- asked in a pause: the rows come after it
c=world(); walk(c,500000); c.paused=true; assert(c.f.gap('1') and #c.rows==0)
c.paused=false; run(c,1); assert(#c.rows==1)
-- refused in Online, with a friend linked, off a coop save and after sbo off; each ends it too. auto is never refused
for what,set in pairs({Online=function(x) x.online=true end,linked=function(x) x.mode='host' end,
        ['no coop save']=function(x) x.o.slot=function() return false,'no coop save' end end,
        ['is off']=function(x) x.o.off=function() return true end end}) do
    c=world(); walk(c,500000); assert(c.f.gap('1')); set(c); run(c,6)
    assert(#c.rows==1 and c.logs[#c.logs]:find(what,1,true),what)
    local fine,no=c.f.gap('2'); assert(not fine and no:find(what,1,true) and #c.rows==1,tostring(no))
    assert(c.f.gap('auto'))
end
-- the rows are not in: said at once, nothing goes on
c=world(); walk(c,500000); c.o.apply=function() return false,'no gap rows on EVE: not in' end
local fine,no=c.f.gap('1'); assert(not fine and no=='no gap rows on EVE: not in')

-- A kill with escalation open pays by EVE's tier and tells escalation nothing (world()'s beaten). The day's cap comes
-- from the ledger's own lines (every zone's, not a dropped line's, not another day's, not SP's raids).
local day=os.date('%Y-%m-%d',1765300000)
local function kill(h,tier) return h.f.pay('G6',tier,h.unix,h.tier) end
local h=world(); h.tier=2
assert(kill(h,3)==true and h.tier==2 and #h.ledger==1 and h.ledger[1].key==F.key('G6',3,h.unix))
assert(h.ledger[1].amount==10,'a kill above the tier pays by the tier')
h.unix=h.unix+900; kill(h,2); assert(h.ledger[2].amount==4) -- the zone's later kill
h.ledger[#h.ledger+1]={kind='pay',key='raidzW1t3@'..day..'#1765299000',amount=181,state='done'}
h.ledger[#h.ledger+1]={kind='pay',key='raidzW2t3@'..day..'#1765299001',amount=500,state='dropped'}
h.ledger[#h.ledger+1]={kind='pay',key='raidzW2t3@2025-01-01#1735700000',amount=500,state='done'}
h.ledger[#h.ledger+1]={kind='pay',key='raid6@'..day..'#1765299002',amount=150,state='done'}
assert(h.f.pay('G3',2,h.unix,2)==true and h.ledger[#h.ledger].amount==5,h.ledger[#h.ledger].amount) -- 10 cut at 200
local lines=#h.ledger
assert(h.f.pay('G5',2,h.unix,2)==true and #h.ledger==lines+1 and h.ledger[lines+1].amount==0,'the kill is written at 0')
assert(h.words[#h.words]=='capped' and h.told[#h.told][1]=='paid' and #h.words==1)
-- zone W3's boss of tier 3 down with EVE at that tier (nil: closed), SP's ledger refusing: the kill waits in phase pay
local function refused(tier)
    local k=world(); k.tier=tier; k.o.zones={{id='W3',world='WasteLandB',max=3,fixed=true,at={0,0,0}}}
    k.take=k.o.sp.pay; k.o.sp.pay=function() k.tries=(k.tries or 0)+1 return nil,'a run is on' end
    walk(k,0); k.f.tick(); k.status='raid=up why=none tier=3 guid=1'; k.f.tick()
    k.status='raid=killed why=none tier=3 guid=1 hp=0 killer=1'; k.f.tick(); k.f.tick()
    assert(k.f.state().phase=='pay' and #k.ledger==0 and k.tries==2)
    return k
end
local k=refused(2); k.o.sp.pay=k.take; k.f.tick(); k.f.tick()
assert(k.f.state().phase=='idle' and #k.ledger==1 and k.tier==2 and k.ledger[1].amount==10)
-- the kill stays with its save: loaded again later, it pays there, never on the save loaded in between. That save's
-- zones run meanwhile.
k=refused(2); local key_w3=F.key('W3',3,k.unix); k.o.sp.pay=k.take
k.seed=nil; k.f.tick(); k.f.tick(); assert(k.f.state().phase=='pay' and #k.ledger==0,'no save loaded')
k.seed,k.tier=43,1; k.f.tick(); k.f.tick()
assert(#k.ledger==0 and k.f.state().phase=='spawn' and #k.asks==2,'another save gets nothing of it')
k.status='raid=gone why=world tier=3'; k.f.tick(); k.seed,k.tier=42,2; k.f.tick()
assert(#k.ledger==1 and k.ledger[1].key==key_w3 and k.ledger[1].amount==10 and k.f.state().phase=='idle')
-- the tier of the kill holds: no answer any more (sbo off, Online) or a tier opened while it waits changes no pay
for _,now in ipairs({false,3}) do
    k=refused(2); k.tier=now or nil; k.o.sp.pay=k.take; k.f.tick()
    assert(#k.ledger==1 and k.ledger[1].amount==10,k.ledger[1] and k.ledger[1].amount)
end
-- no answer at the kill itself: the tier of the spawn, never the closed rate. Closed at the spawn, then opened: its tier
for _,c in ipairs({{2,nil,10},{nil,1,5},{nil,nil,15}}) do
    k=world(); k.tier=c[1]; k.o.zones={{id='W3',world='WasteLandB',max=3,fixed=true,at={0,0,0}}}; walk(k,0); k.f.tick()
    k.status='raid=up why=none tier=3 guid=1'; k.f.tick(); k.tier=c[2]
    k.status='raid=killed why=none tier=3 guid=1 hp=0 killer=1'; k.f.tick()
    assert(k.f.state().phase=='idle' and #k.ledger==1 and k.ledger[1].amount==c[3],k.ledger[1] and k.ledger[1].amount)
end
-- a retry with its own line in the ledger already, with a difficulty tier: that line is no kill of its day and is not
-- counted against the cap. The retry asks the first kill's amount (Schizo's rule of 2026-12-16): 5, cut to the 3 left of
-- the cap of 100 after the other zone's 97.
k=world(); k.tier=1; assert(kill(k,1)); k.ledger[2]={key='raidzW1t1@'..day..'#1',amount=97,state='done'}
local asked; k.o.sp.pay=function(_,amount) asked=amount return 500,'already paid' end
assert(kill(k,1) and asked==3,asked)
-- the test boss pays nothing
g=up(1,6); g.status='raid=killed why=none tier=6 guid=1 hp=0 killer=1'; g.f.tick()
assert(#g.ledger==0 and g.tier==1)
-- closed: 5 and 2 x the boss's tier, with no cap
local c=world()
for i=1,6 do assert(c.f.pay('G6',6,c.unix+i)); assert(c.ledger[i].amount==(i==1 and 30 or 12)) end

-- A god spot with escalation open: raid tier 6 always, MaxHP rate 21, no gap rows and no gap notice, a blink tick each
-- pass; the notice at 840 s and the enrage at 900 s of play, then the rows of a gap of two every 2 s.
local function god(tier)
    local d=world(); d.tier=tier
    d.o.zones[1]={id='G3',world='WasteLandB',max=6,god=true,at={0,0,0}}
    walk(d,0); d.f.tick()
    return d
end
for _,tier in ipairs({0,3,6}) do
    local d=god(tier)
    assert(d.f.state().tier==6 and d.asks[1]:match('^raid spawn 6 %d+ 0 0 0 0 0 0 21 1.5'),d.asks[1])
    assert(d.f.status():find('zone G3 WasteLandB max 6 god spot kills 0: spawn ',1,true),d.f.status())
    d.status='raid=up why=none tier=6 guid=1'; d.f.tick(); assert(#d.words==0 and d.told[1][1]=='near')
    run(d,800); assert(#d.words==0 and #d.rows==0 and d.blinks==3200,d.blinks)
    d.photo='photo mode is on'; run(d,300); d.photo=nil; d.paused=true; run(d,300); d.paused=false
    assert(#d.words==0 and d.blinks==3200)
    run(d,41); assert(#d.words==1 and d.words[1]=='enrage_soon' and #d.rows==0)
    run(d,60); assert(#d.words==2 and d.words[2]=='enrage' and #d.rows>=1 and d.rows[1][2]==Gap.FAR)
    local n=#d.rows; run(d,10); assert(#d.rows==n+5 and #d.words==2)
    d.status='raid=killed why=none tier=6 guid=1 hp=0 killer=1'; d.f.tick(); run(d,10); assert(#d.rows==n+5)
    assert(d.tier==tier and #d.ledger==1 and d.ledger[1].key:find('^raidzG3t6@'))
end
-- Whether the rule applies is fixed at the spawn: a boss asked while escalation was closed keeps its fight after it is
-- opened, at a god spot, in a zone and as the test boss.
local function opened(zone)
    local e=world(); e.o.zones[1]=zone; walk(e,0); e.f.tick()
    e.tier=0; e.status='raid=up why=none tier=1 guid=1'; e.f.tick(); run(e,1000) -- opened before the boss answers
    assert(e.f.state().phase=='up' and #e.rows==0 and #e.words==0 and e.blinks==0,#e.rows)
end
opened({id='G3',world='WasteLandB',max=6,god=true,at={0,0,0}})
opened({id='G2',world='WasteLandB',max=5,fixed=true,at={0,0,0}})
g=up(nil,6); g.tier=0; run(g,10); assert(#g.rows==0)
-- the same spot without a difficulty tier: as any zone of that max
local d=god(nil)
local plain=world(); plain.o.zones[1]={id='G3',world='WasteLandB',max=6,at={0,0,0}}; walk(plain,0); plain.f.tick()
assert(d.asks[1]==plain.asks[1] and d.f.status()==plain.f.status())
d.status='raid=up why=none tier=6 guid=1'; d.f.tick(); run(d,1000)
assert(#d.words==0 and #d.rows==0 and d.blinks==0)

-- Grade points (world/raids/grades.lua) over a fake file: a kill pays its body's rank x tier before its seeds, under
-- the same key, a third for the zone's later kill that day, half or a fifth below EVE's tier. The notice says them.
local Grades=require('world.raids.grades')
local function graded(h)
    h.gfile,h.gfail=nil,false
    h.o.grades=Grades.new({save=function() return 'save' end,read=function() return h.gfile or '' end,
        write=function(_,text) if h.gfail then return false end h.gfile=text return true end,log=function() end})
    return h
end
h=graded(world())
local brute,raven=Bodies.of('brute'),Bodies.of('raven')
assert(h.f.pay('G6',3,h.unix,nil,'raven')==true and h.o.grades.have()==9) -- rank 3 x 3
assert(h.gfile=='v1 grades\npaid '..F.key('G6',3,h.unix)..' 9\n' and h.ledger[1].key==F.key('G6',3,h.unix))
local t=h.told[#h.told]
assert(t[1]=='paid' and t[2]==15 and t[3]==515 and t[4]==9 and t[5]==9,table.concat(t,' '))
h.unix=h.unix+900; assert(h.f.pay('G6',3,h.unix,nil,'raven') and h.o.grades.have()==12) -- a third: 3
h.unix=h.unix+900; assert(h.f.pay('G5',4,h.unix,6,'brute') and h.o.grades.have()==13) -- rank 1 x 4, two below: 1
h.unix=h.unix+900; assert(h.f.pay('G3',6,h.unix,6,'brute',true) and h.o.grades.have()==37) -- a god spot: 4 x 6
assert(brute.home==1 and raven.home==5)
-- no body (an old caller): seeds only
h.unix=h.unix+900; assert(h.f.pay('G2',2,h.unix) and h.o.grades.have()==37 and #h.told[#h.told]==3)
-- the ledger refuses: the points are paid once at the first try, the seeds at the retry with the points' notice
h=graded(world())
local take=h.o.sp.pay
h.o.sp.pay=function() return nil,'a run is on' end
assert(h.f.pay('G6',2,h.unix,nil,'raven')==false and h.o.grades.have()==6 and #h.ledger==0)
assert(h.f.pay('G6',2,h.unix,nil,'raven')==false and h.o.grades.have()==6)
h.o.sp.pay=take
assert(h.f.pay('G6',2,h.unix,nil,'raven')==true and h.o.grades.have()==6 and #h.ledger==1)
t=h.told[#h.told]; assert(t[1]=='paid' and t[4]==6 and t[5]==6)
-- the wallet's write fails: no seeds either, the kill waits. Then both once.
h=graded(world()); h.gfail=true
local fine,no=h.f.pay('G6',2,h.unix,nil,'raven')
assert(fine==false and no==Grades.WRITE and #h.ledger==0 and h.o.grades.have()==0)
h.gfail=false
assert(h.f.pay('G6',2,h.unix,nil,'raven') and #h.ledger==1 and h.o.grades.have()==6)
-- the day's seeds earned: the capped notice with the points
h=graded(world()); h.tier=1
h.ledger[1]={kind='pay',key='raidzW1t1@'..day..'#1',amount=100,state='done'}
assert(h.f.pay('G6',1,h.unix,1,'brute')==true and h.ledger[2].amount==0)
t=h.told[#h.told]; assert(t[1]=='capped' and t[2]==1 and t[3]==1 and #h.words==0,t[1])
-- through the flow: the drawn body's rank, the god spot's 4 x 6; the test boss pays nothing
h=graded(world()); h.o.zones={{id='W3',world='WasteLandB',max=3,fixed=true,at={0,0,0}}}
walk(h,0); h.f.tick(); local key=h.f.state().key
h.status='raid=up why=none tier=3 guid=1'; h.f.tick(); h.status='raid=killed why=none tier=3 guid=1 hp=0 killer=1'
h.f.tick(); assert(h.o.grades.have()==Grades.rank(Bodies.of(key).home)*3,h.o.grades.have())
local d2=graded(god(2)); d2.status='raid=up why=none tier=6 guid=1'; d2.f.tick()
d2.status='raid=killed why=none tier=6 guid=1 hp=0 killer=1'; d2.f.tick(); assert(d2.o.grades.have()==24)
g=graded(up(1,6)); g.status='raid=killed why=none tier=6 guid=1 hp=0 killer=1'; g.f.tick()
assert(g.o.grades.have()==0 and g.gfile==nil)

print('flow_test ok')
