-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/choice/model.lua over the real store: the class played in focus at each open, the moves between the
-- 8 classes and the 3 buttons, the pairs' keys, what each class shows (its skills, Field dressing, the steps bought),
-- each button for the class played and for another one, a pick with its answer or refusal in the player's words, No
-- class on a coop save and never on the Online save, the respec's question, which a move or another price takes back,
-- and the class tree.
local F=dofile('tests/lua/fight/classes/ui/screens.lua')
local Model=require('fight.classes.ui.choice.model')
local W=require('ui.text').en
local t=W.classes
local tr,ch=t.trainer,t.choice
local s=F.progress({tier=2,points=0,file=F.HEAD..'vitalist earned=5000 xp=1000 heal_pulse=10.0.4.0.0.0\nlancer earned=100 xp=100\n'})
local class,why,picked,pick,price,back,respec,online,seeds,tree=nil,nil,{},{true},nil,nil,{true},false,nil,{true}
local m=Model.new({words=function() return W end,state=function() return class,why end,store=s.store,
    pick=function(id) picked[#picked+1]=id or 'none' if pick[1] then class=id end return table.unpack(pick) end,
    tier=function() return s.tier end,points=function() return seeds end,price=function() return price,back end,
    respec=function() return table.unpack(respec) end,tree=function() return table.unpack(tree) end,
    online=function() return online end})
local function view() return m.view(W) end
local function go(...) for _,w in ipairs({...}) do m.move(w) end end
-- no class yet: the first one in focus, nothing for it but Choose
m.open()
local v=view()
assert(v.title=='Class' and v.row==1 and v.col=='list' and #v.rows==8 and v.wallet=='')
assert(v.name=='Vitalist' and v.role=='Healing' and v.note==t.notes.vitalist and v.foot==ch.foot)
assert(#v.pairs==4 and v.pairs[4].name=='Balanced' and v.rows[8].id=='splicer' and v.rows[1].value=='')
assert(v.yours.name==t.none and v.yours.note==t.why_none and not v.yours.id and not v.yours.part)
assert(v.acts[1].label==ch.choose and not v.acts[1].off and v.acts[2].off and v.acts[3].off and v.acts[3].value=='')
-- the tiles: 4 active skills, then 4 passive ones, each with its mark whether it is in the game; the steps bought of
-- each side over all that the built skills sell; Field dressing, which the Vitalist has not
local Skills=require('fight.classes.burst.skills')
local Tree=require('fight.classes.ui.tree.model')
assert(#v.tiles==8 and v.tiles[1].icon=='heal_pulse' and v.tiles[5].name==t.tools.second_wind and v.tiles[8].icon=='field_medic')
local side={0,0}
for i,tile in ipairs(v.tiles) do
    assert(tile.built==Skills.built(tile.icon) and tile.name==t.tools[tile.icon],i)
    if tile.built then side[i<=4 and 1 or 2]=side[i<=4 and 1 or 2]+select(2,Tree.sums(tile.icon)) end
end
assert(#v.skills==2 and v.skills[1].name==ch.active and v.skills[2].name==ch.passive)
assert(v.skills[1].value=='14 / '..side[1] and math.abs(v.skills[1].part-14/side[1])<1e-6)
assert(v.skills[2].value=='0 / '..side[2] and v.skills[2].part==0 and not v.dressing)
local whole=true
for _,c in ipairs(Skills.ALL.vitalist) do whole=whole and Skills.built(c) end
assert(v.unbuilt==(not whole and ch.unbuilt or nil))
go('down'); v=view()
assert(v.id=='overseer' and v.dressing.icon=='dressing' and v.dressing.name==t.field_dressing
    and v.dressing.about==t.about.field_dressing)
-- A side with no skill in the game yet says so in the place of its numbers.
local passives=0
for i=Skills.SIDE+1,#Skills.ALL.overseer do
    if Skills.built(Skills.ALL.overseer[i]) then passives=passives+select(2,Tree.sums(Skills.ALL.overseer[i])) end
end
assert(v.skills[2].value==(passives>0 and '0 / '..passives or ch.unbuilt) and v.skills[2].part==0)
-- moves: the list wraps, the buttons do not, left and right change the column
go('up','up'); assert(view().row==8); go('down'); assert(view().row==1)
go('right'); v=view(); assert(v.col=='act' and v.acts[1].focus and v.row==1); go('up'); assert(view().acts[1].focus)
go('down','down','down'); assert(view().acts[3].focus); go('right'); assert(view().acts[3].focus)
go('left'); assert(view().col=='list')
-- LB and RB: the first class of the pair
m.step(1); assert(view().id=='exoguard'); go('down'); m.step(1); assert(view().id=='descender')
m.step(-1); m.step(-1); assert(view().id=='vitalist'); m.step(-1); assert(view().id=='tachyon')
-- a pick: Select goes to the button first, then picks and says so
m.open(); m.step(1); m.step(1); go('down'); assert(view().id=='lancer')
local ok,said,went=m.select(); assert(ok and not said and view().col=='act' and #picked==0)
pick={false,'cooling',12}; ok,said=m.select(); assert(ok==false and said==t.why_cooling:format(12) and class==nil)
pick={false,'asked'}; ok,said=m.select(); assert(ok and said==nil,'Online: the notice says it')
pick={true}; ok,said=m.select(); assert(ok and said==t.server.picked:format('Lancer') and class=='lancer')
v=view(); assert(v.rows[6].value==t.chosen and v.yours.name=='Lancer' and v.yours.xp=='100 / 25000' and v.yours.note=='')
assert(v.yours.pair=='attack' and v.yours.part==100/25000 and v.acts[1].label==t.none and not v.acts[2].off)
s.tier=6; v=view(); assert(v.yours.xp=='100' and v.yours.part==100/25000); s.tier=2
-- the next open: on the class played, right goes to its Class tree
m.open(); v=view(); assert(v.id=='lancer' and v.col=='list'); go('right'); assert(view().acts[2].focus)
ok,said,went=m.select(); assert(ok and not said and went=='tree')
tree={false,'busy'}; ok,said,went=m.select(); assert(ok==false and said==t.screen.why_busy and not went); tree={true}
-- the respec: no price, then a question, taken back by a move and by another price, then done
go('down'); v=view(); assert(v.acts[3].off and v.acts[3].value==tr.nothing)
ok,said=m.select(); assert(ok==false and said==t.why_nothing)
price,back,seeds=300,2500,1200; v=view(); assert(v.acts[3].value==tr.price:format(300) and v.wallet==tr.price:format(1200))
respec=nil -- Not run by the question: table.unpack(nil) would raise.
ok,said=m.select(); assert(ok and said==tr.confirm:format('Lancer',300,2500))
go('up','down'); ok,said=m.select(); assert(said==tr.confirm:format('Lancer',300,2500),'a move takes it back')
price=310; ok,said=m.select(); assert(said==tr.confirm:format('Lancer',310,2500),'another price asks again')
m.point('act',3); respec={true,310,2500}; ok,said=m.select(); assert(ok and said==tr.done:format(2500,310),said)
price=0; ok,said=m.select(); assert(said==tr.confirm_free:format('Lancer',2500) and view().acts[3].value==tr.free)
respec={true,0,2500}; ok,said=m.select(); assert(said==tr.done_free:format(2500))
m.select(); respec={false,'seeds',40}; ok,said=m.select(); assert(ok==false and said==t.why_seeds:format(40),said)
m.select(); respec={false,'asked'}; ok,said=m.select(); assert(ok and said==nil)
-- another class: Class tree and Respec refuse, the class played stays
m.point('row',1); v=view(); assert(v.id=='vitalist' and v.acts[2].off and v.acts[3].off and v.acts[1].label==ch.choose)
m.point('act',2); ok,said=m.select(); assert(ok==false and said==t.why_none)
m.point('act',3); ok,said=m.select(); assert(ok==false and said==t.why_none)
-- the class played: No class drops it on a coop save, on the Online save it stays
m.open(); m.point('act',1); online=true; v=view(); assert(v.acts[1].label==t.chosen and v.acts[1].off)
local n=#picked; ok=m.select(); assert(ok==false and #picked==n and class=='lancer')
online=false; ok,said=m.select(); assert(ok and said==t.note_none and class==nil and picked[#picked]=='none')
print('classes choice model_test ok')
