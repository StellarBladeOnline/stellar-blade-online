-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Equipment page's studio mirrors world EVE: each studio part no look covers (closet/equip/studio.lua says which)
-- gets the player pawn's part copied onto it, so a mesh or material another mod put on EVE in the world (CNS) shows in
-- the menu too. A part the closet look, SB's hovered row or characters' fit mode takes is given back first.
-- Parts (studio component <- pawn component):
--   MeshBody <- Mesh (mesh, materials); Mesh_Face_Jali <- Mesh_Face (mesh, materials);
--   Mesh_Frindge <- SBHair, Mesh_Ponytail <- the first of SBPonytail, SBPonytailShort with a mesh and shown (mesh,
--   materials, physics asset, AnimClass, visibility; none shown: the studio part hidden).
-- Facts (UE's USkeletalMeshComponent / UPrimitiveComponent calls, the ones StudioBodySync v1.3 makes in game):
--   SetSkeletalMesh(mesh, true); GetNumMaterials, GetMaterial(i) (nil past a mesh's slots), SetMaterial(i, m) (nil: a
--   null override, the mesh's own material shows); GetPhysicsAsset or PhysicsAssetOverride, SetPhysicsAsset(p, false);
--   AnimClass, SetAnimClass(cls) (closet/head/wear.lua calls it too); SetVisibility(b, false); LightingChannels
--   .bChannel0..2 and SetLightingChannels(c0, c1, c2): the studio hair's channels are narrower, so a long custom hair
--   drew black; while the mirror holds hair it lights all three.
-- Not checked in game: the give-back of each part, the hair's lighting fix on the studio, a CNS look end to end.
-- A part's own state (mesh, overrides, visibility, physics, AnimClass, lighting) is saved at its first take on a
-- studio and kept until forget. Every engine call runs under pcall: a failure is logged once per kind and that part
-- skipped this time. tests/lua/closet/equip/mirror_test.lua covers it over fakes.
local U=require('core.unreal')
local Dress=require('closet.dress')
local Mirror={HOT=0.25,MATS=2,WAIT=0.1} -- s between two mirror steps (studio.lua's tick); s between two material
-- compares; s a part is left alone after another writer dressed it (EquipPage.TICK: a page read sees SB's new row first).
-- name: the studio field; from: the pawn fields tried in order; hair: physics, AnimClass, visibility and lighting too.
Mirror.PARTS={{name='MeshBody',from={'Mesh'}},{name='Mesh_Face_Jali',from={'Mesh_Face'}},
    {name='Mesh_Frindge',from={'SBHair'},hair=true},{name='Mesh_Ponytail',from={'SBPonytail','SBPonytailShort'},hair=true}}

local function addr(x)
    if x==nil then return nil end
    local ok,at=pcall(U.address,x)
    if ok then return at end
    return x
end
local function get(x,k) return x[k] end
-- An object's path (no class word), or nil for none.
local function path_of(x)
    x=U.valid(x)
    if not x then return nil end
    local ok,p=pcall(function() return U.text(x:GetFullName()):match('^%S+ (.+)$') end)
    return ok and p or nil
end
-- The object at a saved path, or nil: an asset found or loaded; a dynamic instance (transient, or a subobject named
-- under its component: <level>:...Mesh_Body.MaterialInstanceDynamic_n) only while in memory, never loaded (a load
-- try of one costs a walk and a line each, game check of ad25e40f).
local function again(p)
    if p==nil then return nil end
    if p:find('^/Engine/Transient%.') or p:find(':',1,true) then return Dress.found(p) end
    return Dress.resolve(p)
end
local function visible(c) return c:IsVisible()==true end
local function default_eve() return U.her(U.valid(require('UEHelpers').GetPlayer())) end

-- o: {log, clock, eve=fn -> the pawn or nil}.
function Mirror.new(o)
    local log=o.log or function() end
    local clock=o.clock or os.clock
    local eve=o.eve or default_eve
    local of=nil -- The studio's address the state below belongs to.
    local saved,held,wait={},{},{} -- [part name]: its own state; what the mirror changed on it; no take before.
    local said={}
    local function try(kind,f,...)
        local ok,r=pcall(f,...)
        if not ok and not said[kind] then said[kind]=true; log('studio mirror: '..kind..' failed: '..tostring(r)) end
        return ok,r
    end
    -- UE4SS makes a new object at each read of an object property (closet/equip/studio.lua's comps): the studio's and
    -- the pawn's components are read once and kept while the studio (of) and the pawn (pawn_at) keep their addresses.
    local comps,pawn_comps,pawn_at={},{},nil
    local function comp(a,name,kept)
        local c=kept[name]
        if c==nil then
            local ok,x=pcall(get,a,name)
            c=ok and U.valid(x) or nil
            kept[name]=c -- A missing one is read again next time.
        end
        return c and U.valid(c) or nil
    end
    -- The pawn part to copy, or nil (for hair: none shown).
    local function source(p,pawn)
        for _,f in ipairs(p.from) do
            local c=comp(pawn,f,pawn_comps)
            local ok,m=false,nil
            if c then ok,m=pcall(get,c,'SkeletalMesh') end
            if ok and U.valid(m) then
                local shown=true
                if p.hair then
                    local fine,v=pcall(visible,c)
                    shown=fine and v
                end
                if shown then return c end
            end
        end
        return nil
    end
    -- The saved state keeps object paths, never objects: a UE4SS object is a bare pointer that keeps nothing alive, and
    -- the studio's own paint (a dynamic instance the mirror replaced) is garbage-collected while it is held. Giving that
    -- dead pointer back to SetMaterial crashed the game as the menu closed (UMeshComponent::SetMaterial 0x1440df060
    -- read the class of a freed material, game check of c3b81430). A path is found again at the give-back; a dynamic
    -- instance no longer in memory gives the slot its mesh's own material.
    -- keep: the slots the look's own paint holds (an eyes look's): never saved, never given back (review of
    -- 766834ad: a save after the eyes paint went on gave its colour back on the face after the look came off).
    local function save(t,keep)
        local s={overrides={}}
        s.mesh,s.mesh_at=path_of(t.SkeletalMesh),addr(t.SkeletalMesh)
        for _,i in ipairs(Dress.overridden(t)) do
            if not (keep and keep[i]) then s.overrides[i]=path_of(t:GetMaterial(i)) end
        end
        s.visible=t:IsVisible()==true
        -- nil: none (SetPhysicsAsset(nil) clears it, the mesh's own shows).
        s.physics=path_of(t.PhysicsAssetOverride)
        s.anim=path_of(t.AnimClass)
        local l=t.LightingChannels
        s.light={l.bChannel0,l.bChannel1,l.bChannel2}
        return s
    end
    local function back(name,t)
        local h,s=held[name],saved[name]
        held[name]=nil
        if not (h and s) then return end
        if addr(t.SkeletalMesh)==(h.put or s.mesh_at) then -- No mesh put (hair hidden only): its own still on.
            if h.put and s.mesh_at~=h.put then
                local m=again(s.mesh)
                if m then try('give back',t.SetSkeletalMesh,t,m,true) end
            end
            for i in pairs(h.touched) do try('give back',t.SetMaterial,t,i,nil) end
            for i,m in pairs(s.overrides) do try('give back',t.SetMaterial,t,i,again(m)) end
            if h.shown~=nil then try('give back',t.SetVisibility,t,s.visible,false) end
            if h.phys then try('give back',t.SetPhysicsAsset,t,again(s.physics),false) end
            if h.anim then try('give back',t.SetAnimClass,t,again(s.anim)) end
        else -- SB or the closet dressed it meanwhile: its mesh stays, the slots the mirror set get their own back.
            -- Physics, AnimClass and a shown state are the new mesh's writer's: the saved ones belong to the old mesh.
            -- A part the mirror hid is shown as it was (the writer's new hair would stay hidden).
            for i in pairs(h.touched) do try('give back',t.SetMaterial,t,i,again(s.overrides[i])) end
            if h.shown==false then try('give back',t.SetVisibility,t,s.visible,false) end
        end
        if h.light then try('give back',t.SetLightingChannels,t,s.light[1],s.light[2],s.light[3]) end
    end
    local function take(p,t,pawn,keep)
        local src=source(p,pawn)
        if not src and not p.hair then return end
        local name=p.name
        local h=held[name]
        local at=addr(t.SkeletalMesh)
        if h and h.put and src and at~=h.put and at~=addr(src.SkeletalMesh) then
            -- Another writer (SB's hover preview, landed before the page read its row) dressed it: released, its own
            -- state saved again from the new mesh, and left alone until the page has read what covers it.
            back(name,t)
            saved[name],wait[name]=nil,clock()+Mirror.WAIT
            return
        end
        if wait[name] then
            if clock()<wait[name] then return end
            wait[name]=nil
        end
        if not saved[name] then
            local ok,s=try('save',save,t,keep)
            if not ok then return end
            saved[name]=s
        end
        if not h then h={touched={},mats_at=-math.huge} end -- Held once a change went through.
        if p.hair and not h.light then
            if not try('lighting',t.SetLightingChannels,t,true,true,true) then return end
            h.light,held[name]=true,h
        end
        if not src then -- No pawn hair shown: none on the studio either (SB's leftover ponytail too).
            if h.shown~=false and try('visibility',t.SetVisibility,t,false,false) then h.shown=false end
            return
        end
        local mesh=src.SkeletalMesh
        local changed=addr(t.SkeletalMesh)~=addr(mesh)
        if changed and not try('mesh',t.SetSkeletalMesh,t,mesh,true) then return end
        h.put,held[name]=addr(mesh),h
        local now=clock()
        if changed or now>=h.mats_at then
            h.mats_at=now+Mirror.MATS
            local ok,n=try('materials',t.GetNumMaterials,t)
            if not ok then return end
            for i=0,(n or 0)-1 do
                local got,want=pcall(src.GetMaterial,src,i)
                if not got then want=nil end -- A raise is no material (never its message passed on).
                local fine,have=try('materials',t.GetMaterial,t,i)
                if not fine then return end
                if not (keep and keep[i]) and addr(have)~=addr(want) then
                    if not try('materials',t.SetMaterial,t,i,want) then return end
                    h.touched[i]=true
                end
            end
            if p.hair then
                local cls=src.AnimClass
                if addr(t.AnimClass)~=addr(cls) then
                    if not try('anim class',t.SetAnimClass,t,cls) then return end
                    h.anim=true
                end
            end
        end
        if p.hair then
            if changed then
                local ok,phys=pcall(src.GetPhysicsAsset,src)
                if not ok or not phys then phys=src.PhysicsAssetOverride end
                if not try('physics',t.SetPhysicsAsset,t,phys,false) then return end
                h.phys=true
            end
            if h.shown~=true and try('visibility',t.SetVisibility,t,true,false) then h.shown=true end
        end
    end
    -- SB lights the studio face by channel 1 only and the body by 0 and 1 (sbo closet tone, game check of 9c2aa929):
    -- every face looked darker than her body on the page. While the mirror is on the face takes the body's channels,
    -- whatever wears it; face_light keeps its own until the give-back.
    local face_light=nil
    local function channels(c)
        local l=c.LightingChannels
        return {l.bChannel0==true,l.bChannel1==true,l.bChannel2==true}
    end
    local function light_face(a)
        local f,b=comp(a,'Mesh_Face_Jali',comps),comp(a,'MeshBody',comps)
        if not (f and b) then return end
        local ok,want=pcall(channels,b)
        local fine,have=pcall(channels,f)
        if not (ok and fine) then return end
        if have[1]==want[1] and have[2]==want[2] and have[3]==want[3] then return end
        if try('face lighting',f.SetLightingChannels,f,want[1],want[2],want[3]) then face_light=face_light or have end
    end
    local function unlight_face(a)
        if not face_light then return end
        local f=comp(a,'Mesh_Face_Jali',comps)
        if f then try('give back',f.SetLightingChannels,f,face_light[1],face_light[2],face_light[3]) end
        face_light=nil
    end
    local self={}
    -- The state of another studio dropped, with no engine call.
    function self.forget() of,saved,held,wait,comps,pawn_comps,pawn_at,face_light=nil,{},{},{},{},{},nil,nil end
    local function on(a)
        local at=addr(a)
        if at~=of then self.forget(); of=at end
    end
    -- Studio a: each part in covered ({[studio name]=true}) given back, each other one copied from the pawn. A part
    -- covered by slots ({[studio name]={[index]=true}}: an eyes look's paint on the face) is copied but those slots.
    function self.tick(a,covered)
        on(a)
        local pawn=eve()
        local pa=pawn and addr(pawn)
        if pa~=pawn_at then pawn_comps,pawn_at={},pa end
        for _,p in ipairs(Mirror.PARTS) do
            local t=comp(a,p.name,comps)
            if t then
                local cv=covered[p.name]
                if cv==true then back(p.name,t)
                elseif pawn then take(p,t,pawn,cv or nil) end
            end
        end
        light_face(a)
    end
    function self.holds(name) return held[name]~=nil end
    -- Every part held given back (only those covered whole when covered is given).
    function self.give_back(a,covered)
        on(a)
        for _,p in ipairs(Mirror.PARTS) do
            if held[p.name] and (covered==nil or covered[p.name]==true) then
                local t=comp(a,p.name,comps)
                if t then back(p.name,t) else held[p.name]=nil end
            end
        end
        if covered==nil then unlight_face(a) end
    end
    return self
end

return Mirror
