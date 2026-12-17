-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/squad/ready.lua: a member who is not the leader cannot start; a member without a class cannot ready
-- (no_class); 1 of 3 ready at 30 s goes with the leader and that one; all ready go at once; a check runs once.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Ready=require('story.adam.squad.ready')
local t=0
local classless={c=true}
local function new(members)
    return Ready.new({leader='a',members=members,now=function() return t end,
        can=function(id) if classless[id] then return false,'no_class' end return true end})
end
local r=new({'a','b','c'})
local ok,why=r.start('b'); assert(not ok and why=='not_leader','not the leader: refused')
ok,why=r.ready('b'); assert(not ok and why=='not_started','no check yet')
assert(r.start('a') and r.left()==30)
ok,why=r.start('a'); assert(not ok and why=='running')
ok,why=r.ready('c'); assert(not ok and why=='no_class','classless: no_class')
ok,why=r.ready('x'); assert(not ok and why=='not_member')
assert(r.ready('b'))
t=29; assert(r.tick()==nil,'waits for the window')
t=30; local go=r.tick(); assert(#go==2 and go[1]=='a' and go[2]=='b','1 of 3 ready at 30 s: leader and b')
assert(r.tick()==nil and r.left()==nil,'once')
classless={}
t=100; r=new({'a','b','c'}); r.start('a'); r.ready('c'); assert(r.tick()==nil)
r.ready('b'); go=r.tick(); assert(#go==3 and t==100,'all ready: at once')
classless={a=true}; r=new({'a','b'}); ok,why=r.start('a'); assert(not ok and why=='no_class','a classless leader cannot start')
print('adam_ready_test ok')
