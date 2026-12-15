-- Copies characters/fit.lua's look (the light channels, shadow and custom depth of a follower).
-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- A component the closet adds has the engine's default light channels. SB's menu studio lights her body on other ones,
-- so the pieces of a second outfit drew black there (game test of 2026-12-13).
-- Facts, read in Ghidra on build 26123051:
--   UPrimitiveComponent.SetLightingChannels (name 0x1465bc1c8) takes channels 0 to 2: bChannel0's parameter params
--     (0x1465bc798) give a three-byte parameter struct. SetCastShadow (name 0x146624780), SetRenderCustomDepth (name
--     0x146624690) and SetCustomDepthStencilValue (name 0x1466246e0).
--   FLightingChannels has bChannel0 to bChannel3 (names 0x146541a98, 0x146541a88, 0x146541a78, 0x146541a68).
--     bChannel3's property params (0x1465453b8) give a one-byte struct. Its SetBit (0x1417c31c0) sets bit 3.
local Light={}
-- The follower c lit as the leader: the leader's four lighting channels, shadow and custom depth. SetLightingChannels
-- does not set bChannel3: it is written on the field, then SetLightingChannels sets 0 to 2 and makes the render state
-- again when one of them changed. When only bChannel3 changed, channel 0 is turned over and back. Channels that do not
-- read as booleans on the leader are left as they are. Returns words for the log.
function Light.look(c,leader)
    local function bit(x) return x and '1' or '0' end
    local function read(o)
        local out={}
        pcall(function()
            local l=o.LightingChannels
            for i=0,3 do out[i+1]=l['bChannel'..i] end
        end)
        for i=1,4 do if type(out[i])~='boolean' then return nil end end
        return out
    end
    local function word(ch) return ch and bit(ch[1])..bit(ch[2])..bit(ch[3])..bit(ch[4]) or 'unread' end
    local want,had=read(leader),read(c)
    local said
    if want then
        pcall(function() c.LightingChannels.bChannel3=want[4] end)
        if had and had[1]==want[1] and had[2]==want[2] and had[3]==want[3] and had[4]~=want[4] then
            c:SetLightingChannels(not want[1],want[2],want[3])
        end
        c:SetLightingChannels(want[1],want[2],want[3])
        local got=read(c)
        said='channels '..word(want).." (the body's)"..(word(got)~=word(want) and ', read back '..word(got) or '')
    else
        said="channels left "..word(had)..": the body's did not read"
    end
    local shadow=leader.CastShadow==true
    c:SetCastShadow(shadow)
    local depth,stencil=leader.bRenderCustomDepth==true,tonumber(leader.CustomDepthStencilValue) or 0
    c:SetRenderCustomDepth(depth)
    c:SetCustomDepthStencilValue(stencil)
    return string.format('%s, shadow %s, custom depth %s stencil %d',said,bit(shadow),bit(depth),stencil)
end
return Light
