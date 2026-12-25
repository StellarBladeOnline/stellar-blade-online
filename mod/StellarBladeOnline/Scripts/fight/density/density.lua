-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Enemy density: from Dusk on, more enemies in a memory mission, each one an extra of a living enemy's kind made near
-- that enemy's spawn point with SB's create request (docs/fight/density.md). This file decides; the game side
-- (fight/density/wiring.lua) reads the game and makes the call. Each tick (250 ms) it does at most one of: a share of
-- the EventSpawnTable index, a share of the spawn point scan, one place settled and one create call. Its reading work
-- stops after o.budget seconds a tick (os.clock).
--
-- g, the game side, at each tick: hold() why nothing runs (a word) or nil; tier() 1-6 or nil; coop() whether a guest
-- shares this game's world; epoch() the world, the zone and its reset count as one word, or nil with no zone now;
-- eve() her place or nil; names() the EventSpawnTable row names; row(name) its plain values (rules.lua's R.kind), with
-- point= its SpawnPointName and id= its Id; spawn_points() the spawn point objects of her world;
-- point(object, eve) its name and place, or nil past SCAN_CM;
-- bodies(eve) the places of the standing characters but EVE; settle(p0, spot) a place on the navmesh or nil and why;
-- create(chr, at, yaw, key, index) SB's create request.
local R=require('fight.density.rules')
local Density={}
Density.SCAN_CM=25000 -- Spawn points within 250 m of EVE count (an extra stands up to 150 m from her anchor's point).
Density.SCAN_S=5      -- Seconds between two spawn point scans.
Density.BODIES_S=1    -- Seconds between two reads of the standing characters.

function Density.new(o)
    local clock,log,budget=o.clock or os.clock,o.log or function() end,o.budget or 0.002
    local self={}
    local on=true
    local names,at,index=nil,1,{} -- The row index: point name to {kind, id, chr, alias}; at: the next row.
    local scan,points=nil,nil -- The scan under way ({list, i, found}); the last one done.
    local next_scan,next_bodies=-math.huge,-math.huge
    local epoch=nil
    -- This zone reset's extras by point name, anchors seen alive, places tried by name..k.
    local made,made_n,alive,tried={},0,{},{}
    local n=o.first or 1 -- The next key's number.
    local said={state='off',why='start',tier=0}
    local function hold(state,why,tier)
        said={state=state,why=why,tier=tier or said.tier}
        -- The world may go meanwhile: a scan half read names its objects, so a new one starts after it.
        if state~='on' or why=='zone' then scan=nil end
    end
    -- The extras went with the world she left: the next tick that runs makes them anew, in the same zone reset too.
    local function forget(why)
        if epoch then log(string.format('%s: %d extras made in %s forgotten',why,made_n,epoch)) end
        epoch=nil
    end
    function self.set(v) on=v==true end
    function self.on() return on end
    -- Index rows until the budget is gone: true once every row is in.
    local function index_rows(g,until_)
        if not names then
            local t=clock()
            names=g.names()
            log(string.format('index: %d EventSpawnTable rows, their names read in %.1f ms',#names,(clock()-t)*1000))
        end
        while at<=#names and clock()<until_ do
            local name=names[at]
            at=at+1
            local ok,row=pcall(g.row,name)
            if not ok or type(row)~='table' then row={unread=true} end
            if row.point and row.point~='None' then
                local kind,was=R.kind(row),index[row.point]
                if not was then
                    index[row.point]={kind=kind,id=row.id,chr=row.chr,alias=row.alias}
                else
                    local k=R.stronger(was.kind,kind)
                    if k~=was.kind then index[row.point]={kind=k,id=row.id,chr=row.chr,alias=row.alias} end
                end
            end
        end
        return at>#names
    end
    -- Scan spawn points until the budget is gone: the loaded ones of the index within SCAN_CM of EVE.
    local function scan_points(g,eve,now,until_)
        if not scan then
            if now<next_scan then return end
            next_scan=now+Density.SCAN_S
            scan={list=g.spawn_points(eve) or {},i=1,found={}}
        end
        while scan.i<=#scan.list and clock()<until_ do
            local obj=scan.list[scan.i]
            scan.i=scan.i+1
            local ok,name,place=pcall(g.point,obj,eve)
            local e=ok and name and index[name]
            if e and place then
                scan.found[#scan.found+1]={name=name,at=place,kind=e.kind,id=e.id,chr=e.chr,alias=e.alias}
            end
        end
        if scan.i>#scan.list then points,scan=scan.found,nil end
    end
    -- One tick. Returns the create it made ({chr, at, yaw, key, index, name}) or nil.
    function self.tick(g)
        if not on then return hold('off','word') end
        local tier=g.tier()
        if not tier then forget('nosave') return hold('held','nosave',0) end
        if tier<2 then return hold('held','dawn',tier) end
        local why=g.hold()
        if why=='solo' then forget(why) end
        if why then return hold('held',why,tier) end
        local eve=g.eve()
        if not eve then return hold('held','load',tier) end
        local now=clock()
        local until_=now+budget
        if not index_rows(g,until_) then return hold('on','index',tier) end
        local e=g.epoch()
        -- No zone now (the world and SB's logic name different zones): wait, so that its return makes nothing again.
        if not e then return hold('on','zone',tier) end
        if e~=epoch then
            if epoch then log(string.format('zone reset %s: %d extras made in %s forgotten',e,made_n,epoch)) end
            epoch,made,made_n,alive,tried,points,scan,next_scan,next_bodies=e,{},0,{},{},nil,nil,-math.huge,-math.huge
        end
        scan_points(g,eve,now,until_)
        if not points then return hold('on','scan',tier) end
        if now>=next_bodies then
            next_bodies=now+Density.BODIES_S
            local bodies=g.bodies(eve) or {}
            for _,p in ipairs(points) do
                if p.kind=='anchor' and not alive[p.name] then
                    for _,b in ipairs(bodies) do
                        if R.ground(b,p.at)<=R.ALIVE and math.abs(b.Z-p.at.Z)<=R.ALIVE then
                            alive[p.name]=true
                            break
                        end
                    end
                end
            end
        end
        local coop=g.coop()==true
        local total=(coop and R.TOTAL_COOP or R.TOTAL)[tier]
        local cap=(coop and R.NEAR_COOP or R.NEAR)[tier]
        if made_n>=total then return hold('on','spent',tier) end
        local near=0
        for _,m in pairs(made) do near=near+(R.ground(m,eve)<=R.NEAR_CM and 1 or 0) end
        if near>=cap then return hold('on','full',tier) end
        if n>R.MAX_N then return hold('on','keys',tier) end
        for _,p in ipairs(points) do
            if p.kind=='anchor' and alive[p.name] and not made[p.name] and R.picked(p.id,tier) then
                for k=0,R.PLACES-1 do
                    local raw=R.place(p.at,p.id,k)
                    local spot=p.name..':'..k
                    if not tried[spot] and R.eve_band(raw,eve) and not R.refused(raw,p,points,made) then
                        tried[spot]=true
                        local place,no=g.settle(p.at,raw)
                        no=no or (not R.eve_band(place,eve) and 'eve') or R.refused(place,p,points,made)
                        if no then
                            log(string.format('%s: no extra (%s)',p.name,no))
                            return hold('on','ground',tier)
                        end
                        local key,slot=R.key(n)
                        n=n+1
                        local yaw=math.deg(math.atan(p.at.Y-place.Y,p.at.X-place.X))
                        g.create(p.chr,place,yaw,key,slot)
                        made[p.name],made_n=place,made_n+1
                        log(string.format('made 0x%08X: %s (%d) at %.0f,%.0f,%.0f, %.0f m from EVE, %.0f m from %s; '
                            ..'%d made in this zone reset, %d near',key,p.alias,p.chr,place.X,place.Y,place.Z,
                            R.ground(place,eve)/100,R.ground(place,p.at)/100,p.name,made_n,near+1))
                        hold('on','made',tier)
                        return {chr=p.chr,at=place,yaw=yaw,key=key,index=slot,name=p.name}
                    end
                end
            end
        end
        return hold('on','wait',tier)
    end
    -- The status line (sbo density).
    function self.line()
        local anchors,seen=0,0
        for _,p in ipairs(points or {}) do
            if p.kind=='anchor' then anchors=anchors+1; seen=seen+(alive[p.name] and 1 or 0) end
        end
        return string.format('density=%s why=%s tier=%d rows=%d/%s points=%d anchors=%d/%d made=%d next=0x%08X',
            said.state,said.why,said.tier,at-1,names and tostring(#names) or '?',points and #points or 0,seen,anchors,
            made_n,R.BASE|math.min(n,R.MAX_N)<<8|R.SLOT)
    end
    function self.state() return said.state,said.why end
    return self
end
return Density
