-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/pods/crater.lua: what a pod does to the gate road where it hits: plates of rock pushed up around it,
-- blocks and stones thrown out, the ground burnt with embers in it. The stones are two rocks of SB with the
-- materials the gate road's own rocks have (read from that map in the game, build 26123051). So they look like pieces
-- of it.
-- All of it hangs on the pod's actor and goes with it. Its places are the world's own, so it stays while the pod still
-- falls. It has no collision, as the pods have none. pods.lua shows it at the hit, stand.lua's pods have it from the start.
local Fall=require('online.arrival.pods.fall')
local function named(path) return path..'.'..path:match('[^/]+$') end
local ROCK='/Game/Art/BG/Actor/Nature/'
local Crater={PASS=9, -- Pieces a pass, so the making stalls nothing.
    TINT={R=1.3,G=1.12,B=0.92,A=1}, -- The rocks' colour: as warm as the road's sand (compared in the game).
    BURN=named('/Game/Art/FX/MA/Decal/MI_SootDecal_01_1'),
    HOT=named('/Game/Art/FX/MA/Decal/MI_SootDecal_01_3'), -- Glowing: the fall's, until cool().
    ROCKS={slab={mesh=named(ROCK..'Rock_Nordic/001_K_SM'),look=named(ROCK..'Rock_Canyon/010_A_MI')},
        block={mesh=named(ROCK..'Rock_Nordic/001_H_SM'),look=named(ROCK..'Rock_Canyon/008_A_MI')}}}
-- A rock and its scale.
local FLAT,LONG={'slab',0.42,0.62,0.3},{'slab',0.36,0.8,0.26}
local BLOCK,WEDGE,STONE={'block',0.8,0.9,0.5},{'block',0.65,1.05,0.34},{'block',0.6,0.9,0.6}
-- From the pod outwards: how many, cm from it, cm over the ground, their pitch, scale and first angle, how far the
-- distance varies, half the gap before the own pod's open side in degrees, and the rocks in turn.
local RINGS={
    {n=9,far=140,up=14,pitch=50,size=1,from=0,vary=1,gap=38,FLAT,WEDGE,LONG},
    {n=10,far=215,up=0,pitch=32,size=0.95,from=18,vary=1.2,gap=36,LONG,BLOCK,FLAT,WEDGE},
    {n=9,far=310,up=-4,pitch=14,size=0.62,from=5,vary=2.5,gap=26,BLOCK,WEDGE,FLAT},
    {n=14,far=430,up=-2,pitch=0,size=0.24,from=8,vary=4,gap=8,BLOCK,STONE,WEDGE},
}
-- The pieces of pod i of Fall.PODS, the same at each call: {rock=, at=, turn=, scale=}, last the burn
-- {burn=true, at=, turn=, size=}.
function Crater.pieces(i)
    local pod,out=Fall.PODS[i],{}
    local x,y,z=pod.at.X,pod.at.Y,pod.at.Z+Fall.GROUND
    for _,r in ipairs(RINGS) do
        for k=1,r.n do
            local a=(k-1)*360/r.n+r.from+(k*37+i*13)%23-11
            if not (pod.opens and math.abs((a-(pod.yaw+90)+180)%360-180)<r.gap) then
                local rock=r[(k+i)%#r+1]
                local far=r.far*(1+((k*53+i*7)%21-10)/100*r.vary)
                local size=r.size*(1+((k*31+i)%50-25)/100)
                out[#out+1]={rock=rock[1],at={X=x+far*math.cos(math.rad(a)),Y=y+far*math.sin(math.rad(a)),Z=z+r.up},
                    turn={Pitch=r.pitch+(k*29+i*5)%21-10,Yaw=a+(k*17+i)%25-12+(rock==LONG and 180 or 0),
                        Roll=(k*41+i*3)%37-18},
                    scale={X=size*rock[2],Y=size*rock[3],Z=size*rock[4]}}
            end
        end
    end
    out[#out+1]={burn=true,at={X=x,Y=y,Z=z+20},turn={Pitch=-90,Yaw=i*50,Roll=0},size={X=55,Y=420,Z=420}}
    return out
end
-- Every asset of the craters.
function Crater.paths()
    local paths={Crater.BURN,Crater.HOT}
    for _,r in pairs(Crater.ROCKS) do paths[#paths+1]=r.mesh paths[#paths+1]=r.look end
    return paths
end
-- o: actors (core/actors.lua), unreal (core/unreal.lua), load (load.lua's: load(path)), d (core/actors.lua's spawn of
-- the pod), i (its number in Fall.PODS), hidden (the fall's, until show), log(m).
-- build() makes PASS pieces a call, true once all are there or
-- one of the assets is not on this PC (said by log). show(on) shows or hides them. cool() ends the glow.
function Crater.new(o)
    local self={}
    local pieces,made,done=Crater.pieces(o.i),{},false
    local burn,cold=nil,nil -- The burnt ground and its look without the glow.
    local tinted={} -- By rock: its material in TINT. The pieces that wear it hold it.
    local U=o.unreal
    local function place(c,p) -- In the world's own coordinates, whatever the pod does.
        c:SetAbsolute(true,true,true)
        c:K2_SetWorldLocationAndRotation(p.at,p.turn,false,{},true)
    end
    local function make(p,got)
        if not p.burn then
            local rock=Crater.ROCKS[p.rock]
            local c=o.actors.attach(o.d.actor,nil,{path=rock.mesh,static=true}).mesh
            made[#made+1]=c
            local look=U.valid(tinted[p.rock])
            if look then c:SetMaterial(0,look)
            else
                look=assert(U.valid(c:CreateDynamicMaterialInstance(0,got[rock.look],FName('None'))),'no material')
                look:SetVectorParameterValue(FName('Basecolor_Tint'),Crater.TINT)
                tinted[p.rock]=look
            end
            place(c,p)
            c:SetWorldScale3D(p.scale)
            return c
        end
        local math_=U.find('/Script/Engine.Default__KismetMathLibrary')
        local c=assert(U.valid(o.d.actor:AddComponentByClass(U.find('/Script/Engine.DecalComponent'),false,
            math_:MakeTransform({X=0,Y=0,Z=0},{Pitch=0,Yaw=0,Roll=0},{X=1,Y=1,Z=1}),false)),'no decal')
        made[#made+1]=c
        c.DecalSize=p.size
        place(c,p)
        c:SetDecalMaterial(got[o.hidden and Crater.HOT or Crater.BURN])
        burn,cold=c,got[Crater.BURN]
        return c
    end
    function self.build()
        if done then return true end
        local got={}
        for _,path in ipairs(Crater.paths()) do
            local a=o.load(path)
            if a==nil then
                done=true
                o.log(path:match('[^.]+$')..' did not load, no crater')
                return true
            end
            got[path]=a
            if not a then return false end
        end
        for _=1,Crater.PASS do
            local c=make(pieces[#made+1],got)
            if o.hidden then c:SetVisibility(false,false) end
            if #made==#pieces then done=true return true end
        end
        return false
    end
    -- The glow gone: it looks as the standing pods' craters do, which take its place.
    function self.cool() if burn then burn:SetDecalMaterial(cold) end end
    function self.show(on) for _,c in ipairs(made) do c:SetVisibility(on,false) end end
    return self
end
return Crater
