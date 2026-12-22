-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- A characters/roster.lua row on the EVE of SB's menu stage (BP_Studio_GameMenu_C, the studio SB's Esc menu views),
-- on the stage's own components, fed the same row as characters/wear.lua's put. MeshBody gets the row's body, its own
-- materials on their slots (the suit's overrides off) and its physics asset or none (the mesh's own). Its studio
-- AnimBP stays: SB's shows play through it. Mesh_Face_Jali gets the row's face or EVE's, hidden under hide_face.
-- Mesh_Frindge (the slot of the pawn's SBHair) wears the row's hair (mesh, AnimBP class, physics asset, relative
-- rotation and location), shown. A row without hair leaves EVE's fringe, hidden under hide_hair, as Mesh_Ponytail.
-- Mesh_Acc1 and Mesh_Acc2 stay as SB set them, as wear.lua leaves EVE's accessories alone. Mesh_Weapon is hidden.
-- Hiding uses SetHiddenInGame, which SB's shows (SetVisibility on the EVE tag) do not undo.
-- Each show, entry and show start makes the shown row's bodies below the head kinematic (Stage.HEAD); off resets them.
-- Before the first row each component's mesh, AnimBP class, physics asset, materials, rotation, location and hidden
-- state are kept. EVE's entry and off write a kept value back on each field that still holds what the swap put: a
-- value SB wrote since stays. Nothing is kept on disk: a Lua reload leaves the row until SB rebuilds the stage EVE.
-- A reload in fit mode (below) also leaves our follower showing the row and MeshBody hidden with no override. The new
-- load's first show empties that follower and shows MeshBody before it keeps EVE's values. Its first tick does it too
-- while SB's menu is open (one walk for the stage); with the menu closed the next menu open's show does. The row's
-- materials come back with that show.
-- It never calls characters/size.lua, whose retarget bytes are on the skeleton the worn EVE shares: the stage body
-- shows the row at the scaling of the row worn on the pawn.
-- SB rebuilds the stage EVE from her equipment in FUN_141cab890 (build 26123051), which ends with the Blueprint event
-- NotifyBP_SetupTarget. Its post-hook (o.hook, registered by characters/wiring.lua) runs rebuilt: while a row shows,
-- each field that SB changed is kept anew, then the row goes on again.
-- The DLL enters and leaves the stage the way SB's menu does (native/src/characters/stage.h): sbo_stage_enter,
-- sbo_stage_leave, sbo_stage_state and sbo_stage_dress, each loaded once through o.native. on enters it, close
-- gives EVE's look back on it then leaves it. The DLL's enter hides SB's HUD (and so the SBO entries that are its
-- children: the chat's and gun mode's) and dresses the stage EVE from her equipment as SB's menu open does; its leave
-- shows the HUD again. The dressing fires NotifyBP_SetupTarget, so a row shown before the enter is kept over it and the
-- kept look becomes the dressed one. EVE's entry asks sbo_stage_dress again while our entry is on. A leave answered
-- wait is asked again at each tick until the DLL answers otherwise. While our entry is on, each tick plays the menu
-- show (pose). At its first tick, with the DLL still holding the stage from an earlier Lua load, it leaves: no creator
-- is open in a new Lua load. A leave answered off while our entry was on (the DLL's fault latch) calls o.stuck: SB's
-- own menu, opened and closed, leaves the stage.
-- The stage is kept as data, never as an object: the address and the full name of the last one found. Each call
-- finds it again by name (StaticFindObject, a hash find while it is in memory) and uses it only at that address. A
-- name that misses walks the objects (FindAllOf) for the stage in the player's world. Two there refuse: the DLL enters
-- the one SB's tag finds, which Lua cannot tell apart.
-- state() gives the DLL's state word: the Online map's flow (online.entry) waits for on before its list.
-- SB's own Esc menu (our entry off): o.worn names the row worn on the pawn (characters/wear.lua's worn). At each
-- rebuild SB makes of the stage EVE (its menu open, an equipment change) that row goes on her, or EVE's own look comes
-- back when none is worn (seen in game on 2026-12-07: the Equipment page showed EVE under Lily). The rebuild hook and
-- fit mode's dress hook are registered as soon as the keep holds the studio's class (core/keep.lua), so SB's first menu
-- open is caught too. Our entry (the Online flow, the creator) picks its own row: the worn one is not followed while it
-- is on.
-- Fit mode (her choice, 2026-12-07): under SB's own menu the worn row keeps her own outfit by default. An EVE suit she
-- previews in SB's Equipment list, or equips, goes on the row at the row's size. While the worn row shows under SB's
-- own menu (our entry off), MeshBody keeps the row's body. It leads, hidden, its pose refreshed (characters/fit.lua). A
-- follower of ours shows the row's own outfit (her body mesh with her materials) or a suit. The row's body was built on
-- EVE's skeleton with the row's bone lengths (characters/roster.lua), so a suit on the follower takes the row's
-- proportions.
-- SB's Equipment list dresses MeshBody when the cursor moves (FUN_141dcd260 calls FUN_141dbc170). The first move
-- dresses at once and sets the list's flag +0x428. While the flag is set, a move stores its item at +0x42c and sets the
-- timer +0x434 to the tuning value UIStudioMeshSlotApplyTime (default 0.3 s). The page tick FUN_141db2960 dresses the
-- stored item when the timer runs out, then clears the flag. NotifyBP_SetupTarget fires there only once per character
-- name (FUN_141caea30). So frame() (main/frame.lua through characters/wiring.lua) reads MeshBody's mesh while SB's
-- menu is open (o.menu, read at each tick): at the first frame after SB's dress of MeshBody fired the studio's
-- ApplyMeshInfo (the dress hook, Stage.APPLY), else once a Stage.READ s for a write the hook missed. Until the move the
-- row shows on the bones of SB's mesh (her test 2026-12-09: Lily at EVE's size, then at her own, at each preview).
-- The read compares object addresses: a mesh's name is read only when it changed. A body other than the row's is SB's
-- write. Her own suit (own: the body SB had dressed the stage EVE with when the row first showed there) gives the
-- follower the row's own outfit. The pawn's path of that suit is not the stage's (seen in game on 2026-12-07). Any
-- other suit goes on the follower with the material objects SB gave MeshBody. MeshBody then gets the row's body back
-- with her physics asset and no override. SB's dress keeps a record of what it put (studio+0x7c0, by character name and
-- slot): its check FUN_1424c5070 (called at 0x1424c14aa) skips a mesh the record holds. So kept takes SB's suit at each
-- move: off gives EVE what SB's record says she wears. A follower mesh that turns back into the row's body (the
-- closet's off, or its row of her own item) gets the row's materials again.
-- A closet look over a cut (plan C: the row's cut of SB's suit shown on MeshBody, the follower empty and hidden). The
-- closet writes the follower's mesh and materials, never what is hidden. So the read shows the follower and hides
-- MeshBody once a look is on it. The cut stays on MeshBody as the hidden leader. The mesh the closet sets follows it:
-- USkinnedMeshComponent's SetSkeletalMesh (0x144128b60, called at 0x14411a651 by the +0x910 slot's 0x14411a4f0)
-- rebuilds the bone map to the leader itself (0x144129f60, called at 0x144128d6c). Build 26123051. The closet's off
-- asks the stage (look_gone, M.character_stage_off): the cut shows again in the same call. SB may write nothing then,
-- since its record holds the suit. A follower found empty by the read is an off too. The row's own body on it over a
-- cut is the closet's row of her own item, a look too.
-- SB's colour variants make a dynamic instance of the variant's material on each slot of MeshBody, with no mesh write
-- (FUN_1422aa380: CreateAndSetMaterialInstanceDynamicFromMaterial through vtable +0x5a8, UFunction thunk 0x1448f4850),
-- only when its material count (vtable +0x6f0) equals the variant's path count. The colour page reaches it through
-- FUN_141e26bf0 and FUN_141cae450 (build 26123051). The tick copies such overrides onto the follower while it shows an
-- SB suit, then clears them on MeshBody. A colour picked for a suit whose slot count differs from the row body's never
-- reaches MeshBody: the follower keeps the colour it had.
-- The closet's studio (closet/equip/studio.lua) dresses the follower in place of MeshBody through body(studio)
-- (M.character_stage_body). One writer per component: SB writes MeshBody and we move it; the closet writes the
-- follower. Fit mode ends at off, at our entry and at a show: MeshBody is shown with its option before and gets the
-- overrides the swap put. A rebuild moves SB's write first. Then the follower is hidden with what it wears while SB's
-- values are read. Fit mode then starts again. A suit it wore that SB's record still holds (an equip) stays on it. A
-- row with hide_face has her head in her body mesh, which a hidden body would hide: no follower then. body() answers
-- false there, so the closet dresses nothing on her. SB's write on MeshBody gets the row's body and materials back (her
-- own outfit stays, one log line a suit). The tick puts her materials back when SB's colour painted her slots. The tick
-- hides MeshBody again when something else showed it. It hides EVE's fringe and ponytail again where the row hides
-- them: the Equipment page's open FUN_141db6680 calls FUN_141dc1120 (0x141db6ec4) after the rebuild (0x141db6ea3),
-- which shows each part no worn piece covers with SetHiddenInGame (FUN_14410e1a0, call at 0x141dc15e8). Seen in game on
-- 2026-12-21: EVE's fringe over Raven's hair on the page. The page tick FUN_141db2960 calls it too (0x141db2a7b). Build
-- 26123051. A move that fails is logged once and not tried again on that
-- mesh. Cost while fit mode holds and SB's menu is open: four reads a Stage.READ s in the frame (each frame under a
-- closet look) and after each dress of MeshBody (each component's mesh and its address), MeshBody's overrides, its
-- hidden flag and those of EVE's two hair parts a tick. A row with skin adds the follower's mesh and overrides by address a tick while it shows a look;
-- its slots are read only after a change. With the menu closed: no read in the frame, the menu flag a tick. SB's own
-- dress already writes option 0 on MeshBody (0x1424c189f): the hidden leader ticks as it did.
-- The neck band (her report and her choice, 2026-12-09). EVE's suits start on EVE's face ring: her face draws her neck
-- down to the Neck bone. Lily's face stops 2.5 to 4.1 cm above that ring as it lands on her body, where her body mesh
-- draws her neck (pak data, tools/characters/neckband.py's check). Fit mode hides that body, so the neck was missing
-- under every suit. A row with neck (characters/roster.lua) gets a second follower on MeshBody, tagged Stage.NECK,
-- which wears the band while the follower shows an SB suit, lit as the body. A Stellar Closet look on the follower
-- shows it too while Stage.NECK_UNDER_LOOKS holds (her choice, 2026-12-09: under any EVE suit body). Her own outfit,
-- the closet's off, fit mode's end and a band write that fails empty it. A suit whose neck ring is its own wears the
-- band turned toward its family (option 1a, her yes of 2026-12-19: the row's necks, characters/skins.lua's
-- Skins.necks), any other suit or look the row's band. A closet look follows its mesh, as the skin does. The band is
-- written when the band to wear changes: a preview of another suit of the same band writes nothing. A suit band
-- missing on this PC (phase C's pak has none) gives the row's band, said once. A hide_face row has no follower, so no
-- band. The row's band missing on this PC leaves fit mode on without one.
-- The row's own skin (her decision, 2026-12-09). EVE's suits draw her skin with EVE's skin materials on their own UV
-- layout. A row with skin (characters/roster.lua) maps each such material to one of the row's, cooked for that layout
-- in SBO's pak. A key '<suit mesh>|<material>' maps it on that mesh only and wins over the material's own key there:
-- a suit with a neck ring normal map of its own gets its own material (her decision 4, 2026-12-10). While the
-- follower shows an SB suit or a closet look, skin(f) puts the row's material on each slot whose material is a key on
-- its mesh, after the move, after the closet's write and at each tick (SB's colour step makes new
-- instances). SB's stage dress gives each slot a dynamic instance of the slot's material (vtable +0x5a0 at 0x1424c23b8,
-- its answer not used; FUN_1424c12e0 calls none of the setters' bodies 0x14430d370, 0x14430d4a0, 0x14430e910). The
-- studio Blueprint's ApplyMeshInfo, fired after it, is pak data not read. The colour step swaps whole materials. So a
-- slot's key is the first of its material and parents that is not a dynamic instance. The row's material goes on with
-- SetMaterial: a dynamic instance cannot change the subsurface profile, so the cooked material carries the row's values
-- whole. Nothing of SB's writes the follower's slots. A suit kept for another worn row loses the skin of the row
-- before at fit mode on. The slots are read with the UFunctions GetNumMaterials (native
-- entry 0x14662af80, exec 0x1448ee1a0, vtable +0x6f0: 0x144124f10 answers the mesh's Materials count at mesh +0xe8, 0
-- with no mesh at +0x568) and GetMaterial (entry 0x14662af60, exec 0x1448f4d90, vtable +0x588: 0x144124f30 answers the
-- override at +0x538, else the mesh's Materials[i] at +0xe0, 0x28 a slot, else none). Both entries are the same in the
-- vtable FUN_144112010 stores (0x1463ef0b0; SBSkeletalMeshComponent's ctor 0x1421bf180 calls FUN_144112010 first, at
-- 0x1421bf194) and in SBSkeletalMeshComponent's 0x145c7cfa0. Build 26123051.
-- Loads (measured in game 2026-12-21: 104 to 290 ms in one frame, the first time a suit showed on Lily). What a
-- preview needs from SBO's pak (a cut, the worn row's own outfit, another character's assets, a neck band, a skin
-- material) is asked async first (characters/ahead.lua). MeshBody gets back the mesh it held before SB's write until
-- the rest is in (f.wait): the closet's loads of the same pak took 11 to 50 ms. Each frame reads meanwhile. The band
-- and the skin go on the frame they are in (f.late). The closet asks them with a row's own assets before it wears a
-- look (beside, M.character_stage_beside). A closet look put on while SB's item loads stays (the follower's changes are
-- counted, f.looks): a cut goes under it, another character waits for its off. A look older than SB's write gives way,
-- as it does with no wait. An asset that is late (Ahead.WAIT) is never loaded on the game thread: a suit whose cut is
-- late shows as one with no cut, a character whose asset is late is not previewed.
-- Probe P1 (probe(), sbo character probe fit): for Stage.PROBE s each fire of the studio's ApplyMeshInfo and
-- NotifyBP_SetMesh is logged with its arguments. MeshBody's mesh is logged each Stage.READ s when it changes. SB's
-- stage dress FUN_1424c12e0 fires both by name through ProcessEvent (vtable +0x218): the FNames at 0x146f7e028
-- ("ApplyMeshInfo", made in FUN_1408fed70) and 0x146f7e048 ("NotifyBP_SetMesh"), calls at 0x1424c27c8 and 0x1424c27fc.
-- The hooks are registered once a Lua load: the Blueprint's path first, then SBStudioActor's own. Both are Blueprint
-- events with no native body (FFunctionParams 0x146dc77d0 and 0x146dc7d20: flags 0x08020800, no Native bit). A hook on
-- SBStudioActor's own may never fire when the Blueprint does not implement the event: its line says so.
local U=require('core.unreal')
local Roster=require('characters.roster')
local Wear=require('characters.wear')
local valid,text=U.valid,U.text
local UE=require('UEHelpers')
local Doro=require('core.actors')
local Skel=require('core.skeleton_size')
local Fit=require('characters.fit')
local Ahead=require('characters.ahead')
local Stage={}
Stage.CLASS='BP_Studio_GameMenu_C'
-- FUN_141cab890 fires it on the studio its tag finds: the FName at 0x146f7e050 (read at 0x141cac3e9; FUN_1408ff0e0
-- makes it from "NotifyBP_SetupTarget"), then ProcessEvent (vtable +0x218, call at 0x141cac40b). Build 26123051.
Stage.HOOK='/Game/GameDesign/Level/Studio/BP_Studio_GameMenu.BP_Studio_GameMenu_C:NotifyBP_SetupTarget'
Stage.STUDIO=Stage.HOOK:match('^[^:]+') -- The studio's class, which the keep holds for the hook.
-- The dress hook (fit mode only, so with the worn option only). SB's stage dress FUN_1424c12e0 (studio, character
-- FName, slot, ...) puts the mesh on the slot's component (SetSkeletalMesh through vtable +0x910 at 0x1424c1715), its
-- physics asset and its dynamic materials. Then it fires ApplyMeshInfo on the studio: FindFunctionChecked
-- (FUN_142b7a500) of the FName at 0x146f7e028 (made from "ApplyMeshInfo" in FUN_1408fed70), ProcessEvent (vtable
-- +0x218) at 0x1424c27c8, parameters {FName at +0, the component at +8, the slot byte at +0x10}. SB's Equipment list
-- (FUN_141dbc170) calls the dress at 0x141dbc608 (FUN_141caddf0, which reaches FUN_1424c12e0 at 0x141cae326), then the
-- colour variant at 0x141dbc643 (FUN_141cac570), in one call: a read at the next frame finds SB's colour on MeshBody.
-- Build 26123051.
Stage.APPLY=Stage.STUDIO..':ApplyMeshInfo'
-- The stage EVE's components by property. MeshBody is SBStudioActor's (descriptor 0x145f00458: object property at
-- +0x358, build 26123051) and holds Mesh_Body; the other three are the Blueprint's (BP_Studio_GameMenu pak data).
-- Mesh_Weapon holds EVE's sword CH_W_Sword_01 in its hairpin form (BP_Studio_GameMenu pak data): it is EVE's own, so a
-- row hides it and EVE's entry gives it back (2026-12-07: it showed in Lily's hair).
local ORDER={'body','face','fringe','ponytail','weapon'}
Stage.PARTS={body='MeshBody',face='Mesh_Face_Jali',fringe='Mesh_Frindge',ponytail='Mesh_Ponytail',weapon='Mesh_Weapon'}
-- The calls, each a UFunction of build 26123051 (name, exec thunk, the vtable slot it calls):
-- SetSkeletalMesh (pair 0x14665f1e0, thunk 0x14492a420, +0x910), SetAnimClass (pair 0x146659ae0, thunk 0x144920a70,
-- +0xa08), SetPhysicsAsset (pair 0x14665f1a0, thunk 0x14492aea0, +0x908). SetAnimClass(nil) clears the class,
-- SetPhysicsAsset(nil) the override. The mesh goes first: the rest applies to it.
local FIELDS={'mesh','anim','physics','mats','rotation','location','hidden'}
-- The shows SB's equip page plays on this stage, in this order: the values of the tuning keys GameMenu_EquipStart
-- (key 0x145c28c98, value "Menu_Start" 0x145c46050) and GameMenu_EquipLoop (key 0x145c28c70, value "Menu_Loop"
-- 0x145d39908), set in FUN_1425d9510 and played in FUN_141dbdec0 and FUN_141db4c30. Build 26123051.
-- SBStudioActor's UFunctions (table 0x145f00f30; parameters in FFunctionParams 0x146dc7b90 and 0x146dc7e10):
-- IsPlayingShow(FName inShowTag) -> bool (thunk 0x1427be0c0, native FUN_1424c0d10: the tag in the playing map +0x650).
-- PlayShow(FName inShowTag, SBStudioSequenceParameter inLevelSeqParam {bool bBlendCamera}, bool bSamePlayThenStop)
-- -> bool (thunk 0x1427be2b0, native FUN_1424c0460: false when the stage's show data +0x648 has no such tag).
-- SB passes bBlendCamera false and bSamePlayThenStop true at both call sites: a show still in the playing map is
-- stopped (FUN_1424c0910) and played again from its start. The studio Tick (FUN_1424ba860, call at 0x1424ba8a4 to
-- FUN_1424c0dd0) takes a show out of the map once each of its players is done, so IsPlayingShow answers false after one
-- pass of Menu_Loop (about 1.55 s) while EVE's idle goes on. SB plays one show per equip page start (FUN_141dbdec0 from
-- the page's tick FUN_141db2960) and never plays Menu_Loop again while the page stays: so does pose.
Stage.SHOWS={'Menu_Start','Menu_Loop'}
-- The DLL's answers (native/src/characters/stage.h Answer): how many of eight arguments it hands back.
Stage.ANSWERS={'on','entering','busy','missing','off','leaving','wait','idle'}
Stage.MISSING='no menu stage in this map: it waits for the next map'
Stage.BUSY='the menu stage is busy: SB is entering or leaving it, try again'
Stage.NONE='no stage in this map'
Stage.TWO='two menu stages in this map: it waits for one'
local REFUSED='the native part refused the menu stage (not the pinned game build, sbo off, or after its fault)'
local function name_of(path) return tostring(path):match('[^.]+$') end
local function path_of(o) return text(o:GetFullName()):match('^%S+ (.+)$') end
local function mesh_of(c)
    local m=valid(c.SkeletalMesh)
    return m and path_of(m) or nil
end
-- The roster id whose body is mesh (an SBOChar_ item's mesh), or nil.
local function body_row(mesh)
    for _,id in ipairs(Roster.list) do if Roster.get(id).body==mesh then return id end end
end
-- A slot's material as an asset: the first of m and its parents that is not a dynamic instance (Wear.snapshot reads
-- parents so), or nil.
local function asset_of(m)
    local mid=StaticFindObject('/Script/Engine.MaterialInstanceDynamic')
    while m and mid and m:IsA(mid) do m=valid(m.Parent) end
    return m
end
local function need(x,path) return assert(x,name_of(path)..' cannot be loaded') end
local WRITE={
    mesh=function(c,v) c:SetSkeletalMesh(v~='' and need(Wear.load(v),v) or nil,true) end,
    anim=function(c,v) c:SetAnimClass(v~='' and need(Wear.class_of(v),v) or nil) end,
    physics=function(c,v) c:SetPhysicsAsset(v~='' and need(Wear.load(v),v) or nil,true) end,
    mats=function(c,v)
        for _,rec in ipairs(Wear.snapshot(c)) do c:SetMaterial(rec.slot,nil) end
        Wear.put_back(c,v)
    end,
    rotation=function(c,v) c:K2_SetRelativeRotation(v,false,{},false) end,
    location=function(c,v) c:K2_SetRelativeLocation(v,false,{},false) end,
    hidden=function(c,v) c:SetHiddenInGame(v,false) end,
}
local function write(c,rec) for _,f in ipairs(FIELDS) do if rec[f]~=nil then WRITE[f](c,rec[f]) end end end
local function same(a,b)
    if type(a)~='table' or type(b)~='table' then return a==b end
    for k,v in pairs(a) do if not same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
-- Each component's values as data (paths, never the objects): Wear's read of SBHair, the materials, hidden.
local function read_all(p)
    local out={}
    for k,c in pairs(p) do
        local v=Wear.read_hair(c)
        v.mats,v.hidden=Wear.snapshot(c),c.bHiddenInGame==true
        out[k]=v
    end
    return out
end
-- The stage's components, or nil and the property missing.
local function parts(studio)
    local p={}
    for k,name in pairs(Stage.PARTS) do
        p[k]=valid(studio[name])
        if not p[k] then return nil,name end
    end
    return p
end
-- What row puts on each component, over the kept values s. A row's hair gets no material overrides: SB's dressing
-- (FUN_1424c12e0, called at 0x141cae326) sets the hair mesh (vtable +0x910, call at 0x1424c1715), then gives each slot
-- a dynamic instance of the slot's material (vtable +0x5a0 at 0x1424c23b8, FUN_1440e9210). SetSkeletalMesh keeps them:
-- the row's hair would render with EVE's hair material on its own layout (white or grey, strands missing, 2026-12-05).
-- Build 26123051.
local function row_mats(row)
    local mats={}
    for i,m in ipairs(row.materials or {}) do mats[i]={slot=m.slot,path=m.path} end
    return mats
end
local function target(row,s)
    local h,f=row.hair,s.fringe
    return {
        body={mesh=row.body,physics=row.physics or '',mats=row_mats(row)},
        face={mesh=row.face or s.face.mesh,hidden=row.hide_face==true or s.face.hidden},
        fringe=h and {mesh=h.mesh,anim=h.anim or '',physics=h.physics or '',mats={},rotation=h.rotation,
            location=h.location,hidden=false}
            or {mesh=f.mesh,anim=f.anim,physics=f.physics,rotation=f.rotation,location=f.location,
                hidden=row.hide_hair==true or f.hidden},
        ponytail={hidden=row.hide_hair==true or s.ponytail.hidden},
        weapon={hidden=true},
    }
end
-- The first path of t that is not on this PC, or nil.
local function missing(t)
    for _,k in ipairs(ORDER) do
        local r=t[k]
        for _,path in ipairs({r.mesh or '',r.physics or ''}) do
            if path~='' and not Wear.load(path) then return path end
        end
        if (r.anim or '')~='' and not Wear.class_of(r.anim) then return r.anim end
        for _,m in ipairs(r.mats or {}) do if not Wear.load(m.path) then return m.path end end
    end
end

-- The view the stage is shown from while our entry is on: an offset in the studio actor's frame (it turns with its yaw)
-- and a field of view. It is the first frame of Menu_Loop that she chose on 2026-12-05 (view -35069 19969 49, pitch
-- -2, yaw -3, FOV 37.8, from the studio at -34765 19951 -492 in E04 and SBO Xion). The shows' own camera moves closer
-- and to the right, so a camera actor (core/actors.lua) holds this view from the first pose to the leave.
Stage.VIEW={X=-304,Y=18,Z=541,Pitch=-2,Yaw=-3,FOV=37.8}
-- The stage body is on the skeleton the worn EVE shares (CH_P_EVE_01_Skeleton). A row with resize=true holds its own
-- claim on core/skeleton_size.lua under this name while it shows, so it shows at its own size whatever row the pawn
-- wears. A row without resize, EVE's entry, a failed swap, off and a new stage drop that claim.
Stage.WHO='characters.stage'
-- The bodies of a row's hair made part of its body mesh (Tachy's Ab_Hair_* chains in CH_NPC_TachyNPC_Body_Physics)
-- are PhysType_Default bodies under Bip001-Head. No node of CH_P_EVE_01_AnimBP_Studio names an Ab_Hair_* bone, so on
-- the simulating stage body that hair is left to physics and drifts off the idle (2026-12-05). While a row shows, the
-- bodies below the head are kinematic and follow the head's animation. Engine UFunctions SetAllBodiesBelowSimulatePhysics
-- (name 0x146654088) and ResetAllBodiesSimulatePhysics (0x146654580), build 26123051; off's reset gives each body its
-- physics asset's setting back.
Stage.HEAD='Bip001-Head'
-- s each tick stills the shown row's hair again after a show, an entry or a show start: SB's show start can put the
-- bodies back to simulating for a frame or more (her test 2026-12-05: Tachy's hair wrong about 1 s).
Stage.HOLD=2
Stage.READ=0.05 -- s between two reads of fit mode and of the probe (the closet studio's Studio.HOT).
Stage.NECK='SBOFitNeck' -- The tag of the neck band's follower (characters/fit.lua); the suit's follower has SBOFit.
-- The band under a Stellar Closet look too (her choice, 2026-12-09: under any EVE suit body). false: under SB's suits
-- only, a closet look takes it off.
Stage.NECK_UNDER_LOOKS=true
Stage.PROBE=60 -- s the fit probe logs.
Stage.EVENTS={'ApplyMeshInfo','NotifyBP_SetMesh'}

-- o: log (the [CH] lines), hook(path, callback) registers a post-hook on path and raises when it cannot (callback gets
-- the context, then the arguments), native(name) loads a DLL export (package.loadlib's answers; nil without the native
-- part), worn() the row worn on the pawn (nil without the Steam link), menu() true while SB's menu is open (fit mode
-- reads only then; nil reads never), cut(suit, id) the object path of the Lily cut of SB's suit for row id (plan C,
-- characters/cut.h's folder), nil for none or no cut list, coop() true while plan C's Coop rules hold (the stage then
-- shows what the game shows; nil or false: today's fit mode, Online).
-- Plan C in Coop (review of her test, D2): SB's write on MeshBody that is another roster row's body (an SBOChar_ item's
-- mesh, characters/rows/list.lua) previews that character: her body, face and hair (the row swap), the follower empty,
-- MeshBody shown (kind 'row'). The next write of SB's gives the worn row's look back first. Each SBOChar_ body
-- equipped goes on the stage EVE whole once SB rebuilds the stage (o.worn: the equipped item decides there).
-- shortcut: raven's and scarlet's bodies are SB's suits BS_Raven_Hair and BS_Nikke_01 too (face.lua's F1 note), so
-- previewing those two suits shows the character; read SB's hovered item if that matters.
function Stage.new(o)
    local log=o.log
    local keep=o.keep or require('core.keep')
    if o.worn then keep.want({Stage.STUDIO}) end
    local self={}
    local at -- The address of the stage the kept values belong to.
    local kept,put,shown -- EVE's values before the first row, the values the last swap left, the id shown.
    local own -- kept's body mesh when the first row went on: her own suit as the stage wears it.
    local hooked,tried,class_tried={},nil,false -- hooked: the paths registered this Lua load.
    local hooks -- Each hook this load wants: {path, callback, its name in the log}. Set once self holds the callbacks.
    -- Fit mode: {at=<the stage's address>, id=<the row>, body=<MeshBody>, row_at=<the address of the row's body mesh>,
    -- c=<our follower; nil for a hide_face row>, tick=<MeshBody's option before>, kind=<'own' or 'suit': what we put on
    -- the follower; 'look': a Stellar Closet look the closet put on it, MeshBody's cut hidden under it if it holds one;
    -- 'her': such a look that is the row's own body, no band and no skin step; 'cut': the row's cut of SB's suit on
    -- MeshBody, shown, the follower empty; 'row': another character previewed whole, MeshBody shown>, preview=<that
    -- character's id while her look is on the stage EVE>, cut=<the path of the cut on MeshBody>, cut_at=<the cut's or
    -- that body's address>, mesh=<the suit's path>, suit_at=<its address while the follower is its place>,
    -- c_at=<the follower's mesh address at the last read>, looks=<how many times the closet's writes changed it>,
    -- failed_at=<the address of a mesh whose move failed>,
    -- sig=<a hide_face row's overrides by address>, shown=<MeshBody shown by something else, logged>,
    -- painted=<SB's colour taken off a hide_face row, logged>, n=<the neck band's follower; nil without the row's
    -- neck>, neck=<the row's band>, necks=<the row's band by suit mesh, or nil>, n_on=<the band worn, false for none>,
    -- skin=<the row's skin; nil without one or after a write
    -- failed>, skin_key=<the follower's mesh and overrides by address after the last skin step>, skin_lost=<the row's
    -- skin paths not on this PC, said>, wait=<SB's write whose look is not on yet: {was=<Wear.read_hair of it>,
    -- now=<its mesh path>, paths=<what it needs>, looks=<looks then>, t=<the clock then, until its assets are in>,
    -- held=<true while a closet look shows over it, its assets in>}>, late=<true while the band or the skin
    -- loads>} or nil.
    local fitting
    local open=false -- SB's menu open at the last tick (o.menu): fit mode reads only then.
    local read_last=-math.huge -- The clock of the last fit or probe read.
    local frames=0 -- frame() calls this Lua load.
    local dressed -- {frames, clock} at the first dress hook on fit mode's MeshBody since the last read, or nil.
    local probing,probe_until,probe_seen,probe_hooked=false,-math.huge,nil,{}
    -- The stage pose works on (its address), Menu_Start played on it, Menu_Loop played or seen on it, PlayShow refused.
    local posed,started,looped,refused
    local last,last_at -- The full name (class left out) and address of the stage the last walk found.
    local pin,unpinned -- The camera actor holding the view; a pin refused on this entry (its why).
    local hold -- os.clock() until which each tick stills the shown row's hair again.
    -- The player's world's address, or nil (no player: no filter).
    local function here()
        local ok,a=pcall(function() return U.address(UE.GetPlayer():GetWorld()) end)
        return ok and a or nil
    end
    -- The last stage found, while that name still holds an object at that address.
    local function again()
        local s=last and valid(StaticFindObject(last))
        if s and U.address(s)==last_at then return s end
    end
    local ahead=Ahead.new({log=log,actor=again})
    -- What a preview wears, by its path: one not in after its async wait is found once it is in, never loaded here.
    local function load(path) if not ahead.late(path) then return Wear.load(path) end end
    local function first_late(paths) for _,p in ipairs(paths) do if ahead.late(p) then return p end end end
    local function no_cut(suit,id,cut)
        return 'the cut of '..tostring(name_of(suit))..' not put on '..id..': '..name_of(cut)..' cannot be loaded'
    end
    -- The stage, or nil and why.
    local function find()
        local s=again()
        if s then return s end
        local world,list=here(),{}
        U.each(FindAllOf and FindAllOf(Stage.CLASS) or {},function(_,a)
            a=valid(a)
            if a and (not world or U.address(a:GetWorld())==world) then list[#list+1]=a end
        end)
        if #list>1 then return nil,Stage.TWO end
        s=list[1]
        if not s then return nil,Stage.NONE end
        last,last_at=text(s:GetFullName()):match('^%S+ (.+)$'),U.address(s)
        return s
    end
    -- True when every hook is on. With said, each hook not on yet is tried first: said(name, ok, why) for each try.
    local function register(said)
        local all=true
        for _,h in ipairs(hooks) do
            if not hooked[h[1]] then
                if said then
                    local ok,e=pcall(o.hook,h[1],h[2])
                    hooked[h[1]]=ok
                    said(h[3],ok,e)
                end
                all=all and hooked[h[1]]
            end
        end
        return all
    end
    -- Once a Lua load. A failed try is logged once and not tried again on the same stage (its full name holds its
    -- map): a RegisterHook that misses walks every object, 25 to 35 ms (world/maps/matrix13/level/drone.lua).
    local function hook(s)
        if register() then return end
        local map=text(s:GetFullName())
        if tried==map then return end
        tried=map
        register(function(name,ok,e) if not ok then log('stage: no '..name..' in this map: '..tostring(e)) end end)
    end
    -- The stage's claim on the real size dropped, when it holds one.
    local function unsize()
        for _,who in ipairs(Skel.claims()) do
            if who==Stage.WHO then
                local ok,line=Skel.release(Stage.WHO)
                if not ok then log('stage: '..line) end
                return
            end
        end
    end
    local function forget()
        at,kept,put,shown,own=nil,nil,nil,nil,nil
        unsize()
    end
    -- The real size for row shown on p: claimed with resize=true, else dropped.
    local function size(row,p)
        if not row.resize then return unsize() end
        local ok,line=Skel.claim(Stage.WHO,valid(p.body.SkeletalMesh))
        log('stage '..row.id..': '..(ok and line or 'real size not on: '..line))
    end
    -- The shown row's hair bodies below the head kinematic on s when s is the stage it shows on; the hold starts
    -- again. A refusal is logged unless quiet.
    local function still_on(s,quiet)
        local body=shown and s and U.address(s)==at and valid(s.MeshBody)
        if not body then return end
        local ok,why=pcall(function() body:SetAllBodiesBelowSimulatePhysics(FName(Stage.HEAD),false,true) end)
        if not ok and not quiet then log('stage '..shown..': hair physics not stilled: '..tostring(why)) end
        hold=os.clock()+Stage.HOLD
    end
    -- row on p over kept. Every asset is checked first. A failing call writes kept back on what the swap writes.
    local function swap(p,row)
        local t=target(row,kept)
        local lost=missing(t)
        if lost then return false,name_of(lost)..' is missing on this PC' end
        local ok,e=pcall(function() for _,k in ipairs(ORDER) do write(p[k],t[k]) end end)
        if not ok then
            local back,missed=pcall(function()
                for _,k in ipairs(ORDER) do
                    local rec={}
                    for f in pairs(t[k]) do rec[f]=kept[k][f] end
                    write(p[k],rec)
                end
            end)
            forget()
            log(string.format('stage %s failed: %s; %s',row.id,tostring(e),back and "EVE's own look back"
                or "EVE's own look not given back: "..tostring(missed)))
            return false,'the menu stage could not show '..row.name..': '..tostring(e)
        end
        put=read_all(p)
        return true
    end
    -- A character previewed in fit mode f (kind 'row'): the worn row's look again on the stage EVE.
    local function unpreview(f)
        local s=again()
        local p=assert(s and parts(s),'the stage went')
        f.preview,f.cut,f.cut_at=nil,nil,nil
        assert(swap(p,Roster.get(f.id)))
        f.row_at=U.address(valid(p.body.SkeletalMesh))
    end
    -- A kept value back on each field that the swap changed and that still holds what it put.
    local function give_back(p)
        local now=read_all(p)
        for _,k in ipairs(ORDER) do
            local rec={}
            for _,f in ipairs(FIELDS) do
                if not same(kept[k][f],put[k][f]) and same(now[k][f],put[k][f]) then rec[f]=kept[k][f] end
            end
            write(p[k],rec)
        end
    end
    local exports,said={},{}
    local entered,retry,ticked=false,false,false -- Our entry is on, a leave waits, the first tick ran.
    -- The DLL's answer word, or nil and why. A missing export is logged once.
    local function ask(which)
        local name='sbo_stage_'..which
        if exports[name]==nil then
            local f,why
            if o.native then f,why=o.native(name) end
            exports[name]=type(f)=='function' and f or false
            if not exports[name] and not said[name] then
                said[name]=true
                log('stage: the native part has no '..name..' ('..tostring(why)..')')
            end
        end
        if not exports[name] then return nil,'the native part has no '..name end
        local n=select('#',exports[name](0,0,0,0,0,0,0,0))
        if Stage.ANSWERS[n] then return Stage.ANSWERS[n] end
        return nil,name..' answered '..n
    end
    -- The row's own outfit on the follower c of fit mode f: her body mesh with her materials, following body. A
    -- material that does not load leaves its slot on the mesh's own (SetMaterial with none). The collector may have
    -- taken her body while nothing here wore it: its address is read again wherever it goes on (f.row_at).
    local function wear_own(f,c,body,row)
        local mats={}
        for i,m in ipairs(row.materials or {}) do mats[i]={slot=m.slot,m=load(m.path)} end
        local mesh=need(load(row.body),row.body)
        Fit.wear(c,mesh,mats,body)
        f.row_at=U.address(mesh)
        f.kind,f.mesh,f.suit_at,f.c_at='own',nil,nil,f.row_at
    end
    -- The neck band of the row in fit mode f, or what its follower wears now while that band loads (f.late).
    local function row_band(f)
        if f.n_on==f.neck or ahead.ready({f.neck}) then return f.neck end
        f.late=true
        return f.n_on
    end
    -- A hide_face row's overrides by slot and object address: SB's colour shows as a change.
    local function sig(b)
        local out={}
        for _,x in ipairs(Fit.overrides(b)) do out[#out+1]=x.slot..'='..U.address(x.m) end
        return table.concat(out,',')
    end
    local neck_lost={} -- The suit bands that did not load this Lua load: said once, not loaded again.
    -- The band for fit mode f under the follower's mesh: the row's band for that suit mesh (row.necks), else the
    -- row's own band. The follower's mesh path comes second. A suit band missing on this PC gives the row's band, said
    -- once a band: phase C's pak has none. The row's band shows while a suit's own one loads (f.late).
    local function band_of(f)
        local c=f.necks and f.c and valid(f.c)
        local mesh=c and mesh_of(c)
        local own=mesh and f.necks[mesh]
        if not own or neck_lost[own] then return row_band(f),mesh end
        if not ahead.ready({own}) then f.late=true; return row_band(f),mesh end
        if load(own) then return own,mesh end
        neck_lost[own]=true
        log('stage: '..name_of(own)..' cannot be loaded: '..f.id..' wears '..name_of(f.neck)..' under '..name_of(mesh))
        return f.neck,mesh
    end
    -- The neck band of fit mode f worn while the follower shows an SB suit or MeshBody its cut (a closet look too under
    -- Stage.NECK_UNDER_LOOKS), emptied otherwise: band_of's band for the follower's mesh. It writes only when the band
    -- to wear changes. A failure leaves the band off for this fit mode, said once.
    local function neck(f)
        local n=f.n and valid(f.n)
        if not n then return end
        local want,mesh=false,nil
        if f.kind=='suit' or f.kind=='cut' or f.kind=='look' and Stage.NECK_UNDER_LOOKS==true then want,mesh=band_of(f) end
        if want==f.n_on then return end
        local ok,why=pcall(function()
            if want then Fit.wear(n,need(load(want),want),nil,f.body) else Fit.empty(n) end
        end)
        f.n_on=ok and want
        if ok and want and want~=f.neck then
            log('stage: '..f.id.."'s neck band "..name_of(want)..' under '..name_of(mesh))
        end
        if ok then return end
        pcall(Fit.empty,n)
        f.n=nil
        log('stage: the neck band of '..f.id..' left off: '..U.why(why))
    end
    -- The row's own skin on the follower of fit mode f while it shows an SB suit or a closet look: each slot whose
    -- material as an asset (asset_of) is a key of the row's skin on that mesh (Roster.skin_on: the key
    -- '<mesh>|<material>' first, then the material alone) gets the row's material (SetMaterial). The other
    -- slots keep what SB or the closet put, colours included. It reads the slots only when the follower's mesh or
    -- overrides changed since its last step (skin_key, addresses only), so it writes only a slot that changed. A
    -- material missing on this PC leaves its slots as they are, said once a fit mode. A write that fails leaves the
    -- skin off for this fit mode, said once. A slot that wears the row's material is no key: a closet instance over
    -- it stays. Nothing is kept: the follower's own outfit, off and fit mode's end clear every override.
    local function skin(f)
        local c=f.skin and (f.kind=='suit' or f.kind=='look') and f.c and valid(f.c)
        local m=c and valid(c.SkeletalMesh)
        if not m or U.address(m)..'|'..sig(c)==f.skin_key then return end
        local done,mesh,loads={}
        local ok,why=pcall(function()
            mesh=path_of(m)
            local on=Roster.skin_on(f.skin,mesh)
            local puts,paths={},{}
            for i=0,(tonumber(c:GetNumMaterials()) or 0)-1 do
                local from=asset_of(valid(c:GetMaterial(i)))
                from=from and path_of(from)
                local to=from and on[from]
                if to and not f.skin_lost[to] then puts[#puts+1],paths[#paths+1]={i=i,from=from,to=to},to end
            end
            loads=not ahead.ready(paths)
            for _,x in ipairs(loads and {} or puts) do
                local mat=not f.skin_lost[x.to] and load(x.to)
                if mat then
                    c:SetMaterial(x.i,mat)
                    done[#done+1]=string.format('slot %d %s as %s',x.i,name_of(x.from),name_of(x.to))
                elseif not f.skin_lost[x.to] then
                    f.skin_lost[x.to]=true
                    log('stage: no skin on '..f.id..' for '..name_of(x.from)..': '..name_of(x.to)..' cannot be loaded')
                end
            end
        end)
        if ok and loads then f.late=true; return end
        f.skin_key=U.address(m)..'|'..sig(c)
        if #done>0 then log('stage: '..f.id.."'s skin on "..name_of(mesh)..': '..table.concat(done,', ')) end
        if ok then return end
        f.skin=nil
        log('stage: the skin of '..f.id..' left off: '..U.why(why))
    end
    -- The follower c's overrides without another row's skin (the worn row changed between two rebuilds, the suit kept):
    -- that slot shows the suit's own material again, for row's own skin step. No read while no row has skin.
    local function others_skin_off(c,row)
        local theirs={}
        local read={} -- Rows of one group share their skin.
        for _,id in ipairs(Roster.all) do
            local skins=Roster.get(id).skin
            if skins and not read[skins] then
                read[skins]=true
                for _,to in pairs(skins) do theirs[to]=true end
            end
        end
        for _,to in pairs(row.skin or {}) do theirs[to]=nil end
        local out={}
        for _,x in ipairs(Fit.overrides(c)) do
            local a=next(theirs) and asset_of(x.m)
            if not (a and theirs[path_of(a)]) then out[#out+1]=x end
        end
        return out
    end
    -- Whether MeshBody b still holds the row's cut that fit mode f put on it, shown or under a closet look.
    local function holds(f,b)
        local m=valid(b.SkeletalMesh)
        return m~=nil and not f.preview and U.address(m)==f.cut_at
    end
    -- What fit mode f shows for SB's item now (a mesh path): another roster row's id (shown whole, Coop only), else the
    -- row's cut of it or nil. Then whether plan C (D1) shows this row as the game does: her cut or her own outfit.
    local function picks(f,c,now)
        local coop=o.coop~=nil and o.coop()==true
        local lily=coop and Roster.get(f.id).of=='lily'
        local other=coop and c and body_row(now)
        if other and other~=f.id then return other,nil,lily end
        return nil,c and (lily or now~=own) and o.cut and o.cut(now,f.id) or nil,lily
    end
    -- The assets move puts on for those picks. Her own body leads an SB suit on the follower, which SB loaded itself.
    -- It goes on first after a character previewed whole.
    local function needs(f,c,now,other,cut,lily)
        local row,out=Roster.get(f.id),{}
        local function add(path) if path and path~='' then out[#out+1]=path end end
        if cut then add(cut); add(f.neck) end
        if other then
            for _,r in pairs(target(Roster.get(other),kept)) do
                add(r.mesh); add(r.anim); add(r.physics)
                for _,m in ipairs(r.mats or {}) do add(m.path) end
            end
        end
        local own_look=c and not (cut or other)
        if own_look or f.preview then add(row.body) end
        for _,m in ipairs(own_look and (lily or now==own or now==row.body) and row.materials or {}) do add(m.path) end
        return out
    end
    -- Another character (the roster id other) whole on the stage EVE in place of f's row, the follower c empty.
    local function whole(f,b,c,other)
        local s=again()
        local p=assert(s and parts(s),'the stage went')
        assert(swap(p,Roster.get(other)))
        Fit.empty(c)
        if b.bHiddenInGame==true then b:SetHiddenInGame(false,false) end
        f.kind,f.suit_at,f.c_at,f.cut_at,f.preview='row',nil,nil,U.address(valid(b.SkeletalMesh)),other
    end
    -- The row's cut (its path) on MeshBody b in fit mode f, its overrides off.
    local function put_cut(f,b,cut)
        WRITE.mesh(b,cut)
        Fit.clear(b)
        f.suit_at,f.cut,f.cut_at=nil,cut,U.address(valid(b.SkeletalMesh))
    end
    -- The closet put a look on the follower c (it writes no hidden flag): c shown, MeshBody b hidden. A cut stays on b
    -- under the look. Another character previewed goes: the look is on the worn row. SB's item is still that
    -- character's, so she waits for the look's off (f.wait). The row's own body on c gets her materials. It is a look
    -- (kind 'her') over anything else of SB's: a suit stays the place under it (f.suit_at), so the closet gives it back
    -- (look_gone). Elsewhere it is her own outfit, whether the closet's off or its row of her own item put it there.
    local function look_on(f,b,c)
        if f.preview then
            -- Her own body leads the look. Taken by the collector meanwhile, it loads first: read again until then.
            if not ahead.ready({Roster.get(f.id).body}) then f.c_at=nil; return end
            local paths=needs(f,c,kept.body.mesh,f.preview)
            unpreview(f)
            still_on(again())
            f.wait=f.wait or {was=kept.body,now=kept.body.mesh,paths=paths,held=true}
        end
        if f.c_at==f.row_at or mesh_of(c)==Roster.get(f.id).body then
            local mesh,suit=f.mesh,f.suit_at
            wear_own(f,c,b,Roster.get(f.id))
            f.mesh,f.suit_at=mesh,suit
            if suit or f.wait or holds(f,b) then f.kind='her' end
        else
            f.kind=f.c_at==f.suit_at and 'suit' or 'look'
            if c.bHiddenInGame~=false then c:SetHiddenInGame(false,false) end
        end
        if b.bHiddenInGame~=true then Fit.hide(b) end
    end
    -- The closet's look is off the follower c: the cut under it shows, else the row's own outfit. SB may write nothing
    -- then (its record holds the suit), so this never waits for a write. What still loads for SB's item (f.wait) goes
    -- on at the frame it is in.
    local function look_off(f,b,c)
        if not holds(f,b) then return wear_own(f,c,b,Roster.get(f.id)) end
        Fit.empty(c)
        b:SetHiddenInGame(false,false)
        f.kind,f.c_at='cut',nil
    end
    -- Fit mode off: the follower emptied (keep: hidden with what it wears), MeshBody shown with its option before and,
    -- while it holds the row's body, the overrides the swap put. A stage that went takes it all with it. Returns the
    -- follower when keep holds it.
    local function fit_off(keep)
        local f=fitting
        fitting,dressed=nil,nil
        if not (f and f.c) then return end
        local b,c=valid(f.body),valid(f.c)
        if not b then return end
        local ok,why=pcall(function()
            if c and keep then c:SetHiddenInGame(true,false) elseif c then Fit.empty(c) end
            local n=f.n_on and valid(f.n)
            if n then Fit.empty(n) end
            -- Plan C (review of her test, D1): the cut is ours, never SB's value at a rebuild or at off. Under a closet
            -- look too.
            if holds(f,b) then WRITE.mesh(b,Roster.get(f.id).body) end
            Fit.show(b,f.tick)
            local m=valid(b.SkeletalMesh)
            if put and m and U.address(m)==f.row_at then WRITE.mats(b,put.body.mats) end
        end)
        if not ok then log('stage: fit mode not ended cleanly: '..tostring(why)) end
        if keep then return c end
    end
    -- Fit mode on s while it shows the worn row under SB's own menu (our entry off). The follower keeps a suit it
    -- wears when that suit is SB's (kept) and not her own: SB equipped what it previewed. The skin of another row comes
    -- off that suit (others_skin_off): the worn row may change between two rebuilds. was: fit mode before SB's rebuild,
    -- or nil. SB's suit that a closet look covered there stays the place under it. Her own outfit shows (kind 'her')
    -- until the closet wears that look again. The look's off then gives the suit back.
    local function fit_on(s,was)
        local want=o.worn and o.worn()
        if fitting or entered or not want or want~=shown or not s or U.address(s)~=at then return end
        local p=parts(s)
        if not p then return end
        open=true -- SB's rebuild comes from its menu.
        local row=Roster.get(want)
        local f={at=at,id=want,body=p.body,hair={fringe=p.fringe,ponytail=p.ponytail},looks=0}
        -- Plan C in Coop (review of her test, D1): a Lily row shows what the game shows for the suit SB equips now
        -- (kept: SB's rebuild and its record): her cut of it, else her own outfit; a suit never goes on the follower.
        local lily=o.coop~=nil and o.coop()==true and row.of=='lily'
        local ok,why=pcall(function()
            f.row_at=U.address(need(load(row.body),row.body))
            if row.hide_face then return end
            local c,untagged=Fit.follower(s,p.body)
            if untagged then log('stage: the follower is not tagged ('..untagged..'): a Lua reload makes another') end
            f.c=c
            local suit=kept.body.mesh -- Never her own suit's mesh on the follower: that one is the row's body.
            local m=valid(c.SkeletalMesh)
            local cut=lily and suit~=row.body and o.cut and o.cut(suit,want)
            local paths={cut,row.neck}
            if cut and not ahead.ready(paths) then -- Her own outfit until the cut is in.
                f.wait={was=kept.body,now=suit,paths=paths,looks=0,t=os.clock()}
                cut=nil
            elseif cut and not load(cut) then
                log('stage: '..no_cut(suit,want,cut))
                cut=nil
            end
            if cut then
                Fit.empty(c)
                put_cut(f,p.body,cut)
                f.kind,f.mesh='cut',suit
            elseif m and mesh_of(c)==suit and not lily then
                Fit.wear(c,m,others_skin_off(c,row),p.body)
                f.kind,f.mesh,f.suit_at,f.c_at='suit',suit,U.address(m),U.address(m)
            else
                wear_own(f,c,p.body,row)
                if m and was and was.suit_at and was.mesh==suit then f.kind,f.mesh,f.suit_at='her',suit,was.suit_at end
            end
            Fit.clear(p.body)
            if f.kind=='cut' then f.tick=p.body.VisibilityBasedAnimTickOption else f.tick=Fit.hide(p.body) end
        end)
        if not ok then
            pcall(function()
                if f.c then Fit.empty(f.c) end
                Fit.show(p.body,f.tick)
                WRITE.mats(p.body,put.body.mats)
            end)
            log('stage: fit mode not on for '..want..': '..tostring(why))
            return
        end
        fitting=f
        if not f.c then
            f.sig=sig(p.body)
            log('stage: '..want.." keeps her own outfit under SB's menu: her head is part of her body")
            return
        end
        if row.neck then
            local made,lost=pcall(function()
                need(load(row.neck),row.neck)
                local n,untagged=Fit.follower(s,p.body,Stage.NECK)
                if untagged then
                    log('stage: the neck band is not tagged ('..untagged..'): a Lua reload makes another')
                end
                f.n,f.neck,f.necks,f.n_on=n,row.neck,row.necks,false
            end)
            if made then neck(f) else log('stage: no neck band on '..want..': '..U.why(lost)) end
        end
        local keys,mesh_keys=0,0 -- The row's skin keys: an EVE skin material, or '<suit mesh>|<material>'.
        for k in pairs(row.skin or {}) do
            if k:find('|',1,true) then mesh_keys=mesh_keys+1 else keys=keys+1 end
        end
        if keys+mesh_keys>0 then
            f.skin,f.skin_lost=row.skin,{}
            skin(f) -- An equipped suit kept on the follower.
        end
        local lit=''
        pcall(function() lit=', lit as her body: '..Fit.look(f.c,p.body) end)
        local suit=lily and ', SB equips '..tostring(name_of(kept.body.mesh))..(f.kind=='cut' and ', her cut shows'
            or f.wait and ', her cut loads' or ', her own outfit shows')
            or ', her own suit '..(own and name_of(own) or 'unknown')
            ..(f.kind=='suit' and ', in '..name_of(f.mesh) or '')
        log('stage: fit mode on for '..want..suit..lit
            ..(f.n and ', neck band '..name_of(f.n_on or f.neck) or '')
            ..(keys+mesh_keys>0 and string.format(', her skin on %d EVE skin material%s',keys,keys==1 and '' or 's')
                ..(mesh_keys>0 and string.format(' and %d suit mesh key%s',mesh_keys,mesh_keys==1 and '' or 's')
                    or '') or ''))
    end
    -- MeshBody b shows again what it showed before SB's write was, without SB's materials (a previewed character has
    -- hers), hidden again under the follower. kept takes the write now, so off gives EVE SB's suit. SB's physics asset
    -- stays on b for the look that comes. False when a call fails.
    local function put_back(f,b,was)
        local ok=pcall(function()
            WRITE.mesh(b,f.preview and Roster.get(f.preview).body or f.cut or Roster.get(f.id).body)
            if f.preview then WRITE.mats(b,row_mats(Roster.get(f.preview))) else Fit.clear(b) end
            if f.kind~='cut' and f.kind~='row' and b.bHiddenInGame~=true then b:SetHiddenInGame(true,false) end
        end)
        if not ok then return false end
        kept.body.mesh,kept.body.physics,kept.body.mats=was.mesh,was.physics,was.mats
        was.overrides=nil -- SB's objects: off the component now, the collector may free them.
        return true
    end
    -- SB's write m (at its address at) on MeshBody b moved: kept takes it (SB's record holds it now). Her own suit
    -- gives the follower c the row's own outfit; any other suit goes on c with SB's material objects. Then b gets the
    -- row's body back. A hide_face row (no c) gets her materials back too. d: the dress hook's {frames, clock}, or nil
    -- when the poll found the write. The line of a suit says the move's time and how long the suit showed at the size
    -- of SB's mesh (the frames since SB's write).
    -- w: f.wait whose assets are in now, in place of a read of b (no m, at and d then: SB's mesh is off b).
    local function move(f,b,c,m,at,d,w)
        local began=os.clock()
        local now=w and w.now or mesh_of(b)
        local row=Roster.get(f.id)
        f.wait=nil
        -- SB's write as it stands: the end of a preview below writes MeshBody.
        local read,was=true,w and w.was
        if not w then
            read,was=pcall(function() local v=Wear.read_hair(b); v.overrides=Fit.overrides(b); return v end)
        end
        if not read then
            f.failed_at=at
            return log('stage: '..tostring(name_of(now))..' not read on '..f.id..': '..tostring(was))
        end
        local other,cut,lily=picks(f,c,now)
        local paths=needs(f,c,now,other,cut,lily)
        if not w and not ahead.ready(paths) and put_back(f,b,was) then
            f.wait={was=was,now=now,paths=paths,looks=f.looks,t=os.clock()}
            return
        end
        -- Not in after its wait. That character: the look that shows stays. A cut: as for a suit with none.
        local lost=other and first_late(paths)
        if lost and (w or put_back(f,b,was)) then
            return log('stage: '..name_of(now)..' not previewed as '..other..' in place of '..f.id..': '..name_of(lost)
                ..' cannot be loaded')
        end
        if cut and not load(cut) then
            log('stage: '..no_cut(now,f.id,cut))
            cut=nil
        end
        if f.preview then
            local ok,why=pcall(unpreview,f)
            if not ok then log('stage: '..f.id..' not shown again after a preview: '..tostring(why)) end
        end
        if other then -- Plan C in Coop: that character whole, as the game shows her item.
            local ok,why=pcall(function()
                whole(f,b,c,other)
                kept.body.mesh,kept.body.physics,kept.body.mats=was.mesh,was.physics,was.mats
                f.mesh=now
            end)
            neck(f)
            still_on(again())
            if ok then return log('stage: '..name_of(now)..' previewed as '..other..' whole, in place of '..f.id) end
            f.failed_at=at
            if not kept then fit_off() end -- The swap's own failure forgot the stage.
            return log('stage: '..other..' not previewed in place of '..f.id..': '..tostring(why))
        end
        if cut then -- Plan C: the row's cut of SB's suit on MeshBody, shown, its overrides off; no follower.
            local ok,why=pcall(function()
                local v=was
                kept.body.mesh,kept.body.physics,kept.body.mats=v.mesh,v.physics,v.mats
                Fit.empty(c)
                put_cut(f,b,cut)
                if b.bHiddenInGame==true then b:SetHiddenInGame(false,false) end
                f.kind,f.mesh,f.c_at='cut',now,nil
            end)
            neck(f)
            still_on(again())
            if ok then log('stage: '..name_of(now)..' previewed on '..f.id..' as her cut '..name_of(cut))
            else
                f.failed_at=at
                log('stage: the cut of '..tostring(name_of(now))..' not put on '..f.id..': '..tostring(why))
            end
            return
        end
        local ok,why=pcall(function()
            local v=was
            kept.body.mesh,kept.body.physics,kept.body.mats=v.mesh,v.physics,v.mats
            if c and (lily or now==own or now==row.body) then wear_own(f,c,b,row)
            elseif c then
                m=m or need(Wear.load(now),now) -- After a wait: off MeshBody since, a cut that did not come in.
                Fit.wear(c,m,was.overrides,b)
                if not was.overrides then WRITE.mats(c,was.mats) end
                local on=U.address(m)
                f.kind,f.mesh,f.suit_at,f.c_at='suit',now,on,on
            end
            WRITE.mesh(b,row.body)
            f.cut,f.cut_at,f.row_at=nil,nil,U.address(valid(b.SkeletalMesh))
            WRITE.physics(b,row.physics or '')
            if c then
                Fit.clear(b)
                if b.bHiddenInGame~=true then b:SetHiddenInGame(true,false) end
            else
                WRITE.mats(b,row_mats(row))
                f.sig=sig(b)
            end
        end)
        neck(f) -- After the row's body is back on MeshBody: the band follows her bones.
        skin(f)
        still_on(again())
        if not ok then
            f.failed_at=at
            log('stage: '..tostring(name_of(now))..' not moved off '..f.id..': '..tostring(why))
        elseif not c then log("stage: SB's "..name_of(now)..' taken off '..f.id..': she keeps her own outfit')
        elseif lily then log('stage: '..name_of(now)..' has no cut for '..f.id..': her own outfit shows')
        elseif now==own or now==row.body then
            log('stage: '..f.id..' in her own outfit ('..name_of(now)..' is her own suit)')
        else
            local n=d and frames-d[1]
            log(string.format('stage: %s fitted on %s (move %.0f ms; %s)',name_of(now),f.id,(os.clock()-began)*1000,
                d and string.format("%d frame%s, %.0f ms after SB's write",n,n==1 and '' or 's',(began-d[2])*1000)
                or 'read by the poll'))
        end
    end
    -- After each frame's read: the look that waited goes on once its assets are in, then the band and the skin that
    -- waited. A closet look put on the follower since SB's write (f.looks) stays: a cut goes on MeshBody under it,
    -- hidden. Any other look of SB's item is held until the closet's off (w.held).
    local function waited()
        local f=fitting
        local b,c=f and valid(f.body),f and f.c and valid(f.c)
        if not (b and c) then return end
        local w=f.wait
        local under=w and (f.kind=='look' or f.kind=='her') and f.looks~=w.looks
        if w and not (under and w.held) and ahead.ready(w.paths) then
            if w.t then
                log(string.format('stage: %s waited %.0f ms for its assets',name_of(w.now),(os.clock()-w.t)*1000))
                w.t=nil
            end
            local cut
            if under then cut=select(2,picks(f,c,w.now)) end
            if not under then move(f,b,c,nil,nil,nil,w)
            elseif cut and load(cut) then
                f.wait=nil
                local ok,why=pcall(put_cut,f,b,cut)
                if not ok then log('stage: the cut of '..name_of(w.now)..' not put under the look: '..tostring(why)) end
            else w.held=true end
            if fitting~=f then return end
        end
        if f.late then
            f.late=nil
            neck(f)
            skin(f)
        end
    end
    -- SB dressed the worn row's own item again at the end of a preview (ended): her look back on the stage EVE after
    -- another character, her own outfit on the follower, MeshBody her body, hidden, with no override.
    local function own_again(f,b,c)
        f.wait=nil
        local ok,why=pcall(function()
            local v=Wear.read_hair(b)
            kept.body.mesh,kept.body.physics,kept.body.mats=v.mesh,v.physics,v.mats
            if f.preview then unpreview(f) end
            wear_own(f,c,b,Roster.get(f.id))
            Fit.clear(b)
            if b.bHiddenInGame~=true then b:SetHiddenInGame(true,false) end
        end)
        neck(f)
        still_on(again())
        log(ok and 'stage: '..f.id..' in her own outfit again' or 'stage: '..f.id.."'s own outfit not put back: "
            ..tostring(why))
    end
    -- Whether SB's write of the worn row's own body (d: the dress hook's flag) ends a preview of fit mode f. Another
    -- character always. Plan C in Coop (review of her test, D4): a cut on MeshBody (its mesh changed back to hers), or a
    -- suit on the follower once SB dressed MeshBody with her own item (its mesh stays hers: the dress hook says it). The
    -- suit's overrides and SB's colour copied on it go with it. A closet look over another item of SB's ends too. Over
    -- her own item it stays until the closet's off.
    local function ended(f,d)
        if f.preview or f.wait and d then return true end -- f.wait: another item's look is not on yet.
        if not (o.coop and o.coop()==true) then return false end
        return f.kind=='cut' or d~=nil
            and (f.kind=='suit' or (f.kind=='look' or f.kind=='her') and kept.body.mesh~=Roster.get(f.id).body)
    end
    -- Fit mode's read: SB's write on MeshBody moved (a mesh whose move failed is not tried again). A character
    -- previewed whole keeps her body on MeshBody while another item loads. SB's dress of her item again puts the same
    -- mesh there: the dress hook says it (d), as SB dresses only what its record does not hold. Another mesh on the
    -- follower is the closet's look or SB's suit again (look_on). A follower emptied is the closet's off (look_off).
    -- The band and the skin follow. Addresses only: names are read on a change.
    local function fit_read()
        local f,d=fitting,dressed
        dressed=nil
        local b,c=valid(f.body),f.c and valid(f.c)
        if not b or f.c and not c then
            fit_off()
            log('stage: fit mode off: the stage or its follower went')
            return
        end
        local m=valid(b.SkeletalMesh)
        local at=m and U.address(m)
        if at==f.row_at and not f.preview then f.cut,f.cut_at=nil,nil end -- SB dressed her own item over the cut.
        local again_her=d and f.preview and at==f.cut_at
        -- A suit row's body is an EVE suit SB can put on too (row.suit): then only the dress hook tells.
        local same=c and d and at==f.row_at and f.c_at~=at and Roster.get(f.id).suit
        if at and (at~=f.row_at or same) and at~=f.failed_at and (at~=f.cut_at or again_her) then move(f,b,c,m,at,d)
        elseif at and at==f.row_at and c and ended(f,d) then own_again(f,b,c) end
        if not c then return end
        local cm=valid(c.SkeletalMesh)
        local cat=cm and U.address(cm)
        if cat==f.c_at then return end
        f.c_at,f.looks=cat,f.looks+1
        local ok,why=pcall(cat and look_on or look_off,f,b,c)
        if not ok then
            log('stage: '..(cat and "the closet's look not shown on "..f.id
                or f.id.." not shown again after the closet's look")..': '..tostring(why))
            if not kept then return fit_off() end -- The swap's own failure forgot the stage.
        end
        neck(f)
        skin(f)
    end
    -- Fit mode's tick: SB's write moved first. A hide_face row gets her materials back when SB's colour painted her
    -- slots. Otherwise MeshBody is hidden again when something else showed it, then SB's colour overrides on MeshBody
    -- are copied to the follower while it shows SB's suit. They come off MeshBody. Then the skin step: SB's colour
    -- makes new instances, the closet may write a slot.
    local function fit_tick()
        fit_read()
        local f=fitting
        local b=f and valid(f.body)
        if not b then return end
        for k,h in pairs(f.hair) do
            if put and put[k].hidden and valid(h) and h.bHiddenInGame~=true then
                h:SetHiddenInGame(true,false)
                if not f.haired then f.haired=true; log("stage: SB showed EVE's hair on "..f.id..': hidden again') end
            end
        end
        if not f.c then
            local m=valid(b.SkeletalMesh)
            if not (m and U.address(m)==f.row_at) or sig(b)==f.sig then return end
            WRITE.mats(b,row_mats(Roster.get(f.id)))
            f.sig=sig(b)
            if not f.painted then f.painted=true; log("stage: SB's colour taken off "..f.id..': her materials back') end
            return
        end
        local c=valid(f.c)
        -- MeshBody wears the cut or another character previewed, shown: SB's later colour stays as in the world.
        if f.kind=='cut' or f.kind=='row' then return end
        if b.bHiddenInGame~=true then
            b:SetHiddenInGame(true,false)
            if not f.shown then f.shown=true; log('stage: MeshBody was shown by something else: hidden again') end
        end
        local mats=Fit.overrides(b)
        if #mats>0 then
            if c and f.kind=='suit' and f.c_at==f.suit_at then
                for _,x in ipairs(mats) do c:SetMaterial(x.slot,x.m) end
                log("stage: SB's colour on "..name_of(f.mesh)..' copied to '..f.id)
            end
            if not holds(f,b) then Fit.clear(b) end -- SB's colour on the cut waits with it under a closet look.
        end
        skin(f)
    end
    -- A follower an earlier Lua load left wearing a mesh on s: emptied, MeshBody shown (its option stays).
    local function leftover(s)
        local p=s and parts(s)
        local n=p and Fit.find(s,p.body,Stage.NECK)
        if n and valid(n.SkeletalMesh) then Fit.empty(n) end
        local c=p and Fit.find(s,p.body)
        if not (c and valid(c.SkeletalMesh)) then return end
        Fit.empty(c)
        Fit.show(p.body)
        log('stage: the follower of an earlier Lua load emptied, MeshBody shown')
    end
    -- The follower while fit mode holds on studio, else nil: closet/equip/studio.lua dresses it in place of MeshBody.
    -- false under a hide_face row: her head is in her body, so the closet dresses nothing there.
    function self.body(studio)
        local f=fitting
        if not f then return nil end
        local ok,a=pcall(U.address,studio)
        if not (ok and a==f.at) then return nil end
        if not f.c then return false end
        return valid(f.c)
    end
    -- The closet takes its look off the follower of studio (M.character_stage_off): what shows without it goes on
    -- inside this call. The closet's off runs after the characters' frame, so a follower left empty would draw the head
    -- alone for a frame. The closet alone would also give back what the follower wore before the look, which SB's
    -- writes since may have replaced. False without fit mode there and while the place is an SB suit's: the closet kept
    -- its materials (not with empty: it would give nothing back).
    function self.look_gone(studio,empty)
        if not self.body(studio) then return false end
        fit_read() -- SB's write of this frame first.
        local f=fitting
        local b,c=f and valid(f.body),f and valid(f.c)
        if not (b and c) then return false end
        if f.kind=='cut' or f.kind=='row' then -- MeshBody shows already.
            Fit.empty(c)
            f.c_at=nil
            return true
        end
        if f.suit_at and not (empty or f.wait) then return false end
        local ok,why=pcall(look_off,f,b,c)
        if not ok then
            log('stage: '..f.id.." not shown again after the closet's look: "..tostring(why))
            return false
        end
        neck(f)
        return true
    end
    -- EVE's entry and off: her kept look back on the stage.
    function self.off()
        if not kept then return true,'EVE is on the menu stage.' end
        fit_off()
        local s=again()
        local p=s and U.address(s)==at and parts(s)
        local ok,why=true,nil
        if p then
            ok,why=pcall(give_back,p)
            local reset,lost=pcall(function() p.body:ResetAllBodiesSimulatePhysics() end)
            if not reset then log('stage off: hair physics not reset: '..tostring(lost)) end
        end
        hold=nil
        forget()
        if not p then
            log('stage off: the stage went with its map: nothing to give back')
        elseif not ok then
            log('stage off: '..tostring(why))
            return false,"EVE's own look not given back on the menu stage: "..tostring(why)
        else log("stage off: EVE's own look back") end
        return true,'EVE is on the menu stage.'
    end
    -- The row id on the stage EVE; 'eve' gives her own look back, then, while our entry is on, SB dresses her again.
    function self.show(id)
        if id=='eve' then
            local ok,line=self.off()
            if ok and entered then
                local a,why=ask('dress')
                if a~='on' and a~='entering' then log('stage eve: not dressed again: '..tostring(a or why)) end
            end
            return ok,line
        end
        local row=Roster.get(id)
        if not row then return false,'no character '..tostring(id) end
        fit_off() -- The swap writes MeshBody: shown again first.
        local s,none=find()
        if not s then return false,none end
        hook(s)
        local p,lack=parts(s)
        if not p then return false,'the menu stage has no '..lack end
        local addr=U.address(s)
        if kept and at~=addr then
            forget()
            log('stage: a new stage; the kept look went with the old one')
        end
        local first=not kept
        if first then
            local ok,e=pcall(leftover,s)
            if not ok then log('stage: the follower of an earlier Lua load not emptied: '..tostring(e)) end
            at,kept=addr,read_all(p)
            own=kept.body.mesh
        end
        local ok,why=swap(p,row)
        if not ok then
            if first then forget() end
            log('stage '..id..' refused: '..why)
            return false,why
        end
        shown=id
        still_on(s)
        size(row,p)
        log('stage: '..id..' shown')
        return true,row.name..' is on the menu stage. sbo character stage off gives EVE back.'
    end
    -- The view held by a camera at Stage.VIEW from the studio s. A refusal is logged once per entry.
    local function pin_view(s)
        if pin or unpinned then return end
        local ok,why=pcall(function()
            local pc=assert(U.controller(),'no player controller')
            local o,turn=U.value_of(s:K2_GetActorLocation()),U.value_of(s:K2_GetActorRotation()).Yaw
            local v,a=Stage.VIEW,math.rad(turn)
            local c,n=math.cos(a),math.sin(a)
            local at={X=o.X+v.X*c-v.Y*n,Y=o.Y+v.X*n+v.Y*c,Z=o.Z+v.Z}
            local d=Doro.spawn(s:GetWorld(),at,{Pitch=v.Pitch,Yaw=v.Yaw+turn,Roll=0},{camera=true})
            pin=d
            d.mesh:SetFieldOfView(v.FOV)
            pc:SetViewTargetWithBlend(d.actor,0,0,0,false)
            log(string.format('stage: view pinned at %.0f %.0f %.0f, FOV %.1f',at.X,at.Y,at.Z,v.FOV))
        end)
        if ok then return end
        unpinned=tostring(why)
        log('stage: view not pinned: '..unpinned)
        if pin then pcall(Doro.remove,pin); pin=nil end
    end
    -- The camera gone; the view back to the stage (the pawn without one) while the camera still holds it.
    local function unpin()
        local d=pin
        unpinned=nil
        if not d then return end
        pin=nil
        local ok,why=pcall(function()
            local pc=U.controller()
            local view=pc and valid(pc:GetViewTarget())
            if not (view and Doro.same(view,d.path)) then return end
            pc:SetViewTargetWithBlend(again() or pc:K2_GetPawn(),0,0,0,false)
        end)
        if not ok then log('stage: view not given back: '..tostring(why)) end
        pcall(Doro.remove,d)
    end
    -- After our entry, which runs no SB menu page: Menu_Start, then Menu_Loop once Start is over, then nothing more on
    -- that stage until the next entry: Menu_Loop goes on by itself, a new PlayShow would start it again. Called again
    -- while the stage is entered. A refused PlayShow is logged once and not tried again on that stage.
    function self.pose()
        local s,none=find()
        if not s then return false,none end
        local addr=U.address(s)
        if posed~=addr then
            unpin()
            posed,started,looped,refused=addr,false,false,nil
        end
        if refused then return false,refused end
        pin_view(s)
        if looped then return true end
        for _,tag in ipairs(Stage.SHOWS) do
            if s:IsPlayingShow(FName(tag)) then
                looped=tag==Stage.SHOWS[2]
                return true
            end
        end
        local tag=Stage.SHOWS[started and 2 or 1]
        still_on(s) -- A show start may put the stage's physics back: stilled before and after it, then held.
        if not s:PlayShow(FName(tag),{bBlendCamera=false},true) then
            refused='the menu stage did not play '..tag
            log('stage: '..refused)
            return false,refused
        end
        started,looped=true,started
        log('stage: '..tag..' played')
        still_on(s)
        return true
    end
    -- NotifyBP_SetupTarget's post-hook: SB has just rebuilt the stage EVE. A field that no longer holds what the swap
    -- put is SB's new value: it is kept in place of the old one, so a later off writes the rebuilt look back.
    -- studio: the hook's context (the stage SB rebuilt).
    local function shown_again(studio)
        if not shown then return end
        local s=valid(studio)
        local p=s and U.address(s)==at and parts(s)
        if not p then return end
        local now=read_all(p)
        for _,k in ipairs(ORDER) do
            for _,f in ipairs(FIELDS) do
                if not same(now[k][f],put[k][f]) then kept[k][f]=now[k][f] end
            end
        end
        local id=shown
        local ok,why=swap(p,Roster.get(id))
        if ok then
            still_on(s)
            log('stage: '..id..' shown again after SB rebuilt the stage')
        else
            forget()
            log('stage: '..id..' not shown again after SB rebuilt the stage: '..why)
        end
    end
    -- SB's own menu (our entry off): the row worn on the pawn on the stage EVE, or EVE's own look when none is worn.
    -- studio: the stage SB rebuilt. A row shown on another stage (the last map's) counts as none on this one (seen in
    -- game on 2026-12-07: Lily shown on the Online map's stage, EVE on SBO Xion's).
    local function follow(studio)
        if entered or not o.worn then return end
        local want=o.worn()
        local s=valid(studio)
        local here=s and U.address(s)
        if want==shown and (here==nil or here==at) then return end
        local ok,line
        if want then ok,line=self.show(want) else ok,line=self.off() end
        if not ok then log('stage: the worn character not followed: '..tostring(line)) end
    end
    -- The rebuild hook's body: SB's write moved, the row shown goes on again, then SB's own menu follows the worn row
    -- in fit mode. Fit mode ends before the rebuild's read: our hidden body and cleared overrides are no values of
    -- SB's. The follower waits hidden with what it wears: fit_on keeps an equipped suit on it. Emptied when fit mode
    -- stays off.
    function self.rebuilt(studio)
        if fitting then fit_read() end
        local was=fitting
        local held=fit_off(true)
        shown_again(studio)
        follow(studio)
        fit_on(valid(studio),was)
        local f=fitting
        if held and not (f and f.c and U.address(f.c)==U.address(held)) then
            local ok,why=pcall(Fit.empty,held)
            if not ok then log('stage: fit mode not ended cleanly: '..tostring(why)) end
        end
    end
    -- The dress hook's body (Stage.APPLY): SB dressed the component comp. On fit mode's MeshBody, the next frame
    -- reads it with no Stage.READ wait. The read itself compares the mesh: a dress of another slot moves nothing.
    function self.applied(_,_,comp)
        local f=fitting
        if not f or dressed then return end
        local ok,mine=pcall(function() return U.address(comp)==U.address(f.body) end)
        if ok and mine then dressed={frames,os.clock()} end
    end
    hooks={{Stage.HOOK,self.rebuilt,'rebuild hook'}}
    if o.worn then hooks[2]={Stage.APPLY,self.applied,'dress hook'} end
    -- sbo character stage on: SB's menu stage entered from the DLL. A new entry plays the menu show from its start.
    function self.enter()
        local a,why=ask('enter')
        if a=='on' or a=='entering' then
            fit_off() -- Our entry picks its own row.
            if not entered then posed=nil end
            entered=true
            still_on(again())
            log('stage: entered ('..a..')')
            return true,'The menu stage is on. sbo character stage off closes it.'
        end
        if a=='busy' then return false,Stage.BUSY end
        if a=='missing' then return false,Stage.MISSING end
        return false,a=='off' and REFUSED or why or ('sbo_stage_enter answered '..tostring(a))
    end
    -- Our entry ended on the DLL's fault: the stage stays until SB's own menu leaves it.
    local function stuck()
        log('stage: the native part stopped while the stage was entered: open and close the game menu to leave it')
        if o.stuck then o.stuck() end
    end
    -- The DLL's leave. wait: asked again at each tick.
    function self.leave()
        unpin() -- Before the DLL's leave, which gives SB's kept view back.
        local a,why=ask('leave')
        if a=='off' and entered then stuck() end
        retry=a=='wait'
        if a=='wait' then return true,'The menu stage closes once its view switch is done.' end
        entered=false
        if a=='leaving' then log('stage: left'); return true,'The menu stage closes.' end
        if a=='idle' then return true,'The menu stage is not on.' end
        return false,a=='off' and REFUSED or why or ('sbo_stage_leave answered '..tostring(a))
    end
    -- sbo character stage off and sbo off: EVE's look back on the stage, then the leave.
    function self.close()
        local ok,line=self.off()
        if not o.native then return ok,line end
        local left,why=self.leave()
        if not ok then return false,line end
        return left,left and line..' '..why or why
    end
    -- The DLL's state word (Stage.ANSWERS), or nil and why.
    function self.state() return ask('state') end
    -- An argument of a hook for the probe's line: an object's full name, a name's text, else the value.
    local function said(v)
        v=U.value_of(v)
        if type(v)~='userdata' and type(v)~='table' then return tostring(v) end
        local ok,t=pcall(function() return text(v:GetFullName()) end)
        if ok and t then return t end
        ok,t=pcall(text,v)
        return ok and t and tostring(t) or tostring(v)
    end
    -- sbo character probe fit: the studio's dress events and MeshBody's mesh logged for Stage.PROBE s.
    function self.probe()
        local s,none=find()
        if not s then return false,none end
        probing,probe_until,probe_seen=true,os.clock()+Stage.PROBE,nil
        local on={}
        for _,ev in ipairs(Stage.EVENTS) do
            for _,path in ipairs(probe_hooked[ev] and {} or {Stage.STUDIO..':'..ev,'/Script/SB.SBStudioActor:'..ev}) do
                local ok,e=pcall(o.hook,path,function(ctx,...)
                    if os.clock()>probe_until then return end
                    local args={}
                    for i=1,select('#',...) do args[i]=said((select(i,...))) end
                    log('stage probe: '..ev..' on '..said(ctx)..': '..table.concat(args,', '))
                end)
                if ok then
                    probe_hooked[ev]=path:find('^/Script/') and "on SBStudioActor's own: it may stay silent"
                        or 'on the Blueprint'
                    break
                end
                log('stage probe: no hook on '..path..': '..tostring(e))
            end
            on[#on+1]=ev..(probe_hooked[ev] and ' hooked '..probe_hooked[ev] or ' not hooked')
        end
        log('stage probe: on for '..Stage.PROBE..' s: '..table.concat(on,', '))
        return true,'The fit probe logs for '..Stage.PROBE..' s: open the Equipment page, rest on a closet row, '
            ..'then on an SB row, then move between them.'
    end
    local function probe_read(now)
        if now>probe_until then probing=false; log('stage probe: done'); return end
        local s=again()
        local body=s and valid(s.MeshBody)
        local mesh=body and (mesh_of(body) or 'no mesh') or 'no stage'
        if mesh~=probe_seen then probe_seen=mesh; log('stage probe: MeshBody wears '..mesh) end
    end
    -- Each frame (characters/wiring.lua's character_frame): fit mode's read while SB's menu is open and the probe's,
    -- once a Stage.READ s. The dress hook on fit mode's MeshBody makes fit mode read at once. Under a closet look it
    -- reads each frame: the closet's off may empty the follower while MeshBody is hidden, which leaves the head alone.
    -- It does too while something loads.
    function self.frame()
        frames=frames+1
        local fit=fitting and open
        if not (fit or probing) then return end
        local now=os.clock()
        local f=fit and fitting
        local each=f and (dressed or f.kind=='look' or f.kind=='her' or f.wait or f.late)
        if not each and now-read_last<Stage.READ then return end
        read_last=now
        if probing then probe_read(now) end
        if fit then fit_read(); waited() end
    end
    -- The object paths the stage puts beside a closet look of mesh with the material paths mats on the follower of
    -- studio: the neck band and the row's skin materials. None without fit mode there. The closet asks them async with
    -- the look's own assets, so neither the band nor the skin loads once the look is on. The mesh is found, never
    -- loaded: one that is not in memory names none of its own materials.
    function self.beside(studio,mesh,mats)
        local f,out,seen=fitting,{},{}
        if not (mesh and self.body(studio)) then return out end
        if f.n and Stage.NECK_UNDER_LOOKS==true then
            local own=f.necks and f.necks[mesh]
            out[1]=own and not neck_lost[own] and own or f.neck
        end
        if not f.skin then return out end
        local on=Roster.skin_on(f.skin,mesh)
        local function add(from)
            local to=from and on[from]
            if to and not seen[to] and not f.skin_lost[to] then seen[to],out[#out+1]=true,to end
        end
        for _,p in ipairs(mats or {}) do add(p) end
        local m=Wear.find(mesh)
        U.each(m and m.Materials or {},function(_,slot)
            local own=asset_of(valid(slot.MaterialInterface))
            add(own and path_of(own))
        end)
        return out
    end
    -- The characters tick (characters/wiring.lua wraps wear's).
    function self.tick()
        -- The rebuild and dress hooks from the studio's class, once the keep holds it: SB's first menu open finds them
        -- registered.
        if not class_tried and o.worn and keep.serves(Stage.STUDIO) then
            class_tried=true
            register(function(name,ok,e)
                log(ok and 'stage: '..name..' on (the keep holds the studio)'
                    or 'stage: no '..name..' yet: '..tostring(e))
            end)
        end
        if fitting then
            open=o.menu~=nil and o.menu()==true
            if open then fit_tick() end
        end
        if not ticked then
            ticked=true
            if not fitting and o.menu and o.menu() then -- One walk, only with SB's menu open.
                local ok,why=pcall(function() leftover(find()) end)
                if not ok then log('stage: the follower of an earlier Lua load not emptied: '..tostring(why)) end
            end
            local a=ask('state')
            if a=='on' or a=='entering' then
                log('stage: still entered from an earlier Lua load ('..a..'): leaving it')
                self.leave()
                return
            end
        end
        if retry then self.leave() return end
        if hold then
            if os.clock()>hold then hold=nil
            else
                local h=hold
                still_on(again(),true)
                hold=h -- The re-apply keeps the deadline: only a show, an entry or a show start starts it again.
            end
        end
        if entered then
            local a=ask('state')
            if a=='on' then self.pose()
            elseif a~='entering' then
                if a=='off' then stuck() end
                unpin() -- SB's own exit or a map change: SB moved the view itself.
                entered=false
            end
        end
    end
    return self
end
return Stage
