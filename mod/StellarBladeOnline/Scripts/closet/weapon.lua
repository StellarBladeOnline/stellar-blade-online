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
Weapon.RESCAN=1 -- s between two looks for a sword that was not found on the same pawn (a scan reads each component).

-- o: items (fn -> catalogue {[UniqueFitID]=item}), usable (Dress.usable), pawn (fn -> EVE or nil), components (fn(pawn)
-- -> her SkeletalMeshComponents), mesh_path (fn(component) -> its mesh's path or nil), valid (fn(obj) -> bool), store
-- (fn -> the kept line or nil), save (fn(line or nil)), log, words (fn -> ui/text's words). components may give nil:
-- not readable yet (no line said). ready (fn -> true once the catalogue was read; default: it is not empty), clock
-- (default os.clock). name (fn(obj) -> its full name; '?' without), quiet (fn -> true: the 'no sword' line held, no world
-- yet), missed (fn(pawn, components) at each look that found no sword: a diagnostic). any (true: the studio's: the
-- first valid component listed is the sword whatever it holds, as SB's menu model's Mesh_Weapon holds none, and Blood
-- Edge is put on it when nothing is picked). unread (fn -> how many packs the last read could not open,
-- closet/packs.lua's unread; default none): a pick not found while one is unread may be in it, so its line is kept.
-- loading (fn(path) -> true while an async load brings the pick's mesh in; default never): the sword waits for it.
function Weapon.new(o)
    local self={}
    local pick -- {fit=, v=}, or nil for Blood Edge.
    local sword,sword_pawn -- The sword component, kept while valid and on the pawn it was found on.
    local pending -- restore() came before the catalogue's first read: tick retries it.
    local original -- SB's own Blood Edge mesh object, read off the sword before our first swap.
    local ours -- The path we last put on.
    local said={} -- Log lines said once (a failed path, no sword).
    local kept -- The store's line, read once at restore(), while it waits for the catalogue.
    local miss_at,miss_pawn -- The last look that found no sword: when, and on which pawn.
    local clock=o.clock or os.clock
    local ready=o.ready or function() return next(o.items())~=nil end

    local function once(key,line)
        if not said[key] then said[key]=true; o.log('weapon: '..line) end
    end
    -- What a set put on, said once a change (another pick or component): SB's reset worn over again says nothing.
    local told
    local function wore(c,what)
        if told and rawequal(told.c,c) and told.what==what then return end
        told={c=c,what=what}
        local read,n=pcall(function() return o.name and o.name(c) end)
        o.log('weapon: '..what..' on '..tostring(read and n or '?'))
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

    self.items=o.items -- The catalogue read: a new table once a read ends (the Weapons page reads its rows again).

    function self.worn() return pick and ('weapon:%s:%d'):format(pick.fit,pick.v) or Weapon.STOCK end

    -- The mesh path of the row id, or nil (its pack gone): what a pick of it wears (closet/equip/page.lua warms it).
    function self.mesh(id)
        if id==Weapon.STOCK then return Weapon.BLOOD_EDGE end
        local fit,v=tostring(id):match('^weapon:(.+):(%d+)$')
        local x=fit and variant(fit,tonumber(v))
        return x and x.Mesh
    end

    -- The sword component: the kept one while valid and on the same pawn (after a world load the old one lingers
    -- until GC), else the pawn's component wearing Blood Edge, our last mesh or the pick's (a Lua reload with it
    -- still on: that mesh is ours). Blood Edge's mesh object is kept the first time it is seen.
    local function find()
        local pawn=o.pawn()
        if not pawn then return nil end
        if sword and not (o.valid(sword) and sword_pawn==pawn) then sword=nil end
        if sword then return sword end
        if miss_pawn==pawn and clock()-miss_at<Weapon.RESCAN then return nil end
        local list=o.components(pawn)
        if not list then return nil end
        miss_at,miss_pawn=clock(),pawn
        local want=wanted()
        for _,c in ipairs(list) do
            local path=o.valid(c) and o.mesh_path(c)
            if path and (path==Weapon.BLOOD_EDGE or path==ours or path==want) or o.any and o.valid(c) then
                if path==Weapon.BLOOD_EDGE and not original then original=c.SkeletalMesh end
                if path~=Weapon.BLOOD_EDGE and path==want then ours=path end
                sword,sword_pawn,miss_pawn=c,pawn,nil
                said.none=nil -- A later world with no sword says it again.
                return c
            end
        end
        if o.missed then pcall(o.missed,pawn,list) end
        if not (o.quiet and o.quiet()) then once('none','no sword component on EVE: nothing worn') end
        return nil
    end

    -- SB's own mesh back on the sword c (ours on). true, or false and why.
    local function give_back(c)
        local m=original
        -- A mesh object SB dropped after our swap may be gone: then Blood Edge by its path.
        local read,skeleton=pcall(function() return m and o.valid(m) and o.valid(m.Skeleton) end)
        if not (read and skeleton) then m=nil end
        local why
        if not m then m,why=o.usable(Weapon.BLOOD_EDGE) end
        if not m then once(Weapon.BLOOD_EDGE,why); return false,why end
        c:SetSkeletalMesh(m,true)
        ours=nil
        wore(c,'Blood Edge given back')
        return true
    end

    -- Wears the pick (Blood Edge when none) on the sword when its mesh differs. true, or false and why.
    local function apply()
        local path=wanted()
        -- Nothing to wear, nothing of ours on: no look for the sword (SB's or another weapon mod's, left alone).
        if not path and not ours and not o.any then return true end
        local c=find()
        if not c then return true end -- Kept for when the sword shows.
        if not path then
            if not ours and o.mesh_path(c)==Weapon.BLOOD_EDGE then return true end
            return give_back(c)
        end
        if o.mesh_path(c)==path then return true end
        if o.loading and o.loading(path) then return true end -- Worn at a later tick.
        local m,why=o.usable(path)
        if not m then once(path,why); return false,why end
        c:SetSkeletalMesh(m,true)
        ours=path
        wore(c,self.worn()..' worn: '..path)
        return true
    end

    -- The kept line, once settled: the pick, or Blood Edge with one line (and the line cleared) when its pack is gone.
    local function settle()
        if not ready() then pending=true; return end
        pending=false
        local line=kept
        kept=nil
        local fit,v=line:match('^weapon (.+) (%d+)$')
        v=tonumber(v)
        if fit and variant(fit,v) then pick={fit=fit,v=v}; return end
        pick=nil
        -- Review of PR 65: a pack the read could not open (locked by another program) cleared the line, as the dress
        -- restore does not.
        if o.unread and o.unread()>0 then
            o.log('weapon: the kept pick ('..line..') is in no pack read: Blood Edge, the line kept')
            return
        end
        o.log('weapon: the kept pick ('..line..') is gone: Blood Edge')
        o.save(nil)
    end

    function self.pick(id)
        if id==Weapon.STOCK then
            pick,pending,kept=nil,false,nil -- A pick wins over a kept line not settled yet.
            o.save(nil)
            return apply()
        end
        local fit,v=tostring(id):match('^weapon:(.+):(%d+)$')
        v=tonumber(v)
        if not (fit and variant(fit,v)) then return false,'no weapon '..tostring(id) end
        local m,why=o.usable(variant(fit,v).Mesh)
        if not m then once(variant(fit,v).Mesh,why); return false,why end
        pick,pending,kept={fit=fit,v=v},false,nil
        o.save(('weapon %s %d'):format(fit,v))
        return apply()
    end

    function self.tick()
        if pending then settle() end
        apply()
    end

    -- The sword shown (on) or hidden, set only when it differs (the studio's: SB's menu model hides its Mesh_Weapon).
    function self.show(on)
        local c=find()
        if not c then return end
        local read,vis=pcall(function() return c:IsVisible() end)
        if read and vis==on then return end
        pcall(function() c:SetHiddenInGame(not on,true) end)
        pcall(function() c:SetVisibility(on,true) end)
        o.log('weapon: the sword '..(on and 'shown' or 'hidden'))
    end

    -- The sword component, or nil (the studio's turntable places it: closet/equip/turntable.lua).
    function self.sword() return find() end

    -- sbo off: SB's own sword back when ours is on. The pick and its line are kept: sbo on and the next load wear it.
    function self.stop()
        local c=ours and find()
        if c then return give_back(c) end
        return true
    end

    -- At load: the store's line, read once. A catalogue not read yet (closet/packs.lua: {} until its first read ends,
    -- over several frames) keeps it, and tick settles it once read; a read catalogue without it means its pack is gone.
    function self.restore()
        pending=false
        kept=o.store()
        if kept then settle() end
    end
    return self
end

return Weapon
