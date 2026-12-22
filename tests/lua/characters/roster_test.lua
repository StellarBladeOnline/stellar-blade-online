-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo character's roster (characters/roster.lua): 18 rows with unique ids. Each row has a look number, the character
-- code realm players receive. The numbers are frozen here: a number never moves to another row and is never reused. EVE
-- is look 0 and has no row. Each row's height_cm is the measured one: EVE's 170 for a row shown at her size. Lily's
-- seven rows carry of='lily', the group the creator's outfit row walks. Each of them names its neck band, no other row.
-- Each of them also names a band for each suit mesh of characters/skins.lua's Skins.necks.
-- Lily's seven rows carry her skin for EVE's 61 skin materials and 22 cloth materials that paint skin
-- (characters/skins.lua). No other row has skin.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Roster=require('characters.roster')
local LOOK={tachy=1,raven=2,kaya=3,scarlet=4,hazel=5,kara=6,enya=7,mothersphere=8,rael=9,roxanne=10,lily=11,
    lily_stargazer=12,lily_rainy=13,lily_shower=14,lily_offduty=15,lily_dayoff=16,lily_yorha=17,iberis=18}
local LILY={lily=true,lily_stargazer=true,lily_rainy=true,lily_shower=true,lily_offduty=true,lily_dayoff=true,
    lily_yorha=true}
assert(#Roster.list==18,#Roster.list)
local ids,looks,lilies={},{},0
for _,id in ipairs(Roster.list) do
    assert(not ids[id],'id twice: '..id)
    ids[id]=true
    local row=Roster.get(id)
    assert(row and row.id==id,id)
    assert(row.look==LOOK[id],id..' look '..tostring(row.look))
    assert(not looks[row.look],'look twice: '..tostring(row.look))
    looks[row.look]=true
    if LILY[id] then assert(row.of=='lily',id..' of'); lilies=lilies+1
    else assert(row.of==nil,id..' has of') end
end
for n=1,18 do assert(looks[n],'look '..n..' missing') end
-- Every row's height in cm as tools/characters/height.py measured it: EVE's for a row shown at her size.
local HEIGHT={kaya=153,hazel=188,kara=185,enya=172,mothersphere=143,rael=185,roxanne=182,lily=164,lily_stargazer=164,
    lily_rainy=164,lily_shower=164,lily_offduty=164,lily_dayoff=164,lily_yorha=164,iberis=165}
assert(Roster.EVE_HEIGHT_CM==170,tostring(Roster.EVE_HEIGHT_CM))
for _,id in ipairs(Roster.list) do
    local row=Roster.get(id)
    local want=row.resize and HEIGHT[id] or Roster.EVE_HEIGHT_CM
    assert(math.type(row.height_cm)=='integer' and row.height_cm==want,id..' height '..tostring(row.height_cm))
end
assert(lilies==7,lilies)
-- Lily's neck bands (tools/characters/neckband.py, in zSBO_Characters_P): each Lily row names its outfit's band as an
-- object path <package>.<name> in SBO's Lily folder, the name the package's last part. No other row has one.
local NECK={lily='Artemis',lily_stargazer='Stargazer',lily_rainy='Rainy',lily_shower='Shower',lily_offduty='OffDuty',
    lily_dayoff='DayOff',lily_yorha='YoRHa'}
for _,id in ipairs(Roster.list) do
    local row,outfit=Roster.get(id),NECK[id]
    if outfit then
        local name='SBO_Lily_'..outfit..'_Neck'
        assert(row.neck=='/Game/Art/Character/SBO/Lily/'..name..'.'..name,id..' neck '..tostring(row.neck))
        local package,object=row.neck:match('^(/Game/[%w_/]+)%.([%w_]+)$')
        assert(package and package:match('[^/]+$')==object,id..' neck is not an object path')
        assert(row.body:gsub('_Body%.','_Neck.'):gsub('_Body$','_Neck')==row.neck,id..": not her body's outfit")
    else assert(row.neck==nil,id..' has a neck') end
end
-- A row's skin (characters/stage.lua's skin step): each key a game object path (an EVE skin material) or
-- '<suit mesh>|<EVE skin material>' with both game object paths and the material a key of its own, each value an object
-- path in SBO's pak. Lily's rows take their group's map from characters/skins.lua: 83 EVE materials (61 skin, 22 cloth
-- that paint skin), each with the MIC baked for that group. 8 suit mesh keys name the MIC of a suit whose neck ring has
-- a normal map of its own. Shower shares Rainy's group, DayOff OffDuty's.
local GROUP={lily='lily',lily_stargazer='lily_stargazer',lily_rainy='lily_rainy',lily_shower='lily_rainy',
    lily_offduty='lily_offduty',lily_dayoff='lily_offduty',lily_yorha='lily_yorha'}
