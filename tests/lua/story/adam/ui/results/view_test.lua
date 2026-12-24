-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/ui/results/view.lua over a fake kit, keep and loader: nothing opens before she is home or while may() says
-- no; the emblems are read first, one a tick; it opens once and marks the run seen; the places of the picked design; the
-- painting and the cut-out are asked for only while the page is open and fade in; each word closes it, none within ARM s
-- of the open, a click only on the button; the input comes back; the guards; stop(); nothing opened: the clears and the
-- button go up; two slots; the kit off: the line of the done as a notice, once. Every language: the longest texts fit.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
for _,name in ipairs({'LoadAsset','StaticFindObject','FindAllOf','FindFirstOf'}) do
    _G[name]=function() error(name..' called') end
end
local View=require('story.adam.ui.results.view')
local Model=require('story.adam.ui.results.model')
local Art=require('story.adam.ui.missions.art')
local T=require('ui.text')
local W=T.en
local clock=0
-- the fake kit
local function text(x,y,s,style,color)
    local t={s=s or '',x=x,y=y,style=style,c=color}
    function t.set(v) t.s=v end
    function t.color(c) t.c=c end
    function t.move(nx,ny) t.x,t.y=nx,ny end
    return t
end
local widgets
local function image(x,y,w,h,tex,tint)
    local g={x=x,y=y,w=w,h=h,tex=tex,c=tint}
    function g.show(on) g.off=not on end
    function g.tint(c) g.c=c end
    function g.turn(a) g.angle=a end
    function g.move(nx,ny) g.x,g.y=nx,ny end
    function g.texture(t) g.tex=t; g.sets=(g.sets or 0)+1 return true end
    widgets=widgets+1
    return g
