-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/glow/glow.lua over a fake ledger, fake files and a fake sword: the tier of each kind of ledger key, which
-- lines unlock, the file's line parsed and written, one pick a save, each refusal, one notice for the first kill of a
-- tier.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Glow=require('world.raids.glow.glow')
local Clock,Flow=require('world.raids.clock'),require('world.raids.zones.flow')

-- The keys as raid.lua and zones/flow.lua write them.
local T=1800000000
assert(Glow.tier_of(Clock.kill_key(2,tostring(T)))==2 and Glow.tier_of(Clock.kill_key(6,'7656-1-'..T..'-4'))==6)
assert(Glow.tier_of(Flow.key('W1',3,T))==3 and Glow.tier_of(Flow.key('G3',6,T))==6)
for _,key in ipairs({Clock.warp_key(3,T),Clock.back_key(3,T),'raid7@2027-01-15#1','raid0@2027-01-15#1',
        'raidzW1t7@2027-01-15#1','raidzW1@2027-01-15#1','wt-3','tour-lily',''}) do
    assert(Glow.tier_of(key)==nil,key)
end

-- Every kill line counts whatever it paid: above the player's tier, capped (0 seeds), not settled yet. A dropped line,
-- a warp and a refund do not.
local function line(key,amount,state,kind) return {kind=kind or 'pay',key=key,amount=amount,state=state or 'done'} end
local open=Glow.unlocked({line('raidzW1t1@2027-01-15#1',0),line('raid2@2027-01-15#2',10,'pending'),
    line('raidzG2t5@2027-01-15#3',40,'unclear'),line('raidzG3t6@2027-01-15#4',40,'dropped'),
    line('raidwarp3#5',10,'done','spend'),line('raidback4#6',10)})
assert(open[1] and open[2] and open[5] and not open[3] and not open[4] and not open[6])
assert(next(Glow.unlocked({}))==nil and next(Glow.unlocked({line('raid2@2027-01-15#2',1)},'raid2@2027-01-15#2'))==nil)

assert(Glow.text(3)=='v1 glow=3\n')
for n=0,6 do assert(Glow.parse(Glow.text(n))==n and math.type(Glow.parse(Glow.text(n)))=='integer') end
assert(Glow.parse('v1 glow=4\r\n')==4 and Glow.parse(nil)==0)
for _,bad in ipairs({'','v1 glow=7\n','v1 glow=-1\n','v1 glow=33\n','v2 glow=3\n','glow=3\n','x v1 glow=3\n','v1 glow=\n',
        '\0\0'}) do assert(Glow.parse(bad)==0,bad) end

local files,key,why,lines,unread,full,reads={},'7-1',nil,{},nil,false,0
local told,logs,ticks={},{},{}
local g=Glow.new({save=function() return key,why end,
    read=function(k) reads=reads+1 return files[k] end,
    write=function(k,text) if full then return false end files[k]=text return true end,
    keys=function() return lines,unread end,
    sword={tick=function(tier) ticks[#ticks+1]=tier or 'none' end},
    tell=function(tier) told[#told+1]=tier end,log=function(m) logs[#logs+1]=m end})
-- no file: Off, and the sword is told so
assert(g.state()==0); g.tick(); assert(ticks[1]=='none' and reads==1,'the file is read once a save')
-- a locked tier is refused and nothing is written; an unlocked one is kept in the save's file
local ok,no=g.pick(3)
assert(ok==false and no=='locked' and g.state()==0 and files['7-1']==nil)
lines={line('raidzW1t3@2027-01-15#1',0)}
assert(g.pick(3)==true and g.state()==3 and files['7-1']=='v1 glow=3\n')
assert(select(2,g.pick(4))=='locked' and g.state()==3)
g.tick(); assert(ticks[2]==3)
-- another save has a pick of its own
key,files['7-2']='7-2','v1 glow=6\n'
assert(g.state()==6); g.tick(); assert(ticks[3]==6)
key='7-1'; assert(g.state()==3)
-- a ledger that cannot be read keeps the glow; a colour is refused with the ledger's reason, Off is not
lines,unread=nil,'not now'
g.tick(); assert(ticks[4]==3)
ok,no=g.pick(2); assert(ok==false and no=='not now' and g.state()==3)
assert(g.pick(0)==true and g.state()==0 and files['7-1']=='v1 glow=0\n')
g.tick(); assert(ticks[5]=='none')
-- not written: the old pick stays
lines,unread,full={line('raid3@2027-01-15#1',75)},nil,true
ok,no=g.pick(3); assert(ok==false and no=='write' and g.state()==0)
full=false; assert(g.pick(3)==true)
-- off a coop save, in Online or after sbo off: no pick, nothing written, the sword gives the glow back
key,why=nil,'online'
ok,no=g.state(); assert(ok==nil and no=='online')
ok,no=g.pick(3); assert(ok==false and no=='online'); ok,no=g.pick(0); assert(ok==false and no=='online')
g.tick(); assert(ticks[6]=='none')
-- a status that is not read keeps the glow and the pick; with no answer before it there is none
key,why=nil,Glow.UNREAD
g.tick(); assert(ticks[7]=='none' and g.state()==nil)
key,why='7-1',nil; g.tick(); assert(ticks[8]==3)
key,why=nil,Glow.UNREAD; g.tick(); assert(ticks[9]==3 and g.state()==3)
key,why='7-1',nil

-- one notice for the first kill of a tier (its line is in the ledger by then), none for the next, a warp or a refund
lines={line('raid3@2027-01-15#1',75),line('raidzW1t4@2027-01-15#2',160)}
g.paid('raidzW1t4@2027-01-15#2'); assert(#told==1 and told[1]==4)
lines[3]=line('raid4@2027-01-15#3',20); g.paid('raid4@2027-01-15#3'); assert(#told==1)
lines[4]=line('raidback6#4',10); g.paid('raidback6#4'); assert(#told==1)
-- an unread ledger: no notice, one log line
local n=#logs
lines,unread=nil,'not now'; g.paid('raid6@2027-01-15#5'); assert(#told==1 and #logs==n+1)
print('raids glow_test ok')
