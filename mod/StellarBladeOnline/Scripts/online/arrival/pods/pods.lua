-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/pods/pods.lua: the arrival pods while they fall (fall.lua's path): four of SB's drop pods, closed and
-- burnt, each with SB's fire trail, then the hit on the ground. The own pod is a second, open one that takes the place
-- of the closed one. Only this player sees them. No collision (core/actors.lua).
-- Everything is there before the first pod moves. The assets load off the game thread (load.lua). Then each pass makes
-- one actor, hidden, with its effects asleep. So the fall itself loads and makes nothing: it moves, shows and wakes.
-- The wiring has the assets kept (core/keep.lua) from the start of the game, because a load asked for at the arrival
-- waits behind the map's. While the pods are only made ready, one that is late is asked for again until LATE. After
-- that, or in a fall that is asked for already, an effect is left out and without a mesh nothing falls. Each is said
-- once.
-- After the fall the pods stand until clear(), which the wiring calls once stand.lua's stand in their place. The paths
-- of the actors stay in the store, so the next Lua load removes the ones this one left (Pods.sweeper).
local Fall=require('online.arrival.pods.fall')
local function named(path) return path..'.'..path:match('[^/]+$') end
local MESH,FX='/Game/Art/Character/ETC/Droppod/','/Game/Art/FX/Enviroment/Beach/OrbitDrop/'
-- Read from the game's pakchunk0 of build 26123051 (retoc, UAssetGUI). The two meshes are burnt (MI_Droppod_Damage_01
-- and _02). The trail hangs on the pod's top as SB's own BP_FarDropPod has it: 526 cm up, turned by 90 degrees. Its
-- fixed bounds reach 50 m along its +X. All its emitters and those of the fire are in local space, so they fly with
-- the pod at any speed.
-- LATE: s from prepare() on. The movie needs the pods FALL s after its start (movie/movie.lua), so the rest is enough
-- to make them.
local Pods={LATE=30,CLOSED=named(MESH..'DropPod_Static'),OPEN=named(MESH..'DropPod_Open_Static'),
    FX={ -- z: cm over the pod's origin. hit: it starts at the landing. The others end there.
        {path=named(FX..'NS_A_Dropshuttle_Thruster_Far'),z=526,pitch=90},
        {path=named(FX..'NS_A_PodonFire'),z=24,pitch=0},
        {path=named(FX..'NS_A_PodCollision'),z=24,pitch=0,hit=true},
    }}
