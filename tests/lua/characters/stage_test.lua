-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- A roster row on SB's menu stage (characters/stage.lua) over a fake BP_Studio_GameMenu_C: each row puts its body,
-- face, hair and hidden parts on the stage EVE's components, a row's hair without the hair materials SB's dressing put
-- on EVE's fringe; EVE's entry and off give back exactly what the stage had;
-- an asset missing refuses with nothing changed; nothing reaches characters/size.lua; the rebuild hook registers once,
-- with one log line and no retry in the same map when it fails; the hook body does nothing with no row shown; after
-- SB rebuilt the stage EVE it keeps SB's new values and shows the row again, so off gives back the rebuilt look. The
-- menu show: Menu_Start, then Menu_Loop once Start is over, then never again on that stage while our entry stays (a row
-- swap neither); a new entry starts again with Menu_Start. The DLL's enter dresses an empty stage EVE (its
-- NotifyBP_SetupTarget keeps a row shown before it); EVE's entry gives the dressed look back and asks the dressing
-- again while entered. The DLL's answers: each mapped to its
-- line, missing to the notice, a leave answered wait asked again at each tick, close gives EVE back before the leave,
-- the show played each tick while our entry is on, the shown row's hair bodies held kinematic and reset at off, a first tick with the stage still entered leaves it, a missing
-- export logged once. The stage is found again by its name, not by a walk, while it holds that address; a gone stage
-- is walked for anew; two stages in the player's world refuse; one in another world is passed over. The hook works on
-- its context's stage only. A leave answered off while entered calls o.stuck once. Then the wiring: sbo character
-- stage, the hook's M.off_modules check.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
package.loaded.UEHelpers={GetPlayer=function() return nil end}
FName=function(x) return x end
-- characters/size.lua writes the shared skeleton: any read of it here fails the test.
local size_reads=0
package.loaded['characters.size']=setmetatable({},{__index=function(_,k) size_reads=size_reads+1; error('size.lua: '..k) end})
local Roster=require('characters.roster')
local MID_CLASS={}
local EVE_BODY='/Game/Art/Character/PC/CH_P_EVE_08/CH_P_EVE_08.CH_P_EVE_08'
local EVE_FACE='/Game/Art/Character/PC/CH_P_EVE_Head/CH_P_EVE_Face_Jali3.CH_P_EVE_Face_Jali3'
local EVE_HAIR='/Game/Art/Character/PC/CH_P_EVE_Hair/CH_P_EVE_Hair_Seperate_001-1.CH_P_EVE_Hair_Seperate_001-1'
local EVE_HAIR_MAT='/Game/Art/Character/PC/CH_P_EVE_Hair/MI_CH_P_EVE_Hair_01.MI_CH_P_EVE_Hair_01'
local EVE_TAIL='/Game/Art/Character/PC/CH_P_EVE_Hair/CH_P_EVE_Hair_PonyTail_2.CH_P_EVE_Hair_PonyTail_2'
local EVE_PHYSICS='/Game/Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09_Physics.CH_P_EVE_09_Physics'
local STUDIO_ANIM='/Game/Art/Character/PC/CH_P_EVE_01/Blueprints/CH_P_EVE_01_AnimBP_Studio.CH_P_EVE_01_AnimBP_Studio_C'
local SUIT_MAT='/Game/Art/Character/PC/CH_P_EVE_08/MI_CH_P_EVE_08_Suit.MI_CH_P_EVE_08_Suit'
local SKIN_MAT='/Game/Art/Character/PC/CH_P_EVE_08/MI_CH_P_EVE_08_Skin.MI_CH_P_EVE_08_Skin'
local SWORD='/Game/Art/Character/Weapon/Sword/CH_W_Sword_01/CH_W_Sword_01.CH_W_Sword_01'
local PARTS={'MeshBody','Mesh_Face_Jali','Mesh_Frindge','Mesh_Ponytail','Mesh_Acc1','Mesh_Acc2','Mesh_Weapon'}

local objects=1000000 -- The fakes' addresses (the stages' come from addresses below).
local function obj(path)
    objects=objects+1
    local o={path=path,alive=true,addr=objects}
    function o:GetAddress() return self.addr end
    o.type=function() return 'UObject' end
    function o:IsA(class) return class~=nil and self.class==class end
    function o:IsValid() return self.alive end
    function o:GetFullName() return 'Class '..self.path end
    function o:HasAnyInternalFlags() return self.loading==true end -- AsyncLoading, for characters/ahead.lua.
    function o:HasAnyFlags() return false end
    return o
