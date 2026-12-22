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
-- The tick's read (S19): a local EVE no event came from yet (the first EVE of a Lua load) is read once as a slot 0
-- event, only once the hook is registered; an EVE an event came from is not read again.
do
    local lk,lb,who={},{},nil
    local g=Face.new({log=function(m) lk[#lk+1]=m end,her=function() return who end,hook=function() end,
        body=function(slot,path) lb[#lb+1]=slot..' '..path end})
    who=me
    g.look()
    assert(#lb==0,'Not before the hook is registered')
    g.tick(); g.look(); g.look()
    assert(#lb==1 and lb[1]:find('^0 .*SBO_Lily_Body$') and lk[#lk]:find('local %(read at the tick%)$'),lk[#lk])
    who=pawn(300)
    g.event(who,0)
    g.look()
    assert(#lb==2,'An EVE an event came from is not read again')
    who=pawn(400)
    g.look()
    assert(#lb==3,'A new EVE with no event is read once')
end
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
local tlogs,thooks,asked,tcalls={},{},{},{}
local t=Face.new({log=function(m) tlogs[#tlogs+1]=m end,her=function() return tme end,
    rule={event=function() end,tachy=function(p,start) tcalls[#tcalls+1]={p,start} end},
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
assert(#tcalls==2 and tcalls[1][1]==tme and tcalls[1][2]==true and tcalls[2][1]==tme and tcalls[2][2]==false,
    "The rule's tachy after the cut at Start and at End only (review F4)")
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
for _,h in ipairs(hooks) do
    assert(not (h[1]:find('FinishedLevelSequence') or h[1]:find('ReInitActor') or h[1]:find('ReceiveBeginPlay')),
        'No hook on the Blueprint events that write no face or hair (R12)')
end

-- The rule (S9): on the local pawn, a roster body or a Lily cut on slot 0 puts the row's face, hair, hides and (cut
-- only) band; later events and the next frame put back what SB changed, writing only what differs; another body gives
-- back what the hook changed.
local W={}
local nid=5000
local function obj(full,fields)
    nid=nid+1
    local id=nid
    local o=fields or {}
    o.type=function() return 'UObject' end
    o.IsValid=function() return true end
    o.GetAddress=function() return id end
    o.GetFullName=function() return full end
    return o
end
local assets={}
local function asset(path) assets[path]=assets[path] or obj('Asset '..path); return assets[path] end
StaticFindObject=function(path) return assets[path] end
FName=function(s) return s end
package.loaded.UEHelpers=package.loaded.UEHelpers or {GetPlayer=function() end}
asset('/Script/Engine.SkeletalMeshComponent')
local function short(x) return x and x:GetFullName():match('([^./]+)$') or 'nil' end
local function comp(name,fields)
    local c=obj('SBSkeletalMeshComponent /x.y:'..name,fields)
    c.bHiddenInGame=c.bHiddenInGame or false
    c.OverrideMaterials=c.OverrideMaterials or {}
    function c.SetSkeletalMesh(self,m) W[#W+1]=name..' mesh '..short(m); self.SkeletalMesh=m end
    function c.SetHiddenInGame(self,h) W[#W+1]=name..(h and ' hidden' or ' shown'); self.bHiddenInGame=h end
    function c.SetPhysicsAsset(self,x) W[#W+1]=name..' physics '..short(x); self.PhysicsAssetOverride=x end
    function c.SetMaterial(self,i,m)
        W[#W+1]=name..' slot '..i..' '..short(m)
        for k=#self.OverrideMaterials+1,i do self.OverrideMaterials[k]=false end
        self.OverrideMaterials[i+1]=m or false
    end
    function c.SetAnimClass(self,x) W[#W+1]=name..' anim '..short(x); self.AnimClass=x end
    function c.K2_SetRelativeRotation(self,r) W[#W+1]=name..' rotation'; self.RelativeRotation=r end
    function c.K2_SetRelativeLocation(self,l) W[#W+1]=name..' location'; self.RelativeLocation=l end
    function c.GetFName() return name end
    return c
end
local band=comp('band')
package.loaded['characters.fit']={follower=function(_,_,tag) assert(tag==Face.NECK) return band end,
    find=function(_,_,tag) assert(tag==Face.NECK) return band end,
    wear=function(_,mesh) W[#W+1]='band '..short(mesh) end,empty=function() W[#W+1]='band emptied' end}
local Roster=require('characters.roster')
local SUIT='/Game/Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09.CH_P_EVE_09'
local SUIT2='/Game/Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20.CH_P_EVE_20'
local FACE='/Game/Art/Character/PC/CH_P_EVE_Head/CH_P_EVE_Face_Jali3.CH_P_EVE_Face_Jali3'
local HAIR,HAIR2,ANIM='/Game/h/EVE_HR_A.EVE_HR_A','/Game/h/EVE_HR_B.EVE_HR_B','/Game/h/EVE_HR_A_AnimBP.EVE_HR_A_AnimBP_C'
local CUT='/Game/Art/Character/SBO/LilyCuts/lily_stargazer/CH_P_EVE_09.CH_P_EVE_09'
local function eve()
    local p=obj('CH_P_EVE_01_Blueprint_C /Game/x.y')
    p.Mesh=comp('body',{SkeletalMesh=asset(SUIT)})
    p.Mesh_Face=comp('face',{SkeletalMesh=asset(FACE)})
    p.SBHair=comp('SBHair',{SkeletalMesh=asset(HAIR),AnimClass=asset(ANIM),RelativeRotation={Pitch=90,Yaw=180,Roll=90},
        RelativeLocation={X=1,Y=2,Z=3}})
    p.SBPonytail,p.SBPonytailShort,p.pin=comp('SBPonytail'),comp('SBPonytailShort'),comp('ACC_HairPin')
    p.K2_GetComponentsByClass=function() return {p.pin} end
    return p
end
local mine=eve()
local rlog={}
-- The chosen row: st.row the store's Lily row for the coop slot, st.slot5 SB's slot 5 alias (nil unread).
local st={slot5='BS_Green_Suit'}
local R=Face.rule({log=function(m) rlog[#rlog+1]=m end,cut=function(p) return p==CUT and 'lily_stargazer' or nil end,
    row=function() return st.row end,slot5=function() return st.slot5 end,
    her=function() return mine end,template=function() return asset(FACE) end,load=asset,class_of=asset})
local function has(...)
    local all=table.concat(W,'; ')
    for _,x in ipairs({...}) do assert(all:find(x,1,true),x..' missing in: '..all) end
end
local function hasnt(x) assert(not table.concat(W,'; '):find(x,1,true),x..' written: '..table.concat(W,'; ')) end
local function dress(p,slot,path)
    W={}
    if slot==0 then p.Mesh.SkeletalMesh=asset(path) end
    R.event(p,slot,path)
end
-- No roster body before or now: nothing written; EVE to EVE neither.
dress(mine,0,SUIT); dress(mine,0,SUIT2)
assert(#W==0 and R.worn()==nil,'Plain EVE is never changed: '..table.concat(W,'; '))
R.frame()
assert(#W==0,'No pass without a roster body')
-- Review F1: raven's and scarlet's bodies are SB's own suit meshes. Plain EVE in BS_Nikke_01 or BS_Raven_Hair (slot 5
-- holds SB's suit) gets nothing, at the event or at the tick.
local RAVEN,SCARLET=Roster.get('raven').body,Roster.get('scarlet').body
st.slot5='BS_Nikke_01'; dress(mine,0,SCARLET)
assert(#W==0 and R.worn()==nil,'BS_Nikke_01 is plain EVE: '..table.concat(W,'; '))
st.slot5='BS_Raven_Hair'; dress(mine,0,RAVEN); R.tick(); R.frame()
assert(#W==0 and R.worn()==nil,'BS_Raven_Hair is plain EVE: '..table.concat(W,'; '))
-- The same mesh under SBOChar_raven is Raven; SB's BS_Raven_Hair after it gives back.
st.slot5='SBOChar_raven'; dress(mine,0,RAVEN)
has('face mesh CH_M_NA_53_Facial')
st.slot5='BS_Raven_Hair'; dress(mine,0,RAVEN)
has('face mesh CH_P_EVE_Face_Jali3')
assert(R.worn()==nil)
-- An event that read slot 5 before SB filed the item (or unread): the tick decides again once slot 5 changed.
st.slot5=nil; dress(mine,0,SCARLET)
assert(#W==0,'Unread slot 5: nothing yet')
st.slot5='SBOChar_scarlet'; W={}; R.tick()
has('body slot 1 MI_CH_M_NA_961_Skin','SBHair mesh EVE_HR_Nikke_01')
W={}; R.tick()
assert(#W==0 and R.worn()=='scarlet','The same slot 5: no new decision')
st.slot5='BS_Nikke_01'; W={}; R.tick()
has('face mesh CH_P_EVE_Face_Jali3','SBHair mesh EVE_HR_A')
assert(R.worn()==nil)
mine.Mesh.OverrideMaterials={} -- SB's dress of BS_Nikke_01 puts the suit's own materials.
-- A Lily row's mesh off the store's row is nothing either.
st.slot5='BS_Green_Suit'; dress(mine,0,CUT)
assert(#W==0 and R.worn()==nil,'No chosen row for a cut: '..table.concat(W,'; '))
dress(mine,0,Roster.get('lily').body)
assert(#W==0 and R.worn()==nil,'No chosen row for Lily\'s body: '..table.concat(W,'; '))
dress(mine,0,SUIT)
-- Lily's own body: her face, her hair (overrides off), the ponytails and the hairpin hidden, no band.
mine.SBHair.OverrideMaterials={asset('/Game/m/MI_EVE_Hair.MI_EVE_Hair')}
st.slot5,st.row='SBOChar_lily','lily'
dress(mine,0,Roster.get('lily').body)
has('face mesh SBO_Lily_Artemis_Face','SBHair mesh SBO_Lily_Hair','SBHair anim EVE_HR_05_AnimBP_C','SBHair rotation',
    'SBHair slot 0 nil','SBPonytail hidden','SBPonytailShort hidden','ACC_HairPin hidden')
hasnt('band'); hasnt('SBHair hidden')
assert(R.worn()=='lily','worn: '..tostring(R.worn()))
-- A cut counts as the row's body: that row's face, the band on, the same hair not written again.
st.slot5,st.row='BS_Green_Suit','lily_stargazer'
dress(mine,0,CUT)
has('face mesh SBO_Lily_Stargazer_Face','band SBO_Lily_Stargazer_Neck')
hasnt('SBHair mesh')
assert(R.worn()=='lily_stargazer')
-- A slot 2 event (SB dressed EVE's hair item again, in its colour): her hair again.
mine.SBHair.SkeletalMesh,mine.SBHair.AnimClass=asset(HAIR2),asset(ANIM)
mine.SBHair.OverrideMaterials={asset('/Game/m/MI_EVE_Hair2.MI_EVE_Hair2')}
dress(mine,2,CUT)
has('SBHair mesh SBO_Lily_Hair','SBHair slot 0 nil')
hasnt('band')
-- A slot 1 replay of EVE's face: the row's face again.
mine.Mesh_Face.SkeletalMesh=asset(FACE)
dress(mine,1,CUT)
has('face mesh SBO_Lily_Stargazer_Face')
-- SB's row apply after the event shows the ponytail and the hairpin and repaints SBHair: undone at the next frame,
-- with no band write; a second frame and a frame after an event with nothing changed write nothing.
dress(mine,3,CUT)
assert(#W==0,'Nothing differs: '..table.concat(W,'; '))
mine.SBPonytail.bHiddenInGame,mine.pin.bHiddenInGame=false,false
mine.SBHair.OverrideMaterials={asset('/Game/m/MI_EVE_Hair2.MI_EVE_Hair2')}
W={}
R.frame()
has('SBPonytail hidden','ACC_HairPin hidden','SBHair slot 0 nil')
hasnt('band'); hasnt('face')
W={}
R.frame()
assert(#W==0,'One pass a event')
dress(mine,4,CUT)
R.frame()
assert(#W==0,'No write when nothing changed: '..table.concat(W,'; '))
-- Tachy mode (review F4): at Start, once the cut of the Tachy mesh is on, the row's parts again and the band on the new
-- body; SB showing the ponytail and the hairpin in Tachy mode is undone at each tick's next frame; at End the face
-- and the hair SB changed go back with the band on the suit's body; no pass after End.
local TCUT='/Game/Art/Character/SBO/LilyCuts/lily_stargazer/CH_P_EVE_10.CH_P_EVE_10'
mine.Mesh.SkeletalMesh=asset(TCUT)
W={}
R.tachy(mine,true)
has('band SBO_Lily_Stargazer_Neck')
R.frame()
mine.SBPonytail.bHiddenInGame,mine.pin.bHiddenInGame=false,false
W={}
R.frame()
assert(#W==0,'One pass a due')
R.tick()
R.frame()
has('SBPonytail hidden','ACC_HairPin hidden')
mine.Mesh.SkeletalMesh,mine.Mesh_Face.SkeletalMesh=asset(CUT),asset(FACE)
mine.SBHair.SkeletalMesh,mine.SBHair.AnimClass=asset(HAIR2),asset(ANIM) -- SB's restore dressed EVE's hair.
mine.SBHair.OverrideMaterials={asset('/Game/m/MI_EVE_Hair2.MI_EVE_Hair2')}
W={}
R.tachy(mine,false)
has('face mesh SBO_Lily_Stargazer_Face','SBHair mesh SBO_Lily_Hair','band SBO_Lily_Stargazer_Neck')
R.frame()
mine.SBPonytail.bHiddenInGame=false
W={}
R.tick()
R.frame()
assert(#W==0,'No pass after End: '..table.concat(W,'; '))
mine.SBPonytail.bHiddenInGame=true
-- Another pawn's state is not this one's: a new EVE in an EVE suit gets nothing.
local other2=eve()
dress(other2,0,SUIT)
assert(#W==0,'Only the pawn it changed')
-- Back to an EVE suit: the class default face, SB's last hair dress, the components shown, the band emptied.
dress(mine,0,SUIT)
has('face mesh CH_P_EVE_Face_Jali3','SBHair mesh EVE_HR_B','SBHair anim EVE_HR_A_AnimBP_C','SBHair rotation',
    'SBHair location','SBPonytail shown','SBPonytailShort shown','ACC_HairPin shown','band emptied')
assert(R.worn()==nil)
dress(mine,0,SUIT2)
assert(#W==0,'Given back once')
-- Raven: her physics on the body, SBHair hidden (no hair of hers); cleared at the next EVE suit while the body holds
-- it; one SB set since stays.
st.row,st.slot5=nil,'SBOChar_raven'
dress(mine,0,Roster.get('raven').body)
has('body physics CH_M_NA_53_Physics','SBHair hidden','face mesh CH_M_NA_53_Facial')
dress(mine,0,SUIT)
has('body physics nil','SBHair shown','face mesh CH_P_EVE_Face_Jali3')
st.slot5='SBOChar_raven'
dress(mine,0,Roster.get('raven').body)
mine.Mesh.PhysicsAssetOverride=asset('/Game/p/SB_Physics.SB_Physics')
dress(mine,0,SUIT)
hasnt('body physics')
-- Hazel hides Mesh_Face; it shows again after her.
st.slot5='SBOChar_hazel'
dress(mine,0,Roster.get('hazel').body)
has('face hidden'); hasnt('face mesh')
dress(mine,0,SUIT)
has('face shown')
-- A body put on EVE with no slot event. Tachy mode with no cut for the row (another character, or Lily without the
-- cuts' containers): EVE's own face and hair go with SB's Tachy mesh at once, the row's come back at End.
local TMESH='/Game/Art/Character/PC/CH_P_EVE_10/CH_P_EVE_10.CH_P_EVE_10'
local tcut -- What the row's cut of the Tachy mesh is, nil for none.
local V=Face.new({log=function() end,her=function() return mine end,hook=function() end,rule=R,
    tachy_cut=function() return tcut end,load=function() end})
for _,id in ipairs({'hazel','raven','tachy','lily'}) do
    st.slot5,st.row,tcut='SBOChar_'..id,id=='lily' and id or nil,id=='lily' and '/Game/no.no' or nil
    local body=Roster.get(id).body
    dress(mine,0,body); R.frame()
    assert(R.worn()==id)
    mine.Mesh.SkeletalMesh=asset(TMESH)
    W={}
    V.show(mine,'Tachy','Start')
    has('SBPonytail shown',id=='hazel' and 'face shown' or 'face mesh CH_P_EVE_Face_Jali3',
        id=='lily' and 'SBHair mesh EVE_HR_B' or 'SBHair shown')
    assert(R.worn()==nil,id..': EVE in Tachy mode')
    W={}
    R.tick(); R.frame()
    assert(#W==0,id..' stays aside during Tachy mode: '..table.concat(W,'; '))
    mine.Mesh.SkeletalMesh=asset(body)
    V.show(mine,'Tachy','End')
    has('SBPonytail hidden',id=='hazel' and 'face hidden' or 'face mesh')
    hasnt('band')
    assert(R.worn()==id,id..' again after Tachy mode')
end
-- Lily's own item with the cut in Tachy mode: the tick decides nothing again, no band on her own body after End.
mine.Mesh.SkeletalMesh=asset(CUT)
R.tachy(mine,true); R.frame()
W={}
R.tick(); R.frame()
assert(#W==0 and R.worn()=='lily','The cut in Tachy mode is no new body: '..table.concat(W,'; '))
mine.Mesh.SkeletalMesh=asset(Roster.get('lily').body)
W={}
R.tachy(mine,false)
has('band emptied'); hasnt('band SBO')
-- A Stellar Closet look or a sbo wear suit over a character: the tick gives EVE's face and hair back. The character's
-- body handed back brings hers on again. A body with no mesh yet decides nothing.
st.slot5,st.row='SBOChar_hazel',nil
dress(mine,0,Roster.get('hazel').body); R.frame()
mine.Mesh.SkeletalMesh=asset('/Game/OutfitMods/x/Look.Look')
W={}
R.tick()
has('face shown','SBHair shown')
assert(R.worn()==nil)
mine.Mesh.SkeletalMesh=nil
W={}
R.tick()
assert(#W==0,'No mesh: nothing')
mine.Mesh.SkeletalMesh=asset(Roster.get('hazel').body)
R.tick()
has('face hidden','SBHair hidden')
assert(R.worn()=='hazel')
W={}
R.tick()
assert(#W==0,'The same body: no new decision')
st.slot5='BS_Green_Suit'
dress(mine,0,SUIT)
-- Scarlet's slot 1 skin on her body.
st.slot5='SBOChar_scarlet'
dress(mine,0,Roster.get('scarlet').body)
has('body slot 1 MI_CH_M_NA_961_Skin','SBHair mesh EVE_HR_Nikke_01')
-- The module off: what the hook changed given back on the local pawn.
W={}
R.off()
has('face mesh CH_P_EVE_Face_Jali3','SBHair mesh EVE_HR_B','ACC_HairPin shown')
assert(R.worn()==nil)
-- A Lua reload over a worn character (Ctrl+R): the parts are on already, so the new load writes none of them. What the
-- load before it changed comes from the store: SB's suit, sbo character off and sbo off give EVE's look back whole.
do
    local kept_mine,file=mine,nil
    local store={save=function(l) file=l; return true end,load=function() return file end,clear=function() file=nil end}
    local function load_rule()
        return Face.rule({log=function() end,cut=function(p) return p==CUT and 'lily_stargazer' or nil end,store=store,
            row=function() return st.row end,slot5=function() return st.slot5 end,her=function() return mine end,
            template=function() return asset(FACE) end,load=asset,class_of=asset})
    end
    local MI=asset('/Game/m/MI_EVE_Hair.MI_EVE_Hair')
    local function put_on(id,path)
        mine=eve()
        mine.SBHair.OverrideMaterials={MI}
        st.slot5,st.row='SBOChar_'..id,id:find('^lily') and id or nil
        R=load_rule()
        dress(mine,0,path or Roster.get(id).body); R.frame()
        R=load_rule()
        dress(mine,0,path or Roster.get(id).body) -- The tick's read of her (Face.new's look).
        assert(R.worn()==id)
    end
    local function plain(id)
        local e=mine
        assert(e.Mesh_Face.SkeletalMesh==asset(FACE) and e.Mesh_Face.bHiddenInGame==false,id..': her face')
        assert(e.SBHair.SkeletalMesh==asset(HAIR) and e.SBHair.AnimClass==asset(ANIM) and e.SBHair.bHiddenInGame==false
            and e.SBHair.OverrideMaterials[1]==MI and e.SBHair.RelativeRotation.Yaw==180
            and e.SBHair.RelativeLocation.Z==3,id..': her hair')
        assert(not (e.SBPonytail.bHiddenInGame or e.SBPonytailShort.bHiddenInGame or e.pin.bHiddenInGame),
            id..': her ponytail and hairpin')
        assert(e.Mesh.PhysicsAssetOverride==nil,id..': her physics')
        assert(file==nil and R.worn()==nil,id..': nothing kept once given back')
    end
    for _,id in ipairs({'lily','raven','hazel','scarlet'}) do
        put_on(id)
        st.slot5,st.row='BS_Green_Suit',nil
        dress(mine,0,SUIT2)
        plain(id)
        put_on(id)
        R=load_rule()
        R.off() -- sbo off before any event of this load.
        plain(id)
    end
    -- A cut's band, still on after the store's row went during the reload.
    put_on('lily_stargazer',CUT)
    st.slot5,st.row='BS_Green_Suit',nil
    R=load_rule()
    dress(mine,0,SUIT)
    has('band emptied')
    plain('lily_stargazer')
    -- SB dressed another hair since: that one comes back after the reload.
    put_on('kaya')
    mine.SBHair.SkeletalMesh,mine.SBHair.AnimClass=asset(HAIR2),asset(ANIM)
    dress(mine,2)
    R=load_rule()
    st.slot5='BS_Green_Suit'
    dress(mine,0,SUIT)
    has('SBHair mesh EVE_HR_B')
    -- What was kept for an earlier EVE says nothing about a new one.
    put_on('hazel')
    mine=eve()
    R=load_rule()
    st.slot5='BS_Green_Suit'
    dress(mine,0,SUIT)
    assert(#W==0,'A new EVE: '..table.concat(W,'; '))
    mine=kept_mine
end
-- Through the hook: the rule gets the local pawn's events only.
local seen={}
local hook2={}
local f2=Face.new({log=function() end,her=function() return mine end,hook=function(path,cb) hook2[path]=cb end,
    rule={event=function(p,slot,path) seen[#seen+1]={p,slot,path} end}})
mine.GetClass=function() return class end
f2.tick()
hook2[Face.EVENT](param(mine),param(0))
hook2[Face.EVENT](param(other2),param(0))
assert(#seen==1 and seen[1][1]==mine and seen[1][2]==0 and seen[1][3]==Roster.get('scarlet').body,
    'The rule gets local events only')
print('characters_face_test ok')
