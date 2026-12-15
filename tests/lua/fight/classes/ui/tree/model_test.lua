-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/model.lua over the real store.lua on fake files (as steps_page_test.lua builds it): the open
-- (no class, a file that does not read), the columns and the state of each node, the counts, one Select buying one
-- step, opening a skill or buying and switching its variant, nothing in the ARM s after the open, each refusal in the
-- class tree page's words, the panel in the page's words and the mouse's focus on a present node only.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Model=require('fight.classes.ui.tree.model')
local StepsPage=require('fight.classes.ui.steps_page')
local Steps=require('fight.classes.progress.steps')
local Nodes=require('fight.classes.progress.skill_nodes')
local W=require('ui.text').en
local t=W.classes
local x=t.steps
local HEAD='v2 day=2026-12-14 got=0 used=0 missions=1.0 last=-\n'
local class,tier,now,file,full,writes=nil,nil,0,nil,false,0
local store
local points,spent=0,{}
local grades={have=function() return points end,spend=function(key,n)
    if spent[key] then return false,'already spent' end
    if points<n then return false,'few' end
    points,spent[key]=points-n,n
    return true
end}
local function new(text)
    file=text
    store=require('fight.classes.progress.store').new({save=function() return 'a' end,
        grades=function() return grades end,busy=function() end,
        read=function() return file end,
        write=function(_,s) if full then return false end writes=writes+1 file=s return true end,
        keep=function() return true end,tier=function() return tier end,day=function() return '2026-12-14' end,
        clock=function() return now end,say=function() end,log=function() end})
end
new(HEAD)
local now_store=setmetatable({},{__index=function(_,k) return store[k] end})
local m=Model.new({state=function() return class end,store=now_store,tier=function() return tier end,
    clock=function() return now end})
-- open
local ok,why=m.open(); assert(ok==false and why=='class')
class='vitalist'
new('what') -- A file that does not parse: the store's state.
ok,why=m.open(); assert(ok==false and why=='broken',tostring(why))
new(HEAD)
ok=m.open(); assert(ok==true)
local c,r=m.focus(); assert(c==1 and r==0)
now=now+1
-- columns
local cols=m.cols()
assert(#cols==3 and cols[1].id=='heal_pulse' and cols[2].id=='vital_strike' and cols[3].id=='second_wind')
assert(cols[1].nodes[0].state=='open' and cols[2].nodes[0].state=='open' and cols[3].nodes[0].state=='closed')
assert(cols[1].nodes[7] and cols[1].nodes[7].kind=='variant' and not cols[3].nodes[7])
assert(table.concat(cols[3].rows,',')=='0,2,4,6' and cols[3].nodes[4].i==2 and cols[3].nodes[4].kind=='node')
-- counts in the page's words (steps_page.lua's Page.value, short): no tier read yet, every node needs its tier
local D=W.difficulty
local wc=m.cols(W)
assert(wc[1].nodes[0].count=='0 / 59' and wc[1].nodes[1].count==x.tier:format(D[1]),wc[1].nodes[1].count)
assert(wc[1].nodes[6].count==x.tier:format(D[6]) and wc[3].nodes[0].count=='')
assert(cols[1].nodes[0].count=='0/59' and cols[1].nodes[1].count=='0/10' and cols[1].nodes[6].count=='0/9')
assert(cols[3].nodes[0].count=='' and cols[1].nodes[0].bought and not cols[3].nodes[0].bought)
assert(not cols[1].nodes[1].bought and not cols[1].nodes[7].bought)
-- states: tier nil locks every node
for _,col in ipairs(cols) do
    for rr,n in pairs(col.nodes) do if n.kind=='node' then assert(n.state=='locked',col.id..' '..rr) end end
