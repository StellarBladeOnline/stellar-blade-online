-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/gunmode/standin.lua: the drone that floats beside EVE in the game's aim, over a fake actor helper.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local made,asked,broken,moves={},nil,false,{}
package.loaded['core.actors']={
    spawn=function(_,at,turn,look)
        asked=look.path
        if broken then error('no mesh',0) end
        local a={life=0,SetLifeSpan=function(o,t) o.life=o.life+1; assert(t>=5) end}
        local c={LightingChannels={},at=at,yaw=turn.Yaw,hidden=false}
        function c.SetWorldScale3D(_,v) c.scale=v end
        function c.SetLightingChannels(_,x,y,z) c.channels={x,y,z} end
        function c.SetRenderCustomDepth(_,v) c.depth=v end
        function c.SetCustomDepthStencilValue(_,v) c.stencil=v end
        function c.SetHiddenInGame(_,v) c.hidden=v end
        function c.K2_SetWorldLocationAndRotation(_,p,r) c.at,c.yaw=p,r.Yaw; moves[#moves+1]=p end
        made[#made+1]={actor=a,path='p',mesh=c}
        return made[#made]
    end,
    apply=function(d,c) d.clip=c.asset; assert(c.loop==true) end,
    same=function(a) return not a.dead and a or nil end,
    remove=function(d) d.actor.dead=true end}
local Standin=require('fight.gunmode.standin')
local function near(a,b,e) return math.abs(a.X-b.X)<e and math.abs(a.Y-b.Y)<e and math.abs(a.Z-b.Z)<e end

-- Its place turns with the camera: 75 to the left of where it looks, 10 ahead, 55 up.
assert(near(Standin.place({X=0,Y=0,Z=0},0,{-75,10,55}),{X=10,Y=-75,Z=55},0.01))
assert(near(Standin.place({X=100,Y=0,Z=0},90,{-75,10,55}),{X=175,Y=10,Z=55},0.01))
-- The same path at 30 and 120 frames a second, the short way round.
local a,b={X=0,Y=0,Z=0},{X=0,Y=0,Z=0}
for _=1,30 do a=Standin.step(a,{X=100,Y=0,Z=0},1/30,5) end
for _=1,120 do b=Standin.step(b,{X=100,Y=0,Z=0},1/120,5) end
assert(near(a,b,0.01) and a.X>99)
assert(math.abs(Standin.turn(170,-170,10,5)-190)<0.01)

local logs={}
local eve={K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end,GetWorld=function() return {} end}
local function new()
    made,moves,logs={},{},{}
    local home={X=-120,Y=-60,Z=70}
    local mesh={SkeletalMesh='Skin1',bRenderCustomDepth=true,CustomDepthStencilValue=12,RelativeRotation={Yaw=-90},
        LightingChannels={bChannel0=false,bChannel1=true,bChannel2=false,bChannel3=true}}
    function mesh.K2_GetComponentLocation() return home end
    function mesh.K2_GetComponentRotation() return {Yaw=-90} end
    function mesh.K2_GetComponentScale() return {X=1,Y=1,Z=1} end
    local g={path=function(o) return o end,pawn=function() return eve end,log=function(m) logs[#logs+1]=m end}
    local s=Standin.new(g,{drone_at={-75,10,55},drone_rate=5,drone_back=0.6})
    local clock=0
    local function run(n,docked,gone)
        local r
        for _=1,n do clock=clock+1/60; r=s.frame({Mesh=mesh},eve,docked,gone==true,0,clock) end
        return r
    end
    return s,run,mesh,home
end

-- Out of the aim: nothing is made, hers shows. In the aim: one drone that starts where hers was, drawn as hers, and
-- floats to its place. After the aim it goes back to hers, which shows again only then.
do
    local s,run,_,home=new()
    assert(run(30,false)==false and #made==0)
    assert(run(1,true)==true and #made==1 and asked=='Skin1')
    local c=made[1].mesh
    assert(near(moves[1],home,12),'from her drone, no jump')
    assert(c.stencil==12 and c.depth==true and c.channels[1]==false and c.channels[2]==true
        and c.LightingChannels.bChannel3==true and made[1].clip==Standin.CLIP)
    assert(run(180,true)==true and near(c.at,{X=10,Y=-75,Z=55},0.5) and c.hidden==false)
    assert(made[1].actor.life>=3,'its life span is given again')
    assert(run(1,false)==true and c.hidden==false,'on its way back: hers still hidden')
    assert(run(40,false)==false and c.hidden==true,'back: hers shows')
    assert(near(c.at,home,15))
    run(60,false); run(1,true)
    assert(#made==1 and c.hidden==false,'the next aim uses the same one')
    s.stop(); assert(made[1].actor.dead and not s.shown,'the rifle away')
end
-- SB hides the drone: none floats. A new skin: a new one. Its life ran out while hidden: a new one.
do
    local _,run,mesh=new()
    run(5,false); run(5,true); run(1,true,true)
    assert(made[1].mesh.hidden==true,'hidden with hers')
    run(1,false); mesh.SkeletalMesh='Skin2'; run(1,true)
    assert(#made==2 and made[1].actor.dead and asked=='Skin2')
    run(60,false); made[2].actor.dead=true; run(2,true)
    assert(#made==3)
end
-- It goes while it shows (a new map): no write to it, hers stays hidden, a new one next.
do
    local _,run=new()
    run(5,false); run(5,true); made[1].actor.dead=true
    local n=#moves
    assert(run(1,true)==true and #moves==n)
    run(1,true); assert(#made==2)
end
-- It cannot be made: said once, hers hides in the aim as before.
do
    local _,run=new()
    broken=true
    run(2,false); assert(run(30,true)==true and run(2,false)==false and run(5,true)==true)
    assert(#made==0 and #logs==1 and logs[1]:find('no mesh',1,true),#logs)
    broken=false
end
-- A read that raises: it goes, said once, hers hides in the aim and shows after it.
do
    local s,run,mesh=new()
    run(2,false); run(2,true); mesh.RelativeRotation=nil
    assert(run(1,true)==true and made[1].actor.dead)
    assert(run(5,true)==true and run(3,false)==false and #logs==1 and #made==1)
    mesh.RelativeRotation={Yaw=-90}; s.stop(); run(2,false); run(2,true)
    assert(#made==2,'the next rifle out')
end
print('standin_test ok')
