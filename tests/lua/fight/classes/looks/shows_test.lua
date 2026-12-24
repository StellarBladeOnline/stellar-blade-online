-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/looks/shows.lua over fake shows and rows of the engine: one show a pass, each a rooted copy with keys
-- of its own, then the rows, with an FName where the game holds one and a string where it holds a string; nothing
-- built while a part is not in memory, before our rows are in or without a class; found again after a Lua reload and
-- never made twice; the glow of each class; a second clip and a rate; the rows of the game after a failure, said once,
-- and after stop, also when an earlier Lua load wrote them.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local List=require('fight.classes.looks.list')
local Shows=require('fight.classes.looks.shows')
local function fname(t,add) return {kind='FName',text=t,add=add,ToString=function(n) return n.text end} end
FName=fname
local next_address=0x1000
local paths,made,wrote={},{},{} -- Every object by its path; the shows made; each write into a row.
local function object(path,fields)
    next_address=next_address+0x10
    local at,o=next_address,fields or {}
    o.path=path
    o.type=function() return 'UObject' end
    o.IsValid=function(s) return not s.gone end
    o.GetAddress=function() return at end
    o.GetFullName=function(s) return 'Object '..s.path end
    o.GetClass=function(s) return s.class end
    o.GetOuter=function(s) return s.outer end
    paths[path]=o
    return o
end
local SHOW=object('/Script/SB.SBShowData')
local KEYS={}
for _,k in ipairs({'Anim','Decal','Particle','Sound','Vibration'}) do
    KEYS['SBShow'..k..'Key']=object('/Script/SB.SBShow'..k..'Key')
end
-- A show of the game with its keys: the fields the module writes, as the shipped ones have them.
local function template(path,keys)
    local folder,name=path:match('^(.*/)([^/]+)$')
    local package=object('/Game/Art/Show/'..folder..name)
    local show=object(package.path..'.'..name,{class=SHOW,outer=package,EndTime=1.7,bUseStep=true,keys={}})
    for key,fields in pairs(keys) do
        fields.class,fields.outer=KEYS[key:match('^(.-)_%d$')],show
        show.keys[key]=object(show.path..':'..key,fields)
    end
    return show
end
local MOVE=template(Shows.MOVE,{SBShowAnimKey_0={AnimResourcePath=fname('old'),bAbsoluteResourcePath=false,
    bUseCharacterCustomAnim=true,PlayStartTime=-1.0,PlayEndTime=-1.0,PlayRate=1.0,Duration=1.7}})
local GLOW=template(Shows.GLOW,{
    SBShowDecalKey_0={StartTime=0.0,LifeTime=0.5,Duration=0.5,DecalMaterial=object('/Game/green')},
    SBShowParticleKey_2={StartTime=0.0,bEnable=true},SBShowSoundKey_1={bEnable=true},
    SBShowVibrationKey_1={bEnable=true}})
local shared=false -- Whether a copy still has the keys of the show it was made from.
local keyless=false
-- As UE4SS: with an outer the object of that name in it, else the one of that path.
function StaticFindObject(a,outer,name,exact)
    if type(a)=='string' then return paths[a] end
    assert(exact==false)
    if outer.keys then return outer.keys[name] end
    return paths[outer.path..'.'..name]
