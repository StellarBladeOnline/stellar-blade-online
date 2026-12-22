-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo character's wear (characters/wear.lua) over fake UE4SS objects: an EVE with Mesh, Mesh_Face, SBHair, SBPonytail
-- and SBPonytailShort. put loads the row's meshes. It refuses with a line, EVE untouched, when one is missing, a closet
-- mix or a sbo wear suit is on, or no EVE is in the world; it keeps her look and the hidden state of her hair
-- components, puts the meshes and the physics asset on, hides the hair and saves the id. off gives back exactly what
-- was kept and clears the file. The tick: a new EVE gets the character again once; a cutscene gives EVE's look back and
-- the character returns after it; a body the game puts on sends her aside once, logged; EVE's own body back (the end of
-- Tachy Mode) brings her back; any other body keeps her aside until the next sbo character; five re-puts in 15 s stop
-- it. The character's body handed back by sbo wear or the closet brings her back. The game's body keeps its physics
-- asset. A failing call in put gives EVE's look back. stop (sbo off) is off under a guard. An id in the file is put on
-- again at the first tick in the world, with the file's kept look when the body still shows the character (a Lua
-- reload). A row with resize=true puts the real size on before anything changes and takes it off at off, stop and a row
-- without resize in its place. A put refused at the save leaves the size as it was. EVE's hairpin ACC_HairPin, found by
-- its component name, is hidden under every row, hidden again by the tick when the game shows it, kept in the file's
-- field 15 and given back as it was (shown for a file written before that field). EVE's sword, found by its sockets,
-- is hidden by frame() while sheathed at SC_SwordingPoint under a row and shown the frame it is drawn, at off and while
-- the row is aside. Then the wiring.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
package.loaded.UEHelpers={GetPlayer=function() return nil end}
local Roster=require('characters.roster')
local TACHY,RAVEN=Roster.get('tachy'),Roster.get('raven')
local OWN='/Game/Art/Character/PC/CH_P_EVE_08/CH_P_EVE_08.CH_P_EVE_08'
local FACE='/Game/Art/Character/PC/CH_P_EVE_Head/CH_P_EVE_Face_Jali3.CH_P_EVE_Face_Jali3'
local MODE='/Game/Art/Character/PC/CH_P_EVE_10/CH_P_EVE_10.CH_P_EVE_10'
-- Tachy Mode suit's PhysicsAsset: the one the game sets with the suit in these tests.
local MODE_PHYSICS='/Game/Art/Character/PC/CH_P_EVE_10/CH_P_EVE_10_Physics.CH_P_EVE_10_Physics'
local SUIT='/Game/Art/Character/PC/CH_P_EVE_03/CH_P_EVE_03_Body.CH_P_EVE_03_Body'
-- A real EVE body PhysicsAsset path, used as a made-up override EVE has before the character goes on.
local OWN_PHYSICS='/Game/Art/Character/PC/CH_P_EVE_01/CH_P_EVE_01_Body_Physics_ETC.CH_P_EVE_01_Body_Physics_ETC'
local HAIRS={'SBHair','SBPonytail','SBPonytailShort'}
local SKINNED='/Script/Engine.SkeletalMeshComponent'
local SWORD_SHEATHED,SWORD_DRAWN='SC_SwordingPoint','weapon'
local MID_CLASS={} -- The fake /Script/Engine.MaterialInstanceDynamic class.

local function obj(path)
    local o={path=path,alive=true}
    o.type=function() return 'UObject' end
    function o:IsA(class) return class~=nil and self.class==class end
    function o:IsValid() return self.alive end
    function o:GetFullName() return 'Class '..self.path end
    return o
