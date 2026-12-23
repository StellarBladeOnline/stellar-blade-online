-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/tour/body.lua over a fake engine: Lily's body, face and hair take the light channels and custom depth of EVE's
-- Mesh. An EVE without one leaves Lily standing, lit as before.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local function mesh(name)
    local c={name=name,bRenderCustomDepth=false,CustomDepthStencilValue=0,
        LightingChannels={bChannel0=true,bChannel1=false,bChannel2=false,bChannel3=false}}
    function c:SetLightingChannels(a,b,d)
        local l=self.LightingChannels
        l.bChannel0,l.bChannel1,l.bChannel2=a,b,d
    end
    function c:SetRenderCustomDepth(x) self.bRenderCustomDepth=x end
    function c:SetCustomDepthStencilValue(x) self.CustomDepthStencilValue=x end
    return setmetatable(c,{__index=function(_,k) -- Every other engine call does nothing.
        if type(k)=='string' and k:find('^[A-Z][A-Za-z0-9_]+$') and not k:find('^b') then return function() end end
    end})
end
local added,removed,eve
package.loaded['core.unreal']={valid=function(x) return x end,value_of=function(x) return x end,
    find=function() return {MakeTransform=function() return {} end} end,object_at=function() end,controller=function() end}
package.loaded['core.actors']={spawn=function(_,_,_,look)
        local d={path=look.path,mesh=mesh('body')}
        d.actor={AddComponentByClass=function() added[#added+1]=mesh('part'); return added[#added] end}
        return d
    end,remove=function() removed=removed+1 end,sweep=function() end,same=function() return true end}
package.loaded['core.keep']={get=function() end}
package.loaded['UEHelpers']={GetPlayer=function() return eve end}
FName=function(s) return s end
local Body=require('online.tour.body')
local function stand(her)
    added,removed={},0
    eve={Mesh=her,GetWorld=function() return {} end}
    return Body.spawn({face={},hair={},hair_anim={},stand={}},{X=0,Y=0,Z=0},0)
end
local her=mesh('EVE')
her.LightingChannels={bChannel0=true,bChannel1=true,bChannel2=false,bChannel3=true}
her.bRenderCustomDepth,her.CustomDepthStencilValue=true,10
her.RelativeLocation={Z=-90}
local d=stand(her)
assert(#added==2 and removed==0,'the face and the hair')
for _,c in ipairs({d.mesh,added[1],added[2]}) do
    local l=c.LightingChannels
    assert(l.bChannel0 and l.bChannel1 and not l.bChannel2 and l.bChannel3,c.name..': the channels of EVE')
    assert(c.bRenderCustomDepth==true and c.CustomDepthStencilValue==10,c.name..': the custom depth of EVE')
end
assert(d.lit=="lit as EVE: channels 1101 (EVE's), custom depth 1 stencil 10",d.lit)
-- No Mesh on EVE: Lily stands all the same.
d=stand(nil)
assert(removed==0 and #added==2 and not d.mesh.LightingChannels.bChannel1 and d.lit:find('^not lit as EVE: '),d.lit)
print('tour_body_test ok')
