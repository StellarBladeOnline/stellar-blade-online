-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/ui/pictures.lua: SBO's drawings for the class screen and the class tree (art.lua's pictures()), read
-- from the mod folder one a call, long before a screen shows them: a file read when a screen opens would be a hitch.
-- Kit group GROUP never shows. Its images hold the textures, which the engine would free otherwise. A new build of the
-- kit's root (a map change) holds none: step() gives them again.
local THEME=require('ui.kit.kit').THEME
local Pictures={GROUP='class_pictures'}
-- o: kit, list (art.lua's pictures()), import(folder, name) -> Texture2D, false (it cannot be read) or nil (not yet).
function Pictures.new(o)
    local self={}
    local by={}
    for i,p in ipairs(o.list) do by[p[1]..'/'..p[2]]=i end
    o.kit.add(Pictures.GROUP,{x=0,y=0,w=2,h=2},function(b)
        local v={held={}}
        for i in ipairs(o.list) do v[i]=b.image(0,0,1,1,nil,THEME.clear) end
        return v
    end)
    -- The texture of a drawing, nil until it was read.
    function self.get(folder,name)
        local v=o.kit.view(Pictures.GROUP)
        return v and v.held[by[folder..'/'..name]] or nil
    end
    -- Reads the next one: true once each was read or refused.
    function self.step()
        local v=o.kit.view(Pictures.GROUP)
        if not v then return false end
        for i,p in ipairs(o.list) do
            if v.held[i]==nil then
                local t=o.import(p[1],p[2])
                if t~=nil then v.held[i]=t and v[i].texture(t) and t or false end
                return false
            end
        end
        return true
    end
    return self
end
return Pictures
