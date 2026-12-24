-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/trainer/body.lua: every mesh of Aria's body is lit as EVE's own Mesh, with its
-- lighting channels, custom depth and stencil. A light that the engine refuses leaves the body standing. The engine is
-- faked.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
FName=function(s) return s end
local refuse=false
local function component(name)
    local c={name=name,sets=0,LightingChannels={bChannel0=true,bChannel1=false,bChannel2=false,bChannel3=false},
        bRenderCustomDepth=false,CustomDepthStencilValue=0}
    function c:SetLightingChannels(a,b,d)
        if refuse then error('refused',0) end
        local l=self.LightingChannels
        if l.bChannel0==a and l.bChannel1==b and l.bChannel2==d then return end -- The engine passes on a change only.
        l.bChannel0,l.bChannel1,l.bChannel2,self.sets=a,b,d,self.sets+1
    end
    function c:SetRenderCustomDepth(on) self.bRenderCustomDepth=on end
    function c:SetCustomDepthStencilValue(n) self.CustomDepthStencilValue=n end
    return setmetatable(c,{__index=function() return function() end end})
end
local parts,eve,removed
package.preload['core.unreal']=function()
    return {valid=function(o) return o end,value_of=function(v) return v end,controller=function() return {} end,
        object_at=function() end,find=function(p) return {MakeTransform=function() return {} end,path=p} end}
end
package.preload['core.actors']=function()
    return {spawn=function()
        local mesh=component('body')
        parts={mesh}
        return {mesh=mesh,path='p',actor={AddComponentByClass=function()
            parts[#parts+1]=component('part '..#parts)
            return parts[#parts]
        end}}
    end,remove=function() removed=true end,same=function() end,sweep=function() end}
end
package.preload['core.keep']=function() return {get=function() end,want=function() end,serves=function() end} end
package.preload['UEHelpers']=function() return {GetPlayer=function() return eve end} end
local Body=require('fight.classes.trainer.body')
local function stand(channels)
    local l={}
    for i=0,3 do l['bChannel'..i]=channels:sub(i+1,i+1)=='1' end
    eve={GetWorld=function() end,Mesh={RelativeLocation={Z=-90},LightingChannels=l,bRenderCustomDepth=true,
        CustomDepthStencilValue=10}}
    return Body.spawn({body='B',face='F',hair='H',stand='S',hair_anim='A'},{X=0,Y=0,Z=0},0)
end
local function bits(c)
    local out=''
    for i=0,3 do out=out..(c.LightingChannels['bChannel'..i] and '1' or '0') end
    return out
end
for _,channels in ipairs({'1100','1101','1001'}) do -- In the last one only channel 3 is another than the engine's.
    local d=stand(channels)
    assert(#parts==3,'body, face and hair')
    for _,c in ipairs(parts) do
        assert(bits(c)==channels,c.name..' '..bits(c))
        assert(c.sets>0,c.name..': the engine saw no change')
        assert(c.bRenderCustomDepth==true and c.CustomDepthStencilValue==10,c.name..' custom depth')
    end
    assert(d.lit=='lit as EVE: channels '..channels..', custom depth 1 stencil 10',d.lit)
end
refuse=true
local d=stand('1100')
assert(d.mesh and not removed and d.lit=='not lit as EVE: refused',tostring(d.lit))
print('ok')