end
local kit={ready=true,inputs={},sounds={},parts={},x=0,y=0}
local view,rebuild
local texts -- Every text of the page.
function kit.add(name,p,f)
    assert(name==View.GROUP and p.w==3840 and p.h==2160 and p.hit and p.fixed)
    rebuild=function()
        widgets=0
        local b={image=image,shade=image}
        texts={}
        function b.text(...)
            widgets=widgets+1; texts[#texts+1]=text(...)
            return texts[#texts]
        end
        function b.slice(x,y,w,h,margin,tint) assert(margin==0.3) return image(x,y,w,h,nil,tint) end
        function b.zone(x,y,w,h)
            return {hovered=function() return kit.x>=x and kit.x<x+w and kit.y>=y and kit.y<y+h end}
        end
        function b.hints(_,_,_,list) assert(#list==1) return {text(),icons={image()}} end
        view=f(b)
    end
    rebuild()
end
function kit.view(name) return name==View.GROUP and not kit.off_ and kit.ready and view or nil end
function kit.off() return kit.off_==true end
function kit.show(_,on) kit.shown=on end
function kit.fade(_,a) kit.alpha=a end
function kit.sound(n) kit.sounds[#kit.sounds+1]=n end
local function holds() return kit.inputs[#kit.inputs]==true end
function kit.holding() return holds() end
function kit.input(on,who,mouse,again)
    assert(who==View.GROUP and (not on or mouse and again))
    if on~=holds() then kit.inputs[#kit.inputs+1]=on end
end
_G.FText=function(t) return t end
_G.FName=function(t) return t end
function kit.part(_,_,x,y,_,_,fill)
    local w={SetText=function(s,t) s.text=t end,SetResourceAction=function(s,a) s.action=a end,
        SetResourceAction2=function() end,SetButtonClickable=function() end}
    fill(w)
    kit.parts[#kit.parts+1]=w
    return {o=w}
end
function kit.alive(rec) return rec and not rec.dropped and rec.o or nil end
function kit.drop(rec) if rec then rec.dropped=true end end
function kit.warm_part() end
local keep={serves=function() return true end,get=function(p) return 'tex:'..p end}
local memory,asked={},{}
for i=1,15 do
    memory[Art.picture(i).path]='big:'..i
    if Art.portrait(i) then memory[Art.portrait(i)]='boss:'..i end
end
local loops={}
local function frames(secs)
    for _=1,math.ceil(secs/0.05) do
        clock=clock+0.05
        for i=#loops,1,-1 do if loops[i]() then table.remove(loops,i) end end
    end
end
local read,logs,says,seen={},{},{},{}
local result,may,busy,fight,gone,class=nil,true,false,false,false,'vitalist'
local words=W
local o={kit=kit,keep=keep,words=function() return words end,loop=function(f) loops[#loops+1]=f end,
    load=function(p) asked[#asked+1]=p return memory[p] end,
    emblem=function(name,folder) read[#read+1]=folder..'/'..name return 'emblem:'..name end,
    result=function() return result end,seen=function(run) seen[#seen+1]=run result=nil end,
    may=function() return may end,busy=function() return busy end,fighting=function() return fight end,
    away=function() return gone end,log=function(m) logs[#logs+1]=m end,now=function() return clock end,
    say=function(f) says[#says+1]=f(W) end,
    open=function() return false end,done_at=function(i,t) return t==1 and i<=2 end,name=function() end,
    class=function() return class end}
local screen=View.new(o)
local v=view
assert(widgets<=100,'few widgets: '..widgets)
local function tick() clock=clock+0.25 screen.tick() end
local function first(more)
    local r={run='a',mission=2,tier=1,verdict='ok',first=true,xp=400,opened={3},members={},home=true}
    for k,x in pairs(more or {}) do r[k]=x end
    return r
end
local function over() clock=clock+1 screen.tick() frames(0.5) assert(not holds() and not kit.shown and #loops==0) end

-- not before she is home, nor while something is in the way
tick(); result=first({home=false}); tick(); tick(); assert(not screen.is_open() and #read==0 and #seen==0)
result.home=true; may=false; tick(); assert(not screen.is_open() and #read==0)
may,kit.ready=true,false; tick(); assert(not screen.is_open(),'the kit is hidden'); kit.ready=true
-- the emblems first, one a tick, then once
tick(); assert(#read==1 and read[1]=='missions/dawn' and not screen.is_open() and #asked==0)
tick(); assert(#read==2 and read[2]=='results/vitalist' and not screen.is_open())
tick(); assert(screen.is_open() and #read==2 and seen[1]=='a' and #seen==1 and kit.shown and kit.alpha==0 and holds())

-- the design's places: results_A.png's numbers twice
assert(v.kicker.s=='EVE\'s memory 02' and v.kicker.x==240 and v.kicker.y==324)
local function title()
    local found
    for _,t in ipairs(texts) do
        if t.s==words.adam.results.title then assert(not found); found=t end
    end
    return found.style
end
assert(title()=='hero')
assert(v.badge.img.w==400 and v.badge.img.y==240 and v.badge.img.angle==-8 and v.badge.img.x>900 and v.badge.img.x<=1630)
assert(v.tier.icon.img.x==240-18 and v.tier.icon.img.y==848-18 and v.tier.icon.img.w==160 and v.tier.icon.img.tex=='emblem:dawn' and v.tier.icon.img.c.A==1)
assert(v.class.icon.img.tex=='emblem:vitalist' and v.class.icon.img.x>v.xp.note.x)
assert(v.xp.n.s=='+400' and v.xp.note.s==W.adam.results.first and v.xp.note.y==922)
assert(v.wide.img.x==240-62 and v.wide.img.y==1152-62 and v.wide.img.w==1520+124 and v.wide.img.c.A>0)
assert(v.slots[1].half.img.c.A==0 and v.slots[2].half.img.c.A==0 and v.slots[2].label.s=='' and v.slots[1].n.s=='03')
assert(v.slots[1].icon.img.tex=='tex:'..Art.icon(3) and v.slots[2].icon.img.c.A==0)
assert(#v.bars==13 and v.bars[1].x==240 and v.bars[13].x+v.bars[13].w==240+1518 and v.bars[1].y==1476)
assert(v.bars[1].c~=v.bars[2].c and v.bars[2].c~=v.bars[3].c and v.bars[3].c==v.bars[13].c,'done, new, open')
assert(v.act.frame.img.y==1660-62 and v.act.label.s==W.adam.results.next and v.act.label.c.R<0.01)
assert(kit.parts[1].action=='Positive' and kit.parts[1].text==W.adam.results.next and v.hints[1].s=='')
-- the large pictures
local function big(slot) for _,a in ipairs(v.big) do if a.slot==slot and a.img.c.A>0 then return a.img.tex,a.img.c.A,a.wide end end end
memory[Art.picture(2).path]=false
frames(0.1); assert(big('picture')==nil,'dark while it loads'); memory[Art.picture(2).path]='big:2'; frames(0.4)
local tex,alpha,wide=big('picture'); assert(tex=='big:2' and alpha==1 and wide==false and big('portrait')=='boss:2' and kit.alpha==1)
-- No empty band of a painting is in the view: 107 of 2160 at the top and bottom, 74 of 3840 at the sides; 1 of 512, 1024.
for _,a in ipairs(v.big) do
    if a.slot=='picture' then
        local g,x,y=a.img,a.wide and 1/1024 or 74/3840,a.wide and 1/512 or 107/2160
        assert(g.x+g.w*x<=0 and g.x+g.w*(1-x)>=3840 and g.y+g.h*y<=0 and g.y+g.h*(1-y)>=2160,'a band shows')
        assert(math.abs(g.w/g.h-(a.wide and 2 or 16/9))<0.001 and math.abs(g.x*2+g.w-3840)<=1 and g.y*2+g.h==2160)
    end
end
local n=#asked; frames(1); tick(); assert(#asked==n,'asked for no more once they are in')

-- a click beside the button does nothing, one on it closes
kit.x,kit.y=1500,1700; screen.nav('click'); assert(screen.is_open())
for _,word in ipairs({'up','down','left','right','tab_left','refresh'}) do screen.nav(word) end; assert(screen.is_open())
kit.x=300; screen.nav('click'); assert(not screen.is_open() and holds()); over()
tick(); tick(); assert(not screen.is_open(),'shown once')
-- each word closes it, none within ARM s
for _,word in ipairs({'select','back','click'}) do
    result=first(); tick(); assert(screen.is_open() and #read==2,'its emblems are kept')
    screen.nav(word); assert(screen.is_open(),'the press that came with the open: '..word)
    clock=clock+View.ARM; screen.nav(word); assert(not screen.is_open(),word); over()
end
-- the guards
result=first(); tick(); fight=true; tick(); assert(not screen.is_open()); fight=false; over()
result=first(); tick(); gone=true; tick(); assert(not screen.is_open()); gone=false; over()
result=first(); tick(); kit.ready=false; tick(); assert(not screen.is_open() and not kit.shown,'a map change: at once')
kit.ready=true; over()
result=first(); tick(); kit.inputs[#kit.inputs+1]=false; tick(); assert(holds(),'the join question gave the input to the game')
screen.stop(); assert(not screen.is_open() and not kit.shown and not holds(),'sbo off'); frames(0.1); assert(#loops==0)
-- another screen of ours, the kit off
busy=true; local ok,why=screen.open(first()); assert(ok==false and why=='busy'); busy=false
kit.off_=true; ok,why=screen.open(first()); assert(ok==false and why=='off')
local p=W.adam.page
result=first(); tick(); assert(#says==1 and says[1]==p.server.done:format(2,W.difficulty[1],400) and result==nil)
result=first({host='1'}); tick(); assert(says[2]==p.mid.credited:format(2,W.difficulty[1],400))
result=first({verdict='dup'}); result.xp=nil; tick(); assert(#says==2 and result==nil,'an answer sent again says nothing')
result=first({told=true}); tick(); assert(#says==2 and result==nil,'said at the done already')
result=first({told=true,host='1'}); tick(); assert(#says==2 and result==nil,'a member\'s too')
kit.off_=false

-- nothing opened, no class, no boss: no hole and no cut-out; the clears and the button go up, the click with them
class=nil
assert(screen.open(first({mission=4,opened={},first=false,xp=0}))); frames(0.5)
assert(v.wide.img.c.A==0 and v.slots[1].label.s=='' and v.slots[1].name~=nil and v.slots[1].icon.img.c.A==0)
assert(v.count.y==1112 and v.bars[1].y==1156 and v.act.frame.img.y==1340-62 and v.act.label.y==1400)
assert(v.class.label.s=='' and v.class.icon.img.c.A==0 and v.xp.n.s=='' and v.xp.note.y==1012)
assert(big('portrait')==nil and big('picture')=='big:4')
kit.x,kit.y=300,1700; screen.nav('click'); assert(screen.is_open()); kit.y=1400; screen.nav('click'); assert(not screen.is_open())
over(); class='vitalist'
-- a camp's picture is 2:1; two slots beside each other, the second a raised tier with its emblem
assert(screen.open(first({mission=3,opened={4},raised=2}))); tick(); frames(0.5)
assert(select(3,big('picture'))==true and v.wide.img.c.A==0 and v.slots[1].half.img.c.A>0 and v.slots[2].half.img.x==1012-62)
assert(read[#read]=='missions/dusk' and v.slots[2].tier.img.tex=='emblem:dusk' and v.slots[2].tier.img.c.A==1
    and v.slots[2].icon.img.c.A==0 and v.slots[1].icon.img.c.A==1 and v.slots[2].label.s==W.adam.results.raised)
-- a new build of the root while it is closed: everything set again
screen.nav('back'); over(); rebuild(); v=view
result=first(); for _=1,3 do tick() end
assert(screen.is_open() and v.tier.icon.img.tex=='emblem:dawn'); frames(0.5); assert(big('picture')=='big:2'); screen.stop()
-- a picture that is not on this PC: once in the log, the page stays dark
memory[Art.picture(2).path]=nil; assert(screen.open(first())); frames(1); assert(big('picture')==nil)
local said=0 for _,m in ipairs(logs) do if m:find('not on this PC',1,true) then said=said+1 end end
assert(said==1); screen.stop()

-- every language, tier, class and kind of XP: no text runs into its neighbour
local SIZE={hero=140,large=110,display=78,title=56,item=40,name=36,hint=30}
local function r(more) return first(more) end
for lang,w in pairs(T) do
    if type(w)=='table' and w.adam then
        words=w
        local e,s=w.adam.results,w.adam.screen
        local function fits(t,style,most,what)
            assert(Model.width(t,SIZE[style])<=most,lang..' '..what..': '..t..' '..Model.width(t,SIZE[style]))
        end
        -- The title is as large as the badge beside it lets it be. The badge stands at 1630, the title from 240 on.
        local style
        for _,k in ipairs(View.TITLES) do
            if not style and Model.width(e.title,SIZE[k])<=View.TITLE_ROOM then style=k end
        end
        assert(screen.open(first())); frames(0.1); assert(style and title()==style,lang..' title'); screen.stop()
        fits(e.title,style,1480,'title'); fits(e.next,'item',780,'button'); fits(e.next,'hint',360,'hint')
        fits(e.opened,'hint',1520,'opened'); fits(e.opened_many:format(3),'hint',1520,'opened_many')
        fits(e.opened,'hint',View.HALF,'opened beside raised'); fits(e.raised,'hint',View.HALF,'raised')
        for t=1,6 do
            fits(s.count:format(w.difficulty[t],13,13),'hint',1520,'count')
            fits(w.difficulty[t],'hint',View.HALF-View.NAME_AT-34,'raised tier')
        end
        for i=1,15 do
            local name=w.escalation.names[i]
            fits(name,'name',1520,'name')
            fits(i>12 and s.ending:format(i-12) or name,'hint',View.HALF-View.NAME_AT-34,'opened mission')
        end
        for id in pairs(w.classes.names) do
            for t=1,6 do
                for _,more in ipairs({{xp=400*t},{xp=0},{xp=0,first=false}}) do
                    more.tier,class=t,id
                    local level,at,all=View.columns(Model.view(r(more),o))
                    assert(all<=View.ROOM+0.01 and at.tier==0 and at.xp>0 and at.class>at.xp,
                        lang..' '..id..' tier '..t..' xp '..more.xp..': '..all..' level '..level)
                end
            end
        end
    end
end
print('adam results view_test ok')
