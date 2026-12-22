-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The face-and-hair hook of plan C, its first part: a probe line at each NotifyBP_SetMesh of EVE's Blueprint. SB fires
-- that event from ASBCharacter::SetMeshInfo (0x1420c0ba0) once a slot is dressed: ProcessEvent (vtable +0x218) at
-- 0x1420c21df on the FName at 0x146f6cd50, which FUN_14082e880 makes from "NotifyBP_SetMesh" (0x145d960a0). Its one
-- parameter is the slot, a byte (R13B at 0x1420c21cc, the slot SetMeshInfo checks against the count at 0x1420c0d06).
-- EVE's Blueprint implements it with an empty graph (pak, READS-SUMMARY R12), so the post-hook is the only code that
-- runs there. The line: the slot, the body's mesh path (EVE's Mesh), the pawn's address and whether it is the local
-- player's pawn. Nothing is written. The hook is registered once the local EVE is an instance of the Blueprint (its
-- class is then loaded), once a Lua load, with no object lookup by path (a StaticFindObject of a path not in memory
-- costs 25 to 35 ms in game); characters/wiring.lua drops every call while the module is off.
-- Tachy mode (plan C, S12): a post-hook on the same class's NotifyShowEvent(EventTagName, CustomNameValue). At 'Start'
-- with tag Tachy or TachyFusion the Blueprint has set Mesh to its Tachy mesh (CH_P_EVE_10, CH_P_EVE_Fusion or
-- CH_P_EVE_Fusion_NoAcc) and each of Mesh's slots to that mesh's own material (bytecode statements 28591 and 1068 to
-- 1237, two decoders, READS P-4). The hook then sets the chosen Lily row's cut of that mesh. Each slot gets the
-- cut's own material. At 'End' the Blueprint puts back the mesh and materials it saved at 'Start' (statements 27768,
-- 5610 to 5669): the suit's cut that SetMeshInfo dressed. The rule's tachy (o.rule.tachy) puts the row's other parts
-- again at 'Start' once the cut is on (review F4). With no cut on (no Lily row, or its cut does not load) and at 'End'
-- the rule decides the body as a slot 0 event: EVE's own head with SB's Tachy mesh, the row's again after it.
local U=require('core.unreal')
local Face={}
Face.CLASS='/Game/Art/Character/PC/CH_P_EVE_01/Blueprints/CH_P_EVE_01_Blueprint.CH_P_EVE_01_Blueprint_C'
Face.EVENT=Face.CLASS..':NotifyBP_SetMesh'
Face.SHOW=Face.CLASS..':NotifyShowEvent'
Face.TACHY={Tachy=true,TachyFusion=true}
-- o: log(line); her() the local player's EVE or nil; hook(path, cb) the wiring's RegisterHook behind the module's off
-- switch; rule (optional) Face.rule's object, given each event of the local pawn first; body(slot, path, skeleton)
-- (optional) each event of the local pawn with the body's mesh path and that mesh's skeleton (characters/size.lua's
-- claim in SB's dress); tachy_cut(mesh) (optional) the object path of the chosen Lily row's cut of a Tachy mesh, nil
-- for none; load(path) the object at a path, loaded.
function Face.new(o)
    local self={}
    local registered=false
    local seen -- The address of the last local pawn an event came from.
    local function path_of(x)
        local ok,p=pcall(function() return U.text(x:GetFullName()):match('^%S+ (.+)$') end)
        return ok and p or '?'
    end
    -- One event: pawn the Blueprint instance, slot its byte; why (optional) said after the line.
    function self.event(pawn,slot,why)
        local found,me=pcall(o.her)
        local here=found and me~=nil and U.address(me)==U.address(pawn)
        local body=U.valid(pawn.Mesh)
        local mesh=body and U.valid(body.SkeletalMesh)
        o.log(string.format('SetMesh slot %s body %s pawn %s %s%s',tostring(slot),mesh and path_of(mesh) or '-',
            tostring(U.address(pawn)),here and 'local' or 'other',why and ' ('..why..')' or ''))
        if here then seen=U.address(pawn) end
        if here and o.rule then o.rule.event(pawn,slot,mesh and path_of(mesh) or nil) end
        if here and o.body then o.body(slot,mesh and path_of(mesh) or nil,mesh and U.valid(mesh.Skeleton) or nil) end
    end
    -- One NotifyShowEvent: at Tachy mode's Start on the local pawn, the cut of the Tachy mesh the Blueprint just set.
    function self.show(pawn,tag,value)
        if not (Face.TACHY[tag] and (value=='Start' or value=='End') and o.tachy_cut) then return end
        local found,me=pcall(o.her)
        if not (found and me~=nil and U.address(me)==U.address(pawn)) then return end
        local rule=o.rule and o.rule.tachy or function() end
        if value=='End' then return rule(pawn,false) end
        local body=U.valid(pawn.Mesh)
        local mesh=body and U.valid(body.SkeletalMesh)
        local path=mesh and path_of(mesh)
        local cut=path and o.tachy_cut(path)
        if not cut then return rule(pawn,false) end
        local ok,e=pcall(function()
            local m=assert(o.load(cut),'not loaded')
            body:SetSkeletalMesh(m,true)
            U.each(m.Materials,function(i,slot) body:SetMaterial(i-1,U.valid(slot.MaterialInterface)) end)
        end)
        o.log(ok and 'tachy '..tag..': '..path..' as '..cut or 'tachy '..tag..': '..cut..' not put: '..tostring(e))
        rule(pawn,ok)
    end
    -- Each characters tick: the hook registered once the local EVE is of the Blueprint's class.
    function self.tick()
        if registered then return end
        local ok,class=pcall(function()
            local me=o.her()
            return me and path_of(me:GetClass())
        end)
        if not (ok and class==Face.CLASS) then return end
        registered=true
        local ok,e=pcall(o.hook,Face.EVENT,function(ctx,slot)
            local pawn=U.valid(ctx:get())
            if pawn then self.event(pawn,slot and slot:get()) end
        end)
        o.log(ok and 'face hook on '..Face.EVENT or 'face hook not registered: '..tostring(e))
        local function name(p) local ok,t=pcall(U.text,p) return ok and t or nil end
        ok,e=pcall(o.hook,Face.SHOW,function(ctx,tag,value)
            local pawn=U.valid(ctx:get())
            if pawn then self.show(pawn,name(tag),name(value)) end
        end)
        o.log(ok and 'face hook on '..Face.SHOW or 'face hook not registered: '..tostring(e))
    end
    -- Each characters tick in Coop (plan C, S19): a local EVE no event came from yet is read once as a slot 0 event.
    -- The first EVE of a Lua load is one: the hook is registered at a tick after SB's first dress of her.
    function self.look()
        if not registered then return end
        local ok,me=pcall(o.her)
        me=ok and U.valid(me) or nil
        if me and U.address(me)~=seen then self.event(me,0,'read at the tick') end
    end
    return self
end
-- The hook's rule (plan C, S9), on the local player's pawn only. A slot 0 event whose body is the chosen row's body or
-- Lily cut puts that row on her other parts. The chosen row is the Lily row the store keeps for the coop slot (o.row:
-- its cut, or her own body for a suit with no cut) or the row of the SBOChar_ item in slot 5 (o.slot5, its body), never
-- the mesh alone: raven's body CH_P_EVE_11_1 is SB's suit BS_Raven_Hair, scarlet's CH_P_EVE_Nikke_01 is SB's suit
-- BS_Nikke_01 (review F1). Slot 5 is read at each slot 0 event: SB's equip FUN_141a88130 (called by
-- SBPresentation::FSBActorEquip::Execute at 0x141b26e88) files the item in its equipped map, first argument +0x3e8
-- (0x141a88238, 0x141a88256), before it calls the dress FUN_141a71fc0 (0x141a8853a, 0x141a885b0); decompile and
-- disassembly, build 26123051. Whether the map characters/sb.lua reads (the logic FSB's) is filed as early is not
-- read: each characters tick (self.tick) reads slot 5 again. It decides the body again once slot 5 changed. It does so
-- too once her body wears another mesh than at the last decision: Stellar Closet and sbo wear put one on with no slot
-- event. The row goes on: the row's face on Mesh_Face (hide_face: Mesh_Face hidden), its physics asset and its own
-- materials on the body (Raven's physics, Scarlet's slot 1 skin), its hair on SBHair (mesh, AnimBP class, physics
-- asset, rotation, location; SBHair's overrides taken off), the hair components hidden under hide_hair (the
-- ponytails) and ACC_HairPin hidden. A cut also gets the row's neck band on a follower tagged Face.NECK; a roster
-- body has it emptied (the stage's rule, characters/stage.lua's neck). Every other slot event
-- while such a body is on puts what SB changed back on the row's (SB dressed EVE's hair item, or replays her face):
-- each part is written only where it differs. SB's row apply FUN_141a72340 dresses first (CALL 0x14227ac90 at
-- 0x141a7276e), then runs its colour step (CALL 0x1420c2e40 at 0x141a72e20) and its ponytail rule (0x141a72ea4 to
-- 0x141a72ef9, FUN_141a741c0 to FUN_14203bb10), all after the event returns. FUN_14203bb10 shows or hides slot 3 (the
-- ponytail) and every ACC_HairPin only when character +0x2f88 changes (CMP at 0x14203bb19, write at 0x14203bb2e):
-- the switch from an SBOChar_ row to an EVE suit shows them after the event. The colour step can repaint SBHair.
-- So after each event while such a body is on, frame() runs the same writes once at the next frame (no write when
-- nothing differs, no band write). Read in Ghidra (decompile and disassembly), build 26123051.
-- A slot 0 event with any other body gives back what the hook changed, on the pawn it changed only: the face is the
-- class default of Mesh_Face, read at run time from its component template Face.FACE (o.template); the physics asset
-- it set is cleared while the body still holds it; SBHair gets SB's own dress of it back (read on that pawn before the
-- hook's first write over it, then again at each SB dress of it; G-6 gave no call that dresses the hair item again);
-- the components it hid are shown (SB's own SetVisibility rule then holds); the band is emptied. With no roster body
-- or cut before or now it writes nothing: plain EVE is never changed.
-- Tachy mode (S12, review F4), on the pawn the rule's body is on: the row's parts go on again where they differ (SB's
-- restore may change the face or the hair) with the band worn on the new body. That happens at 'Start' once the hook
-- put the row's cut of the Tachy mesh. It happens again at 'End' once the Blueprint put the suit's body back. Without
-- a cut SB's Tachy mesh is a body of another kind: what the hook changed is given back until 'End'. With the cut SB may
-- show the ponytail and the hairpin again during Tachy mode: each tick until 'End' asks the next frame's pass again.
-- The template: export Mesh_Face_GEN_VARIABLE (SBSkeletalMeshComponent) with outer CH_P_EVE_01_Blueprint_C, the
-- template of the Blueprint's SCS node for Mesh_Face, holding SkeletalMesh CH_P_EVE_Face_Jali3 (EVE_01's pak data,
-- build 26123051: two parsers agree on the export and its outer, its name is in the package's name table).
Face.FACE=Face.CLASS..':Mesh_Face_GEN_VARIABLE'
Face.NECK='SBOFitNeck' -- The stage's band tag (characters/stage.lua's Stage.NECK).
-- o: log(line); cut(path) the roster id of a Lily cut's row (nil for another mesh); row() the Lily row the store keeps
-- for the coop slot played (nil off the coop save); slot5() SB's slot 5 alias now (false for none, nil unread); her()
-- the local player's EVE or nil; template() the face template's mesh (nil when unread); load(path) and class_of(path)
-- (characters/wear.lua's); store (optional) sbo-character-face.txt through link.store: what the hook changed on the
-- pawn, so a Lua reload over a worn character can still give it back. Its line: the pawn's address, the names of what
-- did holds, the physics asset set, then SBHair as SB dressed it (Wear.hair_fields), tab-separated. None: no file.
function Face.rule(o)
    local Wear,Fit,Roster=require('characters.wear'),require('characters.fit'),require('characters.roster')
    local self={}
    local on -- {id=, kind='body' or 'cut', pawn=<address>}: the roster id whose body or cut is on slot 0.
    -- What the hook changed on pawn did.pawn: face (a row's face is on), face_hidden, physics (the path it set), hair,
    -- hidden={<hair component>=true}, pin, band (the follower), band_on (the band's path).
    local did
    local sb_hair -- {pawn=, h=Wear.read_hair}: SBHair as SB's own dress left it on that pawn.
    local due=false -- The next frame's pass.
    local five -- SB's slot 5 alias at the last slot 0 decision (nil unread).
    local dressed -- The body's mesh path at that decision, or the Tachy cut put since.
    local tachy=false -- Tachy mode on the rule's pawn, from its 'Start' to its 'End'.
    local store=o.store or {save=function() end,load=function() end,clear=function() end}
    local written=false -- The store's line, nil for none; false until its read in this Lua load.
    -- did and sb_hair as the Lua load before this one left them, read once before their first use.
    local function recall()
        if written~=false then return end
        written=store.load()
        local f={}
        for x in ((written or '')..'\t'):gmatch('([^\t]*)\t') do f[#f+1]=x end
        local pawn=tonumber(f[1])
        if not pawn then return end
        did={pawn=pawn,hidden={},physics=f[3]~='' and f[3] or nil}
        for w in (f[2] or ''):gmatch('[^,]+') do did[w]=true end
        for _,n in ipairs(Wear.HAIRS) do did.hidden[n],did[n]=did[n],nil end
        local h=Wear.hair_of({table.unpack(f,4)})
        sb_hair=h and {pawn=pawn,h=h}
    end
    -- did and sb_hair into the store, written only on a change; the file goes with did.
    local function keep()
        local line
        if did then
            local w={}
            for _,k in ipairs({'face','face_hidden','hair','pin','band_on'}) do if did[k] then w[#w+1]=k end end
            for _,n in ipairs(Wear.HAIRS) do if did.hidden[n] then w[#w+1]=n end end
            local h=sb_hair and sb_hair.pawn==did.pawn and Wear.hair_fields(sb_hair.h) or {}
            line=table.concat({did.pawn,table.concat(w,','),did.physics or '',table.unpack(h)},'\t')
        end
        if line==written then return end
        written=line
        if not line then return store.clear() end
        local ok,why=store.save(line)
        if ok==false then o.log('face rule: sbo-character-face.txt not written ('..tostring(why)..')') end
    end
    local function path_of(x)
        local ok,p=pcall(function() return U.text(x:GetFullName()):match('^%S+ (.+)$') end)
        return ok and p or nil
    end
    local function mesh_of(c) local m=U.valid(c.SkeletalMesh); return m and path_of(m) or nil end
    local function need(path) return assert(o.load(path),tostring(path)..' cannot be loaded') end
    -- The chosen row whose cut or body path is with its kind; nil for none. alias: SB's slot 5 alias.
    local function owner(path,alias)
        if not path then return nil end
        local kept=o.row()
        local row=kept and Roster.get(kept)
        if row and o.cut(path)==kept then return kept,'cut' end
        if row and row.body==path then return kept,'body' end
        local id=type(alias)=='string' and alias:match('^SBOChar_(.+)$')
        if id and Roster.get(id) and Roster.get(id).body==path then return id,'body' end
    end
    local function parts(pawn)
        local p={eve=pawn,body=U.valid(pawn.Mesh),face=U.valid(pawn.Mesh_Face),hairs={}}
        for _,n in ipairs(Wear.HAIRS) do p.hairs[n]=U.valid(pawn[n]) end
        if p.body and p.face then p.pin=Wear.pin_of(pawn,o.log) end
        return p
    end
    local function override_of(c,slot)
        local m
        U.each(c.OverrideMaterials,function(i,x) if i-1==slot then m=U.valid(x) end end)
        return m and path_of(m) or nil
    end
    local function shown(c,w,n)
        if c and c.bHiddenInGame==true then c:SetHiddenInGame(false,false); w[#w+1]=n..' shown' end
    end
    -- The neck band off p, found by its tag when an earlier Lua load put it on.
    local function band_off(p)
        local c=did.band or Fit.find(p.eve,p.body,Face.NECK)
        if c then Fit.empty(c) end
        did.band_on=nil
    end
    -- The row on p, written only where it differs; band: the neck band's step too (slot 0 events). Returns the writes.
    local function put(p,row,kind,addr,band)
        if not (did and did.pawn==addr) then did={pawn=addr,hidden={}} end
        local w={}
        if row.hide_face then
            if p.face.bHiddenInGame~=true then p.face:SetHiddenInGame(true,false); did.face_hidden=true; w[#w+1]='face hidden' end
        else
            if did.face_hidden then shown(p.face,w,'face'); did.face_hidden=nil end
            if row.face and mesh_of(p.face)~=row.face then
                p.face:SetSkeletalMesh(need(row.face),true); did.face=true; w[#w+1]='face'
            elseif not row.face and did.face then
                local m=o.template()
                if m then p.face:SetSkeletalMesh(m,true); did.face=nil; w[#w+1]='face default' end
            end
        end
        local physics=U.valid(p.body.PhysicsAssetOverride)
        physics=physics and path_of(physics) or nil
        if row.physics and physics~=row.physics then
            p.body:SetPhysicsAsset(need(row.physics),true); did.physics=row.physics; w[#w+1]='physics'
        elseif not row.physics and did.physics then
            if physics==did.physics then p.body:SetPhysicsAsset(nil,true); w[#w+1]='physics cleared' end
            did.physics=nil
        end
        for _,m in ipairs(row.materials or {}) do
            if override_of(p.body,m.slot)~=m.path then p.body:SetMaterial(m.slot,need(m.path)); w[#w+1]='slot '..m.slot end
        end
        local c,h=p.hairs[Wear.HAIRS[1]],row.hair
        if c and h then
            local now=mesh_of(c)
            if not Wear.is_roster_hair(now) then sb_hair={pawn=addr,h=Wear.read_hair(c)} end
            if now~=h.mesh then
                c:SetSkeletalMesh(need(h.mesh),true)
                c:SetAnimClass(h.anim and assert(o.class_of(h.anim),h.anim..' cannot be loaded') or nil)
                c:SetPhysicsAsset(h.physics and need(h.physics) or nil,true)
                c:K2_SetRelativeRotation(h.rotation,false,{},false)
                c:K2_SetRelativeLocation(h.location,false,{},false)
                did.hair=true; w[#w+1]='hair'
            end
            local slots={}
            U.each(c.OverrideMaterials,function(i,x) if U.valid(x) then slots[#slots+1]=i-1 end end)
            for _,s in ipairs(slots) do c:SetMaterial(s,nil) end
            if #slots>0 then w[#w+1]='hair overrides off' end
        elseif c and did.hair and sb_hair and sb_hair.pawn==addr then
            Wear.hair_back(c,sb_hair.h); did.hair=nil; w[#w+1]='hair back' -- A row without hair after one with hair.
        end
        for _,n in ipairs(Wear.HAIRS) do
            local x=p.hairs[n]
            local hide=row.hide_hair==true and not (n==Wear.HAIRS[1] and h)
            if x and hide and x.bHiddenInGame~=true then x:SetHiddenInGame(true,false); did.hidden[n]=true; w[#w+1]=n..' hidden'
            elseif x and not hide and did.hidden[n] then shown(x,w,n); did.hidden[n]=nil end
        end
        if p.pin and p.pin.bHiddenInGame~=true then p.pin:SetHiddenInGame(true,false); did.pin=true; w[#w+1]='hairpin hidden' end
        if band then
            local want=kind=='cut' and row.neck or nil
            local ok,e=pcall(function()
                if want then
                    did.band=did.band or Fit.follower(p.eve,p.body,Face.NECK)
                    Fit.wear(did.band,need(want),nil,p.body) -- Again at each body: the bone map follows the new body.
                    did.band_on=want; w[#w+1]='band'
                elseif did.band_on then
                    band_off(p); w[#w+1]='band emptied'
                end
            end)
            if not ok then o.log('face rule: the neck band left off: '..U.why(e)) end
        end
        return w
    end
    -- What the hook changed on p given back; did goes.
    local function give_back(p)
        local w={}
        if did.face then
            local m=o.template()
            if m then p.face:SetSkeletalMesh(m,true); w[#w+1]='face default'
            else w[#w+1]='face default unread: the row\'s face stays until the next load' end
        end
        if did.face_hidden then shown(p.face,w,'face') end
        local physics=U.valid(p.body.PhysicsAssetOverride)
        if did.physics and physics and path_of(physics)==did.physics then
            p.body:SetPhysicsAsset(nil,true); w[#w+1]='physics cleared'
        end
        local c=p.hairs[Wear.HAIRS[1]]
        if did.hair and c then
            if sb_hair and sb_hair.pawn==did.pawn then Wear.hair_back(c,sb_hair.h); w[#w+1]='hair back'
            else w[#w+1]='no hair of SB seen on this EVE: the row\'s hair stays until SB dresses her hair' end
        end
        for n in pairs(did.hidden) do shown(p.hairs[n],w,n) end
        if did.pin then shown(p.pin,w,'hairpin') end
        if did.band_on then band_off(p); w[#w+1]='band emptied' end
        did=nil
        return w
    end
    local function said(what,w) if #w>0 then o.log('face rule '..what..': '..table.concat(w,', ')) end end
    -- One event of the local pawn: slot, the body's mesh path.
    function self.event(pawn,slot,path)
        local addr=U.address(pawn)
        local p=parts(pawn)
        if not (p.body and p.face) then return end
        recall()
        local ok,e=pcall(function()
            if slot==0 then
                five,dressed=o.slot5(),path
                local id,kind=owner(path,five)
                if id then
                    on={id=id,kind=kind,pawn=addr}
                    said(id..' '..kind,put(p,Roster.get(id),kind,addr,true))
                else
                    on,tachy=nil,false
                    if did and did.pawn==addr then said('give-back for '..tostring(path),give_back(p)) end
                end
            elseif on and on.pawn==addr then
                said(on.id..' at slot '..tostring(slot),put(p,Roster.get(on.id),on.kind,addr,false))
            end
        end)
        if not ok then o.log('face rule at slot '..tostring(slot)..': '..U.why(e)) end
        due=on~=nil and on.pawn==addr
        keep()
    end
    -- Each characters tick on the coop save: once slot 5 or the local pawn's body mesh changed since the last slot 0
    -- decision, her body is decided again as a slot 0 event.
    function self.tick()
        if tachy then due=true end
        local found,me=pcall(o.her)
        local body=found and me and U.valid(me.Mesh)
        local path=body and mesh_of(body)
        if path and (path~=dressed or o.slot5()~=five) then self.event(me,0,path) end
    end
    -- Tachy mode on pawn (Face.new's show): start true once the row's cut of the Tachy mesh is on, the row's parts and
    -- the band again. Else the body the Blueprint put there is decided as a slot 0 event ('End', or 'Start' with no cut).
    function self.tachy(pawn,start)
        local addr=U.address(pawn)
        tachy=start==true and on~=nil and on.pawn==addr
        if not start then
            local body=U.valid(pawn.Mesh)
            return self.event(pawn,0,body and mesh_of(body))
        end
        if not tachy then return end
        local p=parts(pawn)
        if not (p.body and p.face) then return end
        dressed=mesh_of(p.body)
        local ok,w=pcall(put,p,Roster.get(on.id),'cut',addr,true)
        if ok then said(on.id..' tachy start',w) else o.log('face rule tachy: '..U.why(w)) end
        due=true
        keep()
    end
    -- Each frame (main/frame.lua's character_frame): the pass after an event.
    function self.frame()
        if not due then return end
        due=false
        local found,me=pcall(o.her)
        if not (on and found and me and U.address(me)==on.pawn) then return end
        local p=parts(me)
        if not (p.body and p.face) then return end
        local ok,w=pcall(put,p,Roster.get(on.id),on.kind,on.pawn,false)
        if ok then said(on.id..' next frame',w) else o.log('face rule next frame: '..U.why(w)) end
        keep()
    end
    -- The roster id whose body or cut is on slot 0 of the local pawn now, or nil.
    function self.worn() return on and on.id or nil end
    -- The module off or sbo off: what the hook changed given back on the local pawn; nothing worn.
    function self.off()
        on,due,tachy=nil,false,false
        recall()
        local found,me=pcall(o.her)
        local p=did and found and me and U.address(me)==did.pawn and parts(me)
        if p and p.body and p.face then
            local ok,w=pcall(give_back,p)
            if ok then said('off',w) else o.log('face rule off: '..U.why(w)) end
        end
        did=nil
        keep()
    end
    return self
end
return Face
