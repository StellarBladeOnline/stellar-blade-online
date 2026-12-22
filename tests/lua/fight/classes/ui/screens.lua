-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- What the tests of the class screen and of the class tree share: a fake UI kit with the mouse at (x, y), a fake keep,
-- picture loader and drawings, one clock, a real store.lua on a file in memory and the width of a text. No engine: a
-- lookup is an error.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
for _,name in ipairs({'LoadAsset','StaticFindObject','FindAllOf','FindFirstOf'}) do
    _G[name]=function() error(name..' called') end
end
_G.FText=function(t) return t end
_G.FName=function(t) return t end
local F={clock=0,textures=0,images={},views={},added={},builders={},places={},shown={},alpha={},logs={},says={}}
local kit={off_=false,ready_=true,inputs={},sounds={},parts={},x=0,y=0}
F.kit=kit
local at -- The place of the group built now: a zone is where its group is.
local function text(x,y,_,style,color,align,o)
    local t={s='',x=x,y=y,style=style,c=color,align=align,wrap=o and o.wrap}
    function t.set(v) assert(type(v)=='string',tostring(v)) t.s=v end
    function t.color(c) assert(c) t.c=c end
    function t.show(on) t.off=not on end
    function t.move(nx,ny) t.x,t.y=nx,ny end
    return t
