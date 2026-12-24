-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/tree/view.lua over the fake kit with the real model and store: the base group and the 4 lane groups,
-- all taking the mouse; the two pages by LB and RB and by clicks, the skills not in the game yet; the open (refused
-- with another screen open, the kit off or no class); the dots (bought, sold at this tier); the same step bought by
-- keys alone and by clicks alone, a skill opened, a variant bought and switched; the mouse alone moves no focus; every
-- row reached by the arrows and by clicks; a hover ring on another node only; textures set once; the guards; Back;
-- every place inside its lane; every language's longest texts in their places.
local F=dofile('tests/lua/fight/classes/ui/screens.lua')
local View=require('fight.classes.ui.tree.view')
local Model=require('fight.classes.ui.tree.model')
local Layout=require('fight.classes.ui.tree.layout')
local Shell=require('fight.classes.ui.shell')
local Art=require('fight.classes.ui.art')
local StepsPage=require('fight.classes.ui.steps_page')
local Classes=require('fight.classes.classes')
local Nodes=require('fight.classes.progress.skill_nodes')
local Skills=require('fight.classes.burst.skills')
local Steps=require('fight.classes.progress.steps')
local W=require('ui.text').en
local t=W.classes
local x,ch=t.steps,t.choice
local kit=F.kit
local s=F.progress({tier=2,points=0,file=F.HEAD..'vitalist earned=90000 xp=20000\n'})
local class='vitalist'
local model=Model.new({state=function() return class end,store=s.store,tier=function() return s.tier end,clock=F.now})
local back=0
local screen=View.new(F.shared(W,{model=model,back=function() back=back+1 end}))
assert(table.concat(F.added,' ')=='class_tree class_tree_lane1 class_tree_lane2 class_tree_lane3 class_tree_lane4' and View.LANES==4)
for _,name in ipairs(F.added) do assert(F.places[name].hit and F.places[name].fixed,name) end
local v,lanes=nil,nil
local function views() v=F.views.class_tree; lanes={}; for i=1,4 do lanes[i]=F.views[View.LANE..i] end end
views()
-- closed: no input
screen.tick(); screen.frame(); screen.nav('down'); screen.nav('click'); assert(not kit.holder and #kit.sounds==0)
-- refused
F.busy=true; local ok,why=screen.open(); assert(ok==false and why=='busy'); F.busy=false
kit.off_=true; ok,why=screen.open(); assert(ok==false and why=='off'); kit.off_=false
class=nil; ok,why=screen.open(); assert(ok==false and why=='class' and not screen.is_open()); class='vitalist'
-- open
assert(screen.open() and screen.is_open() and kit.holder=='class_tree' and F.alpha.class_tree==0)
for i=1,4 do
    assert(F.shown[View.LANE..i] and F.places[View.LANE..i].y==Layout.top(i) and F.places[View.LANE..i].x==Layout.LEFT)
end
F.frames({screen},Shell.OPEN+0.05); assert(F.alpha.class_tree==1 and F.alpha.class_tree_lane4==1)
assert(v.title.s==x.title and v.name.s=='Vitalist' and v.xp.s=='20000 / 25000' and v.xp_bar.lit==60 and v.foot.s==ch.tiers)
assert(v.tiers[2].icon.img.tex=='tiers/dusk' and v.tiers[2].cap.s=='4 / 10' and v.tier_line.x==160+430)
-- The count under a skill's name stands clear of it and above the line between two lanes.
assert(lanes[1].rows[0].label.y-lanes[1].rows[0].name.y>=56 and lanes[1].rows[0].label.y+40<=357)
assert(lanes[1].rows[0].name.s==t.tools.heal_pulse and lanes[1].rows[0].label.s=='0 / 60')
assert(v.pages[1].name.s==ch.active and v.pages[2].name.s==ch.passive and v.pages[1].line.c.A==1 and v.pages[2].line.c.A<1)
local Skills=require('fight.classes.burst.skills')
for i=1,4 do
    local id=Skills.ALL.vitalist[i]
    assert(lanes[i].rows[0].name.s==t.tools[id] and lanes[i].rows[0].icon.img.tex=='icons/'..id)
    assert((lanes[i].rows[0].label.s==ch.unbuilt)==not Skills.built(id) and (lanes[i].rows[1].name.s~='')==Skills.built(id),id)
end
assert(lanes[1].rows[1].name.s==x.kinds.cooldown and lanes[1].rows[1].icon.img.tex=='kinds/cooldown')
assert(lanes[1].rows[4].name.s==x.names.later and lanes[1].rows[4].icon.img.tex=='kinds/healing')
assert(lanes[1].rows[1].dots.lit==0 and lanes[1].rows[1].dots.shown==4,'the tier sells 4 steps of each node')
assert(lanes[1].rows[7].icon.img.tex=='variants/heal_pulse' and lanes[1].rows[7].name.s==t.variants.names.heal_pulse)
assert(lanes[2].rows[7].icon.img.tex=='variants/vital_strike','each variant has its own icon')
-- the passive page: the same lane, three nodes, a line over the places it has none; back again
screen.nav('tab_right'); assert(model.focus()==5 and v.pages[2].line.c.A==1 and lanes[1].rows[0].name.s==t.tools.second_wind)
assert(lanes[1].rows[0].label.s==x.open:format(1000),lanes[1].rows[0].label.s)
assert(lanes[1].rows[4].name.s=='' and lanes[1].rows[4].icon.img.c.A==0 and lanes[1].rows[4].frame.img.c.A==0)
assert(lanes[1].rows[4].line.c.A==0 and lanes[1].rows[3].line.c.A>0 and lanes[1].rows[4].gap.c.A==0,'closed: no line past its nodes')
assert(lanes[1].rows[7].frame.img.c.A==0,'no variant on a closed skill')
screen.nav('tab_left'); assert(model.focus()==1 and lanes[1].rows[0].name.s==t.tools.heal_pulse)
-- by keys alone: a step, up to the tier's cap, then the refusal
assert(lanes[1].root_focus.img.c.A==1 and lanes[1].focus.img.c.A==0 and v.title2.s==t.tools.heal_pulse)
screen.nav('right'); assert(lanes[1].focus.img.c.A==1 and lanes[1].focus.img.x==Layout.x(1)-155 and v.title2.s==x.kinds.cooldown)
assert(v.act_label.s==t.screen.buy and v.act_lit.img.c.A==1 and v.act.img.c.A==0 and v.bar.shown==16 and v.bar.lit==0)
for i=1,4 do F.clock=F.clock+0.3; screen.nav('select'); assert(s.writes==i and lanes[1].rows[1].dots.lit==i) end
assert(v.count.s=='4 / 10' and v.bar.lit==16 and v.why.s==x.why_tier:format(W.difficulty[3]) and v.act.img.c.A>0)
screen.nav('select'); assert(s.writes==4 and kit.sounds[#kit.sounds]=='refuse')
-- a closed skill opened: its variant and its lines come
screen.nav('tab_right'); screen.nav('left'); assert(v.act_label.s==ch.open)
screen.nav('select'); assert(s.writes==5 and v.why.s==x.opened:format(t.tools.second_wind) and lanes[1].rows[7].frame.img.c.A==1)
assert(lanes[1].rows[4].gap.c.A>0 and lanes[1].rows[4].line.c.A>0,'the line runs on to the variant')
assert(v.act_label.s=='' and v.act.img.c.A==0 and v.act_lit.img.c.A==0,'an open skill has no button')
-- by clicks alone; the mouse alone moves no focus
local function over(name,z)
    local p=F.places[name]
    kit.x,kit.y=p.x+z.x+z.w/2,p.y+z.y+z.h/2
    F.frames({screen},0.15)
end
over('class_tree',v.pages[1].zone); screen.nav('click'); assert(model.focus()==1 and v.pages[1].line.c.A==1)
screen.nav('click'); assert(model.focus()==1,'the page shown: nothing'); local writes=s.writes
over('class_tree_lane2',lanes[2].rows[3].zone)
local c,r=model.focus(); assert(c==1 and r==0 and writes==5 and lanes[2].over.img.c.A>0 and lanes[2].over.img.x==Layout.x(3)-155)
screen.nav('click'); c,r=model.focus(); assert(c==2 and r==3 and s.writes==5,'the first click only shows it')
F.frames({screen},0.15); screen.nav('click'); assert(s.writes==6 and lanes[2].rows[3].dots.lit==1,'the second buys')
over('class_tree',v.act_zone); assert(v.act_over.img.c.A==1 and lanes[2].over.img.c.A==0)
screen.nav('click'); assert(s.writes==7 and lanes[2].rows[3].dots.lit==2,'the button buys')
kit.x,kit.y=2000,100; F.frames({screen},0.15); screen.nav('click'); assert(s.writes==7 and select(2,model.focus())==3)
over('class_tree',v.pages[2].zone); screen.nav('click'); over('class_tree_lane1',lanes[1].rows[5].zone); screen.nav('click')
c,r=model.focus(); assert(c==6 and lanes[1].over.img.c.A==0,'no node there')
over('class_tree',v.pages[1].zone); screen.nav('click')
-- a variant bought and switched
s.points=60; over('class_tree_lane1',lanes[1].rows[7].zone); screen.nav('click'); assert(v.act_label.s==ch.buy)
screen.nav('click'); assert(s.points==0 and lanes[1].rows[7].label.s==t.variants.on and v.act_label.s==ch.turn_off)
over('class_tree',v.act_zone); screen.nav('click'); assert(lanes[1].rows[7].label.s==t.variants.off)
-- every row by the arrows and by a click
local function key(a,b) return a..','..b end
local seen,todo={},{{1,0}}
while #todo>0 do
    local cc,rr=table.unpack(table.remove(todo))
    if not seen[key(cc,rr)] then
        seen[key(cc,rr)]=true
        for _,d in ipairs({'up','down','left','right'}) do
            model.point(cc,rr); screen.nav(d); todo[#todo+1]={model.focus()}
        end
    end
end
local all=0
for cc,col in ipairs(model.cols()) do for _,rr in ipairs(col.rows) do
    all=all+1; assert(seen[key(cc,rr)],'arrows: '..key(cc,rr))
    if Layout.page(model.focus())~=Layout.page(cc) then screen.nav('tab_right') end
    model.point((Layout.page(cc)-1)*4+cc%4+1,0)
    local lane=Layout.lane(cc)
    over(View.LANE..lane,lanes[lane].rows[rr].zone); screen.nav('click')
    local fc,fr=model.focus(); assert(fc==cc and fr==rr,'click: '..key(cc,rr))
end end
assert(all>=8+8+5+5)
-- a tick that changes nothing sets no texture; a full node takes SB's lit frame
local before=F.textures; screen.tick(); screen.tick(); assert(F.textures==before)
s.new(F.HEAD..'vitalist earned=90000 xp=0 heal_pulse=10.0.0.0.0.0\n'); screen.nav('tab_left')
assert(lanes[1].rows[1].full.img.c.A==1 and lanes[1].rows[1].frame.img.c.A==0 and lanes[1].rows[1].dots.shown==10)
assert(lanes[1].rows[1].full.img.tex=='tex:'..Art.frame('full'))
-- Back, the input back a moment later
screen.nav('back'); assert(not screen.is_open() and back==1 and kit.holder=='class_tree')
F.clock=F.clock+Shell.BACK; screen.tick(); assert(not kit.holder); F.frames({screen},Shell.CLOSE+0.1)
for _,name in ipairs(F.added) do assert(F.shown[name]==false,name) end
-- another class: its first page, no node of the class before left on a skill that has none
class='lancer'; assert(screen.open() and model.focus()==1 and lanes[1].rows[0].name.s==t.tools.scanner)
assert(lanes[4].rows[0].name.s==t.tools.disengage and lanes[4].rows[0].label.s==ch.unbuilt and lanes[4].rows[1].name.s=='')
assert(lanes[4].rows[1].icon.img.c.A==0 and lanes[4].rows[1].dots.shown==0 and lanes[4].rows[1].line.c.A==0)
-- the guards
F.fight=true; screen.tick(); assert(not screen.is_open() and F.says[1]==t.screen.why_fight and #F.says==1); F.fight=false
F.clock=F.clock+1; screen.tick(); F.frames({screen},1); assert(not kit.holder and back==1,'no back on a guard')
assert(screen.open()); F.gone=true; screen.tick(); assert(not screen.is_open() and F.says[2]==t.screen.why_away); F.gone=false
F.clock=F.clock+1; screen.tick(); F.frames({screen},1)
assert(screen.open()); class=nil; screen.tick(); assert(not screen.is_open()); class='vitalist'
F.clock=F.clock+1; screen.tick(); F.frames({screen},1)
assert(screen.open()); kit.ready_=false; screen.tick(); assert(not screen.is_open()); kit.ready_=true
F.clock=F.clock+1; screen.tick(); assert(not kit.holder)
assert(screen.open()); screen.stop(); assert(not screen.is_open() and not kit.holder and not F.shown.class_tree_lane1)
-- a new build of the root: everything drawn again
F.rebuild(); views(); assert(screen.open()); assert(lanes[1].rows[1].icon.img.tex=='kinds/cooldown' and v.panel.img.tex)
screen.stop()
-- every place inside its lane, none over another; the lane left of the panel
assert(Layout.LEFT+Layout.WIDTH<=Shell.SIDE_X)
for i,a in pairs(lanes[1].rows) do
    local z=a.zone
    assert(z.x>=0 and z.x+z.w<=Layout.WIDTH and z.y>=0 and z.y+z.h<=Layout.HEIGHT,i)
    for j,b in pairs(lanes[1].rows) do
        assert(i==j or z.x+z.w<=b.zone.x or b.zone.x+b.zone.w<=z.x,i..' '..j)
    end
end
-- the input back when a map change took the controller, taken again after the host's join question
F.hands_back(screen,'class_tree')
-- the widths in every language
for lang,w in pairs(F.languages()) do
    local c=w.classes
    local st,va,wo=c.steps,c.variants,c.choice
    local function fits(text,size,most,what)
        assert(F.width(text,size)<=most,lang..' '..what..': '..text..' '..math.floor(F.width(text,size))..' > '..most)
    end
    local function wraps(text,size,most,n,what)
        assert(F.lines(text,size,most)<=n,lang..' '..what..': '..text..' '..F.lines(text,size,most))
    end
    for i=1,6 do fits(w.difficulty[i],30,430-140-10,'tier') end
    for _,words in ipairs({st.kinds,st.names}) do
        for _,k in pairs(words) do fits(k,28,Layout.STEP,'kind'); fits(k,56,790,'kind title') end
    end
    fits(st.xp,30,750-F.width('25000 / 25000',36)-20,'xp'); fits(wo.tiers,30,2560-160-80,'foot')
    for _,l in ipairs({wo.active,wo.passive}) do fits(l,36,560,'page'); fits(l,30,790,'kicker') end
    fits(wo.unbuilt,28,2*Layout.ROOT_X,'unbuilt'); fits(wo.keys.switch,30,240,'switch')
    fits(wo.now,30,350,'now'); fits(wo.next,30,350,'next'); fits(st.later,30,700,'later')
    for _,b in ipairs({c.screen.buy,wo.buy,wo.open,wo.turn_on,wo.turn_off}) do fits(b,40,710,'button') end
    for _,l in ipairs({st.price:format(12500),va.price:format(60)}) do fits(l,36,790,'price') end
    for _,l in ipairs({va.on,va.off}) do fits(l,28,300,'on') end
    for _,cl in ipairs(Classes.LIST) do
        fits(c.names[cl.id],56,1100,'class')
        for _,id in ipairs(Skills.ALL[cl.id]) do
            fits(c.tools[id],40,2*Layout.ROOT_X,'skill'); fits(c.tools[id],56,830,'skill title')
            wraps(c.about[id],34,710,6,'about')
        end
        for _,id in ipairs(Skills.list(cl.id)) do
            fits(st.open:format(1000),28,2*Layout.ROOT_X,'open'); fits(wo.variant:format(c.tools[id]),30,800,'variant of')
            fits(st.mastery:format(c.tools[id]),30,800,'mastery')
            fits(va.names[id],28,330,'variant'); fits(va.names[id],56,830,'variant title')
            wraps(va.does[id]:format(table.unpack(Steps.says(id))),34,710,6,'variant text')
            wraps(st.opened:format(c.tools[id]),30,710,3,'opened'); wraps(va.now_off:format(va.names[id]),30,710,3,'off')
            for i in ipairs(Nodes[id].nodes) do wraps(StepsPage.does(c,id,i),34,710,6,'node text') end
        end
    end
    for _,l in ipairs({st.why_xp:format(12500),st.why_points:format(60),st.all,st.last_later,st.why_later,st.why_closed,
            st.why_unread,st.why_write,st.why_tier:format(w.difficulty[6])}) do wraps(l,30,710,5,'why') end
end
print('classes tree view_test ok')
