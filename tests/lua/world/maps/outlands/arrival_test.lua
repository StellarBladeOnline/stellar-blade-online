-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Outlands' arrival hold (world/maps/outlands/arrival.lua) over a fake world: the start holds her move input; with
-- levels pending it lasts D.HOLD s (32 passes), then she is put on the ground found under the point (the trace's top
-- D.ABOVE over the point, its bottom the floor) plus her half height and LIFT, facing the point's yaw. Her input is
-- then given back. With no level pending it ends after D.MIN s once D.SETTLED passes in a row read none; a pass with
-- one pending starts the count again. EVE walking at the end is left where she is. A trace with no hit, one that raises
-- and a put the game refuses leave her where she is, each with its line; her input still comes back. A hold that
-- raises is said and nothing is given back; a second start gives the first hold back first. A stop gives it back
-- with its reason; with no hold running it says nothing.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Arrival=require('world.maps.outlands.arrival')
local D=require('world.maps.outlands.data')
assert(D.HOLD==8 and D.MIN==1 and D.SETTLED==2 and D.ABOVE==10000 and D.LIFT==10 and D.FLOOR==-26000)
local logs,holds,traces,puts
local pending,eve,ground,hold_error,trace_error,refuse
local world={
    hold=function(on)
        if on and hold_error then error(hold_error,0) end
        holds[#holds+1]=on
        if on then return 'pc' end
    end,
    pending=function() return pending,300 end,
    move=function() return eve end,
    ground=function(x,y,top,bottom)
        traces[#traces+1]={x=x,y=y,top=top,bottom=bottom}
        if trace_error then error(trace_error,0) end
        return ground
    end,
    put=function(at,yaw)
        puts[#puts+1]={at=at,yaw=yaw}
        return not refuse
    end,
}
local POINT={X=189000,Y=-30000,Z=-3200,Yaw=0}
local function fresh()
    logs,holds,traces,puts={},{},{},{}
    pending,ground,hold_error,trace_error,refuse=3,-4150,nil,nil,false
    eve={at={X=189000,Y=-30000,Z=-3600},mode=3,half=90}
    local a=Arrival.new({log=function(m) logs[#logs+1]=m end,world=world})
    a.start('plana',POINT)
    return a
end
local function last() return logs[#logs] end
local function pass(a,n) for _=1,n or 1 do a.tick() end end

-- The full hold: 32 passes with levels pending, then the put on the ground and the input back.
local a=fresh()
assert(holds[1]==true and logs[1]=='arrival: plana (189000, -30000, -3200), move input held, for 8 s at most',logs[1])
assert(a.busy() and a.status()=='arrival hold at plana for 0.00 s',a.status())
pass(a,31)
assert(#puts==0 and #traces==0 and a.busy(),'Held for 8 s')
pass(a)
assert(#traces==1 and traces[1].x==189000 and traces[1].y==-30000 and traces[1].top==-3200+10000
    and traces[1].bottom==-26000)
assert(#puts==1 and puts[1].at.Z==-4150+90+10 and puts[1].at.X==189000 and puts[1].yaw==0)
assert(holds[2]==false and not a.busy() and a.status()=='arrival hold none')
assert(last()=='arrival: move input given back (8 s up, 3 levels still pending, EVE in mode 3 at (189000, -30000, '
    ..'-3600) put on the ground at (189000, -30000, -4050))',last())
pass(a,40)
assert(#puts==1 and #holds==2,'Nothing after the end')

-- The tiles in early: after 1 s with two quiet passes in a row.
a=fresh()
pending=0
pass(a,3)
assert(#puts==0,'Before D.MIN')
pass(a)
assert(#puts==1 and last():find('^arrival: move input given back %(tiles in after 1%.00 s, '),last())
-- A pending pass starts the count again.
a=fresh()
pending=0
pass(a,3)
pending=1
pass(a)
pending=0
pass(a)
assert(#puts==0,'One quiet pass after a pending one')
pass(a)
assert(#puts==1 and last():find('tiles in after 1.50 s',1,true),last())
-- A pending read that raises counts as pending and is said at the end.
a=fresh()
world.pending=function() error('gone',0) end
pass(a,32)
assert(#puts==1 and last():find('8 s up, the levels unread (gone)',1,true),last())
world.pending=function() return pending,300 end

-- EVE walking at the end is left where she is.
a=fresh()
eve.mode=1
pass(a,32)
assert(#puts==0 and #traces==0 and holds[2]==false)
assert(last()=='arrival: move input given back (8 s up, 3 levels still pending, EVE walks at (189000, -30000, -3600))',
    last())
-- No ground, a trace that raises, a refused put and no EVE: she stays, her input comes back.
a=fresh()
ground=nil
pass(a,32)
assert(#puts==0 and holds[2]==false and last():find('no ground found under plana (189000, -30000, -3200))',1,true),
    last())
a=fresh()
trace_error='LineTraceSingle: no such function'
pass(a,32)
assert(#puts==0 and holds[2]==false and last():find('no ground found under plana (189000, -30000, -3200): '
    ..'LineTraceSingle: no such function)',1,true),last())
a=fresh()
refuse=true
pass(a,32)
assert(#puts==1 and holds[2]==false and last():sub(-27)==': refused by K2_TeleportTo)',last())
a=fresh()
eve=nil
pass(a,32)
assert(#puts==0 and holds[2]==false and last():find(', no EVE)',1,true),last())

-- A hold that raises: said, nothing given back at the end.
logs,holds={},{}
hold_error='no player controller'
a=Arrival.new({log=function(m) logs[#logs+1]=m end,world=world})
eve={at={X=0,Y=0,Z=0},mode=1,half=90}
a.start('camp',{X=0,Y=0,Z=0,Yaw=0})
assert(logs[1]:find('move input not held (no player controller)',1,true) and #holds==0,logs[1])
pass(a,32)
assert(#holds==0 and not a.busy() and not last():find('given back',1,true),last())
-- A second start gives the first hold back first; a stop gives it back with its reason.
a=fresh()
a.start('rim',{X=65000,Y=0,Z=3502,Yaw=0})
assert(holds[1]==true and holds[2]==false and holds[3]==true and a.status()=='arrival hold at rim for 0.00 s')
a.stop('a map change')
assert(holds[4]==false and last()=='arrival: move input given back (a map change)' and not a.busy(),last())
local n=#logs
a.stop('sbo off')
assert(#logs==n and #holds==4,'No hold, nothing said')
print('outlands_arrival_test ok')
