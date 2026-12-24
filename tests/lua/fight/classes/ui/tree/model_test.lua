-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/model.lua over the real store.lua on a file in memory: the open (no class, a file that does not
-- read), the columns with the state and the steps of each node, one Select buying one step, opening a skill or buying
-- and switching its variant, nothing in the ARM s after the open, each refusal in the class tree page's words, the top
-- (the XP, the tiers with their caps), the panel of each kind of row and the mouse's focus on a present node only.
local F=dofile('tests/lua/fight/classes/ui/screens.lua')
local Model=require('fight.classes.ui.tree.model')
local Steps=require('fight.classes.progress.steps')
local W=require('ui.text').en
local t=W.classes
local x,va,ch=t.steps,t.variants,t.choice
local HEAD=F.HEAD
local class=nil
local s=F.progress({points=0,file=HEAD})
local m=Model.new({state=function() return class end,store=s.store,tier=function() return s.tier end,clock=F.now})
-- open
local ok,why=m.open(); assert(ok==false and why=='class' and m.head(W)==nil and m.panel(W)==nil)
class='vitalist'
s.new('what') -- A file that does not parse: the store's state.
ok,why=m.open(); assert(ok==false and why=='broken',tostring(why))
s.new(HEAD)
assert(m.open()==true and m.class()=='vitalist')
local c,r=m.focus(); assert(c==1 and r==0)
F.clock=F.clock+1
-- columns
local cols=m.cols()
assert(#cols==8 and cols[1].id=='heal_pulse' and cols[2].id=='vital_strike' and cols[5].id=='second_wind')
assert(cols[1].nodes[0].state=='open' and cols[2].nodes[0].state=='open' and cols[5].nodes[0].state=='closed')
assert(cols[1].nodes[0].sum==0 and cols[1].nodes[0].all==60 and not cols[1].nodes[0].price and cols[5].nodes[0].price==1000)
assert(cols[1].nodes[7].kind=='variant' and cols[1].nodes[7].state=='variant_buy' and not cols[5].nodes[7])
assert(table.concat(cols[5].rows,',')=='0,1,2,3' and cols[5].nodes[2].kind=='node' and cols[5].nodes[2].cap==0)
assert(cols[1].nodes[1].icon=='cooldown' and cols[1].nodes[6].icon=='healing' and cols[1].nodes[6].sold==10)
-- a tier that cannot be read locks every node
for _,col in ipairs(cols) do
    for rr,n in pairs(col.nodes) do if n.kind=='node' then assert(n.state=='locked' and n.n==0 and n.cap==0,col.id..' '..rr) end end
end
-- every node is open from the first tier, each up to the tier's cap
for tier,cap in ipairs({2,4,5,7,9,10}) do
    s.tier=tier; s.new(HEAD..'vitalist earned=99999 xp=99999\n')
    cols=m.cols()
    for i=1,6 do
        local n=cols[1].nodes[i]
        assert(n.state=='buy' and n.cap==math.min(cap,n.sold),tier..' '..i..' '..n.cap)
    end
end
s.tier=2; s.new(HEAD..'vitalist earned=5000 xp=5000 heal_pulse=10.0.4.0.0.0\n')
cols=m.cols()
assert(cols[1].nodes[1].state=='full' and cols[1].nodes[1].n==10 and cols[1].nodes[1].cap==4)
assert(cols[1].nodes[2].state=='buy' and cols[1].nodes[3].state=='locked' and cols[1].nodes[3].n==4)
assert(cols[1].nodes[0].sum==14)
s.tier=6; s.new(HEAD..'lancer earned=99999 xp=99999 long_shot=10.10.10.10.10.0\n'); class='lancer'
cols=m.cols(); assert(cols[2].id=='long_shot' and cols[2].nodes[6].state=='locked' and cols[2].nodes[6].sold==0)
m.point(2,6); local p=m.panel(W)
assert(p.count==x.later and p.sold==0 and not p.act and not p.price and not p.why and p.text~='',p.count)
-- only the XP is missing: not the same as locked
s.tier=2; s.new(HEAD..'lancer earned=9 xp=9 long_shot=4.0.0.0.0.0\n'); cols=m.cols()
assert(cols[2].nodes[2].state=='xp' and cols[2].nodes[1].state=='locked' and cols[2].nodes[6].state=='locked')
-- a skill that is not in the game yet: itself alone, its line, no button, a refusal
class='splicer'; s.new(HEAD..'splicer earned=9999 xp=9999\n'); cols=m.cols()
assert(cols[4].id=='splice' and cols[4].nodes[0].state=='unbuilt' and #cols[4].rows==1 and not cols[4].nodes[1])
m.point(4,0); p=m.panel(W)
assert(p.title==t.tools.splice and p.text==t.about.splice and p.why==ch.unbuilt and p.kicker==ch.active)
assert(not p.act and not p.price and p.count=='' and m.point(4,1)==false)
assert(m.open()); m.point(4,0); F.clock=F.clock+1
local yes,told=m.select(W); assert(yes==false and told==ch.unbuilt and s.writes==0)
-- the pages: the same lane of the other one and back
m.point(2,3); m.move('page'); c,r=m.focus(); assert(c==6 and r==0 and m.panel(W).kicker==ch.passive); m.move('page')
c,r=m.focus(); assert(c==2 and r==0)
-- the top
class,s.tier='vitalist',2; s.new(HEAD..'vitalist earned=5000 xp=5000\n')
local h=m.head(W)
assert(h.id=='vitalist' and h.name=='Vitalist' and h.role=='Healing' and h.pair=='healing' and h.xp=='5000 / 25000')
assert(h.part==0.2 and h.xp_label==x.xp and #h.tiers==6)
assert(h.tiers[1].open and not h.tiers[1].on and h.tiers[2].on and h.tiers[2].open and not h.tiers[3].open)
assert(h.tiers[1].name==W.difficulty[1] and h.tiers[2].cap=='4 / 10' and h.tiers[6].cap=='10 / 10')
s.tier=6; h=m.head(W); assert(h.xp=='5000' and h.part==nil and h.tiers[6].on)
s.tier=false; h=m.head(W); assert(not h.tiers[1].open and not h.tiers[1].on and h.xp=='5000 / 25000')
s.tier=2
-- point and move
s.new(HEAD..'vitalist earned=5000 xp=5000 heal_pulse=3.0.0.0.0.0:off\n')
assert(m.point(5,4)==false and m.point(9,0)==false)
assert(m.point(5,2)==true); c,r=m.focus(); assert(c==5 and r==2)
m.move('left'); c,r=m.focus(); assert(c==5 and r==1); m.move('up'); c=m.focus(); assert(c==4)
m.point(2,1); m.move('up'); c,r=m.focus(); assert(c==1 and r==1)
-- the ARM s after the open: Select buys nothing
assert(m.open()); m.point(1,1)
local said
ok,said=m.select(W); assert(ok==true and said==nil and s.writes==0)
F.clock=F.clock+Model.ARM+0.01
-- the panel of a node, then one Select, one step
p=m.panel(W)
assert(p.kicker==t.tools.heal_pulse and p.title==x.kinds.cooldown and p.icon[1]=='kinds' and p.icon[2]=='cooldown')
assert(p.count=='3 / 10' and p.n==3 and p.cap==4 and p.sold==10 and p.act==t.screen.buy and p.off==false and not p.why)
assert(p.now and p.next and p.now~=p.next and p.price==(x.price:format(Steps.price('heal_pulse',1,4)):gsub('%.$','')),p.price)
local before=s.store.of('vitalist')
ok,said=m.select(W)
local after=s.store.of('vitalist')
assert(ok==true and said==nil and s.writes==1 and after.skills.heal_pulse[1]==4)
assert(after.xp==before.xp-Steps.price('heal_pulse',1,4))
-- the tier's cap: the panel says which tier takes more and Select refuses in the same words
p=m.panel(W)
assert(p.count=='4 / 10' and p.off==true and p.act==t.screen.buy and p.why==x.why_tier:format(W.difficulty[3]),p.why)
ok,said=m.select(W); assert(ok==false and said==p.why and s.writes==1,said)
m.point(1,6); p=m.panel(W); assert(p.kicker==x.mastery:format(t.tools.heal_pulse) and p.title==x.names.lifeline)
assert(p.icon[1]=='kinds' and p.icon[2]=='healing','the picture stays that of its kind')
-- the other refusals
m.point(1,1); s.new(HEAD..'vitalist earned=1 xp=1 heal_pulse=3.0.0.0.0.0\n')
ok,said=m.select(W); assert(ok==false and said==x.why_xp:format(499) and m.panel(W).why==said and m.panel(W).off,said)
s.new(HEAD..'vitalist earned=9000 xp=9000 heal_pulse=10.10.4.0.0.0\n')
m.point(1,3); s.tier=false; ok,said=m.select(W); assert(ok==false and said==x.why_unread,said); s.tier=2
m.point(1,1); ok,said=m.select(W); assert(ok==false and said==x.all,said)
p=m.panel(W); assert(not p.act and p.why==x.all and not p.now and not p.price)
m.point(1,2); s.tier=6; local real=s.live.buy
s.live.buy=function() return false,'write' end
ok,said=m.select(W); assert(ok==false and said==x.why_write,said); s.live.buy=real
-- a closed skill: its price and Open; Select opens it, once
s.new(HEAD..'vitalist earned=5000 xp=5000\n'); m.point(5,0)
p=m.panel(W)
assert(p.title==t.tools.second_wind and p.icon[1]=='icons' and p.act==ch.open and p.off==false and p.kicker==ch.passive)
assert(p.price==(x.price:format(1000):gsub('%.$','')) and p.count=='')
ok,said=m.select(W); assert(ok==true and said==x.opened:format(t.tools.second_wind) and s.writes==1,said)
cols=m.cols(); assert(cols[5].nodes[0].state=='open' and cols[5].nodes[7])
ok,said=m.select(W); assert(ok==true and s.writes==1) -- An open skill buys nothing.
p=m.panel(W); assert(p.count:find('^0 / ') and not p.act and p.text==t.about.second_wind)
s.new(HEAD..'vitalist earned=10 xp=10\n'); m.point(5,0)
p=m.panel(W); assert(p.off and p.why==x.why_xp:format(990))
ok,said=m.select(W); assert(ok==false and said==p.why,said)
-- a closed skill's nodes say it is closed and show what a step gives
m.point(5,2); p=m.panel(W); assert(p.why==x.why_closed and p.off and p.now and p.price,p.why)
ok,said=m.select(W); assert(ok==false and said==x.why_closed,said)
-- the variant: buy, then on, then off
s.new(HEAD..'vitalist earned=10 xp=10\n'); s.points=10
m.point(1,7); p=m.panel(W)
assert(p.icon[1]=='variants' and p.icon[2]=='heal_pulse' and p.kicker==ch.variant:format(t.tools.heal_pulse))
assert(p.title==va.names.heal_pulse and p.price==va.price:format(60) and p.act==ch.buy and p.count=='')
assert(p.text==va.does.heal_pulse:format(table.unpack(Steps.says('heal_pulse'))))
ok,said=m.select(W); assert(ok==false and said==x.why_points:format(50) and s.writes==0,said)
s.points=100
ok,said=m.select(W); assert(ok and said==va.now_on:format('Slow pulse') and s.points==40,said)
p=m.panel(W); assert(p.count==va.on and p.act==ch.turn_off and not p.price and m.cols()[1].nodes[7].state=='variant_on')
ok,said=m.select(W); assert(ok and said==va.now_off:format('Slow pulse'),said)
p=m.panel(W); assert(p.count==va.off and p.act==ch.turn_on and m.cols()[1].nodes[7].state=='variant_off')
ok,said=m.select(W); assert(ok and m.cols()[1].nodes[7].state=='variant_on' and s.points==40 and s.writes==3)
-- the focus stays on a present node when the tree shrinks (another file read)
s.new(HEAD..'vitalist earned=10 xp=10 second_wind=0.0.0\n'); m.point(5,7)
s.new(HEAD); c,r=m.focus(); assert(c==5 and r==3,c..' '..r)
-- no class: nothing
class=nil; assert(#m.cols()==0 and m.panel(W)==nil and m.head(W)==nil and m.select(W)==false)
print('classes tree model_test ok')