end
local addresses=0
local function world()
    local w={log={},calls={},gone={},memory={},hooks={},still={}}
    StaticFindObject=function(path) return w.memory[path] end
    LoadAsset=function(path)
        if w.gone[path] then return nil end
        w.memory[path]=w.memory[path] or obj(path)
        if not w.gone[path..'_C'] then w.memory[path..'_C']=w.memory[path..'_C'] or obj(path..'_C') end
        return w.memory[path]
    end
    w.memory['/Script/Engine.MaterialInstanceDynamic']=MID_CLASS
    local function component(map,name)
        local c=obj(map..':PersistentLevel.BP_Studio_GameMenu_2.'..name)
        c.bHiddenInGame,c.OverrideMaterials=false,{}
        c.RelativeRotation,c.RelativeLocation={Pitch=0,Yaw=0,Roll=0},{X=0,Y=0,Z=0}
    -- Rendering (characters/fit.lua's look): a new component's engine defaults; the studio body's set by the pak.
    c.LightingChannels={bChannel0=true,bChannel1=false,bChannel2=false,bChannel3=false}
    c.CastShadow,c.bRenderCustomDepth,c.CustomDepthStencilValue=true,false,0
    function c:SetLightingChannels(a,b,d) -- Channels 0 to 2 only, as SB's.
        local l=self.LightingChannels
        l.bChannel0,l.bChannel1,l.bChannel2=a,b,d
        self.channel_sets=(self.channel_sets or 0)+1
    end
    function c:SetCastShadow(x) self.CastShadow=x end
    function c:SetRenderCustomDepth(x) self.bRenderCustomDepth=x end
    function c:SetCustomDepthStencilValue(x) self.CustomDepthStencilValue=x end
        local function did(what) w.calls[#w.calls+1]=name..':'..what end
        function c:SetSkeletalMesh(m,reset) assert(reset==true); did('mesh'); self.SkeletalMesh=m end
        function c:SetPhysicsAsset(p,reinit) assert(reinit==true); did('physics'); self.PhysicsAssetOverride=p end
        function c:SetHiddenInGame(h,children) assert(children==false); did('hidden'); self.bHiddenInGame=h end
        function c:SetAnimClass(cls) did('anim'); self.AnimClass=cls end
        function c:SetAllBodiesBelowSimulatePhysics(bone,on,me)
            w.still[#w.still+1]=name..':'..tostring(bone)..':'..tostring(on)..':'..tostring(me)
        end
        function c:ResetAllBodiesSimulatePhysics() w.still[#w.still+1]=name..':reset' end
        function c:K2_SetRelativeRotation(r,sweep,hit,teleport)
            assert(sweep==false and teleport==false); did('rotation')
            self.RelativeRotation={Pitch=r.Pitch,Yaw=r.Yaw,Roll=r.Roll}
        end
        function c:K2_SetRelativeLocation(l,sweep,hit,teleport)
            assert(sweep==false and teleport==false); did('location'); self.RelativeLocation={X=l.X,Y=l.Y,Z=l.Z}
        end
        -- GetMaterial (vtable +0x588): the override, else the mesh's Materials[i], else none. GetNumMaterials (+0x6f0):
        -- the mesh's material count, 0 with no mesh. w.reads counts both.
        function c:GetMaterial(i)
            w.reads=(w.reads or 0)+1
            local mesh=self.SkeletalMesh
            return self.OverrideMaterials[i+1] or mesh and mesh.Materials and mesh.Materials[i+1] or nil
        end
        function c:GetNumMaterials()
            w.reads=(w.reads or 0)+1
            local mesh=self.SkeletalMesh
            return mesh and #(mesh.Materials or {}) or 0
        end
        -- UE grows the TArray with empty slots up to i (UE 4.26 MeshComponent.cpp:48-52): never holes.
        function c:SetMaterial(i,m)
            did('material')
            for j=#self.OverrideMaterials+1,i do self.OverrideMaterials[j]=false end
            self.OverrideMaterials[i+1]=m or false
        end
        function c:CreateDynamicMaterialInstance(i,parent)
            did('material')
            local mid=obj(parent.path..'_MID'); mid.class=MID_CLASS; mid.Parent=parent
            mid.ScalarParameterValues,mid.VectorParameterValues,mid.TextureParameterValues={},{},{}
            function mid:SetVectorParameterValue(n,v)
                self.VectorParameterValues[#self.VectorParameterValues+1]={ParameterInfo={Name=n},ParameterValue=v}
            end
            function mid:SetScalarParameterValue(n,v)
                self.ScalarParameterValues[#self.ScalarParameterValues+1]={ParameterInfo={Name=n},ParameterValue=v}
            end
            function mid:SetTextureParameterValue() end
            for j=#self.OverrideMaterials+1,i do self.OverrideMaterials[j]=false end
            self.OverrideMaterials[i+1]=mid
            return mid
        end
        return c
    end
    -- A stage as the pak has it: EVE in CH_P_EVE_08 with CH_P_EVE_09's physics asset, the studio AnimBP, her suit's
    -- overrides on slots 0 (an asset) and 2 (a dynamic instance), the fringe at 90/180/90 with a dynamic instance of
    -- her hair material on slot 0 (SB's dressing makes one for each slot), the sword; no accessory.
    function w.make(map)
        local s=obj(map..':PersistentLevel.BP_Studio_GameMenu_2')
        addresses=addresses+1
        s.addr=addresses
        function s:GetAddress() return self.addr end
        function s:GetWorld() return self.world end
        w.memory[s.path]=s -- StaticFindObject finds it by its name while it lives.
        for _,n in ipairs(PARTS) do s[n]=component(map,n) end
        s.MeshBody.SkeletalMesh,s.MeshBody.PhysicsAssetOverride=LoadAsset(EVE_BODY),LoadAsset(EVE_PHYSICS)
        LoadAsset(STUDIO_ANIM:sub(1,-3))
        s.MeshBody.AnimClass=w.memory[STUDIO_ANIM]
        s.MeshBody.RelativeLocation,s.MeshBody.RelativeRotation={X=0,Y=0,Z=400},{Pitch=0,Yaw=180,Roll=0}
        s.MeshBody.OverrideMaterials[1]=LoadAsset(SUIT_MAT)
        local mid=s.MeshBody:CreateDynamicMaterialInstance(2,LoadAsset(SKIN_MAT))
        mid:SetScalarParameterValue('Wet',0.25)
        mid:SetVectorParameterValue('Tint',{R=1,G=0.5,B=0.25,A=1})
        s.Mesh_Face_Jali.SkeletalMesh=LoadAsset(EVE_FACE)
        s.Mesh_Frindge.SkeletalMesh=LoadAsset(EVE_HAIR)
        s.Mesh_Frindge.RelativeRotation={Pitch=90,Yaw=180,Roll=90}
        s.Mesh_Frindge:CreateDynamicMaterialInstance(0,LoadAsset(EVE_HAIR_MAT))
        s.Mesh_Ponytail.SkeletalMesh=LoadAsset(EVE_TAIL)
        s.Mesh_Weapon.SkeletalMesh=LoadAsset(SWORD)
        w.calls={}
        return s
    end
    w.studio=w.make('/Game/Maps/A/A_P.A_P')
    w.walks=0
    FindAllOf=function(name)
        assert(name=='BP_Studio_GameMenu_C')
        w.walks=w.walks+1
        return w.studios or {w.studio}
    end
    package.loaded['core.unreal']=nil
    package.loaded['characters.wear']=nil
    package.loaded['characters.fit']=nil
    package.loaded['characters.ahead']=nil
    package.loaded['characters.stage']=nil
    w.Stage=require('characters.stage')
    w.component=component -- For a component a test adds (characters/stage.lua's follower).
    w.st=w.Stage.new({log=function(m) w.log[#w.log+1]=m end,hook=function(path,cb)
        w.hooks[#w.hooks+1]=path
        if w.hook_fails then error(w.hook_fails) end
        w.cb=cb
    end,native=function(name) if w.native then return w.native(name) end return nil,'no dll' end,
    stuck=function() w.stuck=(w.stuck or 0)+1 end})
    return w
end
-- What a component shows, read field by field (dynamic instances by parent and values).
local function look(c)
    local mats={}
    for i,m in ipairs(c.OverrideMaterials) do
        if m and m.class==MID_CLASS then
            local v={}
            for _,x in ipairs(m.ScalarParameterValues) do v[#v+1]=x.ParameterInfo.Name..'='..x.ParameterValue end
            for _,x in ipairs(m.VectorParameterValues) do
                local p=x.ParameterValue
                v[#v+1]=x.ParameterInfo.Name..'='..p.R..','..p.G..','..p.B..','..p.A
            end
            mats[#mats+1]=(i-1)..'~'..m.Parent.path..'{'..table.concat(v,';')..'}'
        elseif m then mats[#mats+1]=(i-1)..'='..m.path end
    end
    local r,l=c.RelativeRotation,c.RelativeLocation
    return table.concat({c.SkeletalMesh and c.SkeletalMesh.path or '',c.AnimClass and c.AnimClass.path or '',
        c.PhysicsAssetOverride and c.PhysicsAssetOverride.path or '',table.concat(mats,'|'),
        r.Pitch..','..r.Yaw..','..r.Roll,l.X..','..l.Y..','..l.Z,tostring(c.bHiddenInGame)},' ')
end
local function looks(s)
    local out={}
    for _,n in ipairs(PARTS) do out[n]=look(s[n]) end
    return out
end
local function same_looks(a,b)
    for _,n in ipairs(PARTS) do assert(a[n]==b[n],n..': '..b[n]..' instead of '..a[n]) end
end
local function path(c) return c.SkeletalMesh and c.SkeletalMesh.path or nil end
-- The override slots that hold a material (a cleared slot stays in the array, empty).
local function held(c)
    local n=0
    for _,m in ipairs(c.OverrideMaterials) do if m then n=n+1 end end
    return n
end
local function touched(w,name)
    for _,c in ipairs(w.calls) do if c:find(name..':',1,true)==1 then return true end end
    return false
end

-- Each row: its parts on the stage EVE, the studio AnimBP kept, accessories and sword untouched; then EVE back.
for _,id in ipairs(Roster.list) do
    local row=Roster.get(id)
    local w=world()
    local s=w.studio
    local before=looks(s)
    local ok,line=w.st.show(id)
    assert(ok and line==row.name..' is on the menu stage. sbo character stage off gives EVE back.',id..': '..line)
    assert(path(s.MeshBody)==row.body,id..' body')
    assert(s.MeshBody.AnimClass.path==STUDIO_ANIM and not touched(w,'MeshBody:anim'),id..': the studio AnimBP stays')
    assert((s.MeshBody.PhysicsAssetOverride and s.MeshBody.PhysicsAssetOverride.path)==row.physics,
        id..": the row's physics asset, else none (the mesh's own)")
    local want={}
    for _,m in ipairs(row.materials or {}) do want[m.slot+1]=m.path end
    for i=1,math.max(#s.MeshBody.OverrideMaterials,#want) do
        local m=s.MeshBody.OverrideMaterials[i]
        assert((m and m.path or nil)==want[i],id..': body material slot '..(i-1))
    end
    assert(path(s.Mesh_Face_Jali)==(row.face or EVE_FACE),id..' face')
    assert(s.Mesh_Face_Jali.bHiddenInGame==(row.hide_face==true),id..' face hidden under hide_face')
    if row.hair then
        local h,f=row.hair,s.Mesh_Frindge
        assert(path(f)==h.mesh and f.AnimClass.path==h.anim and f.PhysicsAssetOverride==nil,id..' hair')
        assert(f.RelativeRotation.Pitch==h.rotation.Pitch and f.RelativeRotation.Yaw==h.rotation.Yaw
            and f.RelativeRotation.Roll==h.rotation.Roll and f.RelativeLocation.X==h.location.X
            and f.RelativeLocation.Y==h.location.Y and f.RelativeLocation.Z==h.location.Z,id..' hair rotation, location')
        assert(f.bHiddenInGame==false,id..' hair shown')
        assert(held(f)==0,id..": EVE's hair materials off the row's hair (its own materials show)")
    else
        assert(path(s.Mesh_Frindge)==EVE_HAIR and s.Mesh_Frindge.AnimClass==nil
            and s.Mesh_Frindge.RelativeRotation.Pitch==90,id..": EVE's fringe kept")
        assert(held(s.Mesh_Frindge)==1 and s.Mesh_Frindge.OverrideMaterials[1].Parent.path==EVE_HAIR_MAT,
            id..": EVE's fringe keeps her hair material")
        assert(s.Mesh_Frindge.bHiddenInGame==(row.hide_hair==true),id..' fringe hidden under hide_hair')
    end
    assert(path(s.Mesh_Ponytail)==EVE_TAIL and s.Mesh_Ponytail.bHiddenInGame==(row.hide_hair==true),id..' ponytail')
    for _,n in ipairs({'Mesh_Acc1','Mesh_Acc2'}) do
        assert(not touched(w,n),id..': '..n..' untouched')
    end
    assert(path(s.Mesh_Weapon)==SWORD and s.Mesh_Weapon.bHiddenInGame==true,id..": EVE's sword hairpin hidden")
    assert(#w.hooks==1 and w.hooks[1]==w.Stage.HOOK,id..': the hook once')
    ok,line=w.st.off()
    assert(ok and line=='EVE is on the menu stage.',line)
    same_looks(before,looks(s))
end

-- One row, then another, then EVE's entry: exactly what the stage had, the dynamic instance made again.
local w=world()
local s=w.studio
local before=looks(s)
assert(w.st.show('lily'))
assert(w.st.show('tachy'))
assert(path(s.Mesh_Frindge)==EVE_HAIR and s.Mesh_Frindge.AnimClass==nil and s.Mesh_Frindge.bHiddenInGame==true
    and s.Mesh_Frindge.RelativeRotation.Pitch==90,"Lily's hair off under Tachy: EVE's fringe back, hidden")
local ok,line=w.st.show('eve')
assert(ok and line=='EVE is on the menu stage.',line)
same_looks(before,looks(s))
ok,line=w.st.off()
assert(ok and line=='EVE is on the menu stage.',line)
same_looks(before,looks(s))
assert(#w.hooks==1,'One hook a Lua load')

-- A value SB wrote since the swap stays at off: a face SB put on is not ours.
w=world()
s=w.studio
assert(w.st.show('raven'))
s.Mesh_Face_Jali.SkeletalMesh=LoadAsset('/Game/Art/Character/PC/CH_P_EVE_Head/CH_P_EVE_Face_Jali4.CH_P_EVE_Face_Jali4')
assert(w.st.off())
assert(path(s.Mesh_Face_Jali):find('Jali4',1,true),'A face SB put on since stays')
assert(path(s.MeshBody)==EVE_BODY,"The body still showed the row's: EVE's back")

-- A missing asset: refused, the stage untouched, nothing kept.
w=world()
before=looks(w.studio)
w.gone[Roster.get('raven').physics]=true
ok,line=w.st.show('raven')
assert(not ok and line=='CH_M_NA_53_Physics is missing on this PC',line)
same_looks(before,looks(w.studio))
assert(#w.calls==0,'No call on the stage')
ok,line=w.st.off()
assert(ok and line=='EVE is on the menu stage.',line)
assert(#w.calls==0,'Nothing to give back')

-- No stage in this map (Ending_P, Epilogue_P), an unknown id.
w=world()
w.studios={}
ok,line=w.st.show('tachy')
assert(not ok and line=='no stage in this map',line)
assert(#w.hooks==0,'No hook without the class found')
ok,line=w.st.show('nobody')
assert(not ok and line=='no character nobody',line)

-- The hook body with no row shown: no call.
w=world()
w.st.rebuilt()
assert(#w.calls==0,'Nothing shown: the hook does nothing')
assert(w.st.show('kaya'))
assert(w.st.off())
w.calls={}
w.cb(w.studio)
assert(#w.calls==0,'Shown then off: the hook does nothing')

-- SB rebuilds the stage EVE while Lily shows (a new suit from the menu): its body, its overrides and a new fringe
-- mesh. Its mesh set leaves Lily's AnimBP on the fringe and the ponytail hidden. The hook keeps SB's values, shows
-- Lily again; off then gives back the rebuilt look with EVE's own fringe AnimBP (none) and ponytail shown.
w=world()
s=w.studio
assert(w.st.show('lily'))
local NEW_BODY='/Game/Art/Character/PC/CH_P_EVE_03/CH_P_EVE_03_Body.CH_P_EVE_03_Body'
local NEW_MAT='/Game/Art/Character/PC/CH_P_EVE_03/MI_CH_P_EVE_03.MI_CH_P_EVE_03'
local NEW_HAIR='/Game/Art/Character/PC/CH_P_EVE_Hair/CH_P_EVE_Hair_Seperate_002.CH_P_EVE_Hair_Seperate_002'
s.MeshBody.SkeletalMesh=LoadAsset(NEW_BODY)
s.MeshBody.OverrideMaterials={LoadAsset(NEW_MAT)}
s.MeshBody.PhysicsAssetOverride=LoadAsset(EVE_PHYSICS)
s.Mesh_Frindge.SkeletalMesh=LoadAsset(NEW_HAIR)
w.cb(w.make('/Game/Maps/B/B_P.B_P'))
assert(path(s.MeshBody)==NEW_BODY,"Another stage's rebuild: nothing on this one")
w.calls={}
w.cb(s)
assert(path(s.MeshBody)==Roster.get('lily').body and held(s.MeshBody)==0
    and s.MeshBody.PhysicsAssetOverride==nil,'Lily on again over the rebuild')
assert(path(s.Mesh_Frindge)==Roster.get('lily').hair.mesh,"Lily's hair on again")
assert(w.st.off())
assert(path(s.MeshBody)==NEW_BODY and s.MeshBody.OverrideMaterials[1].path==NEW_MAT
    and held(s.MeshBody)==1 and s.MeshBody.PhysicsAssetOverride.path==EVE_PHYSICS,'The rebuilt body back')
assert(path(s.Mesh_Frindge)==NEW_HAIR and s.Mesh_Frindge.AnimClass==nil
    and s.Mesh_Frindge.RelativeRotation.Pitch==90 and s.Mesh_Frindge.bHiddenInGame==false,
    "The rebuilt fringe with EVE's own AnimBP (none), rotation and shown state")
assert(s.Mesh_Ponytail.bHiddenInGame==false,'The ponytail shown again')

-- A new map: the old stage's values are dropped, never written on the new stage.
w=world()
assert(w.st.show('tachy'))
local second=w.make('/Game/Maps/B/B_P.B_P')
w.studio.alive=false -- The old map's stage went with its map.
w.studios={second}
before=looks(second)
assert(w.st.show('raven'))
assert(#w.hooks==1,'Hooked once: no new try on the new map')
assert(w.st.off())
same_looks(before,looks(second))

-- The hook fails: one log line, no retry on the same map's stage, a retry on another map's stage.
w=world()
w.hook_fails='no such function'
assert(w.st.show('tachy'))
assert(w.st.show('raven'))
assert(#w.hooks==1,'No retry in the same map')
local said=0
for _,l in ipairs(w.log) do if l:find('no rebuild hook',1,true) then said=said+1 end end
assert(said==1,'One log line')
w.studio.alive=false
w.studios={w.make('/Game/Maps/B/B_P.B_P')}
assert(w.st.show('kaya'))
assert(#w.hooks==2,'Another map: one more try')

assert(size_reads==0,'Nothing reached characters/size.lua')

-- The menu show: Menu_Start, then Menu_Loop once Start is over (IsPlayingShow false for both), then no call more.
-- s.playing is what the studio plays; s.played the PlayShow calls with their arguments.
local function shows(s)
    s.playing,s.played={},{}
    function s:IsPlayingShow(tag) return self.playing[tag]==true end
    function s:PlayShow(tag,param,same)
        self.played[#self.played+1]=tag..' blend='..tostring(param.bBlendCamera)..' same='..tostring(same)
        if self.refuse then return false end
        self.playing[tag]=true
        return true
    end
    return s
end
w=world()
s=shows(w.studio)
assert(w.st.pose())
assert(#s.played==1 and s.played[1]=='Menu_Start blend=false same=true',tostring(s.played[1]))
assert(w.st.pose())
assert(#s.played==1,'Menu_Start plays: no call')
s.playing={}
assert(w.st.pose())
assert(#s.played==2 and s.played[2]=='Menu_Loop blend=false same=true',tostring(s.played[2]))
assert(w.st.pose())
assert(#s.played==2,'Menu_Loop plays: no call')
-- One pass of Menu_Loop is over: the studio took it out of its playing map (IsPlayingShow false) while EVE's idle goes
-- on. A pose each second after that, and a row swap, play nothing: a new PlayShow would start the idle again.
s.playing={}
for _=1,5 do assert(w.st.pose()) end
assert(w.st.show('tachy') and w.st.pose())
assert(#s.played==2,'Menu_Loop started once: '..#s.played..' PlayShow calls')
-- A show already playing on the stage (SB's menu played it): no call at all, then none once it is over.
w=world()
s=shows(w.studio)
s.playing.Menu_Loop=true
assert(w.st.pose())
assert(#s.played==0,'Menu_Loop already plays: no call')
s.playing={}
assert(w.st.pose() and #s.played==0,'Menu_Loop seen: not started again')
-- PlayShow refused (no such show in the stage's data): one log line, no new try on that stage.
w=world()
s=shows(w.studio)
s.refuse=true
ok,line=w.st.pose()
assert(not ok and line=='the menu stage did not play Menu_Start',tostring(line))
assert(not w.st.pose())
assert(#s.played==1,'No new try on the same stage')
said=0
for _,l in ipairs(w.log) do if l:find('did not play',1,true) then said=said+1 end end
assert(said==1,'One log line')
-- A new stage (another map) starts again with Menu_Start; no stage, no call.
local other=shows(w.make('/Game/Maps/B/B_P.B_P'))
w.studio.alive=false
w.studios={other}
assert(w.st.pose())
assert(#other.played==1 and other.played[1]=='Menu_Start blend=false same=true','A new stage: Menu_Start')
other.alive=false
w.studios={}
ok,line=w.st.pose()
assert(not ok and line=='no stage in this map',tostring(line))
-- Tachy's hair bodies (under Bip001-Head) go kinematic at each show, right before and after each show start, then at
-- each tick for Stage.HOLD s after the last of them; off resets them.
w=world()
s=shows(w.studio)
local clock,now=os.clock,0
os.clock=function() return now end
local STILL='MeshBody:Bip001-Head:false:true'
assert(w.st.show('tachy'))
assert(#w.still==1 and w.still[1]==STILL,tostring(w.still[1]))
assert(w.st.pose())
assert(#w.still==3 and w.still[2]==STILL and w.still[3]==STILL,'Stilled before and after Menu_Start')
now=1.9; w.st.tick()
assert(#w.still==4,'Stilled again at a tick inside the hold')
now=1.95; w.st.tick()
assert(#w.still==5,'A re-apply keeps the deadline')
now=2.1; w.st.tick(); now=3; w.st.tick()
assert(#w.still==5,'Nothing once the hold is over')
assert(w.st.show('tachy'))
assert(w.st.off())
assert(w.still[#w.still]=='MeshBody:reset','Off gives each body its physics asset setting back')
local n=#w.still
now=3.5; w.st.tick()
assert(#w.still==n,'After off: no row, nothing stilled')
os.clock=clock
-- EVE's own look on the stage: a show start leaves her physics alone.
w=world()
s=shows(w.studio)
assert(w.st.pose() and #w.still==0,'No row shown: nothing stilled')

-- The DLL's answers. dll.answer[which] is the result count each export gives (characters/stage.h Answer: 1 on,
-- 2 entering, 3 busy, 4 missing, 5 off, 6 leaving, 7 wait, 8 idle); dll.calls lists the calls in order.
local function dll(w)
    local d={answer={enter=2,leave=6,state=8},calls={}}
    w.native=function(name)
        local which=name:match('^sbo_stage_(%a+)$')
        if not which or d.missing then return nil,'not exported' end
        return function(...)
            assert(select('#',...)==8,name..': 8 arguments, the most it hands back')
            d.calls[#d.calls+1]=which
            return table.unpack({...},1,d.answer[which])
        end
    end
    return d
end
w=world()
local d=dll(w)
for n,want in pairs({[3]='the menu stage is busy: SB is entering or leaving it, try again',
    [4]='no menu stage in this map: it waits for the next map',
    [5]='the native part refused the menu stage (not the pinned game build, sbo off, or after its fault)'}) do
    d.answer.enter=n
    ok,line=w.st.enter()
    assert(not ok and line==want,tostring(line))
end
assert(w.Stage.MISSING=='no menu stage in this map: it waits for the next map')
d.answer.enter=1
ok,line=w.st.enter()
assert(ok and line=='The menu stage is on. sbo character stage off closes it.',line)
-- A leave answered wait: asked again at each tick until the DLL answers leaving.
d.answer.leave,d.answer.state=7,1
ok,line=w.st.leave()
assert(ok and line=='The menu stage closes once its view switch is done.',line)
d.calls={}
w.st.tick() -- The first tick: state on, a leave (wait) from the start check, then nothing more this tick.
assert(table.concat(d.calls,',')=='state,leave',table.concat(d.calls,','))
d.calls={}
w.st.tick()
assert(table.concat(d.calls,',')=='leave','wait: asked again')
d.answer.leave=6
w.st.tick()
d.calls={}
w.st.tick()
assert(#d.calls==0,'Left: no call while nothing is entered')
-- Our entry on: the show at each tick while the DLL answers on; nothing while entering; it stops once idle.
w=world()
d=dll(w)
s=shows(w.studio)
w.st.tick() -- The first tick: state idle, no leave.
assert(table.concat(d.calls,',')=='state','Idle at the first tick: no leave')
d.answer.enter=2
assert(w.st.enter())
d.answer.state=2
w.st.tick()
assert(#s.played==0,'Entering: no show yet')
d.answer.state=1
w.st.tick()
assert(#s.played==1 and s.played[1]=='Menu_Start blend=false same=true','On: Menu_Start')
d.answer.state=8
w.st.tick()
d.calls={}
w.st.tick()
assert(#d.calls==0 and #s.played==1,'Idle: our entry is over')
-- A new entry on the same stage: Menu_Start, then Menu_Loop once, again.
s.playing={}
assert(w.st.enter())
d.answer.state=1
w.st.tick()
s.playing={}
w.st.tick()
s.playing={}
w.st.tick(); w.st.tick()
assert(#s.played==3 and s.played[2]=='Menu_Start blend=false same=true'
    and s.played[3]=='Menu_Loop blend=false same=true','A new entry: '..table.concat(s.played,', '))
-- An ask of the entry while it is on: the show is not started again.
assert(w.st.enter())
s.playing={}
w.st.tick()
assert(#s.played==3,'The same entry asked again: no new show')
-- A Lua reload with the stage entered (entering too): the first tick leaves it.
w=world()
d=dll(w)
d.answer.state=2
w.st.tick()
assert(table.concat(d.calls,',')=='state,leave','Entering at the first tick: leave')
assert(w.log[#w.log]=='stage: left' and w.log[#w.log-1]=='stage: still entered from an earlier Lua load (entering): leaving it')
-- close: EVE's look back on the stage, then the leave.
w=world()
d=dll(w)
s=w.studio
local leave_saw
w.native=function(name)
    if name~='sbo_stage_leave' then return nil,'not exported' end
    return function() leave_saw=path(s.MeshBody); return 1,2,3,4,5,6 end
end
assert(w.st.show('kaya'))
ok,line=w.st.close()
assert(ok and line=='EVE is on the menu stage. The menu stage closes.',line)
assert(leave_saw==EVE_BODY,'EVE back before the leave')
-- The DLL's enter on a stage whose EVE SB has not dressed (entered from the DLL, not through SB's menu: her body,
-- face, fringe and ponytail empty). Its dressing (FUN_141cab890, faked: her suit, face and hair, then SB's
-- NotifyBP_SetupTarget) runs inside sbo_stage_enter. The creator shows its first row before the enter: the row stays
-- over the dressing, EVE's entry gives the dressed look back, never the empty one, and asks the dressing again.
w=world()
s=w.studio
for _,n in ipairs({'MeshBody','Mesh_Face_Jali','Mesh_Frindge','Mesh_Ponytail'}) do
    s[n].SkeletalMesh,s[n].PhysicsAssetOverride,s[n].OverrideMaterials=nil,nil,{}
end
local dressed=0
local function dress()
    dressed=dressed+1
    s.MeshBody.SkeletalMesh,s.MeshBody.PhysicsAssetOverride=LoadAsset(EVE_BODY),LoadAsset(EVE_PHYSICS)
    s.Mesh_Face_Jali.SkeletalMesh=LoadAsset(EVE_FACE)
    s.Mesh_Frindge.SkeletalMesh=LoadAsset(EVE_HAIR)
    s.Mesh_Frindge.OverrideMaterials={}
    s.Mesh_Frindge:CreateDynamicMaterialInstance(0,LoadAsset(EVE_HAIR_MAT))
    s.Mesh_Ponytail.SkeletalMesh=LoadAsset(EVE_TAIL)
    if w.cb then w.cb(s) end
end
local asked={}
w.native=function(name)
    local which=name:match('^sbo_stage_(%a+)$')
    return function()
        asked[#asked+1]=which
        if which=='enter' then dress(); return 1,2 end
        if which=='dress' then dress(); return 1 end
        if which=='leave' then return 1,2,3,4,5,6 end
        return 1,2,3,4,5,6,7,8
    end
end
assert(w.st.show('lily'),'The creator shows its first row before the enter')
assert(path(s.MeshBody)==Roster.get('lily').body)
assert(w.st.enter() and dressed==1)
assert(path(s.MeshBody)==Roster.get('lily').body,'Lily stays over the dressing')
assert(held(s.Mesh_Frindge)==0,"The dressing's hair materials off Lily's hair")
assert(w.st.show('kaya'))
ok,line=w.st.show('eve')
assert(ok and line=='EVE is on the menu stage.',line)
assert(path(s.MeshBody)==EVE_BODY and path(s.Mesh_Frindge)==EVE_HAIR and path(s.Mesh_Ponytail)==EVE_TAIL
    and path(s.Mesh_Face_Jali)==EVE_FACE,'EVE dressed, not empty')
assert(s.Mesh_Frindge.OverrideMaterials[1].Parent.path==EVE_HAIR_MAT,"EVE's hair material back on her fringe")
assert(dressed==2 and asked[#asked]=='dress','EVE: the dressing asked again')
assert(w.st.show('tachy'))
ok,line=w.st.close()
assert(ok and path(s.MeshBody)==EVE_BODY and asked[#asked]=='leave','close: the dressed EVE back, then the leave')
-- Not entered: EVE's entry asks no dressing.
w=world()
asked={}
w.native=function(name) return function() asked[#asked+1]=name; return 1 end end
assert(w.st.show('eve') and #asked==0,'Not entered: no call')
-- A missing export: logged once, the call refused.
w=world()
d=dll(w)
d.missing=true
assert(not w.st.enter())
ok,line=w.st.enter()
assert(not ok and line=='the native part has no sbo_stage_enter',line)
said=0
for _,l in ipairs(w.log) do if l:find('has no sbo_stage_enter',1,true) then said=said+1 end end
assert(said==1,'One log line')

-- The lookup: one walk, then the stage by its name while it holds that address. Our entry's show at each tick walks no
-- more. A gone stage is walked for anew.
w=world()
s=shows(w.studio)
assert(w.st.show('kaya'))
assert(w.st.pose() and w.st.pose() and w.st.show('tachy'))
assert(w.walks==1,w.walks..' walks')
assert(w.st.off() and path(s.MeshBody)==EVE_BODY and w.walks==1,'off finds the stage by its name')
s.alive=false
local fresh=shows(w.make('/Game/Maps/B/B_P.B_P'))
w.studios={fresh}
assert(w.st.pose() and w.walks==2 and #fresh.played==1,'The stage gone: one new walk')
-- Off once the kept stage went: nothing is written on another.
assert(w.st.show('raven'))
fresh.alive=false
w.studios={shows(w.make('/Game/Maps/C/C_P.C_P'))}
w.calls={}
assert(w.st.off() and #w.calls==0,'The kept stage gone: nothing given back elsewhere')
-- Two stages in the player's world: refused, nothing written. A stage in another world is passed over.
w=world()
local here_world,old_world={},{}
local player={GetWorld=function() return here_world end}
local GetPlayer=package.loaded.UEHelpers.GetPlayer
package.loaded.UEHelpers.GetPlayer=function() return player end
function here_world:GetAddress() return 100 end
function old_world:GetAddress() return 200 end
local one,two=w.studio,w.make('/Game/Maps/A/A_P.A_P_2')
one.world,two.world=here_world,here_world
w.studios={one,two}
before=looks(one)
ok,line=w.st.show('kaya')
assert(not ok and line==w.Stage.TWO,tostring(line))
same_looks(before,looks(one))
ok,line=w.st.pose()
assert(not ok and line=='two menu stages in this map: it waits for one',tostring(line))
two.world=old_world -- The old map's stage, not collected yet.
assert(w.st.show('kaya') and path(one.MeshBody)==Roster.get('kaya').body and path(two.MeshBody)==EVE_BODY)
package.loaded.UEHelpers.GetPlayer=GetPlayer
-- A leave answered off while our entry is on (the DLL's fault latch): o.stuck once. Off while not entered: nothing.
w=world()
d=dll(w)
d.answer.enter,d.answer.leave=1,5
assert(w.st.enter())
assert(not w.st.leave() and w.stuck==1)
assert(not w.st.leave() and w.stuck==1,'Not entered any more: said once')
w=world()
d=dll(w)
d.answer.enter,d.answer.state=1,5
w.st.tick()
assert(w.st.enter())
w.st.tick()
assert(w.stuck==1,'The tick finds the stage off while entered')
w.st.tick()
assert(w.stuck==1,'Once')

-- The wiring: sbo character stage <id>|eve|off reaches the stage; the hook checks M.off_modules first.
w=world()
s=w.studio
local hooked={}
RegisterHook=function(p,cb) hooked[#hooked+1]={p,cb} end
local shown={}
local M={off_modules={},print=function() end,tell=function(build) shown[#shown+1]=build(require('ui.text').en) end}
local wired=require('characters.wiring').new(M)
ok,line=wired.character('stage','lily')
assert(ok and line=='Lily is on the menu stage. sbo character stage off gives EVE back.',line)
assert(#hooked==1 and hooked[1][1]=='/Game/GameDesign/Level/Studio/BP_Studio_GameMenu.BP_Studio_GameMenu_C:NotifyBP_SetupTarget')
s.MeshBody.SkeletalMesh=LoadAsset(EVE_BODY)
M.off_modules.characters=true
hooked[1][2](s)
assert(path(s.MeshBody)==EVE_BODY,'characters off: the hook does nothing')
M.off_modules.characters=nil
hooked[1][2](s)
assert(path(s.MeshBody)==Roster.get('lily').body,'characters on: Lily shown again')
-- The hooks hand the event's arguments on (the fit probe's lines), never while characters is off.
local printed={}
M.print=function(m) printed[#printed+1]=m end
assert(wired.character('probe','fit'))
local fired=hooked[#hooked][2]
M.off_modules.characters=true
fired(s,'EVE',1)
local n_printed=#printed
assert(not printed[n_printed]:find('on Class',1,true),'characters off: no line')
M.off_modules.characters=nil
fired(s,'EVE',1)
assert(printed[#printed]:find(': EVE, 1',1,true),tostring(printed[#printed]))
ok,line=wired.character('stage','nobody')
assert(not ok and line=='no character nobody',line)
ok,line=wired.character('stage')
assert(not ok and line=='Use: sbo character stage <name>|eve|on|off',line)
ok,line=wired.character('stage','off')
assert(ok and line=='EVE is on the menu stage.',line)
assert(path(s.MeshBody)==EVE_BODY,'EVE back')
assert(wired.character('stage','tachy'))
ok,line=wired.character('stage','eve')
assert(ok and line=='EVE is on the menu stage.' and path(s.MeshBody)==EVE_BODY,line)
assert(size_reads==0,'Nothing reached characters/size.lua through the wiring')
-- Real size on the stage (core/skeleton_size.lua over tests/lua/core/skeleton_fake.lua): a row with resize=true holds
-- the claim characters.stage while it shows; a row without resize, EVE's entry, close and a stage gone with its map
-- drop it. The worn row's claim (characters) is another claimant: the bytes stay on while it holds one.
local Skel=require('core.skeleton_size')
local fake=dofile('tests/lua/core/skeleton_fake.lua')
local f=fake()
local bones_table=Skel.BONES
Skel.BONES=f.table
local unscaled=f.modes()
local function scaled()
    for i,b in ipairs(f.bones) do
        if f.picked[i-1] and b.mode~=2 then return false end
        if not f.picked[i-1] and b.mode~=unscaled[i] then return false end
    end
    return true
end
local function as_before()
    for i,b in ipairs(f.bones) do if b.mode~=unscaled[i] then return false end end
    return true
end
local function claims() return table.concat(Skel.claims(),',') end
w=world()
for _,id in ipairs({'roxanne','kaya','raven','tachy'}) do LoadAsset(Roster.get(id).body).Skeleton=f.skeleton end
assert(w.Stage.WHO=='characters.stage')
-- Raven worn (no resize: nothing claims), then the stage shows Raven, Roxanne, Tachy.
assert(w.st.show('raven') and claims()=='' and as_before(),'Raven: no claim')
assert(w.st.show('roxanne') and claims()=='characters.stage' and scaled(),'Roxanne at her size: '..claims())
assert(w.st.show('kaya') and claims()=='characters.stage' and scaled(),'Kaya: the claim held')
assert(w.st.show('tachy') and claims()=='' and as_before(),'Tachy: released')
assert(w.st.show('roxanne') and scaled())
assert(w.st.show('eve') and claims()=='' and as_before(),"EVE's entry: released")
assert(w.st.show('roxanne') and scaled())
w.st.close() -- No DLL here: the leave refuses after off.
assert(claims()=='' and as_before(),'Close: released')
-- Kaya worn (the wear's claim) while the stage shows Roxanne: the close keeps the bytes for the worn row.
assert(Skel.claim('characters',f.body))
assert(w.st.show('roxanne') and claims()=='characters,characters.stage' and scaled())
assert(w.st.show('tachy') and claims()=='characters' and scaled(),'Tachy on the stage: the worn claim stays')
assert(w.st.show('roxanne'))
w.st.close()
assert(claims()=='characters' and scaled(),'Close: the worn claim stays')
assert(Skel.release('characters') and claims()=='' and as_before())
-- The stage goes with its map while Roxanne shows: off drops the claim.
assert(w.st.show('roxanne') and scaled())
w.studio.alive=false
assert(w.st.off() and claims()=='' and as_before(),'The stage gone: released')
-- A body the claim refuses (not on EVE's skeleton): shown at EVE's scaling, the refusal logged, nothing held.
w=world()
local other=fake('/Game/Art/Character/NPC/CH_NPC_Kaya/CH_NPC_Kaya_Skeleton.CH_NPC_Kaya_Skeleton')
LoadAsset(Roster.get('roxanne').body).Skeleton=other.skeleton
assert(w.st.show('roxanne') and claims()=='' and as_before())
local refused=false
local why="roxanne: real size not on: the body is not on EVE's skeleton"
for _,l in ipairs(w.log) do refused=refused or l:find(why,1,true)~=nil end
assert(refused,'The refusal is logged')
-- state(): the DLL's state word.
w=world()
d=dll(w)
d.answer.state=1
assert(w.st.state()=='on' and d.calls[#d.calls]=='state')

-- SB's own Esc menu follows the row worn on the pawn (seen in game on 2026-12-07: EVE showed under Lily). The keep is
-- asked for the studio's class; the tick registers the rebuild hook once the keep holds it; each rebuild then puts the
-- worn row on, or EVE back when none is worn; our entry's row is left alone.
local FT,FK=require('characters.roster').get('tachy'),require('characters.roster').get('kaya')
local function follower(w)
    w.worn,w.serves,w.wanted=nil,false,{}
    w.hooks={}
    return w.Stage.new({log=function(m) w.log[#w.log+1]=m end,hook=function(path,cb)
        w.hooks[#w.hooks+1]=path
        if w.hook_fails then error(w.hook_fails,0) end
        if path==w.Stage.HOOK then w.cb=cb else w.dress=cb end -- The rebuild hook, else the dress hook.
    end,native=function(name) if w.native then return w.native(name) end return nil,'no dll' end,
    worn=function() return w.worn end,menu=function() return w.menu~=false end,
    cut=function(suit,id) if w.cut then return w.cut(suit,id) end end,coop=function() return w.coop end,
    keep={want=function(list) for _,x in ipairs(list) do w.wanted[#w.wanted+1]=x end end,
        serves=function(x) return w.serves and x==w.Stage.STUDIO end}})
end
w=world()
local f=follower(w)
assert(w.Stage.STUDIO=='/Game/GameDesign/Level/Studio/BP_Studio_GameMenu.BP_Studio_GameMenu_C',w.Stage.STUDIO)
assert(#w.wanted==1 and w.wanted[1]==w.Stage.STUDIO,'The keep is asked for the studio class')
f.tick()
assert(#w.hooks==0,'No hook before the keep holds the class')
w.serves=true
f.tick()
f.tick()
assert(w.Stage.APPLY==w.Stage.STUDIO..':ApplyMeshInfo',tostring(w.Stage.APPLY))
assert(#w.hooks==2 and w.hooks[1]==w.Stage.HOOK and w.hooks[2]==w.Stage.APPLY,
    'The rebuild and dress hooks registered once the keep holds the class, once')
assert(table.concat(w.log,'|'):find('|stage: rebuild hook on (the keep holds the studio)|'
    ..'stage: dress hook on (the keep holds the studio)',1,true),table.concat(w.log,'|'))
w.worn='tachy'
w.cb(w.studio)
s=shows(w.studio)
assert(path(s.MeshBody)==FT.body,'SB rebuilt the stage: the worn row goes on')
w.cb(w.studio)
assert(path(s.MeshBody)==FT.body,'The next rebuild keeps it')
w.worn=nil -- sbo character off, or the row aside for a body the game put on.
w.cb(w.studio)
assert(path(s.MeshBody)~=FT.body,'No row worn: EVE back at the next rebuild')
-- A new map's stage (another address) while the last one showed the worn row: the row goes on the new stage too.
w=world()
f=follower(w)
w.serves=true
f.tick()
w.worn='tachy'
w.cb(w.studio)
w.studio.alive=false -- The last map's stage went with its map.
w.studio=w.make('/Game/Maps/B/B_P.B_P')
w.studios={w.studio}
w.cb(w.studio)
s=shows(w.studio)
assert(path(s.MeshBody)==FT.body,"The new map's stage shows the worn row")
-- Our entry (the Online flow, the creator) is on: its row stays, the worn one is not followed.
w=world()
f=follower(w)
local dd=dll(w)
dd.answer.enter=1
assert(f.enter())
assert(f.show('kaya'))
w.worn='tachy'
assert(#w.hooks==2 and w.hooks[2]==w.Stage.APPLY,'The show registered the rebuild and dress hooks')
w.cb(w.studio)
s=shows(w.studio)
assert(path(s.MeshBody)==FK.body,"Our entry's row stays over the worn one")
-- A class hook that fails is tried once a Lua load, logged once; a show later tries it on the stage it finds, once
-- a map. Each hook goes by its own: one on is not tried again.
w=world()
f=follower(w)
w.serves,w.hook_fails=true,'no function yet'
f.tick()
f.tick()
assert(#w.hooks==2,'One try of each from the class: '..#w.hooks)
local said={}
for _,l in ipairs(w.log) do said[l]=(said[l] or 0)+1 end
assert(said['stage: no rebuild hook yet: no function yet']==1 and said['stage: no dress hook yet: no function yet']==1,
    'Logged once each')
assert(f.show('kaya'))
assert(f.show('kaya'))
said={}
for _,l in ipairs(w.log) do said[l]=(said[l] or 0)+1 end
assert(#w.hooks==4 and said['stage: no rebuild hook in this map: no function yet']==1
    and said['stage: no dress hook in this map: no function yet']==1,'The show tries both again, once a map')
w.hook_fails=nil
w.studio.alive=false
w.studio=w.make('/Game/Maps/B/B_P.B_P')
w.studios={w.studio}
assert(f.show('kaya'))
assert(#w.hooks==6 and w.hooks[5]==w.Stage.HOOK and w.hooks[6]==w.Stage.APPLY,'Another map: both on')
assert(f.show('tachy'))
assert(#w.hooks==6,'Both on: no more try')
-- No worn option (no Steam link): the keep is not asked, no hook from the tick.
w=world()
assert(#w.hooks==0)
w.st.tick()
assert(#w.hooks==0 and w.walks==0,'No worn option: no class hook, no walk for a follower left')

-- Fit mode (her choice, 2026-12-07): under SB's own menu the worn row keeps her own outfit; an EVE suit SB previews
-- goes on a follower of ours that takes the row body's pose. The studio gets AddComponentByClass and
-- GetComponentsByTag; each component an address and the follower calls.
local SKEL='/Script/Engine.SkeletalMeshComponent'
local FS=Roster.get('scarlet') -- One material of her own.
local function addable(w,s)
    w.memory[SKEL]=w.memory[SKEL] or obj(SKEL)
    s.added=s.added or {}
    local n=0
    local function extra(c)
        n=n+1
        local addr=s.addr*1000+n
        c.ComponentTags=c.ComponentTags or {}
        function c:GetAddress() return addr end
        function c:K2_AttachToComponent(to,socket,a,b,cc,weld) self.parent=to end
        function c:GetAttachParent() return self.parent end
        function c:SetMasterPoseComponent(leader,force) assert(force==true); self.leader=leader end
        function c:SetCollisionEnabled(x) self.collision=x end
        function c:GetCollisionEnabled() return self.collision end
        function c:GetNumLODs() return 1 end
        function c:ShowAllMaterialSections() end
        function c:ComponentHasTag(t) for _,x in ipairs(self.ComponentTags) do if x==t then return true end end end
        function c:K2_DestroyComponent() self.alive=false end
        return c
    end
    for _,name in ipairs(PARTS) do extra(s[name]) end
    function s:AddComponentByClass(cls,manual,tr,deferred)
        assert(cls==w.memory[SKEL] and manual==true and deferred==false)
        if w.no_follower then return nil end
        local c=extra(w.component(self.path:match('^[^:]+'),'SBOFit_'..(#self.added+1)))
        if w.untagged then setmetatable(c.ComponentTags,{__newindex=function() end}) end
        self.added[#self.added+1]=c
        return c
    end
    function s:GetComponentsByTag(cls,tag)
        assert(cls==w.memory[SKEL])
        local out={}
        for _,c in ipairs(self.added) do if c.alive and c:ComponentHasTag(tag) then out[#out+1]=c end end
        return out
    end
    return s
end
local function fit_world()
    local w=world()
    w.Stage.READ=0 -- Each frame reads.
    local f=follower(w)
    w.serves=true
    f.tick()
    addable(w,w.studio)
    shows(w.studio)
    w.studio.MeshBody.VisibilityBasedAnimTickOption=3
    return w,f,w.studio
end
local function logged(w,line)
    for _,l in ipairs(w.log) do if l==line then return true end end
    return false
end
local function times(w,line)
    local n=0
    for _,l in ipairs(w.log) do if l==line then n=n+1 end end
    return n
end
local SUIT_MID=obj('/Game/Art/Character/PC/CH_P_EVE_03/MI_CH_P_EVE_03.MI_CH_P_EVE_03_MID')
-- SB previews a suit: its mesh, its physics asset and a material object of its own on MeshBody.
local function preview(s,mesh,m)
    s.MeshBody.SkeletalMesh=LoadAsset(mesh)
    s.MeshBody.PhysicsAssetOverride=LoadAsset(EVE_PHYSICS)
    s.MeshBody.OverrideMaterials={}
    s.MeshBody:SetMaterial(0,m or SUIT_MID)
end

-- The rebuild under SB's own menu: fit mode on. The follower shows the row's own outfit (her body, her material),
-- follows MeshBody and is the closet's body; MeshBody keeps her body, hidden, option 0, no override.
local w,f,s=fit_world()
local before=looks(s)
w.worn='scarlet'
w.cb(s)
local c=s.added[1]
assert(#s.added==1 and c.parent==s.MeshBody and c.leader==s.MeshBody and c.ComponentTags[1]=='SBOFit','A follower')
assert(c.collision==0,'No collision')
assert(path(c)==FS.body and c.OverrideMaterials[FS.materials[1].slot+1].path==FS.materials[1].path
    and c.bHiddenInGame==false,"The row's own outfit on it")
assert(path(s.MeshBody)==FS.body and s.MeshBody.bHiddenInGame==true and s.MeshBody.VisibilityBasedAnimTickOption==0
    and held(s.MeshBody)==0,"MeshBody: the row's body, hidden, pose refreshed, no override")
-- The studio body's lighting (a pak value) reaches the follower: its four channels (the fourth one written on the
-- field, SetLightingChannels has three), shadow and depth. Black on 000 and 110, the world's colours on 111 (2026-12-08).
s.MeshBody.LightingChannels,s.MeshBody.bRenderCustomDepth,s.MeshBody.CustomDepthStencilValue=
    {bChannel0=true,bChannel1=true,bChannel2=false,bChannel3=true},true,4
w.cb(w.studio)
local lc=c.LightingChannels
assert(lc.bChannel0==true and lc.bChannel1==true and lc.bChannel2==false and lc.bChannel3==true
    and c.bRenderCustomDepth==true and c.CustomDepthStencilValue==4,"The follower on the body's four channels")
assert(logged(w,"stage: fit mode on for scarlet, her own suit CH_P_EVE_08, lit as her body: channels 1101 (the body's),"
    ..' shadow 1, custom depth 1 stencil 4'),w.log[#w.log])
assert(f.body(s)==c,"The closet's body is the follower")
local other=addable(w,w.make('/Game/Maps/B/B_P.B_P'))
assert(f.body(other)==nil and f.body(nil)==nil,'Another stage: none')
-- A read once a Stage.READ s: none sooner.
w.Stage.READ=1000
f.frame()
preview(s,NEW_BODY)
f.frame()
assert(path(s.MeshBody)==NEW_BODY,'No read before Stage.READ s')
w.Stage.READ=0
-- SB previews a suit: it goes on the follower with SB's material object; MeshBody gets the row's body back with her
-- physics asset (none) and no override. The row's hair bodies are stilled again (SB's physics asset went).
local seen_before,still_before=#w.log,#w.still
f.frame()
assert(path(c)==NEW_BODY and c.OverrideMaterials[1]==SUIT_MID and c.bHiddenInGame==false,"The suit with SB's object")
assert(path(s.MeshBody)==FS.body and s.MeshBody.PhysicsAssetOverride==nil and held(s.MeshBody)==0
    and s.MeshBody.bHiddenInGame==true,"MeshBody: the row's body again")
assert(w.log[#w.log]:match('^stage: CH_P_EVE_03_Body fitted on scarlet %(move %d+ ms; read by the poll%)$')
    and #w.log==seen_before+1,'One line a move: '..w.log[#w.log])
assert(#w.still==still_before+1 and w.still[#w.still]=='MeshBody:Bip001-Head:false:true','Her hair stilled again')
f.frame()
assert(#w.log==seen_before+1,'Nothing while the cursor rests')
-- A tick before the frame's read moves SB's suit with its own object first.
preview(s,NEW_HAIR)
f.tick()
assert(path(c)==NEW_HAIR and c.OverrideMaterials[1]==SUIT_MID,'The tick moves the suit first')
preview(s,NEW_BODY)
f.frame()
-- SB's colour on the previewed suit (FUN_1422aa380: slots painted, no mesh write): copied at the tick, cleared on
-- MeshBody. A tick with no colour says nothing.
local PAINT=obj('/Game/Art/Character/PC/CH_P_EVE_03/MI_CH_P_EVE_03_Red.MI_CH_P_EVE_03_Red')
f.tick()
f.tick()
assert(times(w,"stage: SB's colour on CH_P_EVE_03_Body copied to scarlet")==0,'No colour: no line')
s.MeshBody:SetMaterial(1,PAINT)
f.tick()
assert(c.OverrideMaterials[1]==SUIT_MID and c.OverrideMaterials[2]==PAINT,'The colour on the follower')
assert(held(s.MeshBody)==0,'And off MeshBody')
assert(times(w,"stage: SB's colour on CH_P_EVE_03_Body copied to scarlet")==1)
-- Something shows MeshBody: hidden again, said once.
s.MeshBody.bHiddenInGame=false
f.tick()
s.MeshBody.bHiddenInGame=false
f.tick()
assert(s.MeshBody.bHiddenInGame==true and times(w,'stage: MeshBody was shown by something else: hidden again')==1,
    'Hidden again, said once')
-- SB's write while something showed MeshBody: the move hides it again at once.
preview(s,NEW_HAIR)
s.MeshBody.bHiddenInGame=false
f.frame()
assert(s.MeshBody.bHiddenInGame==true,'Hidden again by the move')
preview(s,NEW_BODY)
f.frame()
-- MeshBody with no mesh: nothing to move, nothing said.
local n_log=#w.log
s.MeshBody.SkeletalMesh=nil
f.frame()
assert(#w.log==n_log and path(c)==NEW_BODY,'No mesh: nothing')
s.MeshBody.SkeletalMesh=LoadAsset(FS.body)
-- The closet dresses the follower (another writer): nothing moves. Its off gives the row's body back without her
-- material: her material again.
local CLOSET='/Game/Mods/SB/BS_11/BS_11.BS_11'
c.SkeletalMesh,c.OverrideMaterials=LoadAsset(CLOSET),{}
f.frame()
assert(path(c)==CLOSET and path(s.MeshBody)==FS.body,"The closet's look stays")
s.MeshBody:SetMaterial(0,PAINT) -- SB's colour while the closet's look shows: not ours to copy.
f.tick()
assert(held(c)==0 and held(s.MeshBody)==0,"A paint under the closet's look: cleared, not copied")
c.SkeletalMesh=LoadAsset(FS.body)
f.frame()
assert(c.OverrideMaterials[FS.materials[1].slot+1].path==FS.materials[1].path,"Her material back with her body")
-- At rest in her own outfit: no write on the follower.
w.calls={}
for _=1,3 do f.frame() end
assert(not touched(w,'SBOFit_1'),'Her own outfit at rest: no write')
-- Her own suit previewed (what SB had dressed the stage EVE with when the row went on): the row's own outfit.
preview(s,NEW_BODY)
f.frame()
preview(s,EVE_BODY)
f.frame()
local FSLOT=FS.materials[1].slot+1
assert(path(c)==FS.body and c.OverrideMaterials[FSLOT].path==FS.materials[1].path and held(c)==1,"Her own outfit")
assert(path(s.MeshBody)==FS.body and held(s.MeshBody)==0)
assert(logged(w,'stage: scarlet in her own outfit (CH_P_EVE_08 is her own suit)'))
s.MeshBody:SetMaterial(0,PAINT) -- SB's colour on her own suit: not the row's.
f.tick()
assert(held(c)==1 and c.OverrideMaterials[FSLOT].path==FS.materials[1].path and held(s.MeshBody)==0,'Not copied')
-- A rebuild while fit mode holds, SB writing her own suit as the pak has it: on again on the same follower, her own
-- outfit. off then gives EVE what SB wrote last.
preview(s,NEW_BODY)
f.frame()
preview(s,EVE_BODY,LoadAsset(SUIT_MAT))
local skin=s.MeshBody:CreateDynamicMaterialInstance(2,LoadAsset(SKIN_MAT))
skin:SetScalarParameterValue('Wet',0.25)
skin:SetVectorParameterValue('Tint',{R=1,G=0.5,B=0.25,A=1})
w.cb(s)
assert(#s.added==1 and path(c)==FS.body and s.MeshBody.bHiddenInGame==true and f.body(s)==c,'On again, same follower')
-- off: the follower emptied, MeshBody shown with its option, EVE's look as it was.
w.worn=nil
assert(f.off())
assert(c.bHiddenInGame==true and path(c)==nil and f.body(s)==nil)
assert(s.MeshBody.VisibilityBasedAnimTickOption==3)
same_looks(before,looks(s))
f.frame()
assert(path(s.MeshBody)==EVE_BODY,'No read after off')

-- Equip (her decision: equipped goes on the row). SB's record already holds the previewed suit, so the equip's rebuild
-- writes nothing on MeshBody (FUN_1424c5070): the suit stays on the follower. Once the row is set aside, the next
-- rebuild gives EVE that suit (SB's record), not the one she wore before.
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
c=s.added[1]
preview(s,NEW_BODY)
f.frame()
w.cb(s) -- The equip: nothing new on MeshBody.
assert(path(c)==NEW_BODY and c.OverrideMaterials[1]==SUIT_MID and c.bHiddenInGame==false,'The equipped suit stays')
assert(path(s.MeshBody)==Roster.get('lily').body and s.MeshBody.bHiddenInGame==true)
assert(logged(w,'stage: fit mode on for lily, her own suit CH_P_EVE_08, in CH_P_EVE_03_Body, lit as her body:'
    .." channels 1000 (the body's), shadow 1, custom depth 0 stencil 0, neck band SBO_Lily_Artemis_Neck,"
    .." her skin on 83 EVE skin materials and 8 suit mesh keys"),w.log[#w.log]) -- Lily's rows carry characters/skins.lua.
w.worn=nil -- The wear sets the row aside for the equipped suit.
w.cb(s)
assert(path(s.MeshBody)==NEW_BODY and s.MeshBody.bHiddenInGame==false,"EVE in the equipped suit: SB's record")
assert(path(c)==nil and c.bHiddenInGame==true and f.body(s)==nil,'The follower emptied')
-- Plan C: SB previews a suit that has a cut for the worn Lily row. The cut goes on MeshBody, shown, its overrides off;
-- the follower stays empty and the neck band is on. Nothing moves again while it rests. A suit without a cut keeps
-- today's fit mode.
w,f,s=fit_world()
local CUT='/Game/Art/Character/SBO/LilyCuts/lily/CH_P_EVE_03_Body.CH_P_EVE_03_Body'
w.cut=function(suit,id) if suit==NEW_BODY and id=='lily' then return CUT end end
w.worn='lily'
w.cb(s)
c=s.added[1]
preview(s,NEW_BODY)
f.frame()
assert(path(s.MeshBody)==CUT and s.MeshBody.bHiddenInGame==false and held(s.MeshBody)==0,
    'The cut on MeshBody, shown, no override')
assert(path(c)==nil,'No follower')
assert(logged(w,'stage: CH_P_EVE_03_Body previewed on lily as her cut CH_P_EVE_03_Body'),w.log[#w.log])
local band
for _,x in ipairs(s.added) do if x.ComponentTags[1]==w.Stage.NECK then band=x end end
assert(band and path(band)==Roster.get('lily').neck and band.bHiddenInGame==false,'The neck band on the cut')
local rested=#w.log
f.frame()
f.tick()
assert(path(s.MeshBody)==CUT and s.MeshBody.bHiddenInGame==false and #w.log==rested,'It rests')
preview(s,NEW_HAIR)
f.frame()
assert(path(c)==NEW_HAIR and path(s.MeshBody)==Roster.get('lily').body and s.MeshBody.bHiddenInGame==true,
    "No cut: the suit on the follower, MeshBody the row's body, hidden")
w.cut=nil
-- Plan C in Coop (review of her test, D2): SB previews an SBOChar_ item's body (Tachy's) while Lily is worn. Tachy shows
-- whole: her body on MeshBody, shown, her face, the fringe and the ponytail hidden (her hair is in her body), the
-- follower empty: Lily's hair never stays over Tachy's. SB's dress of Lily's own item gives Lily's look back. A suit
-- after the preview goes on Lily's look. Online: today's fit mode.
local LILYR=Roster.get('lily')
w,f,s=fit_world()
w.coop,w.worn=true,'lily'
w.cb(s)
c=s.added[1]
preview(s,FT.body)
f.frame()
assert(path(s.MeshBody)==FT.body and s.MeshBody.bHiddenInGame==false and path(c)==nil,
    "Tachy's body on MeshBody, shown, the follower empty")
assert(path(s.Mesh_Face_Jali)==FT.face and s.Mesh_Frindge.bHiddenInGame==true
    and path(s.Mesh_Frindge)~=LILYR.hair.mesh and s.Mesh_Ponytail.bHiddenInGame==true,"Tachy's head, no hair of Lily's")
assert(logged(w,'stage: CH_NPC_TachyNPC_Body previewed as tachy whole, in place of lily'),w.log[#w.log])
preview(s,LILYR.body)
f.frame()
assert(path(s.Mesh_Face_Jali)==LILYR.face and path(s.Mesh_Frindge)==LILYR.hair.mesh
    and s.Mesh_Frindge.bHiddenInGame==false,"Lily's own item again: her head")
assert(path(c)==LILYR.body and c.bHiddenInGame==false and s.MeshBody.bHiddenInGame==true and held(s.MeshBody)==0,
    'Her own outfit on the follower')
assert(logged(w,'stage: lily in her own outfit again'),w.log[#w.log])
preview(s,FT.body)
f.frame()
preview(s,NEW_BODY)
f.frame()
assert(path(s.Mesh_Face_Jali)==LILYR.face and path(s.Mesh_Frindge)==LILYR.hair.mesh and path(c)==LILYR.body,
    "A suit after the preview: Lily's look, her own outfit (no cut, D1)")
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
c=s.added[1]
preview(s,FT.body)
f.frame()
assert(path(c)==FT.body and path(s.Mesh_Frindge)==LILYR.hair.mesh,"Online: today's fit mode")
-- Plan C in Coop (review of her test, D1): the stage shows what the game shows for the suit SB equips now, not the suit
-- she wore at the first show (CH_P_EVE_08). An equipped suit with a cut: its cut on MeshBody, shown, the follower empty,
-- the band on, at the equip's rebuild and at the next one (SB's record holds the suit: no write). A suit with no cut,
-- previewed or equipped: her own outfit, never the suit. off gives EVE the equipped suit (SB's record), the cut gone.
w,f,s=fit_world()
w.coop,w.worn=true,'lily'
w.cut=function(suit,id) if suit==NEW_BODY and id=='lily' then return CUT end end
w.cb(s)
c=s.added[1]
assert(logged(w,"stage: fit mode on for lily, SB equips CH_P_EVE_08, her own outfit shows, lit as her body: channels"
    .." 1000 (the body's), shadow 1, custom depth 0 stencil 0, neck band SBO_Lily_Artemis_Neck, her skin on 83 EVE skin"
    .." materials and 8 suit mesh keys"),w.log[#w.log])
preview(s,NEW_BODY)
w.cb(s)
local function cut_on()
    local band
    for _,x in ipairs(s.added) do if x.ComponentTags[1]==w.Stage.NECK then band=x end end
    return path(s.MeshBody)==CUT and s.MeshBody.bHiddenInGame==false and path(c)==nil and band and path(band)==LILYR.neck
end
assert(cut_on(),"The equipped suit's cut at its rebuild: "..tostring(path(s.MeshBody)))
assert(logged(w,'stage: fit mode on for lily, SB equips CH_P_EVE_03_Body, her cut shows, lit as her body: channels'
    ..' 1000 (the body\'s), shadow 1, custom depth 0 stencil 0, neck band SBO_Lily_Artemis_Neck, her skin on 83 EVE skin'
    ..' materials and 8 suit mesh keys'),w.log[#w.log])
w.cb(s)
assert(cut_on(),'The next rebuild keeps the cut')
preview(s,NEW_HAIR)
f.frame()
assert(path(c)==LILYR.body and c.bHiddenInGame==false and path(s.MeshBody)==LILYR.body
    and s.MeshBody.bHiddenInGame==true,'A suit with no cut: her own outfit')
assert(logged(w,'stage: CH_P_EVE_Hair_Seperate_002 has no cut for lily: her own outfit shows'),w.log[#w.log])
w.cb(s)
assert(path(c)==LILYR.body and path(s.MeshBody)==LILYR.body,'Equipped with no cut: her own outfit')
preview(s,NEW_BODY)
f.frame()
w.worn=nil
w.cb(s)
assert(path(s.MeshBody)==NEW_BODY and s.MeshBody.bHiddenInGame==false and path(c)==nil,
    "No row: EVE in the equipped suit, the cut gone")
-- Plan C in Coop (review of her test, D4): a preview ends when SB dresses the worn row's own item again. Kaya (no cut)
-- previews a suit with SB's colour copied on it, then SB dresses her own item (her body, the same mesh object, the
-- dress hook fired): her own outfit with her materials, none of the suit's overrides or colour, MeshBody hidden with no
-- override. Lily's cut, then SB's write of her own body: her own outfit, MeshBody hidden, the band off.
w,f,s=fit_world()
w.coop,w.worn=true,'kaya'
w.cb(s)
c=s.added[1]
preview(s,NEW_BODY)
f.frame()
s.MeshBody:SetMaterial(0,PAINT)
f.tick()
assert(path(c)==NEW_BODY and c.OverrideMaterials[1]==PAINT,'The suit with SB\'s colour on the follower')
preview(s,FK.body)
w.dress(s,'EVE',s.MeshBody,0)
f.frame()
local function has(x,m) for _,y in ipairs(x.OverrideMaterials) do if y==m then return true end end end
assert(path(c)==FK.body and c.bHiddenInGame==false and not has(c,PAINT) and not has(c,SUIT_MID),
    "Kaya's own item again: her own outfit, the suit's overrides and colour gone")
assert(s.MeshBody.bHiddenInGame==true and held(s.MeshBody)==0,'MeshBody hidden, no override')
assert(logged(w,'stage: kaya in her own outfit again'),w.log[#w.log])
w,f,s=fit_world()
w.coop,w.worn=true,'lily'
w.cut=function(suit,id) if suit==NEW_BODY and id=='lily' then return CUT end end
w.cb(s)
c=s.added[1]
preview(s,NEW_BODY)
f.frame()
assert(path(s.MeshBody)==CUT)
preview(s,LILYR.body)
f.frame()
local band
for _,x in ipairs(s.added) do if x.ComponentTags[1]==w.Stage.NECK then band=x end end
assert(path(c)==LILYR.body and s.MeshBody.bHiddenInGame==true and held(s.MeshBody)==0 and path(band)==nil,
    "Lily's own item after her cut: her own outfit, the band off")
w.cut=nil
-- A closet look over Lily's cut (her test of 2026-12-21: only the head showed). The closet writes the follower's mesh
-- and overrides alone, never what is hidden: the look shows, MeshBody waits under it, hidden, with the cut and its pose
-- refreshed. The look off (the follower empty again) shows the cut again. The neck band stays on throughout.
do
    local LOOK,LOOK2='/Game/Mods/SB/BS_60/BS_60.BS_60','/Game/Mods/SB/BS_61/BS_61.BS_61'
    local SUIT2='/Game/Art/Character/PC/CH_P_EVE_02/CH_P_EVE_02.CH_P_EVE_02'
    local CUT2='/Game/Art/Character/SBO/LilyCuts/lily/CH_P_EVE_02.CH_P_EVE_02'
    local function band_on()
        for _,x in ipairs(s.added) do
            if x.ComponentTags[1]==w.Stage.NECK then return path(x)==LILYR.neck and x.bHiddenInGame==false end
        end
    end
    local function shows_cut(cut,why)
        assert(path(s.MeshBody)==cut and s.MeshBody.bHiddenInGame==false and path(c)==nil and c.bHiddenInGame==true
            and band_on(),why..': '..tostring(path(s.MeshBody))..' hidden '..tostring(s.MeshBody.bHiddenInGame)
            ..', the follower '..tostring(path(c))..' hidden '..tostring(c.bHiddenInGame))
    end
    local function shows_follower(mesh,why)
        assert(path(c)==mesh and c.bHiddenInGame==false and s.MeshBody.bHiddenInGame==true
            and s.MeshBody.VisibilityBasedAnimTickOption==0,why..': the follower '..tostring(path(c))..' hidden '
            ..tostring(c.bHiddenInGame)..', MeshBody hidden '..tostring(s.MeshBody.bHiddenInGame))
    end
    -- The closet's own writes: a look's mesh on the follower, or none (its off over an empty follower).
    local function closet(mesh)
        c:SetSkeletalMesh(mesh and LoadAsset(mesh) or nil,true)
        c.OverrideMaterials={}
    end
    local function lily_in_coop(suit)
        w,f,s=fit_world()
        w.coop,w.worn=true,'lily'
        w.cut=function(x,id) if id=='lily' then return x==NEW_BODY and CUT or x==SUIT2 and CUT2 or nil end end
        w.cb(s)
        c=s.added[1]
        if suit then preview(s,suit); f.frame() end
    end
    lily_in_coop(NEW_BODY)
    shows_cut(CUT,'Before the look')
    closet(LOOK)
    f.frame()
    shows_follower(LOOK,'A closet look over the cut')
    assert(band_on(),'The band under the look')
    f.tick()
    shows_follower(LOOK,'Still at the tick')
    assert(path(s.MeshBody)==CUT,'The cut leads under it')
    assert(times(w,'stage: MeshBody was shown by something else: hidden again')==0,'Our own cut is no other writer')
    w.calls={}
    for _=1,3 do f.frame() end
    f.tick()
    assert(not touched(w,'SBOFit_1') and not touched(w,'MeshBody'),'A look at rest: no write')
    -- Two closet looks in a row.
    closet(LOOK2)
    f.frame()
    shows_follower(LOOK2,'The next closet look')
    -- The same SB row again: SB's record holds the suit, so it writes nothing. The closet's off is the only change. It
    -- is read at the next frame, whatever Stage.READ says.
    w.Stage.READ=1000
    closet(nil)
    f.frame()
    w.Stage.READ=0
    shows_cut(CUT,'The same SB row after a look')
    f.tick()
    shows_cut(CUT,'Still at the tick')
    -- The closet row of her own item (SB.SBOChar_lily: the row's own body) is a look like another. An empty follower is
    -- the only sign of the closet's off here (closet/dress.lua). It shows straight over the cut and after another look,
    -- with no band (her body draws her neck). It stays: a follower emptied at each read made the closet dress it again
    -- without end. Its off shows the cut at the next frame.
    local function shows_her_own(why)
        shows_follower(LILYR.body,why)
        assert(not band_on(),why..': no band')
        w.calls={}
        for _=1,3 do f.frame() end
        f.tick()
        assert(not touched(w,'SBOFit_1') and not touched(w,'MeshBody') and not touched(w,'Mesh_Face_Jali'),
            why..' at rest: no write')
    end
    for _,first in ipairs({LILYR.body,LOOK}) do
        closet(first)
        f.frame()
        closet(LILYR.body)
        f.frame()
        shows_her_own('Her own item as a look after '..first)
        assert(path(s.MeshBody)==CUT,'The cut leads under it')
        w.Stage.READ=1000
        closet(nil)
        f.frame()
        w.Stage.READ=0
        shows_cut(CUT,'Her own item as a look, taken off')
    end
    -- SB's colour on the cut stays under a look and comes back with it.
    s.MeshBody:SetMaterial(0,PAINT)
    closet(LOOK)
    f.tick()
    closet(nil)
    f.frame()
    assert(s.MeshBody.OverrideMaterials[1]==PAINT,"SB's colour on the cut after a look")
    -- A closet row of the suit SB previews (its own mesh, not her cut): a closet look too, no colour of SB's copied.
    closet(NEW_BODY)
    f.frame()
    f.tick()
    shows_follower(NEW_BODY,"A closet row of SB's suit")
    assert(held(c)==0 and s.MeshBody.OverrideMaterials[1]==PAINT,"SB's colour stays on the cut alone")
    -- Another SB row over a look: its cut. The closet puts the old look on until its own off.
    closet(LOOK)
    f.frame()
    preview(s,SUIT2)
    f.frame()
    shows_cut(CUT2,'Another SB row over a look')
    closet(LOOK)
    f.frame()
    shows_follower(LOOK,'The old look for a moment')
    closet(nil)
    f.frame()
    shows_cut(CUT2,"The new row's cut after the closet's off")
    -- SB's own item of hers over a look: her own outfit. The look taken off later never brings the cut back.
    closet(LOOK)
    f.frame()
    preview(s,LILYR.body)
    w.dress(s,'EVE',s.MeshBody,0)
    f.frame()
    shows_follower(LILYR.body,'Her own item over a look')
    closet(LOOK)
    f.frame()
    closet(nil)
    f.frame()
    shows_follower(LILYR.body,'Her own item after a look')
    assert(not band_on(),'No band on her own outfit')
    -- Her own item dressed again under a look over her own outfit: the look stays until the closet's off.
    closet(LOOK)
    f.frame()
    w.dress(s,'EVE',s.MeshBody,0)
    f.frame()
    shows_follower(LOOK,'Her own item again under a look')
    closet(LILYR.body)
    f.frame()
    shows_follower(LILYR.body,'Her own outfit again')
    -- The stage rebuilt under a look (a menu open, an equip): SB's value stays the suit, never our cut. The closet then
    -- puts the look on again.
    lily_in_coop(NEW_BODY)
    closet(LOOK)
    f.frame()
    w.cb(s)
    shows_cut(CUT,'A rebuild under a look')
    assert(w.log[#w.log]:find('stage: fit mode on for lily, SB equips CH_P_EVE_03_Body, her cut shows,',1,true),
        w.log[#w.log])
    closet(LOOK)
    f.frame()
    shows_follower(LOOK,'The look on again after the rebuild')
    -- sbo character off under a look: EVE in SB's suit, the cut gone, MeshBody shown with its option before.
    w.worn=nil
    assert(f.off())
    assert(path(s.MeshBody)==NEW_BODY and s.MeshBody.bHiddenInGame==false and path(c)==nil and c.bHiddenInGame==true
        and s.MeshBody.VisibilityBasedAnimTickOption==3,'off under a look: '..tostring(path(s.MeshBody)))
    assert(path(s.Mesh_Face_Jali)==EVE_FACE and not band_on(),"EVE's face, no band")
    -- A look over another character previewed whole (Tachy): Lily's head with the look. The look off: Tachy whole
    -- again, her hair bodies stilled.
    lily_in_coop(FT.body)
    assert(path(s.MeshBody)==FT.body and path(s.Mesh_Face_Jali)==FT.face)
    local stilled=#w.still
    closet(LOOK)
    f.frame()
    shows_follower(LOOK,'A look over another character')
    assert(path(s.Mesh_Face_Jali)==LILYR.face and path(s.Mesh_Frindge)==LILYR.hair.mesh
        and s.Mesh_Frindge.bHiddenInGame==false,"Lily's head and hair")
    assert(path(s.MeshBody)==LILYR.body,'Her body leads under it')
    assert(#w.still>stilled,"Her body's bodies stilled")
    stilled=#w.still
    closet(nil)
    f.frame()
    assert(path(s.MeshBody)==FT.body and s.MeshBody.bHiddenInGame==false and path(s.Mesh_Face_Jali)==FT.face
        and s.Mesh_Frindge.bHiddenInGame==true and path(c)==nil,'The look off: that character whole again')
    assert(#w.still>stilled,'Her hair bodies stilled')
    closet(LOOK)
    f.frame()
    preview(s,LILYR.body)
    w.dress(s,'EVE',s.MeshBody,0)
    f.frame()
    closet(nil)
    f.frame()
    shows_follower(LILYR.body,"Lily's own item after that character and a look")
    assert(path(s.Mesh_Face_Jali)==LILYR.face,'Her head')
    -- The closet row of Lily's own item over that character, straight and after another look: Lily whole, at rest. The
    -- look off: that character whole again. SB's dress of her own item under it ends that character for good.
    for _,first in ipairs({LILYR.body,LOOK}) do
        lily_in_coop(FT.body)
        closet(first)
        f.frame()
        closet(LILYR.body)
        f.frame()
        shows_her_own('Her own item as a look over another character')
        assert(path(s.Mesh_Face_Jali)==LILYR.face,'Her head with it')
        closet(nil)
        f.frame()
        assert(path(s.MeshBody)==FT.body and s.MeshBody.bHiddenInGame==false and path(s.Mesh_Face_Jali)==FT.face
            and path(c)==nil,'That character whole after it')
    end
    closet(LILYR.body)
    f.frame()
    w.dress(s,'EVE',s.MeshBody,0)
    f.frame()
    closet(nil)
    f.frame()
    shows_her_own("SB's own item of hers under the same closet row")
    -- That character previewed a second time, after Lily's own item or under a look: whole again both times. The first
    -- preview's body address must not outlive it. off then gives EVE SB's item.
    for _,under in ipairs({false,LOOK}) do
        lily_in_coop(FT.body)
        if under then closet(under) else preview(s,LILYR.body) end
        f.frame()
        preview(s,FT.body)
        f.frame()
        closet(nil)
        f.frame()
        assert(path(s.MeshBody)==FT.body and s.MeshBody.bHiddenInGame==false and path(s.Mesh_Face_Jali)==FT.face
            and path(c)==nil and not band_on(),'Previewed again, a look between: '..tostring(under))
        w.worn=nil
        assert(f.off())
        assert(path(s.MeshBody)==FT.body and path(s.Mesh_Face_Jali)==EVE_FACE,'off after it: '..path(s.MeshBody))
    end
    -- off with that character previewed: EVE gets SB's item, not Lily's body.
    lily_in_coop(FT.body)
    w.worn=nil
    assert(f.off())
    assert(path(s.MeshBody)==FT.body and s.MeshBody.bHiddenInGame==false,'off under a preview: '..path(s.MeshBody))
    -- A failure on the way back to Lily's head gives EVE her look back: no fit mode holds then.
    lily_in_coop(FT.body)
    s.Mesh_Frindge.SetSkeletalMesh=function(x,m)
        x.SetSkeletalMesh=nil
        function x:SetSkeletalMesh(y) self.SkeletalMesh=y end
        error('no hair',0)
    end
    closet(LOOK)
    f.frame()
    assert(f.body(s)==nil and s.MeshBody.bHiddenInGame==false and path(s.Mesh_Face_Jali)==EVE_FACE,'EVE back')
    assert(times(w,"stage lily failed: no hair; EVE's own look back")==1,w.log[#w.log])
    -- A look that cannot show is said, the read goes on.
    lily_in_coop(NEW_BODY)
    local set_hidden=c.SetHiddenInGame
    c.SetHiddenInGame=function() error('no call',0) end
    closet(LOOK)
    f.frame()
    c.SetHiddenInGame=set_hidden
    assert(times(w,"stage: the closet's look not shown on lily: no call")==1,w.log[#w.log])
end
w.cut=nil
-- An equip whose rebuild writes the suit (no preview before it): moved with SB's object, kept on the follower.
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
c=s.added[1]
local MID2=obj('/Game/Art/Character/PC/CH_P_EVE_03/MI_CH_P_EVE_03.MI_CH_P_EVE_03_MID2')
preview(s,NEW_BODY,MID2)
w.cb(s)
assert(path(c)==NEW_BODY and c.OverrideMaterials[1]==MID2 and path(s.MeshBody)==Roster.get('lily').body,
    "The rebuild's suit on the follower")
-- SB's menu closed: no read. Open again: the reads go on.
w.menu=false
f.tick()
preview(s,NEW_HAIR)
f.frame()
f.tick()
local rebuild=w.cb
assert(f.probe()) -- The probe's reads go on: fit mode's do not.
w.cb=rebuild
f.frame()
assert(path(s.MeshBody)==NEW_HAIR,'Menu closed: nothing read')
w.menu=true
f.tick()
assert(path(c)==NEW_HAIR and path(s.MeshBody)==Roster.get('lily').body,'Menu open: read again')
-- off with SB's write not moved yet (no read since): SB's suit keeps its own object, the row's materials stay off it.
w,f,s=fit_world()
w.worn='scarlet'
w.cb(s)
w.menu=false
f.tick()
preview(s,NEW_BODY)
assert(f.off())
assert(path(s.MeshBody)==NEW_BODY and s.MeshBody.OverrideMaterials[1]==SUIT_MID,"SB's suit as SB put it")

-- A new Lua load: the tagged followers (Lily's and her neck band's) are found again, none added.
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
assert(#s.added==2)
f.off()
f=follower(w)
w.serves,w.worn=true,'lily'
f.tick()
w.cb(s)
assert(#s.added==2 and f.body(s)==s.added[1],'The tagged followers found again')
assert(not logged(w,'stage: the follower of an earlier Lua load emptied, MeshBody shown'),'An empty one: left alone')
-- A Lua reload in fit mode: the old follower still shows, MeshBody hidden. With SB's menu open the new load's first
-- tick empties it and shows MeshBody.
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
c=s.added[1]
f=follower(w)
w.serves,w.worn=true,'lily'
f.tick()
assert(path(c)==nil and c.bHiddenInGame==true and s.MeshBody.bHiddenInGame==false,"The old load's follower emptied")
assert(logged(w,'stage: the follower of an earlier Lua load emptied, MeshBody shown'))
-- With the menu closed: no walk at the first tick. The next menu open's show empties it before EVE's values are kept.
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
c=s.added[1]
f=follower(w)
w.serves,w.worn,w.menu=true,'lily',false
local walks=w.walks
f.tick()
assert(w.walks==walks and path(c)==Roster.get('lily').body,'Menu closed: no walk, nothing done')
w.menu=true
w.cb(s)
assert(logged(w,'stage: the follower of an earlier Lua load emptied, MeshBody shown'),w.log[#w.log])
assert(f.body(s)==c and path(c)==Roster.get('lily').body,'Fit mode on again on it')
-- Fit mode on before the first tick of a load (a rebuild first): the first tick leaves our own follower alone.
w=world()
w.Stage.READ=0
f=follower(w)
addable(w,w.studio)
s=w.studio
w.worn='lily'
f.rebuilt(s)
f.tick()
assert(path(s.added[1])==Roster.get('lily').body and s.MeshBody.bHiddenInGame==true,'Fit mode kept')
-- An untagged follower: said (a Lua reload makes another).
w,f,s=fit_world()
w.untagged=true
w.worn='lily'
w.cb(s)
assert(f.body(s)==s.added[1]
    and logged(w,'stage: the follower is not tagged (the tag did not hold): a Lua reload makes another'),w.log[#w.log])
-- No follower made: fit mode stays off, MeshBody shown with the row's materials, one line.
w,f,s=fit_world()
w.no_follower=true
w.worn='scarlet'
w.cb(s)
assert(f.body(s)==nil and s.MeshBody.bHiddenInGame==false and path(s.MeshBody)==FS.body
    and s.MeshBody.OverrideMaterials[FS.materials[1].slot+1].path==FS.materials[1].path)
assert(logged(w,'stage: fit mode not on for scarlet: no follower component made'),w.log[#w.log])
-- Fit mode failing once MeshBody was hidden and cleared: the follower emptied, MeshBody shown with the row's
-- materials, one line.
w,f,s=fit_world()
local hide=s.MeshBody.SetHiddenInGame
s.MeshBody.SetHiddenInGame=function(self,h,ch) if h then error('refused',0) end return hide(self,h,ch) end
w.worn='scarlet'
w.cb(s)
assert(f.body(s)==nil and path(s.added[1])==nil and s.added[1].bHiddenInGame==true and s.MeshBody.bHiddenInGame==false
    and s.MeshBody.OverrideMaterials[FS.materials[1].slot+1].path==FS.materials[1].path,'All back')
assert(times(w,'stage: fit mode not on for scarlet: refused')==1,w.log[#w.log])
-- A row material that does not load: the follower wears her body, that slot on the mesh's own.
w,f,s=fit_world()
w.worn='scarlet'
w.cb(s)
c=s.added[1]
w.gone[FS.materials[1].path],w.memory[FS.materials[1].path]=true,nil
preview(s,EVE_BODY)
f.frame()
assert(path(c)==FS.body and held(c)==0,'Her body, the missing material left out')
w.gone[FS.materials[1].path]=nil
-- A move that fails is said once and not tried again on that mesh; a new mesh is tried.
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
c=s.added[1]
local wear_mesh=c.SetSkeletalMesh
c.SetSkeletalMesh=function() error('refused',0) end
preview(s,NEW_BODY)
f.frame()
f.frame()
assert(times(w,'stage: CH_P_EVE_03_Body not moved off lily: refused')==1 and path(s.MeshBody)==NEW_BODY,'Said once')
n_log=#w.log
s.MeshBody.SkeletalMesh=nil -- No mesh after a failed move: nothing tried, nothing said.
f.frame()
assert(#w.log==n_log,w.log[#w.log])
c.SetSkeletalMesh=wear_mesh
preview(s,NEW_HAIR)
f.frame()
assert(path(c)==NEW_HAIR and path(s.MeshBody)==Roster.get('lily').body,'A new mesh moved')

-- Hazel's head is in her body: no follower. The closet gets false (nothing to dress). SB's suit on MeshBody gives
-- her body back with her own outfit, each time. SB's colour on her slots comes off at the tick, said once.
w,f,s=fit_world()
w.worn='hazel'
w.cb(s)
assert(#s.added==0 and s.MeshBody.bHiddenInGame==false and f.body(s)==false,'No follower for hide_face')
assert(f.body(other)==nil,'Another stage: none')
assert(logged(w,"stage: hazel keeps her own outfit under SB's menu: her head is part of her body"))
for _=1,2 do
    preview(s,NEW_BODY)
    f.frame()
    assert(path(s.MeshBody)==Roster.get('hazel').body and held(s.MeshBody)==0 and s.MeshBody.bHiddenInGame==false)
end
assert(times(w,"stage: SB's CH_P_EVE_03_Body taken off hazel: she keeps her own outfit")==2)
f.tick()
assert(times(w,"stage: SB's colour taken off hazel: her materials back")==0,'No paint: nothing')
for _=1,2 do
    s.MeshBody:SetMaterial(0,PAINT)
    f.tick()
    assert(held(s.MeshBody)==0,'Her materials back')
end
assert(times(w,"stage: SB's colour taken off hazel: her materials back")==1,'Said once')
-- SB's suit not taken off (a failed move): the tick puts none of her materials on it.
local body_mesh=s.MeshBody.SetSkeletalMesh
s.MeshBody.SetSkeletalMesh=function() error('refused',0) end
preview(s,NEW_HAIR)
f.tick()
assert(path(s.MeshBody)==NEW_HAIR and s.MeshBody.OverrideMaterials[1]==SUIT_MID,"SB's suit as SB put it")
s.MeshBody.SetSkeletalMesh=body_mesh
assert(f.off())

-- Our entry and a show of another row (the creator) end fit mode first: MeshBody shown with its option.
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
local dd=dll(w)
dd.answer.enter=1
assert(f.enter())
assert(s.MeshBody.bHiddenInGame==false and s.MeshBody.VisibilityBasedAnimTickOption==3 and f.body(s)==nil,
    'Our entry: fit mode off')
w.cb(s)
assert(f.body(s)==nil and s.MeshBody.bHiddenInGame==false,'A rebuild under our entry: no fit mode')
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
assert(f.show('kaya'))
assert(s.MeshBody.bHiddenInGame==false and path(s.MeshBody)==FK.body and path(s.added[1])==nil,'A show: fit mode off')
-- No worn row: no fit mode.
w,f,s=fit_world()
w.cb(s)
assert(#s.added==0 and f.body(s)==nil)
-- The worn row not the one shown (its show refused: her material is missing): no fit mode on the row shown.
w,f,s=fit_world()
assert(f.show('kaya'))
w.gone[FS.materials[1].path],w.memory[FS.materials[1].path]=true,nil
w.worn='scarlet'
w.cb(s)
assert(#s.added==0 and f.body(s)==nil and path(s.MeshBody)==FK.body,'Kaya stays, no fit mode')
w.gone[FS.materials[1].path]=nil
-- A rebuild on another stage than the one the row shows on: no fit mode there.
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
f.off()
local two=addable(w,shows(w.make('/Game/Maps/A/A_P.A_P_2')))
assert(f.show('lily') and path(s.MeshBody)==Roster.get('lily').body)
w.cb(two)
assert(#two.added==0 and two.MeshBody.bHiddenInGame==false,'The other stage: no follower')
-- The follower destroyed by something else: fit mode off at the next read, MeshBody shown, said.
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
s.added[1].alive=false
f.frame()
assert(f.body(s)==nil and s.MeshBody.bHiddenInGame==false
    and logged(w,'stage: fit mode off: the stage or its follower went'))
-- The stage gone with its map while fit mode holds: off has nothing to give back, no error.
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
s.alive=false
for _,x in ipairs(PARTS) do s[x].alive=false end
s.added[1].alive=false
assert(f.off())
for _,l in ipairs(w.log) do assert(not l:find('not ended cleanly',1,true),l) end

-- Lily's neck band (her choice, 2026-12-09). EVE's suits meet EVE's face ring. Lily's face stops above it, where her
-- hidden body drew her neck. A second follower on MeshBody (tag SBOFitNeck) wears the row's neck band while the
-- follower shows an SB suit, lit as the body, with no override. Her own outfit, the closet's off and fit mode's end
-- empty it. It is written when the follower's kind changes, never at the preview of another suit.
local LILY=Roster.get('lily')
-- The sections below set their own skin map on her row: characters/skins.lua's map waits aside until the end.
local LILY_SKIN=LILY.skin
LILY.skin=nil
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
c=s.added[1]
local band=s.added[2]
assert(#s.added==2 and band.ComponentTags[1]=='SBOFitNeck' and band.parent==s.MeshBody and band.leader==s.MeshBody
    and band.collision==0,'A band follower on MeshBody')
assert(path(band)==nil and band.bHiddenInGame==true,'Her own outfit: no band')
assert(logged(w,"stage: fit mode on for lily, her own suit CH_P_EVE_08, lit as her body: channels 1000 (the body's),"
    ..' shadow 1, custom depth 0 stencil 0, neck band SBO_Lily_Artemis_Neck'),w.log[#w.log])
s.MeshBody.LightingChannels={bChannel0=true,bChannel1=true,bChannel2=false,bChannel3=true}
preview(s,NEW_BODY)
f.frame()
assert(path(c)==NEW_BODY and path(band)==LILY.neck and band.bHiddenInGame==false and held(band)==0
    and band.leader==s.MeshBody,'An SB suit: the band on')
assert(band.LightingChannels.bChannel1==true and band.LightingChannels.bChannel3==true,'Lit as her body')
w.calls={}
preview(s,NEW_HAIR)
f.frame()
assert(path(c)==NEW_HAIR and path(band)==LILY.neck and not touched(w,'SBOFit_2'),'Another suit: the band not written')
preview(s,EVE_BODY) -- Her own suit.
f.frame()
assert(path(c)==LILY.body and path(band)==nil and band.bHiddenInGame==true,'Her own outfit: the band off')
preview(s,NEW_BODY)
f.frame()
assert(path(band)==LILY.neck,'A suit again: the band on again')
c.SkeletalMesh=LoadAsset(LILY.body) -- The closet's off.
f.frame()
assert(path(band)==nil and band.bHiddenInGame==true,"The closet's off: her own outfit, the band off")
preview(s,NEW_BODY)
f.frame()
w.cb(s) -- An equip: SB's rebuild keeps the suit on the follower.
assert(#s.added==2 and path(c)==NEW_BODY and path(band)==LILY.neck and band.bHiddenInGame==false,
    'An equipped suit keeps its band')
assert(f.off())
assert(path(band)==nil and band.bHiddenInGame==true and #s.added==2,'Fit mode off: the band emptied')
-- A row without neck makes no band, a suit on her neither.
w,f,s=fit_world()
w.worn='scarlet'
w.cb(s)
preview(s,NEW_BODY)
f.frame()
assert(#s.added==1 and path(s.added[1])==NEW_BODY,'No band for scarlet')
-- A hide_face row has no follower: no band either, even with a neck.
w,f,s=fit_world()
Roster.get('hazel').neck=LILY.neck
w.worn='hazel'
w.cb(s)
preview(s,NEW_BODY)
f.frame()
Roster.get('hazel').neck=nil
assert(#s.added==0,'No band under hide_face')
-- A new Lua load: the band of the earlier load emptied at the first tick, then both followers found apart by their
-- tags.
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
c,band=s.added[1],s.added[2]
preview(s,NEW_BODY)
f.frame()
f=follower(w)
w.serves,w.worn=true,'lily'
f.tick()
assert(path(band)==nil and band.bHiddenInGame==true and path(c)==nil,"The earlier load's band emptied")
w.cb(s)
assert(#s.added==2 and f.body(s)==c,'Found again, none added')
preview(s,NEW_BODY)
f.frame()
assert(path(band)==LILY.neck and path(c)==NEW_BODY,'The band found again wears it')
-- The band's mesh not on this PC (the pak without it): fit mode on, no band follower, one line a fit mode on.
w,f,s=fit_world()
w.gone[LILY.neck]=true
w.worn='lily'
w.cb(s)
preview(s,NEW_BODY)
f.frame()
assert(#s.added==1 and path(s.added[1])==NEW_BODY,'The suit fitted, no band')
assert(times(w,'stage: no neck band on lily: SBO_Lily_Artemis_Neck cannot be loaded')==1,w.log[#w.log])
assert(logged(w,"stage: fit mode on for lily, her own suit CH_P_EVE_08, lit as her body: channels 1000 (the body's),"
    ..' shadow 1, custom depth 0 stencil 0'),'No band named')
-- A band write that fails: said once, the band left off for this fit mode, the suit fitted.
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
c,band=s.added[1],s.added[2]
band.SetSkeletalMesh=function(self,m) if m then error('refused',0) end self.SkeletalMesh=nil end
for _,mesh in ipairs({NEW_BODY,EVE_BODY,NEW_HAIR}) do
    preview(s,mesh)
    f.frame()
end
assert(path(c)==NEW_HAIR and path(band)==nil and band.bHiddenInGame==true,'The suit fitted, the band off')
assert(times(w,'stage: the neck band of lily left off: refused')==1,'Said once')
-- A Stellar Closet look on the follower (her decision, 2026-12-09, behind Stage.NECK_UNDER_LOOKS): the band shows
-- under it as under an SB suit, also after her own outfit. With the constant false a closet look takes it off.
assert(w.Stage.NECK_UNDER_LOOKS==true,'The band under closet looks by default')
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
c,band=s.added[1],s.added[2]
c.SkeletalMesh,c.OverrideMaterials=LoadAsset(CLOSET),{} -- The closet's look over her own outfit.
f.frame()
assert(path(c)==CLOSET and path(band)==LILY.neck and band.bHiddenInGame==false,'A closet look after her own outfit: on')
c.SkeletalMesh=LoadAsset(LILY.body) -- The closet's off.
f.frame()
assert(path(band)==nil and band.bHiddenInGame==true,"The closet's off: the band off")
w.Stage.NECK_UNDER_LOOKS=false
preview(s,NEW_BODY)
f.frame()
assert(path(band)==LILY.neck,'An SB suit: on')
c.SkeletalMesh,c.OverrideMaterials=LoadAsset(CLOSET),{}
f.frame()
assert(path(band)==nil and band.bHiddenInGame==true,'NECK_UNDER_LOOKS false: a closet look takes it off')
w.Stage.NECK_UNDER_LOOKS=true
-- A band per suit (option 1a, her yes of 2026-12-19): a suit with a neck ring of its own wears the band of its family
-- (her row's necks, from characters/skins.lua's Skins.necks), any other suit her row's band. A closet look follows its
-- mesh as the skin step does. The band is written when the band to wear changes, so a preview from one suit of a family
-- to another writes nothing. A suit band missing on this PC (phase C's pak has none) gives her row's band, said once a
-- path, its load not tried again.
local S07='/Game/Art/Character/PC/CH_P_EVE_07/CH_P_EVE_07.CH_P_EVE_07'
local S07B='/Game/Art/Character/PC/CH_P_EVE_07/CH_P_EVE_07_Type_B.CH_P_EVE_07_Type_B'
local S11='/Game/Art/Character/PC/CH_P_EVE_11/CH_P_EVE_11.CH_P_EVE_11'
local B07,B11=LILY.necks[S07],LILY.necks[S11]
assert(B07=='/Game/Art/Character/SBO/Lily/SBO_Lily_Artemis_Neck_07.SBO_Lily_Artemis_Neck_07' and LILY.necks[S07B]==B07
    and B11=='/Game/Art/Character/SBO/Lily/SBO_Lily_Artemis_Neck_11.SBO_Lily_Artemis_Neck_11','Her row names the bands')
w,f,s=fit_world()
w.worn='lily'
w.cb(s)
c,band=s.added[1],s.added[2]
preview(s,S07)
f.frame()
assert(path(c)==S07 and path(band)==B07 and band.bHiddenInGame==false and band.leader==s.MeshBody,
    'A suit with a neck ring of its own: its band')
assert(times(w,"stage: lily's neck band SBO_Lily_Artemis_Neck_07 under CH_P_EVE_07")==1,w.log[#w.log])
w.calls={}
preview(s,S07B)
f.frame()
assert(path(c)==S07B and path(band)==B07 and not touched(w,'SBOFit_2'),'The same family: the band not written')
preview(s,S11)
f.frame()
assert(path(c)==S11 and path(band)==B11,'Another family: its band')
preview(s,NEW_BODY)
f.frame()
assert(path(c)==NEW_BODY and path(band)==LILY.neck and band.bHiddenInGame==false,'Any other suit: her row band')
preview(s,S07)
f.frame()
assert(path(band)==B07,'A family suit again: its band again')
preview(s,EVE_BODY) -- Her own suit.
f.frame()
assert(path(c)==LILY.body and path(band)==nil and band.bHiddenInGame==true,'Her own outfit: the band off')
c.SkeletalMesh,c.OverrideMaterials=LoadAsset(S11),{} -- A closet look in a family's suit.
f.frame()
assert(path(band)==B11,"A closet look: the band of the look's mesh")
c.SkeletalMesh,c.OverrideMaterials=LoadAsset(CLOSET),{}
f.frame()
assert(path(band)==LILY.neck,'A closet look of another mesh: her row band')
preview(s,S07)
f.frame()
w.cb(s) -- An equip: SB's rebuild keeps the suit on the follower.
assert(path(c)==S07 and path(band)==B07,'An equipped family suit keeps its band')
assert(logged(w,"stage: fit mode on for lily, her own suit CH_P_EVE_08, in CH_P_EVE_07, lit as her body: channels"
    .." 1000 (the body's), shadow 1, custom depth 0 stencil 0, neck band SBO_Lily_Artemis_Neck_07"),w.log[#w.log])
-- Phase C's pak: no suit band on this PC. Her row band under every suit, one line a band, no load tried again.
w,f,s=fit_world()
w.gone[B07]=true
local load_asset,tries=LoadAsset,0
LoadAsset=function(p)
    if p==B07 then tries=tries+1 end
    return load_asset(p)
end
w.worn='lily'
w.cb(s)
c,band=s.added[1],s.added[2]
for _,mesh in ipairs({S07,NEW_BODY,S07B,EVE_BODY,S07}) do
    preview(s,mesh)
    f.frame()
end
assert(path(c)==S07 and path(band)==LILY.neck and band.bHiddenInGame==false,'Missing: her row band')
assert(times(w,'stage: SBO_Lily_Artemis_Neck_07 cannot be loaded: lily wears SBO_Lily_Artemis_Neck under'
    ..' CH_P_EVE_07')==1,w.log[#w.log])
assert(tries==1,'The missing band loaded once: '..tries)
preview(s,S11)
f.frame()
assert(path(band)==B11,'Another band on this PC: on')

-- The row's own skin on EVE's skin slots (her decision, 2026-12-09): skin maps an EVE skin material to the row's
-- material in SBO's pak. A slot whose material, or the first parent of its dynamic instance that is not one, is a key
-- gets the row's material, under an SB suit and a closet look. The cloth slots keep SB's instances and colours. Written
-- when a slot changes only; no slot read in a frame or a tick when nothing changed. Her own outfit, off and a row with
-- no skin read no slot. A material missing on this PC leaves SB's slot with one line; a write that fails is said once.
-- SB's dress of a suit (FUN_1424c12e0): its mesh, then a dynamic instance of each slot's material (vtable +0x5a0).
local function sb_dress(s,mesh,mats)
    local m=LoadAsset(mesh)
    m.Materials=mats
    s.MeshBody.SkeletalMesh,s.MeshBody.PhysicsAssetOverride,s.MeshBody.OverrideMaterials=m,LoadAsset(EVE_PHYSICS),{}
    for i,x in ipairs(mats) do s.MeshBody:CreateDynamicMaterialInstance(i-1,x) end
end
local OUR='/Game/Art/Character/SBO/Lily/SBO_Lily_Skin_Test.SBO_Lily_Skin_Test'
local SKIN_LINE="stage: lily's skin on CH_P_EVE_03_Body: slot 1 MI_CH_P_EVE_08_Skin as SBO_Lily_Skin_Test"
local function lily_skin(map)
    w,f,s=fit_world()
    LILY.skin=map or {[SKIN_MAT]=OUR}
    w.worn='lily'
    w.cb(s)
    c,band=s.added[1],s.added[2]
    return LoadAsset(NEW_MAT),LoadAsset(SKIN_MAT)
end
local cloth,eve_skin=lily_skin()
assert(logged(w,"stage: fit mode on for lily, her own suit CH_P_EVE_08, lit as her body: channels 1000 (the body's),"
    ..' shadow 1, custom depth 0 stencil 0, neck band SBO_Lily_Artemis_Neck, her skin on 1 EVE skin material'),
    w.log[#w.log])
for _=1,3 do f.frame() end
f.tick()
assert((w.reads or 0)==0,'Her own outfit: no slot read, at fit mode on either')
sb_dress(s,NEW_BODY,{cloth,eve_skin})
f.frame()
assert(path(c)==NEW_BODY and c.OverrideMaterials[1].Parent==cloth,"The cloth slot keeps SB's instance")
assert(c.OverrideMaterials[2]==w.memory[OUR],'Her skin on the skin slot')
assert(times(w,SKIN_LINE)==1,w.log[#w.log])
w.calls,w.reads={},0
for _=1,3 do f.frame() end
f.tick()
assert(w.reads==0 and not touched(w,'SBOFit_1'),'Nothing changed: no read, no write')
-- SB's colour (FUN_1422aa380: a new instance of the variant on each slot): the cloth's colour copied, her skin again.
local RED=LoadAsset('/Game/Art/Character/PC/CH_P_EVE_03/MI_CH_P_EVE_03_Red.MI_CH_P_EVE_03_Red')
s.MeshBody:CreateDynamicMaterialInstance(0,RED)
s.MeshBody:CreateDynamicMaterialInstance(1,eve_skin)
f.tick()
assert(c.OverrideMaterials[1].Parent==RED and c.OverrideMaterials[2]==w.memory[OUR],
    "SB's colour on the cloth, her skin")
assert(times(w,SKIN_LINE)==2,'Said at each write')
-- An equip's rebuild keeps the suit with her skin on it: nothing written again.
w.cb(s)
assert(path(c)==NEW_BODY and c.OverrideMaterials[2]==w.memory[OUR] and times(w,SKIN_LINE)==2,'The equip keeps her skin')
-- The worn row changed between two rebuilds (sbo character with SB's menu open): the kept suit keeps SB's materials,
-- none of the skin of the row before. Back to a row with skin: hers at fit mode on, before any tick.
w.worn='scarlet'
w.cb(s)
assert(path(c)==NEW_BODY and c.OverrideMaterials[1].Parent==RED and c:GetMaterial(1)==eve_skin,
    "Another row: SB's colour and SB's skin on the kept suit")
w.worn='lily'
w.cb(s)
assert(path(c)==NEW_BODY and c.OverrideMaterials[2]==w.memory[OUR],'Her row again: her skin at once')
-- Her own outfit: her materials, none of the skin.
preview(s,EVE_BODY)
f.frame()
assert(path(c)==LILY.body and held(c)==#(LILY.materials or {}),'Her own outfit: no skin left')
-- A closet look whose mesh has EVE's skin on its own slot: her skin on it, the band on.
local look=LoadAsset(CLOSET)
look.Materials={cloth,eve_skin}
c.SkeletalMesh,c.OverrideMaterials=look,{}
f.frame()
assert(c.OverrideMaterials[2]==w.memory[OUR] and not c.OverrideMaterials[1],"The closet's look: her skin, its cloth")
assert(path(band)==LILY.neck and band.bHiddenInGame==false,'The band under the closet look')
assert(logged(w,"stage: lily's skin on BS_11: slot 1 MI_CH_P_EVE_08_Skin as SBO_Lily_Skin_Test"),w.log[#w.log])
-- The closet's painter makes an instance over her skin: kept. It puts EVE's skin back: her skin at the next tick. A
-- dynamic instance of a dynamic instance of EVE's skin counts as EVE's skin.
local painted=c:CreateDynamicMaterialInstance(1,c:GetMaterial(1))
w.calls={}
f.tick()
assert(c.OverrideMaterials[2]==painted and not touched(w,'SBOFit_1'),"The closet's instance over her skin stays")
c:SetMaterial(1,eve_skin)
f.tick()
assert(c.OverrideMaterials[2]==w.memory[OUR],'EVE skin put back: hers again')
local deep=obj('/Engine/Transient.MID_Deep')
deep.class,deep.Parent=MID_CLASS,c:CreateDynamicMaterialInstance(1,eve_skin)
c:SetMaterial(1,deep)
f.tick()
assert(c.OverrideMaterials[2]==w.memory[OUR],'An instance of an instance of EVE skin: hers')
-- Off: nothing of hers left on the follower.
assert(f.off())
assert(path(c)==nil and held(c)==0,'Off: the follower emptied')
-- Her skin missing on this PC: the slot as SB made it, one line for each fit mode, no load tried again.
cloth,eve_skin=lily_skin()
w.gone[OUR]=true
sb_dress(s,NEW_BODY,{cloth,eve_skin})
f.frame()
sb_dress(s,NEW_HAIR,{eve_skin})
f.frame()
assert(path(c)==NEW_HAIR and c.OverrideMaterials[1].Parent==eve_skin,"Missing: SB's slot stays")
assert(times(w,'stage: no skin on lily for MI_CH_P_EVE_08_Skin: SBO_Lily_Skin_Test cannot be loaded')==1,w.log[#w.log])
-- A write that fails: said once, her skin left off for this fit mode, the suit fitted.
cloth,eve_skin=lily_skin()
local set_material=c.SetMaterial
c.SetMaterial=function(self,i,m)
    if m==w.memory[OUR] then error('refused',0) end
    return set_material(self,i,m)
end
for _,mesh in ipairs({NEW_BODY,NEW_HAIR}) do
    sb_dress(s,mesh,{cloth,eve_skin})
    f.frame()
end
assert(path(c)==NEW_HAIR and c.OverrideMaterials[2].Parent==eve_skin,'The suit fitted with SB skin')
assert(times(w,'stage: the skin of lily left off: refused')==1,'Said once')
-- A key '<suit mesh>|<material>' (a suit with a neck ring normal map of its own) wins over the material's own key on
-- that mesh only. Another suit wearing the same EVE skin takes the material's key. The fit mode line counts both forms.
local OUR_03='/Game/Art/Character/SBO/Lily/SBO_Lily_Skin_Test_03.SBO_Lily_Skin_Test_03'
cloth,eve_skin=lily_skin({[SKIN_MAT]=OUR,[NEW_BODY..'|'..SKIN_MAT]=OUR_03})
assert(logged(w,"stage: fit mode on for lily, her own suit CH_P_EVE_08, lit as her body: channels 1000 (the body's),"
    ..' shadow 1, custom depth 0 stencil 0, neck band SBO_Lily_Artemis_Neck, her skin on 1 EVE skin material and 1'
    ..' suit mesh key'),w.log[#w.log])
for _,mesh in ipairs({NEW_BODY,NEW_HAIR,NEW_BODY}) do
    sb_dress(s,mesh,{cloth,eve_skin})
    f.frame()
    local want=mesh==NEW_BODY and OUR_03 or OUR
    assert(path(c)==mesh and c.OverrideMaterials[2]==w.memory[want] and c.OverrideMaterials[1].Parent==cloth,
        mesh..': '..tostring(c.OverrideMaterials[2] and c.OverrideMaterials[2].path))
end
assert(times(w,"stage: lily's skin on CH_P_EVE_03_Body: slot 1 MI_CH_P_EVE_08_Skin as SBO_Lily_Skin_Test_03")==2,
    w.log[#w.log])
assert(logged(w,"stage: lily's skin on CH_P_EVE_Hair_Seperate_002: slot 1 MI_CH_P_EVE_08_Skin as SBO_Lily_Skin_Test"),
    w.log[#w.log])
LILY.skin=nil
-- A row with no skin reads no slot.
w,f,s=fit_world()
w.worn='scarlet'
w.cb(s)
w.reads=0
sb_dress(s,NEW_BODY,{LoadAsset(NEW_MAT),LoadAsset(SKIN_MAT)})
f.frame()
f.tick()
assert(path(s.added[1])==NEW_BODY and w.reads==0,'No skin: no slot read')

-- The dress hook (the studio's ApplyMeshInfo, fired by SB's stage dress FUN_1424c12e0 once the suit is on MeshBody):
-- the next frame moves SB's write, with no Stage.READ wait. The line says the move's time, then the frames and ms
-- since SB's write. A dress of another component reads nothing early. A tick's read takes the flag. The poll stays for
-- a write the hook missed. Fit mode off forgets a flag; with no fit mode the hook does nothing.
w,f,s=fit_world()
w.worn='scarlet'
w.cb(s)
c=s.added[1]
local real_clock,t=os.clock,100
os.clock=function() return t end
w.Stage.READ=1000
f.frame() -- The poll's last read: now.
preview(s,NEW_BODY)
w.dress(s,'EVE',s.Mesh_Face_Jali,1)
f.frame()
assert(path(s.MeshBody)==NEW_BODY,'Another component: no early read')
w.dress(s,'EVE',s.MeshBody,0)
t=t+0.016
f.frame()
assert(path(c)==NEW_BODY and path(s.MeshBody)==FS.body and s.MeshBody.bHiddenInGame==true,
    'The dress hook: moved at the next frame')
assert(w.log[#w.log]=="stage: CH_P_EVE_03_Body fitted on scarlet (move 0 ms; 1 frame, 16 ms after SB's write)",
    w.log[#w.log])
-- Two dresses before the read: the last write moves, timed from the first one.
preview(s,NEW_HAIR)
w.dress(s,'EVE',s.MeshBody,0)
t=t+0.010
preview(s,NEW_BODY)
w.dress(s,'EVE',s.MeshBody,0)
t=t+0.023
f.frame()
assert(path(c)==NEW_BODY and w.log[#w.log]==
    "stage: CH_P_EVE_03_Body fitted on scarlet (move 0 ms; 1 frame, 33 ms after SB's write)",w.log[#w.log])
-- The tick reads first: 0 frames; the next frame reads nothing early.
preview(s,NEW_HAIR)
w.dress(s,'EVE',s.MeshBody,0)
f.tick()
assert(path(c)==NEW_HAIR and w.log[#w.log]==
    "stage: CH_P_EVE_Hair_Seperate_002 fitted on scarlet (move 0 ms; 0 frames, 0 ms after SB's write)",w.log[#w.log])
preview(s,NEW_BODY)
f.frame()
assert(path(s.MeshBody)==NEW_BODY,'The flag went with the tick: the poll waits')
-- A write the hook missed: the poll moves it.
t=t+1000
f.frame()
assert(path(c)==NEW_BODY and w.log[#w.log]=='stage: CH_P_EVE_03_Body fitted on scarlet (move 0 ms; read by the poll)',
    w.log[#w.log])
-- A move that takes time says it.
preview(s,NEW_HAIR)
w.dress(s,'EVE',s.MeshBody,0)
local set=s.MeshBody.SetSkeletalMesh
s.MeshBody.SetSkeletalMesh=function(self,m,r) t=t+0.004; return set(self,m,r) end
f.frame()
s.MeshBody.SetSkeletalMesh=set
assert(w.log[#w.log]==
    "stage: CH_P_EVE_Hair_Seperate_002 fitted on scarlet (move 4 ms; 1 frame, 0 ms after SB's write)",w.log[#w.log])
-- Fit mode off forgets the flag: on again, the next frame does not read early.
preview(s,NEW_BODY)
w.dress(s,'EVE',s.MeshBody,0)
assert(f.off())
w.dress(s,'EVE',s.MeshBody,0) -- No fit mode: nothing, no error.
w.cb(s)
preview(s,NEW_BODY)
f.frame()
assert(path(s.MeshBody)==NEW_BODY,'No flag left from before the off')
os.clock=real_clock

-- Probe P1: the studio's two dress events hooked (the Blueprint's path, else SBStudioActor's), their fires logged with
-- their arguments for Stage.PROBE s, MeshBody's mesh logged when it changes.
w=world()
w.Stage.READ=0
local hooks,registered={},0
local p1=w.Stage.new({log=function(m) w.log[#w.log+1]=m end,hook=function(path,cb)
    if path:find('NotifyBP_SetMesh',1,true) and path:find('^/Game/') then error('no such function',0) end
    hooks[path],registered=cb,registered+1
end})
local ok,line=p1.probe()
assert(ok and line:find('60 s',1,true),line)
local AP=w.Stage.STUDIO..':ApplyMeshInfo'
assert(hooks[AP] and hooks['/Script/SB.SBStudioActor:NotifyBP_SetMesh']
    and not hooks[w.Stage.STUDIO..':NotifyBP_SetMesh'],'The Blueprint path first, else SBStudioActor\'s')
assert(logged(w,'stage probe: on for 60 s: ApplyMeshInfo hooked on the Blueprint, NotifyBP_SetMesh hooked on '
    .."SBStudioActor's own: it may stay silent"),w.log[#w.log])
hooks[AP](w.studio,'EVE',w.studio.MeshBody,0)
assert(logged(w,'stage probe: ApplyMeshInfo on Class /Game/Maps/A/A_P.A_P:PersistentLevel.BP_Studio_GameMenu_2: EVE, '
    ..'Class /Game/Maps/A/A_P.A_P:PersistentLevel.BP_Studio_GameMenu_2.MeshBody, 0'),w.log[#w.log])
p1.frame()
assert(logged(w,'stage probe: MeshBody wears '..EVE_BODY))
local count=#w.log
p1.frame()
assert(#w.log==count,'No line while it stays')
w.studio.MeshBody.SkeletalMesh=LoadAsset(NEW_BODY)
p1.frame()
assert(logged(w,'stage probe: MeshBody wears '..NEW_BODY))
assert(p1.probe())
assert(registered==2,'Hooked once a Lua load')
w.Stage.PROBE=-1
assert(p1.probe())
p1.frame()
assert(w.log[#w.log]=='stage probe: done')
count=#w.log
hooks[AP](w.studio,'EVE')
p1.frame()
assert(#w.log==count,'Nothing after its window')
w.Stage.PROBE=60
Skel.BONES=bones_table
-- Measured in game (2026-12-21: 19 frames of 104 to 290 ms, each the first time a suit showed on Lily): her cut, her
-- neck band and her skin were loaded in the stage's frame. They are asked async first (characters/ahead.lua). What
-- showed before stays until they are in. No asset of SBO's pak is loaded on the game thread by a preview.
do
    -- fit_world with the engine's async loads: asked[i] each path asked, arrive(p) ends its load, sync each path loaded
    -- on the game thread. purge(p) takes a path out of memory.
    local function streamed(row,cuts)
        local w,f,s=fit_world()
        local U,a=require('core.unreal'),{asked={},sync={}}
        U.controller=function() return 'pc' end
        U.object_at=function(p) return w.memory[p],true end
        local k=obj('/Script/Engine.Default__KismetSystemLibrary')
        w.memory[k.path]=k
        function k:MakeSoftObjectPath(p) return p end
        function k:Conv_SoftObjPathToSoftObjRef(p) return p end
        function k:LoadAsset(actor,p,_,latent)
            assert(actor==s and latent.CallbackTarget==s,'The stage as the world context and the target')
            if a.refuses then error('unsupported param type',0) end
            a.asked[#a.asked+1]=p
        end
        EInternalObjectFlags,EObjectFlags={AsyncLoading=1},{RF_NeedLoad=1}
        local load=LoadAsset
        LoadAsset=function(p)
            if not w.memory[p] then a.sync[#a.sync+1]=p end
            return load(p)
        end
        function a.arrive(p) return load(p) end
        function a.purge(p) w.memory[p]=nil end
        -- SB's write: its own loads are not ours.
        function a.preview(...) preview(s,...); a.sync={} end
        w.cut=function(suit,id) return id=='lily' and cuts and cuts[suit] or nil end
        w.worn=row
        w.cb(s)
        a.sync,a.asked={},{}
        return w,f,s,s.added[1],s.added[2],a
    end
    local function list(t) return table.concat(t,' ') end
    local function name(p) return p:match('[^.]+$') end
    -- The closet's own asset, in memory before it wears it: no load of the stage's.
    local function load_quiet(a,p) return a.arrive(p) end
    local CUT2='/Game/Art/Character/SBO/LilyCuts/lily/CH_P_EVE_09.CH_P_EVE_09'
    local SUIT2='/Game/Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09.CH_P_EVE_09'
    local CUTS={[NEW_BODY]=CUT,[SUIT2]=CUT2}
    local function own(s,c)
        return path(s.MeshBody)==LILYR.body and s.MeshBody.bHiddenInGame==true and held(s.MeshBody)==0
            and path(c)==LILYR.body and c.bHiddenInGame==false
    end

    -- A suit's first preview: her own outfit stays, on her own bones, until the cut is loaded through.
    local w,f,s,c,band,a=streamed('lily',CUTS)
    w.coop=true
    w.cb(s)
    a.sync={}
    a.preview(NEW_BODY)
    f.frame()
    assert(#a.sync==0,'No load on the game thread: '..list(a.sync))
    assert(list(a.asked)==CUT,'The cut asked async: '..list(a.asked))
    assert(own(s,c),'Her own outfit until the cut is in, MeshBody her body, hidden')
    f.frame()
    f.tick()
    f.frame()
    assert(own(s,c) and #a.asked==1,'Asked once')
    a.arrive(CUT).loading=true
    f.frame()
    assert(own(s,c),'In memory and still loading: not worn yet')
    w.memory[CUT].loading=false
    w.Stage.READ=1000 -- A look that waits is read each frame, not once a Stage.READ s.
    f.frame()
    w.Stage.READ=0
    assert(path(s.MeshBody)==CUT and s.MeshBody.bHiddenInGame==false and held(s.MeshBody)==0 and path(c)==nil
        and path(band)==LILYR.neck,'In: the cut on MeshBody, the band on')
    assert(s.MeshBody.PhysicsAssetOverride==w.memory[EVE_PHYSICS],"SB's physics asset of the suit stays under the cut")
    assert(logged(w,'stage: CH_P_EVE_03_Body previewed on lily as her cut CH_P_EVE_03_Body'),w.log[#w.log])
    assert(#a.sync==0)
    -- The next suit: the cut she wears stays. A third one before it is in: only the last one goes on.
    a.preview(SUIT2)
    f.frame()
    assert(path(s.MeshBody)==CUT and s.MeshBody.bHiddenInGame==false and held(s.MeshBody)==0,'The last cut stays')
    a.preview(NEW_BODY)
    f.frame()
    assert(path(s.MeshBody)==CUT and #a.asked==2,'A suit whose cut is in memory: at once, nothing asked')
    a.arrive(CUT2)
    f.frame()
    assert(path(s.MeshBody)==CUT,'The cut that waited is not for this suit')
    assert(#a.sync==0,list(a.sync))
    -- off gives EVE the suit of SB's record.
    a.purge(CUT2)
    a.preview(SUIT2)
    f.frame()
    assert(path(s.MeshBody)==CUT)
    w.worn=nil
    w.cb(s)
    assert(path(s.MeshBody)==SUIT2 and s.MeshBody.bHiddenInGame==false and path(c)==nil,"EVE in SB's suit")

    -- SB dresses her own item while the cut loads: the cut does not come on after it.
    w,f,s,c,band,a=streamed('lily',CUTS)
    w.coop=true
    w.cb(s)
    a.preview(NEW_BODY)
    f.frame()
    a.preview(LILYR.body)
    w.dress(s,'EVE',s.MeshBody,0)
    f.frame()
    a.arrive(CUT)
    f.frame()
    f.frame()
    assert(own(s,c),'Her own item: her own outfit stays')

    -- A closet look put on while the cut loads stays; the cut waits under it, hidden.
    w,f,s,c,band,a=streamed('lily',CUTS)
    w.coop=true
    w.cb(s)
    a.preview(NEW_BODY)
    f.frame()
    c.SkeletalMesh,c.OverrideMaterials=LoadAsset(CLOSET),{}
    f.frame()
    a.arrive(CUT)
    f.frame()
    f.tick()
    assert(path(c)==CLOSET and c.bHiddenInGame==false,"The closet's look stays")
    assert(path(s.MeshBody)==CUT and s.MeshBody.bHiddenInGame==true,'The cut under it')

    -- An equip whose rebuild comes before the cut is in: her own outfit, then the cut.
    w,f,s,c,band,a=streamed('lily',CUTS)
    w.coop=true
    w.cb(s)
    a.preview(NEW_BODY)
    a.asked={}
    w.cb(s)
    assert(own(s,c) and #a.sync==0 and list(a.asked)==CUT,'Nothing loaded at the rebuild: '..list(a.sync))
    a.arrive(CUT)
    f.frame()
    assert(path(s.MeshBody)==CUT and s.MeshBody.bHiddenInGame==false and path(c)==nil and path(band)==LILYR.neck)
    w.worn=nil
    w.cb(s)
    assert(path(s.MeshBody)==NEW_BODY,"EVE in SB's suit")

    -- A cut that never comes in: after Ahead.WAIT s the load on the game thread says so, as before.
    w,f,s,c,band,a=streamed('lily',CUTS)
    w.coop=true
    w.cb(s)
    w.gone[CUT]=true
    a.preview(NEW_BODY)
    f.frame()
    assert(own(s,c))
    require('characters.ahead').WAIT=0 -- Its wait is out.
    f.frame()
    local missing='stage: the cut of CH_P_EVE_03_Body not put on lily: '
    local lines=0
    for _,l in ipairs(w.log) do if l:find(missing,1,true) then lines=lines+1 end end
    assert(lines==1,w.log[#w.log])
    f.frame()
    a.asked={}
    a.preview(NEW_BODY)
    f.frame()
    assert(#a.asked==0,'Not asked again, not waited for again')

    -- A PC where the async call does not go: the load on the game thread, as before, said once.
    w,f,s,c,band,a=streamed('lily',CUTS)
    w.coop=true
    w.cb(s)
    a.refuses=true
    a.preview(NEW_BODY)
    f.frame()
    assert(path(s.MeshBody)==CUT and #a.sync==1,'Loaded at once')
    a.preview(SUIT2)
    f.frame()
    local off='stage: no async load (unsupported param type): assets load in their frame'
    assert(path(s.MeshBody)==CUT2 and times(w,off)==1,w.log[#w.log])

    -- Another character previewed whole: Lily stays until each of the other's assets is in.
    w,f,s,c,band,a=streamed('lily')
    w.coop=true
    w.cb(s)
    a.preview(FK.body)
    f.frame()
    assert(own(s,c) and path(s.Mesh_Face_Jali)==LILYR.face and #a.sync==0,'Lily stays: '..list(a.sync))
    local asked=list(a.asked) -- The AnimBP class by its Blueprint.
    assert(asked:find(FK.face,1,true) and asked:find(FK.hair.anim:sub(1,-3),1,true) and not asked:find('_C',1,true),asked)
    for _,p in ipairs(a.asked) do a.arrive(p) end
    f.frame()
    assert(path(s.MeshBody)==FK.body and s.MeshBody.bHiddenInGame==false and path(s.Mesh_Face_Jali)==FK.face
        and path(c)==nil and #a.sync==0,'Kaya whole, nothing loaded on the game thread: '..list(a.sync))

    -- What draws beside the head: the stage body, the follower, both or none.
    local function drawn(s,c)
        local out={}
        if path(s.MeshBody) and not s.MeshBody.bHiddenInGame then out[#out+1]='body '..name(path(s.MeshBody)) end
        if path(c) and not c.bHiddenInGame then out[#out+1]='follower '..name(path(c)) end
        return table.concat(out,' + ')
    end
    -- Lily in Coop (or row, or Online) with SB's writes (its dress fires the hook) and the closet's: on(mesh) a look on
    -- the follower, off(own) taken off as closet/dress.lua does: the stage is asked first (M.character_stage_off), else
    -- own (the follower's mesh before the look, nil for none) goes back. whole(row) ends the loads of that character's
    -- assets. shows(what) reads what draws, a frame later or at once.
    local LOOK='/Game/Mods/SB/BS_60/BS_60.BS_60'
    local function racing(row,online)
        local w,f,s,c,band,a=streamed(row or 'lily',CUTS)
        w.coop=not online
        w.memory[SUIT_MID.path]=SUIT_MID
        w.cb(s)
        a.sync,a.asked={},{}
        local r={w=w,f=f,s=s,c=c,a=a}
        function r.sb(mesh) a.preview(mesh); w.dress(s,'EVE',s.MeshBody,0) end
        function r.on(mesh) c:SetSkeletalMesh(load_quiet(a,mesh),true); c.OverrideMaterials={} end
        function r.off(own)
            if f.look_gone and f.look_gone(s,own==nil) then return end
            c:SetSkeletalMesh(own and load_quiet(a,own) or nil,true)
            c.OverrideMaterials={}
        end
        function r.whole(row)
            for _,p in ipairs({row.body,row.face,row.hair.mesh,(row.hair.anim:gsub('_C$',''))}) do a.arrive(p) end
        end
        function r.shows(what,why)
            local got=drawn(s,c)
            assert(got==what,why..': '..(got=='' and 'the head only' or got)..' in place of '..what)
            assert(#a.sync==0,why..': loaded on the game thread: '..list(a.sync))
        end
        return r
    end
    local OWN,B='follower '..name(LILYR.body),'body '..name(CUT)

    -- A look put on while SB's cut loads, then taken off: the cut, whether it came in under the look or after it. The
    -- closet kept her own body as the mesh before the look.
    for _,late in ipairs({false,true}) do
        local r=racing()
        r.sb(NEW_BODY); r.f.frame()
        r.on(LOOK); r.f.frame()
        if not late then r.a.arrive(CUT); r.f.frame() end
        r.shows('follower '..name(LOOK),'The look, the cut in: '..tostring(not late))
        r.off(LILYR.body)
        r.shows(late and OWN or B,'The look off, in the same frame')
        assert(path(r.s.added[2])==(not late and LILYR.neck or nil),'The band under her cut only')
        r.a.arrive(CUT); r.f.frame(); r.f.tick(); r.f.frame()
        r.shows(B,'After the look')
    end
    -- The closet's row of her own item after that look is such a look too. (Straight over her own outfit it changes no
    -- mesh: the cut shows for a moment, then the closet puts its row on again.)
    local r=racing()
    r.sb(NEW_BODY); r.f.frame()
    r.on(LOOK); r.f.frame(); r.on(LILYR.body); r.f.frame()
    r.a.arrive(CUT); r.f.frame(); r.f.frame()
    r.shows(OWN,'Her own item as a look, the cut in')
    r.off(LILYR.body)
    r.shows(B,'Her own item as a look, off')

    -- A look, SB's suit, the same look again before the cut is in: the look stays, the cut waits under it.
    r=racing()
    r.on(LOOK); r.f.frame()
    r.sb(NEW_BODY); r.f.frame()
    r.off(LILYR.body); r.shows(OWN,"SB's row, its cut not in"); r.f.frame()
    r.on(LOOK); r.f.frame()
    r.a.arrive(CUT); r.f.frame(); r.f.frame()
    r.shows('follower '..name(LOOK),'The same look again')
    r.off(LILYR.body); r.shows(B,'The same look off')
    -- The look of before SB's write, not touched since: the cut takes its place, as without a wait.
    r=racing()
    r.on(LOOK); r.f.frame()
    r.sb(NEW_BODY); r.f.frame(); r.shows('follower '..name(LOOK),'The look while the cut loads')
    r.a.arrive(CUT); r.f.frame(); r.shows(B,'The cut in')

    -- Kaya whole, SB's suit, Kaya again before the cut is in (the same mesh object on MeshBody): Kaya stays.
    r=racing()
    r.sb(FK.body); r.f.frame(); r.whole(FK); r.f.frame()
    r.shows('body '..name(FK.body),'Kaya')
    r.sb(NEW_BODY); r.f.frame(); r.shows('body '..name(FK.body),'Kaya while the cut loads')
    r.sb(FK.body); r.f.frame()
    r.a.arrive(CUT); r.f.frame(); r.f.frame()
    r.shows('body '..name(FK.body),'Kaya again')
    assert(path(r.s.Mesh_Face_Jali)==FK.face and held(r.s.MeshBody)==0,"Kaya's head, none of SB's material objects")
    r.w.worn=nil
    r.w.cb(r.s)
    assert(path(r.s.MeshBody)==FK.body,"EVE in SB's item: "..path(r.s.MeshBody))

    -- A look over Kaya, SB's suit under it, off while its cut loads: her own outfit, no load, then the cut.
    r=racing()
    r.sb(FK.body); r.f.frame(); r.whole(FK); r.f.frame()
    r.on(LOOK); r.f.frame()
    r.sb(NEW_BODY); r.f.frame()
    r.off(nil); r.shows(OWN,'A look over Kaya off'); r.f.frame()
    r.a.arrive(CUT); r.f.frame(); r.shows(B,'Then the cut')
    -- A look off over Kaya's item, her assets not in memory (first preview, or taken by the collector under the look):
    -- her own outfit until they are in.
    for _,first in ipairs({true,false}) do
        r=racing()
        if first then
            r.on(LOOK); r.f.frame(); r.sb(FK.body); r.f.frame()
        else
            r.sb(FK.body); r.f.frame(); r.whole(FK); r.f.frame()
            r.on(LOOK); r.f.frame()
            for _,p in ipairs({FK.body,FK.face,FK.hair.mesh}) do r.a.purge(p) end
        end
        r.off(first and LILYR.body or nil)
        r.shows(OWN,'A look off, Kaya not in memory'); r.f.frame(); r.f.tick(); r.f.frame()
        r.shows(OWN,'Kaya loads')
        r.whole(FK); r.f.frame(); r.shows('body '..name(FK.body),'Kaya once she is in')
    end

    -- Kaya whole, SB's suit loading, a look, its off: her own outfit, then the cut.
    r=racing()
    r.sb(FK.body); r.f.frame(); r.whole(FK); r.f.frame()
    r.sb(NEW_BODY); r.f.frame(); r.on(LOOK); r.f.frame(); r.f.frame()
    r.off(nil); r.f.frame(); r.shows(OWN,'After Kaya and a look, the cut not in')
    r.a.arrive(CUT); r.f.frame(); r.shows(B,'Then the cut, after Kaya and a look')
    -- Kaya's assets come in under a look: she shows after its off.
    r=racing()
    r.on(LOOK); r.f.frame(); r.sb(FK.body); r.f.frame()
    r.off(LILYR.body); r.on(LOOK); r.f.frame()
    r.whole(FK); r.f.frame(); r.f.frame(); r.shows('follower '..name(LOOK),'Kaya in under a look')
    r.off(LILYR.body); r.f.frame(); r.shows('body '..name(FK.body),'Kaya after the look')
    -- Scarlet whole keeps her own material while SB's suit loads.
    r=racing()
    r.sb(FS.body); r.f.frame()
    for _,p in ipairs(r.a.asked) do r.a.arrive((p:gsub('_C$',''))) end
    r.f.frame(); r.shows('body '..name(FS.body),'Scarlet')
    r.sb(NEW_BODY); r.f.frame()
    assert(r.s.MeshBody.OverrideMaterials[FS.materials[1].slot+1].path==FS.materials[1].path and held(r.s.MeshBody)==1,
        'Her material while the cut loads')
    -- A cut, a suit with no cut, a suit whose cut loads: her own bones lead, not the first cut's.
    r=racing()
    r.a.arrive(CUT2); r.sb(SUIT2); r.f.frame(); r.sb(NEW_HAIR); r.f.frame()
    r.sb(NEW_BODY); r.f.frame()
    r.shows(OWN,'Her own outfit while the next cut loads')
    assert(path(r.s.MeshBody)==LILYR.body,'Her own bones: '..path(r.s.MeshBody))
    -- SB's write that no frame has read yet when the look goes off: read first.
    r=racing()
    r.whole(FK); r.on(LOOK); r.f.frame()
    r.sb(FK.body); r.off(LILYR.body)
    r.shows('body '..name(FK.body),"SB's write of Kaya in the same frame")
    for _,ready in ipairs({true,false}) do
        r=racing()
        if ready then r.a.arrive(CUT) end
        r.on(LOOK); r.f.frame()
        r.sb(NEW_BODY); r.off(LILYR.body)
        r.shows(ready and B or OWN,"SB's write of the same frame, the cut in memory: "..tostring(ready))
    end
    -- Kaya whole waits under a look: nothing is looked up while the look rests.
    r=racing()
    r.sb(FK.body); r.f.frame(); r.whole(FK); r.f.frame()
    r.on(LOOK); r.f.frame(); r.f.frame()
    local U,finds=require('core.unreal'),0
    local object_at=U.object_at
    U.object_at=function(p,ctx) finds=finds+1; return object_at(p,ctx) end
    for _=1,5 do r.f.frame() end
    assert(finds==0,'A look at rest over Kaya: '..finds..' lookups')
    -- One of Kaya's assets not in after its wait: the look that showed stays, nothing is loaded on the game thread, at
    -- each preview of her. off gives EVE SB's item.
    r=racing()
    r.w.gone[FK.face]=true
    r.sb(FK.body); r.f.frame()
    r.a.arrive(FK.body); r.a.arrive(FK.hair.mesh); r.a.arrive((FK.hair.anim:gsub('_C$','')))
    require('characters.ahead').WAIT=0
    r.f.frame(); r.f.frame(); r.shows(OWN,'Kaya without her face')
    r.a.arrive(CUT); r.sb(NEW_BODY); r.f.frame(); r.shows(B,'The next suit')
    r.sb(FK.body); r.f.frame(); r.f.frame(); r.shows(B,'Kaya without her face again')
    assert(times(r.w,'stage: SBO_Kaya_Body not previewed as kaya in place of lily: '..name(FK.face)
        ..' cannot be loaded')==2,r.w.log[#r.w.log])
    r.w.worn=nil
    r.w.cb(r.s)
    assert(path(r.s.MeshBody)==FK.body,"EVE in SB's item: "..path(r.s.MeshBody))
    -- Another worn row: the closet gives an SB suit back itself, since it kept the suit's materials. Where it would
    -- leave the follower empty the row's own outfit shows.
    r=racing('kaya')
    r.sb(NEW_BODY); r.f.frame(); r.on(LOOK); r.f.frame()
    assert(r.f.look_gone(r.s,false)==false and drawn(r.s,r.c)=='follower '..name(LOOK),
        "The suit is the closet's to give")
    r.off(nil); r.shows('follower '..name(FK.body),'Nothing to give back')
    assert(r.f.look_gone(r.w.make('/Game/Maps/B/B_P.B_P'),true)==false,'Another stage: not ours')
    -- The closet's row of the worn character's own item over an SB suit, alone or between two other looks. It is a look
    -- too: the suit stays what is under it, for the closet to give back. SB's colour then goes on that suit again.
    for _,x in ipairs({{'kaya'},{'kaya',true},{'raven'},{'raven',true},{'lily',true}}) do
        local row=Roster.get(x[1])
        for _,between in ipairs({false,true}) do
            local why=x[1]..(x[2] and ' Online' or ' in Coop')..(between and ', between two looks' or '')
            r=racing(x[1],x[2])
            r.sb(NEW_HAIR); r.f.frame(); r.shows('follower '..name(NEW_HAIR),why..': the suit')
            if between then r.on(LOOK); r.f.frame() end
            r.on(row.body); r.f.frame(); r.f.tick(); r.f.frame()
            r.shows('follower '..name(row.body),why..': the row of the own item')
            if between then r.on(LOOK); r.f.frame() end
            r.off(NEW_HAIR); r.f.frame(); r.shows('follower '..name(NEW_HAIR),why..': the suit again')
            r.s.MeshBody:SetMaterial(0,PAINT); r.f.tick()
            assert(r.c.OverrideMaterials[1]==PAINT and logged(r.w,
                "stage: SB's colour on "..name(NEW_HAIR)..' copied to '..x[1]),why..': '..r.w.log[#r.w.log])
        end
    end
    -- SB rebuilds the stage in that suit under a closet look, another one or that row: her own outfit until the closet
    -- wears its look again. The suit is still what is under it.
    for _,x in ipairs({LOOK,FK.body}) do
        r=racing('kaya')
        r.sb(NEW_HAIR); r.f.frame(); r.on(x); r.f.frame()
        r.w.cb(r.s); r.shows('follower '..name(FK.body),'The rebuild under '..name(x))
        if x==LOOK then r.on(x) end
        r.f.frame(); r.shows('follower '..name(x),'The look again after the rebuild')
        r.off(NEW_HAIR); r.f.frame(); r.shows('follower '..name(NEW_HAIR),'The suit after '..name(x)..' and a rebuild')
    end
    -- Another suit of SB's at the rebuild, its cut not in: the one before is not under the look any more.
    r=racing(nil,true)
    r.sb(NEW_HAIR); r.f.frame(); r.on(LOOK); r.f.frame()
    r.sb(NEW_BODY); r.w.cb(r.s); r.on(LOOK); r.f.frame()
    r.off(NEW_HAIR); r.shows(OWN,'Another suit since the look')
    -- The next map's stage, dressed in that suit: no look covers it there.
    r=racing('kaya')
    r.sb(NEW_HAIR); r.f.frame(); r.on(LOOK); r.f.frame()
    r.s.alive=false
    r.w.studio=addable(r.w,shows(r.w.make('/Game/Maps/B/B_P.B_P')))
    preview(r.w.studio,NEW_HAIR)
    r.w.cb(r.w.studio)
    local c2=r.w.studio.added[1]
    c2:SetSkeletalMesh(load_quiet(r.a,LOOK),true); r.f.frame()
    assert(r.f.look_gone(r.w.studio,false)==true and drawn(r.w.studio,c2)=='follower '..name(FK.body),
        'Another stage: '..drawn(r.w.studio,c2))
    -- SB dresses that item itself under its closet row: no suit is under it any more.
    for _,rebuilt in ipairs({false,true}) do
        r=racing('kaya')
        r.sb(NEW_HAIR); r.f.frame(); r.on(FK.body); r.f.frame()
        if rebuilt then r.w.cb(r.s) end
        r.sb(FK.body); r.f.frame()
        r.off(NEW_HAIR); r.f.frame()
        r.shows('follower '..name(FK.body),"SB's own item of hers under its closet row, rebuilt: "..tostring(rebuilt))
    end
    -- Online: a suit with no cut on the follower, a look, a suit whose cut loads, the look off: the cut once it is in.
    r=racing(nil,true)
    r.sb(NEW_HAIR); r.f.frame(); r.shows('follower '..name(NEW_HAIR),'Online: a suit with no cut')
    r.on(LOOK); r.f.frame(); r.sb(NEW_BODY); r.f.frame()
    r.off(LILYR.body); r.f.frame(); r.shows(OWN,'Online: the look off while the cut loads')
    r.a.arrive(CUT); r.f.frame(); r.shows(B,'Online: the cut')
    -- The cut in under the look: it shows at the off.
    r=racing(nil,true)
    r.sb(NEW_HAIR); r.f.frame(); r.sb(NEW_BODY); r.f.frame(); r.on(LOOK); r.f.frame()
    r.a.arrive(CUT); r.f.frame()
    r.off(NEW_HAIR); r.shows(B,'Online: the cut that came in under the look')
    -- Her own body, taken by the collector while a cut shows, leads a suit with no cut: asked async too.
    r=racing(nil,true)
    r.a.arrive(CUT); r.sb(NEW_BODY); r.f.frame()
    r.a.purge(LILYR.body)
    r.sb(NEW_HAIR); r.f.frame(); r.shows(B,'Online: the cut while her own body loads')
    r.a.arrive(LILYR.body); r.f.frame(); r.shows('follower '..name(NEW_HAIR),'Online: then the suit')
    r.w.calls={}
    for _=1,3 do r.f.frame(); r.f.tick() end
    assert(#r.w.calls==0,'Online, at rest: '..#r.w.calls..' writes')
    -- Online: a cut that is not on this PC gives the suit itself, with SB's materials.
    r=racing(nil,true)
    r.w.gone[CUT]=true
    r.sb(NEW_BODY); r.f.frame()
    require('characters.ahead').WAIT=0
    r.f.frame(); r.shows('follower '..name(NEW_BODY),'Online: no cut on this PC')
    assert(r.c.OverrideMaterials[1]==SUIT_MID and path(r.s.MeshBody)==LILYR.body,"The suit's material")
    -- Online: a cut on the stage body, shown or under a look, is never SB's value. EVE gets SB's suit back at off and
    -- at a rebuild with no row worn. It holds after SB rebuilt the stage in a suit whose cut still loads.
    for _,under in ipairs({false,true}) do for _,how in ipairs({'off','not worn','rebuilt'}) do
        r=racing(nil,true)
        r.a.arrive(CUT); r.sb(NEW_BODY); r.f.frame(); r.shows(B,'Online: her cut')
        if under then r.on(LOOK); r.f.frame() end
        if how=='rebuilt' then r.sb(SUIT2); r.w.cb(r.s) end
        if how=='off' then r.f.off() else r.w.worn=nil; r.w.cb(r.s) end
        r.shows('body '..name(how=='rebuilt' and SUIT2 or NEW_BODY),'Online: EVE, '..how)
        assert(path(r.s.MeshBody)==(how=='rebuilt' and SUIT2 or NEW_BODY),
            "Online: EVE in SB's suit, "..how..': '..path(r.s.MeshBody))
    end end
    -- Online: SB dresses her own item over a cut under a look. That cut is gone for good: the next wait never looks for
    -- it.
    r=racing(nil,true)
    r.a.arrive(CUT2); r.sb(SUIT2); r.f.frame(); r.on(LOOK); r.f.frame()
    r.sb(LILYR.body); r.f.frame()
    r.a.purge(CUT2)
    r.sb(NEW_BODY); r.f.frame(); r.shows('follower '..name(LOOK),'Online: the look over her own item')
    assert(path(r.s.MeshBody)==LILYR.body,'Her own bones: '..path(r.s.MeshBody))

    -- Her own body taken by the collector while a cut or Kaya shows (nothing on the stage wears it): loaded again it is
    -- another object. Her own outfit then goes on once, by a suit with no cut, by the closet's row of her own item and
    -- by its off. It was taken for a new write at each frame, for good.
    r=racing()
    r.whole(FK); r.sb(FK.body); r.f.frame()
    r.a.purge(LILYR.body); r.a.arrive(LILYR.body)
    r.on(LOOK); r.f.frame(); r.w.calls={}
    for _=1,3 do r.f.frame(); r.f.tick() end
    r.shows('follower '..name(LOOK),'A look over Kaya, her own body loaded again')
    assert(#r.w.calls==0,'The look at rest: '..#r.w.calls..' writes')
    -- The look waits for it, Kaya stays meanwhile. A look taken off before it is in never comes on.
    for _,left in ipairs({false,true}) do
        r=racing()
        r.whole(FK); r.sb(FK.body); r.f.frame()
        r.a.purge(LILYR.body)
        r.on(LOOK); r.f.frame(); r.shows('body '..name(FK.body),'Her own body loads under Kaya')
        if left then r.off(nil) end
        r.a.arrive(LILYR.body); r.f.frame(); r.f.frame()
        r.shows(left and 'body '..name(FK.body) or 'follower '..name(LOOK),
            'Her own body in, the look left: '..tostring(left))
    end
    -- So does the next suit: her own look comes back on the stage before its cut goes on.
    r=racing()
    r.whole(FK); r.a.arrive(CUT); r.sb(FK.body); r.f.frame()
    r.a.purge(LILYR.body)
    r.sb(NEW_BODY); r.f.frame(); r.shows('body '..name(FK.body),'Her own body loads before the cut')
    r.a.arrive(LILYR.body); r.f.frame(); r.shows(B,'Then the cut, her own body in')
    for _,by in ipairs({'suit','row','kaya'}) do
        r=racing()
        r.a.arrive(CUT); r.whole(FK)
        r.sb(by=='kaya' and FK.body or NEW_BODY); r.f.frame()
        r.a.purge(LILYR.body)
        if by=='suit' then
            r.sb(NEW_HAIR); r.f.frame(); r.shows(B,'Her own body loads')
            r.a.arrive(LILYR.body); r.f.frame()
        else r.a.arrive(LILYR.body); r.on(LILYR.body); r.f.frame() end
        r.shows(OWN,'Her own outfit, loaded again by '..by)
        assert(path(r.s.added[2])==nil,'No band on it')
        r.w.calls={}
        for _=1,3 do r.f.frame(); r.f.tick() end
        assert(#r.w.calls==0,'At rest, by '..by..': '..#r.w.calls..' writes, '..tostring(r.w.calls[1]))
        if by~='suit' then r.off(nil); r.f.frame(); r.shows(by=='row' and B or 'body '..name(FK.body),'Off again') end
    end

    -- Something shows the stage body as SB writes: hidden again while the cut loads, never drawn over her own outfit.
    r=racing()
    r.s.MeshBody.bHiddenInGame=false
    r.sb(NEW_BODY); r.f.frame(); r.shows(OWN,'The stage body shown by something else')

    -- A cut that is not in after its wait is not loaded on the game thread. Her own outfit shows, as for a suit with no
    -- cut: after her own outfit, after another cut, under a look and at an equip's rebuild.
    for _,from in ipairs({'own','cut','look','equip'}) do
        r=racing()
        r.w.gone[CUT]=true
        if from=='cut' then r.a.arrive(CUT2); r.sb(SUIT2); r.f.frame(); r.shows('body '..name(CUT2),'Another cut') end
        r.sb(NEW_BODY); r.f.frame()
        if from=='look' then r.on(LOOK); r.f.frame() end
        require('characters.ahead').WAIT=0
        r.f.frame()
        if from=='look' then r.shows('follower '..name(LOOK),'The look'); r.off(LILYR.body); r.f.frame() end
        if from=='equip' then r.w.cb(r.s); r.a.sync={} end
        r.shows(OWN,'A cut that never comes in, from '..from)
        assert(path(r.s.MeshBody)==LILYR.body,'On her own bones: '..path(r.s.MeshBody))
    end

    -- Her skin and her neck band under a closet look: asked async, on once each is in. The row's band shows until the
    -- suit's own one is in. beside names them for the closet's warm (closet/equip/studio.lua), which waits for them.
    local BAND='/Game/Art/Character/SBO/Lily/SBO_Lily_Artemis_Neck_T.SBO_Lily_Artemis_Neck_T'
    local necks=LILYR.necks
    LILYR.necks,LILYR.skin={[CLOSET]=BAND},{[SKIN_MAT]=OUR}
    w,f,s,c,band,a=streamed('lily')
    local look=LoadAsset(CLOSET)
    look.Materials={{MaterialInterface=LoadAsset(NEW_MAT)},{MaterialInterface=LoadAsset(SKIN_MAT)}}
    assert(list(f.beside(s,CLOSET))==BAND..' '..OUR,list(f.beside(s,CLOSET)))
    assert(list(f.beside(s,NEW_HAIR,{NEW_MAT,SKIN_MAT}))==LILYR.neck..' '..OUR,"A variant's own materials count")
    assert(#f.beside(w.make('/Game/Maps/B/B_P.B_P'),CLOSET)==0,'Another stage: none')
    a.sync={}
    f.beside(s,'/Game/Mods/SB/BS_99/BS_99.BS_99')
    assert(#a.sync==0,'A mesh that is not in memory is never loaded: '..list(a.sync))
    look.Materials={LoadAsset(NEW_MAT),LoadAsset(SKIN_MAT)} -- The fake's GetMaterial reads the objects.
    a.sync={}
    c.SkeletalMesh,c.OverrideMaterials=look,{}
    f.frame()
    assert(#a.sync==0 and list(a.asked)==BAND..' '..OUR,'Asked async: '..list(a.asked)..' / '..list(a.sync))
    assert(held(c)==0 and path(band)==LILYR.neck,"The look as the closet put it, the row's band")
    a.arrive(OUR)
    f.frame()
    assert(c.OverrideMaterials[2]==w.memory[OUR] and path(band)==LILYR.neck,'Her skin on, the band still loading')
    a.arrive(BAND)
    f.frame()
    assert(path(band)==BAND and #a.sync==0,'The band of that suit')
    assert(times(w,"stage: lily's skin on BS_11: slot 1 MI_CH_P_EVE_08_Skin as SBO_Lily_Skin_Test")==1)
    w.reads=0
    f.frame()
    assert(w.reads==0,'All in: no slot read again')
    -- The row's own band, taken by the collector while her own outfit showed.
    c.SkeletalMesh,c.OverrideMaterials=LoadAsset(LILYR.body),{}
    f.frame()
    assert(path(band)==nil)
    a.purge(LILYR.neck)
    a.asked={}
    c.SkeletalMesh,c.OverrideMaterials=LoadAsset(NEW_HAIR),{}
    a.sync={}
    f.frame()
    assert(list(a.asked)==LILYR.neck and #a.sync==0 and path(band)==nil,'The band asked: '..list(a.sync))
    a.arrive(LILYR.neck)
    f.frame()
    assert(path(band)==LILYR.neck and band.bHiddenInGame==false)
    w.worn=nil
    w.cb(s)
    assert(#f.beside(s,CLOSET)==0,'No fit mode: none')
    -- A band and a skin material that are not in after their wait: never loaded on the game thread (the closet may know
    -- them as late too). The row's band and EVE's skin show, said once.
    for _,gone in ipairs({BAND,OUR}) do
        local w,f,s,c,band,a=streamed('lily')
        local look=a.arrive(CLOSET)
        look.Materials={a.arrive(NEW_MAT),a.arrive(SKIN_MAT)}
        w.gone[gone]=true
        a.arrive(gone==BAND and OUR or BAND)
        c.SkeletalMesh,c.OverrideMaterials=look,{}
        f.frame()
        require('characters.ahead').WAIT=0
        f.frame(); f.frame()
        assert(#a.sync==0,'Loaded on the game thread: '..list(a.sync))
        assert(path(band)==(gone==BAND and LILYR.neck or BAND) and held(c)==(gone==OUR and 0 or 1),
            'The other one is on')
        local said=gone==BAND and 'stage: '..name(BAND)..' cannot be loaded: lily wears '..name(LILYR.neck)
            ..' under BS_11' or 'stage: no skin on lily for '..name(SKIN_MAT)..': '..name(OUR)..' cannot be loaded'
        assert(times(w,said)==1,w.log[#w.log])
    end
    LILYR.necks,LILYR.skin=necks,nil
    EInternalObjectFlags,EObjectFlags=nil,nil
end
LILY.skin=LILY_SKIN
-- SB's Equipment page shows EVE's hair parts right after its rebuild event (FUN_141dc1120): hidden again under
-- hide_hair, said once. A row's own hair on Mesh_Frindge stays shown. off gives EVE's hair back shown.
for _,id in ipairs({'raven','hazel','scarlet'}) do -- No hair of her own; no follower (hide_face); her own hair.
    local hw,hf,hs=fit_world()
    local own_hair=Roster.get(id).hair~=nil
    hw.worn=id
    hw.cb(hs)
    for _=1,2 do
        hs.Mesh_Frindge.bHiddenInGame,hs.Mesh_Ponytail.bHiddenInGame=false,false
        hf.tick()
        assert(hs.Mesh_Ponytail.bHiddenInGame==true,id..": EVE's ponytail hidden again")
        assert(hs.Mesh_Frindge.bHiddenInGame==not own_hair,id..": EVE's fringe hidden again, her own hair shown")
    end
    assert(times(hw,"stage: SB showed EVE's hair on "..id..': hidden again')==1,id..': said once')
    hw.worn=nil
    hw.cb(hs)
    assert(hs.Mesh_Frindge.bHiddenInGame==false and hs.Mesh_Ponytail.bHiddenInGame==false,id..": EVE's hair back")
end
-- A suit row (Raven in EVE's suits): her body is a suit SB can put on too. After another suit's preview SB's dress of
-- that one gives her own outfit back: the mesh on MeshBody does not change, only the dress hook tells. Her skin goes on
-- the other suit's skin slots. Another row in her place takes it off a kept suit.
w,f,s=fit_world()
local BUNNY=Roster.get('raven_47')
w.worn='raven_47'
w.cb(s)
c=s.added[1]
assert(path(c)==BUNNY.body and c.OverrideMaterials[1].path==BUNNY.materials[1].path,'Her outfit with her skin')
local EVE_SKIN
for from in pairs(BUNNY.skin) do EVE_SKIN=EVE_SKIN or from end
sb_dress(s,NEW_BODY,{LoadAsset(EVE_SKIN)})
w.dress(s,'EVE',s.MeshBody,0)
f.frame()
assert(path(c)==NEW_BODY and path(s.MeshBody)==BUNNY.body,'Another suit on her')
assert(c.OverrideMaterials[1].path==BUNNY.skin[EVE_SKIN],'Her skin on it')
sb_dress(s,BUNNY.body,{LoadAsset(EVE_SKIN)})
f.frame()
assert(path(c)==NEW_BODY,"No dress seen: the mesh is the row's own, nothing to move")
w.dress(s,'EVE',s.MeshBody,0)
f.frame()
assert(path(c)==BUNNY.body and c.OverrideMaterials[1].path==BUNNY.materials[1].path
    and s.MeshBody.bHiddenInGame==true,'That suit again: her outfit with her skin')
assert(w.log[#w.log]=='stage: raven_47 in her own outfit (CH_P_EVE_47 is her own suit)',w.log[#w.log])
print('characters_stage_test ok')
