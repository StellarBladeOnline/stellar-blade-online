-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/wheel/button.lua on a fake native part: the request follows where the tools are on; the buttons are
-- read once, again after the pause menu's Settings tab or the title; a hold asks for the wheel once, then says held,
-- released or lost; after a wheel that did not open, 2.5 s with no poll; the grenades; the locked enemy; the line of
-- sbo class.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Keys=require('fight.classes.wheel.keys')
local reads,buttons=0,{pad=2,keys={82,0},no={}}
Keys.read=function() reads=reads+1; return buttons or error('unread',0) end
local g={clock=100,status='\ntool=off sel=-1',page='none',answer=0,lock=0,opens=true,polls=0}
local asked,opened,logs,held={},{},{},nil
local o={native=function(name)
        if g.old then return nil,'not exported' end
        if name=='sbo_tool' then
            return function(...) g.polls=g.polls+1; return table.unpack({...},1,g.answer) end
        end
        assert(name=='sbo_tool_lock')
        return function(...) return table.unpack({...},1,g.lock) end
    end,
    ask=function(line) if g.refuse then return false end asked[#asked+1]=line; return true end,
    status=function() return g.status end,off=function() return g.off end,page=function() return g.page end,
    open=function(device,f) opened[#opened+1]=device; held=f; return g.opens end,
    named=function(alias) return alias=='A_Grenade' and 'Impact Grenade' or nil end,
    clock=function() return g.clock end,log=function(m) logs[#logs+1]=m end}
local Button=require('fight.classes.wheel.button')
local b=Button.new(o)
-- the request: off asks nothing of a native part that is off, then on with the buttons, each once
g.off='class'
b.tick(); b.tick()
assert(#asked==0 and reads==0 and b.line()=="the game's (class)")
g.off=nil
b.tick(); b.tick()
assert(#asked==1 and asked[1]=='tool on 2 82 0' and reads==1)
buttons.name='R'
assert(b.hint('pad').icon=='UI_DPad_Down' and b.hint('key').key=='R')
buttons.pad=0x40
assert(b.hint('pad').icon==nil,'No glyph known for L3')
buttons.pad=2
g.off='rifle'; b.tick(); b.tick()
assert(#asked==2 and asked[2]=='tool off')
g.off,g.refuse=nil,true; b.tick()
g.refuse=nil; b.tick()
assert(#asked==3 and asked[3]=='tool on 2 82 0','A refused request is asked again')
-- the Settings tab left, or out of the coop save: read again. Another tab changes nothing.
g.page=3; b.tick(); g.page='none'; b.tick(); assert(reads==1)
buttons={pad=0,keys={0,0},no={'Q'}}
g.page=8; b.tick(); assert(reads==1)
g.page='none'; b.tick()
assert(reads==2 and asked[#asked]=='tool on 0 0 0' and b.line()=="the game's (Q cannot hold it)",b.line())
buttons={pad=2,keys={0,0},no={'Q'}}
g.off='save'; b.tick(); g.off=nil; b.tick()
assert(reads==3 and asked[#asked]=='tool on 2 0 0')
assert(b.line()=="the game's (native part: off); Q cannot hold it",b.line())
g.status='\ntool=armed sel=0'
assert(b.line()=='opens the class wheel; Q cannot hold it')
-- input settings that do not read: the button stays the game's, one line, tried again after 5 s
buttons=nil
g.page=8; b.tick(); g.page='none'; b.tick(); b.tick()
assert(reads==4 and asked[#asked]=='tool off' and #logs==1 and b.line()=="the game's (not read yet)")
buttons={pad=2,keys={82,0},no={}}
g.clock=106; b.tick()
assert(reads==5 and asked[#asked]=='tool on 2 82 0')
-- a Lua reload while the native part is armed: off is asked
g.off='class'
local again=Button.new(o); again.tick()
assert(asked[#asked]=='tool off')
g.off=nil
-- a hold: asked once on its device, held, then released
b.frame(); assert(#opened==0)
g.answer=1; b.frame()
assert(#opened==1 and opened[1]=='pad' and held()==true)
g.answer=3; b.frame(); assert(held()==true and #opened==1)
g.answer=4; b.frame(); assert(held()==false)
g.answer=0; b.frame(); assert(held()==false,'Released, not lost')
g.answer=2; b.frame(); assert(opened[2]=='key' and held()==true)
g.answer=5; b.frame(); assert(held()==nil)
g.answer=1; b.frame(); g.answer=0; b.frame(); assert(held()==nil,'A hold the native part forgot is lost')
-- the wheel did not open: no poll for 2.5 s, so the native part gives the button back
g.opens,g.answer=false,1
b.frame()
local polls=g.polls
g.answer=3; g.clock=g.clock+2.4; b.frame()
assert(g.polls==polls and held()==nil)
g.clock=g.clock+0.2; b.frame(); assert(g.polls==polls+1)
-- the grenades
assert(b.grenades()==nil)
g.status='\ntool=armed sel=4 items=0:A_Grenade:3,4:B_Grenade:12\nnext=1'
local rows=b.grenades()
assert(#rows==2 and rows[1].name=='Impact Grenade' and rows[1].count==3 and rows[1].slot==0)
assert(rows[2].name=='B_Grenade' and rows[2].count==12 and rows[2].slot==4)
assert(b.grenade(4)==true and asked[#asked]=='tool grenade 4')
-- the locked enemy
assert(b.locked(15)==false)
g.lock=15; assert(b.locked(15)==true)
g.lock=16; assert(b.locked(15)==false and b.locked(40)==true)
-- an older DLL
g.old=true
local old,count=Button.new(o),#asked
old.tick(); old.frame()
assert(#asked==count and old.locked(15)==false and old.line()=="the game's (no native part)")
assert(logs[#logs]:find('sbo_tool',1,true))
print('classes button_test ok')
