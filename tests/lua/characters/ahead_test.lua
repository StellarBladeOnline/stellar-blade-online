-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- characters/ahead.lua over a fake engine: a path not in memory is asked async once and is not ready until its object
-- is loaded through. A path that is not in after Ahead.WAIT s, a finder that cannot tell, no stage to ask with and an
-- async call that raises all answer ready: the caller then loads it itself. stage_test.lua covers the stage over it.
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
print('characters_ahead_test ok')
