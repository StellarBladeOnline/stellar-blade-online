-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- characters/load.lua over a fake memory: each file is asked for once, false while one loads, true once all are loaded
-- through, when an ask raises, or after WAIT s with the missing ones named. A class is asked for by its Blueprint.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Load=require('characters.load')
local function obj(more)
    local o={IsValid=function() return true end,type=function() return 'UObject' end}
    for k,v in pairs(more or {}) do o[k]=v end
    return o
end
EInternalObjectFlags,EObjectFlags={AsyncLoading=1},{RF_NeedLoad=2}
local function flagged(i,f)
    return obj({HasAnyInternalFlags=function(_,x) return i==x end,HasAnyFlags=function(_,x) return f==x end})
end
assert(Load.loaded(flagged()) and not Load.loaded(flagged(1)) and not Load.loaded(flagged(nil,2)))
local memory,asked,log,now,broken={},{},{},0,false
StaticFindObject=function(p) return memory[p] end
local function new()
    return Load.new({clock=function() return now end,log=function(l) log[#log+1]=l end,ask=function(p)
        if broken then error('no route') end
        asked[#asked+1]=p
    end})
end
local ready=new()
local A,B='/Game/A.A','/Game/B.B'
assert(ready({A,B})==false and ready({A,B})==false and #asked==2,'Each once')
memory[A],memory[B]=flagged(),flagged(1)
assert(ready({A,B})==false,'B is in memory and still loads')
memory[B]=flagged()
assert(ready({A,B})==true and #asked==2)
-- Collected since: asked again.
memory[A]=nil
assert(ready({A,B})==false and #asked==3)
-- Another list that ends meanwhile leaves this one's wait alone.
while now<Load.WAIT-0.25 do now=now+0.25; assert(ready({B})==true and ready({A,B})==false,now) end
now=now+0.25
assert(ready({A,B})==true and #asked==3 and log[1]:find('not in after 3 s') and log[1]:find(': A$'),log[1])
-- Asked again at the next try. Left alone for a while (EVE on another map): asked again, not late.
assert(ready({A})==false and #asked==4)
now=now+60
assert(ready({A})==false and #asked==5 and #log==1)
-- No async route: the caller loads.
broken,ready=true,new()
assert(ready({A})==true)
-- The engine's own call.
local call
memory['/Script/Engine.Default__KismetSystemLibrary']=obj({MakeSoftObjectPath=function(_,p) return p end,
    Conv_SoftObjPathToSoftObjRef=function(_,p) return p end,LoadAsset=function(_,...) call={...} end})
FName=function(x) return x end
Load.ask('/Game/H.H_AnimBP_C','eve',7)
assert(call[1]=='eve' and call[2]=='/Game/H.H_AnimBP' and call[4].UUID==7 and call[4].CallbackTarget=='eve')
Load.ask(A,'eve',8)
assert(call[2]==A)
-- find: the engine's name-hash find once it can tell, with no walk of the objects.
local U=require('core.unreal')
U.controller=function() return 'pc' end
U.object_at=function(p,pc) assert(pc=='pc'); return p==A and 'found' or nil,true end
StaticFindObject=function() error('a walk') end
assert(Load.find(A)=='found' and Load.find(B)==nil)
print('characters_load_test ok')
