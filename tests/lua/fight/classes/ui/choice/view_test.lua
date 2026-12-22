-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/choice/view.lua over the fake kit with the real model: one group that takes the mouse; the open
-- (refused with another screen open, the kit off or classes off here) fades in and holds the input; the 8 rows, the
-- hero, the tiles and the buttons; the lit frame follows the focus; the painting asked for once the focus rested and
-- faded in; the same class picked by keys alone and by clicks alone; a click beside everything does nothing; LB and RB;
-- the class tree opened over it and Back to it with nothing of the game between; the guards; every place inside the
-- screen and none over another; every language's longest texts in their places.
local F=dofile('tests/lua/fight/classes/ui/screens.lua')
local View=require('fight.classes.ui.choice.view')
local Model=require('fight.classes.ui.choice.model')
local Shell=require('fight.classes.ui.shell')
local Art=require('fight.classes.ui.art')
local Classes=require('fight.classes.classes')
local Skills=require('fight.classes.burst.skills')
local W=require('ui.text').en
local t=W.classes
local kit=F.kit
local s=F.progress({tier=2,points=0,file=F.HEAD..'vitalist earned=5000 xp=1000 heal_pulse=10.0.4.0.0.0\n'})
local class,why,picked,went=nil,nil,{},0
local model=Model.new({words=function() return W end,state=function() return class,why end,store=s.store,
    pick=function(id) picked[#picked+1]=id or 'none' class=id return true end,tier=function() return s.tier end,
    points=function() return 1200 end,price=function() return 300,2500 end,respec=function() return true,300,2500 end,
    tree=function() went=went+1 return true end,online=function() return false end})
local back=0
local screen=View.new(F.shared(W,{model=model,state=function() return class,why end,back=function() back=back+1 end}))
local place,v=F.places[View.GROUP],F.views[View.GROUP]
assert(#F.added==1 and place.w==3840 and place.h==2160 and place.hit and place.fixed)
-- closed: no input, nothing loaded
screen.tick(); screen.frame(); screen.nav('down'); screen.nav('click')
assert(not kit.holder and #kit.sounds==0 and #F.asked==0 and not F.shown[View.GROUP])
-- refused
F.busy=true; local ok,no=screen.open(); assert(ok==false and no=='busy'); F.busy=false
kit.off_=true; ok,no=screen.open(); assert(ok==false and no=='off'); kit.off_=false
why='save'; ok,no=screen.open(); assert(ok==false and no=='save' and not screen.is_open()); why=nil
-- open
assert(screen.open() and screen.is_open() and F.shown[View.GROUP] and F.alpha[View.GROUP]==0 and kit.holder==View.GROUP)
screen.nav('select'); assert(model.view(W).col=='list','the Select that opened it does nothing')
F.frames({screen},Shell.OPEN+0.05); assert(F.alpha[View.GROUP]==1)
assert(v.title.s=='Class' and v.name.s=='Vitalist' and v.role.s=='Healing' and v.wallet.s=='1200 Beta Seeds')
assert(v.note[1].s~='' and v.hero.img.tex=='heroes/vitalist' and v.rows[8].name.s==t.names.splicer)
assert(v.rows[1].icon.img.tex=='emblems/vitalist' and v.pairs[2].s==t.pairs.defense)
assert(v.lit.img.tex=='tex:'..Art.frame('focus') and v.lit.img.c.A==1 and v.act_lit.img.c.A==0)
assert(v.rows[1].name.c.R<0.01 and v.rows[2].name.c.R>0.1,'dark text on the lit row')
-- the 8 skills under their headings, all of the Vitalist's in the game: no line that some are not
assert(v.sides[1].s==t.choice.active and v.sides[2].s==t.choice.passive and v.tiles[5].icon.img.y>v.tiles[4].icon.img.y)
for i,id in ipairs(Skills.ALL.vitalist) do
    local tile=v.tiles[i]
    assert(tile.icon.img.tex=='icons/'..id and tile.name[1].s~='' and (tile.icon.img.c.A==1)==Skills.built(id),id)
end
assert(v.unbuilt.text.s=='' and v.unbuilt.mark.c.A==0)
assert(v.dressing.name.s=='' and v.dressing.icon.img.c.A==0,'the Vitalist has no self-heal')
assert(#kit.parts==3 and kit.parts[2].o.actions[1]=='UI_LeftShoulder' and kit.parts[2].o.actions[2]=='UI_RightShoulder')
-- the painting: once the focus rested, only the one it rests on
F.frames({screen},Shell.REST+Shell.FADE+0.1)
local function painting() for _,a in ipairs(v.big) do if a.img.c.A>0 then return a.img.tex,a.img.c.A end end end
local tex,alpha=painting(); assert(tex=='big:'..(Art.painting('vitalist')) and alpha==1)
-- how many images hold a painting: one at most, of whatever size; none once the screen is hidden
local function held() local n=0 for _,a in ipairs(v.big) do if a.img.tex then n=n+1 end end return n end
local n=#F.asked
local y1=v.lit.img.y
screen.nav('down'); screen.nav('down'); F.frames({screen},0.05); screen.nav('down')
assert(v.name.s==t.names.mechanist and v.lit.img.y>y1)
-- those of the Mechanist that are not in the game yet are dim, with the line that says so
for i,id in ipairs(Skills.ALL.mechanist) do assert((v.tiles[i].icon.img.c.A==1)==Skills.built(id),id) end
assert(not Skills.built(Skills.ALL.mechanist[8]) and v.unbuilt.text.s==t.choice.unbuilt and v.unbuilt.mark.c.A>0)
assert(v.dressing.name.s==t.field_dressing and v.dressing.icon.img.tex=='kinds/dressing' and v.dressing.icon.img.c.A==1)
F.memory[Art.painting('mechanist')]=false; F.frames({screen},0.6); assert(painting()==nil,'faded out while it loads')
for i=n+1,#F.asked do assert(F.asked[i]==Art.painting('mechanist')) end
F.memory[Art.painting('mechanist')]='big:m'; F.frames({screen},0.5); assert(painting()=='big:m')
assert(held()==1,'the painting before is let go')
F.memory[Art.painting('overseer')]='none'; screen.nav('up'); screen.nav('up'); F.frames({screen},1)
local said=0 for _,m in ipairs(F.logs) do if m:find('not on this PC',1,true) then said=said+1 end end
assert(said==1 and painting()==nil,'a missing painting is logged once')
-- textures are set once: a tick that changes nothing sets none
local before=F.textures; screen.tick(); screen.tick(); assert(F.textures==before)
-- by keys alone: Lancer picked, the class tree opened
screen.nav('tab_right'); screen.nav('tab_right'); screen.nav('down'); assert(v.name.s=='Lancer')
screen.nav('select'); assert(v.act_lit.img.c.A==1 and v.lit.img.c.A==0 and v.acts[1].label.s==t.choice.choose)
screen.nav('select'); assert(picked[1]=='lancer' and v.said.s==t.server.picked:format('Lancer') and v.own.name.s=='Lancer')
assert(v.rows[6].value.s==t.chosen and v.acts[1].label.s==t.none)
screen.nav('down'); assert(v.said.s==''); screen.nav('select')
assert(went==1 and not screen.is_open() and F.shown[View.GROUP] and F.alpha[View.GROUP]==1,'it stays below the tree')
kit.holder='class_tree' -- The tree took the input at its open.
F.clock=F.clock+Shell.BACK; screen.tick(); assert(kit.holder=='class_tree','the tree keeps it')
F.frames({screen},Shell.OPEN+0.15); assert(F.shown[View.GROUP]==false and held()==1,'kept for Back from the tree')
-- back from the tree: whole at once, on the button that opened it
assert(screen.open(true) and F.shown[View.GROUP] and F.alpha[View.GROUP]==1 and kit.holder==View.GROUP)
assert(v.act_lit.img.c.A==1 and model.view(W).acts[2].focus and v.name.s=='Lancer')
screen.nav('back'); assert(not screen.is_open() and back==1 and kit.holder==View.GROUP,'the input stays held a moment')
F.clock=F.clock+Shell.BACK; screen.tick(); assert(not kit.holder)
assert(held()==1); F.frames({screen},Shell.CLOSE+0.1)
assert(F.shown[View.GROUP]==false and held()==0 and not painting(),'closed: its painting let go')
-- by clicks alone; the mouse alone moves no focus
assert(screen.open()); F.frames({screen},0.5); assert(v.name.s=='Lancer','on the class played')
assert(painting()=='big:'..(Art.painting('lancer')),'its painting again')
local function over(z) kit.x,kit.y=z.x+z.w/2,z.y+z.h/2; F.frames({screen},0.15) end
over(v.rows[7].zone); assert(v.over_row.img.c.A==1 and v.name.s=='Lancer')
screen.nav('click'); assert(v.name.s==t.names.tachyon and #picked==1)
over(v.acts[1].zone); assert(v.over_row.img.c.A==0 and v.over_act.img.c.A==1); screen.nav('click')
assert(picked[2]=='tachyon' and v.said.s==t.server.picked:format(t.names.tachyon))
F.clock=F.clock+0.15; screen.nav('click') -- A double click: the button is No class by now.
assert(#picked==2 and v.own.name.s==t.names.tachyon and v.said.s==t.server.picked:format(t.names.tachyon))
kit.x,kit.y=1970,1000; F.frames({screen},0.15); screen.nav('click'); assert(#picked==2 and went==1 and v.over_act.img.c.A==0)
F.clock=F.clock+View.AGAIN; over(v.acts[3].zone); screen.nav('click')
assert(v.said.s==t.trainer.confirm:format(t.names.tachyon,300,2500))
screen.nav('click'); assert(v.said.s==t.trainer.confirm:format(t.names.tachyon,300,2500),'a double click pays nothing')
F.clock=F.clock+View.AGAIN; screen.nav('click'); assert(v.said.s==t.trainer.done:format(2500,300))
F.clock=F.clock+View.AGAIN; over(v.acts[2].zone); screen.nav('click'); assert(went==2 and not screen.is_open())
-- the guards
F.clock=F.clock+1; screen.tick(); F.frames({screen},1)
assert(screen.open()); F.fight=true; screen.tick(); assert(not screen.is_open() and F.says[#F.says]==t.choice.closed); F.fight=false
F.clock=F.clock+1; screen.tick(); F.frames({screen},1); assert(not kit.holder and not F.shown[View.GROUP])
assert(screen.open()); F.gone=true; screen.tick(); assert(not screen.is_open() and #F.says==2); F.gone=false
F.clock=F.clock+1; screen.tick(); F.frames({screen},1)
assert(screen.open()); kit.ready_=false; screen.tick(); assert(not screen.is_open()); kit.ready_=true
F.clock=F.clock+1; screen.tick(); assert(not kit.holder)
assert(screen.open()); screen.stop(); assert(not screen.is_open() and not kit.holder and not F.shown[View.GROUP],'stop: at once')
-- the keep serves nothing yet: clear, no texture asked; then drawn at a tick
F.rebuild(); v=F.views[View.GROUP]; F.keep.served=false
assert(screen.open()); assert(v.lit.img.c.A==0 and not v.lit.img.tex); F.keep.served=true; screen.tick(); assert(v.lit.img.c.A==1)
assert(back==1); screen.stop()
-- every place inside the screen, the rows and buttons apart
local zones={}
for _,r in ipairs(v.rows) do zones[#zones+1]=r.zone end
for _,a in ipairs(v.acts) do zones[#zones+1]=a.zone end
for i,a in ipairs(zones) do
    assert(a.x>=0 and a.x+a.w<=Shell.RIGHT and a.y>=232 and a.y+a.h<=1950,i)
    for j=i+1,#zones do local b=zones[j]; assert(a.x+a.w<=b.x or b.x+b.w<=a.x or a.y+a.h<=b.y or b.y+b.h<=a.y,i..' '..j) end
end
-- the input back when a map change took the controller, taken again after the host's join question
F.hands_back(screen,'class_choice')
-- the widths in every language
local mid=2*(1970-Shell.LEFT-930-40) -- Between the list and the right column.
for lang,w in pairs(F.languages()) do
    local c=w.classes
    local ch,tr=c.choice,c.trainer
    local function fits(s,size,most,what)
        assert(F.width(s,size)<=most,lang..' '..what..': '..s..' '..math.floor(F.width(s,size))..' > '..most)
    end
    for _,cl in ipairs(Classes.LIST) do
        fits(c.names[cl.id],36,930-142-30-F.width(c.chosen,28)-10,'row')
        fits(c.names[cl.id],78,mid,'name'); fits(c.names[cl.id],40,830-180-20,'own name')
        local a,b=Shell.two(c.notes[cl.id],76); fits(a,34,mid,'note'); fits(b,34,mid,'note')
        for _,id in ipairs(Skills.ALL[cl.id]) do
            local p,q=Shell.two(c.tools[id],18); fits(p,28,414-126-4,'tile'); fits(q,28,414-126-4,'tile')
        end
    end
    for _,l in ipairs({ch.active,ch.passive}) do
        fits(l,28,1686,'heading'); fits(l,36,830-F.width('236 / 236',30)-20,'side')
    end
    fits(ch.unbuilt,28,1600,'unbuilt'); fits(c.field_dressing,36,710,'dressing')
    assert(F.lines(c.about.field_dressing,28,710)<=3,lang..' dressing')
    for _,k in ipairs({'healing','defense','attack','balanced'}) do fits(c.pairs[k],28,900,'pair') end
    fits(c.title,78,1400,'title'); fits(ch.yours,30,830,'yours'); fits(c.steps.title,30,830,'steps'); fits(ch.foot,30,2200,'foot')
    for _,k in ipairs({'select','role','back'}) do fits(ch.keys[k],30,280,k) end
    fits(c.steps.xp,30,830-216-F.width('25000 / 25000',30),'xp'); fits(c.why_none,30,630,'none')
    for _,l in ipairs({ch.choose,c.none,c.chosen,c.steps.title}) do fits(l,40,750,'button') end
    for _,l in ipairs({tr.free,tr.nothing,tr.price:format(12500)}) do
        assert(F.width(tr.respec_head,40)+F.width(l,28)+20<=750,lang..' respec: '..l)
    end
    for _,l in ipairs({tr.confirm:format(c.names.splicer,12500,60000),tr.confirm_free:format(c.names.splicer,60000),
            tr.done:format(60000,12500),c.why_server or ''}) do
        assert(F.lines(l,30,830)<=5,lang..' message: '..l..' '..F.lines(l,30,830))
    end
end
print('classes choice view_test ok')
