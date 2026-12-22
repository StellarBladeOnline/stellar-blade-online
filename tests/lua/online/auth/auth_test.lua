-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/auth/auth.lua and its wiring: the native auth= line read (a bad line gives nil, the local test build's word
-- is skipped), the tracker's notices for each change of state and each rise of a count, nothing old after a Lua
-- reload, a ban without a reason in T.en's words, a license borrower's ban (an acard= card of kind ban_owner) as the
-- card's owner_body.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Auth=require('online.auth.auth')
local r=Auth.read('mod=x\nauth=ok 0 0 0\nlast=y\n')
assert(r.state=='ok' and r.asks==0 and r.hosts==0 and r.players==0 and r.reason==nil)
assert(Auth.read('auth=banned 1 0 0 cheating in races\n').reason=='cheating in races')
-- The local test build's word before the state
r=Auth.read('auth=local ok 2 1 0\n')
assert(r.state=='ok' and r.asks==2 and r.hosts==1 and r.players==0 and r.reason==nil)
assert(Auth.read('auth=local banned 1 0 0 cheating\n').reason=='cheating')
for _,bad in ipairs({'auth=nope 0 0 0\n','auth=ok 0 0\n','auth=ok a 0 0\n','mod=x\n','','auth=local\n',
        'auth=local local ok 0 0 0\n'}) do
    assert(Auth.read(bad)==nil,bad)
end
assert(Auth.read(nil)==nil)
-- A license borrower's ban: no reason on the auth= line, the acard= card of kind ban_owner. A reason or another kind
-- is no borrower's.
assert(Auth.read('auth=banned 0 0 0\nacard=1 ban_owner 0 -1 0 - 78\n').owner==true)
assert(Auth.read('auth=banned 0 0 0 x\nacard=1 ban_owner 0 -1 0 - 78\n').owner==nil)
assert(Auth.read('auth=banned 0 0 0\nacard=2 ban 0 -1 0 - 78\n').owner==nil)
assert(Auth.read('auth=ok 0 0 0\nacard=1 ban_owner 0 -1 0 - 78\n').owner==nil)
local function info(s,a,h,p,why) return {state=s,asks=a or 0,hosts=h or 0,players=p or 0,reason=why} end
local function keys(list)
    local o={}
    for _,n in ipairs(list) do o[#o+1]=n.key..(n.arg and ':'..n.arg or '') end
    return table.concat(o,',')
end
local step=Auth.tracker()
assert(keys(step(info('off')))=='')                      -- primes
assert(keys(step(info('signing')))=='signing')
assert(keys(step(info('ok')))=='ok' and keys(step(info('ok')))=='')
assert(keys(step(info('banned',0,0,0,'x')))=='banned:x')
assert(keys(step(info('banned',1,0,0,'x')))=='banned:x') -- a refused ask says it again
assert(keys(step(info('signing',1)))=='' and keys(step(info('unreachable',1)))=='unreachable')
assert(keys(step(info('signing',1)))=='' and keys(step(info('unreachable',1)))=='')
assert(keys(step(info('expired',1)))=='expired')
assert(keys(step(info('off',1)))=='' and keys(step(info('signing',1)))=='signing')
assert(keys(step(info('ok',1,1)))=='ok,host_bad' and keys(step(info('ok',1,1,2)))=='player_refused')
local reload=Auth.tracker(); assert(keys(reload(info('banned',3,0,0,'x')))=='')  -- a Lua reload shows nothing old
-- integrity and update (the file check and the version gate): read with their version, shown once each, again on a
-- refused ask
r=Auth.read('auth=local integrity 0 0 0 v0.12.1-1549-gb7edb374\n')
assert(r.state=='integrity' and r.reason=='v0.12.1-1549-gb7edb374')
assert(Auth.read('auth=update 1 0 0 0.12.2\n').state=='update')
step=Auth.tracker()
step(info('off'))
assert(keys(step(info('integrity',0,0,0,'v1')))=='integrity:v1' and keys(step(info('integrity',0,0,0,'v1')))=='')
assert(keys(step(info('integrity',1,0,0,'v1')))=='integrity:v1')
assert(keys(step(info('update',1,0,0,'0.12.2')))=='update:0.12.2')
-- held (a full screen of the Online entry is up): signing and ok wait, the first step after it says the state of then
local function held(...) local i=info(...); i.held=true; return i end
step=Auth.tracker()
step(info('off'))
assert(keys(step(held('signing')))=='' and keys(step(held('ok')))=='')
assert(keys(step(info('ok')))=='ok' and keys(step(info('ok')))=='')
assert(keys(step(held('ok')))=='' and keys(step(info('ok')))=='') -- said before the screen: not again after it
step=Auth.tracker()
step(info('off'))
assert(keys(step(held('signing')))=='' and keys(step(info('signing')))=='signing')
-- The first step only remembers while held too: the problem after it is said.
step=Auth.tracker()
assert(keys(step(held('signing')))=='' and keys(step(held('banned',0,0,0,'x')))=='banned:x')
-- A closed outcome is said at once while held, and again when an ok came unsaid since. A retry says nothing.
for _,state in ipairs({'banned','unreachable','expired','integrity','update'}) do
    step=Auth.tracker()
    step(info('off')); step(held('signing'))
    assert(keys(step(held(state)))==state,state)
    assert(keys(step(held('signing')))=='' and keys(step(held(state)))=='',state)
    assert(keys(step(held('ok')))=='' and keys(step(held(state)))==state,state)
end
-- The wiring: a fake link and tell, the words of T.en
local T=require('ui.text')
local said={}
local status='auth=off 0 0 0\n'
local up,loading=false,false -- The Online entry's screen, its loading screen.
local M={link={status=function() return status end},tell=function(build) said[#said+1]=build(T.en) end,
    entry_flow={is_open=function() return up end,loading=function() return loading end}}
require('online.auth.wiring').new(M)
M.auth_notice()
-- Online opened: no routine line over its character cards, nor over the loading screen after them
up=true
status='auth=signing 0 0 0\n'; M.auth_notice()
status='auth=ok 0 0 0\n'; M.auth_notice()
up,loading=false,true; M.auth_notice()
assert(#said==0,said[1])
loading=false; M.auth_notice()
assert(#said==1 and table.remove(said)=='Signed in to SBO: public play is open.')
up=true
status='auth=banned 0 0 0\n'; M.auth_notice() -- A problem shows over the cards.
assert(said[1]=='SBO has banned this account from public play: no reason given')
status='auth=integrity 0 0 0 v0.12.1\n'; M.auth_notice()
assert(said[2]=="SBO's files differ from version v0.12.1. Reinstall SBO to play Online. Friends only and Invitation sessions still work.",said[2])
status='auth=update 0 0 0 0.12.2\n'; M.auth_notice()
assert(said[3]=='SBO 0.12.2 is out. Update SBO to play Online. Friends only and Invitation sessions still work.',said[3])
-- A license borrower: the card's owner_body, never 'this account' with the server's English text.
status='auth=banned 0 0 0\nacard=1 ban_owner 0 -1 0 - 78\n'; M.auth_notice()
assert(said[4]==T.en.card.owner_body,said[4])
-- Her own ban after it: the banned notice again.
status='auth=banned 0 0 0\nacard=2 ban 0 -1 0 - 78\n'; M.auth_notice()
assert(said[5]=='SBO has banned this account from public play: no reason given',said[5])
print('auth_test ok')