end
assert(cols[1].nodes[7].state=='variant_buy')
tier=2; new(HEAD..'vitalist earned=5000 xp=5000\n')
cols=m.cols(); assert(cols[1].nodes[1].state=='buy' and cols[1].nodes[2].state=='locked')
new(HEAD..'vitalist earned=5000 xp=5000 heal_pulse=10.0.0.0.0.0\n')
cols=m.cols()
assert(cols[1].nodes[1].state=='full' and cols[1].nodes[2].state=='buy' and cols[1].nodes[3].state=='locked')
assert(cols[1].nodes[1].count=='10/10' and cols[1].nodes[0].count=='10/59' and cols[1].nodes[1].bought)
wc=m.cols(W)
assert(wc[1].nodes[1].count=='10/10' and wc[1].nodes[2].count=='0/10' and wc[1].nodes[0].count=='10 / 59')
assert(wc[1].nodes[3].count==x.tier:format(D[3]) and wc[1].nodes[6].count==x.tier:format(D[6]),wc[1].nodes[3].count)
tier=false; assert(m.cols(W)[1].nodes[3].count=='0/10','tier unread: the steps'); tier=2
tier=false; cols=m.cols(); assert(cols[1].nodes[2].state=='locked')
tier=6; new(HEAD..'tachyon earned=99999 xp=99999 surge=10.10.10.10.10.0\n'); class='tachyon'
cols=m.cols(); assert(cols[2].id=='surge' and cols[2].nodes[6].state=='locked') -- Sold none: later.
assert(m.cols(W)[2].nodes[6].count==x.later,m.cols(W)[2].nodes[6].count)
class='lancer'; new(HEAD..'lancer earned=99999 xp=99999 scanner=10.10.10.10.10.0 long_shot=3.0.0.0.0.0\n')
wc=m.cols(W); assert(wc[1].id=='scanner' and wc[1].nodes[6].count=='0/9' and wc[2].nodes[6].count==x.later)
tier=1; wc=m.cols(W)
assert(wc[1].nodes[6].count==x.tier:format(D[6]) and wc[2].nodes[1].count=='3/10' and wc[2].nodes[0].count=='3 / 50')
assert(wc[2].nodes[2].count==x.tier:format(D[2]) and wc[2].nodes[6].count==x.later,wc[2].nodes[2].count)
tier=6
class,tier='vitalist',2
-- point and move
new(HEAD..'vitalist earned=5000 xp=5000 heal_pulse=3.0.0.0.0.0:off\n')
assert(m.point(3,1)==false and m.point(9,0)==false)
assert(m.point(3,2)==true); c,r=m.focus(); assert(c==3 and r==2)
m.move('left'); c,r=m.focus(); assert(c==2 and r==2,c..' '..r)
m.move('up'); c,r=m.focus(); assert(c==2 and r==3)
-- the ARM s after the open: Select buys nothing and says the note
ok=m.open(); assert(ok)
m.point(1,1)
local said
ok,said=m.select(W); assert(ok==true and writes==0)
assert(said==StepsPage.note(t,'heal_pulse',1,store.of('vitalist'),2,W.difficulty),said)
now=now+Model.ARM
-- one Select, one step
local before=store.of('vitalist')
ok,said=m.select(W)
local after=store.of('vitalist')
assert(ok==true and writes==1 and after.skills.heal_pulse[1]==4 and after.xp==before.xp-Steps.price('heal_pulse',1,4))
assert(said==StepsPage.note(t,'heal_pulse',1,after,2,W.difficulty),said)
-- the panel of the focus
local p=m.panel(W)
assert(p.name=='Vitalist' and p.title==t.tools.heal_pulse and p.line==x.node:format(1,x.kinds.cooldown),p.line)
assert(p.value==StepsPage.value(x,'heal_pulse',1,after.skills.heal_pulse,2,W.difficulty) and p.value=='4 / 10, 500 XP')
assert(p.note==said and p.xp_label==x.xp and p.xp==after.xp..' / 25000',p.xp)
m.point(1,6); p=m.panel(W); assert(p.line==x.mastery:format(x.kinds.healing),p.line)
tier=6; p=m.panel(W); assert(p.xp==tostring(after.xp)); tier=2
-- refusals in the page's words
m.point(1,2); ok,said=m.select(W); assert(ok==false and said==x.why_before and writes==1,said)
m.point(1,1); new(HEAD..'vitalist earned=1 xp=1 heal_pulse=3.0.0.0.0.0\n')
ok,said=m.select(W); assert(ok==false and said==x.why_xp:format(499),said)
new(HEAD..'vitalist earned=9000 xp=9000 heal_pulse=10.10.0.0.0.0\n'); writes=0
m.point(1,3); ok,said=m.select(W); assert(ok==false and said==x.why_tier:format(W.difficulty[3]),said)
tier=false; ok,said=m.select(W); assert(ok==false and said==x.why_unread,said); tier=2
m.point(1,1); ok,said=m.select(W); assert(ok==false and said==x.all,said)
m.point(1,3); tier=3; full=true; ok,said=m.select(W); assert(ok==false and said==x.why_write and writes==0,said)
full=false
-- a closed root opens the skill
m.point(3,0)
p=m.panel(W); assert(p.title==t.tools.second_wind and p.value==x.open:format(1000),p.value)
ok,said=m.select(W); assert(ok==true and said==x.opened:format(t.tools.second_wind) and writes==1,said)
cols=m.cols(); assert(cols[3].nodes[0].state=='open' and cols[3].nodes[7])
ok,said=m.select(W); assert(ok==true and writes==1) -- An open root buys nothing.
new(HEAD..'vitalist earned=10 xp=10\n'); m.point(3,0)
ok,said=m.select(W); assert(ok==false and said==x.why_xp:format(990),said)
-- a closed skill's nodes say it is closed
m.point(3,2); p=m.panel(W); assert(p.note==x.why_closed,p.note)
ok,said=m.select(W); assert(ok==false and said==x.why_closed,said)
-- the variant: buy, then on, then off; its label the page's value
new(HEAD..'vitalist earned=10 xp=10\n'); points,spent=10,{}; writes=0
m.point(1,7)
assert(m.cols(W)[1].nodes[7].count==t.variants.price:format(60),m.cols(W)[1].nodes[7].count)
ok,said=m.select(W); assert(ok==false and said==x.why_points:format(50) and writes==0,said)
points=100
p=m.panel(W)
assert(p.line==t.variants.names.heal_pulse and p.value==t.variants.price:format(60),p.value)
assert(p.note==t.variants.does.heal_pulse:format(table.unpack(Steps.says('heal_pulse'))))
ok,said=m.select(W); assert(ok and said==t.variants.now_on:format('Slow pulse') and points==40,said)
assert(m.cols()[1].nodes[7].bought and m.cols()[1].nodes[7].state=='variant_on' and m.panel(W).value==t.variants.on)
assert(m.cols(W)[1].nodes[7].count==t.variants.on)
ok,said=m.select(W); assert(ok and said==t.variants.now_off:format('Slow pulse'),said)
assert(m.cols()[1].nodes[7].state=='variant_off' and m.panel(W).value==t.variants.off)
assert(m.cols(W)[1].nodes[7].count==t.variants.off)
ok,said=m.select(W); assert(ok and m.cols()[1].nodes[7].state=='variant_on' and points==40 and writes==3)
new(HEAD..'vitalist earned=10 xp=10\n'); points=0; m.point(2,7)
ok,said=m.select(W); assert(ok==false and said==x.why_points:format(60),said)
-- the focus stays on a present node when the tree shrinks (another file read)
new(HEAD..'vitalist earned=10 xp=10 second_wind=0.0.0\n'); m.point(3,7)
new(HEAD); c,r=m.focus(); assert(c==3 and r==6,c..' '..r)
-- no class: nothing, no panel words
class=nil; assert(#m.cols()==0 and m.panel(W).title=='' and m.select(W)==false)
print('classes tree model_test ok')