end
local function image(x,y,w,h,_,tint)
    local g={x=x,y=y,w=w,h=h,c=tint}
    function g.show(on) g.off=not on end
    function g.tint(c) assert(c) g.c=c end
    function g.turn(a) g.angle=a end
    function g.move(nx,ny) g.x,g.y=nx,ny end
    function g.texture(t) F.textures=F.textures+1 g.tex=t return true end
    F.images[#F.images+1]=g
    return g
end
local function build(name)
    local place=F.places[name]
    local b={image=image,shade=image,text=text}
    function b.slice(x,y,w,h,margin,tint) assert(margin==0.3) return image(x,y,w,h,nil,tint) end
    function b.zone(x,y,w,h)
        return {x=x,y=y,w=w,h=h,hovered=function()
            local px,py=kit.x-place.x-x,kit.y-place.y-y
            return px>=0 and px<w and py>=0 and py<h
        end}
    end
    function b.dots(x,y,cols,rows,size)
        local d={x=x,y=y,cols=cols,rows=rows,size=size}
        function d.set(lit,shown) assert(math.type(lit)=='integer' and lit<=shown and shown<=cols) d.lit,d.shown=lit,shown end
        return d
    end
    function b.hints(_,_,_,list)
        local out={icons={}}
        for i=1,#list do out[i],out.icons[i]=text(),image() end
        return out
    end
    F.views[name]=F.builders[name](b)
end
function kit.add(name,place,f)
    F.added[#F.added+1]=name
    F.places[name],F.builders[name]={x=place.x,y=place.y,w=place.w,h=place.h,hit=place.hit,fixed=place.fixed},f
    build(name)
end
-- A new build of the root, as after a map change.
function F.rebuild() for _,name in ipairs(F.added) do build(name) end end
function kit.view(name) return not kit.off_ and kit.ready_ and F.views[name] or nil end
function kit.off() return kit.off_ end
function kit.show(name,on) F.shown[name]=on end
function kit.move(name,x,y) F.places[name].x,F.places[name].y=x,y end
function kit.fade(name,a) F.alpha[name]=a end
function kit.sound(n) kit.sounds[#kit.sounds+1]=n end
function kit.pointer() return kit.x,kit.y end
-- As the kit's: only the group that holds the input gives it back, none with no player controller (kit.gone).
function kit.input(on,who,mouse,again)
    if on then assert(mouse and again) kit.holder=who
    elseif kit.holder==who and not kit.gone then kit.holder=nil end
end
function kit.holding() return kit.holder~=nil end
-- What a screen of group name must do with the input. Closed with no player controller there (a map change) or stopped
-- then: it asks again until it is given. The host's join question over it: left alone, taken again once it is over.
function F.hands_back(screen,name)
    for _,ends in ipairs({screen.tick,screen.stop}) do
        F.clock=F.clock+1; assert(screen.open() and kit.holder==name); kit.gone=true; screen.nav('back')
        F.clock=F.clock+1; ends(); assert(kit.holder==name,'no controller')
        kit.gone=nil; ends(); assert(not kit.holder,'the controller is there: the input back')
    end
    F.clock=F.clock+1; assert(screen.open()); kit.holder='question'; screen.tick(); assert(kit.holder=='question')
    kit.holder=nil; screen.tick(); assert(kit.holder==name and screen.is_open(),'the input the screen\'s again')
    screen.nav('back'); F.clock=F.clock+1; screen.tick(); assert(not kit.holder)
end
function kit.part(_,_,x,y,_,_,fill)
    local w={actions={}}
    function w.SetText(_,t) w.text=t end
    function w.SetResourceAction(_,a) w.actions[1]=a end
    function w.SetResourceAction2(_,a) if a~='None' then w.actions[2]=a end end
    function w.SetButtonClickable() end
    fill(w)
    local rec={o=w,x=x,y=y}
    kit.parts[#kit.parts+1]=rec
    return rec
end
function kit.alive(rec) return rec and not rec.dropped and rec.o or nil end
function kit.drop(rec) if rec then rec.dropped=true end end
function kit.warm_part() end
F.keep={served=true}
function F.keep.serves() return F.keep.served end
function F.keep.get(p) return 'tex:'..p end
-- The paintings: false while one loads, nil when it is not on this PC.
F.memory,F.asked=setmetatable({},{__index=function(_,p) return 'big:'..p end}),{}
function F.load(p) F.asked[#F.asked+1]=p; local t=F.memory[p]; if t=='none' then return nil end return t end
F.pictures={get=function(folder,name) return folder..'/'..name end}
function F.now() return F.clock end
function F.log(m) F.logs[#F.logs+1]=m end
-- What shell.lua asks of a screen, with the words w.
function F.shared(w,more)
    local o={kit=kit,keep=F.keep,load=F.load,pictures=F.pictures,words=function() return w end,log=F.log,now=F.now,
        fighting=function() return F.fight==true end,away=function() return F.gone==true end,
        busy=function() return F.busy==true end,say=function(f) F.says[#F.says+1]=f(w) end}
    for k,v in pairs(more) do o[k]=v end
    return o
end
-- Runs the screens' frames for secs, 50 ms each.
function F.frames(screens,secs)
    for _=1,math.ceil(secs/0.05) do
        F.clock=F.clock+0.05
        for _,s in ipairs(screens) do s.frame() end
    end
end
-- The progress store on a file in memory. s: {file, tier, points}; s.store its store, s.writes its writes.
F.HEAD='v2 day=2026-12-14 got=0 used=0 missions=1.0 last=-\n'
function F.progress(s)
    local grades={have=function() return s.points end,spend=function(_,n)
        if s.points<n then return false,'few' end
        s.points=s.points-n
        return true
    end}
    function s.new(text)
        s.file,s.writes=text,0
        s.live=require('fight.classes.progress.store').new({save=function() return 'a' end,
            grades=function() return grades end,busy=function() end,read=function() return s.file end,
            write=function(_,t) s.writes=s.writes+1 s.file=t return true end,keep=function() return true end,
            tier=function() return s.tier end,day=function() return '2026-12-14' end,clock=F.now,say=function() end,
            log=function() end})
    end
    s.store=setmetatable({},{__index=function(_,k) return s.live[k] end})
    s.new(s.file)
    return s
end
-- The width of a text in layout units at a size of the kit's styles: its Bold is about 0.56 of the size a letter, one
-- from China, Japan or Korea 1, a Thai mark 0.
function F.width(s,size)
    local n=0
    for _,c in utf8.codes(s) do
        local mark=c==0xE31 or c>=0xE34 and c<=0xE3A or c>=0xE47 and c<=0xE4E or c>=0x64B and c<=0x65F
        n=n+(mark and 0 or c>=0x1100 and 1 or 0.56)
    end
    return n*size
end
-- The lines a text wraps to in most units.
function F.lines(s,size,most)
    local count,used=1,0
    for word in s:gmatch('%S+') do
        local wide=F.width(word,size)
        if used>0 and used+0.56*size+wide>most then count,used=count+1,0 end
        used=used+(used>0 and 0.56*size or 0)+wide
        while used>most do count,used=count+1,used-most end
    end
    return count
end
-- Every language's words, by its name.
function F.languages()
    local T,out=require('ui.text'),{}
    for name in pairs(require('ui.text.culture').CULTURES) do out[name]=T.pick(name) end
    return out
end
return F
