-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/density/density.lua over a fake game: nothing on Dawn, off a coop save, on a guest or held; one extra per
-- living picked anchor, made 60 to 110 m from EVE with a key of ours; none near a scripted point; the near and total
-- caps, solo and in a group, which gets extras on Dawn too; a zone reset makes them again with new keys; a refused ground is not tried again.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local R=require('fight.density.rules')
local Density=require('fight.density.density')
local T0=200000 -- Far from every raid spot (cm).
-- Row ids the draw picks on Dusk (so on every higher tier too).
local ids={}
for id=1000,100000 do
    if R.picked(id,2) then ids[#ids+1]=id end
    if #ids==8 then break end
end
-- A fake game. rows: name to row (rules.lua's fields plus point and id); spots: point name to place; bodies: places.
local function game(o)
    local g={tier_=o.tier,why=nil,epoch_='Zone_A:0',players_=1,eve_={X=T0+7000,Y=0,Z=0},created={},names_n=0,
        settles=0}
    g.rows=o.rows
    g.spots=o.spots
    g.bodies_=o.bodies or {}
    function g.hold() return g.why end
    function g.tier() return g.tier_ end
    function g.players() return g.players_ end
    function g.epoch() return g.epoch_ end
    function g.eve() return g.eve_ end
    function g.names()
        g.names_n=g.names_n+1
        local list={}
        for name in pairs(g.rows) do list[#list+1]=name end
        table.sort(list)
        return list
    end
    function g.row(name) return g.rows[name] end
    function g.spawn_points()
        local list={}
        for name,at in pairs(g.spots) do list[#list+1]={name=name,at=at} end
        table.sort(list,function(a,b) return a.name<b.name end)
        return list
    end
    function g.point(obj) return obj.name,obj.at end
    function g.bodies() return g.bodies_ end
    function g.settle(_,spot)
        g.settles=g.settles+1
        if g.no_ground then return nil,'no floor' end
        return {X=spot.X,Y=spot.Y,Z=spot.Z}
    end
    function g.create(chr,at,yaw,key,index) g.created[#g.created+1]={chr=chr,at=at,yaw=yaw,key=key,index=index} end
    return g
end
local function anchor(i,extra)
    local r={point='P'..i,id=ids[i],spawn_type=0,save_type=0,keep=false,events=0,achievements=0,tag=false,effects={},
        alias='WLA_M_Mutant_0'..i,chr=45010000+i,type=3,rank='Normal'}
    for k,v in pairs(extra or {}) do r[k]=v end
    return r
end
-- Anchors i at T0 + 2 m across each, a body standing at each.
local function world(n,tier)
    local rows,spots,bodies={},{},{}
    for i=1,n do
        rows['row'..i]=anchor(i)
        spots['P'..i]={X=T0,Y=(i-1)*200,Z=0}
        bodies[#bodies+1]={X=T0+300,Y=(i-1)*200,Z=50}
    end
    return game({tier=tier,rows=rows,spots=spots,bodies=bodies})
end
local clock=0
local function new() return Density.new({clock=function() return clock end,budget=1,first=1}) end
local function ticks(d,g,n) for _=1,n do clock=clock+0.25; d.tick(g) end end

-- Dawn: nothing read, nothing made. Off a coop save and while held the same.
local d,g=new(),world(1,1)
ticks(d,g,4)
assert(#g.created==0 and g.names_n==0 and select(2,d.state())=='dawn','Dawn: '..d.line())
g.tier_=nil
ticks(d,g,1)
assert(#g.created==0 and select(2,d.state())=='nosave')
g.tier_,g.why=6,'guest'
ticks(d,g,1)
assert(#g.created==0 and select(2,d.state())=='guest' and g.names_n==0)

-- Dusk, one living picked anchor: one extra on the first tick, of its character, with key 1 and index 4, 60 to 110 m
-- from EVE, 25 to 40 m from the anchor's point, facing it. Never a second one for that anchor in this zone reset.
d,g=new(),world(1,2)
ticks(d,g,1)
assert(#g.created==1,'made: '..d.line())
local c=g.created[1]
assert(c.chr==45010001 and c.key==0xE0000104 and c.index==4,string.format('chr %d key 0x%08X',c.chr,c.key))
assert(R.eve_band(c.at,g.eve_),'60 to 110 m from EVE')
local from=R.ground(c.at,g.spots.P1)
assert(from>=R.RING_MIN and from<=R.RING_MAX,'from the anchor: '..from)
local face=math.deg(math.atan(g.spots.P1.Y-c.at.Y,g.spots.P1.X-c.at.X))
assert(math.abs(face-c.yaw)<0.01,'faces the anchor')
ticks(d,g,8)
assert(#g.created==1 and d.line():find('made=1 '),d.line())

-- No standing character near the point: not alive, so none.
d,g=new(),world(1,6)
g.bodies_={{X=T0+1600,Y=0,Z=0}}
ticks(d,g,6)
assert(#g.created==0 and select(2,d.state())=='wait' and d.line():find('anchors=0/1 '),d.line())
-- EVE too near (50 m): none until she stands 60 m or more away.
g.bodies_={{X=T0,Y=0,Z=0}}
g.eve_={X=T0+1000,Y=0,Z=0}
ticks(d,g,6)
assert(#g.created==0,'EVE too near')
g.eve_={X=T0+7000,Y=0,Z=0}
ticks(d,g,1)
assert(#g.created==1,'then made: '..d.line())

-- A scripted row's point beside the anchor (within 50 m of every place): none, the ground never asked.
d,g=new(),world(1,6)
g.rows.zz={point='S',id=5,spawn_type=2,type=3}
g.spots.S={X=T0,Y=0,Z=0}
ticks(d,g,6)
assert(#g.created==0 and g.settles==0,'near a scripted point: '..d.line())
-- The same point holding a scripted row besides the anchor row: the point is scripted, no anchor.
d,g=new(),world(1,6)
g.rows.zz={point='P1',id=5,spawn_type=2,type=3}
ticks(d,g,6)
assert(#g.created==0 and d.line():find('anchors=0/0 '),d.line())

-- Caps on Dusk: 3 near EVE solo, 4 with two players (one a tick).
d,g=new(),world(6,2)
ticks(d,g,10)
assert(#g.created==3 and select(2,d.state())=='full','solo near cap: '..d.line())
d,g=new(),world(8,2)
g.players_=2
ticks(d,g,10)
assert(#g.created==4 and select(2,d.state())=='full','near cap of two players: '..d.line())
-- EVE walks away: the made ones are no longer near, so more come, up to the total of the zone reset.
local total=R.TOTAL_COOP[2]
R.TOTAL_COOP[2]=0 -- 6 for two players.
g.spots.P5,g.spots.P6={X=T0+60000,Y=0,Z=0},{X=T0+60000,Y=200,Z=0}
g.spots.P7,g.spots.P8={X=T0+60000,Y=400,Z=0},{X=T0+60000,Y=600,Z=0}
g.bodies_={{X=T0+60300,Y=0,Z=0},{X=T0+60300,Y=200,Z=0},{X=T0+60300,Y=400,Z=0},{X=T0+60300,Y=600,Z=0}}
g.eve_={X=T0+67000,Y=0,Z=0}
clock=clock+10 -- The next scan reads the moved points.
ticks(d,g,30)
assert(#g.created==6 and select(2,d.state())=='spent','total of two players: '..d.line())
R.TOTAL_COOP[2]=total
-- Dawn: nothing alone, extras as soon as a second player shares the mission.
d,g=new(),world(1,1)
g.rows.row1.id=(function() for id=1,1000 do if R.picked(id,1,2) then return id end end end)()
ticks(d,g,2)
assert(#g.created==0 and select(2,d.state())=='dawn','Dawn alone: '..d.line())
g.players_=2
ticks(d,g,2)
assert(#g.created==1,'Dawn with two players: '..d.line())

-- A zone reset: the made ones are forgotten and made again, with new keys.
d,g=new(),world(1,2)
ticks(d,g,2)
g.epoch_='Zone_A:1'
ticks(d,g,2)
assert(#g.created==2 and g.created[2].key==0xE0000204,string.format('again with 0x%08X',g.created[2].key or 0))
-- No zone for a moment (the world and SB's logic name different zones): it waits. The same zone reset after it makes
-- nothing again.
g.epoch_=nil
ticks(d,g,2)
assert(select(2,d.state())=='zone','no zone: '..d.line())
g.epoch_='Zone_A:1'
ticks(d,g,4)
assert(#g.created==2,'the same zone reset again: '..d.line())

-- The hub (a solo area) or no run between two plays of a mission: its load built the world anew, so the extras come
-- again, in the same zone reset too. Another hold keeps them.
for how,want in pairs({solo=2,nosave=2,photo=1,busy=1}) do
    d,g=new(),world(1,2)
    ticks(d,g,2)
    assert(#g.created==1,how)
    if how=='nosave' then g.tier_=nil else g.why=how end
    ticks(d,g,2)
    g.why,g.tier_=nil,2
    ticks(d,g,3)
    assert(#g.created==want,how..': '..#g.created..' made, '..d.line())
end

-- Ground refused: each place in reach is tried once, one a tick, not again in this zone reset.
d,g=new(),world(1,2)
g.no_ground=true
local reach=0
for k=0,R.PLACES-1 do reach=reach+(R.eve_band(R.place(g.spots.P1,ids[1],k),g.eve_) and 1 or 0) end
assert(reach>=2,'places in reach: '..reach)
ticks(d,g,1)
assert(g.settles==1 and select(2,d.state())=='ground','one a tick')
ticks(d,g,12)
assert(#g.created==0 and g.settles==reach and select(2,d.state())=='wait','each tried once: '..d.line())
-- The first place refused, the next one takes the extra.
d,g=new(),world(1,2)
g.no_ground=true
ticks(d,g,1)
g.no_ground=nil
ticks(d,g,3)
assert(#g.created==1 and g.settles==2,'the next place: '..d.line())

-- An unreadable row: its point is scripted.
d,g=new(),world(1,6)
g.row=function() error('no row') end
ticks(d,g,4)
assert(#g.created==0 and d.line():find('anchors=0/0 '),d.line())
-- A scan half read when the world goes (a hold, no EVE, no zone, the switch off): its objects are never read again, in
-- the same area with the same reset count too. The scan starts over.
for _,how in ipairs({'hold','load','zone','off'}) do
    local t,now_world,old=0,1,0
    local slow=Density.new({clock=function() t=t+0.0015; return t end,budget=0.002,first=1})
    local w=world(1,2)
    w.spawn_points=function()
        local list={}
        for i=1,40 do list[i]={world=now_world} end
        return list
    end
    w.point=function(obj) if obj.world~=now_world then old=old+1 end return 'P1',w.spots.P1 end
    for _=1,5 do slow.tick(w); t=t+0.25 end
    assert(select(2,slow.state())=='scan',how..' starts in a half read scan: '..slow.line())
    local eve=w.eve_
    if how=='hold' then w.why='cutscene' elseif how=='load' then w.eve_=nil elseif how=='zone' then w.epoch_=nil
    else slow.set(false) end
    slow.tick(w)
    now_world,w.why,w.eve_,w.epoch_=2,nil,eve,'Zone_A:0'
    slow.set(true)
    for _=1,60 do slow.tick(w); t=t+0.25 end
    assert(old==0,how..': '..old..' reads of a world that went')
    assert(#w.created==1,how..': the new scan makes the extra: '..slow.line())
end
print('fight.density density_test ok')
