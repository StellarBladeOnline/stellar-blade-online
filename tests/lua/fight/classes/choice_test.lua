-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/choice.lua: the file's line parsed and written; a bad line gives no class; each save has its own class,
-- read again when the save changes; a choice refused off a save of ours, while the tools cool down, in a fight and
-- when the file is not written, with the old class kept.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Choice=require('fight.classes.choice')
assert(Choice.text('vitalist')=='v1 class=vitalist\n' and Choice.text(nil)=='v1 class=none\n')
assert(Choice.parse('v1 class=vitalist\n')=='vitalist' and Choice.parse('v1 class=splicer\r\n')=='splicer')
for _,bad in ipairs({'','v1 class=none\n','v1 class=wizard\n','v2 class=vitalist\n','class=vitalist\n',
        'v1 class=vitalist lancer\n','x v1 class=vitalist\n','v1 class=\n','\0\0\0'}) do
    assert(Choice.parse(bad)==nil,bad)
end
assert(Choice.parse(nil)==nil)
local files,key,why,left,full,reads={},'7-1',nil,nil,false,0
local fight,looks=false,0
local c=Choice.new({save=function() return key,why end,
    read=function(k) reads=reads+1; return files[k] end,
    write=function(k,text) if full then return false end files[k]=text; return true end,
    cooling=function() return left end,fighting=function() looks=looks+1; return fight end})
local id,no=c.state()
assert(id==nil and no==nil,'no file: no class')
assert(c.pick('vitalist')==true and files['7-1']=='v1 class=vitalist\n' and c.state()=='vitalist')
assert(reads==1,'the file is read once a save')
assert(select(3,c.state())=='7-1')
-- another save has a class of its own
key,files['7-2']='7-2','v1 class=lancer\n'
assert(c.state()=='lancer')
key='7-1'; assert(c.state()=='vitalist')
-- cooling down: refused with whole seconds; the class she has is no change
left=12.2
local ok,n
ok,no,n=c.pick('lancer')
assert(ok==false and no=='cooling' and n==13 and c.state()=='vitalist' and files['7-1']=='v1 class=vitalist\n')
assert(select(2,c.pick(nil))=='cooling' and c.pick('vitalist')==true)
left=nil
-- in a fight: refused; only a choice that would change something looks for one
fight,looks=true,0
assert(c.state()=='vitalist' and c.pick('vitalist')==true and looks==0)
ok,no=c.pick('lancer')
assert(ok==false and no=='fight' and looks==1 and c.state()=='vitalist' and files['7-1']=='v1 class=vitalist\n')
fight=false
-- not written: the old class stays
full=true
ok,no=c.pick('lancer')
assert(ok==false and no=='write' and c.state()=='vitalist')
full=false
assert(c.pick(nil)==true and c.state()==nil and files['7-1']=='v1 class=none\n')
-- no save of ours: no class, nothing written
key,why=nil,'online'
id,no=c.state(); assert(id==nil and no=='online')
ok,no=c.pick('lancer'); assert(ok==false and no=='online' and files['7-1']=='v1 class=none\n')
key,why='7-2',nil; assert(c.state()=='lancer')
print('classes choice_test ok')
