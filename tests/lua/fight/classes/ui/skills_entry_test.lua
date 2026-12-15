-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/skills_entry.lua over a fake kit and keep: the hint shows on SB's Skills page (tab 5) with a class
-- only; on a pad it is SB's hint part with UI_RightThumbstick, on the keyboard SB's C key icon and the label; an R3 press
-- edge there opens once (a held R3 does not open again, a press begun elsewhere does not open); C opens there only;
-- the hint hides at the open and at stop. Every language has the label.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Entry=require('fight.classes.ui.skills_entry')
local T=require('ui.text')
local THEME=require('ui.kit.kit').THEME

local function text()
    local t={s=''}
    t.set,t.show,t.move=function(v) t.s=v end,function(on) t.on=on end,function(x,y) t.x,t.y=x,y end
    return t
end
local function image()
    local g={on=true}
    g.show,g.tint,g.move=function(on) g.on=on end,function(c) g.c=c end,function(x,y) g.x,g.y=x,y end
    g.texture=function(t) g.tex=t return true end
    return g
end
local kit={shown={},parts={},views={}}
function kit.add(name,place,build) kit.views[name]=build({image=image,text=text}); kit.hit=place.hit end
function kit.view(name) return kit.views[name] end
function kit.off() return false end
function kit.ready() return true end
function kit.show(name,on) kit.shown[name]=on end
FText,FName=function(t) return t end,function(t) return t end
function kit.part(group,class_path,x,y,_,_,fill) -- As ui/kit/kit.lua's: SB's hint widget, filled.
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
local keep={ready=false}
function keep.serves() return keep.ready end
function keep.get(p) return 'tex:'..p end
local page,bits,pad,playing,opens=1,0,false,true,0
local e=Entry.new({kit=kit,words=function() return T.en end,keep=keep,log=function() end,
    page=function() return page end,bits=function() return bits end,pad=function() return pad end,
    playing=function() return playing end,open=function() opens=opens+1 end})
local v=kit.views[Entry.GROUP]
assert(kit.hit==nil,'the hint takes no mouse')

-- off the Skills page: hidden, C does nothing
e.frame(); assert(not kit.shown[Entry.GROUP] and e.key()==false and opens==0)
-- on it, keyboard: the label after SB's C key icon once the keep serves it, '[C] ' before it until then
page=5; e.frame()
assert(kit.shown[Entry.GROUP] and v.key.on and v.label.s=='[C] Class Tree' and v.key.c==THEME.clear,v.label.s)
keep.ready=true; e.frame()
assert(v.label.s=='Class Tree' and v.key.tex=='tex:'..Entry.KEY and v.key.c==THEME.white)
assert(v.key.x+Entry.ICON<=Entry.RIGHT and v.label.x>v.key.x,'left of SB hints, label after the key')
-- no class played: hidden
playing=false; e.frame(); assert(kit.shown[Entry.GROUP]==false); playing=true
-- a pad: SB's hint part with R3's action, the kit's key hidden
pad=true; e.frame()
local p=kit.parts[#kit.parts]
assert(p and p.o.text=='Class Tree' and p.o.actions[1]=='UI_RightThumbstick' and #p.o.actions==1 and p.group==Entry.GROUP)
assert(p.o.clickable==false and p.x+Entry.width('Class Tree')==Entry.RIGHT and p.y==Entry.Y)
assert(v.key.on==false and v.label.s=='')
-- R3: an edge opens once, a hold does not open again
bits=4; e.frame(); assert(opens==1 and kit.shown[Entry.GROUP]==false and p.dropped)
e.frame(); assert(opens==1,'a held R3 opens once')
bits=0; e.frame(); bits=4; e.frame(); assert(opens==2)
-- an R3 held from another page does not open on arrival
bits=0; page=1; e.frame(); bits=4; e.frame(); page=5; e.frame(); assert(opens==2)
-- no pad bits (an older DLL, the closet off): no R3, the hint still shows
bits=nil; e.frame(); assert(opens==2 and kit.shown[Entry.GROUP])
-- C on the page opens
pad=false; assert(e.key()==true and opens==3)
-- stop hides
page=5; e.frame(); e.stop(); assert(kit.shown[Entry.GROUP]==false)
-- every language has the label; it fits left of SB's first hint
for lang,w in pairs(T) do
    if type(w)=='table' and w.classes then
        local l=w.classes.screen.skills
        assert(type(l)=='string' and l~='' and Entry.width(l)<900,lang)
    end
end
print('classes skills_entry_test ok')
