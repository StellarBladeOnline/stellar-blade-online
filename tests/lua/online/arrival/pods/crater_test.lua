-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/pods/crater.lua with fake actors: the pieces of the four craters (the same at each call, nothing in the
-- open pod's way, half in the ground), some a pass, one tinted material a rock, the burn, hidden until show, an asset
-- that is late or missing.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Fall=require('online.arrival.pods.fall')
local Crater=require('online.arrival.pods.crater')
FName=function(s) return s end
for i,pod in ipairs(Fall.PODS) do
    local list,again=Crater.pieces(i),Crater.pieces(i)
    assert(#list>=30 and #list<=45 and list[#list].burn,'pod '..i)
    for k,p in ipairs(list) do
        assert(p.at.X==again[k].at.X and p.turn.Yaw==again[k].turn.Yaw)
        local dx,dy=p.at.X-pod.at.X,p.at.Y-pod.at.Y
        local far,up=math.sqrt(dx*dx+dy*dy),p.at.Z-pod.at.Z-Fall.GROUND
        assert(far<700 and math.abs(up)<=20,'piece '..k)
        if not p.burn then
            assert(Crater.ROCKS[p.rock] and far>100 and p.scale.X>0)
            if pod.opens and far<250 then -- The open side: EVE steps out there.
                local a=(math.deg(math.atan(dy,dx))-(pod.yaw+90)+180)%360-180
                assert(math.abs(a)>=36,'piece '..k..' in the way')
            end
        end
    end
end
local c,late
local function fake(i,hidden)
    c={list={},logs={},made=0}
    local function component(kind)
        local x={kind=kind,on=true}
        x.SetAbsolute=function(_,a,b,d) x.free=a and b and d end
        x.K2_SetWorldLocationAndRotation=function(_,at,turn) assert(x.free,'the world\'s place') x.at,x.turn=at,turn end
        x.SetWorldScale3D=function(_,s) x.scale=s end
        x.SetVisibility=function(_,on) x.on=on end
        x.SetMaterial=function(_,slot,m) assert(slot==0) x.look=m end
        x.CreateDynamicMaterialInstance=function(_,slot,base)
            c.made=c.made+1
            x.look={base=base.path,SetVectorParameterValue=function(m,name,v) m[name]=v end}
            return x.look
        end
        x.SetDecalMaterial=function(_,m) x.look=m end
        c.list[#c.list+1]=x
        return x
    end
    return Crater.new({d={actor={AddComponentByClass=function(_,class) return component(class) end}},i=i,hidden=hidden,
        log=function(m) c.logs[#c.logs+1]=m end,load=function(path) if late and path==late.path then return late.how end return {path=path} end,
        actors={attach=function(_,_,x) local y=component(x.path) assert(x.static) return {mesh=y} end},
        unreal={valid=function(x) return x end,find=function(p)
            return p:find('MathLibrary') and {MakeTransform=function() return {} end} or p
        end}})
end
for i=1,4 do
    local crater,list=fake(i,true),Crater.pieces(i)
    local n=0
    repeat
        local all=crater.build(); n=n+1
        assert(#c.list==math.min(n*Crater.PASS,#list),'some a pass')
    until all
    assert(crater.build() and #c.list==#list and #c.logs==0)
    local looks={}
    for k,x in ipairs(c.list) do
        assert(not x.on and x.at.X==list[k].at.X and x.turn.Yaw==list[k].turn.Yaw,'hidden')
        if k<#list then
            assert(x.kind==Crater.ROCKS[list[k].rock].mesh and x.scale.X==list[k].scale.X)
            assert(x.look.base==Crater.ROCKS[list[k].rock].look and x.look.Basecolor_Tint==Crater.TINT,'the road\'s colour')
            looks[x.look]=true
        end
    end
    local kinds=0; for _ in pairs(looks) do kinds=kinds+1 end
    assert(kinds==c.made and kinds<=2,'one material a rock')
    assert(c.list[#list].look.path==Crater.HOT and c.list[#list].DecalSize.Y==420,'it glows')
    crater.cool(); assert(c.list[#list].look.path==Crater.BURN,'as the standing ones')
    crater.show(true); assert(c.list[1].on and c.list[#list].on); crater.show(false); assert(not c.list[1].on)
end
local crater=fake(1); repeat until crater.build(); assert(c.list[1].on and c.list[#c.list].look.path==Crater.BURN,'a standing one')
late={path=Crater.BURN,how=false}; crater=fake(2); assert(crater.build()==false and #c.list==0,'late: nothing yet')
late.how=nil; assert(crater.build()==true and #c.list==0 and #c.logs==1 and c.logs[1]:find('no crater'),'missing: said, no wait')
crater.show(true); assert(crater.build() and #c.logs==1)
print('arrival crater_test ok')
