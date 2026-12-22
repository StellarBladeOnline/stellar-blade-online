-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo character's wear: a characters/roster.lua row on EVE's own components. Her body component (Mesh, CharacterMesh0)
-- gets the row's body and Mesh_Face its face (a row without face leaves EVE's own there; hide_face hides Mesh_Face in
-- game, for a character whose head is part of her body). The body gets the row's physics asset when it has one and the row's
-- own materials on their slots. They come off with the character, also from a body the game put on since. Her hair
-- components SBHair, SBPonytail and SBPonytailShort are hidden in game under hide_hair. A row with hair wears it on
-- SBHair (mesh, AnimBP class, physics asset, RelativeRotation, RelativeLocation) without SBHair's material overrides,
-- shown. Her body's AnimBP stays, so she keeps EVE's moves. Mesh_Face, SBHair, SBPonytail and SBPonytailShort are
-- object properties of CH_P_EVE_01_Blueprint_C (its pak data, build 26123051). EVE's hairpin ACC_HairPin (the black
-- band and the sword clip on her ponytail) is EVE's own: every row hides it in game (seen in game on 2026-12-07: Lily
-- wore it in SBO Xion). The game shows and hides it through bVisible only, which our hide outlasts. EVE's sword folds
-- into her hair as a hairpin while sheathed: under a row frame() hides it there each frame and shows it again once
-- drawn (Wear.SWORD). Display only: nothing of the game's state is written.
-- Before the first change, EVE's look (body and face paths, the body's physics asset override, its material
-- overrides, the hidden state of each hair component, of Mesh_Face and of ACC_HairPin, SBHair's mesh, AnimBP class,
-- physics asset override, RelativeRotation, RelativeLocation and material overrides) is kept with the id in
-- sbo-character.txt (link.store), so sbo character off, sbo off and a Lua reload give it back. The file's id goes on
-- again at the first tick with EVE in the world.
-- The tick (250 ms, main/pass.lua):
-- a new EVE (a map load, a respawn) gets the character again. A cutscene (the status line's theater= field other than
-- none or fault) gives EVE's look back; the character returns after it. A body the game puts on sends her aside, logged
-- once: EVE's own body back (the end of Tachy Mode) brings her back, any other body (a suit from SB's menu, sbo wear,
-- a closet mix) keeps her aside until sbo character <id> is typed again. The character's own body handed back (sbo
-- wear off, the closet's mix off) brings her back too. The game's body keeps the physics asset the game gave it.
-- A row with resize=true keeps her own size through characters/size.lua, applied before anything changes (a refusal
-- leaves EVE untouched); it is taken off by sbo character off, sbo off and a row without resize in her place.
-- A character's files not in memory load off the game thread first (characters/ahead.lua). Until they are in, EVE keeps
-- the look she has, a Stellar Closet look too. put answers at once and frame() puts the character on, after a cutscene
-- or a map load that came between. The tick asks again at its next pass.
-- FIGHT, copy of closet/head/wear.lua's Head.FIGHT: five re-puts within 15 s stop it until the next sbo character.
-- In Online (plan C S16, until the server change D8) no cutscene sets her aside and SB's own dress of a new EVE puts her
-- on again inside its call (event); the tick's SETTLE put stays for a new EVE with no event.
local UE=require('UEHelpers')
local U=require('core.unreal')
local Roster=require('characters.roster')
local Size=require('characters.size')
local Ahead=require('characters.ahead')
local valid,text,each=U.valid,U.text,U.each
local Wear={}
Wear.HAIRS={'SBHair','SBPonytail','SBPonytailShort'}
local HAIR='SBHair' -- The component a row's hair goes on.
Wear.FIGHT={puts=5,within=15}
-- A new EVE (a load, a respawn) is dressed by the game in steps after she appears (seen on 2026-12-03: two suits
-- within 2 s of the load). The character waits until her body path has not changed for SETTLE seconds. A body
-- the game puts on within GRACE seconds after that re-put counts as EVE's own look (the character goes on again).
Wear.SETTLE,Wear.GRACE=3,8
Wear.WAIT=3 -- s a character's files are waited for. Then the game thread loads them, which also tells a missing one.
Wear.UUID=3300000 -- LatentInfo UUIDs of their own (characters/ahead.lua names the others).

local function path_of(o) return text(o:GetFullName()):match('^%S+ (.+)$') end
local function name_of(path) return tostring(path):match('[^.]+$') end
local function mesh_path(c) local m=valid(c.SkeletalMesh); return m and path_of(m) or nil end
-- EVE's hairpin component, found by its name among EVE's own skeletal mesh components. Copy of closet/pin.lua's
-- Pin.NAME and Pin.find. The game finds it by the same FName (FUN_14203bca0, a SkeletalMeshComponent walk that also
-- takes child actors' components) and shows or hides it with bHidePonyTail through SetVisibility (0x14410dfb0, called
-- at 0x14203bd5e), which writes bVisible only. IsVisible (0x14410df80) is false while bHiddenInGame is set, whatever
-- bVisible says, so SetHiddenInGame(true) outlasts the game's show (read 2026-12-07, build 26123051). The find walks
-- EVE's components once an EVE: later calls take the kept one, checked by its path. A walk that fails is tried again
-- at the next call. A walk that finds none is logged once for that EVE.
Wear.PIN='ACC_HairPin'
local SKINNED='/Script/Engine.SkeletalMeshComponent'
local pin_kept -- {eve=<EVE's address>, c=<the component or false>, path=<its path>}: the last walk that ran.
local function pin_of(eve,log)
    local addr=U.address(eve)
    if pin_kept and pin_kept.eve==addr then
        if pin_kept.c==false then return nil end
        if valid(pin_kept.c) and path_of(pin_kept.c)==pin_kept.path then return pin_kept.c end
    end
    local found
    local ok=pcall(function()
        each(eve:K2_GetComponentsByClass(U.find(SKINNED)),function(_,c)
            c=not found and valid(c)
            if c and text(c:GetFName())==Wear.PIN then found=c end
        end)
    end)
    if not ok then return nil end
    pin_kept={eve=addr,c=found or false,path=found and path_of(found) or nil}
    if not found and log then
        log('no '..Wear.PIN..' among EVE\'s own components: her hairpin stays as the game shows it')
    end
    return found
end
-- EVE's sword (Blood Edge, CH_W_Sword_01 with its AnimBP on an SBSkeletalMeshComponent the game names at run time):
-- one component the game attaches to her body at weapon while drawn and at SC_SwordingPoint while sheathed (folded as
-- a hairpin in her hair). Measured in game with sbo closet probe 8 on 2026-12-07, twice in each state. Both names are
-- pak data (Show assets), not in the exe. It is found among her body's skeletal mesh children by those sockets
-- (SC_SwordingPoint first), so another sword skin is found too. A find that finds none is tried again after
-- SWORD.retry seconds. tick is EVisibilityBasedAnimTickOption: AlwaysTickPose 1, OnlyTickPoseWhenRendered 3 (enum table
-- 0x14665ff00). The game gives every mesh slot 3 (ASBCharacter::InitActor FUN_142121f40 -> FUN_142044340(this,3,1)),
-- so a hidden sword would stop its pose, its montages and their notifies: the fold or unfold would freeze.
Wear.SWORD={sheathed='SC_SwordingPoint',drawn='weapon',retry=2,always=1,game=3}
-- An asset by its game path: in memory, else LoadAsset (the cooked registry), else the asset registry helpers'
-- GetAsset (an asset of SBO's own pak zSBO_Characters_P, which the cooked registry does not list: LoadAsset alone
-- refused SBO_Kaya_Body in game on 2026-12-03). Copy of closet/dress.lua's resolve. nil when '' or not on this PC. An
-- object that still loads is never given: LoadAsset loads it through.
-- Measured in game (2026-12-21, frames of 104 to 290 ms the first time a suit showed on Lily, about 80 ms an asset of
-- that pak): StaticFindObject walks the object array for a path that is not in memory (25 to 35 ms), once before
-- LoadAsset and once after it. find goes by the engine's name hash (core/unreal.lua's object_at) once that can tell.
-- A load over Wear.SLOW s says what took the time (say: the log of the last Wear.new).
Wear.SLOW=0.016
local say=function() end
local function find(path)
    local ok,x,told=pcall(function() return U.object_at(path,U.controller()) end)
    if ok and told then return valid(x) end
    return valid(StaticFindObject(path))
