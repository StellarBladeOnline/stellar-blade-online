-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/space.lua: Earth and the stars around it for the arrival's movie, 60 km beside SBO Xion. Only
-- this player sees them. No collision (core/actors.lua). The cameras and the pods there stand in Fall.over's frame
-- (pods/fall.lua).
-- Their assets load off the game thread (pods/load.lua). Then each pass makes one, hidden, until show(). The game stalls
-- for 1.3 s when it first draws Earth: movie.lua lets that happen under its black.
-- The actors' paths stay in the store, so the next Lua load removes the ones this one left (Pods.sweeper).
local PLANET='/Game/Art/BG/Actor/Terrain/Planet_001/'
local function named(path) return path..'.'..path:match('[^/]+$') end
-- mark: the sign before the actor's path in the store. Seen in the game on 22 December 2026. Earth's materials
-- MI_Planet_Ending_002 and _008 cost 220 ms a frame: never those.
local Space={AT={X=6000000,Y=0,Z=6000000},PARTS={
    {mark='+',mesh=named(PLANET..'Meshes/SM_PlanetUVSphere_LOW'),scale=10000,
        material=named(PLANET..'Materials/Planet_Terran/Materials_PureShader/M_PlanetTerran'),
        numbers={Sea_Level=0.5,Texture_Tiles=4}},
    {mark='~',mesh=named('/Engine/EngineSky/SM_SkySphere'),scale=500,
        material=named(PLANET..'Environment_Assets/001_A_MI')},
}}
Space.MARKS={}
for _,p in ipairs(Space.PARTS) do Space.MARKS[p.mark]=p.mesh end
-- Every asset of them.
function Space.paths()
    local paths={}
    for _,p in ipairs(Space.PARTS) do paths[#paths+1],paths[#paths+2]=p.mesh,p.material end
    return paths
end
-- o: actors (core/actors.lua), player (core/player.lua), unreal (core/unreal.lua), load (pods/load.lua's: load(path)),
-- store (core/link.lua's), log(m).
function Space.new(o)
    local self={}
    local made,wanted,shown={},false,false -- made: core/actors.lua's spawns, by PARTS' index.
    local said={}
    local function once(m)
        if not said[m] then o.log('space: '..m) end
        said[m]=true
    end
    function self.clear()
        for _,d in ipairs(made) do pcall(o.actors.remove,d) end -- Never a call on an actor that is gone.
        if #made>0 then o.store.clear() end
        made,wanted,shown={},false,false
    end
    local function make(eve,p,material)
        local d=o.actors.spawn(eve:GetWorld(),Space.AT,{Pitch=0,Yaw=0,Roll=0},{path=p.mesh,static=true})
        made[#made+1]=d
        local list={}
        for i,x in ipairs(made) do list[i]=Space.PARTS[i].mark..x.path end
        o.store.save(table.concat(list,' '))
        d.mesh:SetVisibility(shown,false)
        d.mesh:SetRelativeScale3D({X=p.scale,Y=p.scale,Z=p.scale})
        if not p.numbers then d.mesh:SetCastShadow(false)
        else
            material=assert(o.unreal.valid(d.mesh:CreateDynamicMaterialInstance(0,material,FName('None'))),
                'no dynamic material instance')
            for name,v in pairs(p.numbers) do material:SetScalarParameterValue(FName(name),v) end
        end
        for slot=0,d.mesh:GetNumMaterials()-1 do d.mesh:SetMaterial(slot,material) end
    end
    local function build()
        for _,d in ipairs(made) do if not o.actors.same(d.actor,d.path) then return self.clear() end end -- Its map went.
        local eve,p=o.player.her(),Space.PARTS[#made+1]
        if not (eve and p) then return end
        local function get(path)
            local a=o.load(path)
            if a==nil then once(path:match('[^.]+$')..' is late or missing on this PC, asked for again') end
            return a
        end
        local mesh,material=get(p.mesh),get(p.material)
        if mesh and material then make(eve,p,material) end
    end
    -- Both made ready, hidden, for show().
    function self.prepare() wanted=true end
    function self.is_on() return wanted end
    function self.ready() return #made==#Space.PARTS end
    function self.show()
        shown=true
        for _,d in ipairs(made) do if o.actors.same(d.actor,d.path) then d.mesh:SetVisibility(true,false) end end
    end
    -- Every 250 ms, once Pods.sweeper's step is done.
    function self.tick()
        if not wanted then return end
        local ok,why=pcall(build)
        if ok then return end
        once(tostring(why))
        self.clear()
    end
    return self
end
return Space
