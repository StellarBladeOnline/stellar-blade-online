-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/wheel.lua on a fake kit wheel: the tools page with ready or the seconds left and x2 while it
-- holds two charges, kept current each
-- 250 ms while the wheel is up; a chosen tool used once, a cancel nothing; the grenades' pages from the rows the native
-- part will give, none without them; the opener's own button or, from the console, open until it closes; closed once
-- the tools are off here; the kit's refusal.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local T=require('ui.text')
local up,spec,refuse=false,nil,nil
local kit={is_open=function() return up end,open=function(s)
    if refuse then return false,'world',refuse end
    spec,up=s,true
    return true
end}
local function close(id) up=false; spec.closed(id and 'release' or 'cancelled',id,1) end
local g={class='splicer',left={}}
local words,used,threw,logs=T.en,{},{},{}
local w=require('fight.classes.ui.wheel').new({wheel=function() return kit end,words=function() return words end,
    off=function() if g.off then return g.off end return nil,g.class end,
    left=function(id) return g.left[id] or 0,0,(g.charges or {})[id] or 1 end,
    use=function(i) used[#used+1]=i end,grenades=function() return g.rows end,
    grenade=function(slot) threw[#threw+1]=slot end,
    hint=function(device) return device=='pad' and {icon='UI_DPad_Down'} or {key='R'} end,log=function(m) logs[#logs+1]=m end})
local function labels(page)
    local out={}
    for i,s in ipairs(spec.pages[page].slots) do out[i]=s.label end
    return table.concat(out,'|')
end
-- the tools page
g.left={stasis=44.2,slow_field=0.3}
local down=true
local function held() return down end
assert(w.open('pad',held)==true)
assert(#spec.pages==1 and spec.pages[1].title=='Tools' and spec.title=='Beta Splicer' and spec.page==nil)
assert(labels(1)=='Stasis: 45 s|Shield breaker: ready|Slow field: 1 s',labels(1))
assert(spec.device=='pad' and spec.held==held and spec.hint.icon=='UI_DPad_Down' and spec.hint.text=='Release: use')
assert(spec.guard()==nil)
g.left={stasis=43.9}
w.tick()
assert(labels(1)=='Stasis: 44 s|Shield breaker: ready|Slow field: ready',labels(1))
g.charges={stasis=2,slow_field=0}
w.tick()
assert(labels(1)=='Stasis x2: 44 s|Shield breaker: ready|Slow field: ready',labels(1))
g.left={}
w.tick()
assert(labels(1)=='Stasis x2: ready|Shield breaker: ready|Slow field: ready',labels(1))
g.charges,g.left=nil,{stasis=43.9}
w.tick()
-- a chosen tool is used once, a cancel uses nothing
close(spec.pages[1].slots[2].id)
assert(#used==1 and used[1]==2 and logs[#logs]=='wheel: tool 2 (release)')
g.left={stasis=1}
w.tick()
assert(labels(1)=='Stasis: 44 s|Shield breaker: ready|Slow field: ready','Nothing to do while no wheel is up')
assert(w.open('key',held)==true and spec.device=='key')
assert(spec.hint.icon==nil and spec.hint.text=='[R] Release: use',spec.hint.text)
close()
assert(#used==1 and logs[#logs]=='wheel: closed (cancelled)')
-- from the console: no button, so it stays until it closes and has no release hint
assert(w.open('key')==true and spec.held()==true and not spec.hint)
close()
assert(spec.held()==false)
-- the tools off here: not opened; open, it closes at the next pass with nothing used
g.off='rifle'
spec=nil
local ok,why=w.open('pad',held)
assert(ok==false and why=='rifle' and spec==nil)
g.off=nil
assert(w.open('pad',held)==true)
g.off='eve'
assert(spec.guard()==nil); w.tick(); assert(spec.guard()=='eve')
g.off=nil
close()
assert(w.open('pad',held)==true and spec.guard()==nil,'A new open starts clean')
close()
-- the kit's refusal
refuse='one of our screens holds the input'
ok,why=w.open('pad',held)
assert(ok==false and why=='wheel' and logs[#logs]=='wheel: not opened: one of our screens holds the input')
refuse=nil
-- the grenades: none said or none owned, no page; more than 6, two pages; slot goes back as the native part gave it
g.rows={}
assert(w.open('pad',held)==true and #spec.pages==1); close()
g.rows={{name='Pulse Grenade',count=3,slot=0},{name='Slug',count=1,slot=4}}
assert(w.open('pad',held)==true and #spec.pages==2 and spec.pages[2].title=='Grenades')
assert(labels(1)=='Stasis: 1 s|Shield breaker: ready|Slow field: ready' 
    and labels(2)=='Pulse Grenade x3|Slug x1',labels(2))
g.left={}
w.tick()
assert(labels(1)=='Stasis: ready|Shield breaker: ready|Slow field: ready','The seconds move with two pages too')
close(spec.pages[2].slots[1].id)
close(spec.pages[2].slots[2].id)
assert(#threw==2 and threw[1]==0 and threw[2]==4 and #used==1 and logs[#logs]=='wheel: grenade 4 (release)')
g.rows={}
for i=1,7 do g.rows[i]={name='G'..i,count=i,slot=i} end
assert(w.open('pad',held)==true and #spec.pages==3 and spec.pages[2].title=='Grenades 1' and #spec.pages[3].slots==3)
close()
-- the player's words
words,g.class,g.rows,g.left=T.ja,'vitalist',nil,{second_wind=100}
assert(w.open('pad',held)==true and spec.title==T.ja.classes.names.vitalist)
assert(labels(1)==T.ja.classes.tools.heal_pulse..'：使用可|'..T.ja.classes.tools.second_wind..'：100秒',labels(1))
-- no kit wheel (the Steam link is not up): nothing at a pass
kit=nil
w.tick()
print('classes wheel_test ok')