local function object_path(p)
    local package,object=tostring(p):match('^(/Game/[%w_/]+)%.([%w_]+)$')
    return package and package:match('[^/]+$')==object
end
for _,id in ipairs(Roster.list) do
    local row=Roster.get(id)
    assert(row.skin==nil or type(row.skin)=='table',id..' skin')
    for from,to in pairs(row.skin or {}) do
        local mesh,mat=tostring(from):match('^([^|]+)|(.+)$')
        for _,p in ipairs(mesh and {mesh,mat} or {from}) do
            assert(object_path(p) and not p:find('^/Game/Art/Character/SBO/'),id..' skin key '..tostring(from))
        end
        assert(not mesh or row.skin[mat],id..' skin key '..tostring(from)..': its material has no key of its own')
        assert(object_path(to) and to:find('^/Game/Art/Character/SBO/'),id..' skin '..tostring(to))
    end
    if GROUP[id] then
        local n,m=0,0
        for from,to in pairs(row.skin or {}) do
            if from:find('|',1,true) then m=m+1 else n=n+1 end
            local group=to:match('/MI_SBO_(lily_stargazer)_') or to:match('/MI_SBO_(lily_rainy)_')
                or to:match('/MI_SBO_(lily_offduty)_') or to:match('/MI_SBO_(lily_yorha)_') or to:match('/MI_SBO_(lily)_')
            assert(group==GROUP[id],id..': '..to..' is not of group '..GROUP[id])
        end
        assert(n==83,id..' has skin for '..n..' EVE materials, not 83')
        assert(m==8,id..' has '..m..' suit mesh keys, not 8')
    else assert(row.skin==nil,id..' has skin') end
end
-- Roster.skin_on, the skin step's lookup: a '<suit mesh>|<material>' key wins over the material's own key on that mesh
-- only. The map of a mesh is made once.
local MAT='/Game/Art/Character/PC/CH_P_EVE_08/MI_CH_P_EVE_08_Skin.MI_CH_P_EVE_08_Skin'
local MAT2='/Game/Art/Character/PC/CH_P_EVE_03/MI_CH_P_EVE_03_Skin.MI_CH_P_EVE_03_Skin'
local MESH='/Game/Art/Character/PC/CH_P_EVE_03/CH_P_EVE_03_Body.CH_P_EVE_03_Body'
local OTHER='/Game/Art/Character/PC/CH_P_EVE_11/CH_P_EVE_11.CH_P_EVE_11'
local skin={[MAT]='plain',[MAT2]='plain2',[MESH..'|'..MAT]='own'}
local on,off=Roster.skin_on(skin,MESH),Roster.skin_on(skin,OTHER)
assert(on[MAT]=='own' and on[MAT2]=='plain2' and on[MESH..'|'..MAT]==nil,'On its mesh: its own key, then the plain')
assert(off[MAT]=='plain' and off[MAT2]=='plain2' and off[MESH..'|'..MAT]==nil,'On another mesh: the plain key')
assert(Roster.skin_on(skin,nil)[MAT]=='plain','No mesh: the plain key')
assert(Roster.skin_on(skin,MESH)==on and Roster.skin_on(skin,OTHER)==off,'Made once')
for id,group in pairs(GROUP) do
    local row=Roster.get(id)
    for from,to in pairs(row.skin) do
        local mesh,mat=from:match('^([^|]+)|(.+)$')
        if mesh then assert(Roster.skin_on(row.skin,mesh)[mat]==to,id..' '..from)
        else assert(Roster.skin_on(row.skin,'/Game/SBO_Test/NoSuit.NoSuit')[from]==to,id..' '..from..' in '..group) end
    end
end
-- A band per suit (option 1a, her yes of 2026-12-19): characters/skins.lua's Skins.necks gives 20 suit meshes the
-- suffix of their band, each mesh a game object path. CH_P_EVE_47 and CH_P_EVE_Nikke_04 keep the band as built (Baked):
-- their normal maps were baked toward it. Each Lily row names, for each of those meshes, her outfit's band with that
-- suffix. No other row has necks.
local Skins=require('characters.skins')
local SUFFIX={['07']=2,['11']=1,['14']=4,['26']=2,['40']=3,['46']=2,['49']=2,Nier03=1,OneMillion=1,Baked=2}
local per,meshes={},0
for mesh,suffix in pairs(Skins.necks) do
    assert(object_path(mesh) and not mesh:find('^/Game/Art/Character/SBO/'),'Skins.necks key '..tostring(mesh))
    assert(SUFFIX[suffix],'Skins.necks suffix '..tostring(suffix))
    per[suffix],meshes=(per[suffix] or 0)+1,meshes+1
