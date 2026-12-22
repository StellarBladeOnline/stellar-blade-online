-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The class tree screen (fight/classes/ui/tree/view.lua) over a fake kit, a fake keep and the real model and store:
-- its kit groups (all take the mouse): the ring's and one grid a number of skills (2, 3), built once with n branches of 8
-- nodes and every line a branch can need; the open (refused while another screen is open or the kit is off) holding
-- the input with the mouse; the grid of the class's count shown, the wedge turned to the focused branch; the same step bought by Select (pad A, Enter) and by a click; the hover's focus every 0.1 s, none from a
-- still mouse; every node reached by arrows alone and by the mouse alone; textures only from the keep, each set once;
-- the guards of the tick, each said once; Back closing it with the input back BACK s later and o.back run (never on
-- another close); sbo off's stop. No engine
-- lookup. Every language: the row, the hints and the panel's longest note fit.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
for _,name in ipairs({'LoadAsset','StaticFindObject','FindAllOf','FindFirstOf'}) do
    _G[name]=function() error(name..' called') end
end
local View=require('fight.classes.ui.tree.view')
local Model=require('fight.classes.ui.tree.model')
local Layout=require('fight.classes.ui.tree.layout')
local Icons=require('fight.classes.ui.tree.icons')
local StepsPage=require('fight.classes.ui.steps_page')
local Nodes=require('fight.classes.progress.skill_nodes')
local Skills=require('fight.classes.burst.skills')
local T=require('ui.text')
local W=T.en
local s=W.classes.screen

local clock=0
local function text()
    local t={s=''}
    t.set,t.color,t.show=function(v) t.s=v end,function(c) t.c=c end,function(on) t.on=on end
    return t
end
local textures,refuse=0,{}
local function image(x,y,w,h,_,tint,pivot)
    local g={on=true,x=x,y=y,w=w,h=h,tint_c=tint,pivot=pivot}
    g.show=function(on) g.on=on end
    g.tint=function(c) g.tint_c=c end
    g.turn=function(a) g.angle=a end
    g.texture=function(t)
        textures=textures+1
        if refuse[t] then return false end
        g.tex=t
        return true
    end
    return g
end
local kit={added={},views={},inputs={},shown={},sounds={},hit={},off_=false,ready_=true,moved={}}
local counts={image=0,row=0,text=0}
local function builder()
    local b={}
    function b.text(...) counts.text=counts.text+1 return text(...) end
    function b.image(...) counts.image=counts.image+1 return image(...) end
    function b.panel() end
    function b.row(x,y,w)
        counts.row=counts.row+1
        local r={x=x,y=y,w=w}
        r.set=function() end
        r.hovered=function() return r.hover==true end
        return r
    end
    function b.hints(_,_,_,list)
        local out={icons={}}
        for i=1,#list do out[i],out.icons[i]=text(),image() end
        return out
    end
    return b
