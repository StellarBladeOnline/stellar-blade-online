-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- characters/face.lua's probe: the hook waits for the local EVE of the Blueprint's class, is registered once on NotifyBP_SetMesh, and
-- logs each event's slot, the body's mesh path, the pawn's address and local or other. It writes nothing. Its Tachy
-- part (NotifyShowEvent) sets the Lily row's cut of the Tachy mesh at Start.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Face=require('characters.face')
local function object(addr,full,fields)
    local o=fields or {}
    o.type=function() return 'UObject' end
    o.IsValid=function() return true end
    o.GetAddress=function() return addr end
    o.GetFullName=function() return full end
    return setmetatable(o,{__newindex=function() error('the probe writes nothing') end})
end
local skeleton=object(8,'Skeleton /Game/s.s')
local mesh=object(7,'SkeletalMesh /Game/Art/Character/SBO/Lily/SBO_Lily_Body.SBO_Lily_Body',{Skeleton=skeleton})
local class=object(9,'BlueprintGeneratedClass '..Face.CLASS)
local function pawn(addr)
    return object(addr,'CH_P_EVE_01_Blueprint_C /Game/x.y',{Mesh=object(addr+1,'C /x',{SkeletalMesh=mesh}),
        GetClass=function() return class end})
end
local me,other=pawn(100),pawn(200)
local logs,hooks,loaded,bodies={},{},false,{}
local f=Face.new({log=function(m) logs[#logs+1]=m end,her=function() return loaded and me or nil end,
    hook=function(path,cb) hooks[#hooks+1]={path,cb} end,
    body=function(slot,path,sk) bodies[#bodies+1]={slot,path,sk} end})
f.tick()
assert(#hooks==0,'No hook before EVE is in the world')
loaded=true
f.tick(); f.tick()
assert(#hooks==2 and hooks[1][1]==Face.EVENT and Face.EVENT:find(':NotifyBP_SetMesh$'),'One hook on the event')
assert(hooks[2][1]==Face.SHOW and Face.SHOW:find(':NotifyShowEvent$'),'One on NotifyShowEvent')
local function param(v) return {type=function() return 'RemoteUnrealParam' end,get=function() return v end} end
hooks[1][2](param(me),param(0))
assert(logs[#logs]=='SetMesh slot 0 body /Game/Art/Character/SBO/Lily/SBO_Lily_Body.SBO_Lily_Body pawn 100 local',
    logs[#logs])
hooks[1][2](param(other),param(2))
assert(logs[#logs]:find('^SetMesh slot 2 .* pawn 200 other$'),logs[#logs])
assert(#bodies==1 and bodies[1][1]==0 and bodies[1][2]:find('SBO_Lily_Body$') and bodies[1][3]==skeleton,
    'The size claim gets the local pawn\'s events only, with the body and its skeleton')
-- Tachy mode (S12): at Start the Blueprint has put its Tachy mesh and that mesh's materials on Mesh; the hook then sets
-- the Lily row's cut of that mesh and each slot to the cut's own material. End, other tags, another pawn, no cut and
-- no tachy_cut change nothing.
local writes={}
local function tachy_pawn(addr,path)
    local m=object(addr+2,'SkeletalMesh '..path)
    local body=object(addr+1,'C /x',{SkeletalMesh=m,
        SetSkeletalMesh=function(_,x,reset) writes[#writes+1]={'mesh',x,reset} end,
        SetMaterial=function(_,i,x) writes[#writes+1]={'mat',i,x} end})
    return object(addr,'CH_P_EVE_01_Blueprint_C /Game/x.y',{Mesh=body,GetClass=function() return class end})
end
local TACHY='/Game/Art/Character/PC/CH_P_EVE_10/CH_P_EVE_10.CH_P_EVE_10'
local NOACC='/Game/Art/Character/PC/CH_P_EVE_Fusion/CH_P_EVE_Fusion_NoAcc.CH_P_EVE_Fusion_NoAcc'
local function cut_of(path) return '/Game/Art/Character/SBO/LilyCuts/lily/'..path:match('[^/]+$') end
local mat0,mat1=object(31,'MaterialInstanceConstant /a.a'),object(32,'MaterialInstanceConstant /b.b')
local cut=object(30,'SkeletalMesh cut',{Materials={{MaterialInterface=mat0},{MaterialInterface=mat1}}})
local tme=tachy_pawn(300,TACHY)
local tlogs,thooks,asked={},{},{}
local t=Face.new({log=function(m) tlogs[#tlogs+1]=m end,her=function() return tme end,
    hook=function(path,cb) thooks[path]=cb end,
    tachy_cut=function(path) asked[#asked+1]=path return cut_of(path) end,
    load=function(path) return path:find('LilyCuts',1,true) and cut or nil end})
t.tick()
local function fire(pawn,tag,value) thooks[Face.SHOW](param(pawn),param(tag),param(value)) end
fire(tme,'Tachy','Start')
assert(#writes==3 and writes[1][1]=='mesh' and writes[1][2]==cut and writes[1][3]==true,'The cut after the Blueprint')
assert(writes[2][2]==0 and writes[2][3]==mat0 and writes[3][2]==1 and writes[3][3]==mat1,"The cut's own materials")
assert(asked[1]==TACHY and tlogs[#tlogs]==('tachy Tachy: '..TACHY..' as '..cut_of(TACHY)),tlogs[#tlogs])
writes={}
fire(tme,'Tachy','End')
fire(tme,'Drone','Start')
fire(tachy_pawn(400,TACHY),'Tachy','Start')
assert(#writes==0,"End is SB's restore; other tags and another pawn change nothing")
local fme=tachy_pawn(500,NOACC)
tme=fme
fire(fme,'TachyFusion','Start')
assert(asked[#asked]==NOACC and writes[1][2]==cut,'CH_P_EVE_Fusion_NoAcc gets its own cut')
writes={}
local n=Face.new({log=function() end,her=function() return fme end,hook=function(path,cb) thooks[path]=cb end,
    tachy_cut=function() return nil end,load=function() return cut end})
n.tick()
fire(fme,'TachyFusion','Start')
local none=Face.new({log=function() end,her=function() return fme end,hook=function(path,cb) thooks[path]=cb end})
none.tick()
fire(fme,'TachyFusion','Start')
assert(#writes==0,'No Lily row or no cut: nothing')
print('characters_face_test ok')
