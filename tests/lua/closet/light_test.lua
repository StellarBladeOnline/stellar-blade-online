-- Copies characters/fit_test.lua's checks of look, for closet/light.lua.
-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Light=require('closet.light')
local function component() -- A new component's engine defaults.
    local c={CastShadow=true,bRenderCustomDepth=false,CustomDepthStencilValue=0,
        LightingChannels={bChannel0=true,bChannel1=false,bChannel2=false,bChannel3=false}}
    function c:SetLightingChannels(a,b,d) -- Channels 0 to 2 only, as SB's.
        local l=self.LightingChannels
        l.bChannel0,l.bChannel1,l.bChannel2=a,b,d
        self.channel_sets=(self.channel_sets or 0)+1
    end
    function c:SetCastShadow(x) self.CastShadow=x end
    function c:SetRenderCustomDepth(x) self.bRenderCustomDepth=x end
    function c:SetCustomDepthStencilValue(x) self.CustomDepthStencilValue=x end
    return c
end
-- look: the leader's four channels (bChannel3 on the field), shadow and custom depth; a change of channel 3 alone
-- turns channel 0 over and back so the render state is made again; a leader whose channels do not read leaves them.
local lead=component()
lead.LightingChannels,lead.CastShadow,lead.bRenderCustomDepth,lead.CustomDepthStencilValue=
    {bChannel0=true,bChannel1=true,bChannel2=false,bChannel3=true},false,true,1
local fol=component()
local said=Light.look(fol,lead)
local ch=fol.LightingChannels
assert(ch.bChannel0 and ch.bChannel1 and not ch.bChannel2 and ch.bChannel3,"The leader's four channels")
assert(fol.CastShadow==false and fol.bRenderCustomDepth==true and fol.CustomDepthStencilValue==1)
assert(said=="channels 1101 (the body's), shadow 0, custom depth 1 stencil 1",said)
assert(fol.channel_sets==1,'One set: channels 0 to 2 changed')
fol.channel_sets=0
ch.bChannel3=false -- Only channel 3 differs now.
said=Light.look(fol,lead)
assert(ch.bChannel3 and ch.bChannel0 and fol.channel_sets==2,'Channel 0 turned over and back: '..fol.channel_sets)
fol.channel_sets=0
Light.look(fol,lead)
assert(fol.channel_sets==1,'Nothing differs: one set')
-- A bChannel3 write that does not hold is said.
local stuck=component()
stuck.LightingChannels=setmetatable({bChannel0=true,bChannel1=false,bChannel2=false},{__index=function(_,k)
    if k=='bChannel3' then return false end end,__newindex=function() end})
said=Light.look(stuck,lead)
assert(said:find("^channels 1101 %(the body's%), read back 1100"),said)
-- A leader whose channels do not read: the follower's left.
local blind=component()
blind.LightingChannels={}
local fol2=component()
said=Light.look(fol2,blind)
assert(said:find("^channels left 1000: the body's did not read") and fol2.channel_sets==nil,said)
print('closet_light_test ok')
