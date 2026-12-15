-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/tiers/commands.lua: sbo tiers [status|on|off|pay|force <1-6|boss>|remix [on|off]|trait|bosshp [on|off]]
-- over a fake tiers flow.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Commands=require('fight.tiers.commands')
local f={set={},forced={}}
local tiers={
    line=function() return 'tiers: off save off' end,
    set=function(on) f.set[#f.set+1]=on if f.refuse then return false,f.refuse end return true end,
    pay=function() if f.refuse then return nil,f.refuse end return 12,nil end,
    force=function(word) f.forced[#f.forced+1]=word return true end,
    remix=function(on) f.remix=on return true,on==nil and 'enemy remixes: switch on' or 'set' end,
    boss_hp=function(on) if on~=nil then f.boss_hp=on end return f.boss_hp~=false,f.guest==true end,
}
local c=Commands.new({tiers=tiers})
local ok,said=c.tiers()
assert(ok and said=='tiers: off save off')
assert(c.tiers('status')==true)
ok,said=c.tiers('on')
assert(ok and said:find('on for this save',1,true) and f.set[1]==true,said)
ok,said=c.tiers('off')
assert(ok and said:find('off for this save',1,true) and f.set[2]==false,said)
ok,said=c.tiers('pay')
assert(ok and said:find('12',1,true),said)
assert(c.tiers('force','boss') and f.forced[1]=='boss')
f.refuse='world tiers run on a coop save only'
ok,said=c.tiers('on')
assert(ok==false and said==f.refuse)
ok,said=c.tiers('pay')
assert(ok==false and said==f.refuse)
-- remix: the line with no word; on or off for this game launch; anything else refused
ok,said=c.tiers('remix')
assert(ok and said=='enemy remixes: switch on' and f.remix==nil)
ok,said=c.tiers('remix','off')
assert(ok and said=='set' and f.remix==false)
assert(c.tiers('remix','on') and f.remix==true)
for _,bad in ipairs({{'x'},{'on','x'},{'status','x'},{'pay','x'},{'force'},{'force','1','2'},{'remix','maybe'},
    {'remix','on','x'},{'remix','1'}}) do
    ok,said=c.tiers(bad[1],bad[2],bad[3])
    assert(ok==false and said:find('^Use: sbo tiers'),tostring(said))
end
-- bosshp: the state, on and off; another word refused
ok,said=c.tiers('bosshp')
assert(ok and said=='world tiers: boss HP raise on (from Dusk on, for this game launch)' and f.boss_hp==nil,said)
ok,said=c.tiers('bosshp','off')
assert(ok and f.boss_hp==false and said=='world tiers: boss HP raise off (from Dusk on, for this game launch)',said)
f.guest=true
ok,said=c.tiers('bosshp','on')
assert(ok and f.boss_hp==true and said=='world tiers: boss HP raise on here. The host of the Coop session decides',
    said)
f.guest=nil
for _,bad in ipairs({{'bosshp','maybe'},{'bosshp','on','x'}}) do
    ok,said=c.tiers(bad[1],bad[2],bad[3])
    assert(ok==false and said:find('^Use: sbo tiers'),tostring(said))
end
-- trait: the switches' state; a switch set; a bad word or name refused
local sw={}
local traits={state=function() return 'traits: frenzy on' end,
    set=function(name,on) if name~='frenzy' then return false,'Use: sbo tiers trait <frenzy> <on|off>' end
        sw[#sw+1]={name,on} return true end}
c=Commands.new({tiers=tiers,traits=traits})
ok,said=c.tiers('trait')
assert(ok and said=='traits: frenzy on')
ok,said=c.tiers('trait','frenzy','off')
assert(ok and sw[1][1]=='frenzy' and sw[1][2]==false and said=='traits: frenzy on')
ok,said=c.tiers('trait','frenzy','maybe')
assert(ok==false and said:find('^Use: sbo tiers'))
ok,said=c.tiers('trait','x','on')
assert(ok==false and said=='Use: sbo tiers trait <frenzy> <on|off>')
print('tiers commands_test ok')
