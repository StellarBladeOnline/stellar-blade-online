-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/mmo/bodies/bodies.lua with build.lua, load.lua and outfit.lua on a fake UE: a look to its roster row, an
-- unknown look and a mesh with no Skeleton as EVE's base suit (one line a look), the keeper holding each clip, the
-- reload sweep, the display file's lines, the real-size claim, a slot reused by another player, a new EVE, no
-- collision, the core clips at the first slot, rb_need, a name change with no rebuild, a session end, her Mesh's
-- offset, realm view and realm display, the line on how the bodies are lit said once. The realm AnimBP: missing,
-- every body is single-node with one log line; loaded, each body runs it (URO on, shadows on, EvePonytail on EVE
-- bodies) and the display file carries one vars line read
-- once per class, the two UFunctions and the two slot FNames. Tiers (DESIGN 10.4): a simple body's setup, the flip
-- back and forth on the same actor, the realm view word on each change. Name tags (10.7): on full bodies with a name,
-- drawn and under 30 m from her camera only, the text kept up with the name. Gear (10.2): by the file's gear bits, the
-- sword or the rifle at the hand socket on the full tier, the bike on both tiers, shown and hidden with no rebuild;
-- gear 8 (#240) the sword folded at SC_SwordingPoint, its mesh and its fold and unfold clips loaded for it alone, once
-- each, none for a ponytail the outfit hides.
-- The bench (DESIGN 13): post, hair and springs off on a full body, cold's core set skipped, all back on. The realm
-- tick's time by part (online/mmo/took.lua, issue #226): each pass marks its parts in order, each asset load is timed
-- with its path. A pass given the tick's status text reads no status of its own.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local U=require('core.unreal')
local calls={}
local addr=0x10000
local memory={}
local function describe(v)
    if type(v)=='table' then
        if v.name then return v.name end
        local keys={}
        for k in pairs(v) do keys[#keys+1]=k end
        table.sort(keys)
        local out={}
        for _,k in ipairs(keys) do out[#out+1]=k..'='..describe(v[k]) end
        return '{'..table.concat(out,',')..'}'
    end
    return tostring(v)
end
local BASE={}
local function new(name,fields)
    addr=addr+0x100
    local o={name=name,addr=addr,alive=true}
    for k,v in pairs(fields or {}) do o[k]=v end
    return setmetatable(o,{__index=function(t,k)
        if BASE[k] then return BASE[k] end
        if k=='bHiddenInGame' then return false end
        return function(self,...)
            local a={...}
            for i=1,select('#',...) do a[i]=describe(a[i]) end
            calls[#calls+1]=t.name..' '..k..' '..table.concat(a,' ')
        end
    end})
end
BASE.IsValid=function(self) return self.alive end
-- SB's Actor takes (bNewActorEnableCollision, inFastUpdate): its parameter list at 0x1464cb620 holds two bools (Ghidra,
-- build 26123051). UE4SS refuses a call with one ("UFunction expected 2 parameters, received 1").
BASE.SetActorEnableCollision=function(self,...)
    local n=select('#',...)
    if n~=2 then error('UFunction expected 2 parameters, received '..n) end
    calls[#calls+1]=self.name..' SetActorEnableCollision '..tostring((...))..' '..tostring(select(2,...))
end
-- SB's PrimitiveComponent takes (InCollisionProfileName, bUpdateOverlaps): its function params at 0x146e64550 name two
-- properties (Ghidra, build 26123051).
BASE.SetCollisionProfileName=function(self,...)
    local n=select('#',...)
    if n~=2 then error('UFunction expected 2 parameters, received '..n) end
    calls[#calls+1]=self.name..' SetCollisionProfileName '..describe((...))..' '..tostring(select(2,...))
end
BASE.IsA=function(self,class) return rawget(self,'class_of')==class end
BASE.type=function() return 'UObject' end
BASE.GetFullName=function(self) return 'Object '..(self.path or self.name) end
BASE.GetAddress=function(self) return self.addr end
local n_actor,n_comp=0,0
BASE.AddComponentByClass=function(self,cls)
    n_comp=n_comp+1
    local c=new('C'..n_comp)
    c.class=cls.name
    if cls.name=='/Script/Engine.SceneComponent' and not rawget(self,'root') then rawset(self,'root',c) end
    calls[#calls+1]=self.name..' AddComponentByClass '..cls.name..' '..c.name
    return c
end
BASE.SetAnimationMode=function(self,m)
    rawset(self,'anim',rawget(self,'anim') or new(self.name..'_anim'))
    calls[#calls+1]=self.name..' SetAnimationMode '..m
end
BASE.GetAnimInstance=function(self) return rawget(self,'anim') end
local abp_meshes={} -- The meshes given the realm class.
BASE.SetAnimClass=function(self,c)
    -- A class the engine collected is freed memory: SB's InitAnim (0x1441137c0) reads it and the game crashes (#229).
    if c and c.alive==false then error('SetAnimClass with a collected class: '..c.name) end
    if c and c.name=='SBO_Realm_AnimBP_C' then
        abp_meshes[#abp_meshes+1]=self
        rawset(self,'anim',rawget(self,'anim') or new(self.name..'_anim'))
        rawset(rawget(self,'anim'),'class_of',c)
    end
    calls[#calls+1]=self.name..' SetAnimClass '..(c and c.name or 'nil')
end
BASE.K2_GetComponentLocation=function(self) return rawget(self,'at') or {X=100,Y=200,Z=300} end
BASE.SetSkeletalMesh=function(self,m) self.SkeletalMesh=m; calls[#calls+1]=self.name..' SetSkeletalMesh '..m.name end
BASE.K2_DestroyActor=function(self) self.alive=false; calls[#calls+1]=self.name..' K2_DestroyActor' end
BASE.ActorHasTag=function(self,tag)
    for _,t in ipairs(rawget(self,'Tags') or {}) do if t==tag then return true end end
    return false
end
local CLASSES={}
local function class(p)
    CLASSES[p]=CLASSES[p] or new(p)
    return CLASSES[p]
end
local world=new('World')
world.SpawnActor=function(_,cls,at)
    n_actor=n_actor+1
    local a=new('Actor_'..n_actor)
    a.path='/Game/Map.Map:PersistentLevel.Actor_'..n_actor
    memory[a.path]=a
    calls[#calls+1]='World SpawnActor '..cls.name..' '..describe(at)..' '..a.name
    return a
end
local function her(name)
    return new(name,{GetWorld=function() return world end,K2_GetActorLocation=function() return {X=100,Y=200,Z=300} end,
        Mesh=new(name..'_Mesh',{RelativeLocation={X=0,Y=0,Z=-90},RelativeRotation={Pitch=0,Yaw=-90,Roll=0}})})
end
local eve=her('EVE')
-- Assets: meshes carry a Skeleton.
local SKEL=new('Skel')
local function mesh(p) memory[p]=new(p:match('[^.]+$'),{Skeleton=SKEL}); return memory[p] end
local function asset(p) memory[p]=new(p:match('[^.]+$')); return memory[p] end
StaticFindObject=function(p) return memory[p] end
LoadAsset=function() end
FName=function(s) return s end
local Paths=require('online.mmo.bodies.paths')
local Looks=require('online.mmo.bodies.looks')
local Bodies=require('online.mmo.bodies.bodies')
-- The view bits: SBO Xion's zone (type 5, like SB's solo areas) hides no body; an SB solo area and photo mode still do.
assert(Bodies.view_bits('0',5,'Zone_SBO_Xion')==0,'SBO Xion counted as a solo area')
assert(Bodies.view_bits('0',5,'Zone_SBO_Outlands_WL')==0 and Bodies.view_bits('0',5,'Zone_SBO_Outlands_GD')==0,
    'Outlands counted as a solo area')
assert(Bodies.view_bits('0',5,'Zone_Xion_10')==2 and Bodies.view_bits('0',2,nil)==2,'an SB solo area')
assert(Bodies.view_bits('0',1,'Zone_Xion_10')==0 and Bodies.view_bits('0',nil,nil)==0,'an open area')
assert(Bodies.view_bits('1',5,'Zone_SBO_Xion')==1 and Bodies.view_bits('1',3,'Zone_E03')==3,'photo mode')
asset(Bodies.LOCO)
mesh(Paths.FACE)
mesh(Paths.BASE_BODY)
for _,look in ipairs({3}) do
    local r=Looks[look]
    mesh(r.body); mesh(r.face); mesh(r.hair); asset(r.hair_anim)
end
memory[Looks[2].body]=new('RavenNoSkel') -- A mesh with a null Skeleton.
local clips={}
for _,c in ipairs(require('online.mmo.bodies.clips')) do clips[c.name]=c; clips[c.id]=c end
for _,n in ipairs(Bodies.CORE) do asset(clips[n].path..'.'..n) end
asset(clips[1583].path..'.'..clips[1583].name) -- Proto_Run, for rb_need.

local files,asks,logs,skel={},{},{},{}
local status='realm_bodies slots=0 rb_need=-'
local view=0
local camera=nil -- Her camera's place, nil: none (no tag).
local n_tag=0
local Build=require('online.mmo.bodies.build')
local function fresh(took)
    return Bodies.new({took=took,read=function(n) return files[n] end,write=function(n,t) files[n]=t; return true end,
        ask=function(l) asks[#asks+1]=l; return true end,her=function() return eve end,
        address=U.address,valid=U.valid,status=function() return status end,
        skel={claim=function(who,body) skel[#skel+1]='claim '..who..' '..body.name; return true,'real size on' end,
            release=function(who) skel[#skel+1]='release '..who; return true,'real size off' end},
        log=function(l) logs[#logs+1]=l end,view=function() return view end,camera=function() return camera end,
        outfit=require('online.mmo.bodies.outfit').new({rows=function() return {} end}),
        load=require('online.mmo.bodies.load'),
        build=Build.new({find=class,valid=U.valid,value=function(v) return v end,identity=function() return {} end,
            label=function(actor,size)
                n_tag=n_tag+1
                local t=new('Tag'..n_tag)
                calls[#calls+1]=actor.name..' label '..size..' '..t.name
                return t
            end})})
end
local ZERO='01'..string.rep('00',23)
local function bodies_file(lines) return 'gen 1\n'..table.concat(lines,'\n')..'\n' end
local function b(slot,who,look,name) return ('b %d f %d %d %s %s 0'):format(slot,who,look,ZERO,name or '-') end
local function called(pattern)
    for _,c in ipairs(calls) do if c:find(pattern,1,true) then return c end end
end
local function count(list,pattern)
    local n=0
    for _,c in ipairs(list) do if c:find(pattern,1,true) then n=n+1 end end
    return n
end
local function passes(B,n) for _=1,n or 30 do B.pass() end end
local function actor_of(slot)
    local text=files['sbo-realm-display.txt'] or ''
    local a=text:match('body '..slot..' %d+ (0x%x+)')
    return a and tonumber(a)
end

-- reload sweep: a tagged actor of an earlier load is destroyed at the first pass, an untagged one at a listed path
-- is left, the file emptied.
local old=new('OldBody',{Tags={'SBORealmBody'}})
local other=new('NotOurs')
memory['/Game/Map.Map:PersistentLevel.Old']=old
memory['/Game/Map.Map:PersistentLevel.Other']=other
files['sbo-realm-actors.txt']='/Game/Map.Map:PersistentLevel.Old\n/Game/Map.Map:PersistentLevel.Other\n'
local B=fresh()
status=''
B.pass()
assert(not old.alive and other.alive and files['sbo-realm-actors.txt']=='')
-- No realm_bodies line (no realm): nothing asked, no file.
assert(files['sbo-realm-display.txt']==nil and #asks==0)
-- Nothing drawn: no display file, no realm display; realm view sent once.
status='realm_bodies slots=0 rb_need=-'
B.pass()
assert(files['sbo-realm-display.txt']==nil and count(asks,'realm display')==0)
assert(asks[1]=='realm view 0' and #asks==1)
view=1
B.pass()
assert(asks[2]=='realm view 1' and #asks==2)
B.pass()
assert(#asks==2)
-- A bodies file while the native part says no slot (an earlier game run's file): nothing built.
files['sbo-realm-bodies.txt']=bodies_file({b(191,1,3)})
passes(B,5)
assert(not called('SpawnActor'))

-- look to row (Kaya, look 3), no collision, mesh offset from her Mesh, real size claims, core set preloaded at join,
-- keeper holds assets, display file contents.
status='realm_bodies slots=1 rb_need=-'
passes(B)
local kaya=Looks[3]
assert(called('SetSkeletalMesh '..kaya.body:match('[^.]+$')),'Kaya body')
assert(called('SetSkeletalMesh '..kaya.face:match('[^.]+$')) and called('SetMasterPoseComponent'))
assert(called('SetSkeletalMesh '..kaya.hair:match('[^.]+$')) and called('SetAnimClass '..kaya.hair_anim:match('[^.]+$')))
assert(called('K2_SetRelativeRotation {Pitch=-90,Roll=-90,Yaw=0}'),'hair rotation')
assert(called('K2_AttachToComponent C2 Bip001-Head'),'hair at the head socket')
assert(called('Actor_1 SetActorEnableCollision false false') and called('C2 SetCollisionProfileName NoCollision true'),
    'no collision')
assert(called('C2 K2_SetRelativeLocation {X=0,Y=0,Z=-90}') and called('C2 K2_SetRelativeRotation {Pitch=0,Roll=0,Yaw=-90}'),
    'mesh offset from her Mesh')
assert(called('C2 PlayAnimation IdleRun_BS_Peaceful true') and called('C1 SetHiddenInGame true true'))
-- animbp missing falls back: no realm class in this game, a single-node body, one log line, no vars line.
assert(called('C2 SetAnimationMode 1') and not called('SetAnimClass SBO_Realm_AnimBP_C'))
assert(count(logs,'the realm AnimBP does not load')==1,'fallback log line')
assert(skel[1]=='claim online.mmo SBO_Kaya_Body','real size claims: '..tostring(skel[1]))
for _,n in ipairs(Bodies.CORE) do assert(called('SetAnimation '..n),'core clip kept: '..n) end
local display=files['sbo-realm-display.txt']
assert(display:find('\nbody 191 1 0x%x+ 0x%x+ 0x%x+ f\n'),display)
assert(not display:find('\nvars ') and not display:find('\nfn ') and not display:find('\nslot '),display)
assert(display:find('\nclip 0 0x%x+\n') and display:find('\nclip '..clips['Proto_Jump_Start'].id..' 0x%x+\n'))
local gen=tonumber(display:match('^gen (%d+)'))
assert(asks[#asks]=='realm display '..gen)
assert(files['sbo-realm-actors.txt']:find('Actor_1\n',1,true) and files['sbo-realm-actors.txt']:find('Actor_2\n',1,true),
    'the body and the keeper are listed for the sweep')
-- display file contents: two bodies, exact lines.
do
    local Display=require('online.mmo.bodies.display')
    assert(Display.text(4,{{slot=3,who=2,actor=0x10,mesh=0x20,anim=0x30,tier='f'},
        {slot=191,who=1,actor=0x1a,mesh=0x2b,anim=0x3c,tier='s'}},{[0]=0x99,[1583]=0xab})==
        'gen 4\nbody 3 2 0x10 0x20 0x30 f\nbody 191 1 0x1a 0x2b 0x3c s\nclip 0 0x99\nclip 1583 0xab\n')
end
-- rb_need loads the id: a clip line follows.
status='realm_bodies slots=1 rb_need=1583'
passes(B,2)
assert(called('SetAnimation Proto_Run') and files['sbo-realm-display.txt']:find('\nclip 1583 0x%x+\n'))
-- A file caught mid-rename (missing): the bodies stay.
do
    local kept=files['sbo-realm-bodies.txt']
    files['sbo-realm-bodies.txt']=nil
    passes(B,2)
    assert(files['sbo-realm-display.txt']:find('\nbody 191 1 '),'a missing file freed the body')
    files['sbo-realm-bodies.txt']=kept
end
-- name change no rebuild.
local first=actor_of(191)
files['sbo-realm-bodies.txt']=bodies_file({b(191,1,3,'416e61')})
passes(B,3)
assert(actor_of(191)==first and count(calls,'Actor_1 K2_DestroyActor')==0)
-- slot reuse rebuilds: the same slot with another who frees the body, then builds a new one.
files['sbo-realm-bodies.txt']=bodies_file({b(191,2,3)})
passes(B)
assert(called('Actor_1 K2_DestroyActor') and actor_of(191)~=first)
assert(files['sbo-realm-display.txt']:find('\nbody 191 2 '))
-- unknown look builds EVE base: two slots with look 99, one log line.
files['sbo-realm-bodies.txt']=bodies_file({b(191,2,3),b(4,5,99),b(5,6,99)})
status='realm_bodies slots=3 rb_need=-'
passes(B)
assert(count(logs,'look 99 is not in looks.lua')==1)
assert(count(calls,'SetSkeletalMesh '..Paths.BASE_BODY:match('[^.]+$'))>=2)
assert(files['sbo-realm-display.txt']:find('\nbody 4 5 ') and files['sbo-realm-display.txt']:find('\nbody 5 6 '))
-- null skeleton guard: Raven's body has no Skeleton: never set on a component, EVE's base suit instead.
files['sbo-realm-bodies.txt']=bodies_file({b(191,2,3),b(7,8,2)})
passes(B)
assert(not called('SetSkeletalMesh RavenNoSkel') and count(logs,'look 2: ')==1)
assert(files['sbo-realm-display.txt']:find('\nbody 7 8 '))
-- How the bodies are lit as her Mesh (build.lua's look; here her channels do not read): one line for many bodies.
assert(count(logs,'lit as her mesh: channels left unread')==1,'the lit line is said once a load')
-- session end clears all: the native part says no slot; the real size is released.
status=''
passes(B,2)
assert(not files['sbo-realm-display.txt']:find('\nbody '))
assert(skel[#skel]=='release online.mmo')
-- new EVE frees all (cache cleared): a body, then another EVE object: every body and the keeper gone, the clips
-- loaded again.
status='realm_bodies slots=1 rb_need=-'
files['sbo-realm-bodies.txt']=bodies_file({b(9,9,0)})
passes(B)
assert(files['sbo-realm-display.txt']:find('\nbody 9 9 '))
local keeper_before=count(calls,'SetAnimation Proto_Jump_Start')
local destroyed=count(calls,'K2_DestroyActor')
eve=her('EVE2')
passes(B)
assert(count(calls,'K2_DestroyActor')>=destroyed+2,'the body and the keeper destroyed')
assert(count(calls,'SetAnimation Proto_Jump_Start')==keeper_before+1,'the clips kept again')
assert(count(logs,'the realm AnimBP does not load')==1,'the fallback is said once a load')

-- display file contents with the realm AnimBP's lines.
do
    local Display=require('online.mmo.bodies.display')
    local realm={vars={speed=0x2e8,direction=0x2ec,mode=0x2f0,sprint={0x2f1,1},battle={0x2f2,1},lock_on={0x2f3,1},
        rifle={0x2f4,1},jump_kind=0x2f5,roll=0x2f8,wallslide={0x2fc,1}},play=0x7000,stop=0x7100,
        slots={[0]={310,0},[1]={4021,0}}}
    assert(Display.text(5,{{slot=3,who=2,actor=0x10,mesh=0x20,anim=0x30,tier='f',abp=true}},{[0]=0x99},realm)==
        'gen 5\nvars 0x2e8 0x2ec 0x2f0 0x2f1:0x1 0x2f2:0x1 0x2f3:0x1 0x2f4:0x1 0x2f5 0x2f8 0x2fc:0x1\n'..
        'fn play 0x7000\nfn stop 0x7100\n'..
        'slot 0 310 0\nslot 1 4021 0\nbody 3 2 0x10 0x20 0x30 f a\nclip 0 0x99\n')
end

-- vars line written once per class: the realm class loads now (a new Lua load); two bodies run it, one vars line,
-- its layout read once.
do
    local walks=0
    local function prop(name,offset,bool)
        return {GetFName=function() return {ToString=function() return name end} end,
            GetOffset_Internal=function() return offset end,GetByteMask=bool and function() return 1 end or nil}
    end
    local props={prop('Speed',0x2e8),prop('Direction',0x2ec),prop('Mode',0x2f0),prop('Sprint',0x2f1,true),
        prop('Battle',0x2f2,true),prop('LockOn',0x2f3,true),prop('Rifle',0x2f4,true),prop('JumpKind',0x2f5),
        prop('Roll',0x2f8),prop('Wallslide',0x2fc,true),
        prop('EvePonytail',0x2f6,true)}
    local cls=new('SBO_Realm_AnimBP_C',{ForEachProperty=function(_,f) walks=walks+1; for _,p in ipairs(props) do f(p) end end,
        GetSuperStruct=function() return nil end})
    memory[Bodies.ANIMBP]=cls
    memory['/Script/Engine.AnimInstance:PlaySlotAnimationAsDynamicMontage']=new('PlaySlotAnimationAsDynamicMontage')
    memory['/Script/Engine.AnimInstance:Montage_Stop']=new('Montage_Stop')
    FName=function(s) return {ToString=function() return s end,GetComparisonIndex=function() return #s*100 end} end
    eve=her('EVE3')
    local logs_said=count(logs,'the realm AnimBP does not load')
    local B2=fresh()
    status='realm_bodies slots=2 rb_need=-'
    files['sbo-realm-bodies.txt']=bodies_file({b(10,10,0),b(11,11,3)})
    passes(B2)
    assert(called('SetAnimClass SBO_Realm_AnimBP_C'),'the realm class set')
    assert(count(calls,'SetAnimClass SBO_Realm_AnimBP_C')==2,'one a body')
    assert(called('SetAnimationMode 0') and called('SetCastShadow true'))
    local text=files['sbo-realm-display.txt']
    assert(select(2,text:gsub('\nvars ',''))==1 and walks==1,'one vars line, the layout read once: '..walks)
    assert(text:find('\nvars 0x2e8 0x2ec 0x2f0 0x2f1:0x1 0x2f2:0x1 0x2f3:0x1 0x2f4:0x1 0x2f5 0x2f8 0x2fc:0x1\n',1,true),
        text)
    assert(text:find('\nfn play 0x%x+\n') and text:find('\nfn stop 0x%x+\n'))
    assert(text:find('\nslot 0 1100 0\n',1,true) and text:find('\nslot 1 900 0\n',1,true),text)
    assert(text:find('\nbody 10 10 0x%x+ 0x%x+ 0x%x+ f a\n') and text:find('\nbody 11 11 0x%x+ 0x%x+ 0x%x+ f a\n'),text)
    assert(count(logs,'the realm AnimBP does not load')==logs_said,'no fallback line with the class')
    -- URO on each body, EvePonytail on the EVE body only (Kaya's row hides the hair).
    assert(#abp_meshes==2)
    local pony={}
    for _,m in ipairs(abp_meshes) do
        assert(m.bEnableUpdateRateOptimizations==true,'URO on '..m.name)
        pony[m.SkeletalMesh.name]=rawget(m,'anim').EvePonytail==true
    end
    assert(pony[Paths.BASE_BODY:match('[^.]+$')]==true and pony[Looks[3].body:match('[^.]+$')]==false,
        'EvePonytail on the EVE body only')
    passes(B2,5)
    assert(walks==1)
end

-- animbp lookup error falls back: the class loads but reading its layout raises (a UE4SS without one of the calls):
-- the bodies are still built single-node, one log line, no vars line.
do
    memory[Bodies.ANIMBP]=new('SBO_Realm_AnimBP_C',{ForEachProperty=function() error('no ForEachProperty') end,
        GetSuperStruct=function() return nil end})
    eve=her('EVE4')
    local logs_said=count(logs,'the realm AnimBP does not load')
    local single=count(calls,'SetAnimationMode 1')
    local B3=fresh()
    status='realm_bodies slots=1 rb_need=-'
    files['sbo-realm-bodies.txt']=bodies_file({b(12,12,0)})
    passes(B3)
    assert(count(calls,'SetAnimationMode 1')>single,'a single-node body built')
    assert(count(logs,'the realm AnimBP does not load')==logs_said+1,'one fallback line')
    assert(not files['sbo-realm-display.txt']:find('\nvars ',1,true),'no vars line')
    passes(B3,3)
    assert(count(logs,'the realm AnimBP does not load')==logs_said+1,'said once')
end

-- animbp without Roll falls back: a realm pak built before the turn roll (#234) has no Roll or Wallslide; the bodies
-- are built single-node, one log line names Roll, no vars line.
do
    local function prop(name,offset,bool)
        return {GetFName=function() return {ToString=function() return name end} end,
            GetOffset_Internal=function() return offset end,GetByteMask=bool and function() return 1 end or nil}
    end
    local props={prop('Speed',0x2e8),prop('Direction',0x2ec),prop('Mode',0x2f0),prop('Sprint',0x2f1,true),
        prop('Battle',0x2f2,true),prop('LockOn',0x2f3,true),prop('Rifle',0x2f4,true),prop('JumpKind',0x2f5)}
    memory[Bodies.ANIMBP]=new('SBO_Realm_AnimBP_C',{ForEachProperty=function(_,f) for _,p in ipairs(props) do f(p) end end,
        GetSuperStruct=function() return nil end})
    eve=her('EVE4R')
    local logs_said=count(logs,'the realm AnimBP has no Roll')
    local single=count(calls,'SetAnimationMode 1')
    local B3R=fresh()
    status='realm_bodies slots=1 rb_need=-'
    files['sbo-realm-bodies.txt']=bodies_file({b(12,12,0)})
    passes(B3R)
    assert(count(calls,'SetAnimationMode 1')>single,'a single-node body built')
    assert(count(logs,'the realm AnimBP has no Roll')==logs_said+1,'one line names Roll')
    assert(not files['sbo-realm-display.txt']:find('\nvars ',1,true),'no vars line')
end

-- Tiers and name tags, with the realm AnimBP loaded.
do
    local function prop(name,offset,bool)
        return {GetFName=function() return {ToString=function() return name end} end,
            GetOffset_Internal=function() return offset end,GetByteMask=bool and function() return 1 end or nil}
    end
    local props={prop('Speed',0x2e8),prop('Direction',0x2ec),prop('Mode',0x2f0),prop('Sprint',0x2f1,true),
        prop('Battle',0x2f2,true),prop('LockOn',0x2f3,true),prop('Rifle',0x2f4,true),prop('JumpKind',0x2f5),
        prop('Roll',0x2f8),prop('Wallslide',0x2fc,true)}
    memory[Bodies.ANIMBP]=new('SBO_Realm_AnimBP_C',{ForEachProperty=function(_,f) for _,p in ipairs(props) do f(p) end end,
        GetSuperStruct=function() return nil end})
    FText=function(t) return t end
    eve=her('EVE5')
    camera={X=100,Y=200,Z=300} -- Her place: each body spawns there.
    local B4=fresh()
    view=0
    status='realm_bodies slots=2 rb_need=-'
    local function line(slot,tier,who,look,name)
        return ('b %d %s %d %d %s %s 0'):format(slot,tier,who,look,ZERO,name or '-')
    end
    local function since(mark,pattern)
        local n=0
        for i=mark+1,#calls do if calls[i]:find(pattern,1,true) then n=n+1 end end
        return n
    end
    local function body_line(slot) return files['sbo-realm-display.txt']:match('\nbody '..slot..' [^\n]*') end
    -- simple tier setup: a far Kaya (slot 20) built on the simple tier at once: single-node on the locomotion blend
    -- space, no shadow and the last LOD on each of its three meshes, the hair AnimBP cleared, the post-process AnimBP
    -- off; its display line s with no a, no tag. A full EVE (slot 21, named) beside it runs the AnimBP with a tag.
    local mark=#calls
    files['sbo-realm-bodies.txt']=bodies_file({line(20,'s',20,3,'4b617961'),line(21,'f',21,0,'457665')})
    passes(B4)
    assert(body_line(20):find(' s$') and body_line(21):find(' f a$'),files['sbo-realm-display.txt'])
    assert(since(mark,'SetCastShadow false')==3 and since(mark,'SetForcedLOD 99')==3,'every mesh of the simple body')
    assert(since(mark,'SetAnimClass nil')==1 and since(mark,'SetDisablePostProcessBlueprint true')==1)
    assert(since(mark,'PlayAnimation IdleRun_BS_Peaceful true')==1,'the simple body on the locomotion blend space')
    assert(#B4.tagged()==1 and since(mark,' label 18 ')==1,'one tag, on the full EVE')
    assert(since(mark,'K2_SetText Eve')==1 and since(mark,'K2_SetRelativeLocation {X=0,Y=0,Z=200}')==1)
    -- view word on photo change: sent at the first pass, again on each change only.
    assert(asks[#asks]=='realm view 0' or count(asks,'realm view 0')>=1)
    local views=count(asks,'realm view ')
    view=1
    B4.pass()
    assert(asks[#asks]=='realm view 1' and count(asks,'realm view ')==views+1)
    view=1|2|4 -- Photo mode in an SB solo area, inside.
    B4.pass()
    B4.pass()
    assert(asks[#asks]=='realm view 7' and count(asks,'realm view ')==views+2)
    view=0
    B4.pass()
    -- tier flip no rebuild: Kaya full, then simple again, on the same actor; EVE simple loses her tag.
    local kaya,evea=actor_of(20),actor_of(21)
    local destroyed=count(calls,'K2_DestroyActor')
    mark=#calls
    files['sbo-realm-bodies.txt']=bodies_file({line(20,'f',20,3,'4b617961'),line(21,'s',21,0,'457665')})
    passes(B4,2)
    assert(actor_of(20)==kaya and actor_of(21)==evea and count(calls,'K2_DestroyActor')==destroyed,'no rebuild')
    assert(body_line(20):find(' f a$') and body_line(21):find(' s$'),files['sbo-realm-display.txt'])
    assert(since(mark,'SetCastShadow true')==3 and since(mark,'SetForcedLOD 0')==3,'Kaya full again')
    assert(since(mark,'SetAnimClass '..Looks[3].hair_anim:match('[^.]+$'))==1,'her hair AnimBP back')
    assert(since(mark,'SetDisablePostProcessBlueprint false')==1 and since(mark,'SetAnimClass SBO_Realm_AnimBP_C')==1)
    assert(since(mark,'K2_DestroyComponent')==1,'the simple EVE loses her tag')
    assert(#B4.tagged()==1 and since(mark,'K2_SetText Kaya')==1,'Kaya full and named: her tag')
    local anim_before=body_line(20):match('0x%x+ 0x%x+ (0x%x+)')
    files['sbo-realm-bodies.txt']=bodies_file({line(20,'f',20,3,'4b617961'),line(21,'f',21,0,'457665')})
    passes(B4,2)
    assert(body_line(20):match('0x%x+ 0x%x+ (0x%x+)')==anim_before,'the same tier: the same anim instance')
    assert(#B4.tagged()==2)
    -- A name change sets the text again; a tag is not set twice for the same name.
    mark=#calls
    files['sbo-realm-bodies.txt']=bodies_file({line(20,'f',20,3,'4b6179'),line(21,'f',21,0,'457665')})
    passes(B4,3)
    assert(since(mark,'K2_SetText Kay')==1 and since(mark,'K2_SetText')==1)
    -- Tags only under 30 m from her camera: 30 m away, none; back, they come again.
    mark=#calls
    camera={X=100+3000,Y=200,Z=300}
    B4.pass()
    assert(#B4.tagged()==0 and since(mark,'K2_DestroyComponent')==2)
    camera={X=100+2900,Y=200,Z=300}
    B4.pass()
    assert(#B4.tagged()==2)
    -- No name, no tag; a hidden body (the native part hid its root), no tag; no camera, no tag.
    files['sbo-realm-bodies.txt']=bodies_file({line(20,'f',20,3,'-'),line(21,'f',21,0,'457665')})
    B4.pass()
    assert(#B4.tagged()==1)
    local root
    for _,a in pairs(memory) do if a.addr==actor_of(21) then root=rawget(a,'root') end end
    rawset(root,'bHiddenInGame',true)
    B4.pass()
    assert(#B4.tagged()==0,'a hidden body has no tag')
    rawset(root,'bHiddenInGame',false)
    B4.pass()
    assert(#B4.tagged()==1)
    camera=nil
    B4.pass()
    assert(#B4.tagged()==0)
    -- post-process call refused: a UE4SS that cannot call SetDisablePostProcessBlueprint leaves the post-process on
    -- (DESIGN 10.4) and still switches the tier, with one log line.
    BASE.SetDisablePostProcessBlueprint=function() error('no such function',0) end
    mark=#calls
    local said_before=count(logs,'the post-process AnimBP stays on')
    files['sbo-realm-bodies.txt']=bodies_file({line(20,'s',20,3,'4b617961'),line(21,'s',21,0,'457665')})
    passes(B4,2)
    BASE.SetDisablePostProcessBlueprint=nil
    assert(body_line(20):find(' s$') and body_line(21):find(' s$'),files['sbo-realm-display.txt'])
    assert(since(mark,'PlayAnimation IdleRun_BS_Peaceful true')==2,'both bodies simple')
    assert(count(logs,'the post-process AnimBP stays on')==said_before+1,'said once')
end

-- Gear by the file's gear bits (online/mmo/bodies/feed.h's gear(): 1 the sword in hand while battle mode, 2 the
-- rifle while anim bit 5, 4 the bike while state bit 3).
do
    eve=her('EVE6')
    camera=nil
    FName=function(s) return s end -- The socket names as text in the calls (the AnimBP block's FName has a table).
    mesh(Paths.SWORD); mesh(Paths.RIFLE); mesh(Paths.BIKE)
    local B5=fresh()
    status='realm_bodies slots=1 rb_need=-'
    local function line(tier,gear) return ('b 30 %s 30 3 %s - %d'):format(tier,ZERO,gear) end
    local function since(mark,pattern)
        local n=0
        for i=mark+1,#calls do if calls[i]:find(pattern,1,true) then n=n+1 end end
        return n
    end
    local function comp(mark,piece) -- The component that took the piece's mesh since mark.
        for i=mark+1,#calls do
            local c=calls[i]:match('^(%S+) SetSkeletalMesh '..piece..'$')
            if c then return c end
        end
    end
    local start=#calls
    files['sbo-realm-bodies.txt']=bodies_file({line('f',0)})
    passes(B5)
    local actor=actor_of(30)
    assert(actor and not called('SetSkeletalMesh CH_W_Sword_01'),'no gear: no piece')
    -- sword while combat: at the hand socket, ticking (its clips play, #240), shown.
    local mark=#calls
    files['sbo-realm-bodies.txt']=bodies_file({line('f',1)})
    passes(B5,2)
    local sword=comp(mark,'CH_W_Sword_01')
    assert(sword,'sword while combat')
    assert(since(mark,sword..' K2_AttachToComponent ')==1 and since(mark,sword..' K2_AttachToComponent C')==1)
    assert(called(sword..' K2_AttachToComponent'):find(' Weapon 0 0 0 false$'),'at the hand socket')
    assert(since(mark,sword..' SetComponentTickEnabled true')==1 and since(mark,sword..' SetVisibility true false')==1)
    passes(B5,2)
    assert(since(mark,sword..' SetVisibility')==1,'shown once')
    -- rifle while bit 5: the sword hidden, the rifle at the hand socket.
    mark=#calls
    files['sbo-realm-bodies.txt']=bodies_file({line('f',2)})
    passes(B5,2)
    local rifle=comp(mark,'GunNikke_Weapon')
    assert(rifle and since(mark,sword..' SetVisibility false false')==1,'rifle while bit 5')
    assert(called(rifle..' K2_AttachToComponent'):find(' Weapon 0 0 0 false$'))
    assert(since(mark,rifle..' SetVisibility true false')==1)
    -- bike while bit 3: the rifle hidden, the bike on the body at the seat (no socket), its tick off (no wheel motion).
    mark=#calls
    files['sbo-realm-bodies.txt']=bodies_file({line('f',4)})
    passes(B5,2)
    local bike=comp(mark,'Adam_Vehicle_02')
    assert(bike and since(mark,rifle..' SetVisibility false false')==1,'bike while bit 3')
    assert(called(bike..' K2_AttachToComponent'):find(' None 0 0 0 false$'))
    assert(since(mark,bike..' K2_SetRelativeLocationAndRotation {X=1.53,Y=0.52,Z=2.95} {Pitch=0.69,Roll=0,Yaw=0}')==1)
    assert(since(mark,bike..' SetComponentTickEnabled false')==1 and since(mark,bike..' SetVisibility true false')==1)
    -- The simple tier: the bike stays (no shadow), a weapon is not drawn.
    mark=#calls
    files['sbo-realm-bodies.txt']=bodies_file({line('s',4)})
    passes(B5,2)
    assert(since(mark,bike..' SetCastShadow false')==1 and since(mark,bike..' SetVisibility')==0)
    files['sbo-realm-bodies.txt']=bodies_file({line('s',1)})
    passes(B5,2)
    assert(since(mark,bike..' SetVisibility false false')==1 and since(mark,sword..' SetVisibility')==0,'no weapon')
    files['sbo-realm-bodies.txt']=bodies_file({line('f',1)})
    passes(B5,2)
    assert(since(mark,sword..' SetVisibility true false')==1,'the sword back on the full tier')
    files['sbo-realm-bodies.txt']=bodies_file({line('f',0)})
    passes(B5,2)
    assert(since(mark,sword..' SetVisibility false false')==1)
    assert(actor_of(30)==actor and since(start,'SetSkeletalMesh CH_W_Sword_01')==1,'the gear never rebuilds the body')
    -- A gear mesh collected while kept (a map change, #239): never handed to SetSkeletalMesh again (in SB an access
    -- violation no pcall catches); the next body that wants it gets the mesh loaded again.
    files['sbo-realm-bodies.txt']=bodies_file({})
    passes(B5,2)
    memory[Paths.SWORD].alive=false
    mesh(Paths.SWORD).name='CH_W_Sword_01_again'
    local real_set=BASE.SetSkeletalMesh
    BASE.SetSkeletalMesh=function(self,m)
        assert(m.alive,'SetSkeletalMesh on a collected mesh: '..m.name)
        return real_set(self,m)
    end
    mark=#calls
    files['sbo-realm-bodies.txt']=bodies_file({line('f',1)})
    passes(B5)
    BASE.SetSkeletalMesh=real_set
    assert(comp(mark,'CH_W_Sword_01_again'),'the sword loaded again for the new body')
    -- A gear mesh that does not load: said once, never drawn.
    eve=her('EVE7')
    memory[Paths.BIKE]=nil
    local B6=fresh()
    files['sbo-realm-bodies.txt']=bodies_file({line('f',4)})
    mark=#calls
    passes(B6)
    assert(count(logs,'bike: '..Paths.BIKE..' does not load')==1 and not comp(mark,'Adam_Vehicle_02'))
end

-- #240: gear 8 (feed.h's kGearHair, an EVE body out of battle mode) reaches build.gear: the sword mesh and its two
-- clips load for it alone (GEAR_BITS), one a pass, each once; the sword at SC_SwordingPoint on the fold clip. Gear 1
-- moves the same component to the hand socket. An outfit with the ponytail removed (option 2) shows no hair sword.
do
    eve=her('EVE8')
    camera=nil
    FName=function(s) return s end
    mesh(Paths.SWORD); asset(Paths.SWORD_FOLD); asset(Paths.SWORD_DRAW)
    local asked=0
    BASE.DoesSocketExist=function(self,name)
        asked=asked+1
        calls[#calls+1]=self.name..' DoesSocketExist '..describe(name)
        return true
    end
    local loads={}
    local real_find=StaticFindObject
    StaticFindObject=function(path)
        loads[path]=(loads[path] or 0)+1
        return real_find(path)
    end
    local Display=require('online.mmo.bodies.display')
    assert(Display.read_bodies(bodies_file({('b 50 f 50 0 %s - 15'):format(ZERO)})).bodies[50].gear==15)
    assert(Display.read_bodies(bodies_file({('b 50 f 50 0 %s - 16'):format(ZERO)}))==nil,'no gear bit above 8')
    local B7=fresh()
    status='realm_bodies slots=1 rb_need=-'
    local function since(mark,pattern)
        local n=0
        for i=mark+1,#calls do if calls[i]:find(pattern,1,true) then n=n+1 end end
        return n
    end
    local function last(pattern)
        for i=#calls,1,-1 do if calls[i]:find(pattern,1,true) then return calls[i] end end
    end
    local mark=#calls
    files['sbo-realm-bodies.txt']=bodies_file({('b 50 f 50 0 %s - 8'):format(ZERO)})
    passes(B7)
    local sword
    for i=mark+1,#calls do sword=sword or calls[i]:match('^(%S+) SetSkeletalMesh CH_W_Sword_01$') end
    assert(sword,'gear 8 alone loads and makes the sword')
    assert(loads[Paths.SWORD]==1 and loads[Paths.SWORD_FOLD]==1 and loads[Paths.SWORD_DRAW]==1,
        'the sword and its two clips loaded once each')
    assert(last(sword..' K2_AttachToComponent'):find(' SC_SwordingPoint 0 0 0 false$'),'at the hair socket')
    assert(since(mark,sword..' PlayAnimation Weapon_End false')==1 and
        since(mark,sword..' SetVisibility true false')==1)
    assert(since(mark,sword..' SetComponentTickEnabled true')==1 and asked==1)
    mark=#calls
    files['sbo-realm-bodies.txt']=bodies_file({('b 50 f 50 0 %s - 1'):format(ZERO)})
    passes(B7,2)
    assert(since(mark,sword..' K2_AttachToComponent')==1 and since(mark,'SetSkeletalMesh CH_W_Sword_01')==0)
    assert(last(sword..' K2_AttachToComponent'):find(' Weapon 0 0 0 false$') and
        since(mark,sword..' PlayAnimation Weapon_Start false')==1,'the same sword to the hand on the unfold clip')
    -- A sword clip the engine collected (no sword plays it): loaded again once wanted.
    memory[Paths.SWORD_FOLD].alive=false
    asset(Paths.SWORD_FOLD)
    passes(B7,2)
    assert(loads[Paths.SWORD_FOLD]==2,'the collected fold clip loaded again')
    -- Her ponytail removed (outfit byte 2 = 2): SB shows no sword in her hair; neither does her body.
    eve=her('EVE8b')
    local B8=fresh()
    mark=#calls
    files['sbo-realm-bodies.txt']=bodies_file({('b 51 f 51 0 0102%s - 8'):format(string.rep('00',22))})
    passes(B8)
    assert(since(mark,'SetSkeletalMesh CH_W_Sword_01')==0,'no hair sword without her ponytail')
    -- A body mesh without SC_SwordingPoint: no sword in the hair, one log line for its look.
    BASE.DoesSocketExist=function() return false end
    eve=her('EVE8c')
    local B9=fresh()
    mark=#calls
    files['sbo-realm-bodies.txt']=bodies_file({('b 52 f 52 0 %s - 8'):format(ZERO),('b 53 f 53 0 %s - 8'):format(ZERO)})
    passes(B9)
    assert(since(mark,' PlayAnimation Weapon_End')==0,'no socket: no hair sword')
    assert(count(logs,'look 0: the body mesh has no SC_SwordingPoint: no sword in the hair')==1)
    StaticFindObject=real_find
    BASE.DoesSocketExist=nil
end

-- Sounds and effects (DESIGN 10.10). asset and sock lines: the five UFunctions and two default objects named by their
-- paths, every socket of shows.lua as an FName split as the engine splits it, a body's sword while shown. show assets
-- loaded once at 0.25 s pace: each index of rb_fx loads once, one a pass, then gets its asset line; a collected one
-- loads again when asked; one that does not load is said once.
do
    local Shows=require('online.mmo.bodies.shows')
    assert(select(2,Bodies.split_name('FX_Trail_1'))==2 and Bodies.split_name('FX_Trail_1')=='FX_Trail')
    assert(Bodies.split_name('FX_Mark_01')=='FX_Mark_01' and select(2,Bodies.split_name('FX_Mark_01'))==0)
    assert(Bodies.split_name('Bip001-R-Hand')=='Bip001-R-Hand' and Bodies.split_name('0')=='0')
    assert(select(2,Bodies.split_name('FX_Trail_0'))==1)
    for k,path in pairs(Bodies.FX) do memory[path]=new(k) end
    for k,path in pairs(Bodies.CDO) do memory[path]=new(k) end
    local index={} -- The FName table: one index a base name.
    FName=function(s)
        index[s]=index[s] or 1000+#Shows.sockets+(function() local n=0; for _ in pairs(index) do n=n+1 end; return n end)()
        return {ToString=function() return s end,GetComparisonIndex=function() return index[s] end}
    end
    local loads={}
    asset(Shows.assets[1]); asset(Shows.assets[2])
    local real_load=StaticFindObject
    StaticFindObject=function(p)
        for i=1,3 do if p==Shows.assets[i] then loads[i]=(loads[i] or 0)+1 end end
        return real_load(p)
    end
    eve=her('EVE9')
    local B9=fresh()
    status='realm_bodies slots=1 rb_need=- rb_fx=-'
    files['sbo-realm-bodies.txt']=bodies_file({('b 40 f 40 0 %s - 1'):format(ZERO)}) -- EVE with her sword.
    passes(B9)
    local text=files['sbo-realm-display.txt']
    for _,k in ipairs({'sound','system','emitter','begin','end'}) do
        assert(text:find(('\nfn %s 0x%x\n'):format(k,memory[Bodies.FX[k]].addr),1,true),k)
    end
    assert(text:find(('\ncdo gameplay 0x%x\n'):format(memory[Bodies.CDO.gameplay].addr),1,true))
    assert(text:find(('\ncdo niagara 0x%x\n'):format(memory[Bodies.CDO.niagara].addr),1,true))
    local trail1
    for i,name in ipairs(Shows.sockets) do
        local base,number=Bodies.split_name(name)
        assert(text:find(('\nsock %d %d %d\n'):format(i,index[base],number),1,true),name)
        if name=='FX_Trail_1' then trail1=i end
    end
    assert(text:find(('\nsock %d %d 2\n'):format(trail1,index['FX_Trail']),1,true),'FX_Trail_1: FX_Trail, number 2')
    assert(text:find('\nweapon 40 0x%x+\n'),'the sword while shown')
    assert(not text:find('\nasset '),'no asset before rb_fx')
    -- rb_fx: one path a pass, each once.
    status='realm_bodies slots=1 rb_need=- rb_fx=1,2,3'
    B9.pass()
    text=files['sbo-realm-display.txt']
    assert(text:find(('\nasset 1 0x%x\n'):format(memory[Shows.assets[1]].addr),1,true) and not text:find('\nasset 2 '))
    B9.pass()
    text=files['sbo-realm-display.txt']
    assert(text:find(('\nasset 2 0x%x\n'):format(memory[Shows.assets[2]].addr),1,true))
    passes(B9,5)
    assert(loads[1]==1 and loads[2]==1,'each asset loaded once: '..tostring(loads[1])..' '..tostring(loads[2]))
    assert(count(logs,'show asset '..Shows.assets[3]..' does not load')==1)
    -- A collected asset: its line goes, loaded again when asked.
    memory[Shows.assets[1]].alive=false
    status='realm_bodies slots=1 rb_need=- rb_fx=-'
    B9.pass()
    assert(not files['sbo-realm-display.txt']:find('\nasset 1 '))
    asset(Shows.assets[1])
    status='realm_bodies slots=1 rb_need=- rb_fx=1'
    B9.pass()
    assert(files['sbo-realm-display.txt']:find(('\nasset 1 0x%x\n'):format(memory[Shows.assets[1]].addr),1,true))
    -- The sword hidden (gear 0): no weapon line.
    files['sbo-realm-bodies.txt']=bodies_file({('b 40 f 40 0 %s - 0'):format(ZERO)})
    passes(B9,2)
    assert(not files['sbo-realm-display.txt']:find('\nweapon '))
    StaticFindObject=real_load
end
-- The body bench's switches (DESIGN 13): with post, hair and springs off a full body's post-process goes off, its hair
-- AnimBP is cleared and each spring bone node of the realm AnimBP gets Alpha 0; cold on loads no core clip; all on
-- again (bench off) rebuilds each body on its tier with the Alphas read first and loads the core set.
do
    local function prop(name,offset,bool)
        return {GetFName=function() return {ToString=function() return name end} end,
            GetOffset_Internal=function() return offset end,GetByteMask=bool and function() return 1 end or nil}
    end
    local props={prop('Speed',0x2e8),prop('Direction',0x2ec),prop('Mode',0x2f0),prop('Sprint',0x2f1,true),
        prop('Battle',0x2f2,true),prop('LockOn',0x2f3,true),prop('Rifle',0x2f4,true),prop('JumpKind',0x2f5),
        prop('Roll',0x2f8),prop('Wallslide',0x2fc,true),
        prop('AnimGraphNode_SpringBone',0x400),prop('AnimGraphNode_SpringBone_1',0x500)}
    memory[Bodies.ANIMBP]=new('SBO_Realm_AnimBP_C',{ForEachProperty=function(_,f) for _,p in ipairs(props) do f(p) end end,
        GetSuperStruct=function() return nil end})
    BASE.AnimGraphNode_SpringBone,BASE.AnimGraphNode_SpringBone_1={Alpha=1},{Alpha=0.3} -- On every anim instance.
    for k in pairs(calls) do calls[k]=nil end
    eve=her('EVE10')
    local B10=fresh()
    B10.bench({post=false,hair=false,springs=false,cold=true})
    status='realm_bodies slots=1 rb_need=-'
    files['sbo-realm-bodies.txt']=bodies_file({b(200,2,3)})
    passes(B10)
    local hair=Looks[3].hair_anim:match('[^.]+$')
    assert(called('SetDisablePostProcessBlueprint true') and not called('SetDisablePostProcessBlueprint false'))
    local hair_c=called('SetAnimClass '..hair):match('^(%S+)') -- Its spawn sets it, the full tier clears it.
    local function last_class()
        local l
        for _,c in ipairs(calls) do if c:find(hair_c..' SetAnimClass ',1,true)==1 then l=c end end
        return l
    end
    assert(last_class()==hair_c..' SetAnimClass nil','no hair AnimBP')
    assert(called('SetAnimClass SBO_Realm_AnimBP_C'))
    assert(BASE.AnimGraphNode_SpringBone.Alpha==0 and BASE.AnimGraphNode_SpringBone_1.Alpha==0)
    assert(not called('SetAnimation Proto_Jump_Start'),'cold: no core clip')
    B10.bench({})
    passes(B10,2)
    assert(called('SetDisablePostProcessBlueprint false') and last_class()==hair_c..' SetAnimClass '..hair)
    assert(BASE.AnimGraphNode_SpringBone.Alpha==1 and BASE.AnimGraphNode_SpringBone_1.Alpha==0.3)
    assert(called('SetAnimation Proto_Jump_Start'),'the core set once cold is off')
    assert(count(logs,'the spring bones stay')==0)
    BASE.AnimGraphNode_SpringBone,BASE.AnimGraphNode_SpringBone_1=nil,nil
end
-- The pass's parts in order. Each load timed with its path: the body's steps, the core clips.
do
    local marks,timed={},{}
    eve=her('EVE11')
    local B11=fresh({mark=function(name) marks[#marks+1]=name end,
        timed=function(f,path) timed[#timed+1]=path; return f(path) end})
    status='realm_bodies slots=1 rb_need=-'
    files['sbo-realm-bodies.txt']=bodies_file({b(201,3,3)})
    B11.pass()
    assert(table.concat(marks,' ')=='read plan build clips fx gear bodies display view',table.concat(marks,' '))
    passes(B11)
    local function has(path) for _,p in ipairs(timed) do if p==path then return true end end end
    assert(has(Bodies.LOCO) and has(Looks[3].body) and has(Looks[3].hair_anim),'the body\'s steps timed')
    local c=clips['Proto_Jump_Start']
    assert(has(c.path..'.'..c.name),'a core clip timed')
end
do
    local reads=0
    eve=her('EVE12')
    local B12=Bodies.new({read=function(n) return files[n] end,write=function(n,t) files[n]=t; return true end,
        ask=function() return true end,her=function() return eve end,address=U.address,valid=U.valid,
        status=function() reads=reads+1; return status end,skel={claim=function() return true,'' end},
        log=function() end,view=function() return 0 end,camera=function() return nil end,
        outfit=require('online.mmo.bodies.outfit').new({rows=function() return {} end}),
        load=require('online.mmo.bodies.load'),
        build=Build.new({find=class,valid=U.valid,value=function(v) return v end,identity=function() return {} end})})
    status='realm_bodies slots=1 rb_need=-'
    files['sbo-realm-bodies.txt']=bodies_file({b(202,3,3)})
    for _=1,20 do B12.pass(status) end
    assert(reads==0,'the tick\'s status text: no read of its own, '..reads)
    assert(files['sbo-realm-display.txt']:find('\nbody 202 '),'the body built from the given text')
    B12.pass()
    assert(reads==1,'no text: one status read')
end
-- A class the engine collected (issue #229): after a map change or once the last body that ran it is freed, the realm
-- AnimBP and a hair AnimBP can be freed memory. A new body and a tier change find each class again: SetAnimClass
-- never takes a collected one (it crashed the game).
do
    local function prop(name,offset,bool)
        return {GetFName=function() return {ToString=function() return name end} end,
            GetOffset_Internal=function() return offset end,GetByteMask=bool and function() return 1 end or nil}
    end
    local props={prop('Speed',0x2e8),prop('Direction',0x2ec),prop('Mode',0x2f0),prop('Sprint',0x2f1,true),
        prop('Battle',0x2f2,true),prop('LockOn',0x2f3,true),prop('Rifle',0x2f4,true),prop('JumpKind',0x2f5),
        prop('Roll',0x2f8),prop('Wallslide',0x2fc,true)}
    local function realm_class()
        return new('SBO_Realm_AnimBP_C',{ForEachProperty=function(_,f) for _,p in ipairs(props) do f(p) end end,
            GetSuperStruct=function() return nil end})
    end
    local function line(slot,tier,who) return ('b %d %s %d 3 %s - 0'):format(slot,tier,who,ZERO) end
    local function runs() return rawget(abp_meshes[#abp_meshes],'anim').class_of end
    local hair=Looks[3].hair_anim
    local function collect(class)
        class.alive=false
        memory[hair].alive=false
        asset(hair)
        local again=realm_class()
        memory[Bodies.ANIMBP]=again
        return again
    end
    local first=realm_class()
    memory[Bodies.ANIMBP]=first
    eve=her('EVE13')
    camera=nil
    local B13=fresh()
    status='realm_bodies slots=1 rb_need=-'
    files['sbo-realm-bodies.txt']=bodies_file({line(210,'f',210)})
    passes(B13)
    assert(runs()==first,'the first body runs the class')
    files['sbo-realm-bodies.txt']=bodies_file({})
    passes(B13,2)
    local second=collect(first)
    local made=#abp_meshes
    files['sbo-realm-bodies.txt']=bodies_file({line(211,'f',211)})
    passes(B13)
    assert(#abp_meshes==made+1 and runs()==second,'a new body runs the class found again')
    files['sbo-realm-bodies.txt']=bodies_file({line(211,'s',211)})
    passes(B13,2)
    local third=collect(second)
    local mark=#calls
    files['sbo-realm-bodies.txt']=bodies_file({line(211,'f',211)})
    passes(B13,2)
    assert(runs()==third,'back to the full tier: the class found again')
    local set=0
    for i=mark+1,#calls do if calls[i]:find('SetAnimClass '..hair:match('[^.]+$'),1,true) then set=set+1 end end
    assert(set==1,'the hair AnimBP found again: '..set)
end
print('online/mmo/bodies bodies_test ok')
