-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/ui/missions/view.lua over a fake kit, keep and loader with the real model: one group that takes the mouse;
-- closed it takes no input, loads no picture and reads one emblem a tick; the open (refused with another screen open or
-- the kit off) fades in and holds the input with the mouse; the 15 rows; the lit frame follows the focus; the painting
-- and the boss asked for once the focus rested, faded in once loaded, swapped after a fade out; a picture that is not
-- on this PC logged once; the same mission started by keys alone and by clicks alone; a click beside everything does
-- nothing; the tier by its keys and by a click; the thin frame under the mouse; the frames from the keep, each set
-- once; Back, a fight, a cutscene and a lost view close it, the input back BACK s later, asked again until the kit
-- gives it; taken again after the host's join question; stop() at once. No engine lookup. Every language: the longest
-- texts fit their places.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
for _,name in ipairs({'LoadAsset','StaticFindObject','FindAllOf','FindFirstOf'}) do
    _G[name]=function() error(name..' called') end
end
local View=require('story.adam.ui.missions.view')
local Model=require('story.adam.ui.missions.model')
local Art=require('story.adam.ui.missions.art')
local T=require('ui.text')
local W=T.en
local S,P=W.adam.screen,W.adam.page
local clock=0
-- the fake kit
local calls=0 -- Every widget call, for the tick that changes nothing.
local function text(x,y,_,style,color,_,place)
    local t={s='',x=x,y=y,style=style,c=color,wrap=place and place.wrap}
    function t.set(v) t.s=v end
    function t.color(c) t.c=c end
    function t.show(on) t.off=not on end
    function t.move(nx,ny) t.x,t.y=nx,ny end
    return t
