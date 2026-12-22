-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- characters/ahead.lua over a fake engine: a path not in memory is asked async once and is not ready until its object
-- is loaded through. A path that is not in after Ahead.WAIT s answers ready and is late: no caller loads it. A finder
-- that cannot tell, no stage to ask with and an async call that raises answer ready too: the caller then loads it
-- itself. An ask nobody polls is dropped. A class is asked for by its Blueprint. With o.wait (the pawn's) an object that
-- still loads is late too. stage_test.lua and wear_test.lua cover the stage and the wear over it.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
FName=function(x) return x end
local U=require('core.unreal')
local A,B='/Game/Art/Character/SBO/A.A','/Game/Art/Character/SBO/B.B'
local memory,asked,log,told,now={},{},{},true,0
local function object() return {IsValid=function() return true end,type=function() return 'UObject' end,
    HasAnyInternalFlags=function(self) return self.loading==true end,
    HasAnyFlags=function(self) return self.needs==true end} end
local actor=object()
U.controller=function() return 'pc' end
U.object_at=function(p,pc) assert(pc=='pc'); if told then return memory[p],true end return nil,nil end
U.find=function(p)
    assert(p=='/Script/Engine.Default__KismetSystemLibrary')
    return {MakeSoftObjectPath=function(_,x) return x end,Conv_SoftObjPathToSoftObjRef=function(_,x) return x end,
        LoadAsset=function(_,context,path,_,latent)
            assert(context==actor and latent.CallbackTarget==actor and latent.Linkage==-1)
            asked[#asked+1]={path=path,uuid=latent.UUID}
        end}
end
EInternalObjectFlags,EObjectFlags={AsyncLoading=1},{RF_NeedLoad=1}
local Ahead=require('characters.ahead')
local function new() return Ahead.new({log=function(m) log[#log+1]=m end,actor=function() return actor end,
    clock=function() return now end}) end
local a=new()
assert(a.ready({}) and a.ready({''}),'Nothing to load')
memory[A]=object()
assert(a.ready({A}) and #asked==0,'In memory: nothing asked')
assert(not a.ready({A,B}) and #asked==1 and asked[1].path==B,'The one that is not in memory, asked')
now=Ahead.WAIT/2
assert(not a.ready({B}) and #asked==1,'Asked once')
memory[B]=object()
memory[B].loading=true
now=Ahead.WAIT*3
assert(not a.ready({B}),'In memory and still loading: waited for past its wait')
memory[B].loading,memory[B].needs=false,true
assert(not a.ready({B}),'RF_NeedLoad: not loaded through')
memory[B].needs=false
assert(a.ready({B}))
memory[B]=nil -- The collector took it: asked again.
assert(not a.ready({B}) and #asked==2 and asked[2].uuid~=asked[1].uuid and asked[1].uuid>Ahead.UUID,'Asked again')
now=now+Ahead.WAIT
assert(a.ready({B}) and a.ready({B}) and #asked==2,'Not in after its wait: the caller loads it, no new wait')
-- Late then: the caller never loads it on the game thread. Asked again by a later need, with no new wait. Late no more
-- once it is found.
assert(a.late(B) and not a.late(A),'Its wait is out')
now=now+Ahead.DROP*2
assert(a.ready({B}) and a.late(B) and #asked==3,'Asked again, not waited for: '..#asked)
assert(a.ready({B}) and #asked==3,'Not at each call')
memory[B]=object()
assert(not a.late(B),'In: late no more')
memory[B]=nil
assert(not a.ready({B}) and not a.late(B) and #asked==4,'The collector took it: asked and waited for')
-- An ask nobody polls any more (its look was dropped) is dropped once its wait is out. The asset came in, then the
-- collector took it: a later need asks async again and waits. It was loaded on the game thread.
now=now+Ahead.WAIT+Ahead.DROP*5
assert(not a.ready({B}) and not a.late(B) and #asked==5,'A dropped ask: asked again, '..#asked)
now=now+Ahead.WAIT/2
assert(not a.ready({B}) and #asked==5,'Its own wait')
now=now+Ahead.WAIT*0.6
assert(a.ready({B}) and a.late(B),'Polled until its wait is out: late')
-- No flag table: a found object counts as loaded.
EObjectFlags=nil
memory[B]=object()
memory[B].loading=true
assert(a.ready({B}))
-- The finder cannot tell, or no stage to ask with: ready, nothing asked.
memory,asked,told={},{},false
assert(new().ready({A}) and #asked==0)
told=true
local stage=actor
actor=nil
assert(new().ready({A}) and #asked==0)
actor=stage
-- The pawn's (o.wait, o.uuid): its own wait and UUIDs, a class asked by its Blueprint, an object that still loads past the
-- wait left to the caller, a late one waited for anew after DROP s with no poll.
do
    EObjectFlags={RF_NeedLoad=1}
    memory,asked,now={},{},0
    local C='/Game/H.H_AnimBP_C'
    local p=Ahead.new({log=function() end,actor=function() return actor end,clock=function() return now end,wait=3,
        uuid=3300000})
    assert(not p.ready({C}) and asked[1].path=='/Game/H.H_AnimBP' and asked[1].uuid==3300001)
    memory[C]=object()
    memory[C].loading=true
    while now<2.75 do now=now+0.25; assert(not p.ready({C}) and #asked==1,now) end
    now=now+0.25
    assert(p.ready({C}) and p.ready({C}) and #asked==1,'Late: the caller loads it through')
    memory[C]=nil
    now=now+Ahead.DROP*2
    assert(not p.ready({C}) and #asked==2,'A later need waits anew')
end
print('characters_ahead_test ok')
