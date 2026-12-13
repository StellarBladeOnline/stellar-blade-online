-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/tiers/traits.lua: each trait behind its own switch (set, state), the ones that move an enemy off in a Coop
-- session; frenzy: a tier 1 enemy that dies speeds up the other tier 1 enemies within 20 m for 6 s, at most once a
-- second, then gives them their tier's speed back; stop() ends every frenzy; stomp and quake only from an enemy in
-- battle, not stuck, with EVE's feet near its feet; frenzy and split only on a death the native part reports. Fakes
-- with neutral names.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Traits=require('fight.tiers.traits')

local speeds -- by address: the last speed asked (false: the tier's)
local body={speed=function(a,mul) speeds[a.address]=mul or false return true end}
-- half: its capsule's half height (cm), 90 by default; at.Z is its capsule's centre, so its feet are at.Z - half.
local function actor(address,x)
    local a={address=address,at={X=x,Y=0,Z=0},half=90,K2_GetActorLocation=function(self) return self.at end,
        IsRunningSkill=function(self) return self.skill==true end,IsBattle=function(self) return self.battle==true end,
        GetActorForwardVector=function() return {X=1,Y=0,Z=0} end,
        GetClass=function(self) return {GetFName=function() return {ToString=function() return self.class or 'X_C' end} end} end,
        K2_TeleportTo=function(self,to,rot) self.at,self.yaw=to,rot.Yaw self.moves=(self.moves or 0)+1 return true end}
    a.CapsuleComponent={GetScaledCapsuleHalfHeight=function() return a.half end}
    return a
end
local U={valid=function(o) return o~=nil and o.gone~=true and o or nil end,address=function(o) return o.address end}
local t,coop,logs,eve,fired,rnd,bursts
local split={} -- n, why: what the next burst says (2 bodies by default)
split.burst=function(at,yaw) bursts[#bursts+1]={at=at,yaw=yaw} return split.n or 2,split.why end
local hurt={}
hurt.fire=function(word) fired[#fired+1]=word if hurt.refuse then return false,hurt.refuse end return true end
local function new()
    speeds,t,coop,logs,eve,fired,rnd,bursts={},100,false,{},nil,{},0.5,{}
    hurt.refuse=nil
    return Traits.new({U=U,body=body,hurt=hurt,clock=function() return t end,coop=function() return coop end,
        split=split,eve=function() return eve end,random=function() return rnd end,
        log=function(m) logs[#logs+1]=m end})
end
local function rec(a,tier,listed) return {address=a.address,actor=a,tier=tier,boss=false,listed=listed} end

-- the switches: frenzy on by default; dash and blink off until a game test; an unknown name refused
local tr=new()
assert(tr.on('frenzy') and not tr.on('dash') and not tr.on('blink'))
assert(tr.set('frenzy',false)==true and not tr.on('frenzy'))
assert(tr.set('x',true)==false)
assert(tr.state()=='traits: frenzy off, dash off, blink off, stomp off, quake off, split off')
tr.set('frenzy',true)
tr.set('dash',true)
-- in a Coop session frenzy holds (it moves no enemy); dash stays off whatever its switch
coop=true
assert(tr.on('frenzy') and not tr.on('dash'))
assert(tr.state()=='traits: frenzy on, dash on (off in a Coop session), blink off, stomp off, quake off, split off',tr.state())

-- frenzy: c dies (it leaves the list as the native part's td= gives its address a death number); a (5 m) speeds up, b (30 m) and d (tier 2) do not
tr=new()
local a,b,c,d=actor(1,500),actor(2,3000),actor(3,0),actor(4,100)
tr.tick({rec(a,1,true),rec(b,1,true),rec(c,1,true),rec(d,2,true)})
assert(next(speeds)==nil)
local c_died={{seq=1,addr=3}}
tr.tick({rec(a,1,true),rec(b,1,true),rec(c,1,false),rec(d,2,true)},c_died)
assert(math.abs(speeds[1]-1.30*1.35)<1e-9 and speeds[2]==nil and speeds[4]==nil)
assert(logs[1]=='world tiers: frenzy: a tier 1 enemy fell, 1 nearby faster for 6 s',logs[1])
-- the same fall seen again: nothing more
speeds={}
tr.tick({rec(a,1,true),rec(b,1,true),rec(c,1,false)},c_died)
assert(next(speeds)==nil)
-- 6 s later: the tier's speed back
t=t+6.1
tr.tick({rec(a,1,true),rec(b,1,true)},c_died)
assert(speeds[1]==false)
-- c leaves the list with no death (SB pooled it, or a new group took its tier): no frenzy
tr=new()
tr.tick({rec(a,1,true),rec(c,1,true)})
tr.tick({rec(a,1,true),rec(c,1,false)})
assert(next(speeds)==nil and #logs==0)
-- off: no frenzy
tr=new()
tr.set('frenzy',false)
tr.tick({rec(a,1,true),rec(c,1,true)})
tr.tick({rec(a,1,true),rec(c,1,false)},c_died)
assert(next(speeds)==nil)
-- two falls within a second: one frenzy
tr=new()
local e=actor(5,200)
tr.tick({rec(a,1,true),rec(c,1,true),rec(e,1,true)})
tr.tick({rec(a,1,true),rec(c,1,false),rec(e,1,true)},c_died)
assert(speeds[1] and speeds[5])
speeds={}
t=t+0.5
tr.tick({rec(a,1,true),rec(e,1,false)},{c_died[1],{seq=2,addr=5}})
assert(next(speeds)==nil)
-- a freed actor that left the list did not fall in sight: no frenzy
tr=new()
local g=actor(6,0)
tr.tick({rec(a,1,true),rec(g,1,true)})
g.gone=true
tr.tick({rec(a,1,true),rec(g,1,false)},{{seq=1,addr=6}})
assert(next(speeds)==nil)
-- stop(): every frenzy ends at once
tr=new()
tr.tick({rec(a,1,true),rec(c,1,true)})
c.gone=nil
tr.tick({rec(a,1,true),rec(c,1,false)},c_died)
assert(speeds[1])
speeds={}
tr.stop()
assert(speeds[1]==false)

-- dash: a tier 2 enemy 20 m from EVE; the first tick only sets its first try 1.5-4 s later (random 0.5: 2.75 s)
tr=new()
tr.set('dash',true)
eve=actor(99,0)
local r2=actor(20,2000)
tr.tick({rec(r2,2,true)})
assert(r2.moves==nil)
t=t+2.7 tr.tick({rec(r2,2,true)})
assert(r2.moves==nil)
-- due: 9 m toward EVE, 20 cm up, facing her
t=t+0.1 tr.tick({rec(r2,2,true)})
assert(r2.moves==1 and r2.at.X==1100 and r2.at.Z==20 and math.abs(r2.yaw-180)<1e-9,tostring(r2.at.X))
assert(logs[#logs]=='world tiers: dash: a tier 2 enemy 9 m closer')
-- the next comes 8-12 s later (random 0.5: 10 s); now 11 m out: 8.5 m, never closer than 2.5 m
t=t+9.9 tr.tick({rec(r2,2,true)})
assert(r2.moves==1)
t=t+0.2 tr.tick({rec(r2,2,true)})
assert(r2.moves==2 and math.abs(r2.at.X-250)<1e-6)
-- 2.5 m out (under 10 m): no dash, another look 1 s later
t=t+11 tr.tick({rec(r2,2,true)})
assert(r2.moves==2)
-- fighting or running a skill: refused, another try 2 s later
local r3=actor(21,2000)
r3.battle=true
tr.tick({rec(r3,2,true)})
t=t+5 tr.tick({rec(r3,2,true)})
assert(r3.moves==nil)
r3.battle=nil r3.skill=true
t=t+2.1 tr.tick({rec(r3,2,true)})
assert(r3.moves==nil)
r3.skill=nil
t=t+2.1 tr.tick({rec(r3,2,true)})
assert(r3.moves==1)
-- no dash: off, in a Coop session, a boss, another tier, an enemy that left the list, no EVE
for _,case in ipairs({'off','coop','boss','tier','left','noeve'}) do
    tr=new()
    tr.set('dash',case~='off')
    coop=case=='coop'
    eve=case~='noeve' and actor(99,0) or nil
    local r=actor(30,2000)
    local rr=rec(r,case=='tier' and 3 or 2,case~='left')
    rr.boss=case=='boss'
    for _=1,3 do tr.tick({rr}) t=t+5 end
    assert(r.moves==nil,case)
end
-- blink: a tier 6 enemy; its first blink 3-7 s later (random 0.5: 5 s), then every 5-8 s (6.5 s): 2.6 m behind EVE
-- (she faces +X), across by (0.5-0.5)*140 = 0, at its own height, facing her
tr=new()
tr.set('blink',true)
eve=actor(99,0)
local v=actor(60,3000)
v.at.Z=40
tr.tick({rec(v,6,true)})
t=t+4.9 tr.tick({rec(v,6,true)})
assert(v.moves==nil)
t=t+0.2 tr.tick({rec(v,6,true)})
assert(v.moves==1 and v.at.X==-260 and v.at.Y==0 and v.at.Z==40 and v.yaw==0)
assert(logs[#logs]=='world tiers: blink: a tier 6 enemy behind EVE')
t=t+6.4 tr.tick({rec(v,6,true)})
assert(v.moves==1)
t=t+0.2 tr.tick({rec(v,6,true)})
assert(v.moves==2)
-- a floor tentacle never blinks; neither does a blink that is off, in a Coop session or without EVE
for _,case in ipairs({'tentacle','off','coop','noeve'}) do
    tr=new()
    tr.set('blink',case~='off')
    coop=case=='coop'
    eve=case~='noeve' and actor(99,0) or nil
    local w=actor(61,3000)
    if case=='tentacle' then w.class='CH_M_NA_14_Tentacle_C' end
    for _=1,4 do tr.tick({rec(w,6,true)}) t=t+5 end
    assert(w.moves==nil,case)
end
-- stomp: a tier 3 enemy in battle; its first look 1.5-4 s later (2.75 s); EVE 3 m away: stomped, she is hurt (the
-- stomp row)
tr=new()
tr.set('stomp',true)
eve=actor(99,0)
local br=actor(30,300)
br.battle=true
tr.tick({rec(br,3,true)})
t=t+2.8 tr.tick({rec(br,3,true)})
assert(fired[1]=='stomp' and #fired==1)
assert(logs[#logs]=='world tiers: stomp: a tier 3 enemy stomped 3.0 m from EVE',logs[#logs])
-- the next 6-9 s later (7.5 s); EVE at 5 m: a stomp out of reach, no hurt; at 8 m: no stomp, another look 1 s later
t=t+7.4 tr.tick({rec(br,3,true)})
assert(#fired==1)
br.at.X=500
t=t+0.2 tr.tick({rec(br,3,true)})
assert(#fired==1)
br.at.X=300
t=t+1 tr.tick({rec(br,3,true)})
assert(#fired==1,'the next stomp waits 6-9 s')
t=t+7 tr.tick({rec(br,3,true)})
assert(#fired==2)
-- a refused fire is said
hurt.refuse='the tier traits rows are not in'
t=t+8 tr.tick({rec(br,3,true)})
assert(logs[#logs]:find('(not fired: the tier traits rows are not in)',1,true),logs[#logs])
-- quake: a tier 5 enemy in battle 4 m from EVE starts a quake; it lands 1.2 s later and hurts her (the quake row)
tr=new()
tr.set('quake',true)
eve=actor(99,0)
local jg=actor(31,400)
jg.battle=true
tr.tick({rec(jg,5,true)})
t=t+2.8 tr.tick({rec(jg,5,true)})
assert(#fired==0)
t=t+1.0 tr.tick({rec(jg,5,true)})
assert(#fired==0)
t=t+0.3 tr.tick({rec(jg,5,true)})
assert(fired[1]=='quake' and logs[#logs]=='world tiers: quake: a tier 5 enemy quaked 4.0 m from EVE',logs[#logs])
-- the next 9-12 s later (10.5 s), the enemy 2 m aside (4.5 m out); EVE walks out to 6.3 m before it lands: no hurt
jg.at.Y=200
t=t+10.4 tr.tick({rec(jg,5,true)})
t=t+0.2 tr.tick({rec(jg,5,true)})
jg.at.X=600
t=t+1.3 tr.tick({rec(jg,5,true)})
assert(#fired==1)
-- a quake whose enemy fell before it lands does nothing
jg.at.X,jg.at.Y=400,-200
t=t+11 tr.tick({rec(jg,5,true)})
t=t+1.3 tr.tick({rec(jg,5,false)})
assert(#fired==1)
-- no stomp and no quake: off, in a Coop session, no hurt (no rows), a boss
for _,case in ipairs({'off','coop','nohurt','boss'}) do
    tr=case=='nohurt' and Traits.new({U=U,body=body,clock=function() return t end,coop=function() return false end,
        eve=function() return eve end,random=function() return 0.5 end,log=function() end}) or new()
    tr.set('stomp',case~='off') tr.set('quake',case~='off')
    coop=case=='coop'
    eve=actor(99,0)
    local a3,a5=rec(actor(40,200),3,true),rec(actor(41,200),5,true)
    a3.actor.battle,a5.actor.battle=true,true
    a3.boss,a5.boss=case=='boss',case=='boss'
    for _=1,6 do tr.tick({a3,a5}) t=t+1 end
    assert(#fired==0,case)
end
-- EVE on another floor: a walkway 8 m above, 2-3 m across. The heights are the feet: a tier 3 enemy with a 2 m half
-- height stands 1.1 m higher than EVE on her floor and still hurts her.
for _,case in ipairs({'above','below','same floor, bigger body'}) do
    tr=new()
    tr.set('stomp',true) tr.set('quake',true)
    eve=actor(99,0)
    eve.at.Z=case=='above' and 800 or case=='below' and -800 or 0
    local b3,b5=actor(42,300),actor(43,200)
    b3.battle,b5.battle=true,true
    if case=='same floor, bigger body' then b3.half,b3.at.Z=200,110 end
    for _=1,6 do tr.tick({rec(b3,3,true),rec(b5,5,true)}) t=t+1 end
    assert(#fired==(case=='same floor, bigger body' and 2 or 0),case..' '..#fired)
end
-- an enemy not in battle (it has not noticed EVE) neither stomps nor quakes
tr=new()
tr.set('stomp',true) tr.set('quake',true)
eve=actor(99,0)
for _=1,6 do tr.tick({rec(actor(44,300),3,true),rec(actor(45,200),5,true)}) t=t+1 end
assert(#fired==0)
-- stuck (SP's rule): an enemy that stayed within 1.5 m of one place for 10 s at its looks neither stomps nor quakes.
-- Once it moves it does again.
tr=new()
tr.set('stomp',true)
eve=actor(99,0)
local st=actor(46,300)
st.battle=true
tr.tick({rec(st,3,true)})
t=t+2.8 tr.tick({rec(st,3,true)})
t=t+7.6 tr.tick({rec(st,3,true)})
assert(#fired==2)
t=t+7.6 tr.tick({rec(st,3,true)})
assert(#fired==2,'stuck')
st.at.X,st.at.Y=150,-150
t=t+1 tr.tick({rec(st,3,true)})
assert(#fired==3)
-- split: a tier 4 enemy that dies (it leaves the list as the native part's td= gives its address a new death number,
-- its actor still there) bursts one time in five, facing EVE
tr=new()
tr.set('split',true)
eve=actor(99,0)
local sp=actor(50,500)
tr.tick({rec(sp,4,true)},{})
rnd=0.1
tr.tick({rec(sp,4,false)},{{seq=1,addr=50}})
assert(#bursts==1 and bursts[1].at.X==500 and bursts[1].yaw==180,tostring(bursts[1] and bursts[1].yaw))
assert(logs[#logs]=='world tiers: split: a tier 4 enemy burst into two',logs[#logs])
-- the other four in five: no burst, said
local sp2=actor(51,300)
rnd=0.5
tr.tick({rec(sp2,4,true)},{{seq=1,addr=50}})
tr.tick({rec(sp2,4,false)},{{seq=1,addr=50},{seq=2,addr=51}})
assert(#bursts==1 and logs[#logs]=='world tiers: split: a tier 4 enemy fell without splitting',logs[#logs])
-- a burst whose second body was not spawned says so
split.n,split.why=1,'refused'
local sp4=actor(54,300)
rnd=0.1
tr.tick({rec(sp4,4,true)},{{seq=2,addr=51}})
tr.tick({rec(sp4,4,false)},{{seq=2,addr=51},{seq=3,addr=54}})
assert(#bursts==2 and logs[#logs]=='world tiers: split: a tier 4 enemy burst into 1 of 2 (not spawned: refused)',
    logs[#logs])
split.n,split.why=nil,nil
-- no burst: an actor gone (left out of sight), off, in a Coop session, a boss; one that left the list with no death
-- (SB pooled or despawned it, or a new group took its tier); a death read before it left (at the first
-- tick after a stop no enemy was listed before, so no death starts a split); a death of another enemy
for _,case in ipairs({'gone','off','coop','boss','nodeath','old','other'}) do
    tr=new()
    tr.set('split',case~='off')
    coop=case=='coop'
    rnd=0.1
    local a=actor(52,300)
    local r=rec(a,4,true)
    r.boss=case=='boss'
    local died={{seq=1,addr=52}}
    tr.tick({r},case=='old' and died or {})
    a.gone=case=='gone'
    r=rec(a,4,false) r.boss=case=='boss'
    tr.tick({r},case=='nodeath' and {} or case=='other' and {{seq=1,addr=99}} or died)
    assert(#bursts==0,case)
end
-- stop() forgets which enemies were listed: a death read at the next tick starts no split then or later
tr=new()
tr.set('split',true)
rnd=0.1
local sp3=actor(53,300)
tr.tick({rec(sp3,4,true)},{})
tr.stop()
tr.tick({rec(sp3,4,true)},{{seq=1,addr=53}})
tr.tick({rec(sp3,4,false)},{{seq=1,addr=53}})
assert(#bursts==0)
print('traits_test ok')
