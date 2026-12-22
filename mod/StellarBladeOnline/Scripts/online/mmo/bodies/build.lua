-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- A realm body in the world (DESIGN 10.2): a plain /Script/Engine.Actor at her place, tagged SBORealmBody, collision
-- off, its root a SceneComponent the native part places (the capsule centre the wire carries). Under it the body mesh
-- with her own Mesh's relative place (the offset from her capsule centre to her feet), collision profile NoCollision,
-- shadows and URO (bEnableUpdateRateOptimizations, the engine's thresholds) on, the realm AnimBP (DESIGN 10.3: its
-- class set on the AnimBlueprint mode, EvePonytail on for an EVE body) or, without it, the single-node mode with the
-- locomotion blend space, VisibilityBasedAnimTickOption OnlyTickPoseWhenRendered (3:
-- EVisibilityBasedAnimTickOption's enumerator table 0x14665ff00, Ghidra, build 26123051), its physics asset and
-- materials. The face on the body with SetMasterPoseComponent(body); each piece (hair, ponytail, accessories) at its
-- socket with its relative place and its AnimBP, or with the body's pose when it has no socket; a ponytail's cloth
-- collision set before its mesh. Each of those meshes lit as her own Mesh (look: her lighting channels and custom
-- depth). Everything hidden in game until the native part's first placement shows it. The clip
-- keeper: one hidden, never ticking actor whose keeper components each hold a clip through SetAnimation (the Doro way,
-- core/actors.lua), so the engine never unloads a clip a body may play. The simple tier (DESIGN 10.4) on the same
-- actor: the body single-node on the locomotion blend space, every mesh without shadow at its last LOD, the hair
-- AnimBPs cleared, earrings and face accessories out of sight, the body's post-process AnimBP off
-- (USkeletalMeshComponent.SetDisablePostProcessBlueprint: native table entry 0x146659b50, exec 0x1449222b0, which
-- writes bDisablePostProcessBlueprint +0xbf2 bit 0; Ghidra, build 26123051). The name tag (DESIGN 10.7): a text line
-- on the body mesh 200 cm over her feet, as the partner's (online/partner/puppet.lua). Gear (DESIGN 10.2): by the gear
-- bits of sbo-realm-bodies.txt (online/mmo/bodies/feed.h), EVE's sword or gun mode's rifle at the hand socket on the
-- full tier, the bike under her on both tiers; each made once on the body, shown and hidden after, the rifle and the
-- bike never ticking (their reference pose: no wheel motion), each lit as her own Mesh like the body. The sword (#240,
-- DESIGN 3): one component in hand or folded in her hair, moved between the two sockets; single node, ticking, on SB's
-- unfold or fold clip; the edge material's Opacity as SB's fold and unfold Shows leave it. The body bench's switches
-- (DESIGN 13, sbo realm benchset) on the full tier: post off sets the post-process AnimBP off as on the simple tier,
-- hair off clears the hair AnimBPs, springs off sets the Alpha of each SB spring bone node of the realm AnimBP (a
-- struct property AnimGraphNode_SpringBone* of its class, UE4SS reflection) to 0, springs on back to the Alpha read
-- first.
-- o: find(path) -> a class; identity() -> an identity transform; valid(object) -> it or nil; value(v) -> v unwrapped;
-- label(actor, size) -> a text component (core/unreal.lua's U.label).
local Build={}
Build.TAG='SBORealmBody'
Build.ANIM_BLUEPRINT,Build.SINGLE_NODE,Build.ONLY_WHEN_RENDERED,Build.KEEP_RELATIVE=0,1,3,0
-- SetForcedLOD's exec 0x14492ac00 (native table entry 0x14665f160; Ghidra, build 26123051) stores 0 for 0 or less, else
-- the value capped at the mesh's LOD count, into ForcedLodModel +0x778; n draws LOD n-1, so 99 draws the last LOD.
Build.LOWEST_LOD=99
Build.TAG_SIZE,Build.TAG_HEIGHT=18,200 -- cm: the tag's letters and its height over her feet (the partner's).
-- The realm AnimBP's variables the native part writes: number ones, then bools (offset and byte mask).
Build.NUMBERS={speed='Speed',direction='Direction',mode='Mode',jump_kind='JumpKind',roll='Roll'}
Build.BOOLS={sprint='Sprint',battle='Battle',lock_on='LockOn',rifle='Rifle',wallslide='Wallslide'}
-- The gear bits (feed.h's kGearSword, kGearRifle, kGearBike, kGearHair) and where each piece goes.
Build.SWORD,Build.RIFLE,Build.BIKE,Build.HAIR=1,2,4,8
-- The sword's pose (#240, DESIGN 3; pak, build 26123051, two parsers). The weapon Show starts with the body Show, whose
-- attach key fires at 0.363 s (Eve_Swording, tag Sword) or 0.337 s (Eve_Drawing, tag Draw): the fold clip Weapon_End
-- stands at 0.363 s then; the unfold clip Weapon_Start, played from 0.2 s, at 0.337 s. A sword not shown before starts
-- at its clip's end (Weapon_End 3.4666667 s, Weapon_Start 1.5 s: one parser). Its material 1 is the edge,
-- CH_W_Sword_02_Blade_Edge (one parser), whose scalar Opacity Eve_FoldSword takes to 0 and Eve_UnFoldSword back to 1.
Build.FOLD_AT,Build.DRAW_AT,Build.FOLD_END,Build.DRAW_END=0.363,0.337,3.4666667,1.5
Build.EDGE,Build.OPACITY=1,'Opacity'
-- online.mmo's copy of vehicles/bike/ride.lua's SEAT and SEAT_PITCH (December 2026): the bike relative to her main
-- mesh, cm and degrees (SD20's attach tracks).
Build.BIKE_SEAT,Build.BIKE_PITCH={X=1.53,Y=0.52,Z=2.95},0.69
local GEAR={{key='sword',bit=Build.SWORD|Build.HAIR,hand=true},{key='rifle',bit=Build.RIFLE,hand=true},
    {key='bike',bit=Build.BIKE}}
local ACTOR,SCENE,SKINNED='/Script/Engine.Actor','/Script/Engine.SceneComponent','/Script/Engine.SkeletalMeshComponent'
-- online.mmo's copy of characters/fit.lua's Fit.look (December 2026), without the shadow: a realm body's shadow is its
-- tier's (DESIGN 10.4). The mesh c lit as leader (her own Mesh): the leader's four lighting channels and custom depth
-- with its stencil. A new component has the engine's defaults. SB's characters sit on channels 0, 1 and 3: on the menu
-- stage a follower on 000 or 110 drew black (characters/fit.lua, 2026-12-08). In SBO Xion a realm body on the defaults
-- drew grey skin and black eyes (#223, 2026-12-15). The group's ghost of the same Raven drew her normal skin: its
-- meshes take channels 0 and 1 with custom depth stencil 10 (online/partner/puppet.lua's light). bChannel3 is written
-- on the field, then SetLightingChannels sets channels 0 to 2. When only bChannel3 changed, channel 0 is turned over
-- and back, so that SetLightingChannels runs with a change and passes the channels on. Channels that do not
-- read as booleans on the leader are left as they are, said in the words. Returns words for the log.
-- UPrimitiveComponent's parts (SB-Win64-Shipping.exe, build 26123051, Ghidra; class 0x1448f8eb0): SetLightingChannels
-- (FFunctionParams 0x146e64be0: bChannel0, bChannel1, bChannel2), SetRenderCustomDepth (0x146e65270: bValue),
-- SetCustomDepthStencilValue (0x146e646e0: Value); its LightingChannels (struct property 0x146627430, +0x29e),
-- bRenderCustomDepth (bool property 0x1466273c8) and CustomDepthStencilValue (int property 0x146626ea8, +0x2a0).
-- FLightingChannels' bChannel3: bool property 0x1465453b8, its SetBit 0x1417c31c0.
local function look(c,leader)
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
        said='channels '..word(want)..(word(got)~=word(want) and ', read back '..word(got) or '')
    else
        said='channels left '..word(had)..' (hers did not read)'
    end
    local depth,stencil=leader.bRenderCustomDepth==true,tonumber(leader.CustomDepthStencilValue) or 0
    c:SetRenderCustomDepth(depth)
    c:SetCustomDepthStencilValue(stencil)
    return string.format('%s, custom depth %s stencil %d',said,bit(depth),stencil)
end
function Build.new(o)
    local self={}
    local keeper -- {actor=, name=}
    local function path_of(a) return a:GetFullName():match('^%S+ (.+)$') end
    local function add(actor,class) return assert(o.valid(actor:AddComponentByClass(o.find(class),false,o.identity(),
        false)),'a component could not be added') end
    local function spawn_at(eve)
        local at=o.value(eve:K2_GetActorLocation())
        local actor=o.valid(eve:GetWorld():SpawnActor(o.find(ACTOR),{X=at.X,Y=at.Y,Z=at.Z},{Pitch=0,Yaw=0,Roll=0}))
        assert(actor,'the body actor could not be spawned')
        actor:SetActorEnableCollision(false,false) -- SB's Actor takes (bNewActorEnableCollision, inFastUpdate).
        actor.Tags={FName(Build.TAG)}
        return actor
    end
    local function on(parent,c,socket)
        c:K2_AttachToComponent(parent,FName(socket or 'None'),Build.KEEP_RELATIVE,Build.KEEP_RELATIVE,
            Build.KEEP_RELATIVE,false)
    end
    -- The body's animation: the realm AnimBP's class (EvePonytail on an EVE body) or, without it or when it gives no
    -- instance of the class, single-node on the locomotion blend space. Returns the instance, abp and why.
    local function animate(body,anim_class,pony,loco)
        local anim,why
        if anim_class then
            body:SetAnimationMode(Build.ANIM_BLUEPRINT)
            body:SetAnimClass(anim_class)
            anim=o.valid(body:GetAnimInstance())
            local ok,is=pcall(function() return anim and anim:IsA(anim_class) end)
            if not (ok and is) then anim=nil end -- The native part writes the class's offsets: only its instance.
            if anim then
                if pony then anim.EvePonytail=true end
                return anim,true
            end
            why='the realm AnimBP gave no anim instance'
        end
        body:SetAnimationMode(Build.SINGLE_NODE)
        if loco then body:PlayAnimation(loco,true) end
        return assert(o.valid(body:GetAnimInstance()),'the body has no anim instance'),false,why
    end
    -- spec: {body=, physics=, materials={{slot=, object=}}, face=, pieces={{mesh=, anim=, anim_path=, socket=, loc=,
    -- rot=, materials={{index=, object=}}, cloth=, acc=true on an earring or face accessory}}, loco=, anim_class=
    -- (the realm AnimBP's class or nil), pony=true on an EVE body, hide_pony=true when her outfit hides her ponytail
    -- (no sword in her hair then)}. Returns {actor=, name=, path=, root=, body=, anim=, abp=, hide_pony=, tier='f',
    -- meshes=, lit=, lead=} (abp: it runs anim_class; false with why= when the class gave no anim instance and the
    -- body went single-node; meshes: {c=, anim=, anim_path=, acc=} each, the body first, each lit as her Mesh (look);
    -- anim_path: bodies.lua finds the class again before a tier change; lit: the words for the log, nil without her
    -- Mesh; lead: her Mesh, which gear() lights its pieces as); raises with nothing left behind.
    function self.spawn(spec,eve)
        local actor=spawn_at(eve)
        local ok,got=pcall(function()
            local root=add(actor,SCENE)
            local body=add(actor,SKINNED)
            -- SB's PrimitiveComponent takes (InCollisionProfileName, bUpdateOverlaps): true is the engine's default.
            body:SetCollisionProfileName(FName('NoCollision'),true)
            body:SetCollisionEnabled(0)
            local her=o.valid(eve.Mesh)
            if her then -- Her capsule centre to her mesh, as the wire's place is her capsule centre.
                local l,r=o.value(her.RelativeLocation),o.value(her.RelativeRotation)
                body:K2_SetRelativeLocation({X=l.X,Y=l.Y,Z=l.Z},false,{},false)
                body:K2_SetRelativeRotation({Pitch=r.Pitch,Yaw=r.Yaw,Roll=r.Roll},false,{},false)
            end
            body.VisibilityBasedAnimTickOption=Build.ONLY_WHEN_RENDERED
            body:SetSkeletalMesh(spec.body,true)
            if spec.physics then body:SetPhysicsAsset(spec.physics,false) end
            for _,m in ipairs(spec.materials or {}) do body:SetMaterial(m.slot,m.object) end
            body:SetCastShadow(true)
            body.bEnableUpdateRateOptimizations=true
            local anim,abp,why=animate(body,spec.anim_class,spec.pony,spec.loco)
            local meshes={{c=body}}
            if spec.face then
                local face=add(actor,SKINNED)
                on(body,face)
                face:SetCollisionEnabled(0)
                face:SetSkeletalMesh(spec.face,true)
                face:SetMasterPoseComponent(body,false)
                meshes[#meshes+1]={c=face}
            end
            for _,p in ipairs(spec.pieces or {}) do
                local c=add(actor,SKINNED)
                on(body,c,p.socket)
                c:SetCollisionEnabled(0)
                if p.cloth then c.OverrideClothPhysicsAsset=p.cloth end
                c:SetSkeletalMesh(p.mesh,true)
                if p.socket then
                    if p.rot then c:K2_SetRelativeRotation(p.rot,false,{},false) end
                    if p.loc then c:K2_SetRelativeLocation(p.loc,false,{},false) end
                    if p.anim then c:SetAnimClass(p.anim) end
                else
                    c:SetMasterPoseComponent(body,false)
                end
                for _,m in ipairs(p.materials or {}) do c:SetMaterial(m.index,m.object) end
                meshes[#meshes+1]={c=c,anim=p.socket and p.anim,anim_path=p.socket and p.anim_path,acc=p.acc}
            end
            local lit -- The body's words. A refused call leaves the body drawn as it is.
            if her then
                local done,refused=pcall(function()
                    for _,m in ipairs(meshes) do
                        local said=look(m.c,her)
                        lit=lit or 'lit as her mesh: '..said
                    end
                end)
                if not done then lit='not lit as her mesh: '..tostring(refused) end
            end
            root:SetHiddenInGame(true,true) -- Until the native part's first placement.
            return {actor=actor,name=actor:GetFullName(),path=path_of(actor),root=root,body=body,anim=anim,
                abp=abp,why=why,tier='f',meshes=meshes,loco=spec.loco,anim_class=spec.anim_class,pony=spec.pony,lit=lit,
                lead=her,hide_pony=spec.hide_pony}
        end)
        if not ok then
            pcall(function() actor:K2_DestroyActor() end)
            error(got,0)
        end
        return got
    end
    -- The realm AnimBP's spring bone nodes on h.anim on or off; h.springs keeps each node's first Alpha. Returns how
    -- many nodes it found.
    local function springs(h,on)
        local names={}
        h.anim_class:ForEachProperty(function(p)
            local name=p:GetFName():ToString()
            if name:find('^AnimGraphNode_SpringBone') then names[#names+1]=name end
        end)
        h.springs=h.springs or {}
        for _,name in ipairs(names) do
            local node=h.anim[name]
            if h.springs[name]==nil then h.springs[name]=node.Alpha end
            node.Alpha=on and h.springs[name] or 0
        end
        return #names
    end
    -- A body of spawn()'s on tier 'f' (full) or 's' (simple), on the same actor; h.anim and h.abp follow. bench: the
    -- bench's switches {post=, hair=, springs=}, false for off (nil: all on). Raises on a failed call (h.tier then
    -- stays the last one set).
    function self.tier(h,tier,bench)
        if h.tier==tier then return end
        bench=bench or {}
        local simple=tier=='s'
        for _,m in ipairs(h.meshes) do
            m.c:SetCastShadow(not simple)
            m.c:SetForcedLOD(simple and Build.LOWEST_LOD or 0)
            if m.anim then m.c:SetAnimClass(not simple and bench.hair~=false and m.anim or nil) end
            if m.acc then m.c:SetVisibility(not simple,false) end -- Not the hidden flag: the native part's.
        end
        -- A UE4SS that cannot call it leaves the post-process on (DESIGN 10.4): post_why says why.
        local ok,why=pcall(function() h.body:SetDisablePostProcessBlueprint(simple or bench.post==false) end)
        h.post_why=not ok and tostring(why) or nil
        h.anim,h.abp=animate(h.body,not simple and h.anim_class or nil,h.pony,h.loco)
        h.springs_why=nil
        if h.abp and (bench.springs==false or h.springs) then -- Back on only where the bench set them off.
            local done,n=pcall(springs,h,bench.springs~=false)
            h.springs_why=not done and tostring(n) or n==0 and 'the realm AnimBP has no spring bone node' or nil
        end
        h.tier=tier
    end
    -- The sword's pose at its place (#240): single node on the fold clip in her hair, the unfold clip in hand, played
    -- once from where SB's clip stands at the attach key, or from its end when the sword was not shown; it holds the
    -- last frame. Without the clip it keeps its pose. Its edge's Opacity 0 in the hair, 1 in hand.
    local function pose(p,clips,hair,shown)
        local clip=hair and clips.fold or clips.draw
        if clip then
            p.c:PlayAnimation(clip,false)
            p.c:SetPosition(shown and (hair and Build.FOLD_AT or Build.DRAW_AT) or (hair and Build.FOLD_END or
                Build.DRAW_END),false)
        end
        p.clip=clip
        p.edge=p.edge or o.valid(p.c:CreateDynamicMaterialInstance(Build.EDGE,nil,FName('None')))
        if p.edge then p.edge:SetScalarParameterValue(FName(Build.OPACITY),hair and 0 or 1) end
    end
    -- The gear of h for the bits (Build.SWORD, RIFLE, BIKE, HAIR): meshes {sword=, rifle=, bike=, fold=, draw=}
    -- (nil: not loaded, never drawn; fold and draw the sword's clips); hand and hair the two sockets' names. The sword
    -- and the rifle only on the full tier (DESIGN 10.4: no weapon on the simple one). The sword in her hair (bit 8
    -- without bit 1) only with the fold clip, while her outfit shows a ponytail and her body mesh has the hair socket
    -- (asked once: h.hair_socket). Each piece lit as her Mesh (h.lead) when it is made: a refused call leaves it drawn
    -- as it is. Raises on a failed call; a piece made stays on h.gear.
    function self.gear(h,bits,meshes,hand,hair)
        h.gear=h.gear or {}
        bits=bits or 0
        for _,g in ipairs(GEAR) do
            local want=bits&g.bit~=0 and (h.tier=='f' or not g.hand) and meshes[g.key]~=nil
            local socket=g.hand and hand or nil
            local in_hair=want and g.key=='sword' and bits&Build.SWORD==0
            if in_hair then
                socket=hair
                if h.hair_socket==nil then h.hair_socket=h.body:DoesSocketExist(FName(hair))==true end
                want=meshes.fold~=nil and not h.hide_pony and h.hair_socket
            end
            local p=h.gear[g.key]
            local was_on,was_at=p and p.on,p and p.socket
            if want and not p then
                local c=add(h.actor,SKINNED)
                on(h.body,c,socket)
                c:SetCollisionEnabled(0)
                c:SetComponentTickEnabled(g.key=='sword') -- The sword's clips play; the others keep their pose.
                c.VisibilityBasedAnimTickOption=Build.ONLY_WHEN_RENDERED
                c:SetSkeletalMesh(meshes[g.key],true)
                local lead=o.valid(h.lead)
                if lead then pcall(look,c,lead) end
                if not g.hand then
                    c:K2_SetRelativeLocationAndRotation(Build.BIKE_SEAT,{Pitch=Build.BIKE_PITCH,Yaw=0,Roll=0},false,{},
                        false)
                end
                p={c=c,on=false,socket=socket}
                h.gear[g.key]=p
            elseif want and p.socket~=socket then -- The sword to its other place: the same component.
                on(h.body,p.c,socket)
            end
            if p and want then p.socket=socket end
            if p and p.on~=want then
                p.c:SetVisibility(want,false) -- Not the hidden flag: the native part's.
                p.on=want
            end
            if p and want and not g.hand and p.shadow~=(h.tier=='f') then
                p.c:SetCastShadow(h.tier=='f')
                p.shadow=h.tier=='f'
            end
            -- Last: a refused call raises to the caller (said once there) with the sword shown, not posed again.
            if want and g.key=='sword' and (not was_on or was_at~=socket or p.clip~=(in_hair and meshes.fold or
                meshes.draw)) then
                pose(p,meshes,in_hair,was_on and was_at~=socket)
            end
        end
    end
    -- The root's place while it is drawn (the native part shows and hides it), else nil.
    function self.seen(h)
        if h.root.bHiddenInGame then return nil end
        return o.value(h.root:K2_GetComponentLocation())
    end
    -- The name tag of h with text (made once), or none (nil text).
    function self.tag(h,text)
        if not text then
            local t=h.tag
            h.tag,h.tag_text=nil,nil
            if t then pcall(function() t:K2_DestroyComponent(h.actor) end) end
            return
        end
        if not h.tag then
            local t=o.label(h.actor,Build.TAG_SIZE)
            local ok,why=pcall(function()
                on(h.body,t)
                t:K2_SetRelativeLocation({X=0,Y=0,Z=Build.TAG_HEIGHT},false,{},true)
            end)
            if not ok then
                pcall(function() t:K2_DestroyComponent(h.actor) end)
                error(why,0)
            end
            h.tag=t
        end
        if h.tag_text~=text then
            h.tag:K2_SetText(FText(text))
            h.tag_text=text
        end
    end
    -- The realm AnimBP class's layout for the display file's vars line (Display.text's realm.vars), read through UE4SS
    -- reflection up the class's supers; nil and why when a variable is missing. A bool's mask is its byte mask
    -- (GetByteMask); a Blueprint bool is a whole byte, mask 1, when this UE4SS has no GetByteMask.
    function self.layout(class)
        local found={}
        local c=o.valid(class)
        while c do
            c:ForEachProperty(function(p)
                local name=p:GetFName():ToString()
                if not found[name] then
                    local mask=1
                    pcall(function() mask=tonumber(o.value(p:GetByteMask())) or 1 end)
                    found[name]={tonumber(o.value(p:GetOffset_Internal())),mask}
                end
            end)
            c=o.valid(c:GetSuperStruct())
        end
        local vars={}
        for key,name in pairs(Build.NUMBERS) do
            if not found[name] then return nil,'the realm AnimBP has no '..name end
            vars[key]=found[name][1]
        end
        for key,name in pairs(Build.BOOLS) do
            if not found[name] then return nil,'the realm AnimBP has no '..name end
            vars[key]=found[name]
        end
        return vars
    end
    -- A body of spawn()'s gone, only while its actor is still the one spawned: never a call on another object.
    function self.free(h)
        local a=h and o.valid(h.actor)
        if a and a:GetFullName()==h.name then a:K2_DestroyActor() end
    end
    -- An actor an earlier Lua load spawned (its path in sbo-realm-actors.txt) is destroyed only while it carries the
    -- tag: then true.
    function self.sweep(path)
        local a=path and o.valid(StaticFindObject(path))
        if a and a:ActorHasTag(FName(Build.TAG)) then
            a:K2_DestroyActor()
            return true
        end
    end
    -- A clip held for the session: a keeper component of mesh on the keeper actor. Returns the keeper's path when
    -- the keeper actor was made now.
    function self.keep(clip,mesh,eve)
        local made
        if not (keeper and o.valid(keeper.actor) and keeper.actor:GetFullName()==keeper.name) then
            local actor=spawn_at(eve)
            actor:SetActorHiddenInGame(true)
            keeper={actor=actor,name=actor:GetFullName()}
            made=path_of(actor)
        end
        local k=add(keeper.actor,SKINNED)
        k:SetVisibility(false,false)
        k:SetComponentTickEnabled(false)
        k.VisibilityBasedAnimTickOption=Build.ONLY_WHEN_RENDERED
        k:SetCollisionEnabled(0)
        k:SetSkeletalMesh(mesh,true)
        k:SetAnimationMode(Build.SINGLE_NODE)
        k:SetAnimation(clip)
        return made
    end
    function self.keeper_path() return keeper and o.valid(keeper.actor) and path_of(keeper.actor) or nil end
    function self.drop_keeper()
        self.free(keeper)
        keeper=nil
    end
    return self
end
return Build
