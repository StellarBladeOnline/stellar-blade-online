-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/tools/dressing.lua: Field dressing starts by itself under 30 % of max HP, once in 180 s, for each class
-- but the Vitalist. Not with no class, where the tools are off, in photo mode, while EVE is down or in a cutscene, at 0
-- HP or with no HP read. Another class finds the same wait. A row the game did not take starts no cooldown.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Classes=require('fight.classes.classes')
local now,paused=100,false
local class,off,photo,eve,text,fault='lancer',nil,false,true,'',nil
local asks,said,logged={},0,{}
local function clock() return now end
local dressing=require('fight.classes.tools.dressing').new({
    off=function() return off,not off and class or nil end,photo=function() return photo end,
    status=function() return text end,target=function() if eve then return 228,'pc' end end,
    apply=function(pc,guid,row) if fault then error(fault,0) end asks[#asks+1]=pc..' '..guid..' '..row end,
    cooldown=require('fight.classes.tools.cooldown').new({clock=clock,paused=function() return paused end}),
    say=function() said=said+1 end,log=function(m) logged[#logged+1]=m end})
local function hp(n,max,head) text='\nengine=on\n'..(head or 'burst=-')..' hp='..n..'/'..(max or 1000)..'\nother=1\n' end
local function pass(n) for _=1,n or 1 do now=now+0.25; dressing.tick() end end
local function none(why) pass(2); assert(#asks==0 and said==0 and dressing.left()==0,why) end
none('no HP read')
hp(0); none('0 HP')
hp(300); none('30 % is not under 30 %')
hp(1000); none('full')
hp(299)
off='class'; none('no class'); off='mode'; none('a race'); off=nil
class='vitalist'; none('the Vitalist has Second wind'); class='lancer'
photo=true; none('photo mode'); photo=false
eve=false; none('down or in a cutscene'); eve=true
-- not taken: no cooldown, one log line, tried again
fault='no controller'; none('not taken'); assert(#logged==1 and logged[1]:find('no controller',1,true)); fault=nil
pass(); assert(#asks==1 and asks[1]=='pc 228 9101234' and said==1)
local left,runs=dressing.left(); assert(left==180 and runs==3)
-- still under 30 %: once in 180 s, for another class too. The time of a pause does not count
class='tachyon'; pass(400); assert(#asks==1 and dressing.left()==80)
paused=true; pass(400); paused=false; assert(#asks==1 and dressing.left()==80)
pass(319); assert(#asks==1); pass(); assert(#asks==2 and said==2)
-- every class but the Vitalist, with the HP behind a line that has the gauge
for _,c in ipairs(Classes.LIST) do
    class=c.id; hp(1,4,'burst=0/1600 open=1 cool=0.0,0.0,-,-')
    local before=#asks
    pass(721)
    assert((#asks>before)==(c.id~='vitalist'),c.id)
end
print('classes dressing_test ok')
