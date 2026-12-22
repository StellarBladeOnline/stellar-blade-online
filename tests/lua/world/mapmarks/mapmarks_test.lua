-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/mapmarks/mapmarks.lua over a fake native part: a line at each change only, again when it was not written or the
-- native part holds another number, none without a native part that takes them. places.lua: the marks from the exports
-- as they are now, one left out when its module has none or its read raises; every place has its words in every language.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Mapmarks=require('world.mapmarks.mapmarks')
local Places=require('world.mapmarks.places')
local status,asked,writes='markers=on held=0\nmapmarks=on open=0 marks=0 built=0\n',{},true
local m=Mapmarks.new({status=function() return status end,ask=function(l) asked[#asked+1]=l return writes end})
local function took(...)
    local want,got=table.concat({...},'|'),table.concat(asked,'|')
    assert(got==want,'asked '..got..'\nwant  '..want)
    asked={}
end
local adam={id='adam',at={X=-12935,Y=19215.4,Z=-4.6}}
local lily={id='lily',at={X=-8405.7,Y=6289.5,Z=97.5}}
assert(m.want({})==false) took() -- Nothing wanted, nothing held.
m.want({adam,lily}) took('mapmarks set adam:-12935:19215:-5 lily:-8406:6290:98')
status='mapmarks=on open=1 marks=2 built=0\n'
assert(m.want({adam,lily})==true,'EVE is there') took()
m.want({{id='adam',at=adam.at,followed=true},lily}) took('mapmarks set adam:-12935:19215:-5:1 lily:-8406:6290:98')
m.want({adam,lily}) took('mapmarks set adam:-12935:19215:-5 lily:-8406:6290:98')
writes=false m.want({adam}) took('mapmarks set adam:-12935:19215:-5') -- Not written: again at the next look.
writes=true m.want({adam}) took('mapmarks set adam:-12935:19215:-5')
m.want({}) took('mapmarks off')
status='mapmarks=on open=0 marks=0 built=3\n'
m.want({}) took()
m.want({adam}) took('mapmarks set adam:-12935:19215:-5')
for _=1,Mapmarks.AGAIN-1 do m.want({adam}) end -- The native part never took it.
took()
m.want({adam}) took('mapmarks set adam:-12935:19215:-5')
local many={}
for i=1,Mapmarks.MAX+1 do many[i]=adam end
m.want(many)
assert(#asked==1 and select(2,asked[1]:gsub('adam:',''))==Mapmarks.MAX) asked={}
for _,s in ipairs({'fight=on\n','mapmarks=off open=0 marks=2 built=0\n','mapmarks=fault open=0 marks=2 built=0\n',
    'mapmarks=build open=0 marks=0 built=0\n'}) do
    status=s m.want({lily}) took()
end
status='mapmarks=key open=1 marks=0 built=0\n' m.want({lily}) took('mapmarks set lily:-8406:6290:98') -- No key: the tab works.
status=nil assert(m.want({lily})==false) took()

-- the places
local M={adam={at=function() return {at={X=1,Y=2,Z=300},feet={X=1,Y=2,Z=3}} end},classes={at=function() return nil end},
    tour_spot={place=function() return {X=4,Y=5,Z=6} end},sp_spots={place=function(n) return n=='cabinet' and {7,8,9} end},
    raid_kiosk={place=function() return {X=10,Y=11,Z=12} end}}
local got=Places.now(M)
assert(#got==5 and got[5].id=='raids' and got[5].at.Y==11 and got[4].id=='salon' and got[4].at.Y==2802 and got[1].id=='adam' and got[1].at.Z==3 and got[2].id=='lily' and got[3].id=='cabinet' and got[3].at.Y==8)
-- the ones the player follows, as compass targets over their heads
got=Places.now(M,{lily=true,aria=true})
assert(got[1].followed==nil and got[2].followed==true)
local follow=Places.targets(got)
assert(#follow==1 and follow[1].type==2 and follow[1].at.X==4 and follow[1].at.Z==186)
M.adam.at=function() error('stale') end
assert(#Places.now(M)==4 and #Places.now({})==1) -- The salon has no module of its own.
assert(Places.picture('vending')=='Icon_Map_Shop' and Places.picture('nobody')==nil)
for _,p in ipairs(Places.LIST) do
    assert(#p.id<=24 and not p.id:find('[^a-z0-9_]'),p.id) -- mapmarks.h's parse.
    for _,l in ipairs({'en','de','ja','ar','zh-Hant'}) do
        local w=dofile('mod/StellarBladeOnline/Scripts/ui/text/'..l..'.lua').mapmarks.places[p.id]
        assert(w and w.name~='' and w.line~='',l..' '..p.id)
    end
end
print('mapmarks_test ok')