end
local function load(path)
    if path==nil or path=='' then return nil end
    local a=find(path)
    if a and Ahead.done(a) then return a end
    local t0=os.clock()
    local ok,loaded=pcall(LoadAsset,path)
    local t1=os.clock()
    a=ok and valid(loaded) or find(path)
    local t2=os.clock()
    if not a then
        local got
        ok,got=pcall(function()
            local helpers=StaticFindObject('/Script/AssetRegistry.Default__AssetRegistryHelpers')
            return helpers:GetAsset({ObjectPath=FName(path)})
        end)
        a=ok and valid(got) or nil
    end
    local t3=os.clock()
    if t3-t0>Wear.SLOW then
        say(('%s loaded in %.1f ms: LoadAsset %.1f, find %.1f, registry %.1f'):format(name_of(path),(t3-t0)*1000,
            (t1-t0)*1000,(t2-t1)*1000,(t3-t2)*1000))
    end
    return a and Ahead.done(a) and a or nil
end
-- An AnimBP class by its path (..._C): in memory, else its Blueprint's package loaded, then the class looked up again
-- (closet/head/wear.lua's class_of). A cooked game has no Blueprint object, so loading it gives nothing back while its
-- package, the class with it, is loaded: the class is looked up whatever the load answered ("EVE_HR_Nier_03_AnimBP_C
-- is missing on this PC" in game on 2026-12-04 when this waited for an answer). nil when it is not on this PC.
local function class_of(path)
    if path==nil or path=='' then return nil end
    local c=find(path)
    if c and Ahead.done(c) then return c end
    load(path:sub(1,-3))
    return load(path)
end
-- row's assets, loaded: {body=, face=, physics=, hair=, anim=, hair_physics=, mats={<one per row.materials>}}, or nil
-- and which one is not on this PC.
local function assets(row)
    local h=row.hair or {}
    local a={body=load(row.body),face=load(row.face),physics=load(row.physics),hair=load(h.mesh),
        anim=class_of(h.anim),hair_physics=load(h.physics),mats={}}
    local need={{row.body,a.body},{row.face,a.face},{row.physics,a.physics},{h.mesh,a.hair},{h.anim,a.anim},
        {h.physics,a.hair_physics}}
    for i,m in ipairs(row.materials or {}) do
        a.mats[i]=load(m.path)
        need[#need+1]={m.path,a.mats[i]}
    end
    for _,x in ipairs(need) do
        if x[1] and not x[2] then return nil,name_of(x[1])..' is missing on this PC' end
    end
    return a
end
-- Which of row's assets is not on this PC, or nil: the pick through SB's equipment asks it (characters/front.lua).
function Wear.missing(row) return select(2,assets(row)) end
-- EVE and her components ({eve=, body=, face=, hairs={<name>=<component>}, pin=<ACC_HairPin or nil>}), or nil with no
-- EVE in the world.
local function parts(log)
    local eve=U.her(valid(UE.GetPlayer()))
    local body,face=eve and valid(eve.Mesh),eve and valid(eve.Mesh_Face)
    if not (body and face) then return nil end
    local hairs={}
    for _,n in ipairs(Wear.HAIRS) do hairs[n]=valid(eve[n]) end
    return {eve=eve,body=body,face=face,hairs=hairs,pin=pin_of(eve,log)}
end
-- EVE's look on p: {body=, face=, physics=<path or ''>, hidden={<hair name>=bool}, hair=<read_hair of SBHair>}.
-- The body's material overrides as the game set them for EVE's suit: some suits (the TypeB variants) are overrides on
-- the component. SetSkeletalMesh keeps them, so they would land on the character's slots by number (seen in game on
-- 2026-12-03: Tachy's body wore CH_P_EVE_46_TypeB's materials). overrides gives the 0-based slots that hold one now.
local function overrides(c)
    local out={}
    pcall(function() each(c.OverrideMaterials,function(index,m) if valid(m) then out[#out+1]=index-1 end end) end)
    return out
end
-- The overrides as data, read at once: {slot=, path=} for an asset, {slot=, dyn={parent=, scalars={{name,v}},
-- vectors={{name,{R,G,B,A}}}, textures={{name,path}}}} for a dynamic instance (made at run time, no path). Never the
-- objects: once taken off the body nothing holds a dynamic instance and the collector frees it. A later read of it
-- crashed the game in FName's text read (FUN_14293ea60, build 26123051, seen 2026-12-03 22:23). A nested dynamic
-- parent goes back to its first asset parent with the top instance's values.
local function snapshot(c)
    local out={}
    pcall(function()
        local mid=StaticFindObject('/Script/Engine.MaterialInstanceDynamic')
        each(c.OverrideMaterials,function(index,m)
            m=valid(m)
            if not m then return end
            local rec={slot=index-1}
            if mid and m:IsA(mid) then
                local base=valid(m.Parent)
                while base and base:IsA(mid) do base=valid(base.Parent) end
                local d={parent=base and path_of(base) or nil,scalars={},vectors={},textures={}}
                each(m.ScalarParameterValues,function(_,v)
                    d.scalars[#d.scalars+1]={text(U.value_of(v.ParameterInfo).Name),v.ParameterValue}
                end)
                each(m.VectorParameterValues,function(_,v)
                    local c4=U.value_of(v.ParameterValue)
                    d.vectors[#d.vectors+1]={text(U.value_of(v.ParameterInfo).Name),{R=c4.R,G=c4.G,B=c4.B,A=c4.A}}
                end)
                each(m.TextureParameterValues,function(_,v)
                    local t=valid(v.ParameterValue)
                    d.textures[#d.textures+1]={text(U.value_of(v.ParameterInfo).Name),t and path_of(t) or nil}
                end)
                rec.dyn=d
            else rec.path=path_of(m) end
            out[#out+1]=rec
        end)
    end)
    return out
end
-- One kept override for the log, so a look kept with mix can be written down as a fixed outfit.
local function said(rec)
    if not rec.dyn then return tostring(rec.path) end
    local values={}
    for _,x in ipairs(rec.dyn.scalars) do values[#values+1]=x[1]..'='..tostring(x[2]) end
    for _,x in ipairs(rec.dyn.vectors) do
        values[#values+1]=string.format('%s=(%.4g,%.4g,%.4g,%.4g)',x[1],x[2].R,x[2].G,x[2].B,x[2].A)
    end
    for _,x in ipairs(rec.dyn.textures) do values[#values+1]=x[1]..'='..tostring(x[2]) end
    return 'dynamic of '..tostring(rec.dyn.parent)..' {'..table.concat(values,'; ')..'}'
end
-- The kept overrides put back on the body: an asset by its path, a dynamic instance made again from its parent
-- (CreateDynamicMaterialInstance with FName('None'), then its values; the calls closet/colour.lua reads in Ghidra).
local function put_back(c,mats)
    for _,rec in ipairs(mats or {}) do
        if rec.dyn then
            local parent=load(rec.dyn.parent)
            local mid=parent and valid(c:CreateDynamicMaterialInstance(rec.slot,parent,FName('None')))
            if mid then
                for _,x in ipairs(rec.dyn.scalars) do mid:SetScalarParameterValue(FName(x[1]),x[2]) end
                for _,x in ipairs(rec.dyn.vectors) do mid:SetVectorParameterValue(FName(x[1]),x[2]) end
                for _,x in ipairs(rec.dyn.textures) do
                    local t=load(x[2])
                    if t then mid:SetTextureParameterValue(FName(x[1]),t) end
                end
            end
        else
            local m=load(rec.path)
            if m then c:SetMaterial(rec.slot,m) end
        end
    end
end
-- SBHair's look: {mesh=, anim=, physics= (paths, '' for none), rotation={Pitch=, Yaw=, Roll=}, location={X=, Y=, Z=},
-- mats= (snapshot of its material overrides)}.
local function read_hair(c)
    local anim,physics=valid(c.AnimClass),valid(c.PhysicsAssetOverride)
    local r,l=U.value_of(c.RelativeRotation),U.value_of(c.RelativeLocation)
    return {mesh=mesh_path(c) or '',anim=anim and path_of(anim) or '',physics=physics and path_of(physics) or '',
        rotation=r and {Pitch=r.Pitch,Yaw=r.Yaw,Roll=r.Roll} or nil,location=l and {X=l.X,Y=l.Y,Z=l.Z} or nil,
        mats=snapshot(c)}
end
-- Every row: Raven's heads are in the tries only (Roster.all).
local function is_roster_hair(path)
    for _,id in ipairs(Roster.all) do
        local h=Roster.get(id).hair
        if h and h.mesh==path then return true end
    end
    return false
end
local function is_roster_face(path)
    for _,id in ipairs(Roster.all) do if Roster.get(id).face==path then return true end end
    return false
end
-- SBHair's kept look h back, only while it wears a roster row's hair: a hair the game put on since stays. Raises when
-- a call fails or a kept asset does not load. SetPhysicsAsset(nil) clears the override, SetAnimClass(nil) the class.
local function hair_back(c,h)
    if not (c and h and is_roster_hair(mesh_path(c))) then return end
    c:SetSkeletalMesh(h.mesh~='' and assert(load(h.mesh),name_of(h.mesh)..' cannot be loaded') or nil,true)
    c:SetAnimClass(h.anim~='' and assert(class_of(h.anim),name_of(h.anim)..' cannot be loaded') or nil)
    c:SetPhysicsAsset(load(h.physics),true)
    if h.rotation then c:K2_SetRelativeRotation(h.rotation,false,{},false) end
    -- USceneComponent.K2_SetRelativeLocation (name 0x146648868, build 26123051), as closet/ui/lights.lua calls it.
    if h.location then c:K2_SetRelativeLocation(h.location,false,{},false) end
    for _,slot in ipairs(overrides(c)) do c:SetMaterial(slot,nil) end
    put_back(c,h.mats) -- EVE's hair materials as the game had made them.
end
-- The same loads, reads and material writes for SB's menu stage (characters/stage.lua). The hairpin find, the hair
-- test and SBHair's give-back serve the face hook's rule (characters/face.lua).
Wear.load,Wear.class_of,Wear.read_hair,Wear.snapshot,Wear.put_back=load,class_of,read_hair,snapshot,put_back
Wear.find=find -- An asset in memory, or nil: never a load.
Wear.pin_of,Wear.is_roster_hair,Wear.hair_back=pin_of,is_roster_hair,hair_back
-- The slots of c that hold a material of own ({['<slot>=<path>']=true}), as itself or as the first asset parent of a
-- dynamic instance: {[slot]=true}.
local function slots_with(c,own)
    local hits={}
    pcall(function()
        local mid=StaticFindObject('/Script/Engine.MaterialInstanceDynamic')
        each(c.OverrideMaterials,function(index,m)
            m=valid(m)
            while m and mid and m:IsA(mid) do m=valid(m.Parent) end
            if m and own[(index-1)..'='..path_of(m)] then hits[index-1]=true end
        end)
    end)
    return hits
end
-- The roster rows' own materials (a row's materials field) taken off the body's slots that still hold them: a
-- material the game put on a slot since stays. Returns the slots cleared ({[slot]=true}).
local function roster_mats_off(c)
    local own={}
    for _,id in ipairs(Roster.all) do
        for _,m in ipairs(Roster.get(id).materials or {}) do own[m.slot..'='..m.path]=true end
    end
    local hits=slots_with(c,own)
    for slot in pairs(hits) do c:SetMaterial(slot,nil) end
    return hits
end
-- Whether c still holds the first of row's own materials. nil for a row without one.
local function holds(c,row)
    local m=row.materials and row.materials[1]
    if not m then return nil end
    return slots_with(c,{[m.slot..'='..m.path]=true})[m.slot]==true
end
-- Whether p shows row. The body of a suit row is EVE's own suit too: there the row's face or its material tells.
local function shows(p,row)
    if mesh_path(p.body)~=row.body then return false end
    return not row.suit or mesh_path(p.face)==row.face or holds(p.body,row)==true
end
-- The kept overrides on the slots in slots.
local function on_slots(mats,slots)
    local out={}
    for _,rec in ipairs(mats or {}) do if slots[rec.slot] then out[#out+1]=rec end end
    return out
end
local function read(p)
    local physics=valid(p.body.PhysicsAssetOverride)
    local k={body=mesh_path(p.body),face=mesh_path(p.face),physics=physics and path_of(physics) or '',hidden={},
        mats=snapshot(p.body),face_hidden=p.face.bHiddenInGame==true}
    for n,c in pairs(p.hairs) do k.hidden[n]=c.bHiddenInGame==true end
    if p.hairs[HAIR] then k.hair=read_hair(p.hairs[HAIR]) end
    k.pin_hidden=p.pin~=nil and p.pin.bHiddenInGame==true
    return k
end
-- The kept look on p; with_body false leaves the body the game put on with the physics asset it set for it
-- (ASBCharacter::SetMeshInfo, 0x1420c0ba0, sets one through vtable +0x908, the SetPhysicsAsset that the exec thunk
-- 0x14492aea0 calls). Raises when a call fails.
local function give_back(p,k,with_body)
    if with_body~=false then
        p.body:SetSkeletalMesh(assert(load(k.body),name_of(k.body)..' cannot be loaded'),true)
        p.body:SetPhysicsAsset(load(k.physics),true) -- nil clears the override: the body's own physics asset.
    end
    -- A row's own materials off the body, the game's body included: SetSkeletalMesh keeps overrides.
    local cleared=roster_mats_off(p.body)
    if with_body~=false then
        -- The suit's overrides again, unless they never left (mix keeps them on, k.mixed). Under mix a row's own
        -- materials took the slots they share: those slots get the suit's overrides back.
        pcall(put_back,p.body,k.mixed and on_slots(k.mats,cleared) or k.mats)
    end
    p.face:SetSkeletalMesh(assert(load(k.face),name_of(k.face)..' cannot be loaded'),true)
    p.face:SetHiddenInGame(k.face_hidden==true,false)
    hair_back(p.hairs[HAIR],k.hair)
    for n,c in pairs(p.hairs) do c:SetHiddenInGame(k.hidden[n]==true,false) end
    if p.pin then p.pin:SetHiddenInGame(k.pin_hidden==true,false) end
end

-- The kept overrides as one field: records joined by '|'. An asset is <slot>=<path>. A dynamic instance is
-- <slot>~<parent>, then ~s:<name>:<value>, ~v:<name>:<R>,<G>,<B>,<A> and ~t:<name>:<path> per value.
local function num(x) return string.format('%.9g',x) end
function Wear.mats_text(mats)
    local out={}
    for _,rec in ipairs(mats or {}) do
        if rec.dyn then
            local f={rec.slot..'~'..(rec.dyn.parent or '')}
            for _,x in ipairs(rec.dyn.scalars) do f[#f+1]='s:'..x[1]..':'..num(x[2]) end
            for _,x in ipairs(rec.dyn.vectors) do
                local c=x[2]
                f[#f+1]='v:'..x[1]..':'..num(c.R)..','..num(c.G)..','..num(c.B)..','..num(c.A)
            end
            for _,x in ipairs(rec.dyn.textures) do f[#f+1]='t:'..x[1]..':'..(x[2] or '') end
            out[#out+1]=table.concat(f,'~')
        else out[#out+1]=rec.slot..'='..tostring(rec.path) end
    end
    return table.concat(out,'|')
end
-- mats_text read back; a record it cannot read is left out.
function Wear.mats_of(field)
    local out={}
    for r in (field or ''):gmatch('[^|]+') do
        local slot,p=r:match('^(%d+)=(.+)$')
        if slot then out[#out+1]={slot=tonumber(slot),path=p}
        else
            local parts={}
            for x in (r..'~'):gmatch('([^~]*)~') do parts[#parts+1]=x end
            slot=tonumber(parts[1] or '')
            if slot then
                local d={parent=parts[2]~='' and parts[2] or nil,scalars={},vectors={},textures={}}
                for i=3,#parts do
                    local kind,name,v=parts[i]:match('^(%a):([^:]*):(.*)$')
                    if kind=='s' then d.scalars[#d.scalars+1]={name,tonumber(v)}
                    elseif kind=='v' then
                        local R,G,B,A=v:match('^([^,]+),([^,]+),([^,]+),([^,]+)$')
                        if R then
                            d.vectors[#d.vectors+1]={name,{R=tonumber(R),G=tonumber(G),B=tonumber(B),A=tonumber(A)}}
                        end
                    elseif kind=='t' then d.textures[#d.textures+1]={name,v~='' and v or nil} end
                end
                out[#out+1]={slot=slot,dyn=d}
            end
        end
    end
    return out
end
-- SBHair's look (read_hair) as six fields, and back (nil for no mesh): mesh, AnimBP class, physics asset, rotation
-- (Pitch,Yaw,Roll), location (X,Y,Z), material overrides (mats_text). sbo-character.txt and the face hook's store
-- (characters/face.lua) hold them.
function Wear.hair_fields(h)
    local r,l=h.rotation,h.location
    return {h.mesh,h.anim,h.physics,r and (r.Pitch..','..r.Yaw..','..r.Roll) or '',
        l and (l.X..','..l.Y..','..l.Z) or '',Wear.mats_text(h.mats)}
end
function Wear.hair_of(f)
    if (f[1] or '')=='' then return nil end
    local pitch,yaw,roll=(f[4] or ''):match('^([^,]+),([^,]+),([^,]+)$')
    local x,y,z=(f[5] or ''):match('^([^,]+),([^,]+),([^,]+)$')
    return {mesh=f[1],anim=f[2] or '',physics=f[3] or '',rotation=pitch
        and {Pitch=tonumber(pitch),Yaw=tonumber(yaw),Roll=tonumber(roll)} or nil,
        location=x and {X=tonumber(x),Y=tonumber(y),Z=tonumber(z)} or nil,mats=Wear.mats_of(f[6])}
end

-- o: log (the [CH] lines), store (sbo-character.txt through link.store), status (the link's status line),
-- closet_worn (Stellar Closet has a look on EVE), wear_worn (a sbo wear suit is on her body), clock (seconds), size
-- (characters/size.lua's object, made here when nil), online (true in Online: event() re-puts there and a cutscene
-- sets her aside nowhere, plan C S16; nil: never), plan_c (optional: true and the roster id the face hook's rule says
-- is on her slot 0, nil for none, while plan C owns her look in Coop; false in Online, where this file's wear holds).
-- While plan C owns her look, worn() and frame() answer from it and sword() finds her sword each tick (S19).
-- sbo-character.txt: the id, EVE's body path, face path, physics asset path ('' for none) and one 0 or 1 per hair
-- component in Wear.HAIRS order (1: hidden), 'mix' or '', then SBHair's kept mesh, AnimBP class, physics asset,
-- rotation (Pitch,Yaw,Roll) and location (X,Y,Z), all '' for a row without hair, then the body's kept material
-- overrides (mats_text), then 1 when Mesh_Face was hidden, then SBHair's kept material overrides (mats_text, '' for a
-- row without hair), then 1 when ACC_HairPin was hidden, tab-separated. A file without the last field (written before
-- it) gives the hairpin back shown.
function Wear.new(o)
    local log=o.log
    say=log or say
    local store=o.store or {save=function() return true end,load=function() end,clear=function() end}
    local clock=o.clock or os.clock
    local status=o.status or function() end
    local closet_worn=o.closet_worn or function() end
    local wear_worn=o.wear_worn or function() end
    local online=o.online or function() return false end
    local plan_c=o.plan_c or function() return false end
    local size=o.size or Size.new()
    local self={}
    local choice -- The roster id chosen, nil for none.
    local kept -- EVE's look while a character is chosen.
    local at -- The address of the body component that wears the character; nil while she is not on.
    local aside,foreign -- Why she is not on: 'cutscene', 'game' (foreign: the body it put) or 'outside'.
    local fights,stopped,restored={},false,false
    -- The body path a new EVE shows, since when, on which body component; the end of the grace after a re-put.
    local seen,seen_at,seen_on,grace=nil,0,nil,0
    local mixed=false -- sbo character <name> mix: EVE's suit overrides stay on the character's body.
    local asked -- {id=, mix=, at=<clock>, body=<body address>}: the put whose files still load, nil for none.
    local ready=Ahead.new({clock=clock,log=log,wait=Wear.WAIT,uuid=Wear.UUID,
        actor=function() return UE.GetPlayer() end}).ready
    -- Whether what row wears is loaded (EVE's kept face, physics asset and hair where the row has none).
    local function in_memory(row)
        local h,paths=row.hair or kept and kept.hair or {},{row.body}
        for _,path in pairs({row.face or kept and kept.face,row.physics or kept and kept.physics,h.mesh,h.anim,
            h.physics}) do
            if path~='' then paths[#paths+1]=path end
        end
        for _,m in ipairs(row.materials or {}) do paths[#paths+1]=m.path end
        return ready(paths)
    end
    -- EVE's sword: {eve=<EVE's address>, c=<the component or false>, path=, at=<clock of the find>}. sword_hid:
    -- frame() hid it. tick_was: its anim tick option before frame() set AlwaysTickPose. sword_seen: a find ran in this
    -- Lua load.
    local sword,sword_hid,tick_was,sword_seen={},false,nil,false
    -- The sword shown again with the game's anim tick option, unless the game wrote another one since.
    local function sword_show()
        local c=sword_hid and valid(sword.c)
        if c then
            c:SetHiddenInGame(false,false)
            if tick_was~=nil and c.VisibilityBasedAnimTickOption==Wear.SWORD.always then
                c.VisibilityBasedAnimTickOption=tick_was
            end
        end
        sword_hid,tick_was=false,nil
    end
    -- While hidden by us the sword keeps its pose ticking (Wear.SWORD's tick), also after the game wrote its own
    -- option.
    local function keep_ticking(c)
        local now=c.VisibilityBasedAnimTickOption
        if now~=Wear.SWORD.always then tick_was=now; c.VisibilityBasedAnimTickOption=Wear.SWORD.always end
    end
    -- The sword on p: the kept one for this EVE while its path holds, else one walk of her skeletal mesh components. A
    -- walk that raises is tried again at the next call. A miss is logged once for each EVE.
    local function sword_find(p)
        local addr=U.address(p.eve)
        if sword.eve==addr then
            if sword.c and valid(sword.c) and path_of(sword.c)==sword.path then return end
            if sword.c==false and clock()-sword.at<Wear.SWORD.retry then return end
        end
        local sheathed,drawn
        local body=U.address(p.body)
        local ok=pcall(function()
            each(p.eve:K2_GetComponentsByClass(U.find(SKINNED)),function(_,c)
                c=not sheathed and valid(c)
                if not c then return end
                local parent=valid(c:GetAttachParent())
                if not (parent and U.address(parent)==body) then return end
                local socket=text(c:GetAttachSocketName())
                if socket==Wear.SWORD.sheathed then sheathed=c
                elseif socket==Wear.SWORD.drawn and not drawn then drawn=c end
            end)
        end)
        if not ok then return end
        local found=sheathed or drawn
        if not sword_seen then
            -- The first find of a Lua load under a row: a sword already hidden is the earlier load's hide (the game's
            -- own weapon hide, WeaponForceHide 0x1426852e0, writes bVisible only), with the game's tick option to give
            -- back.
            sword_seen=true
            sword_hid=found~=nil and found.bHiddenInGame==true
            tick_was=sword_hid and found.VisibilityBasedAnimTickOption==Wear.SWORD.always and Wear.SWORD.game or nil
        elseif sword.eve~=addr or sword.c~=found then
            sword_hid,tick_was=false,nil -- Another EVE's sword, or none: nothing of ours is on it.
        end
        if not found and sword.eve~=addr then
            log('no sword at '..Wear.SWORD.sheathed..' or '..Wear.SWORD.drawn..' on EVE: it stays as the game shows it')
        end
        sword={eve=addr,c=found or false,path=found and path_of(found) or nil,at=clock()}
    end
    local function line(id,k)
        local bits={}
        for i,n in ipairs(Wear.HAIRS) do bits[i]=k.hidden[n] and '1' or '0' end
        local f={id,k.body or '',k.face or '',k.physics,table.concat(bits),mixed and 'mix' or ''}
        local h=Roster.get(id).hair and k.hair and Wear.hair_fields(k.hair) or {}
        for i=1,5 do f[6+i]=h[i] or '' end
        f[12]=Wear.mats_text(k.mats)
        f[13]=k.face_hidden and '1' or ''
        f[14]=h[6] or ''
        f[15]=k.pin_hidden and '1' or ''
        return table.concat(f,'\t')
    end
    -- The file's id and kept look, once a Lua load.
    local function restore()
        if restored then return end
        restored=true
        local f={}
        for x in ((store.load() or '')..'\t'):gmatch('([^\t]*)\t') do f[#f+1]=x end
        if (f[1] or '')=='' then return end
        if not Roster.get(f[1]) then
            store.clear()
            log('sbo-character.txt: unknown character '..f[1]..', dropped')
            return
        end
        choice,kept=f[1],{body=f[2],face=f[3],physics=f[4] or '',hidden={}}
        for i,n in ipairs(Wear.HAIRS) do kept.hidden[n]=(f[5] or ''):sub(i,i)=='1' end
        mixed=f[6]=='mix'
        kept.mixed,kept.mats,kept.face_hidden,kept.pin_hidden=mixed,Wear.mats_of(f[12]),f[13]=='1',f[15]=='1'
        kept.hair=Wear.hair_of({f[7],f[8],f[9],f[10],f[11],f[14]})
        log('sbo-character.txt: '..choice..' goes on again once EVE is in the world')
    end
    local function theater()
        local f=(status() or ''):match('theater=(%S+)')
        return f and f~='none' and f~='fault' and f or nil
    end
    local function shows_a_row(p)
        for _,id in ipairs(Roster.all) do if shows(p,Roster.get(id)) then return true end end
        return false
    end
    -- row on p. EVE's look is read first, unless the character is on these components already or their body still
    -- shows a character from an earlier Lua load (the file's kept look then). Every asset is loaded and the file
    -- written before anything changes. A failing call gives EVE's look back. Returns ok, why.
    local function wear(p,row)
        local a,gone=assets(row)
        if not a then return false,gone end
        if row.hair and not p.hairs[HAIR] then return false,'EVE has no '..HAIR..' for '..row.name.."'s hair" end
        local was,sized,said=size.on()
        if row.resize then sized,said=size.apply(valid(a.body.Skeleton))
        else sized,said=size.restore() end
        if not sized then return false,row.name..': '..said end
        if row.resize then log(row.id..': '..said) end
        local addr=U.address(p.body)
        local k=kept
        if at~=addr and not (kept and shows_a_row(p)) then
            k=read(p)
            -- SBHair still wears a row's hair (the game put a body on, then a Lua reload): EVE's is the file's.
            if k.hair and is_roster_hair(k.hair.mesh) then k.hair=kept and kept.hair end
        end
        -- A file of a row without hair (a Lua reload under Tachy, then Kaya): SBHair still shows EVE's own.
        if not k.hair and p.hairs[HAIR] and not is_roster_hair(mesh_path(p.hairs[HAIR])) then
            k.hair=read_hair(p.hairs[HAIR])
        end
        local saved,why=store.save(line(row.id,k))
        if saved==false then
            -- The size as it was before this call: on for a resized character still worn, off for EVE.
            if was and not size.on() then
                local back,line=size.apply(was)
                if not back then log(row.id..': real size not put back: '..line) end
            elseif not was and size.on() then size.restore() end
            return false,'sbo-character.txt not written ('..tostring(why)..')'
        end
        k.mixed=mixed -- Whether the suit's overrides stay on the body: give_back puts them again only when they left.
        local ok,e=pcall(function()
            p.body:SetSkeletalMesh(a.body,true)
            -- Her own materials, unless mix: the suit's overrides off (k.mats, given back by give_back).
            if not mixed then for _,slot in ipairs(overrides(p.body)) do p.body:SetMaterial(slot,nil) end
            else put_back(p.body,on_slots(k.mats,roster_mats_off(p.body))) end -- Another row's own materials off.
            -- The row's own materials on its slots, over the mesh's (and under mix over the suit's).
            for i,m in ipairs(row.materials or {}) do p.body:SetMaterial(m.slot,a.mats[i]) end
            -- No face of her own: EVE's kept face (another row's may be on), hidden under hide_face.
            p.face:SetSkeletalMesh(a.face or assert(load(k.face),name_of(k.face)..' cannot be loaded'),true)
            p.face:SetHiddenInGame(row.hide_face==true or k.face_hidden==true,false)
            p.body:SetPhysicsAsset(a.physics or load(k.physics),true)
            local c=p.hairs[HAIR]
            if row.hair then
                c:SetSkeletalMesh(a.hair,true)
                -- The row's hair in its own materials. The game dresses SBHair as each part (ASBCharacter::SetMeshInfo
                -- 0x1420c0ba0: OverrideMaterials at +0x538 emptied at 0x1420c12ec, the mesh set through vtable +0x910
                -- at 0x1420c1309, then vtable +0x5a0 for each slot of the mesh at 0x1420c1818; in vtable 0x145c7cfa0,
                -- the menu stage's, that slot is FUN_1440e9210: a dynamic instance of the slot's material). Seen in game
                -- on 2026-12-05: SetSkeletalMesh keeps the overrides, so the row's hair showed EVE's hair material on
                -- its own layout (EVE's colour, strands missing). Build 26123051.
                for _,slot in ipairs(overrides(c)) do c:SetMaterial(slot,nil) end
                c:SetAnimClass(a.anim)
                c:SetPhysicsAsset(a.hair_physics,true) -- nil: none, as the row's hair has.
                c:K2_SetRelativeRotation(row.hair.rotation,false,{},false)
                c:K2_SetRelativeLocation(row.hair.location,false,{},false)
            else hair_back(c,k.hair) end -- Another row's hair (Kaya, then Tachy): EVE's own back.
            for n,c in pairs(p.hairs) do
                local hide=row.hide_hair or k.hidden[n]==true
                if n==HAIR and row.hair then hide=false end
                c:SetHiddenInGame(hide,false)
            end
            if p.pin then p.pin:SetHiddenInGame(true,false) end -- EVE's own hairpin: no row wears it.
        end)
        if not ok then
            local back,missed=pcall(give_back,p,k)
            local _,unsized=size.restore()
            choice,kept,at,aside=nil,nil,nil,nil
            if back then store.clear() end -- Else the next Lua load tries again.
            log(string.format('%s failed: %s; %s; %s',row.id,tostring(e),back and "EVE's own look back"
                or "EVE's own look not given back: "..tostring(missed),unsized))
            return false,'EVE could not play as '..row.name..': '..tostring(e)
        end
        choice,kept,at,aside,foreign=row.id,k,addr,nil,nil
        return true
    end
    -- mix true: EVE's suit materials stay on the character's body (sbo character <name> mix). waited: the files were
    -- waited for already. Returns ok, the line and what self.set_aside gave (characters/front.lua: a Stellar Closet
    -- look taken off EVE, only once the character can go on).
    local function put(id,mix,waited)
        asked=nil
        restore()
        local row=Roster.get(id)
        if not row then return false,'no character '..tostring(id) end
        if wear_worn() then return false,"a sbo wear suit is on: sbo wear off suit gives the game's back first" end
        if theater() then return false,'a cutscene plays: sbo character works again after it' end
        local p=parts(log)
        if not p then return false,'no EVE in the world' end
        if not waited and not in_memory(row) then
            asked={id=id,mix=mix,at=clock(),body=U.address(p.body)}
            return true,'EVE plays as '..row.name..' once her files are loaded. sbo character off stops it.'
        end
        local took,why_not
        if self.set_aside then took,why_not=self.set_aside() end
        if took==false or closet_worn() then
            return false,'Stellar Closet has a look on EVE: sbo closet off gives her own look back first'
                ..(why_not and ' ('..tostring(why_not)..')' or ''),took
        end
        local was_mixed=mixed
        mixed=mix==true
        local ok,why=wear(p,row)
        if not ok then
            mixed=was_mixed
            if not waited then log('put '..id..' refused: '..why) end -- Else frame() logs it.
            return false,why,took
        end
        stopped,fights=false,{}
        sword_find(p)
        for _,rec in ipairs(kept.mats or {}) do
            log(string.format('%s: suit material slot %d: %s',id,rec.slot,said(rec)))
        end
        log(string.format('put %s%s: %s, %s (was %s, %d suit material override(s) %s)',id,mixed and ' mix' or '',
            name_of(row.body),row.face and name_of(row.face) or 'no face',name_of(kept.body),#(kept.mats or {}),mixed and 'kept' or 'taken off'))
        return true,'EVE plays as '..row.name..(mixed and ' in her suit\'s materials' or '')
            ..'. sbo character off gives her own look back.',took
    end
    function self.put(id,mix) return put(id,mix) end
    -- EVE's kept look back when her body still shows the character; the file goes once it is. A character whose files
    -- still load does not go on.
    function self.off()
        pcall(sword_show) -- Before anything else: sbo off stops frame() too.
        local loading=asked and Roster.get(asked.id)
        asked=nil
        -- Plan C owns her look (Coop, SB's own saves): this wear put nothing on her, its file waits for Online.
        if plan_c() then return true,'No character is worn.' end
        restore()
        if not choice then
            return true,loading and loading.name.." is off: EVE's own look is back." or 'No character is worn.'
        end
        local row=Roster.get(choice)
        local p=parts(log)
        local said,ok,why='nothing to give back',true,nil
        if p and kept and shows(p,row) then
            ok,why=pcall(give_back,p,kept)
            said=ok and "EVE's own look back" or 'not given back: '..tostring(why)
        end
        local sized,unsized=size.restore()
        log('off '..choice..': '..said..'; '..unsized)
        if not ok then return false,row.name..' is off: EVE\'s own look not given back: '..tostring(why) end
        store.clear()
        choice,kept,at,aside,foreign,stopped,mixed=nil,nil,nil,nil,nil,false,false
        if not sized then return false,row.name.." is off: EVE's own look is back; "..unsized end
        return true,row.name.." is off: EVE's own look is back."
    end
    function self.tick()
        restore()
        if not choice or stopped then return end
        local p=parts(log)
        if not p then return end -- A load or the title: she waits for EVE.
        local row=Roster.get(choice)
        local addr,body=U.address(p.body),mesh_path(p.body)
        local scene=theater()
        if scene and not online() then -- In Online she stays in the camp chair and in cutscenes (D6, D8).
            if shows(p,row) then give_back(p,kept)
            elseif at==addr then give_back(p,kept,false) end -- The game put a body on in the same tick: hers stays.
            at=nil
            if aside~='cutscene' then aside='cutscene'; log('aside for a cutscene ('..scene..')') end
            return
        end
        local why
        local waited=false -- Her files were waited for in this pass.
        if at==addr then
            -- The game put on the suit that is a suit row's body: same mesh, the row's material gone.
            local again=row.suit and body==row.body and holds(p.body,row)==false
            if body==row.body and not again then
                -- The game's own show writes bVisible only. Other code that clears bHiddenInGame: hidden again.
                if p.pin and p.pin.bHiddenInGame~=true then p.pin:SetHiddenInGame(true,false) end
                sword_find(p)
                return
            end
            if again or body==kept.body or clock()<grace then -- She goes on again below: nothing changes before.
                if not in_memory(row) then return end
                waited=true
            end
            at=nil
            give_back(p,kept,false) -- The game put a body on: hers stays.
            if again then why='the game put on '..name_of(body)..' itself'
            elseif body~=kept.body and clock()<grace then
                why='the game dressed EVE after the load' -- Her own look now: the re-put below reads it.
            elseif body~=kept.body then
                foreign=body
                if closet_worn() or wear_worn() then
                    aside='outside'
                    log('aside until sbo character '..choice..': EVE wears '..name_of(body))
                else
                    aside='game'
                    log('aside: the game put '..name_of(body)..' on EVE; '..choice
                        .." comes back when EVE's own body does")
                end
                return
            else why="EVE's own body is back" end
        elseif (aside=='game' or aside=='outside') and body==row.body then
            -- The character's body handed back (sbo wear off, a closet mix off): face and hair go on again.
            if closet_worn() or wear_worn() then return end
            why=row.name.."'s body is back"
        elseif aside=='game' then
            if body==foreign then return end
            if body~=kept.body then
                aside='outside'
                log('aside until sbo character '..choice..': EVE wears '..name_of(body))
                return
            end
            why="EVE's own body is back"
        elseif aside=='outside' then return
        elseif aside=='cutscene' then why='the cutscene ended'
        else
            why=at and 'a new EVE' or 'sbo-character.txt'
            -- Wait for the game to finish dressing the new EVE: her body path unchanged for SETTLE seconds, counted
            -- again for each new EVE (B2: a path seen on an earlier EVE skipped the wait). In Online event() puts her
            -- on at SB's own dress first; this is the way when no event comes.
            local t=clock()
            if body~=seen or addr~=seen_on then seen,seen_at,seen_on=body,t,addr end
            if t-seen_at<Wear.SETTLE then in_memory(row); return end -- Her files load meanwhile.
        end
        if not waited and not in_memory(row) then return end
        local now=clock()
        -- A load and the game's dressing in its grace are no fight: the Online entry loads twice in a few seconds.
        if why~='a new EVE' and why~='the game dressed EVE after the load' then
            fights[#fights+1]=now
            while now-fights[1]>Wear.FIGHT.within do table.remove(fights,1) end
            if #fights>=Wear.FIGHT.puts then
                stopped,at,fights=true,nil,{}
                log('something outside keeps changing her body: '..choice..' stops until sbo character '..choice)
                return
            end
        end
        if closet_worn() or wear_worn() then
            aside,at='outside',nil
            log('aside until sbo character '..choice..': EVE wears '..tostring(name_of(body)))
            return
        end
        local ok,e=wear(p,row)
        if ok then sword_find(p) end
        if ok and (why=='a new EVE' or why=='sbo-character.txt') then grace=clock()+Wear.GRACE end
        if ok then log(choice..' on again ('..why..')')
        elseif choice then aside,at='outside',nil; log(choice..' not on again ('..why..'): '..tostring(e)) end
    end
    -- SB's own parts on p into kept: each of the body, the face and SBHair that holds no roster row's asset now, as SB
    -- has just dressed it.
    local function refresh(p)
        local body=mesh_path(p.body)
        if body and not shows_a_row(p) then
            local physics=valid(p.body.PhysicsAssetOverride)
            kept.body,kept.physics,kept.mats=body,physics and path_of(physics) or '',snapshot(p.body)
        end
        local face=mesh_path(p.face)
        if face and not is_roster_face(face) then kept.face=face end
        local c=p.hairs[HAIR]
        if c and not is_roster_hair(mesh_path(c)) then kept.hair=read_hair(c) end
    end
    -- Online (D8, plan C S16): each SB slot event of the local pawn (characters/face.lua's NotifyBP_SetMesh post-hook,
    -- run inside SB's dress call). On a new EVE, and on the same EVE within GRACE of that put, the character goes on
    -- again there, so no frame shows EVE and no aside sends realm look 0 (B1, B6). EVE's look is read from the parts SB
    -- has just dressed, not after SETTLE (B2, the headless EVE of #235). After GRACE an SB dress is a menu equip: the
    -- tick sets her aside as before (B3 until the server change). No fight is counted: a load is none.
    function self.event()
        if not (online() and choice) or stopped or aside or closet_worn() or wear_worn() then return end
        local p=parts(log)
        if not p then return end
        local new=at~=U.address(p.body)
        if not new and clock()>=grace then return end
        if not new then refresh(p) end
        local ok,e=wear(p,Roster.get(choice))
        if not ok then
            aside,at='outside',nil
            return log(choice..' not on again at SB\'s dress: '..tostring(e))
        end
        if new then grace=clock()+Wear.GRACE end
        sword_find(p)
        log(choice..' on again at SB\'s dress'..(new and ' of a new EVE' or ''))
    end
    -- sbo off: off under a guard.
    function self.stop()
        local ok,e=pcall(self.off)
        if not ok then log('stop: '..tostring(e)) end
    end
    function self.status()
        restore()
        if asked then return true,'sbo character: '..asked.id..', loading' end
        if not choice then return true,'sbo character: none. sbo character list names the characters.' end
        local state=at and 'worn' or stopped and 'stopped: something outside kept changing her body'
            or aside=='cutscene' and 'aside for a cutscene'
            or aside=='game' and 'aside while the game shows '..name_of(foreign)
            or aside=='outside' and 'aside until sbo character '..choice or 'waiting for EVE in the world'
        return true,'sbo character: '..choice..(mixed and ' mix' or '')..', '..state
    end
    -- sbo character probe: what the game does with the worn body now, for the log. How many BoneTree slots of the
    -- body's skeleton hold AnimationScaled (2), and the bone lengths the animation gives (world distances between
    -- joints from GetSocketLocation: thigh = Thigh to Calf, calf = Calf to Foot, upper arm = UpperArm to Forearm) with
    -- the pelvis height over Root. The lengths are the worn mesh's when the real size works, EVE's when it does not.
    -- Then the class of the body's PostProcessAnimInstance, its bDisablePostProcessBlueprint and the class of SBHair's
    -- AnimScriptInstance (reflected properties of USkeletalMeshComponent, UE 4.26 SkeletalMeshComponent.h): 'none'
    -- for no instance, '?' when the read fails.
    function self.probe()
        local p=parts(log)
        if not p then return false,'no EVE in the world' end
        local mesh=valid(p.body.SkeletalMesh)
        local sk=mesh and valid(mesh.Skeleton)
        local scaled,slots='?','?'
        if sk then
            pcall(function()
                local tree=U.value_of(sk.BoneTree)
                local n,k=tree:GetArrayNum(),0
                for i=1,n do if U.value_of(tree[i].TranslationRetargetingMode)==2 then k=k+1 end end
                scaled,slots=k,n
            end)
        end
        local function at(bone)
            local ok,v=pcall(function() return U.value_of(p.body:GetSocketLocation(FName(bone))) end)
            return ok and v and {v.X,v.Y,v.Z} or nil
        end
        local function far(a,b)
            local x,y=at(a),at(b)
            if not (x and y) then return '?' end
            return string.format('%.1f',math.sqrt((x[1]-y[1])^2+(x[2]-y[2])^2+(x[3]-y[3])^2))
        end
        local root,pelvis=at('Root'),at('Bip001-Pelvis')
        local function class_name(o)
            local ok,v=pcall(function() local x=valid(o); return x and name_of(path_of(x:GetClass())) or 'none' end)
            return ok and v or '?'
        end
        local ok_pp,pp_off=pcall(function() return tostring(U.value_of(p.body.bDisablePostProcessBlueprint)) end)
        local line=string.format('probe %s: %s of %s slots AnimationScaled; thigh L %s R %s, calf L %s R %s,'
            ..' upper arm L %s cm; pelvis %s cm over Root; post-process %s (disabled %s), hair AnimBP %s',
            mesh and name_of(path_of(mesh)) or '?',scaled,slots,
            far('Bip001-L-Thigh','Bip001-L-Calf'),far('Bip001-R-Thigh','Bip001-R-Calf'),
            far('Bip001-L-Calf','Bip001-L-Foot'),far('Bip001-R-Calf','Bip001-R-Foot'),
            far('Bip001-L-UpperArm','Bip001-L-Forearm'),
            root and pelvis and string.format('%.1f',pelvis[3]-root[3]) or '?',
            class_name(p.body.PostProcessAnimInstance),ok_pp and pp_off or '?',
            class_name(p.hairs[HAIR] and p.hairs[HAIR].AnimScriptInstance))
        log(line)
        return true,'sbo character: '..line
    end
    -- Each frame (main/frame.lua): a put whose files are in now goes on, not during a cutscene or without EVE. Its
    -- answer goes to self.landed (characters/front.lua), as put had answered already. An EVE who came between gets the
    -- grace of a new one. Plan C's EVE (Online was left meanwhile) gets nothing: the put is dropped. Then, under
    -- a row on EVE, her sword hidden while it is at SC_SwordingPoint, with its pose ticking, hidden again each frame there (the game's spawn reset FUN_141c20580 clears bHiddenInGame on its slot).
    -- It is shown the frame it is anywhere else (drawn). It is shown as soon as no row is on her (off, a cutscene, a
    -- body the game put on). A sword the game hid itself before ours is left alone. Photo mode's pose (FUN_1420f5920)
    -- saves and restores bHiddenInGame while she is in battle: a draw during it can leave the game's restored hide on
    -- the drawn sword. While a row is on: three reads a frame, a write only at a change. None while no row is on.
    function self.frame()
        local owns,id=plan_c()
        local a=asked
        if a and owns and parts() then
            asked=nil
            log('put '..a.id..' dropped: Online was left before her files were in')
        elseif a and not theater() and parts(log) and in_memory(Roster.get(a.id)) then
            log(string.format('%s: waited %.0f ms for her files',a.id,(clock()-a.at)*1000))
            local ok,answer,took=put(a.id,a.mix,true)
            if ok and at~=a.body then grace=clock()+Wear.GRACE end
            if not ok then log('put '..a.id..' refused: '..answer) end
            if self.landed then self.landed(a.id,ok,answer,took) end
        end
        if not (owns and id or not owns and at) then return sword_show() end
        local c=sword.c and valid(sword.c)
        if not c then sword_hid,tick_was=false,nil; return end
        if text(c:GetAttachSocketName())==Wear.SWORD.sheathed then
            if not sword_hid then
                if c.bHiddenInGame==true then return end
                sword_hid=true
            end
            if c.bHiddenInGame~=true then c:SetHiddenInGame(true,false) end
            keep_ticking(c)
        elseif sword_hid then
            sword_show()
        end
    end
    -- The id worn on EVE now, or nil.
    function self.worn()
        local owns,id=plan_c()
        if owns then return id end
        return at and choice or nil
    end
    -- Each characters tick while plan C owns her look: her sword found again under a roster row (frame() hides it).
    function self.sword()
        local owns,id=plan_c()
        if not (owns and id) then return end
        local p=parts(log)
        if p then sword_find(p) end
    end
    -- The id whose files still load after a put, or nil.
    function self.loading() return asked and asked.id or nil end
    return self
end
return Wear