-- Every asset of the pods.
function Pods.paths()
    local paths={Pods.CLOSED,Pods.OPEN}
    for _,f in ipairs(Pods.FX) do paths[#paths+1]=f.path end
    return paths
end
-- The actors in the order they are made.
local MAKE={}
for _,p in ipairs(Fall.PODS) do
    MAKE[#MAKE+1]={pod=p,path=Pods.CLOSED}
    if p.opens then MAKE[#MAKE+1]={pod=p,path=Pods.OPEN,open=true} end
end
-- What a store holds for the pods in list, each {path= its actor's, open=}: the paths, an open one's after a '*'.
function Pods.entries(list)
    local out={}
    for _,p in ipairs(list) do out[#out+1]=(p.open and '*' or '')..p.path end
    return table.concat(out,' ')
end
-- o: stores, actors (core/actors.lua), player (core/player.lua). Gives a step() a pass: it takes one pod away that an
-- earlier Lua load left in the stores, once EVE is there. True once none is left. Before that no pod may be made or
-- stored. One a pass, because a path that is not in memory costs a walk of 4 to 35 ms (core/unreal.lua). After the
-- game was closed with the pods up none of the paths is.
function Pods.sweeper(o)
    local left=nil
    return function()
        if not left then
            left={}
            for _,store in ipairs(o.stores) do
                for open,path in (store.load() or ''):gmatch('(%*?)([^%s*]+)') do
                    left[#left+1]={path=path,mesh=open=='*' and Pods.OPEN or Pods.CLOSED}
                end
            end
        end
        if #left==0 then return true end
        if not o.player.her() then return false end
        local x=table.remove(left,1)
        o.actors.sweep(x.path,x.mesh)
        if #left==0 then for _,store in ipairs(o.stores) do store.clear() end end
        return false
    end
end
-- o: actors (core/actors.lua), player (core/player.lua), unreal (core/unreal.lua), load (load.lua's: load(path)),
-- store (core/link.lua's), log(m), now() in s.
function Pods.new(o)
    local self={}
    local U,actors=o.unreal,o.actors
    local got,missing={},{} -- The assets by path; the effects that are not on this PC.
    local made={} -- By MAKE's index: {d= core/actors.lua's spawn, fx= its effects, down=, shown=}.
    local wanted,playing,began=false,false,nil
    local since=0 -- When prepare() first asked.
    local said={}
    local function once(m)
        if not said[m] then o.log('pods: '..m) end
        said[m]=true
    end
    local function here(m) return actors.same(m.d.actor,m.d.path)~=nil end
    function self.clear()
        for _,m in pairs(made) do pcall(actors.remove,m.d) end -- Never a call on an actor that is gone.
        if #made>0 then o.store.clear() end
        made,got,wanted,playing,began={},{},false,false,nil
    end
    -- After an error (said once) the pods are gone.
    local function guard(f)
        local ok,why=pcall(f)
        if ok then return end
        once(tostring(why))
        self.clear()
    end
    -- True once every asset is in memory or known to be missing.
    local function load()
        local all=true
        local function ask(path,need)
            if missing[path] then return end
            local a=o.load(path)
            if a==nil and not playing and o.now()-since<Pods.LATE then
                once(path:match('[^.]+$')..' is late, asked for again')
                a=false
            end
            if a==nil then
                if need then error(path:match('[^.]+$')..' did not load, no pod falls',0) end
                once(path:match('[^.]+$')..' did not load, the pods fall without it')
                missing[path]=true
            elseif a then got[path]=a
            else all=false end
        end
        ask(Pods.CLOSED,true)
        ask(Pods.OPEN,true)
        for _,f in ipairs(Pods.FX) do ask(f.path) end
        return all
    end
    -- One actor, hidden, its effects asleep. An effect on its component holds its asset.
    local function make(eve,want)
        local at,turn=Fall.at(want.pod,want.open and math.huge or 0)
        local d=actors.spawn(eve:GetWorld(),at,turn,{path=want.path,static=true})
        local m={d=d,fx={}}
        made[#made+1]=m
        local list={}
        for i,x in ipairs(made) do list[i]={path=x.d.path,open=MAKE[i].open} end
        o.store.save(Pods.entries(list))
        d.mesh:SetVisibility(false,false)
        if want.open then return end
        local library=U.find('/Script/Niagara.Default__NiagaraFunctionLibrary')
        for _,f in ipairs(Pods.FX) do
            if got[f.path] then -- KeepRelative, no auto destroy, not active, no pool, no pre-cull.
                local c=U.valid(library:SpawnSystemAttached(got[f.path],d.mesh,FName('None'),{X=0,Y=0,Z=f.z},
                    {Pitch=f.pitch,Yaw=0,Roll=0},0,false,false,0,false))
                if c then m.fx[#m.fx+1]={c=c,hit=f.hit}
                else once(f.path:match('[^.]+$')..' could not be started') end
            end
        end
    end
    local function build()
        local eve=o.player.her()
        if not eve then return end
        for _,m in ipairs(made) do if not here(m) then return self.clear() end end -- The map went with them.
        if #made==#MAKE or not load() then return end
        make(eve,MAKE[#made+1])
    end
    -- The pods made ready, hidden, for a later play().
    function self.prepare()
        if not wanted then since=o.now() end
        wanted=true
    end
    function self.ready() return #made==#MAKE end
    local function start()
        if not playing or began or not self.ready() then return end
        began=o.now()
        o.log('pods: they fall')
    end
    -- The fall from its start: now when they are ready, else as soon as they are.
    function self.play()
        if began then self.clear() end -- Again: made anew, the effects of the last fall may still run.
        wanted,playing=true,true
        start()
    end
    function self.is_on() return wanted end
    -- Every landing had its rest: the pods only stand now.
    function self.over() return began~=nil and o.now()-began>=Fall.OVER end
    local function wake(m,hit)
        for _,f in ipairs(m.fx) do
            local c=U.valid(f.c)
            if c and f.hit==hit then c:Activate(true) elseif c and hit then c:Deactivate() end
        end
    end
    local function step()
        local t=o.now()-began
        for i,want in ipairs(MAKE) do
            local m,pod=made[i],want.pod
            if not m.down and t>=pod.start then
                if not here(m) then return self.clear() end
                if want.open then
                    if t>=pod.start+Fall.TIME+Fall.OPEN then
                        m.down=true
                        m.d.mesh:SetVisibility(true,false)
                        made[i-1].d.mesh:SetVisibility(false,false) -- The closed one. Its hit goes on.
                    end
                else
                    local at,turn,down=Fall.at(pod,t)
                    m.d.mesh:K2_SetWorldLocationAndRotation(at,turn,false,{},true)
                    if not m.shown then
                        m.shown=true
                        m.d.mesh:SetVisibility(true,false)
                        wake(m)
                    end
                    if down then
                        m.down=true
                        wake(m,true)
                    end
                end
            end
        end
    end
    -- Each frame while they fall.
    function self.frame() if began and not self.over() then guard(step) end end
    -- Every 250 ms, once Pods.sweeper's step is done.
    function self.tick()
        if not wanted then return end
        guard(build)
        start()
    end
    return self
end
return Pods
