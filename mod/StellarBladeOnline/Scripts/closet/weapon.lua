-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Weapons tab's pick (docs/superpowers/specs/2026-12-06-weapons-tab-design.md): a CNS weapon entry's OutfitPaths
-- are skeletal meshes worn in place of Blood Edge (CH_W_Sword_01), one per variant, on the same skeleton, so SB's sword
-- animations drive them. EVE's sword is an unnamed SkeletalMeshComponent on her pawn, found by its mesh: Blood Edge's,
-- or the one we put on. Each mesh goes through Dress's usable guard (a null Skeleton is an access violation no pcall
-- catches). tick, once a pass, puts the pick back when SB resets the mesh (equip change, world load). Blood Edge picked
-- gives back SB's own mesh object, read before our first swap. The pick is a line of the closet store:
-- 'weapon <UniqueFitID> <variant>', none for Blood Edge.
-- Rows: {id='weapon:stock', text=closet.equip.blood_edge, stock=true}, then EVE's CNS weapons (CharacterID EVE)
-- sorted by DisplayName, one row per variant in pack order: {id='weapon:<fit>:<v>', fit, v,
-- text='<DisplayName> · <OutfitName>', icon=<OutfitImage>}.
local Weapon={}
Weapon.BLOOD_EDGE='/Game/Art/Character/Weapon/Sword/CH_W_Sword_01/CH_W_Sword_01.CH_W_Sword_01'
Weapon.STOCK='weapon:stock'

-- o: items (fn -> catalogue {[UniqueFitID]=item}), usable (Dress.usable), pawn (fn -> EVE or nil), components (fn(pawn)
-- -> her SkeletalMeshComponents), mesh_path (fn(component) -> its mesh's path or nil), valid (fn(obj) -> bool), store
-- (fn -> the kept line or nil), save (fn(line or nil)), log, words (fn -> ui/text's words).
function Weapon.new(o)
    local self={}
    local pick -- {fit=, v=}, or nil for Blood Edge.
    local sword,sword_pawn -- The sword component, kept while valid and on the pawn it was found on.
    local pending -- restore() came before the catalogue's first read: tick retries it.
    local original -- SB's own Blood Edge mesh object, read off the sword before our first swap.
    local ours -- The path we last put on.
    local said={} -- Log lines said once (a failed path, no sword).

    local function once(key,line)
        if not said[key] then said[key]=true; o.log('weapon: '..line) end
    end
    local function variant(fit,v)
        local item=o.items()[fit]
        if not (item and item.Slot=='Weapon' and (item.CharacterID or 'EVE')=='EVE') then return nil end
        return item.Variants[v],item
    end
    -- The pick's mesh path; nil for Blood Edge or a pick whose pack a rescan dropped.
    local function wanted()
        local x=pick and variant(pick.fit,pick.v)
        return x and x.Mesh
    end

    function self.rows()
        local list={}
        for fit,item in pairs(o.items()) do
            if variant(fit,1) then list[#list+1]=item end
        end
        table.sort(list,function(a,b)
            if a.DisplayName~=b.DisplayName then return tostring(a.DisplayName)<tostring(b.DisplayName) end
            return a.UniqueFitID<b.UniqueFitID
        end)
        local rows={{id=Weapon.STOCK,text=o.words().closet.equip.blood_edge,stock=true}}
        for _,item in ipairs(list) do
            for v,x in ipairs(item.Variants) do
                rows[#rows+1]={id=('weapon:%s:%d'):format(item.UniqueFitID,v),fit=item.UniqueFitID,v=v,
                    text=(x.Name or '')~='' and item.DisplayName..' · '..x.Name or item.DisplayName,icon=item.Image}
            end
        end
        return rows
    end

    function self.worn() return pick and ('weapon:%s:%d'):format(pick.fit,pick.v) or Weapon.STOCK end

    -- The sword component: the kept one while valid and on the same pawn (after a world load the old one lingers
    -- until GC), else the pawn's component wearing Blood Edge, our last mesh or the pick's (a Lua reload with it
    -- still on: that mesh is ours). Blood Edge's mesh object is kept the first time it is seen.
    local function find()
        local pawn=o.pawn()
        if not pawn then return nil end
        if sword and not (o.valid(sword) and sword_pawn==pawn) then sword=nil end
        if sword then return sword end
        local want=wanted()
        for _,c in ipairs(o.components(pawn) or {}) do
            local path=o.valid(c) and o.mesh_path(c)
            if path and (path==Weapon.BLOOD_EDGE or path==ours or path==want) then
                if path==Weapon.BLOOD_EDGE and not original then original=c.SkeletalMesh end
                if path~=Weapon.BLOOD_EDGE and path==want then ours=path end
                sword,sword_pawn=c,pawn
                said.none=nil -- A later world with no sword says it again.
                return c
            end
        end
        once('none','no sword component on EVE: nothing worn')
        return nil
    end

    -- Wears the pick (Blood Edge when none) on the sword when its mesh differs. true, or false and why.
    local function apply()
        local c=find()
        if not c then return true end -- Kept for when the sword shows.
        local path=wanted()
        if not path then
            -- Nothing of ours on: the sword is SB's or another writer's (another weapon mod), left alone.
            if not ours then return true end
            local m=original
            -- A mesh object SB dropped after our swap may be gone: then Blood Edge by its path.
            local read,skeleton=pcall(function() return m and o.valid(m) and o.valid(m.Skeleton) end)
            if not (read and skeleton) then m=nil end
            local why
            if not m then m,why=o.usable(Weapon.BLOOD_EDGE) end
            if not m then once(Weapon.BLOOD_EDGE,why); return false,why end
            c:SetSkeletalMesh(m,true)
            ours=nil
            return true
        end
        if o.mesh_path(c)==path then return true end
        local m,why=o.usable(path)
        if not m then once(path,why); return false,why end
        c:SetSkeletalMesh(m,true)
        ours=path
        return true
    end

    function self.pick(id)
        if id==Weapon.STOCK then
            pick=nil
            o.save(nil)
            return apply()
        end
        local fit,v=tostring(id):match('^weapon:(.+):(%d+)$')
        v=tonumber(v)
        if not (fit and variant(fit,v)) then return false,'no weapon '..tostring(id) end
        local m,why=o.usable(variant(fit,v).Mesh)
        if not m then once(variant(fit,v).Mesh,why); return false,why end
        pick={fit=fit,v=v}
        o.save(('weapon %s %d'):format(fit,v))
        return apply()
    end

    function self.tick()
        if pending then self.restore() end
        apply()
    end

    -- At load: the kept pick, or Blood Edge with one line (and the line cleared) when its pack is gone. An empty
    -- catalogue is not read yet (closet/packs.lua: {} until its first read ends, over several frames): the line is
    -- kept and tick tries again.
    function self.restore()
        pending=false
        local line=o.store()
        if not line then return end
        if next(o.items())==nil then pending=true; return end
        local fit,v=line:match('^weapon (.+) (%d+)$')
        v=tonumber(v)
        if fit and variant(fit,v) then pick={fit=fit,v=v}; return end
        pick=nil
        o.log('weapon: the kept pick ('..line..') is gone: Blood Edge')
        o.save(nil)
    end
    return self
end

return Weapon
