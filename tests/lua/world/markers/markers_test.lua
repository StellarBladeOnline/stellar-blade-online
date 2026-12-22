-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/markers/markers.lua over a fake native part: a line at each change only, SB asked to show at a new main target
-- and never after one of our screens, the line again when the native part does not hold it, nil without a native part.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Markers=require('world.markers.markers')
local status,asked,writes='fight=on\nmarkers=on held=0 all=0 set=00000\nscaling=off\n',{},true
local m=Markers.new({status=function() return status end,ask=function(l) asked[#asked+1]=l return writes end})
local function took(...)
    local want=table.concat({...},'|')
    local got=table.concat(asked,'|')
    assert(got==want,'asked '..got..'\nwant  '..want)
    asked={}
end
local aria={type=0,at={X=-12219.7,Y=18501.4,Z=160.5}}
local adam={type=1,at={X=-12935,Y=19215,Z=180}}
-- nothing wanted, nothing held: no line
local on,shown=m.want({})
assert(on==true and shown==false) took()
-- two targets: the set, then SB shows them; the same again asks nothing
m.want({aria,adam}) took('markers set 0:-12220:18501:161 1:-12935:19215:180','markers show')
status='markers=on held=1 all=2 set=00010\n'
on,shown=m.want({aria,adam})
assert(on==true and shown==true,'SB shows its set') took()
status='markers=on held=1 all=2 set=00000\n'
on,shown=m.want({aria,adam})
assert(on==true and shown==false,'SB hides its set') took()
-- one of our screens opens and closes: out, then in with no new show
m.want({aria,adam},true) took('markers off')
status='markers=on held=0 all=0 set=00010\n'
on,shown=m.want({aria,adam},true)
assert(shown==false,'none held: not shown, whatever the flag last read') took()
m.want({aria,adam}) took('markers set 0:-12220:18501:161 1:-12935:19215:180')
status='markers=on held=1 all=2 set=00000\n'
-- only the second leaves: no show. The other becomes the main one: a show
m.want({aria}) took('markers set 0:-12220:18501:161')
m.want({{type=0,at=adam.at}}) took('markers set 0:-12935:19215:180','markers show')
-- a line that could not be written goes again at the next pass, the show after it
writes=false; m.want({aria}) took('markers set 0:-12220:18501:161')
writes=true; m.want({aria}) took('markers set 0:-12220:18501:161','markers show')
m.want({aria}) took()
-- all done, then the same target at a later arrival: shown again
m.want({}) took('markers off')
status='markers=on held=0 all=0 set=00000\n'
m.want({}) took()
m.want({{type=0,at=adam.at}}) took('markers set 0:-12935:19215:180','markers show')
-- the native part does not hold them (a line lost): the line goes again, not at each pass
for _=1,Markers.AGAIN-1 do m.want({{type=0,at=adam.at}}) end
took()
m.want({{type=0,at=adam.at}}) took('markers set 0:-12935:19215:180')
-- a side target alone: SB is not asked to show
m.want({adam}) took('markers set 1:-12935:19215:180')
-- the wait starts again with each line; more than the native part takes: cut
local many={}
for i=1,Markers.MAX+2 do many[i]={type=1,at={X=i,Y=0,Z=0}} end
m.want(many)
assert(select(2,asked[1]:gsub(':0:0',''))==Markers.MAX,asked[1]) asked={}
-- followed places: after the list, without the one at a place of the list; a new one is shown, a known one not again
status='markers=on held=1 all=2 set=00000\n'
m.want({aria,adam}) took('markers set 0:-12220:18501:161 1:-12935:19215:180','markers show')
local lily={type=2,at={X=-8405.7,Y=6289.5,Z=277}}
m.follow({lily,{type=2,at={X=-12940,Y=19300,Z=200}}})
m.want({aria,adam},true) took('markers off')
m.want({aria,adam}) took('markers set 0:-12220:18501:161 1:-12935:19215:180 2:-8406:6290:277','markers show')
m.follow({lily}) m.want({aria,adam}) took()
m.want({}) took('markers set 2:-8406:6290:277')
m.follow({}) m.want({}) took('markers off')
m.follow({lily}) m.want({}) took('markers set 2:-8406:6290:277','markers show')
m.follow({}) m.want({}) took('markers off')
-- an older DLL, a fault, sbo off: nil, and nothing asked
for _,s in ipairs({'fight=on\n','markers=fault held=1 all=2 set=-\n','markers=off held=0 all=0 set=00000\n'}) do
    status=s
    assert(m.want({aria})==nil,s) took()
end
status=nil
assert(m.want({aria})==nil) took()
-- back: a Lua reload's leftover is taken out
local n=Markers.new({status=function() return 'markers=on held=1 all=1 set=00000\n' end,
    ask=function(l) asked[#asked+1]=l return true end})
n.want({}) took('markers off')
print('world.markers markers_test ok')