end
local addresses=0
local function component(name)
    local c=obj('/Game/Maps/World.World:PersistentLevel.EVE.'..name)
    addresses=addresses+1
    c.addr,c.sets,c.bHiddenInGame,c.name=addresses,0,false,name
    function c:GetAddress() return self.addr end
    function c:GetFName() return self.name end
    function c:GetAttachSocketName() return self.socket or 'None' end
    function c:GetAttachParent() return self.parent end
    function c:SetSkeletalMesh(m,reset) assert(reset==true); self.SkeletalMesh=m; self.sets=self.sets+1 end
    function c:SetPhysicsAsset(p,reinit) assert(reinit==true); self.PhysicsAssetOverride=p end
    function c:SetHiddenInGame(h,children) assert(children==false); self.bHiddenInGame=h end
    function c:SetAnimClass(cls) self.AnimClass=cls end
    function c:K2_SetRelativeRotation(r,sweep,hit,teleport)
        assert(sweep==false and teleport==false); self.RelativeRotation={Pitch=r.Pitch,Yaw=r.Yaw,Roll=r.Roll}
    end
    function c:K2_SetRelativeLocation(l,sweep,hit,teleport)
        assert(sweep==false and teleport==false); self.RelativeLocation={X=l.X,Y=l.Y,Z=l.Z}
    end
    c.OverrideMaterials={}
    -- UE grows the TArray with empty slots up to i (UE 4.26 MeshComponent.cpp:48-52): never holes.
    function c:SetMaterial(i,m)
        for j=#self.OverrideMaterials+1,i do self.OverrideMaterials[j]=false end
        self.OverrideMaterials[i+1]=m or false
    end
    function c:CreateDynamicMaterialInstance(i,parent,name)
        local mid=obj(parent.path..'_MID'); mid.class=MID_CLASS; mid.Parent=parent; mid.made={}
        mid.ScalarParameterValues,mid.VectorParameterValues,mid.TextureParameterValues={},{},{}
        function mid:SetVectorParameterValue(n,v)
            self.made[n]=v
            self.VectorParameterValues[#self.VectorParameterValues+1]={ParameterInfo={Name=n},ParameterValue=v}
        end
        function mid:SetScalarParameterValue(n,v)
            self.made[n]=v
            self.ScalarParameterValues[#self.ScalarParameterValues+1]={ParameterInfo={Name=n},ParameterValue=v}
        end
        self.OverrideMaterials[i+1]=mid
        return mid
    end
    return c
end
local real_timing=false
local function world()
    local w={assets={},log={},file=nil,now=100,status='theater=none',closet=false,wear=false}
    for _,p in ipairs({OWN,FACE,MODE,MODE_PHYSICS,SUIT,OWN_PHYSICS,TACHY.body,TACHY.face,RAVEN.body,RAVEN.face,RAVEN.physics}) do
        w.assets[p]=obj(p)
    end
    function w.eve_new(short_hidden)
        local eve=obj('/Game/Maps/World.World:PersistentLevel.EVE_'..(addresses+1))
        eve.is_eve=true
        eve.Mesh,eve.Mesh_Face=component('CharacterMesh0'),component('Mesh_Face')
        for _,n in ipairs(HAIRS) do eve[n]=component(n) end
        -- ACC_HairPin is no property here: wear.lua finds it among her skeletal mesh components by its name.
        eve.pin=component('ACC_HairPin')
        -- Her sword: a run-time name, at SC_SwordingPoint on her body while sheathed (probe 8 in game, 2026-12-07).
        eve.sword=component('SBSkeletalMeshComponent_2147458591')
        eve.sword.socket=SWORD_SHEATHED
        eve.sword.VisibilityBasedAnimTickOption=3 -- OnlyTickPoseWhenRendered, the game's for every mesh slot.
        eve.addr=1000+addresses -- Each EVE her own address, as in game.
        function eve:GetAddress() return self.addr end
        function eve:K2_GetComponentsByClass(class)
            assert(class==w.memory[SKINNED],'her skeletal mesh components')
            local list={self.Mesh,self.Mesh_Face}
            for _,n in ipairs(HAIRS) do list[#list+1]=self[n] end
            if self.pin then list[#list+1]=self.pin end
            if self.sword then self.sword.parent=self.Mesh; list[#list+1]=self.sword end
            return list
        end
        eve.Mesh.SkeletalMesh,eve.Mesh_Face.SkeletalMesh=w.assets[OWN],w.assets[FACE]
        eve.SBPonytailShort.bHiddenInGame=short_hidden~=false -- EVE wears the long ponytail: the short one is hidden.
        w.eve=eve
        return eve
    end
    w.eve_new()
    package.loaded.UEHelpers={GetPlayer=function() return w.eve end}
    -- Only what is loaded is in memory: LoadAsset brings a path in, as the pak is installed or not.
    w.memory={[SKINNED]=obj(SKINNED)} -- An engine class: always in memory.
    StaticFindObject=function(path) return w.memory[path] end
    w.loads=0
    -- A Blueprint's package loaded brings its generated class (<path>_C) in too.
    LoadAsset=function(path)
        w.loads=w.loads+1; w.memory[path]=w.assets[path]; w.memory[path..'_C']=w.assets[path..'_C']
        return w.assets[path]
    end
    package.loaded['core.unreal']=nil
    local U=require('core.unreal')
    U.her=function(pawn) return pawn and pawn.is_eve and pawn or nil end
    package.loaded['characters.wear'],package.loaded['characters.ahead']=nil,nil -- They keep core.unreal.
    w.Wear=require('characters.wear')
    -- The tests below this flag's flip check the load's settle and grace; the others want an instant re-put.
    if not real_timing then w.Wear.SETTLE,w.Wear.GRACE=0,0 end
    w.store={save=function(line) w.file=line; return true end,load=function() return w.file end,
        clear=function() w.file=nil end}
    w.new=function()
        return w.Wear.new({log=function(m) w.log[#w.log+1]=m end,store=w.store,clock=function() return w.now end,
            status=function() return w.status end,closet_worn=function() return w.closet end,
            wear_worn=function() return w.wear end,online=function() return w.online==true end,plan_c=w.plan_c})
    end
    w.c=w.new()
    return w
end
local function count(w,needle)
    local n=0
    for _,line in ipairs(w.log) do if line:find(needle,1,true) then n=n+1 end end
    return n
end
local function path(c) return c.SkeletalMesh and c.SkeletalMesh.path end
local function own_look(w,eve,short_hidden)
    eve=eve or w.eve
    assert(path(eve.Mesh)==OWN and path(eve.Mesh_Face)==FACE,'EVE wears her own body and face')
    assert(eve.SBHair.bHiddenInGame==false and eve.SBPonytail.bHiddenInGame==false,'Her hair shows')
    assert(eve.SBPonytailShort.bHiddenInGame==(short_hidden~=false),'The short ponytail as it was')
    assert(eve.pin==nil or eve.pin.bHiddenInGame==false,'Her hairpin shows')
end
local function wears(w,row,eve)
    eve=eve or w.eve
    assert(path(eve.Mesh)==row.body and path(eve.Mesh_Face)==row.face,'EVE wears '..row.id)
    for _,n in ipairs(HAIRS) do
        assert(eve[n].bHiddenInGame==(n~='SBHair' or not row.hair),n..(row.hair and n=='SBHair' and ' shown' or ' hidden'))
    end
    assert(eve.pin==nil or eve.pin.bHiddenInGame==true,"EVE's hairpin hidden under "..row.id)
end
local function tick(w,s) w.now=w.now+(s or 0.25); w.c.tick() end

-- put: Tachy on, EVE's look kept, the id and the kept look saved.
local w=world()
local ok,line=w.c.put('tachy')
assert(ok and line=="EVE plays as Tachy. sbo character off gives her own look back.",line)
wears(w,TACHY)
assert(w.eve.Mesh.PhysicsAssetOverride==nil,'Tachy has no physics asset of her own: none set')
-- Fields 7 to 11 (SBHair) empty for a row without hair, field 12 (material overrides) empty for none, field 13 empty
-- while Mesh_Face shows, field 14 (SBHair's material overrides) empty for a row without hair.
assert(w.file=='tachy\t'..OWN..'\t'..FACE..'\t\t001\t'..('\t'):rep(9),tostring(w.file))
assert(w.c.worn()=='tachy')
ok,line=w.c.status()
assert(ok and line=='sbo character: tachy, worn',line)
-- off gives back exactly what was kept: body, face, the hair shown, the short ponytail still hidden; the file goes.
ok,line=w.c.off()
assert(ok and line=="Tachy is off: EVE's own look is back.",line)
own_look(w)
assert(w.file==nil and w.c.worn()==nil)
ok,line=w.c.off()
assert(ok and line=='No character is worn.',line)
ok,line=w.c.status()
assert(ok and line=='sbo character: none. sbo character list names the characters.',line)

-- Raven: her physics asset on the body; a physics asset EVE had is kept and given back; a hidden SBHair stays hidden.
w=world()
w.eve.Mesh.PhysicsAssetOverride=w.assets[OWN_PHYSICS]
w.memory[OWN_PHYSICS]=w.assets[OWN_PHYSICS]
w.eve.SBHair.bHiddenInGame=true
ok,line=w.c.put('raven')
assert(ok,line)
wears(w,RAVEN)
assert(w.eve.Mesh.PhysicsAssetOverride==w.assets[RAVEN.physics],'Raven physics asset set')
-- Tachy in her place: the look kept from before Raven, EVE's physics asset back on the body.
ok,line=w.c.put('tachy')
assert(ok,line)
wears(w,TACHY)
assert(w.eve.Mesh.PhysicsAssetOverride==w.assets[OWN_PHYSICS],"EVE's physics asset back under Tachy")
assert(w.file=='tachy\t'..OWN..'\t'..FACE..'\t'..OWN_PHYSICS..'\t101\t'..('\t'):rep(9),tostring(w.file))
w.c.off()
assert(path(w.eve.Mesh)==OWN and path(w.eve.Mesh_Face)==FACE and w.eve.SBHair.bHiddenInGame==true
    and w.eve.SBPonytail.bHiddenInGame==false and w.eve.SBPonytailShort.bHiddenInGame==true,'Exactly as kept')
assert(w.eve.Mesh.PhysicsAssetOverride==w.assets[OWN_PHYSICS],"EVE's physics asset back")
-- Raven off when EVE had none: the override cleared.
w=world()
w.c.put('raven')
w.c.off()
assert(w.eve.Mesh.PhysicsAssetOverride==nil,'No physics override left')
own_look(w)

-- Refusals: EVE untouched, nothing saved (Review focus 4).
for _,case in ipairs({
    {RAVEN.physics,'CH_M_NA_53_Physics is missing on this PC'},
    {TACHY.face,'CH_NPC_TachyNPC_Face_Jali2 is missing on this PC'},
    {TACHY.body,'CH_NPC_TachyNPC_Body is missing on this PC'}}) do
    w=world()
    w.assets[case[1]]=nil
    local id=case[1]==RAVEN.physics and 'raven' or 'tachy'
    ok,line=w.c.put(id)
    assert(not ok and line==case[2],line)
    assert(w.Wear.missing(id=='raven' and RAVEN or TACHY)==case[2] and w.Wear.missing(id=='raven' and TACHY or RAVEN)==nil,
        'missing: what the pick through SB\'s equipment refuses with')
    own_look(w)
    assert(w.file==nil and w.c.worn()==nil and w.eve.Mesh.sets==0 and w.eve.Mesh_Face.sets==0)
end
w=world()
w.closet=true
ok,line=w.c.put('tachy')
assert(not ok and line=='Stellar Closet has a look on EVE: sbo closet off gives her own look back first',line)
w.closet,w.wear=false,true
ok,line=w.c.put('tachy')
assert(not ok and line=="a sbo wear suit is on: sbo wear off suit gives the game's back first",line)
w.wear,w.status=false,'theater=DED04_Sequence'
ok,line=w.c.put('tachy')
assert(not ok and line=='a cutscene plays: sbo character works again after it',line)
w.status='theater=fault'
w.eve=nil
ok,line=w.c.put('tachy')
assert(not ok and line=='no EVE in the world',line)
w.eve_new()
own_look(w)
assert(w.file==nil and w.eve.Mesh.sets==0)
-- A file that cannot be written: nothing changes.
w.store.save=function() return false,'disk full' end
ok,line=w.c.put('tachy')
assert(not ok and line=='sbo-character.txt not written (disk full)',line)
own_look(w)

-- Review focus 1: a map load builds a new EVE. The tick waits while none is in the world, then puts Tachy on the new
-- one once; later ticks change nothing.
w=world()
w.c.put('tachy')
local old=w.eve
w.eve=nil
tick(w)
w.eve_new()
tick(w)
wears(w,TACHY)
assert(w.eve.Mesh.sets==1 and w.eve.Mesh_Face.sets==1,'Put on the new EVE once')
for _=1,8 do tick(w) end
assert(w.eve.Mesh.sets==1,'No fight loop')
assert(count(w,'tachy on again (a new EVE)')==1)
assert(old.Mesh.sets==1,'The old EVE is never called again')
w.c.off()
own_look(w)

-- Review focus 2: a cutscene gives EVE's look back, logged once; Tachy returns after it.
w=world()
w.c.put('tachy')
w.status='theater=DED04_Sequence'
tick(w); tick(w)
own_look(w)
assert(count(w,'aside for a cutscene (DED04_Sequence)')==1 and w.c.worn()==nil)
ok,line=w.c.status()
assert(line=='sbo character: tachy, aside for a cutscene',line)
w.status='theater=none'
tick(w)
wears(w,TACHY)
assert(count(w,'tachy on again (the cutscene ended)')==1)
-- Tachy Mode: the game puts its suit on with its physics asset; Tachy steps aside (face and hair given back, the suit
-- and its physics asset left), logged once.
w.eve.Mesh.SkeletalMesh,w.eve.Mesh.PhysicsAssetOverride=w.assets[MODE],w.assets[MODE_PHYSICS]
tick(w); tick(w)
assert(path(w.eve.Mesh)==MODE and path(w.eve.Mesh_Face)==FACE and w.eve.SBHair.bHiddenInGame==false,'Aside')
assert(w.eve.Mesh.PhysicsAssetOverride==w.assets[MODE_PHYSICS],"The game's physics asset stays")
assert(count(w,'aside: the game put CH_P_EVE_10 on EVE')==1)
ok,line=w.c.status()
assert(line=='sbo character: tachy, aside while the game shows CH_P_EVE_10',line)
-- Tachy Mode ends: EVE's own body back, Tachy back on.
w.eve.Mesh.SkeletalMesh=w.assets[OWN]
tick(w)
wears(w,TACHY)
assert(count(w,"tachy on again (EVE's own body is back)")==1)
-- The game puts EVE's own body back by itself (its wardrobe closed): Tachy on again at once.
w.eve.Mesh.SkeletalMesh=w.assets[OWN]
tick(w)
wears(w,TACHY)
-- A suit from SB's menu after Tachy Mode: aside for good, until sbo character is typed again.
w.eve.Mesh.SkeletalMesh=w.assets[MODE]
tick(w)
w.eve.Mesh.SkeletalMesh=w.assets[SUIT]
tick(w)
assert(count(w,'aside until sbo character tachy: EVE wears CH_P_EVE_03_Body')==1)
w.eve.Mesh.SkeletalMesh=w.assets[OWN]
for _=1,4 do tick(w) end
own_look(w)
ok,line=w.c.status()
assert(line=='sbo character: tachy, aside until sbo character tachy',line)
ok=w.c.put('tachy')
assert(ok)
wears(w,TACHY)
-- sbo wear puts a suit on her body: aside for good at once.
w.wear=true
w.eve.Mesh.SkeletalMesh=w.assets[SUIT]
tick(w)
assert(count(w,'aside until sbo character tachy: EVE wears CH_P_EVE_03_Body')==2)
assert(path(w.eve.Mesh_Face)==FACE)
w.wear=false
-- A new EVE while aside for good: nothing put on.
w.eve_new()
tick(w)
own_look(w)
-- off while aside: nothing to give back, the file goes.
ok,line=w.c.off()
assert(ok and line=="Tachy is off: EVE's own look is back.",line)
assert(w.file==nil)

-- The fight: something sets EVE's own body each time. Five re-puts within 15 s, then it stops, logged once.
w=world()
w.c.put('tachy')
for _=1,7 do w.eve.Mesh.SkeletalMesh=w.assets[OWN]; tick(w,1) end
assert(count(w,"tachy on again (EVE's own body is back)")==4,'Four re-puts')
assert(count(w,'something outside keeps changing her body: tachy stops until sbo character tachy')==1)
own_look(w)
ok,line=w.c.status()
assert(line=='sbo character: tachy, stopped: something outside kept changing her body',line)
-- Spread over time it is no fight.
w=world()
w.c.put('tachy')
for _=1,7 do w.eve.Mesh.SkeletalMesh=w.assets[OWN]; tick(w,4) end
wears(w,TACHY)
assert(count(w,'something outside')==0)

-- Review focus 3: stop (sbo off) gives EVE back exactly; one that raises is caught and logged.
w=world()
w.c.put('raven')
w.c.stop()
own_look(w)
assert(w.eve.Mesh.PhysicsAssetOverride==nil and w.file==nil)
w.c.put('raven')
w.eve.Mesh_Face.SetSkeletalMesh=function() error('boom',0) end
w.c.stop()
assert(count(w,'not given back: boom')==1)

-- stop when off itself raises (no world to read): caught, logged, nothing raised.
w=world()
w.c.put('tachy')
package.loaded.UEHelpers.GetPlayer=function() error('no world',0) end
w.c.stop()
assert(count(w,'stop: no world')==1)

-- A call that fails in put: EVE's own look back, nothing worn, the file cleared, logged.
w=world()
local set_face=w.eve.Mesh_Face.SetSkeletalMesh
w.eve.Mesh_Face.SetSkeletalMesh=function(c,m,r)
    if m.path==TACHY.face then error('boom',0) end
    set_face(c,m,r)
end
ok,line=w.c.put('tachy')
assert(not ok and line=='EVE could not play as Tachy: boom',line)
own_look(w)
assert(w.file==nil and w.c.worn()==nil)
assert(count(w,"tachy failed: boom; EVE's own look back")==1)

-- hide_hair false: EVE's hair components keep their hidden state under the character.
w=world()
TACHY.hide_hair=false
w.c.put('tachy')
TACHY.hide_hair=true
assert(path(w.eve.Mesh)==TACHY.body and w.eve.SBHair.bHiddenInGame==false and w.eve.SBPonytailShort.bHiddenInGame==true)

-- A cutscene starts in the tick the game puts a body on (with its physics asset): face and hair given back, the
-- game's physics asset left. Tachy goes on after it; off gives EVE's own look back.
w=world()
w.c.put('tachy')
w.status='theater=DED04_Sequence'
w.eve.Mesh.SkeletalMesh,w.eve.Mesh.PhysicsAssetOverride=w.assets[OWN],w.assets[OWN_PHYSICS]
tick(w)
own_look(w)
assert(w.eve.Mesh.PhysicsAssetOverride==w.assets[OWN_PHYSICS],"The game's physics asset stays")
w.status='theater=none'
tick(w)
wears(w,TACHY)
w.c.off()
own_look(w)

-- The character's body handed back by sbo wear off: Tachy on again (face and hair), not EVE's face on Tachy's body.
w=world()
w.c.put('tachy')
w.wear=true
w.eve.Mesh.SkeletalMesh=w.assets[SUIT]
tick(w)
w.eve.Mesh.SkeletalMesh=w.assets[TACHY.body] -- sbo wear still on: she stays aside, nothing more logged.
tick(w); tick(w)
assert(path(w.eve.Mesh_Face)==FACE and w.c.worn()==nil and count(w,'EVE wears CH_NPC_TachyNPC_Body')==0)
w.wear=false -- sbo wear off.
tick(w)
wears(w,TACHY)
assert(count(w,"tachy on again (Tachy's body is back)")==1)
w.c.off()
own_look(w)

-- A new EVE while a closet mix is on: nothing put, aside logged.
w=world()
w.c.put('tachy')
w.closet=true
w.eve_new()
tick(w); tick(w)
own_look(w)
assert(w.eve.Mesh.sets==0 and count(w,'aside until sbo character tachy: EVE wears CH_P_EVE_08')==1)
-- A new EVE when Tachy's face cannot be loaded any more: aside, logged once.
w=world()
w.c.put('tachy')
w.memory[TACHY.face],w.assets[TACHY.face]=nil,nil
w.eve_new()
tick(w); tick(w); tick(w)
own_look(w)
assert(count(w,'tachy not on again (a new EVE): CH_NPC_TachyNPC_Face_Jali2 is missing on this PC')==1)
ok,line=w.c.status()
assert(line=='sbo character: tachy, aside until sbo character tachy',line)

-- The file: an id saved by an earlier Lua load goes on again at the first tick in the world.
w=world()
w.file='raven\t'..OWN..'\t'..FACE..'\t\t001'
w.eve=nil
tick(w)
w.eve_new()
tick(w)
wears(w,RAVEN)
assert(count(w,'sbo-character.txt: raven goes on again once EVE is in the world')==1)
-- A Lua reload with Raven still on EVE: the look kept in the file is what off gives back.
local file=w.file
local eve=w.eve
w.c=w.new()
w.file=file
tick(w)
wears(w,RAVEN,eve)
w.c.off()
own_look(w)
-- The same for a try (Roster.tries), which is not in Roster.list: its body counts as ours after a reload.
local TRY=Roster.get('raven_sbo')
w.assets[TRY.body],w.assets[TRY.face]=obj(TRY.body),obj(TRY.face)
ok,line=w.c.put('raven_sbo')
assert(ok,line)
wears(w,TRY)
file=w.file
w.c=w.new()
w.file=file
tick(w)
wears(w,TRY)
w.c.off()
own_look(w)
-- off before any tick, Raven still on from the earlier load: given back too.
w.c.put('raven')
file=w.file
w.c=w.new()
ok,line=w.c.off()
assert(ok and line=="Raven is off: EVE's own look is back.",line)
own_look(w)
-- An unknown id in the file is dropped.
w=world()
w.file='nobody\tx\ty\t\t000'
tick(w)
assert(w.file==nil and count(w,'sbo-character.txt: unknown character nobody, dropped')==1)
own_look(w)

-- Real size (characters/size.lua) for Kaya, the roster's row with resize=true. Her body is on EVE's skeleton; the slots
-- come from the skeleton fake's own table, not from the body.
local fake=dofile('tests/lua/core/skeleton_fake.lua')
local KAYA=Roster.get('kaya')
assert(KAYA and KAYA.resize and KAYA.hide_hair,'Kaya keeps her size and hides EVE\'s hair')
local roster_get=Roster.get
-- EVE's own hair as the game wears it on SBHair: real EVE_HR_01 paths of build 26123051's pak index; the physics
-- asset is a made-up override, to see it kept and given back.
local OWN_HAIR='/Game/Art/Character/PC/00_HR/EVE_HR_01/EVE_HR_01.EVE_HR_01'
local OWN_HAIR_ANIM='/Game/Art/Character/PC/00_HR/EVE_HR_01/EVE_HR_01_AnimBP.EVE_HR_01_AnimBP_C'
local OWN_HAIR_PHYSICS=OWN_PHYSICS
local OWN_HAIR_MAT='/Game/Art/Character/PC/00_HR/EVE_HR_01/MI_EVE_HR_01.MI_EVE_HR_01' -- Made up.
-- How many override materials c holds (an emptied slot holds none).
local function held(c)
    local n=0
    for _,m in pairs(c.OverrideMaterials) do if m then n=n+1 end end
    return n
end
-- SB's dressing (ASBCharacter::SetMeshInfo) puts EVE's hair on hair and a dynamic instance of the slot's material on
-- each slot: one here, with a made-up value.
local function dress_hair(w,hair)
    hair.SkeletalMesh,hair.AnimClass,hair.PhysicsAssetOverride=w.assets[OWN_HAIR],w.assets[OWN_HAIR_ANIM],
        w.assets[OWN_HAIR_PHYSICS]
    hair.RelativeRotation={Pitch=90,Yaw=180,Roll=90}
    hair.RelativeLocation={X=0,Y=-6,Z=0} -- EveHair_Old_Base's RelativePosition: Kaya's hair clears it.
    hair.OverrideMaterials={}
    hair:CreateDynamicMaterialInstance(0,w.assets[OWN_HAIR_MAT]):SetVectorParameterValue('Tint',{R=0.3,G=0.2,B=0.1,A=1})
end
local function own_hair(w)
    local hair=w.eve.SBHair
    local mid=hair.OverrideMaterials[1]
    return path(hair)==OWN_HAIR and hair.AnimClass==w.assets[OWN_HAIR_ANIM]
        and held(hair)==1 and mid.Parent==w.assets[OWN_HAIR_MAT] and mid.made.Tint.R==0.3
        and hair.PhysicsAssetOverride==w.assets[OWN_HAIR_PHYSICS] and hair.RelativeRotation.Pitch==90
        and hair.RelativeRotation.Yaw==180 and hair.RelativeRotation.Roll==90 and hair.bHiddenInGame==false
        and hair.RelativeLocation.X==0 and hair.RelativeLocation.Y==-6 and hair.RelativeLocation.Z==0
end
local function kaya_hair(w)
    local hair=w.eve.SBHair
    return path(hair)==KAYA.hair.mesh and hair.AnimClass==w.assets[KAYA.hair.anim]
        and hair.PhysicsAssetOverride==nil and hair.RelativeRotation.Pitch==-90 and hair.RelativeRotation.Yaw==0
        and hair.RelativeRotation.Roll==-90 and hair.bHiddenInGame==false
        and hair.RelativeLocation.X==0 and hair.RelativeLocation.Y==0 and hair.RelativeLocation.Z==0
        and held(hair)==0 -- EVE's hair material off: Kaya's hair shows its own.
        and w.eve.SBPonytail.bHiddenInGame==true and w.eve.SBPonytailShort.bHiddenInGame==true
end
-- A second resized row on the same skeleton, made up: Kaya is the only one in the roster yet.
local LILY={id='lily',name='Lily',body='/Game/Art/Character/SBO/Lily/Lily_Body.Lily_Body',face=TACHY.face,
    resize=true,hide_hair=true}
Roster.get=function(id) if id=='lily' then return LILY end return roster_get(id) end
Roster.list[#Roster.list+1]='lily'
local function sized_world(path)
    local w=world()
    w.f=fake(path)
    require('characters.size').BONES=w.f.table
    -- EVE's worn body: fewer bones than the skeleton, in another order (CH_P_EVE_08 has 182 of 3765).
    w.f.order={'Root','Bip001','Link_Camera','Bip001-Pelvis'}
    w.before=w.f.modes()
    w.assets[KAYA.body]=obj(KAYA.body)
    w.assets[KAYA.body].Skeleton=w.f.skeleton
    w.assets[KAYA.face]=obj(KAYA.face)
    w.assets[LILY.body]=obj(LILY.body)
    w.assets[LILY.body].Skeleton=w.f.skeleton
    for k,v in pairs(w.f.body) do w.eve.Mesh[k]=v end
    -- Kaya's hair and the NieR hair AnimBP (its Blueprint and generated class); EVE's own hair on SBHair.
    w.assets[KAYA.hair.mesh]=obj(KAYA.hair.mesh)
    -- A cooked game has no Blueprint object: loading it answers nil, its package brings the class into memory.
    w.assets[KAYA.hair.anim]=obj(KAYA.hair.anim)
    local plain_load=LoadAsset
    LoadAsset=function(path)
        if path==KAYA.hair.anim:sub(1,-3) then w.memory[KAYA.hair.anim]=w.assets[KAYA.hair.anim]; return nil end
        return plain_load(path)
    end
    for _,x in ipairs({OWN_HAIR,OWN_HAIR_ANIM,OWN_HAIR_PHYSICS,OWN_HAIR_MAT}) do
        w.assets[x]=obj(x); w.memory[x]=w.assets[x]
    end
    w.memory['/Script/Engine.MaterialInstanceDynamic']=MID_CLASS
    dress_hair(w,w.eve.SBHair)
    return w
end
local function scaled(w)
    for i,b in ipairs(w.f.bones) do if w.f.picked[i-1] and b.mode~=2 then return false end end
    return true
end
local function unscaled(w)
    for i,b in ipairs(w.f.bones) do if b.mode~=w.before[i] then return false end end
    return true
end
-- put: the size on before the meshes, logged; off takes it off.
w=sized_world()
ok,line=w.c.put('kaya')
assert(ok,line)
wears(w,KAYA)
assert(scaled(w) and count(w,'kaya: real size on 4 bones')==1)
-- A new EVE (a map load): Kaya on again, the size still on.
w.eve_new()
for k,v in pairs(w.f.body) do w.eve.Mesh[k]=v end
tick(w)
wears(w,KAYA)
assert(scaled(w) and count(w,'kaya: real size already on')==1)
ok,line=w.c.off()
assert(ok and line=="Kaya is off: EVE's own look is back.",line)
own_look(w)
assert(unscaled(w) and count(w,"off kaya: EVE's own look back; real size off")==1)
-- stop (sbo off) takes it off.
w=sized_world()
w.c.put('kaya')
w.c.stop()
own_look(w)
assert(unscaled(w),'sbo off gives the bytes back')
-- A row without resize in her place takes it off.
w=sized_world()
w.c.put('kaya')
ok,line=w.c.put('tachy')
assert(ok,line)
wears(w,TACHY)
assert(unscaled(w),'Tachy wears EVE\'s bone lengths')
w.c.off()
own_look(w)
-- A body not on EVE's skeleton: refused, EVE and the bytes untouched, nothing saved.
w=sized_world('/Game/Art/Character/NPC/CH_NPC_Kaya/CH_NPC_Kaya_Skeleton.CH_NPC_Kaya_Skeleton')
ok,line=w.c.put('kaya')
assert(not ok and line=="Kaya: the body is not on EVE's skeleton "
    ..'(/Game/Art/Character/NPC/CH_NPC_Kaya/CH_NPC_Kaya_Skeleton.CH_NPC_Kaya_Skeleton)',line)
own_look(w)
assert(unscaled(w) and w.file==nil and w.eve.Mesh.sets==0)
-- A file that cannot be written: the size put on by this call comes off.
w=sized_world()
w.store.save=function() return false,'disk full' end
ok,line=w.c.put('kaya')
assert(not ok and line=='sbo-character.txt not written (disk full)',line)
assert(unscaled(w))
-- The file not written while a resized character is worn: she stays worn with her size, for a resized row
-- (the size already on) and for a row without resize (the size taken off before the save goes back on).
for _,id in ipairs({'lily','tachy'}) do
    w=sized_world()
    assert(w.c.put('kaya'))
    w.store.save=function() return false,'disk full' end
    ok,line=w.c.put(id)
    assert(not ok and line=='sbo-character.txt not written (disk full)',line)
    wears(w,KAYA)
    assert(scaled(w),'Kaya keeps her size after a refused '..id)
    assert(w.c.worn()=='kaya')
end
-- A call that fails in put: the size comes off with EVE's look.
w=sized_world()
w.eve.Mesh_Face.SetSkeletalMesh=function() error('boom',0) end
ok,line=w.c.put('kaya')
assert(not ok and line=='EVE could not play as Kaya: boom',line)
assert(unscaled(w) and count(w,'kaya failed: boom; EVE\'s own look not given back: boom; real size off')==1)
Roster.get=roster_get
Roster.list[#Roster.list]=nil

-- Kaya's own hair (the roster's hair field) on SBHair: her mesh, the NieR hair AnimBP class, no physics asset, the
-- row's rotation, shown while the ponytails stay hidden. EVE's own SBHair (mesh, class, physics asset, rotation, hidden
-- state) is kept, saved in the file and given back by off, sbo off, a cutscene, a foreign body and a failed put.
w=sized_world()
ok,line=w.c.put('kaya')
assert(ok,line)
assert(kaya_hair(w),'Kaya wears her hair on SBHair')
local tail='\t001\t\t'..OWN_HAIR..'\t'..OWN_HAIR_ANIM..'\t'..OWN_HAIR_PHYSICS..'\t90,180,90\t0,-6,0\t\t\t0~'
    ..OWN_HAIR_MAT..'~v:Tint:0.3,0.2,0.1,1\t' -- Field 15 empty: her hairpin showed.
assert(w.file:sub(-#tail)==tail,'The file keeps EVE\'s hair: '..tostring(w.file))
w.c.off()
own_look(w)
assert(own_hair(w),"off gives EVE's hair back exactly")
-- sbo off.
w=sized_world()
w.c.put('kaya')
w.c.stop()
assert(own_hair(w),"sbo off gives EVE's hair back")
-- A cutscene: EVE's hair back; Kaya's hair again after it.
w=sized_world()
w.c.put('kaya')
w.status='theater=DED04_Sequence'
tick(w)
assert(own_hair(w),"A cutscene gives EVE's hair back")
w.status='theater=none'
tick(w)
assert(kaya_hair(w),'Kaya\'s hair again after the cutscene')
-- A foreign body (a suit from SB's menu): EVE's hair back with her face, the suit left.
w.eve.Mesh.SkeletalMesh=w.assets[SUIT]
tick(w)
assert(path(w.eve.Mesh)==SUIT and own_hair(w),"A foreign body: EVE's hair back")
-- A failed put: EVE's hair back exactly, the ponytails shown again.
w=sized_world()
w.eve.SBHair.SetAnimClass=function(c,cls)
    if cls==w.assets[KAYA.hair.anim] then error('boom',0) end
    c.AnimClass=cls
end
ok,line=w.c.put('kaya')
assert(not ok and line=='EVE could not play as Kaya: boom',line)
own_look(w)
assert(own_hair(w) and w.file==nil,"A failed put gives EVE's hair back")
-- A hair the game put on SBHair while Kaya is on (the salon): off leaves it.
w=sized_world()
w.c.put('kaya')
local SALON=obj('/Game/Art/Character/PC/00_HR/EVE_HR_05/EVE_HR_05.EVE_HR_05')
w.eve.SBHair.SkeletalMesh=SALON
w.c.off()
assert(w.eve.SBHair.SkeletalMesh==SALON,"off leaves a hair the game put on since")
-- Kaya on, the game puts a suit on, a Lua reload before a tick, Kaya again: SBHair still wears Kaya's hair, so EVE's
-- hair comes from the file. off gives EVE's hair back, never Kaya's.
w=sized_world()
w.c.put('kaya')
w.eve.Mesh.SkeletalMesh=w.assets[SUIT]
w.c=w.new()
assert(w.c.put('kaya'))
w.c.off()
assert(own_hair(w),"EVE's hair back after a reload under a game body: "..tostring(path(w.eve.SBHair)))
-- Tachy in Kaya's place: EVE's hair back on SBHair under Tachy's hide_hair; off shows it again.
w=sized_world()
w.c.put('kaya')
ok,line=w.c.put('tachy')
assert(ok,line)
wears(w,TACHY)
assert(path(w.eve.SBHair)==OWN_HAIR and w.eve.SBHair.AnimClass==w.assets[OWN_HAIR_ANIM]
    and w.eve.SBHair.RelativeRotation.Pitch==90,"Tachy: EVE's hair on SBHair, hidden")
w.c.off()
assert(own_hair(w))
-- A Lua reload with Kaya on: the file's kept hair is what off gives back.
w=sized_world()
w.c.put('kaya')
w.c=w.new()
ok,line=w.c.off()
assert(ok and own_hair(w),"After a Lua reload off gives EVE's hair back: "..line)
-- A new EVE (a map load) dressed by the game with her hair material: Kaya's hair on again without it; off gives
-- EVE's back.
w=sized_world()
w.c.put('kaya')
w.eve_new()
for k,v in pairs(w.f.body) do w.eve.Mesh[k]=v end
dress_hair(w,w.eve.SBHair)
tick(w)
assert(kaya_hair(w),"A new EVE: Kaya's hair without EVE's hair material")
w.c.off()
assert(own_hair(w),"A new EVE: off gives EVE's hair material back")
-- A Lua reload under Tachy (no hair in the file), then Kaya: EVE's hair read from SBHair, off gives it back.
w=sized_world()
w.c.put('tachy')
w.c=w.new()
assert(w.c.put('kaya'))
assert(kaya_hair(w))
w.c.off()
assert(own_hair(w),"EVE's hair back after Tachy's file")
-- The hair missing on this PC: refused, SBHair untouched.
w=sized_world()
w.assets[KAYA.hair.mesh]=nil
ok,line=w.c.put('kaya')
assert(not ok and line=='SBO_Kaya_Hair is missing on this PC',line)
assert(own_hair(w) and w.eve.SBHair.sets==0 and w.file==nil)
-- The NieR hair AnimBP missing: refused the same way.
w=sized_world()
w.assets[KAYA.hair.anim]=nil
ok,line=w.c.put('kaya')
assert(not ok and line=='EVE_HR_Nier_03_AnimBP_C is missing on this PC',line)
assert(own_hair(w) and w.file==nil)
-- EVE's SBHair hidden before: shown under Kaya, hidden again after off.
w=sized_world()
w.eve.SBHair.bHiddenInGame=true
w.c.put('kaya')
assert(w.eve.SBHair.bHiddenInGame==false)
w.c.off()
assert(w.eve.SBHair.bHiddenInGame==true and path(w.eve.SBHair)==OWN_HAIR)

-- The wiring: M.characters with the link, none without; the late reads of the closet and sbo wear.
local made
package.loaded['characters.wear']={new=function(o) made=o
    return {put=function(id) return true,'put '..id end,worn=function() end,loading=function() end} end}
package.loaded['characters.wiring']=nil
local mix='mix'
-- In Online (plan C's switch on): the pick keeps today's path, the wear's put.
local M={print=function() end,closet={worn=function() return mix end},wear={worn=function() return 'suit' end},
    link={store=function(name) return 'store '..name end,status=function() return 'theater=none' end},
    tell=function() end,online=function() return true end}
local cmd=require('characters.wiring').new(M)
assert(made.store=='store sbo-character.txt' and made.status()=='theater=none')
assert(made.closet_worn()=='mix' and made.wear_worn()=='suit')
mix=nil -- No closet look from here: the front sets none aside (characters/front_test tests that).
ok,line=cmd.character('tachy')
assert(ok and line=='put tachy',line)
made=nil
local bare={print=function() end,tell=function() end}
cmd=require('characters.wiring').new(bare)
assert(made==nil and bare.characters==nil)
ok,line=cmd.character('tachy')
assert(not ok and line=='sbo character needs the Steam link and the native part',line)

-- A load as seen in game on 2026-12-03: the new EVE shows a body, the game dresses her twice within 2 s. Tachy waits
-- until the body path has held SETTLE seconds, then goes on once; a suit the game puts on within GRACE after that
-- re-put is EVE's own look (Tachy goes on again, off gives that suit back); one after GRACE sends her aside.
real_timing=true
local SUIT_A,SUIT_B='/Game/Art/Character/PC/CH_P_EVE_46/CH_P_EVE_46_TypeB.CH_P_EVE_46_TypeB',
    '/Game/Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20_TypeB.CH_P_EVE_20_TypeB'
-- A load and the game's dressing after it are no fight: the Online entry loads twice in 12 s (the Online save, then
-- the SBO Xion warp) and SB dresses EVE twice after each load. The character stays on.
w=world()
w.assets[SUIT_A],w.assets[SUIT_B]=obj(SUIT_A),obj(SUIT_B)
w.c.put('tachy')
for _=1,2 do
    w.eve=nil
    tick(w)
    w.eve_new()
    tick(w)
    tick(w,3.1)
    w.eve.Mesh.SkeletalMesh=w.assets[SUIT_A]
    tick(w,1)
    w.eve.Mesh.SkeletalMesh=w.assets[SUIT_B]
    tick(w,1)
end
wears(w,TACHY)
assert(count(w,'something outside')==0,'Two loads with the game dressing EVE: no fight')
assert(count(w,'tachy on again (the game dressed EVE after the load)')==4)
w=world()
w.assets[SUIT_A],w.assets[SUIT_B]=obj(SUIT_A),obj(SUIT_B)
w.c.put('tachy')
w.eve=nil
tick(w)
w.eve_new()
tick(w)
assert(w.eve.Mesh.sets==0,'A new EVE: no put before her body settles')
w.eve.Mesh.SkeletalMesh=w.assets[SUIT_A]
tick(w,1)
w.eve.Mesh.SkeletalMesh=w.assets[SUIT_B]
tick(w,1.3)
tick(w,2)
assert(w.eve.Mesh.sets==0,'Still dressing: SUIT_B held under SETTLE seconds')
tick(w,1.1)
wears(w,TACHY)
assert(count(w,'tachy on again (a new EVE)')==1)
w.eve.Mesh.SkeletalMesh=w.assets[SUIT_A] -- The game puts her equipped suit on just after.
tick(w,1)
wears(w,TACHY)
assert(count(w,'tachy on again (the game dressed EVE after the load)')==1,'Within GRACE: on again')
ok,line=w.c.off()
assert(ok and w.eve.Mesh.SkeletalMesh==w.assets[SUIT_A],'off gives back the suit the game put on last')
w=world()
w.assets[SUIT_A]=obj(SUIT_A)
w.c.put('tachy')
w.eve=nil
tick(w)
w.eve_new()
tick(w)
tick(w,3.1)
wears(w,TACHY)
tick(w,9) -- Past GRACE.
w.eve.Mesh.SkeletalMesh=w.assets[SUIT_A]
tick(w)
assert(w.eve.Mesh.SkeletalMesh==w.assets[SUIT_A] and count(w,'aside: the game put CH_P_EVE_46_TypeB on EVE')==1,
    'After GRACE a suit the game puts on sends her aside')

-- An asset of SBO's own pak: LoadAsset finds nothing (the cooked registry does not list it), the asset registry
-- helpers' GetAsset loads it by object path.
real_timing=false
w=world()
local MOD=TACHY.body
local plain=LoadAsset
LoadAsset=function(path) if path==MOD then error('not in the registry') end; return plain(path) end
local helper_calls=0
local find=StaticFindObject
StaticFindObject=function(path)
    if path=='/Script/AssetRegistry.Default__AssetRegistryHelpers' then
        local helpers=obj(path)
        function helpers:GetAsset(data) helper_calls=helper_calls+1; return w.assets[data.ObjectPath] end
        return helpers
    end
    return find(path)
end
FName=FName or function(x) return x end
ok,line=w.c.put('tachy')
assert(ok and helper_calls==1,'A mod pak asset loads through GetAsset: '..tostring(line))
wears(w,TACHY)

-- Measured in game (a frame of 104 to 290 ms the first time a suit showed on Lily, about 80 ms an asset of SBO's own
-- pak): StaticFindObject walks the object array for a path that is not in memory, once before LoadAsset and once
-- after it. Once core/unreal.lua's object_at can tell, no such path is walked for. A slow load names its parts.
w=world()
do
    local U=require('core.unreal')
    local walks,registry,find,clock=0,0,StaticFindObject,os.clock
    U.controller=function() return 'pc' end
    U.object_at=function(path,pc) assert(pc=='pc'); return w.memory[path],true end
    LoadAsset=function() end -- The cooked registry does not list it.
    StaticFindObject=function(path)
        if path=='/Script/AssetRegistry.Default__AssetRegistryHelpers' then
            return {GetAsset=function(_,data)
                registry=registry+1; w.memory[data.ObjectPath]=w.assets[data.ObjectPath]
                return w.assets[data.ObjectPath]
            end}
        end
        if path:find('^/Game/') then walks=walks+1 end
        return find(path)
    end
    local t=0
    os.clock=function() t=t+0.03; return t end
    local got=w.Wear.load(TACHY.body)
    os.clock=clock
    assert(got==w.assets[TACHY.body] and registry==1,'Loaded through GetAsset')
    assert(walks==0,'No walk for a path not in memory: '..walks)
    assert(table.concat(w.log,'\n'):find('loaded in 90%.0 ms: LoadAsset 30%.0, find 30%.0, registry 30%.0'),
        'A slow load says its parts')
    assert(w.Wear.load(TACHY.body)==got and registry==1 and walks==0,'In memory: found, not loaded again')
    assert(w.Wear.class_of('/Game/None/BP.BP_C')==nil and walks==0,'A class path is not walked for either')
    -- Before object_at can tell (no pawn yet): StaticFindObject, as before.
    U.object_at=function() return nil,nil end
    assert(w.Wear.load(TACHY.body)==got and walks==1)
    StaticFindObject=find
end

-- A suit whose materials are overrides on the body (the TypeB variants): plain Tachy wears her own materials (the
-- overrides off), off gives the suit's back; sbo character tachy mix keeps them on her body and in the file.
w=world()
local TYPEB=obj('/Game/Art/Character/PC/CH_P_EVE_46/Materials/MI_TypeB.MI_TypeB')
w.assets[TYPEB.path]=TYPEB -- An asset: off loads it again by its path.
w.eve.Mesh.OverrideMaterials={false,false,TYPEB} -- Slot 2; a TArray holds empty slots, never holes.
ok,line=w.c.put('tachy')
assert(ok and not w.eve.Mesh.OverrideMaterials[3],'Plain: the suit override is off Tachy')
assert(count(w,'1 suit material override(s) taken off')==1)
assert(count(w,'tachy: suit material slot 2: /Game/Art/Character/PC/CH_P_EVE_46/Materials/MI_TypeB.MI_TypeB')==1,
    'Each override is logged with its path')
ok,line=w.c.off()
assert(ok and w.eve.Mesh.OverrideMaterials[3]==TYPEB,'off gives the suit override back')
ok,line=w.c.put('tachy')
w.c=w.new() -- A Lua reload: the override comes back from the file.
ok,line=w.c.off()
assert(ok and w.eve.Mesh.OverrideMaterials[3]==TYPEB,'After a reload off gives the suit override back')
ok,line=w.c.put('tachy',true)
assert(ok and line=="EVE plays as Tachy in her suit's materials. sbo character off gives her own look back.",line)
assert(w.eve.Mesh.OverrideMaterials[3]==TYPEB and w.file:find('\tmix\t',1,true),'mix: the override stays, saved')
ok,line=w.c.status()
assert(line=='sbo character: tachy mix, worn',line)
w.c=w.new() -- A Lua reload: the mix comes back from the file.
ok,line=w.c.status()
assert(line:find('^sbo character: tachy mix'),line)
ok,line=w.c.off()
assert(ok and w.eve.Mesh.OverrideMaterials[3]==TYPEB and w.file==nil)

-- A dynamic instance on the suit (made at run time): read as data at the put, then the collector frees it once Tachy
-- is on. off makes it again from its parent with its values, never touching the freed object.
w=world()
local PARENT_PATH='/Game/Art/Character/PC/CH_P_EVE_46/Materials/MI_Suit.MI_Suit'
w.assets[PARENT_PATH]=obj(PARENT_PATH)
local made=obj('/Engine/Transient.MaterialInstanceDynamic_7')
made.class,made.Parent=MID_CLASS,w.assets[PARENT_PATH]
made.ScalarParameterValues={}
made.VectorParameterValues={{ParameterInfo={Name='Tint'},ParameterValue={R=0.5,G=0.1,B=0.1,A=1}}}
made.TextureParameterValues={}
local plain_find=StaticFindObject
StaticFindObject=function(path)
    if path=='/Script/Engine.MaterialInstanceDynamic' then return MID_CLASS end
    return plain_find(path)
end
w.eve.Mesh.OverrideMaterials={false,made}
ok,line=w.c.put('tachy')
assert(ok and not w.eve.Mesh.OverrideMaterials[2],'Plain: the dynamic override is off')
assert(count(w,'tachy: suit material slot 1: dynamic of '..PARENT_PATH..' {Tint=(0.5,0.1,0.1,1)}')==1)
made.alive=false -- Freed: any later read of it would crash the game.
made.IsA=function() error('read of a freed object') end
ok,line=w.c.off()
local again=w.eve.Mesh.OverrideMaterials[2]
assert(ok and again and again~=made and again.Parent==w.assets[PARENT_PATH] and again.made.Tint.R==0.5,
    'off makes the instance again from its parent with its value')
-- The same after a Lua reload: the file holds the instance's parent and values.
ok,line=w.c.put('tachy')
w.c=w.new()
ok,line=w.c.off()
local thrice=w.eve.Mesh.OverrideMaterials[2]
assert(ok and thrice and thrice~=again and thrice.Parent==w.assets[PARENT_PATH] and thrice.made.Tint.R==0.5
    and thrice.made.Tint.A==1,'After a reload off makes the instance again from the file')
-- mix: the dynamic override never leaves the body, so off leaves it as it is.
made=obj('/Engine/Transient.MaterialInstanceDynamic_8')
made.class,made.Parent=MID_CLASS,w.assets[PARENT_PATH]
made.ScalarParameterValues,made.VectorParameterValues,made.TextureParameterValues={},{},{}
w.eve.Mesh.OverrideMaterials={false,made}
ok,line=w.c.put('tachy',true)
assert(ok and w.eve.Mesh.OverrideMaterials[2]==made)
ok,line=w.c.off()
assert(ok and w.eve.Mesh.OverrideMaterials[2]==made,'mix: off leaves the instance the body kept')
-- Scarlet: a row with its own material (materials) on body slot 1. It goes on after the body and its overrides off,
-- comes off again with her, also from a body the game puts on, while a material the game put on that slot since stays.
local SCARLET=Roster.get('scarlet')
local SKIN=SCARLET.materials[1].path
local function scarlet_world()
    local w=world()
    for _,x in ipairs({SCARLET.body,SCARLET.face,SKIN,SCARLET.hair.mesh,SCARLET.hair.anim}) do w.assets[x]=obj(x) end
    w.assets[TYPEB.path]=TYPEB
    return w
end
local function skin(w) return w.eve.Mesh.OverrideMaterials[2]==w.assets[SKIN] end
w=scarlet_world()
ok,line=w.c.put('scarlet')
assert(ok,line)
wears(w,SCARLET)
assert(skin(w),'Her skin on slot 1')
assert(path(w.eve.SBHair)==SCARLET.hair.mesh and w.eve.SBHair.AnimClass==w.assets[SCARLET.hair.anim],'Her hair')
ok,line=w.c.off()
assert(ok and not w.eve.Mesh.OverrideMaterials[2],'off takes her skin off EVE\'s body: '..tostring(line))
own_look(w)
-- A suit override on slot 2: off Scarlet, back at off; slot 1 left empty.
w.eve.Mesh.OverrideMaterials={false,false,TYPEB}
w.c.put('scarlet')
assert(skin(w) and not w.eve.Mesh.OverrideMaterials[3])
w.c.off()
assert(not w.eve.Mesh.OverrideMaterials[2] and w.eve.Mesh.OverrideMaterials[3]==TYPEB,'The suit override back')
-- mix with a suit override on slot 1: her skin over it, the suit's back at off, also after a Lua reload.
w.eve.Mesh.OverrideMaterials={false,TYPEB}
ok=w.c.put('scarlet',true)
assert(ok and skin(w),'mix: her skin over the suit override')
w.c.off()
assert(w.eve.Mesh.OverrideMaterials[2]==TYPEB,'mix: off gives the suit override on slot 1 back')
w.c.put('scarlet',true)
w.c=w.new()
w.c.off()
assert(w.eve.Mesh.OverrideMaterials[2]==TYPEB,'mix: the same after a reload')
-- Tachy in her place under mix: Scarlet's skin off Tachy's body, the suit's back on slot 1.
w.c.put('scarlet',true)
w.c.put('tachy',true)
wears(w,TACHY)
assert(w.eve.Mesh.OverrideMaterials[2]==TYPEB,'Tachy mix after Scarlet: the suit override, not her skin')
w.c.off()
-- The game puts a suit on: her skin off the game's body; a material the game put on slot 1 stays.
w=scarlet_world()
w.c.put('scarlet')
w.eve.Mesh.SkeletalMesh=w.assets[SUIT]
tick(w)
assert(path(w.eve.Mesh)==SUIT and not w.eve.Mesh.OverrideMaterials[2],'Her skin off the game\'s body')
w=scarlet_world()
w.c.put('scarlet')
w.eve.Mesh.SkeletalMesh=w.assets[SUIT]
w.eve.Mesh.OverrideMaterials[2]=TYPEB
tick(w)
assert(w.eve.Mesh.OverrideMaterials[2]==TYPEB,'A material the game put on slot 1 stays')
-- A cutscene: EVE's body back without her skin; her skin again after it.
w=scarlet_world()
w.c.put('scarlet')
w.status='theater=seq'
tick(w)
assert(path(w.eve.Mesh)==OWN and not w.eve.Mesh.OverrideMaterials[2],'Cutscene: EVE without her skin')
w.status='theater=none'
tick(w)
assert(path(w.eve.Mesh)==SCARLET.body and skin(w),'Her skin again after the cutscene')
-- A suit row (Raven in EVE's suits): the body is EVE's own suit, so the mesh alone never says that the row is on.
local BUNNY=Roster.get('raven_47')
local RSKIN=BUNNY.materials[1]
local function bunny_world(own)
    local w=world()
    for _,x in ipairs({BUNNY.body,BUNNY.face,BUNNY.physics,RSKIN.path}) do w.assets[x]=obj(x) end
    w.memory['/Script/Engine.MaterialInstanceDynamic']=MID_CLASS
    if own then w.eve.Mesh.SkeletalMesh=w.assets[BUNNY.body] end
    return w
end
local function rskin(w) return w.eve.Mesh.OverrideMaterials[RSKIN.slot+1]==w.assets[RSKIN.path] end
local function eve_in_suit(w,why)
    assert(path(w.eve.Mesh)==BUNNY.body and path(w.eve.Mesh_Face)==FACE
        and not w.eve.Mesh.OverrideMaterials[RSKIN.slot+1] and w.eve.SBHair.bHiddenInGame==false,why)
end
w=bunny_world()
ok,line=w.c.put('raven_47')
assert(ok,line)
wears(w,BUNNY)
assert(rskin(w),'Her skin on the suit')
w.c.off()
own_look(w)
assert(not w.eve.Mesh.OverrideMaterials[RSKIN.slot+1],'Her skin off with her')
-- EVE wears that suit herself: on, off, and nothing left of Raven.
w=bunny_world(true)
w.c.put('raven_47')
wears(w,BUNNY)
w.c.off()
eve_in_suit(w,'EVE back in her own suit')
-- A new game start with the row in the file: EVE in that suit is EVE. Her face now is kept, not the file's.
w.c.put('raven_47')
local kept_file=w.file
w.c.off()
w.file=kept_file:gsub(FACE:gsub('%p','%%%0'),SUIT)
w.c=w.new()
tick(w)
wears(w,BUNNY)
assert(rskin(w))
w.c.off()
eve_in_suit(w,'Her own face back, not the one of the file')
-- A Lua reload with the row on: the file's look stays the kept one.
w=bunny_world()
w.c.put('raven_47')
w.c=w.new()
tick(w)
wears(w,BUNNY)
w.c.off()
own_look(w)
-- A cutscene over EVE's own suit: given back once, not at each tick. Her skin again after it.
w=bunny_world(true)
w.c.put('raven_47')
w.status='theater=seq'
tick(w)
eve_in_suit(w,'Cutscene: EVE in her suit')
local sets=w.eve.Mesh_Face.sets
tick(w)
assert(w.eve.Mesh_Face.sets==sets,'Given back once')
w.status='theater=none'
tick(w)
wears(w,BUNNY)
assert(rskin(w),'After the cutscene')
-- The game puts the same suit on (picked in SB's menu): her skin goes on again. off gives EVE that suit.
w=bunny_world()
w.c.put('raven_47')
w.eve.Mesh.OverrideMaterials={}
tick(w)
wears(w,BUNNY)
assert(rskin(w) and count(w,'raven_47 on again (the game put on CH_P_EVE_47 itself)')==1,'Her skin again')
tick(w)
assert(count(w,'raven_47 on again')==1,'Once')
w.c.off()
eve_in_suit(w,'off: the suit the game put on')
-- A dynamic instance the game makes of her skin is still her skin: nothing put again, and off clears it.
w=bunny_world()
w.c.put('raven_47')
w.eve.Mesh:CreateDynamicMaterialInstance(RSKIN.slot,w.assets[RSKIN.path])
tick(w)
assert(count(w,'raven_47 on again')==0,'A dynamic instance of her skin counts as hers')
w.c.off()
own_look(w)
assert(not w.eve.Mesh.OverrideMaterials[RSKIN.slot+1],'The dynamic instance off too')
-- Her skin missing on this PC: refused, EVE untouched.
w=scarlet_world()
w.assets[SKIN]=nil
ok,line=w.c.put('scarlet')
assert(not ok and line=='MI_CH_M_NA_961_Skin is missing on this PC' and w.eve.Mesh.sets==0 and w.file==nil,line)
own_look(w)
-- A PC where the engine's async load works: put answers at once and EVE keeps her look until every file is in, then
-- frame() puts the character on. w.asks lists the paths asked, w.land(path) brings one in (nil: all).
local function async(w)
    w.asks={}
    local k=obj('/Script/Engine.Default__KismetSystemLibrary')
    function k:MakeSoftObjectPath(p) return p end
    function k:Conv_SoftObjPathToSoftObjRef(p) return p end
    function k:LoadAsset(eve,p,_,info)
        assert(eve==w.eve and info.CallbackTarget==w.eve,'EVE is the world context')
        w.asks[#w.asks+1]=p
        assert(not w.uuids[info.UUID],'A UUID of its own for each ask'); w.uuids[info.UUID]=true
    end
    w.uuids={}
    w.memory[k.path]=k
    local U=require('core.unreal')
    U.controller=function() end
    U.object_at=function(p) return w.memory[p],true end
    w.memory[OWN],w.memory[FACE]=w.assets[OWN],w.assets[FACE]
    function w.land(path)
        for _,p in ipairs(w.asks) do
            if path==nil or p==path then w.memory[p],w.memory[p..'_C']=w.assets[p],w.assets[p..'_C'] end
        end
    end
    w.loads=0
    return w
end
w=async(bunny_world())
ok,line=w.c.put('raven_47')
assert(ok and line:find('^EVE plays as .+ once her files are loaded%. '),line)
own_look(w)
assert(w.loads==0 and w.c.worn()==nil and w.c.loading()=='raven_47' and w.file==nil,'Asked, nothing on yet')
assert(#w.asks==4,'Body, face, physics asset and skin, each asked once: '..#w.asks)
w.land(BUNNY.body)
w.c.frame()
own_look(w)
assert(#w.asks==4 and w.c.loading()=='raven_47','One in, the others awaited: nothing asked twice')
ok,line=w.c.status()
assert(ok and line=='sbo character: raven_47, loading',line)
w.land()
w.c.frame()
wears(w,BUNNY)
assert(rskin(w) and w.loads==0 and w.c.loading()==nil and w.c.worn()=='raven_47','On with no load on the game thread')
-- Everything in memory: on in the call itself.
w.c.off()
ok,line=w.c.put('raven_47')
assert(ok and line:find('gives her own look back') and w.c.worn()=='raven_47' and #w.asks==4,line)
-- Another character while the first one's files load: the first is dropped, the one worn stays on meanwhile.
w.c.put('tachy'); w.c.put('raven')
wears(w,BUNNY)
w.land()
w.c.frame()
wears(w,RAVEN)
w.c.frame()
assert(w.c.worn()=='raven' and count(w,'put tachy')==0,'The last one asked for')
-- off while the files load: she does not go on.
w=async(bunny_world())
w.c.put('raven_47')
ok,line=w.c.off()
assert(ok and line==BUNNY.name.." is off: EVE's own look is back.",line)
w.land()
w.c.frame(); tick(w)
own_look(w)
assert(w.c.loading()==nil and w.c.worn()==nil)
-- A cutscene that starts meanwhile, then a map load: she goes on after both. The answer goes to landed.
w=async(bunny_world())
local ends
local function landed(w)
    ends=nil
    w.c.landed=function(id,yes,l,took) assert(not ends,'Once'); ends={id=id,ok=yes,line=l,took=took} end
end
landed(w)
w.c.put('raven_47')
w.land()
w.status='theater=seq'
w.c.frame()
own_look(w)
assert(not ends and w.c.loading()=='raven_47','Not during a cutscene')
w.status='theater=none'
w.eve=nil
w.c.frame()
assert(not ends,'Not without EVE')
w.eve_new()
w.Wear.GRACE=8
w.c.frame()
wears(w,BUNNY)
assert(ends.ok and ends.id=='raven_47' and ends.line:find('^EVE plays as ') and w.c.loading()==nil)
-- That EVE is new: a suit the game dresses her in after it is her own look, the character goes on again.
w.eve.Mesh.SkeletalMesh=w.assets[SUIT]
tick(w)
wears(w,BUNNY)
assert(count(w,'the game dressed EVE after the load')==1)
-- The same EVE all along: no grace, a suit the game puts on sends her aside.
w=async(bunny_world())
w.Wear.GRACE=8
w.c.put('raven_47'); w.land(); w.c.frame()
w.eve.Mesh.SkeletalMesh=w.assets[SUIT]
tick(w)
assert(path(w.eve.Mesh)==SUIT and w.c.worn()==nil)
-- A Stellar Closet look: on until the files are in, set aside in the call that puts her on. One that cannot be set
-- aside: she does not go on.
w=async(bunny_world())
landed(w)
w.closet='a look'
local takes=0
w.c.set_aside=function() takes=takes+1; w.closet=false; return true end
ok=w.c.put('raven_47')
assert(ok and takes==0 and w.closet=='a look')
w.land(); w.c.frame()
wears(w,BUNNY)
assert(takes==1 and ends.ok and ends.took==true)
w.c.off()
w.closet='a look'
w.c.set_aside=function() w.closet=false; return false,'no name yet' end -- The closet's off raised halfway.
local took
ok,line,took=w.c.put('raven_47')
assert(not ok and took==false and line:find('^Stellar Closet has a look on EVE: .+ %(no name yet%)$'),line)
own_look(w)
-- The same refusal once the files are in: its reason in the log, once.
w.memory[RSKIN.path]=nil
landed(w)
assert(w.c.put('raven_47') and w.c.loading())
w.land(); w.c.frame()
assert(not ends.ok and w.log[#w.log]=='put raven_47 refused: '..ends.line and ends.line:find('no name yet',1,true))
-- A file that is not on this PC: told after WAIT s, once.
w=async(bunny_world())
landed(w)
w.assets[RSKIN.path]=nil
w.c.put('raven_47')
w.land()
w.c.frame()
assert(not ends)
for _=1,13 do w.now=w.now+0.25; w.c.frame() end
own_look(w)
assert(ends and not ends.ok and ends.line:find(' is missing on this PC$') and w.c.worn()==nil and #w.asks==4)
-- A file that still loads when the wait is out and that LoadAsset does not load through: never put on her.
w=async(bunny_world())
landed(w)
EInternalObjectFlags,EObjectFlags={AsyncLoading=1},{RF_NeedLoad=2}
for _,a in pairs(w.assets) do
    a.HasAnyInternalFlags=function() return a.loading==true end
    a.HasAnyFlags=function() return false end
end
w.assets[BUNNY.body].loading=true
w.c.put('raven_47')
w.land()
for _=1,13 do w.now=w.now+0.25; w.c.frame() end
own_look(w)
assert(ends.line=='CH_P_EVE_47 is missing on this PC' and w.c.worn()==nil,ends.line)
assert(count(w,'put raven_47 refused: '..ends.line)==1,'Logged once')
EInternalObjectFlags,EObjectFlags=nil,nil
-- A new EVE (a load): the character goes on again once her files are in, the re-put counted once.
w=async(bunny_world())
w.c.put('raven_47'); w.land(); w.c.frame()
w.eve_new()
for _,p in ipairs({BUNNY.body,BUNNY.face,BUNNY.physics,RSKIN.path}) do w.memory[p]=nil end
for _=1,7 do tick(w) end
own_look(w)
assert(#w.asks==8 and w.loads==0,'Asked again, once')
w.land()
tick(w)
wears(w,BUNNY)
assert(rskin(w) and w.loads==0 and count(w,'raven_47 on again (a new EVE)')==1)
-- The game puts the same suit on while her skin is no longer in memory: nothing changes until it is in.
w.eve.Mesh.OverrideMaterials={}
w.memory[RSKIN.path]=nil
tick(w); tick(w)
assert(path(w.eve.Mesh_Face)==BUNNY.face and w.c.worn()=='raven_47' and #w.asks==9)
w.land()
tick(w)
wears(w,BUNNY)
assert(rskin(w) and w.loads==0)
-- EVE's own body back while her skin is not on this PC: the look stays until the wait is out, then she is aside.
w=async(bunny_world())
w.c.put('raven_47'); w.land(); w.c.frame()
w.memory[RSKIN.path],w.assets[RSKIN.path]=nil,nil
w.eve.Mesh.SkeletalMesh=w.assets[OWN]
tick(w)
assert(path(w.eve.Mesh_Face)==BUNNY.face,'Nothing given back while the files are awaited')
for _=1,13 do tick(w) end
own_look(w)
assert(#w.asks==5 and count(w,'raven_47 not on again (EVE\'s own body is back)')==1,'One wait, then the answer')
-- Another suit from the game while files are missing: aside at once, nothing awaited.
w=async(bunny_world())
w.c.put('raven_47'); w.land(); w.c.frame()
w.memory[RSKIN.path]=nil
w.eve.Mesh.SkeletalMesh=w.assets[SUIT]
tick(w)
assert(w.c.worn()==nil and path(w.eve.Mesh_Face)==FACE and #w.asks==4)
-- A new EVE's settle time is used to load: on as soon as it is over.
real_timing=true
w=async(bunny_world())
real_timing=false
w.c.put('raven_47'); w.land(); w.c.frame()
w.eve_new()
for _,p in ipairs({BUNNY.body,BUNNY.face,BUNNY.physics,RSKIN.path}) do w.memory[p]=nil end
tick(w)
assert(#w.asks==8)
w.land()
tick(w,w.Wear.SETTLE-0.25)
own_look(w)
tick(w)
wears(w,BUNNY)
assert(w.loads==0)
-- A row with hair, with mix: the hair and its AnimBP (asked for by its Blueprint) are awaited too, mix is kept.
w=async(scarlet_world())
w.c.put('scarlet',true)
local anim=SCARLET.hair.anim:sub(1,-3)
w.assets[anim]=obj(anim)
local asks={}
for _,p in ipairs(w.asks) do asks[p]=true end
assert(#w.asks==5 and asks[SCARLET.hair.mesh] and asks[anim] and asks[SKIN])
for _,p in ipairs({SCARLET.body,SCARLET.face,SKIN,SCARLET.hair.mesh}) do w.land(p); w.c.frame(); own_look(w) end
w.land(anim)
w.c.frame()
wears(w,SCARLET)
assert(w.loads==0 and w.eve.SBHair.AnimClass==w.assets[SCARLET.hair.anim])
ok,line=w.c.status()
assert(line=='sbo character: scarlet mix, worn',line)

-- Hazel: a row without face and with hide_face. Mesh_Face keeps EVE's face, hidden in game, as her hair components;
-- off, sbo off, a cutscene and a failed put show it again. A face another row put on goes back to EVE's under Hazel.
-- EVE's Mesh_Face hidden before stays hidden after, also through the file of a Lua reload.
local HAZEL=Roster.get('hazel')
local function hazel_world()
    local hw=sized_world()
    hw.assets[HAZEL.body]=obj(HAZEL.body)
    hw.assets[HAZEL.body].Skeleton=hw.f.skeleton
    return hw
end
local function hazel_on(hw)
    local e=hw.eve
    return path(e.Mesh)==HAZEL.body and path(e.Mesh_Face)==FACE and e.Mesh_Face.bHiddenInGame==true
        and e.SBHair.bHiddenInGame==true and e.SBPonytail.bHiddenInGame==true
end
w=hazel_world()
ok,line=w.c.put('hazel')
assert(ok and line=="EVE plays as Hazel. sbo character off gives her own look back.",line)
assert(hazel_on(w),'Hazel: her body, EVE\'s face hidden, the hair hidden')
assert(w.file:sub(1,6)=='hazel\t' and w.file:sub(-1)=='\t','The file: Mesh_Face was shown: '..tostring(w.file))
assert(count(w,'put hazel: SBO_Hazel_Body, no face (was CH_P_EVE_08')==1,w.log[#w.log])
w.c.off()
own_look(w)
assert(w.eve.Mesh_Face.bHiddenInGame==false,'off shows Mesh_Face again')
-- After Kaya: what she takes from EVE's kept look (face, body physics asset, hair) is awaited with her body.
w=async(hazel_world())
w.assets[OWN_PHYSICS]=obj(OWN_PHYSICS)
w.memory[OWN_PHYSICS],w.eve.Mesh.PhysicsAssetOverride=w.assets[OWN_PHYSICS],w.assets[OWN_PHYSICS]
w.assets[KAYA.hair.anim:sub(1,-3)]=obj(KAYA.hair.anim:sub(1,-3))
w.assets[OWN_HAIR_ANIM:sub(1,-3)]=obj(OWN_HAIR_ANIM:sub(1,-3))
local OTHER='/Game/P/Hair_Physics.Hair_Physics' -- A physics asset of the hair's own.
w.assets[OTHER]=obj(OTHER)
w.memory[OTHER],w.eve.SBHair.PhysicsAssetOverride=w.assets[OTHER],w.assets[OTHER]
w.c.put('kaya'); w.land(); w.c.frame()
wears(w,KAYA)
for _,p in ipairs({OTHER,FACE,OWN_PHYSICS,OWN_HAIR,OWN_HAIR_ANIM}) do w.memory[p]=nil end
local before=#w.asks
w.c.put('hazel')
assert(#w.asks==before+6,#w.asks-before)
w.land(HAZEL.body); w.c.frame()
wears(w,KAYA)
w.land(); w.c.frame()
assert(hazel_on(w) and path(w.eve.SBHair)==OWN_HAIR and w.eve.SBHair.AnimClass==w.assets[OWN_HAIR_ANIM]
    and w.loads==0,w.loads)
-- sbo off.
w=hazel_world()
w.c.put('hazel')
w.c.stop()
assert(w.eve.Mesh_Face.bHiddenInGame==false and path(w.eve.Mesh_Face)==FACE,'sbo off shows Mesh_Face again')
-- A cutscene: EVE's face shown; hidden again with Hazel after it.
w=hazel_world()
w.c.put('hazel')
w.status='theater=DED04_Sequence'
tick(w)
assert(path(w.eve.Mesh)==OWN and w.eve.Mesh_Face.bHiddenInGame==false,'A cutscene shows EVE\'s face')
w.status='theater=none'
tick(w)
assert(hazel_on(w),'Hazel again after the cutscene')
-- Kaya, then Hazel: EVE's face back on Mesh_Face, hidden; Tachy in Hazel's place shows her own face.
w=hazel_world()
w.c.put('kaya')
assert(path(w.eve.Mesh_Face)==KAYA.face)
ok,line=w.c.put('hazel')
assert(ok and hazel_on(w),'Kaya\'s face off under Hazel: '..tostring(path(w.eve.Mesh_Face)))
ok,line=w.c.put('tachy')
assert(ok and path(w.eve.Mesh_Face)==TACHY.face and w.eve.Mesh_Face.bHiddenInGame==false,'Tachy shows her face')
w.c.off()
own_look(w)
assert(w.eve.Mesh_Face.bHiddenInGame==false)
-- A failed put: Mesh_Face shown again.
w=hazel_world()
w.eve.Mesh_Face.SetHiddenInGame=function(c,h) if h then error('boom',0) end c.bHiddenInGame=h end
ok,line=w.c.put('hazel')
assert(not ok and line=='EVE could not play as Hazel: boom',line)
own_look(w)
assert(w.eve.Mesh_Face.bHiddenInGame==false and w.file==nil)
-- EVE's Mesh_Face hidden before: hidden under Hazel and Tachy, the file says so, off after a Lua reload keeps it hidden.
w=hazel_world()
w.eve.Mesh_Face.bHiddenInGame=true
w.c.put('hazel')
assert(w.file:sub(-4)=='\t1\t\t','The file keeps the hidden Mesh_Face (field 13): '..tostring(w.file))
w.c.put('tachy')
assert(w.eve.Mesh_Face.bHiddenInGame==true,'Tachy keeps a Mesh_Face EVE had hidden')
w.c=w.new()
ok,line=w.c.off()
assert(ok and w.eve.Mesh_Face.bHiddenInGame==true and path(w.eve.Mesh_Face)==FACE,line)
-- EVE's hairpin (ACC_HairPin, seen in game on 2026-12-07 on Lily in SBO Xion): hidden under a row, shown again by off.
w=world()
ok,line=w.c.put('raven')
assert(ok,line)
assert(w.eve.pin.bHiddenInGame==true,'Raven wears no hairpin of EVE')
assert(w.file:sub(-1)=='\t','Field 15 empty: the hairpin showed before')
w.c.off()
assert(w.eve.pin.bHiddenInGame==false,'Her hairpin back')
-- Other code clears bHiddenInGame while she is on (the game's own show writes bVisible only): the tick hides it again,
-- no re-put.
w=world()
w.c.put('tachy')
w.eve.pin.bHiddenInGame=false
tick(w)
assert(w.eve.pin.bHiddenInGame==true and w.eve.Mesh.sets==1,'Hidden again by the tick, the body untouched')
-- Hidden before (a suit the game hides it with): kept hidden, field 15 says so, off after a Lua reload keeps it hidden.
w=world()
w.eve.pin.bHiddenInGame=true
w.c.put('tachy')
assert(w.file:sub(-2)=='\t1','Field 15: the hairpin was hidden: '..tostring(w.file))
w.c=w.new()
tick(w)
w.c.off()
assert(w.eve.pin.bHiddenInGame==true,'Hidden as it was, through the file')
-- A file written before field 15: the hairpin back shown.
w=world()
w.c.put('tachy')
w.file=w.file:sub(1,-2) -- Field 15 gone.
w.c=w.new()
tick(w)
w.c.off()
assert(w.eve.pin.bHiddenInGame==false,'An older file: the hairpin shows')
-- The find walks her components once an EVE; a new EVE is walked again.
w=world()
local walks,walk=0,w.eve.K2_GetComponentsByClass
w.eve.K2_GetComponentsByClass=function(...) walks=walks+1; return walk(...) end
w.c.put('tachy')
tick(w)
tick(w)
assert(walks==2,'One walk for this EVE for the hairpin, one for the sword: '..walks)
-- An EVE without the component: the row goes on, nothing about a hairpin fails, the miss logged once for that EVE.
w=world()
w.eve.pin=nil
ok,line=w.c.put('tachy')
assert(ok,line)
tick(w)
w.c.off()
own_look(w)
assert(count(w,"no ACC_HairPin among EVE's own components")==1,'The miss logged once')
-- A walk that fails is tried again at the next call: the pin found once the walk works.
w=world()
local fail=true
local real=w.eve.K2_GetComponentsByClass
w.eve.K2_GetComponentsByClass=function(...) if fail then error('walk') end return real(...) end
w.c.put('tachy')
assert(w.eve.pin.bHiddenInGame==false,'No pin read while the walk fails')
fail=false
tick(w)
assert(w.eve.pin.bHiddenInGame==true,'Found and hidden once the walk works')

-- EVE's sword: hidden by frame() while sheathed at SC_SwordingPoint under a row, shown the frame it is drawn.
w=world()
w.c.frame()
assert(w.eve.sword.bHiddenInGame==false,'No row: her sword as the game shows it')
w.c.put('raven')
assert(w.eve.sword.bHiddenInGame==false,'The put alone hides nothing: frame() does')
w.c.frame()
assert(w.eve.sword.bHiddenInGame==true,'Sheathed in her hair: hidden')
w.eve.sword.socket=SWORD_DRAWN
w.c.frame()
assert(w.eve.sword.bHiddenInGame==false,'Drawn: shown the same frame')
w.eve.sword.socket=SWORD_SHEATHED
w.c.frame()
assert(w.eve.sword.bHiddenInGame==true,'Back in her hair: hidden again')
-- Plan C (S19): while it owns her look, worn() is the face hook's roster id, sword() finds her sword at each tick and
-- frame() hides it under a roster body, shows it on plain EVE; off() shows it, writes nothing and keeps the file. In
-- Online (false) this wear answers again.
do
    local p=world()
    local owns,id=true,nil
    p.plan_c=function() return owns,id end
    p.c=p.new()
    p.file='lily\t'..OWN
    p.c.sword(); p.c.frame()
    assert(p.c.worn()==nil and p.eve.sword.bHiddenInGame==false,'Plain EVE: no row, her sword as the game shows it')
    id='lily_stargazer'
    p.c.sword(); p.c.frame()
    assert(p.c.worn()=='lily_stargazer' and p.eve.sword.bHiddenInGame==true,'Under her cut: the sword hidden')
    id=nil
    p.c.frame()
    assert(p.eve.sword.bHiddenInGame==false,'Plain EVE again: shown')
    id='lily'
    p.c.frame()
    assert(p.eve.sword.bHiddenInGame==true)
    local ok,line=p.c.off()
    assert(ok and line=='No character is worn.' and p.eve.sword.bHiddenInGame==false and p.file~=nil
        and path(p.eve.Mesh)==OWN,'off under plan C: the sword shown, nothing else written, the file kept')
    owns=false
    assert(p.c.worn()==nil,'Online: this wear\'s own answer')
    -- A character picked in Online whose files come in after Online was left: plan C owns that EVE, so she does not go
    -- on, nothing is written and nothing waits for the next Online save.
    p=async(bunny_world())
    owns,id,p.file=false,nil,nil
    p.plan_c=function() return owns,id end
    p.c=p.new()
    assert(p.c.put('raven_47') and p.c.loading()=='raven_47')
    owns=true
    p.eve=nil
    p.eve_new()
    p.land()
    p.c.frame()
    own_look(p)
    assert(p.file==nil and p.c.loading()==nil,'dropped, sbo-character.txt not written')
    owns=false
    p.c.frame()
    own_look(p)
end
-- A cutscene sends the row aside: the sword shown at the next frame.
w.status='theater=SBTheater'
tick(w)
w.c.frame()
assert(w.eve.sword.bHiddenInGame==false,'A cutscene: her sword shown')
w.status='theater=none'
tick(w)
w.c.frame()
assert(w.eve.sword.bHiddenInGame==true,'The row back after it: hidden again')
-- off (and sbo off through stop) shows it at once, with no frame.
w.c.off()
assert(w.eve.sword.bHiddenInGame==false,'off: her sword shown')
-- A sword the game hid itself: left alone, never shown by us.
w=world()
w.c.put('tachy')
w.eve.sword.bHiddenInGame=true
w.c.frame()
w.eve.sword.socket=SWORD_DRAWN
w.c.frame()
assert(w.eve.sword.bHiddenInGame==true,'Hidden by the game: left as it is')
-- No sword at either socket: nothing fails, the miss logged once, a walk at most every SWORD.retry s.
w=world()
w.eve.sword.socket='None'
local sword_walks,sword_walk=0,w.eve.K2_GetComponentsByClass
w.eve.K2_GetComponentsByClass=function(...) sword_walks=sword_walks+1; return sword_walk(...) end
w.c.put('tachy')
tick(w)
w.c.frame()
assert(w.eve.sword.bHiddenInGame==false and count(w,'no sword at SC_SwordingPoint or weapon')==1)
local before=sword_walks
tick(w,1)
assert(sword_walks==before,'No walk again within SWORD.retry s')
tick(w,2)
tick(w,2)
assert(count(w,'no sword at SC_SwordingPoint or weapon')==1,'The miss logged once for this EVE, not at each retry')
w.eve.sword.socket=SWORD_SHEATHED
tick(w,2)
w.c.frame()
assert(w.eve.sword.bHiddenInGame==true,'Found after SWORD.retry s, then hidden')

-- The pose keeps ticking while we hide it (OnlyTickPoseWhenRendered would freeze the fold): AlwaysTickPose, then the
-- game's 3 back when shown. A 3 the game writes while hidden is overridden again, the game's value kept for the show.
w=world()
w.c.put('raven')
w.c.frame()
assert(w.eve.sword.VisibilityBasedAnimTickOption==1,'AlwaysTickPose while hidden')
w.eve.sword.VisibilityBasedAnimTickOption=3
w.c.frame()
assert(w.eve.sword.VisibilityBasedAnimTickOption==1,'Again after the game wrote its own')
w.eve.sword.socket=SWORD_DRAWN
w.c.frame()
assert(w.eve.sword.VisibilityBasedAnimTickOption==3 and w.eve.sword.bHiddenInGame==false,"The game's option back")
-- The game's spawn reset clears bHiddenInGame while it stays in her hair: hidden again at the next frame.
w.eve.sword.socket=SWORD_SHEATHED
w.c.frame()
w.eve.sword.bHiddenInGame=false
w.c.frame()
assert(w.eve.sword.bHiddenInGame==true,'Hidden again after the game showed it in her hair')
-- A Lua reload with the sword hidden: the new load takes the hide as its own, shows it once drawn with the game's 3.
w.c=w.new()
tick(w)
w.eve.sword.socket=SWORD_DRAWN
w.c.frame()
assert(w.eve.sword.bHiddenInGame==false and w.eve.sword.VisibilityBasedAnimTickOption==3,'Shown after a Lua reload')
w.eve.sword.socket=SWORD_SHEATHED
w.c.frame()
w.c=w.new()
tick(w)
w.c.off()
assert(w.eve.sword.bHiddenInGame==false,'off after a Lua reload shows it')
-- A respawn: the new EVE's sword is hidden in her hair.
w=world()
w.c.put('raven')
w.c.frame()
w.eve_new()
tick(w)
w.c.frame()
assert(w.eve.sword.bHiddenInGame==true,"The new EVE's sword hidden")
-- Drawn at the put: found at weapon, shown, then hidden once sheathed.
w=world()
w.eve.sword.socket=SWORD_DRAWN
w.c.put('raven')
w.c.frame()
assert(w.eve.sword.bHiddenInGame==false,'Drawn at the put: shown')
w.eve.sword.socket=SWORD_SHEATHED
w.c.frame()
assert(w.eve.sword.bHiddenInGame==true,'Then hidden in her hair')
-- A component at SC_SwordingPoint on another parent than her body is not her sword.
w=world()
local walk_parent=w.eve.K2_GetComponentsByClass
w.eve.K2_GetComponentsByClass=function(self,cls)
    local list=walk_parent(self,cls)
    self.sword.parent=self.Mesh_Face -- The fixture hangs it on her body: this one hangs on her face.
    return list
end
w.c.put('raven')
w.c.frame()
assert(w.eve.sword.bHiddenInGame==false and count(w,'no sword at')==1,'A component on another parent is not taken')
-- A walk that raises: no miss line, tried again at the next tick.
w=world()
local raise=true
local walk2=w.eve.K2_GetComponentsByClass
w.eve.K2_GetComponentsByClass=function(...) if raise then error('walk') end return walk2(...) end
w.c.put('raven')
w.c.frame()
assert(w.eve.sword.bHiddenInGame==false and count(w,'no sword at')==0,'A raising walk: nothing, no miss line')
raise=false
tick(w)
w.c.frame()
assert(w.eve.sword.bHiddenInGame==true,'Tried again at the next tick')
-- After off a hide the game sets itself stays.
w.c.off()
w.eve.sword.bHiddenInGame=true
w.c.frame()
assert(w.eve.sword.bHiddenInGame==true,"No row: the game's own hide left as it is")

-- mats_text and mats_of: one asset and one dynamic instance back as they were.
local Wear=w.Wear
local mats={{slot=2,path='/Game/A/MI_X.MI_X'},{slot=0,dyn={parent='/Game/A/MI_P.MI_P',scalars={{'Rough',0.25}},
    vectors={{'Tint',{R=0.5,G=0.1,B=0.1,A=1}}},textures={{'Base','/Game/A/T_B.T_B'},{'Mask',nil}}}}}
local back=Wear.mats_of(Wear.mats_text(mats))
assert(#back==2 and back[1].slot==2 and back[1].path=='/Game/A/MI_X.MI_X' and back[2].slot==0
    and back[2].dyn.parent=='/Game/A/MI_P.MI_P' and back[2].dyn.scalars[1][2]==0.25
    and back[2].dyn.vectors[1][2].G==tonumber(string.format('%.9g',0.1))
    and back[2].dyn.textures[1][2]=='/Game/A/T_B.T_B'
    and back[2].dyn.textures[2][1]=='Mask' and back[2].dyn.textures[2][2]==nil,Wear.mats_text(mats))
assert(#Wear.mats_of('')==0 and #Wear.mats_of(nil)==0 and #Wear.mats_of('x|y=z')==0)
StaticFindObject=plain_find

-- sbo character probe: the AnimationScaled slots of the worn body's skeleton and the bone lengths the game gives.
real_timing=false
w=sized_world()
ok,line=w.c.put('kaya')
assert(ok,line)
local spots={Root={0,0,0},['Bip001-Pelvis']={0,0,85.4},['Bip001-L-Thigh']={8,0,85},['Bip001-L-Calf']={8,0,45},
    ['Bip001-L-Foot']={8,0,8},['Bip001-R-Thigh']={-8,0,85},['Bip001-R-Calf']={-8,0,45},['Bip001-R-Foot']={-8,0,8},
    ['Bip001-L-UpperArm']={20,0,130},['Bip001-L-Forearm']={20,0,105}}
function w.eve.Mesh:GetSocketLocation(name) local v=spots[name]; return v and {X=v[1],Y=v[2],Z=v[3]} end
ok,line=w.c.probe()
assert(ok and line:find('4 of 13 slots AnimationScaled',1,true) and line:find('thigh L 40.0 R 40.0, calf L 37.0 R 37.0',1,true)
    and line:find('upper arm L 25.0 cm; pelvis 85.4 cm over Root',1,true),line)
assert(count(w,'probe SBO_Kaya_Body: 4 of 13 slots')==1,'The probe line goes to the log')
-- No post-process instance, the flag unset, SBHair without an instance.
assert(line:find('post-process none (disabled nil), hair AnimBP none',1,true),line)
-- The classes of the body's post-process instance and of SBHair's anim instance, the flag the body holds.
local function instance(class_path)
    local i=obj('/Game/Maps/World.World:PersistentLevel.EVE.Mesh.Inst')
    function i:GetClass() return obj(class_path) end
    return i
end
w.eve.Mesh.PostProcessAnimInstance=instance('/Game/Art/Character/PC/CH_P_EVE_50/CH_P_EVE_50_AnimBP.CH_P_EVE_50_AnimBP_C')
w.eve.Mesh.bDisablePostProcessBlueprint=false
w.eve.SBHair.AnimScriptInstance=instance('/Game/DLC_1/Art/Character/PC/00_HR/EVE_HR_Nier_03/EVE_HR_Nier_03_AnimBP.EVE_HR_Nier_03_AnimBP_C')
ok,line=w.c.probe()
assert(ok and line:find('post-process CH_P_EVE_50_AnimBP_C (disabled false), hair AnimBP EVE_HR_Nier_03_AnimBP_C',1,true),line)
-- A read that fails gives '?'.
w.eve.Mesh.PostProcessAnimInstance=obj('/Game/Maps/World.World:PersistentLevel.EVE.Mesh.Gone')
function w.eve.Mesh.PostProcessAnimInstance:GetClass() error('gone') end
ok,line=w.c.probe()
assert(ok and line:find('post-process ? (disabled false)',1,true),line)
w.eve=nil
ok,line=w.c.probe()
assert(not ok and line=='no EVE in the world',line)

-- B2: SETTLE counts again for each new EVE, also when she shows the body path an earlier EVE showed.
real_timing=true
w=world()
w.c.put('tachy')
for k=1,2 do
    w.eve=nil
    tick(w)
    w.eve_new()
    tick(w,0.2)
    assert(w.eve.Mesh.sets==0,'Load '..k..': a new EVE 0.2 s after ClientRestart is not put on at once')
    tick(w,3.1)
    wears(w,TACHY)
end
-- Online (plan C S16): SB's own dress puts the character on again inside its call (characters/face.lua's hook).
w=world()
w.assets[SUIT_A]=obj(SUIT_A)
w.online=true
w.c.put('tachy')
w.eve=nil
tick(w)
w.eve_new()
tick(w,0.2)
assert(w.eve.Mesh.sets==0,'Online: a new EVE 0.2 s after ClientRestart waits for SB\'s event')
w.eve.Mesh.SkeletalMesh=w.assets[SUIT_A]
w.c.event()
wears(w,TACHY)
assert(count(w,"tachy on again at SB's dress of a new EVE")==1,'At SB\'s event she is on at once')
w.eve.Mesh.SkeletalMesh=w.assets[OWN] -- SB dresses that EVE again within GRACE.
w.c.event()
wears(w,TACHY)
ok=w.c.off()
assert(ok and w.eve.Mesh.SkeletalMesh==w.assets[OWN],'EVE\'s look is what SB dressed last: off gives it back')
-- A suit row (Raven in EVE's suits): SB's second dress within GRACE leaves her head on Mesh_Face. It is never read as
-- EVE's own face, so off gives EVE's back.
w=bunny_world()
w.online=true
w.c.put('raven_47')
w.eve=nil
tick(w)
w.eve_new()
tick(w,0.2)
w.c.event()
wears(w,BUNNY)
w.eve.Mesh.SkeletalMesh=w.assets[OWN]
w.c.event()
wears(w,BUNNY)
assert(w.file:match('^[^\t]*\t[^\t]*\t([^\t]*)')==FACE,'EVE\'s face in the file: '..w.file:sub(1,300))
w.c.off()
own_look(w)
-- Three loads in 9 s, SB dressing each new EVE twice: one re-put per SB event, no stop line, no realm look 0.
w=world()
w.assets[SUIT_A]=obj(SUIT_A)
w.online=true
w.c.put('tachy')
local start,looks=w.now,{}
for _=1,3 do
    w.eve=nil
    tick(w)
    looks[#looks+1]=w.c.worn()
    w.eve_new()
    tick(w,0.2)
    looks[#looks+1]=w.c.worn()
    for _,m in ipairs({SUIT_A,OWN}) do
        w.eve.Mesh.SkeletalMesh=w.assets[m]
        w.c.event()
        tick(w,0.5)
        looks[#looks+1]=w.c.worn()
    end
    tick(w,1.5)
end
assert(w.now-start<9,'Three loads within 9 s')
wears(w,TACHY)
assert(count(w,"tachy on again at SB's dress")==6 and count(w,'something outside')==0 and count(w,'aside')==0,
    'One re-put per SB event, no stop line, no aside')
for i,look in ipairs(looks) do assert(look=='tachy','Through the loads worn() stays Tachy (no realm look 0): '..i) end
-- After GRACE an SB dress is a menu equip: no re-put at the event, aside at the tick as before (B3).
tick(w,9)
w.eve.Mesh.SkeletalMesh=w.assets[SUIT_A]
w.c.event()
assert(w.eve.Mesh.SkeletalMesh==w.assets[SUIT_A] and count(w,"tachy on again at SB's dress")==6,'No re-put after GRACE')
tick(w)
assert(count(w,'aside: the game put CH_P_EVE_46_TypeB on EVE')==1,'The tick sets her aside as before')
-- Online: the camp chair and a cutscene that uses the player keep the character (D6); Coop's tick still sets her aside.
real_timing=false
w=world()
w.online=true
w.c.put('tachy')
w.status='theater=Interaction_Camp_Chair'
tick(w)
tick(w)
wears(w,TACHY)
assert(w.c.worn()=='tachy' and count(w,'aside for a cutscene')==0,'Online: Lily stays in the camp chair')
w.c.event()
assert(count(w,"on again at SB's dress")==0,'An SB event on the EVE she is on after GRACE: nothing')
w=world()
w.c.put('tachy')
w.status='theater=Interaction_Camp_Chair'
tick(w)
assert(count(w,'aside for a cutscene')==1,'Coop: the tick sets her aside as before (S19 changes Coop)')
w.c.event()
assert(count(w,"on again at SB's dress")==0,'Coop: event() does nothing')
print('characters_wear_test ok')
