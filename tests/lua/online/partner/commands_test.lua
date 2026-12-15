-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/partner/commands.lua's sbo look over a fake ghost: each of the six looks (cloth, dyes, effects, drone, sounds,
-- faces) changes in the table the ghost holds and builds the ghost again; any other word gets the usage with nothing
-- changed; no argument prints the looks with the help that names the six. Then sbo bench over a fake bench, and
-- sbo replay: eidos7 goes to the story replay, refused while that module is off, its own words as before.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Partner=require('online.partner.commands')
local look={cloth=true,dyes=true,effects=true,drone=true,sounds=true,faces=true}
local rebuilds={}
local puppet={toggle=function() end,basesuit=function() end,where=function() end,near=function() end,
    cns=function() end,active=function() return true end,rebuild=function(why) rebuilds[#rebuilds+1]=why end}
local p=Partner.new({puppet=puppet,look=look,looks=function() return 'look: ...' end,
    ask=function() return function() return true end end})
local function run(args)
    local feature,state=(args or ''):match('^(%S*)%s*(%S*)$')
    if feature=='' then feature=nil end
    if state=='' then state=nil end
    return p.look(feature,state)
end

assert(select(2,run('drone off')):find('^Drone off until the mod reloads'))
assert(look.drone==false and #rebuilds==1 and rebuilds[1]=='look')
assert(select(2,run('sounds off')):find('^Sounds off until the mod reloads') and look.sounds==false)
assert(select(2,run('faces on')):find('^Faces on until the mod reloads') and look.faces==true and #rebuilds==3)
local ok,usage=run('wings off')
assert(ok==false and usage=='Use: sbo look [cloth|dyes|effects|drone|sounds|faces on|off]' and look.wings==nil
    and #rebuilds==3)
ok,usage=run('drone maybe')
assert(ok==false and usage:find('^Use: sbo look') and look.drone==false and #rebuilds==3)
assert(select(2,run()):find('sbo look <cloth|dyes|effects|drone|sounds|faces> <on|off>',1,true),'the help names them')
-- The three older looks change the same way.
for _,name in ipairs({'cloth','dyes','effects'}) do
    local word=name:sub(1,1):upper()..name:sub(2)
    assert(select(2,run(name..' off')):find('^'..word..' off until the mod reloads') and look[name]==false,name)
end
assert(#rebuilds==6 and rebuilds[6]=='look')
-- What the rebuild did (the ghost removed) ends the answer; with no ghost there is nothing to add, as above.
local plain_rebuild=puppet.rebuild
puppet.rebuild=function() return 'Ghost 7 removed (look).' end
assert(select(2,run('effects off')):find('the ghost is built again. Ghost 7 removed (look).',1,true),
    select(2,run('effects off')))
puppet.rebuild=plain_rebuild
assert(select(2,run('effects off')):find('the ghost is built again%.$'))
-- sbo bench: ghosts and its words reach the bench, off alone ends it, no word gives its status, anything else the
-- usage. Without the native part there is no bench.
local Bench=require('online.partner.bench')
local asked={}
local bench={ghosts=function(...) asked[#asked+1]=table.concat({...},' '); return true,'on' end,
    off=function(why) asked[#asked+1]='off: '..why; return true,'off' end,status=function() return 'Bench off.' end}
p=Partner.new({puppet=puppet,look=look,bench=bench})
assert(p.bench('ghosts','16','mid','ring','40')==true and asked[1]=='16 mid ring 40')
assert(p.bench('off')==true and asked[2]=='off: sbo bench off')
assert(select(2,p.bench())=='Bench off.')
for _,bad in ipairs({{'off','now'},{'size'}}) do
    ok,usage=p.bench(table.unpack(bad))
    assert(ok==false and usage==Bench.USAGE and #asked==2,table.concat(bad,' '))
end
ok,usage=Partner.new({puppet=puppet,look=look}).bench('ghosts','2')
assert(ok==false and usage=='the native tick is unavailable')
print('online.partner_commands_test ok')
-- sbo replay: eidos7 with its words reaches story.replay without a ghost or the native tick; every other word is the
-- ghost's. record has no eidos7.
local got
local replay={eidos7=function(...) got=table.concat({...},' '); return true,'taken' end}
p=Partner.new({puppet=puppet,look=look,story_replay=function() return replay end})
assert(select(2,p.replay('eidos7','2'))=='taken' and got=='2')
assert(select(2,p.replay('eidos7'))=='taken' and got=='')
got=nil
assert(p.record('eidos7','2')==false and p.replay('eidos8','2')==false and p.replay()==false and got==nil)
for _,none in ipairs({function() end,false}) do
    ok,usage=Partner.new({puppet=puppet,look=look,story_replay=none or nil}).replay('eidos7','2')
    assert(ok==false and usage=='the story replay is off until the mod reloads')
end