end
local images={}
local function image(x,y,w,h,_,tint)
    local g={x=x,y=y,w=w,h=h,c=tint}
    function g.show(on) g.off=not on end
    function g.tint(c) g.c=c end
    function g.turn(a) g.angle=a end
    function g.move(nx,ny) g.x,g.y=nx,ny end
    function g.texture(t) calls=calls+1; g.tex=t; g.sets=(g.sets or 0)+1 return true end
    images[#images+1]=g
    return g
end
local kit={off_=false,ready=true,inputs={},sounds={},parts={},alpha=1,x=0,y=0}
local place,view
local function build(f)
    local b={image=image,shade=image,text=text}
    function b.slice(x,y,w,h,margin,tint) assert(margin==0.3) return image(x,y,w,h,nil,tint) end
    function b.zone(x,y,w,h)
        return {hovered=function() return kit.x>=x and kit.x<x+w and kit.y>=y and kit.y<y+h end}
    end
    function b.hints(_,_,_,list)
        local out={icons={}}
        for i=1,#list do out[i],out.icons[i]=text(),image() end
        return out
    end
    return f(b)
end
local rebuild
function kit.add(name,p,f)
    assert(name==View.GROUP); place=p
    rebuild=function() images={}; view=build(f) end
    rebuild()
end
function kit.view(name) return name==View.GROUP and not kit.off_ and kit.ready and view or nil end
function kit.off() return kit.off_ end
function kit.show(_,on) kit.shown=on end
function kit.fade(_,a) kit.alpha=a end
function kit.sound(n) kit.sounds[#kit.sounds+1]=n end
function kit.pointer() return kit.x,kit.y end
local function holds() return kit.inputs[#kit.inputs]==true end
function kit.holding() return kit.asks==true or holds() end -- kit.asks: the host's join question holds the input.
-- As the kit: a change only, none with no player controller (kit.gone).
function kit.input(on,who,mouse,again)
    assert(who==View.GROUP and (not on or mouse and again))
    if on~=holds() and not kit.gone then kit.inputs[#kit.inputs+1]=on end
end
_G.FText=function(t) return t end
_G.FName=function(t) return t end
function kit.part(_,_,x,y,_,_,fill)
    local w={actions={}}
    function w.SetText(_,t) w.text=t end
    function w.SetResourceAction(_,a) w.actions[1]=a end
    function w.SetResourceAction2(_,a) w.actions[2]=a end
    function w.SetButtonClickable() end
    fill(w)
    kit.parts[#kit.parts+1]=w
    return {o=w}
end
function kit.alive(rec) return rec and not rec.dropped and rec.o or nil end
function kit.drop(rec) if rec then rec.dropped=true end end
function kit.warm_part() end
-- the keep, the loader, the emblems, the frame loop
local served,keep=true,{}
function keep.serves() return served end
function keep.get(p) return 'tex:'..p end
local memory,asked={},{}
local function load(p) asked[#asked+1]=p; return memory[p] end
for i=1,15 do
    memory[Art.picture(i).path]='big:'..Art.picture(i).path
    if Art.portrait(i) then memory[Art.portrait(i)]='big:'..Art.portrait(i) end
end
local emblems,read={},0
local warm=true
local function emblem(name) read=read+1 emblems[name]='emblem:'..name return emblems[name] end
local loops={}
local function frames(secs)
    for _=1,math.ceil(secs/0.05) do
        clock=clock+0.05
        for i=#loops,1,-1 do if loops[i]() then table.remove(loops,i) end end
    end
end
-- the model over a record of ours
local done,run,started,says,logs={[1]={true,true}},nil,{},{},{}
local function any(i) return (done[1] or {})[i]==true or (done[2] or {})[i]==true end
local tops={2}
local model=Model.new({words=function() return W end,members=function() return tops end,
    open=function(i) return i==1 or any(i>=13 and 12 or i-1) end,done_at=function(i,t) return (done[t] or {})[i]==true end,
    name=function() end,me=function() return 'Tester' end,class=function() return 'tachyon' end,
    run=function() return run end,invite=function() end,
    start=function(i,t) started[#started+1]=i..'@'..t return true,'on the way' end,
    resume=function() return true,'resumed' end,giveup=function() return true,'given up' end,join=function() end})
local fight,gone,busy,back=false,false,false,0
local screen=View.new({kit=kit,model=model,words=function() return W end,keep=keep,load=load,emblem=emblem,
    warm=function() return warm end,loop=function(f) loops[#loops+1]=f end,log=function(m) logs[#logs+1]=m end,
    now=function() return clock end,fighting=function() return fight end,away=function() return gone end,
    busy=function() return busy end,say=function(f) says[#says+1]=f(W) end,back=function() back=back+1 end})
local v=view
assert(place.x==0 and place.y==0 and place.w==3840 and place.h==2160 and place.hit and place.fixed)

-- closed: no input, no picture, one emblem a tick
screen.tick(); assert(read==1 and #kit.inputs==0 and #loops==0 and not kit.shown and #asked==0)
for _=1,10 do screen.tick() end
assert(read==7,'each emblem once'); screen.nav('down'); assert(#kit.sounds==0,'closed: no key')

-- refused
busy=true; local ok,why=screen.open(); assert(ok==false and why=='busy'); busy=false
kit.off_=true; ok,why=screen.open(); assert(ok==false and why=='off'); kit.off_=false

-- open
assert(screen.open() and screen.is_open() and kit.shown and kit.alpha==0 and holds())
screen.nav('select'); assert(#started==0 and model.view().col=='list','the Enter that opened it does nothing')
frames(View.OPEN+0.05); assert(kit.alpha==1)
assert(v.title.s==S.title and v.count.s==S.count:format(W.difficulty[2],0,13))
assert(v.rows[1].name.s=='Eidos 7: Abaddon' and v.rows[15].name.s==S.hidden and v.rows[2].value.s==P.is_open)
local d=model.view(); assert(d.tier==2 and d.row==1)
assert(v.lit.img.y==492-62 and v.lit.img.tex=='tex:'..Art.frame('focus') and v.lit.img.c.A==1)
assert(v.rows[1].name.c.R<0.01 and v.rows[2].name.c.R>0.1,'dark text on the lit row')
assert(v.rows[4].lock.img.c.A>0 and v.rows[1].lock.img.c.A==0)
assert(v.act_lit.img.c.A==0,'the focus is in the list')
assert(#kit.parts==3 and kit.parts[2].actions[1]=='UI_LeftShoulder' and v.hints[1].s=='','SB draws the hints')
-- the pictures of mission 1, once the focus rested
local function shown(slot) for _,a in ipairs(v.big) do if a.slot==slot and a.img.c.A>0 then return a.img.tex,a.img.c.A end end end
frames(View.REST+View.FADE+0.1)
local tex,alpha=shown('picture'); assert(tex=='big:'..Art.picture(1).path and alpha==1)
assert(shown('portrait')=='big:'..Art.portrait(1))
assert(v.boss.label.s==S.boss and v.tier.icon.x==1720 and v.tier.name.x==1856 and v.reward.name.x==2140,
    'boss, tier, reward')
-- a free place in the squad: one word in the middle of its slot, no name and no class
assert(v.squad[1].name.s~='' and v.squad[1].free.s=='' and v.squad[2].name.s=='' and v.squad[2].free.s==S.place)
assert(v.squad[2].free.y==556+152+66,v.squad[2].free.y)
-- a fast walk loads only the last one
local n=#asked
screen.nav('down'); screen.nav('down'); frames(0.05); screen.nav('down')
assert(v.lit.img.y==492+3*94-62)
memory[Art.picture(4).path]=false; frames(0.4)
assert(shown('picture')==nil,'faded out while the next one loads')
for i=n+1,#asked do assert(asked[i]==Art.picture(4).path,'only what the focus rests on: '..asked[i]) end
memory[Art.picture(4).path]='big:4'; frames(0.4)
assert(shown('picture')=='big:4' and shown('portrait')==nil,'mission 4 has no named boss')
assert(v.boss.label.s=='' and v.tier.label.x==1240 and v.tier.icon.x==1240 and v.tier.name.x==1376
    and v.reward.label.x==1720 and v.reward.note.x==1720,'no empty column: the tier comes first')
local function wide(yes)
    local n=0
    for _,a in ipairs(v.big) do if a.slot=='picture' and a.img.c.A>0 then assert(a.wide==yes); n=n+1 end end
    assert(n==2,'the card and the background')
end
wide(false); assert(v.text.s==P.locked_why:format(3),'the locked mission says why')
screen.nav('up'); frames(0.8); wide(true); screen.nav('down') -- Mission 3's picture is a camp's, 2:1.
memory[Art.picture(5).path]=nil; screen.nav('down'); frames(1); screen.nav('up'); frames(1); screen.nav('down'); frames(1)
local said=0 for _,m in ipairs(logs) do if m:find('not on this PC',1,true) then said=said+1 end end
assert(said==1 and shown('picture')==nil,'a missing picture: once in the log, the card stays dark')

-- each kept texture is set once, a tick that changes nothing sets none
local before=calls; screen.tick(); screen.tick(); assert(calls==before)
for _,g in ipairs(images) do assert((g.sets or 0)<=1 or g.w>900 or g.w==112,g.w) end

-- by keys alone: to mission 2, the buttons, Start
for _=1,3 do screen.nav('up') end
assert(model.view().row==2); screen.nav('select'); assert(model.view().col=='act' and v.act_lit.img.c.A==1)
assert(v.lit.img.c.A==0 and v.acts[1].label.s==P.start and v.acts[1].label.c.R<0.01)
screen.nav('select'); assert(started[1]=='2@2' and says[1]=='on the way' and not screen.is_open())
assert(holds(),'the input stays held a moment'); clock=clock+View.BACK; screen.tick(); assert(not holds())
frames(View.CLOSE+0.1); assert(not kit.shown and #loops==0 and back==0,'gone after its fade, no frame work left')

-- by clicks alone
assert(screen.open()); frames(0.4)
kit.x,kit.y=300,492+2*94+20; frames(0.2)
assert(v.over_row.img.c.A==1 and v.over_row.img.y==492+2*94-62,'the thin frame under the mouse')
assert(model.view().row==1,'the mouse alone moves no focus')
screen.nav('click'); assert(model.view().row==3 and #started==1)
kit.x,kit.y=2000,1000; frames(0.2); assert(v.over_row.img.c.A==0)
screen.nav('click'); assert(model.view().row==3 and #started==1,'a click beside everything')
kit.x,kit.y=3000,1310+144+20; frames(0.2); assert(v.over_act.img.c.A==0); screen.nav('click'); assert(#started==1,'no second button')
kit.x,kit.y=1070,300; screen.nav('click'); assert(model.view().tier==1)
kit.x=1070+5*340; screen.nav('click'); assert(model.view().tier==1 and kit.sounds[#kit.sounds]=='refuse' and v.said.s~='')
kit.x,kit.y=300,500+94; screen.nav('click')
kit.x,kit.y=3000,1330; frames(0.2); assert(v.over_act.img.c.A==1); screen.nav('click')
assert(started[2]=='2@1' and not screen.is_open()); clock=clock+1; screen.tick(); frames(1)

-- the tier's keys; Resume and Give up
run={run='a',mission=1,tier=1}; assert(screen.open()); frames(0.4)
screen.nav('tab_right'); assert(model.view().tier==2 and v.tiers[2].name.c.A==1); screen.nav('tab_right')
assert(v.said.s==P.tier_high:format(W.difficulty[2]))
assert(v.acts[1].label.s==P.resume and v.acts[2].label.s==P.giveup)
screen.nav('right'); screen.nav('down'); assert(v.act_lit.img.y==1310+144-62)
screen.nav('select'); assert(v.said.s==S.sure and screen.is_open()); screen.nav('select'); assert(v.said.s=='given up' and screen.is_open())
-- Back
screen.nav('back'); assert(not screen.is_open() and back==1); clock=clock+1; screen.tick(); assert(not holds()); frames(1)
run=nil

-- the guards
assert(screen.open()); frames(0.4); fight=true; screen.tick(); assert(not screen.is_open() and says[#says]==S.why_fight); fight=false
clock=clock+1; screen.tick(); frames(1); assert(not holds() and not kit.shown)
assert(screen.open()); gone=true; screen.tick(); assert(not screen.is_open() and says[#says]==S.why_away); gone=false
frames(0.05); assert(kit.shown,'a close during the open fades out too'); clock=clock+1; screen.tick(); frames(1); assert(not kit.shown)
assert(screen.open()); kit.ready=false; screen.tick(); assert(not screen.is_open() and not kit.shown,'its view went: hidden at once')
kit.ready=true; clock=clock+1; screen.tick(); frames(1); assert(not holds())
-- no player controller when the input is due back (a map change), or at stop(): asked again until it is given
for _,ends in ipairs({screen.tick,screen.stop}) do
    assert(screen.open() and holds()); kit.gone=true; screen.nav('back'); frames(1); ends()
    assert(holds(),'no controller')
    kit.gone=nil; ends(); assert(not holds(),'the controller is there: the input back')
end
-- the host's join question over the screen: its input left alone, taken again once the question gave it to the game
assert(screen.open()); kit.asks=true; kit.inputs[#kit.inputs+1]=false; screen.tick(); assert(not holds())
kit.asks=nil; screen.tick(); assert(holds() and screen.is_open(),'the input the screen\'s again')
screen.nav('back'); clock=clock+1; screen.tick(); frames(1); assert(not holds())
-- a new build of the root (a map change): the emblems, frames and pictures set again
rebuild(); v=view; read=0; for _=1,8 do screen.tick() end; assert(read==7 and v.tiers[6].emblem.tex=='emblem:extinction')
assert(screen.open()); frames(1); screen.tick(); assert(shown('picture') and v.lit.img.tex)
screen.stop(); assert(not screen.is_open() and not kit.shown and not holds(),'stop: at once'); frames(0.1); assert(#loops==0)
-- the keep serves nothing yet: the frames stay clear, no texture asked
rebuild(); v=view; served=false; assert(screen.open()); assert(v.lit.img.c.A==0 and not v.lit.img.tex)
served=true; screen.tick(); assert(v.lit.img.c.A==1); screen.stop()
-- no SBO server record
tops={nil,n=1}; assert(screen.open()); assert(v.said.s==P.none_why and v.lit.img.c.A==0 and v.name.s=='')
assert(v.rows[1].frame.img.off and v.acts[1].frame.img.off); screen.stop()

-- the widths, in letters of the font at that size (the kit's Bold is about 0.56 of its size a letter, a CJK one 1)
local function width(s,size)
    local n=0
    for _,c in utf8.codes(s) do n=n+(c>=0x0E31 and c<=0x0E4E and c~=0x0E32 and c~=0x0E33 and not (c>=0x0E40 and c<=0x0E46)
        and 0 or c>=0x2E80 and 1 or 0.56) end
    return n*size
end
for lang,w in pairs(T) do
    if type(w)=='table' and w.adam then
        local s,p=w.adam.screen,w.adam.page
        local function fits(t,size,most,what) assert(width(t,size)<=most,lang..' '..what..': '..t..' '..width(t,size)) end
        for i=1,15 do fits(w.escalation.names[i] or '',30,660,'mission '..i) end
        for i=1,13 do assert(width(s.about[i],34)<=1464*3*0.95,lang..' about '..i) end
        for _,k in ipairs({'select','tier','back'}) do fits(s.keys[k],30,280,k) end
        fits(s.reward,30,560,'reward'); fits(s.first,30,560,'first'); fits(s.paid,30,560,'paid'); fits(s.xp,36,560,'xp')
        fits(p.start,40,800,'start'); fits(p.resume,40,800,'resume'); fits(p.giveup,40,800,'give up')
        for t=1,6 do fits(w.difficulty[t],30,330,'tier '..t); fits(w.difficulty[t],36,300,'tier of the card '..t) end
    end
end
print('adam missions view_test ok')