end
function StaticConstructObject(class,outer,name,flags,internal,copy,graph,from)
    assert(class==SHOW and name.add==1 and flags==0x1 and internal==0x40000000 and copy==false and graph==false)
    assert(outer==from.outer,'in the package of the show it is made from')
    local fields={class=class,outer=outer,from=from,EndTime=from.EndTime,bUseStep=from.bUseStep,keys={}}
    local show=object(outer.path..'.'..name.text,fields)
    for key,k in pairs(keyless and {} or from.keys) do
        if shared then show.keys[key]=k
        else
            local own={}
            for f,v in pairs(k) do own[f]=v end
            own.outer=show
            show.keys[key]=object(show.path..':'..key,own)
        end
    end
    made[#made+1]=show
    return show
end

-- The live rows. A write goes through __newindex, which knows each field's kind.
local KIND={ShowPath='FName',NextStepAlias='FName',ActiveShowPath='string',Duration='number',
    StartDelayTime='number',bKeepPlayedShowWhenDeactive='boolean'}
local refuse={}
local function row(key,fields)
    return setmetatable({},{__index=fields,__newindex=function(_,f,v)
        assert(KIND[f],f..' is no field here')
        local kind=type(v)=='table' and v.kind or type(v)
        assert(kind==KIND[f],key..'.'..f..' takes a '..KIND[f]..', not a '..kind) -- The game crashes.
        if refuse[f] then error('no write') end
        wrote[#wrote+1]=key..'.'..f
        fields[f]=kind=='string' and fname(v) or v
    end})
end
local function array(...)
    local list={...}
    for i,t in ipairs(list) do list[i]=fname(t) end
    return setmetatable({GetArrayNum=function() return #list end},{__index=function(_,i) return list[i] end,
        __newindex=function(_,i,v)
            assert(math.type(i)=='integer' and i>=1 and i<=#list,'outside of its length')
            assert(v.kind=='FName')
            if refuse.moves then error('no write') end
            wrote[#wrote+1]='moves '..i
            list[i]=v
        end})
end
local cast,heal
-- One skill with rows is enough here. list_test.lua checks those of the others.
for id,look in pairs(require('fight.classes.looks.list').LOOKS) do
    if id~='vital_strike' then look.rows=nil end
end
local GAME='CH_P_EVE_01/Skill/P_Eve_Sword_Normal_StrongAttack10 0.9 P_Eve_Sword_Normal_StrongAttack10_Move1_RM None;  '
    ..'false'
local OURS=Shows.MOVE..'.SBOvital_strike 0.2 P_Eve_Sword_Beta_ChainStab1_Ex_Move1 None; '
    ..Shows.GLOW..'.SBOvital_strike_glow true'
local function ship()
    cast={ShowPath=fname('CH_P_EVE_01/Skill/P_Eve_Sword_Normal_StrongAttack10'),Duration=0.9,
        SelfMoveAliasArray=array('P_Eve_Sword_Normal_StrongAttack10_Move1_RM','None')}
    heal={StartDelayTime=0,ActiveShowPath=fname(''),bKeepPlayedShowWhenDeactive=false}
end
local function data(name,rows)
    object('/Game/Local/Data/'..name..'.'..name).FindRow=function(_,key) return rows()[key] end
end
data('SkillActiveStepTable',function() return {SBOClass_VitalCast=row('cast',cast)} end)
data('EffectTable',function() return {SBOClass_VitalHeal=row('heal',heal)} end)
local function reads()
    local moves=cast.SelfMoveAliasArray
    return ('%s %g %s %s; %s %s'):format(cast.ShowPath.text,cast.Duration,moves[1].text,moves[2].text,
        heal.ActiveShowPath.text,heal.bKeepPlayedShowWhenDeactive)
end
ship(); assert(reads()==GAME)

local kept,asked={},{} -- What the keep serves, by path.
local function keep(path,o) kept[path]=o or paths[path] or object(path) end
local ready,logs,writes=true,{},0
local s
local function new()
    logs,writes={},0
    s=Shows.new({ready=function() return ready end,get=function(p) asked[p]=true return kept[p] end,
        written=function() writes=writes+1 end,log=function(m) logs[#logs+1]=m end})
end
local function passes(n,class) for _=1,n do s.tick(class) end end
local CLIP='/Game/Art/Character/PC/CH_P_EVE_01/Animation/Eve_Sword_Beta_Absorption'
local WHOLE=CLIP..'.Eve_Sword_Beta_Absorption'

-- Nothing before the rows are in, without a class or for a class with no show, nor while a part is missing
new(); ready=false; passes(5,'vitalist'); ready=true; passes(5,nil); passes(5,'lancer'); passes(5,'descender')
assert(next(asked)==nil and #made==0)
passes(5,'vitalist'); assert(asked[MOVE.path] and #made==0 and reads()==GAME and #logs==0)
keep(MOVE.path); passes(5,'vitalist'); assert(asked[WHOLE] and #made==0,'its clip')
-- A part of one show does not hold back the other. One a pass, then the rows in a pass of their own
keep(GLOW.path); s.tick('vitalist'); assert(#made==1); passes(5,'vitalist'); assert(#made==1 and reads()==GAME)
keep(WHOLE); s.tick('vitalist'); assert(#made==2 and reads()==GAME)
assert(writes==0); s.tick('vitalist'); assert(reads()==OURS and writes==1,reads())
assert(#logs==1 and logs[1]=='looks: vital_strike has its shows',logs[1])
wrote={}; passes(20,'vitalist'); assert(#wrote==0 and #made==2)
local glow,move=made[1],made[2]
local k=move.keys.SBShowAnimKey_0
assert(move.path=='/Game/Art/Show/'..Shows.MOVE..'.SBOvital_strike' and k.AnimResourcePath==CLIP)
assert(k.bAbsoluteResourcePath==true and k.bUseCharacterCustomAnim==false and k.PlayStartTime==0 and k.PlayEndTime==1
    and k.Duration==1 and k.PlayRate==1 and move.EndTime==1 and move.bUseStep==false)
local d,p=glow.keys.SBShowDecalKey_0,glow.keys.SBShowParticleKey_2
assert(glow.path=='/Game/Art/Show/'..Shows.GLOW..'.SBOvital_strike_glow' and d.LifeTime==0.35 and d.Duration==0.35)
assert(d.StartTime==0 and d.DecalMaterial==paths['/Game/green'] and p.bEnable==true and glow.EndTime==0.35)
assert(glow.keys.SBShowSoundKey_1.bEnable==false and glow.keys.SBShowVibrationKey_1.bEnable==false)
-- The shows of the game are as they were
assert(MOVE.keys.SBShowAnimKey_0.AnimResourcePath.text=='old' and MOVE.EndTime==1.7 and MOVE.bUseStep==true)
assert(GLOW.keys.SBShowDecalKey_0.LifeTime==0.5 and GLOW.keys.SBShowSoundKey_1.bEnable==true)

-- Stop puts the shows of the game back once. After sbo on they are written again, without a new show
s.stop(); assert(reads()==GAME); wrote={}; for _=1,9 do s.stop() end; assert(#wrote==0)
passes(3,'vitalist'); assert(reads()==OURS and #made==2 and writes==2)
-- Another class leaves them. They count for the Vitalist alone
passes(3,'tachyon'); assert(reads()==OURS)
-- A Lua reload finds both shows. One that stops at once still puts back what the former load wrote
new(); passes(3,'vitalist'); assert(#made==2 and reads()==OURS)
new(); s.stop(); assert(reads()==GAME); passes(3,'vitalist'); assert(reads()==OURS)
-- The keep holds a template again after a map change: nothing new
keep(MOVE.path); passes(9,'vitalist'); s.stop(); passes(3,'vitalist'); assert(#made==2 and reads()==OURS)
-- UE4SS whose StaticFindObject lacks the form with an outer
local find=StaticFindObject
function StaticFindObject(a,...) if type(a)~='string' then error('no such form') end return find(a) end
new(); passes(3,'vitalist'); assert(#made==2 and reads()==OURS and #logs==1,logs[1])
StaticFindObject=find

-- Stop while a row does not take it: tried again, said once
refuse.Duration=true; new(); for _=1,5 do s.stop() end
assert(#logs==1 and logs[1]:find('looks: the rows of vital_strike not put back: SBOClass_VitalCast: ',1,true),logs[1])
assert(cast.ShowPath.text:find('StrongAttack10',1,true) and ('%g'):format(cast.Duration)=='0.2','the others all the same')
refuse.Duration=nil; s.stop(); assert(reads()==GAME)
-- Not while our rows are not in
passes(3,'vitalist'); ready=false; s.stop(); assert(reads()==OURS); ready=true; s.stop(); assert(reads()==GAME)

-- What fails leaves the shows of the game, is said once and is not tried again
local function forget() for _,m in ipairs(made) do paths[m.path]=nil end made={} end
local function fails(words,set)
    forget(); ship(); new(); set(true)
    passes(9,'vitalist')
    assert(#logs==1 and logs[1]:find(words,1,true),tostring(logs[1])); assert(reads()==GAME,reads())
    set(nil); passes(9,'vitalist'); assert(reads()==GAME and #logs==1)
end
fails('vital_strike not built, the show of the game stays',function(on) shared=on end)
fails('no SBShowAnimKey_0 of its own',function(on) keyless=on end)
fails('the rows of vital_strike not written, the shows of the game stay: SBOClass_VitalCast: ',
    function(on) refuse.ShowPath=on end)
fails('not written',function(on) refuse.moves=on end)
fails('not written',function(on) refuse.ActiveShowPath=on end)
-- A list longer than the one in the row is never written past its end
forget(); ship(); new(); cast.SelfMoveAliasArray=array()
passes(9,'vitalist'); s.stop()
assert(logs[1]:find('SelfMoveAliasArray has room for 0',1,true) and cast.ShowPath.text:find('StrongAttack10',1,true))

-- The other classes, with rows as a later skill gives them: the glow in the class's colour at its time, one with a
-- material of its own, a second clip, a start and a rate
local L=List.LOOKS
for _,path in ipairs(require('fight.classes.classes').SHOWS) do if not kept[path] then keep(path) end end
local function glows(class,id,want)
    forget(); ship(); new()
    L[id].rows={SBOClass_VitalHeal={show='glow',fields={ActiveShowPath={'a/b'}}}}
    passes(9,class)
    local out={}
    for _,m in ipairs(made) do
        local key=m.keys.SBShowDecalKey_0
        if key then
            local sparks=m.keys.SBShowParticleKey_2
            out[#out+1]=('%s %s at %g for %g, ends %g'):format(m.path:match('[^.]+$'),
                key.DecalMaterial.path:match('[^.]+$'),key.StartTime,key.LifeTime,m.EndTime)
            assert(sparks.bEnable==false and key.Duration==key.LifeTime)
        end
    end
    assert(#out==1 and out[1]==want and heal.ActiveShowPath.text==Shows.GLOW..'.SBO'..id..'_glow',out[1])
    L[id].rows=nil
end
-- A blast that waits for its blow, at once again after stop
forget(); ship(); new()
L.shockwave.rows={SBOClass_VitalHeal={show='glow',fields={StartDelayTime={0,0.38}}}}
passes(9,'descender'); assert(('%g'):format(heal.StartDelayTime)=='0.38',heal.StartDelayTime)
s.stop(); assert(heal.StartDelayTime==0); L.shockwave.rows=nil
glows('exoguard','brace','SBObrace_glow MI_A_ObjDecal_MassiveAtk_1 at 0.2 for 0.5, ends 0.7')
glows('tachyon','surge','SBOsurge_glow MI_A_ObjDecal_TachyModeSkill at 0.3 for 0.35, ends 0.65')
glows('tachyon','afterimage','SBOafterimage_glow MI_A_ObjDecal_ParryMode at 0.15 for 0.35, ends 0.5')
glows('descender','frenzy','SBOfrenzy_glow MI_A_ObjDecal_RimLight_01_3 at 0.2 for 0.35, ends 0.55')
forget(); ship(); new()
L.frenzy.after.start,L.frenzy.after.rate=0.5,2
L.frenzy.rows={SBOClass_VitalCast={show='after',fields={ShowPath={'a/b'}}}}
passes(9,'descender')
assert(#made==3 and cast.ShowPath.text==Shows.MOVE..'.SBOfrenzy_after')
k=paths['/Game/Art/Show/'..cast.ShowPath.text].keys.SBShowAnimKey_0
assert(k.AnimResourcePath:find('StanceBurst_E$') and k.PlayStartTime==0.5 and k.PlayEndTime==1.5 and k.PlayRate==2
    and k.Duration==0.5)
print('looks shows_test ok')
