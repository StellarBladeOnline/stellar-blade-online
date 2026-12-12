-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo closet tone: a one-shot log of EVE's skin as drawn, to compare her head with her body (a head tint that does not
-- match the body on the Equipment page's studio). For the player pawn (Mesh, Mesh_Face) and the GameMenu studio
-- (MeshBody, Mesh_Face_Jali) it says each component's mesh, its lighting channels (0 1 2, each 1 or 0) and, for each material slot, the material, its parent chain
-- and every Vector, Scalar and Texture parameter value set along that chain (nearest instance first). Read only: it
-- changes nothing. tests/lua/closet/tone_test.lua covers it over fakes.
local U=require('core.unreal')
local Tone={DEPTH=5} -- Materials read up a slot's parent chain.
Tone.PARTS={{side='world',from='pawn',names={'Mesh','Mesh_Face'}},
    {side='studio',from='studio',names={'MeshBody','Mesh_Face_Jali'}}}
local VALUES={{'vec','VectorParameterValues'},{'sca','ScalarParameterValues'},{'tex','TextureParameterValues'}}

local function get(x,k) return x[k] end
local function name_of(x)
    local ok,n=pcall(function() return U.text(x:GetFullName()) end)
    return ok and n or tostring(x)
end
local function short(n) return (tostring(n):gsub('^%S+%s','')) end
-- One value as text: a colour as r,g,b,a with 3 decimals, a number with 3, a texture by its path.
local function said(kind,x)
    if kind=='vec' then
        return ('%.3f,%.3f,%.3f,%.3f'):format(x.R or 0,x.G or 0,x.B or 0,x.A or 0)
    elseif kind=='sca' then return ('%.3f'):format(tonumber(x) or 0) end
    local t=U.valid(x)
    return t and short(name_of(t)) or 'none'
end
-- The parameter values set on mat itself, as 'kind name=value' words.
function Tone.values(mat)
    local out={}
    for _,k in ipairs(VALUES) do
        pcall(function()
            U.each(mat[k[2]],function(_,v)
                local n=U.text(U.value_of(v.ParameterInfo).Name)
                out[#out+1]=k[1]..' '..tostring(n)..'='..said(k[1],U.value_of(v.ParameterValue))
            end)
        end)
    end
    return out
end
-- Lines for component c under label: its mesh, then each slot's chain with its values.
function Tone.lines(label,c)
    c=U.valid(c)
    if not c then return {label..': none'} end
    local ok,m=pcall(get,c,'SkeletalMesh')
    local lit='?'
    pcall(function()
        local l=c.LightingChannels
        lit=('%s%s%s'):format(l.bChannel0 and 1 or 0,l.bChannel1 and 1 or 0,l.bChannel2 and 1 or 0)
    end)
    local lines={label..': mesh '..(ok and U.valid(m) and short(name_of(m)) or 'none')..', lighting '..lit}
    local n=0
    pcall(function() n=c:GetNumMaterials() end)
    for i=0,n-1 do
        local mat
        pcall(function() mat=U.valid(c:GetMaterial(i)) end)
        local chain,vals={},{}
        local d=0
        while mat and d<Tone.DEPTH do
            d=d+1
            chain[#chain+1]=short(name_of(mat))
            for _,w in ipairs(Tone.values(mat)) do vals[#vals+1]=w end
            local fine,p=pcall(get,mat,'Parent')
            mat=fine and U.valid(p) or nil
        end
        lines[#lines+1]=('  slot %d: %s%s'):format(i,#chain>0 and table.concat(chain,' < ') or 'none',
            #vals>0 and (' | '..table.concat(vals,'; ')) or '')
    end
    return lines
end
-- The GameMenu studio, or nil (closet/equip/studio.lua's class and tag).
local function default_studio()
    local found=nil
    pcall(function()
        U.each(FindAllOf('BP_Studio_GameMenu_C') or {},function(_,a)
            a=U.valid(a)
            if not found and a and U.text(a.StudioTag)=='GameMenu' then found=a end
        end)
    end)
    return found
end
local function default_pawn() return U.her(U.valid(require('UEHelpers').GetPlayer())) end
-- o: {log, pawn=fn, studio=fn}. Logs every line; true and a one-line summary.
function Tone.report(o)
    local roots={pawn=(o.pawn or default_pawn)(),studio=(o.studio or default_studio)()}
    local n=0
    for _,p in ipairs(Tone.PARTS) do
        local a=roots[p.from]
        for _,name in ipairs(p.names) do
            local c=nil
            if a then local ok,x=pcall(get,a,name); c=ok and x or nil end
            for _,l in ipairs(Tone.lines('tone '..p.side..' '..name,c)) do o.log(l); n=n+1 end
        end
    end
    return true,('closet: tone of %s and %s in UE4SS.log (%d lines)'):format(roots.pawn and 'world EVE' or 'no world EVE',
        roots.studio and 'the studio' or 'no studio',n)
end
return Tone
