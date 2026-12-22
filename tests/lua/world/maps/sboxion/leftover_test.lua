-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/maps/sboxion/leftover.lua: the cube is asked for once its level is loaded and visible, hidden once, put back at
-- a stop. A level that never comes and a cube that is another one leave it, each with one log line.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Leftover=require('world.maps.sboxion.leftover')
local calls,logs,level,fail={},{},nil,nil
local world={levels=function() calls[#calls+1]='levels' return {{name='Other',loaded=true,visible=true},level} end,
    piece=function(row)
        calls[#calls+1]='piece '..row.actor
        if fail=='piece' then error('another mesh') end
        return {row=row}
    end,
    piece_out=function(p) p.was={1,3} calls[#calls+1]='out' if fail=='out' then error('it did not hide') end end,
    piece_back=function(p) calls[#calls+1]='back '..p.row.actor return true end}
local function count(what) local n=0 for _,c in ipairs(calls) do if c==what then n=n+1 end end return n end
local function run(l,n) for _=1,n do l.tick() end end
local l=Leftover.new({world=world,log=function(m) logs[#logs+1]=m end})

run(l,20)
assert(#calls==0,'Nothing before an arrival')
l.arrive()
run(l,9)
assert(count('levels')==3 and #calls==3,'One look each PACE passes while its level is away: '..#calls)
level={name=Leftover.CUBE.level,loaded=true,visible=false}
run(l,4)
assert(count('piece Cube2_2')==0,'Loaded but not visible: it waits')
level.visible=true
run(l,40)
assert(count('piece Cube2_2')==1 and count('out')==1 and calls[#calls]=='out' and #logs==0,'Hidden once, then no look')
l.stop()
assert(calls[#calls]=='back Cube2_2','A stop puts it back')
local n=#calls
l.stop()
run(l,20)
assert(#calls==n,'Nothing after a stop')

level=nil
l.arrive()
run(l,Leftover.WAIT+20)
assert(#logs==1 and logs[1]=='leftover: the cube stays: its level is not loaded',tostring(logs[1]))
n=#calls
run(l,20)
assert(#calls==n,'It gave up')

level,fail={name=Leftover.CUBE.level,loaded=true,visible=true},'piece'
l.arrive()
run(l,9)
assert(#logs==2 and logs[2]:find('another mesh') and count('out')==1,tostring(logs[2]))
fail='out'
l.arrive()
run(l,9)
assert(#logs==3 and logs[3]:find('it did not hide'),tostring(logs[3]))
l.arrive()
assert(count('back Cube2_2')==2,'A hide that raised halfway is put back at the next arrival')
print('sboxion leftover_test ok')
