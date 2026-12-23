-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/ui/screen.lua with a fake kit: the bars of a held shot without the input; the movie's screen with the
-- input held; the skip hint from second 2; Esc or B twice within 3 s, a late second press, a doubled press, a press
-- before the hint, a click on the hint and one elsewhere; Enter, the arrows and the right button do nothing; the
-- splash's times; the end; the input back after a delay, after a map change and at once on stop; the screen lost to
-- another holder. Then through main.lua: the keys, the mouse and the pad, sbo arrival screen, the map, sbo off.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
FText,FName=function(s) return s end,function(s) return s end
local Screen=require('online.arrival.ui.screen')
local EN=require('ui.text').en
local G,W=Screen.GROUPS,EN.arrival
local t,k
local function fake()
    t=100
    k={shown={},alpha={},views={},sounds={},ready=true,size={w=3840,h=2160}}
    local function view(x,y,w,h)
        local v={x=x,y=y,w=w,h=h,on=true}
        v.size=function(a,b) v.w,v.h=a,b end
        v.move=function(a,b) v.x,v.y=a,b end
        v.show=function(on) v.on=on end
        v.set=function(s) v.s=s end
        v.hovered=function() return k.over==true end
        return v
    end
    local b={image=view,zone=view,text=view,hints=function() return {view(),icons={view()}} end}
    k.kit={add=function(name,_,build) k.views[name]=build(b) end,
        view=function(name) return k.ready and k.views[name] or nil end,off=function() return k.off==true end,
        show=function(name,on) k.shown[name]=on or nil end,fade=function(name,a) k.alpha[name]=a end,
        move=function(name,x,y) k.at={name,x,y} end,alone=function(names) k.alone=names end,
        screen=function() return k.ready and k.size or nil end,sound=function(n) k.sounds[#k.sounds+1]=n end,
        input=function(on,who,mouse,again)
            if k.gone then return end
            if on then assert(mouse and again) k.holder=who elseif k.holder==who then k.holder=nil end
        end,
        holding=function(who) return k.holder==who end,warm_part=function() end,
        part=function(_,_,x,y,_,_,fill)
            if k.no_part then return nil,'part: the UI is not up' end
            local p={}
            fill({SetText=function(_,s) p.label=s end,SetResourceAction=function(_,a) p.action=a end,
                SetResourceAction2=function() end,SetButtonClickable=function(_,on) assert(on==false) end})
            k.part={label=p.label,action=p.action,x=x,y=y}
            return k.part
        end,alive=function(rec) return rec and rec==k.part and rec or nil end,
        drop=function(rec) if rec==k.part then k.part=nil end end}
    k.screen=Screen.new({kit=k.kit,words=function() return EN end,now=function() return t end})
    k.why={}
    k.open=function(splash,last)
        return k.screen.open({splash=splash,last=last or 60,done=function(why) k.why[#k.why+1]=why end})
    end
    k.go=function(s) t=t+s k.screen.frame() k.screen.tick() end
end
local function up() local n=0 for _ in pairs(k.shown) do n=n+1 end return n end
local function label() return k.part and k.part.label end

-- the bars alone: a picture of 2.39, no input, nothing else drawn; off again
fake()
k.screen.bars(true)
local bars=k.views[G.bars]
local high=(2160-3840/2.39)/2
assert(up()==1 and k.shown[G.bars] and k.holder==nil and not k.screen.is_open(),'no input for a held shot')
assert(bars.top.y==0 and bars.top.h==high and bars.bottom.h==high and bars.bottom.y==2160-high and bars.top.w>=3840)
assert(k.alone[G.bars] and k.alone[G.hint] and k.alone.feed==nil,'every other group of SBO is out')
k.screen.nav('back'); k.screen.nav('back'); assert(k.shown[G.bars],'no key ends a shot')
k.size={w=5040,h=2160}; k.screen.frame(); assert(bars.top.h==(2160-5040/2.39)/2,'a wide screen: thin bars')
k.size={w=6000,h=2160}; k.screen.frame(); assert(bars.top.h==0,'wider than the picture: none')
k.screen.bars(false); assert(up()==0 and k.alone==nil,'all back')

-- the movie's screen: the input held, the hint from second 2 with SB's Back glyph
fake()
assert(k.open(nil) and k.screen.is_open() and k.holder==G.hint and k.shown[G.bars] and k.shown[G.hint] and k.alone)
assert(select(2,k.open(nil))=='the screen is open already')
k.go(1.9); assert(label()==nil,'no hint yet'); k.go(0.2)
assert(label()==W.skip and k.part.action=='Negative' and k.part.x>1920 and k.part.y>1080,'the hint, bottom right')
-- Enter, the arrows, a click elsewhere and the right button do nothing
for _,word in ipairs({'select','up','down','left','right','tab_left','tab_right','refresh','click'}) do
    for _=1,2 do k.screen.nav(word) t=t+0.5 end
end
for _=1,2 do k.screen.nav('back','mouse') t=t+0.5 end
assert(label()==W.skip and k.screen.is_open() and #k.sounds==0,'nothing')
-- Esc twice within 3 s
k.screen.nav('back'); assert(label()==W.again and k.screen.is_open()); k.go(2.9)
k.screen.nav('back')
assert(not k.screen.is_open() and k.why[1]=='skip' and #k.why==1 and up()==0 and k.alone==nil and k.part==nil,'skipped')
assert(k.holder==G.hint,'the input a moment later'); k.screen.tick(); assert(k.holder)
k.go(Screen.BACK); assert(k.holder==nil,'the input back')
-- a late second press counts as a first one; one press seen twice counts once
fake(); k.open(nil); k.go(3)
k.screen.nav('back'); k.go(3.1); assert(label()==W.skip,'the hint as before'); k.screen.nav('back')
assert(k.screen.is_open() and label()==W.again); t=t+0.1; k.screen.nav('back'); assert(k.screen.is_open(),'a doubled one')
t=t+1; k.screen.nav('back'); assert(not k.screen.is_open())
-- a press before the hint shows it at once
fake(); k.open(nil); k.screen.nav('back'); assert(label()==W.again); t=t+1; k.screen.nav('back')
assert(k.why[1]=='skip')
-- the mouse: a click on the hint is a press; a click where the hint will be is none
fake(); k.open(nil); k.over=true; k.screen.nav('click'); assert(label()==nil)
k.go(2); k.screen.nav('click'); assert(label()==W.again); k.over=false; t=t+1; k.screen.nav('click')
assert(k.screen.is_open(),'elsewhere'); k.over=true; k.screen.nav('click'); assert(k.why[1]=='skip')
-- a pad press and a click make two
fake(); k.open(nil); k.go(2); k.over=true; k.screen.nav('click'); t=t+1; k.screen.nav('back'); assert(k.why[1]=='skip')
-- without SB's part the kit's own Esc shows, and hides once the part is there
fake(); k.no_part=true; k.open(nil); k.go(2)
local own=k.views[G.hint].own
assert(own[1].s==W.skip and own.icons[1].on); k.no_part=nil; k.go(0.25); assert(own[1].s=='' and not own.icons[1].on)

-- the splash
local look=Screen.look
assert(look(-0.1)==nil and look(4)==nil)
assert(look(0).open==0 and look(0).draw==0 and look(0).name==0 and look(0).flash==0)
assert(look(0.5).open==1 and look(0.7).draw>0 and look(0.7).name==0,'the bars open, the lines draw, then the name')
assert(look(1.1).draw==1 and look(1.5).name==1 and look(1.56).flash==0.85 and look(2.3).flash==0 and look(3).name==1)
assert(look(3.9).name<0.2 and look(3.9).lines<0.2 and look(3.9).open<0.2,'all fades, the bars come back')
fake(); k.open(2,30); k.go(1.9); assert(not k.shown[G.name] and bars)
bars=k.views[G.bars]
k.go(0.1); assert(k.shown[G.name] and k.alpha[G.flash]==0 and k.alpha[G.name]==0,'nothing flashes up at its start')
k.go(1.56); local lines=k.views[G.lines]
assert(bars.top.h==0 and k.views[G.name].text.s=='STELLAR BLADE ONLINE' and k.alpha[G.name]==1 and k.alpha[G.flash]==0.85)
assert(lines[1].w==2600 and lines[1].x==620 and lines[1].y<1080 and lines[2].y>1080,'the name between the lines')
k.go(2.5); assert(not k.shown[G.name] and not k.shown[G.flash] and bars.top.h==high and k.shown[G.bars])
-- the end by itself
k.go(24); assert(k.why[1]=='end' and not k.screen.is_open() and up()==0); k.go(1); assert(k.holder==nil)

-- no player controller at the give-back (a map change): asked until the game has its input
fake(); k.open(nil); k.gone=true; k.screen.nav('back'); t=t+1; k.screen.nav('back'); k.go(1); assert(k.holder)
k.gone=nil; k.go(0.25); assert(k.holder==nil)
-- stop: the input back at once, done once; nothing twice
fake(); k.open(nil); k.screen.stop(); assert(k.holder==nil and k.alone==nil and up()==0 and k.why[1]=='stopped')
k.screen.stop(); assert(#k.why==1)
-- another holder took the input (the sanction card), the groups went (photo mode): closed, the other one keeps it
fake(); k.open(nil); k.holder='card'; k.go(0.25); assert(k.why[1]=='lost'); k.go(1); assert(k.holder=='card')
fake(); k.open(nil); k.ready=false; k.go(0.25); assert(k.why[1]=='lost' and k.alone==nil)
-- the UI off, not up yet, or an input that is refused: it does not open
fake(); k.off=true; assert(not k.open(nil) and not k.screen.is_open())
fake(); k.ready=false; assert(not k.open(nil))
fake(); k.gone=true; assert(select(2,k.open(nil))=='the input was not given' and up()==0 and k.alone==nil)

-- the movie's screen: its own clock and black, the name of the place for 3 s, a skip that is only told and then muted,
-- the end by close
fake()
local at,dark,skips=-1,1,0
assert(k.screen.open({clock=function() return at end,black=function() return dark end,place=4,splash=47,
    skip=function() skips=skips+1 k.screen.mute() end,done=function(why) k.why[#k.why+1]=why end}))
assert(k.shown[G.black] and k.alpha[G.black]==1); k.go(9); assert(label()==nil and not k.shown[G.place],'it loads')
k.screen.nav('back'); assert(label()==W.again,'the skip works while it loads'); k.go(4)
at,dark=3.9,0.25; k.go(0.1); assert(k.alpha[G.black]==0.25 and label()==W.skip and not k.shown[G.place])
dark,at=0,4.6; k.go(0.1); assert(not k.shown[G.black] and k.shown[G.place] and k.alpha[G.place]==1)
assert(k.views[G.place].text.s=='Xion' and Screen.place(0)==0 and Screen.place(2.4)==1 and Screen.place(3)==0)
at=7; k.go(0.1); assert(not k.shown[G.place]); at=48.5; k.go(0.1); assert(k.shown[G.name] and k.shown[G.lines])
at=1e6; k.go(0.1); assert(k.screen.is_open(),'no end of its own')
at=math.huge; k.go(0.1); assert(k.screen.is_open() and #k.why==0,"nor at the movie's clock after a skip")
k.screen.nav('back'); t=t+1; k.screen.nav('back')
assert(skips==1 and k.screen.is_open() and k.holder==G.hint and label()==nil and #k.why==0,'told, the screen stays')
k.screen.nav('back'); t=t+1; k.screen.nav('back'); assert(skips==1 and label()==nil,'no more presses')
k.screen.close(); assert(k.why[1]=='end' and up()==0 and k.alone==nil); k.go(0.3); assert(k.holder==nil)
k.screen.close(); k.screen.mute(); assert(#k.why==1)

-- main.lua's wiring
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M
local run=Loader.run
Loader.run=function(m,list) M=m; return run(m,list) end
local on,path=false,nil
require('online.arrival.movie.camera').new=function()
    return {play=function(p) on,path=true,p return true end,is_on=function() return on end,frame=function() end,
        tick=function() end,stop=function() on=false end}
end
load_main(true)
in_world,kit_ready=true,true
bt.me={map='/game/sbo_world/xion_p',at={X=0,Y=0,Z=0}}
quarter()
local function screen() local ok,why=M.commands.arrival('screen') assert(ok,why) return why end
local function pass(s) clock=clock+s loops[1].f() quarter() end
assert(screen()=='arrival: the splash in 2 s, the end after 30 s or by the skip')
assert(M.open_screen()==M.arrival and kit_holder==G.hint and kit_input and kit_alone and kit_shown[G.hint])
assert(path==require('online.arrival.movie.shots').LIST[10])
pass(2.1); assert(kit_shown[G.name],'the splash over shot 10')
local ok,why=M.commands.arrival('screen'); assert(not ok and why=='the movie is on',why)
key('F5'); assert(M.arrival.is_open(),'menu_key does not end the movie')
key('RETURN'); key('RIGHT_MOUSE_BUTTON'); key('RIGHT_MOUSE_BUTTON'); assert(M.arrival.is_open(),'nor Enter')
key('ESCAPE'); assert(M.arrival.is_open()); clock=clock+1; key('ESCAPE')
assert(not M.arrival.is_open() and not on and kit_alone==nil and not kit_shown[G.bars],'Esc twice')
pass(0.3); assert(not kit_input,'the input back')
screen(); M.pad_event('select'); M.pad_event('back'); clock=clock+1; M.pad_event('select')
assert(M.arrival.is_open()); M.pad_event('back'); assert(not M.arrival.is_open(),'B twice'); pass(0.3)
screen(); on=false; pass(0.3); assert(not M.arrival.is_open() and not kit_input,'something else took the view')
screen(); bt.me.map='/game/x'; pass(0.3); assert(not on and not M.arrival.is_open() and not kit_input and kit_alone==nil)
bt.me.map='/game/sbo_world/xion_p'
-- a held shot: the bars and nothing else, the game keeps its input, the menu key ends it
M.commands.arrival('shot','1'); assert(kit_shown[G.bars] and kit_alone and not kit_input); pass(0.3); assert(on)
key('F5'); assert(not on and not kit_shown[G.bars] and kit_alone==nil)
M.commands.arrival('shot','1'); M.commands.arrival('shot','off'); assert(not on and kit_alone==nil)
M.commands.arrival('shot','1'); on=false; pass(0.3); assert(kit_alone==nil and not kit_shown[G.bars])
screen(); M.ui_reset(); assert(not on and not kit_input and kit_alone==nil,'sbo ui reset')
screen(); sbo('off'); quarter(); assert(not on and not kit_input and kit_alone==nil,'sbo off')
