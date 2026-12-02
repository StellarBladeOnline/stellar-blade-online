-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- online/modes/sp/commands.lua over coop.lua: coop sp status and host words. A bad word is the usage line.
-- A host word asks the link for 2 players. friends_ask=on adds ask on a public host.
package.path='mod/StellarCoop/Scripts/?.lua;'..package.path
local reqs={}
local link={
    mode=function() return 'none' end,
    friend=function() end,
    loopback=function() return false end,
    notices=function() return {} end,
    changes=function() return {} end,
    take_mode=function() return {} end,
    mode_line=function() return true end,
    request=function(word) reqs[#reqs+1]=word; return true end,
}
local sp=require('online.modes.sp.coop').new({link=link,log=function() end,clock=function() return 0 end})
local Cmd=require('online.modes.sp.commands').new({sp=sp})
local ok,said=Cmd.sp()
assert(ok and said:find('sp: none') and said:find('ver 016'),said)
ok,said=Cmd.sp('status')
assert(ok and said:find('sp: none'),said)
ok,said=Cmd.sp('host')
assert(ok and said:find('Survival Protocol: host %(2 players%)') and reqs[#reqs]=='host friends 2',said)
ok,said=Cmd.sp('host','public')
assert(ok and said:find('host public %(2 players%)') and reqs[#reqs]=='host public 2',said)
ok,said=Cmd.sp('host','invitation')
assert(ok and reqs[#reqs]=='host invitation 2',said)
ok,said=Cmd.sp('host','closed')
assert(ok and reqs[#reqs]=='host closed 2',said)
ok,said=Cmd.sp('join')
assert(ok and reqs[#reqs]=='join',said)
ok,said=Cmd.sp('stop')
assert(not ok and said:find('Use: coop sp'),said)
local asked={}
local asked_link={
    mode=function() return 'none' end,
    friend=function() end,
    loopback=function() return false end,
    notices=function() return {} end,
    changes=function() return {} end,
    take_mode=function() return {} end,
    mode_line=function() return true end,
    request=function(word) asked[#asked+1]=word; return true end,
}
local asking=require('online.modes.sp.coop').new({link=asked_link,settings={friends_ask=true},
    log=function() end,clock=function() return 0 end})
ok,said=require('online.modes.sp.commands').new({sp=asking}).sp('host','public')
assert(ok and asked[#asked]=='host public ask 2',said)
-- Spike, throwaway: coop sp bc sends one native request a word and shows the native part's spbc line.
local sent={}
local bc=require('online.modes.sp.commands').new({sp=sp,
    ask=function(line) sent[#sent+1]=line; return true end,
    status=function() return 'mod=x\nspbc=start asks=2 why=none key=K\nother=1' end,
    coop_slot=function() return true end})
ok,said=bc.sp('bc','list')
assert(ok and sent[#sent]=='spbc list',said)
ok,said=bc.sp('bc','start','5')
assert(ok and sent[#sent]=='spbc start 5 0',said)
ok,said=bc.sp('bc','start','5','2')
assert(ok and sent[#sent]=='spbc start 5 2',said)
ok,said=bc.sp('bc','back')
assert(ok and sent[#sent]=='spbc back',said)
local count=#sent
for _,args in ipairs({{'start'},{'start','64'},{'start','1','4'},{'start','x'},{'start','1.5'},{'list','1'},
        {'back','1'},{'go'},{'start','1','0','0'}}) do
    ok,said=bc.sp('bc',args[1],args[2],args[3],args[4])
    assert(not ok and said:find('Use: coop sp bc'),said)
end
assert(#sent==count,'a bad word sent a request')
ok,said=bc.sp('bc')
assert(ok and said=='spbc=start asks=2 why=none key=K',said)
ok,said=bc.sp('bc','status')
assert(ok and said:find('^spbc=start'),said)
ok,said=require('online.modes.sp.commands').new({sp=sp,status=function() return 'mod=x' end}).sp('bc','status')
assert(ok and said:find('no status line'),said)
ok,said=require('online.modes.sp.commands').new({sp=sp}).sp('bc','list')
assert(not ok and said:find('native part'),said)
-- start runs only on a co-op save; list and back do not ask (back's native guard needs an accepted start).
local own=require('online.modes.sp.commands').new({sp=sp,ask=function(line) sent[#sent+1]=line; return true end,
    coop_slot=function() return false,'coop sp bc start runs only on a co-op save' end})
count=#sent
ok,said=own.sp('bc','start','1')
assert(not ok and said:find('co%-op save') and #sent==count,said)
ok,said=own.sp('bc','list')
assert(ok and sent[#sent]=='spbc list',said)
ok,said=require('online.modes.sp.commands').new({sp=sp,ask=function() return true end}).sp('bc','start','1')
assert(not ok and said:find('co%-op save check'),said)
local refused=require('online.modes.sp.commands').new({sp=sp,ask=function() return false,'no link' end})
ok,said=refused.sp('bc','back')
assert(not ok and said=='no link',said)
print('sp_test ok')