end
assert(meshes==20,meshes..' suit meshes in Skins.necks')
for suffix,n in pairs(SUFFIX) do assert(per[suffix]==n,suffix..': '..tostring(per[suffix])) end
assert(Skins.necks['/Game/Art/Character/PC/CH_P_EVE_47/CH_P_EVE_47.CH_P_EVE_47']=='Baked'
    and Skins.necks['/Game/DLC_2/Art/Character/PC/CH_P_EVE_Nikke_04/CH_P_EVE_Nikke_04.CH_P_EVE_Nikke_04']=='Baked',
    'CH_P_EVE_47 and Anis keep the band as built')
for _,id in ipairs(Roster.list) do
    local row,outfit=Roster.get(id),NECK[id]
    if outfit then
        local n=0
        for mesh,band in pairs(row.necks) do
            local name='SBO_Lily_'..outfit..'_Neck_'..tostring(Skins.necks[mesh])
            assert(band=='/Game/Art/Character/SBO/Lily/'..name..'.'..name,id..' '..mesh..': '..tostring(band))
            n=n+1
        end
        assert(n==20,id..' has '..n..' suit bands')
    else assert(row.necks==nil,id..' has necks') end
end
assert(Roster.get('eve')==nil,'EVE has no row')
-- The tries have rows and stay out of the list. Realm players see Raven. raven_sbo wears a body of the first test pak.
-- The others wear EVE's suits from the game's own files, with her fitted head and her skin from the second pak.
local OUTFITS='/Game/Art/Character/SBO/RavenOutfits/'
assert(#Roster.tries==134 and #Roster.all==#Roster.list+#Roster.tries,#Roster.tries..' tries')
local bodies,names,bare={},{},{}
for _,id in ipairs(Roster.tries) do
    local row=Roster.get(id)
    assert(not ids[id] and row.id==id and row.look==2 and row.hide_hair and not row.resize,id)
    ids[id]=true
    assert(not bodies[row.body] and not names[row.name],id..': a body and a name of its own')
    bodies[row.body],names[row.name]=true,true
    if id=='raven_sbo' then
        assert(not row.suit and row.body=='/Game/Art/Character/SBO/RavenTest/SBO_RavenTest_sbo.SBO_RavenTest_sbo',
            row.body)
        assert(row.face=='/Game/Art/Character/SBO/RavenTest/SBO_RavenTest_Head.SBO_RavenTest_Head',row.face)
    else
        assert(row.suit and row.skin and row.body:match('^/Game/[%w_/]+/([%w_]+)%.%1$'),row.body)
        assert(row.physics:match('^/Game/[%w_/]+/([%w_]+)%.%1$'),row.physics)
        local head=row.face:match('^'..OUTFITS..'(SBO_Raven_Head%a*)%.%1$')
        assert(head=='SBO_Raven_Head' or head=='SBO_Raven_HeadBare',row.face)
        if head=='SBO_Raven_HeadBare' then bare[#bare+1]=id end
        local last=-1
        for _,m in ipairs(row.materials) do
            assert(m.slot>last and m.path:match('^'..OUTFITS..'Mat/(MI_RV_[%w_]+)%.%1$'),id..' slot '..m.slot)
            last=m.slot
        end
    end
end
-- The suits with hair of their own (Bayonetta's four) and the two closed bear heads: her head without hair.
assert(table.concat(bare,' ')=='raven_bayonetta_01 raven_bayonetta_02 raven_bayonetta_03 raven_bayonetta_04 raven_45 '
    ..'raven_45_typeb',table.concat(bare,' '))
-- A suit slot wears the same material as her skin map gives for it.
local bunny=Roster.get('raven_47')
assert(bunny.name=='Raven (Cyber Bunny)' and #bunny.materials==1 and bunny.materials[1].slot==0,bunny.name)
local known={}
for _,to in pairs(bunny.skin) do known[to]=true end
assert(known[bunny.materials[1].path],bunny.materials[1].path)
print('characters_roster_test ok')