end
function kit.add(name,place,build)
    kit.added[#kit.added+1]=name
    kit.hit[name]=place.hit==true
    kit.views[name]=build(builder())
end
function kit.view(name) return not kit.off_ and kit.ready_ and kit.views[name] or nil end
function kit.off() return kit.off_ end
function kit.ready() return kit.ready_ end
function kit.show(name,on) kit.shown[name]=on end
function kit.move(name,x,y) kit.moved[name]={x,y} end
function kit.sound(name) kit.sounds[#kit.sounds+1]=name end
-- As the kit: a change only, none with no player controller (kit.gone).
function kit.input(on,who,mouse,again)
    if on==(kit.held==true) or kit.gone then return end
    kit.held=on
    kit.inputs[#kit.inputs+1]=tostring(on)..' '..who..(mouse and ' mouse' or '')..(again and ' again' or '')
end
-- SB's hint parts (ui/kit/parts.lua): each made part records its class, place and what its fill set.
_G.FText=function(t) return t end
_G.FName=function(t) return t end
kit.parts,kit.warmed,kit.part_why={},{},nil
function kit.part(group,class_path,x,y,_,_,fill)
    if kit.part_why then return nil,kit.part_why end
    local w={actions={}}
    function w.SetText(_,t) w.text=t end
    function w.SetResourceAction(_,a) w.actions[1]=a end
    function w.SetResourceAction2(_,a) if a~='None' then w.actions[2]=a end end
    function w.SetButtonClickable(_,on) w.clickable=on end
    local rec={o=w,group=group,class=class_path,x=x,y=y}
    if fill then fill(w) end
    kit.parts[#kit.parts+1]=rec
    return rec
end
function kit.alive(rec) return rec and not rec.dropped and rec.o or nil end
function kit.drop(rec) if rec then rec.dropped=true end end
function kit.warm_part(p) kit.warmed[#kit.warmed+1]=p end
local keep={wanted_=true,ready=false,gets=0}
function keep.wanted() return keep.wanted_ end
function keep.serves() return keep.wanted_ and keep.ready end
function keep.get(p) keep.gets=keep.gets+1 return 'tex:'..p end

-- the store on fake files, as steps_page_test.lua builds it
local HEAD='v2 day=2026-12-14 got=0 used=0 missions=1.0 last=-\n'
local class,tier,file,writes='vitalist',2,nil,0
local points=0
local grades={have=function() return points end,spend=function(_,n)
    if points<n then return false,'few' end
    points=points-n
    return true
end}
local store
local function new(text)
    file=text
    store=require('fight.classes.progress.store').new({save=function() return 'a' end,
        grades=function() return grades end,
        busy=function() end,read=function() return file end,
        write=function(_,t) writes=writes+1 file=t return true end,keep=function() return true end,
        tier=function() return tier end,day=function() return '2026-12-14' end,clock=function() return clock end,
        say=function() end,log=function() end})
end
new(HEAD..'vitalist earned=90000 xp=90000\n')
local now_store=setmetatable({},{__index=function(_,k) return store[k] end})
local model=Model.new({state=function() return class end,store=now_store,tier=function() return tier end,
    clock=function() return clock end})
local logs,says={},{}
local busy,fighting,away=false,false,false
local backs=0 -- o.back's calls: Back only, never a guard's close, close() or stop().
local view=View.new({kit=kit,back=function() backs=backs+1 end,model=model,words=function() return W end,keep=keep,
    log=function(m) logs[#logs+1]=m end,now=function() return clock end,
    fighting=function() return fighting end,away=function() return away end,busy=function() return busy end,
    say=function(f) says[#says+1]=f(W) end})
local v,g=kit.views[View.GROUP],kit.views[View.GRID..'3']

-- three groups taking the mouse: the ring's, a grid of 2 branches and one of 3; 8 nodes a branch; the lines every
-- branch can need
assert(table.concat(kit.added,' ')=='class_tree class_tree_grid2 class_tree_grid3' and kit.hit.class_tree
    and kit.hit.class_tree_grid2 and kit.hit.class_tree_grid3)
assert(View.MAX==3 and table.concat(View.COUNTS,',')=='2,3' and counts.row==(2+3)*8,counts.row)
for _,n in ipairs(View.COUNTS) do -- Each branch: the lines of the skills of the classes of n skills there, open.
    local gn=kit.views[View.GRID..n]
    for c=1,n do
        local want={}
        for cl in pairs(Skills.OF) do
            local id=#Skills.list(cl)==n and Skills.list(cl)[c]
            if id then for _,l in ipairs(Layout.lines({{rows=Layout.rows(id,true)}})) do want[l.from..'-'..l.to]=true end end
        end
        for k in pairs(want) do assert(gn.lines[c][k],n..' '..c..' '..k) end
        for k in pairs(gn.lines[c]) do assert(want[k],n..' '..c..' '..k) end
    end
end
assert(g.lines[1]['0-1'].pivot.X==0 and g.lines[1]['0-1'].pivot.Y==0.5)
local l1=Layout.lines({{rows={0,1}},{rows={0,1}},{rows={0,1}}})[1]
assert(math.abs(g.lines[1]['0-1'].angle-l1.angle)<0.01 and math.abs(g.lines[1]['0-1'].w-l1.len)<0.01)

-- refusals
busy=true; local ok,why=view.open(); assert(ok==false and why=='busy' and not view.is_open())
busy=false; kit.off_=true; ok,why=view.open(); assert(ok==false and why=='off'); kit.off_=false
class=nil; ok,why=view.open(); assert(ok==false and why=='class'); class='vitalist'
assert(#kit.inputs==0)

-- open: the input with the mouse, the columns centred, the panel's words
local Parts=require('ui.kit.parts')
assert(kit.warmed[1]==Parts.ASSET.hint)
kit.part_why='part WB_Common_IndicatorBtnDefault_C: the UI is not up'
ok=view.open(); assert(ok and view.is_open())
-- no hint part yet: the kit's keys and labels show
assert(#kit.parts==0 and v.hints[1].s==s.move and v.hints[2].s==s.buy and v.hints[3].s==s.close)
assert(v.hints.icons[1].on and v.hints.icons[3].on)
kit.part_why=nil
view.tick()
-- SB's hint parts: the glyphs of the last device (D-pad, Cross, Circle on a pad); the kit's keys hidden
assert(#kit.parts==3,#kit.parts)
local want={{{'UI_DPad_Up','UI_DPad_Down'},s.move},{{'Positive'},s.buy},{{'Negative'},s.close}}
for i,p in ipairs(kit.parts) do
    assert(p.group==View.GROUP and p.class==Parts.CLASS.hint and p.o.text==want[i][2] and p.o.clickable==false)
    assert(table.concat(p.o.actions,' ')==table.concat(want[i][1],' '),i)
    assert(v.hints[i].s=='' and v.hints.icons[i].on==false,i)
end
view.tick(); assert(#kit.parts==3,'made once')
assert(kit.inputs[1]=='true class_tree mouse again' and kit.shown.class_tree and kit.shown.class_tree_grid3)
assert(kit.shown.class_tree_grid2==false) -- Vitalist has 3 skills: the grid of 2 stays hidden.
assert(v.wedge.angle==0 and v.wedge.pivot.X==0.5) -- The first branch, straight up: SB's sector as it is.
assert(v.name.s=='Vitalist' and v.title.s=='Heal pulse' and v.xp.s=='Class XP  90000 / 25000',v.xp.s)
local function node(c,r) return g.nodes[c][r] end
assert(node(1,7).frame.on and not node(3,7).frame.on and not node(3,1).frame.on and node(3,2).frame.on)
assert(g.lines[3]['0-2'].on and not g.lines[3]['0-1'].on and g.lines[1]['6-7'].on and not g.lines[3]['6-7'].on)
assert(node(1,1).count.s=='0/10' and node(1,0).count.s=='0 / 59',node(1,0).count.s)
assert(node(1,3).count.s=='',node(1,3).count.s) -- A tier's words: in the panel only.
local function words7() return model.cols(W)[1].nodes[7].count end
-- no texture before the keep serves: frames flat, icons hidden
assert(textures==0 and not node(1,1).icon.on and node(1,1).frame.tint_c==require('ui.kit.kit').THEME.panel)

-- Select within ARM buys nothing; after it one step a press
view.nav('up'); assert(select(2,model.focus())==1)
view.nav('select'); assert(writes==0)
clock=clock+1
view.nav('select'); assert(writes==1 and store.of('vitalist').skills.heal_pulse[1]==1)
assert(node(1,1).count.s=='1/10' and g.lines[1]['0-1'].tint_c==require('ui.kit.kit').THEME.beta)
-- the note once: the orange line stays empty when Select says the note again
assert(v.note.s==StepsPage.note(W.classes,'heal_pulse',1,store.of('vitalist'),2,W.difficulty),v.note.s)
assert(v.said.s=='',v.said.s)
-- the same by click on the hovered zone
node(1,1).zone.hover=true
view.nav('click'); assert(writes==2 and store.of('vitalist').skills.heal_pulse[1]==2)
node(1,1).zone.hover=false
view.nav('click'); assert(writes==2,'a click on no node buys nothing')
-- a refusal is said in the panel
view.nav('up'); view.nav('select'); assert(v.said.s==W.classes.steps.why_before and writes==2,v.said.s)
view.nav('down'); assert(v.said.s=='')
-- the variant (row 7): Up from row 6 reaches it; it shows its price, then On and Off; one press buys it (Select or a
-- click), a refusal says why
model.point(1,6); view.nav('up'); assert(select(2,model.focus())==7)
local va=W.classes.variants
assert(node(1,7).frame.on and node(1,7).count.on and node(1,7).count.s=='' and words7()==va.price:format(60))
assert(node(1,7).icon.tint_c==require('ui.kit.kit').THEME.white,'a variant to buy is not dimmed as a locked node')
local w0=writes
view.nav('select'); assert(writes==w0 and v.said.s==W.classes.steps.why_points:format(60),v.said.s)
points=60
view.nav('select'); assert(writes==w0+1 and points==0 and words7()==va.on,words7())
assert(v.said.s==va.now_on:format(va.names.heal_pulse),v.said.s)
node(1,7).zone.hover=true
view.nav('click'); assert(writes==w0+2 and words7()==va.off and points==0)
node(1,7).zone.hover=false
view.nav('select'); assert(words7()==va.on)
-- a closed skill opened says so once: its note is now the same words
model.point(3,0); view.nav('select')
assert(v.note.s==W.classes.steps.opened:format(W.classes.tools.second_wind) and v.said.s=='',v.said.s)
view.nav('select'); assert(v.said.s=='','an open root says its note once')
model.point(1,1)

-- hover: after 0.1 s on another zone the focus moves there; a still mouse moves nothing
node(2,3).zone.hover=true
view.frame(); local c,r=model.focus(); assert(c==2 and r==3)
view.nav('left'); c=model.focus(); assert(c==1)
clock=clock+0.05; view.frame(); c=model.focus(); assert(c==1,'within 0.1 s')
clock=clock+0.1; view.frame(); c=model.focus(); assert(c==1,'a still mouse moves nothing')
node(2,3).zone.hover=false; node(3,4).zone.hover=true
clock=clock+0.1; view.frame(); c,r=model.focus(); assert(c==3 and r==4)
node(3,4).zone.hover=false

-- every node by arrows alone and by the mouse alone
local cols=model.cols()
local seen={}
for _=1,4 do
    for _=1,8 do view.nav('down') end
    for _=1,3 do view.nav('left') end
end
local function walk()
    c,r=model.focus(); seen[c..','..r]=true
    for _=1,8 do view.nav('up'); c,r=model.focus(); seen[c..','..r]=true end
    for _=1,8 do view.nav('down') end
end
walk(); view.nav('right'); walk(); view.nav('right'); walk()
local all=0
for cc,col in ipairs(cols) do for _,rr in ipairs(col.rows) do
    all=all+1
    assert(seen[cc..','..rr],'arrows: '..cc..','..rr)
    node(cc,rr).zone.hover=true; clock=clock+0.1; view.frame(); node(cc,rr).zone.hover=false
    local fc,fr=model.focus(); assert(fc==cc and fr==rr,'mouse: '..cc..','..rr)
end end
assert(all==21) -- Second wind opened above: its variant too.

-- textures: once the keep serves; each set once; a refused one said once
keep.ready=true
view.tick()
local after=textures
assert(after>0 and node(1,1).icon.on)
assert(node(1,1).icon.tex=='tex:'..Icons.icon('heal_pulse') and node(1,0).frame.tex=='tex:'..Icons.art('get'))
assert(v.back.tex=='tex:'..Icons.art('back'))
view.tick(); assert(textures==after,'a second tick sets nothing')
refuse['tex:'..Icons.art('focus')]=true
view.nav('up'); view.tick(); view.nav('down'); view.nav('up'); view.tick()
local n=0
for _,m in ipairs(logs) do if m:find('texture refused',1,true) then n=n+1 end end
assert(n==1,n..' refusals logged')
refuse={}
-- the keep off: flat colours, one line
keep.wanted_=false
view.tick(); view.tick()
n=0
for _,m in ipairs(logs) do if m:find('keep does not hold',1,true) then n=n+1 end end
assert(n==1)
keep.wanted_=true

-- the tick's guards, each said once
fighting=true; view.tick(); assert(not view.is_open() and says[1]==s.why_fight and #says==1)
view.tick(); assert(#says==1)
fighting=false; clock=clock+1; view.tick()
assert(kit.inputs[#kit.inputs]=='false class_tree','the input back after BACK s')
view.open(); away=true; view.tick(); assert(not view.is_open() and says[2]==s.why_away); away=false
view.open(); kit.ready_=false; view.tick(); assert(not view.is_open() and #says==2); kit.ready_=true
view.open(); class=nil; view.tick(); assert(not view.is_open()); class='vitalist'
-- Back: the input comes back BACK s later, not before
clock=clock+1; view.tick()
view.open(); local k=#kit.inputs
assert(backs==0,'No back on the guards\' closes')
view.nav('back'); assert(not view.is_open() and #kit.inputs==k and backs==1,'Back: o.back once')
clock=clock+View.BACK/2; view.tick(); assert(#kit.inputs==k)
clock=clock+View.BACK; view.tick(); assert(kit.inputs[#kit.inputs]=='false class_tree')
-- sbo off: the input back at once
view.open(); k=#kit.inputs; view.stop()
assert(not view.is_open() and kit.inputs[k+1]=='false class_tree' and backs==1,'stop: no back')
for _,p in ipairs(kit.parts) do assert(p.dropped,'every hint part dropped at the close') end
local made=#kit.parts
view.open(); assert(#kit.parts==made+3,'made again at the next open'); view.close()
for _,p in ipairs(kit.parts) do assert(p.dropped) end
-- a class of two skills: the grid of 2 branches shows, the grid of 3 hides; the wedge on its first branch (left)
class='lancer'; view.open()
local g2=kit.views[View.GRID..'2']
assert(kit.shown.class_tree_grid2 and kit.shown.class_tree_grid3==false and g2.nodes[2][0].frame.on)
assert(v.wedge.angle==Layout.angle(1,2)-Layout.ANGLE)
view.stop()

-- every language: the page's row and the hints fit; the longest panel note fits 6 lines of 1000 units
local function columns(t) -- text_test.lua's measure.
    local m=0
    for _,ch in utf8.codes(t) do
        if ch>=0x1100 and ch<=0x115F or ch>=0x2E80 and ch<=0xA4CF or ch>=0xAC00 and ch<=0xD7A3
            or ch>=0xF900 and ch<=0xFAFF or ch>=0xFE30 and ch<=0xFE4F or ch>=0xFF00 and ch<=0xFF60
            or ch>=0xFFE0 and ch<=0xFFE6 then m=m+2
        elseif not (ch>=0x300 and ch<=0x36F or ch>=0x64B and ch<=0x65F or ch==0x670 or ch==0xE31
            or ch>=0xE34 and ch<=0xE3A or ch>=0xE47 and ch<=0xE4E) then m=m+1 end
    end
    return m
end
local LINE=1000//20 -- Mideum 34: about 20 units a column.
local function lines_of(t)
    local count,used=1,0
    for word in t:gmatch('%S+') do
        local wc=columns(word)
        if used>0 and used+1+wc>LINE then count,used=count+1,0 end
        used=used+(used>0 and 1 or 0)+wc
        while used>LINE do count,used=count+1,used-LINE end
    end
    return count
end
local cultures=require('ui.text.culture').CULTURES
for name in pairs(cultures) do
    local w=T.pick(name)
    local x=w.classes.screen
    assert(columns(x.row)<=34,name..' row')
    for _,key in ipairs({'move','buy','close'}) do assert(columns(x[key])<=14,name..' '..key..': '..x[key]) end
    -- a node's label fits layout.lua's 420 units beside it: 21 columns of num 30
    local st,va=w.classes.steps,w.classes.variants
    local labels={st.later,va.price:format(60),va.on,va.off}
    for k=1,6 do labels[#labels+1]=st.tier:format(w.difficulty[k]) end
    for _,label in ipairs(labels) do assert(columns(label)<=21,name..' label: '..label) end
    for id,e in pairs(Nodes) do
        for i in ipairs(e.nodes) do
            local bought={}
            for j in ipairs(e.nodes) do bought[j]=j<i and (e.nodes[j].sold or 10) or 0 end
            for _,xp in ipairs({0,999999}) do
                local note=StepsPage.note(w.classes,id,i,{xp=xp,skills={[id]=bought}},6,w.difficulty)
                assert(lines_of(note)<=6,name..' '..id..' '..i..': '..lines_of(note)..' lines')
            end
        end
    end
end
assert(Skills.list('vitalist')[3]=='second_wind')
-- the neighbour classes round LIST: before Vitalist comes the last one, after the last comes Vitalist
assert(View.neighbour('vitalist',-1)=='splicer' and View.neighbour('vitalist',1)=='overseer')
assert(View.neighbour('splicer',1)=='vitalist' and View.neighbour('nobody',1)==nil)
-- the open fades the screen in from the dark while the ring settles; the close fades it out, then hides it; sbo off
-- hides it at once
kit.alpha={}
function kit.fade(name,a) kit.alpha[name]=a end
if view.is_open() then view.stop() end
busy,away,class=false,false,'vitalist'
clock=clock+1
local opened,why_not=view.open(); assert(opened,tostring(why_not))
assert(kit.alpha.class_tree==0 and kit.alpha.class_tree_grid3==0 and kit.shown.class_tree)
local tv=kit.views.class_tree
assert(tv.sides[1].name.s==W.classes.names.splicer and tv.sides[2].name.s==W.classes.names.overseer)
view.frame(); assert(tv.ring.angle==View.SPIN and tv.glow.angle==View.SPIN)
clock=clock+View.OPEN/2; view.frame()
assert(kit.alpha.class_tree>0.5 and kit.alpha.class_tree<1 and tv.ring.angle>0 and tv.ring.angle<View.SPIN)
clock=clock+View.OPEN; view.frame(); assert(kit.alpha.class_tree==1 and tv.ring.angle==0)
view.nav('back'); assert(not view.is_open() and kit.shown.class_tree)
clock=clock+View.CLOSE/2; view.frame(); assert(kit.alpha.class_tree>0 and kit.alpha.class_tree<1 and kit.shown.class_tree)
clock=clock+View.CLOSE; view.frame(); assert(kit.shown.class_tree==false and kit.alpha.class_tree==1)
clock=clock+1; assert(view.open()); view.stop(); assert(kit.shown.class_tree==false and kit.alpha.class_tree==1)
-- no player controller when the input is due back (a map change), or at stop(): asked again until it is given
for _,ends in ipairs({view.tick,view.stop}) do
    clock=clock+1; assert(view.open() and kit.held); kit.gone=true; view.nav('back')
    clock=clock+1; ends(); assert(kit.held,'no controller')
    kit.gone=nil; ends(); assert(not kit.held,'the controller is there: the input back')
end
print('classes tree view_test ok')
