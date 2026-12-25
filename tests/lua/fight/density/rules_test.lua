-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/density/rules.lua: what each row is, the draw per tier, the places around an anchor, the refused places and
-- the keys.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local R=require('fight.density.rules')
local function row(t)
    local r={spawn_type=0,save_type=0,keep=false,events=0,achievements=0,tag=false,effects={},alias='WLA_M_Mutant_01',
        chr=45010001,type=3,rank='Normal'}
    for k,v in pairs(t or {}) do r[k]=v end
    return r
end
assert(R.kind(row())=='anchor','A plain EnterZone Monster row is an anchor')
assert(R.kind(row({save_type=2}))=='anchor','SaveType ResetZone is an anchor')
assert(R.kind(row({effects={'LV_MetaAction'}}))=='anchor','LV_MetaAction alone is an anchor')
assert(R.kind(row({achievements=1}))=='anchor','A row of a state of the story: made only beside a living one')
for what,t in pairs({questevent={spawn_type=2},keep={keep=true},events={events=1},tag={tag=true},npc={type=2},
    none={type=0},both={spawn_type=1,events=1}}) do
    assert(R.kind(row(t))=='scripted',what..' is scripted')
end
assert(R.kind(row({type=4}))=='boss' and R.kind(row({rank='Boss'}))=='boss','A BossMonster or a Boss rank is a boss')
for what,t in pairs({zoneevent={spawn_type=1},save={save_type=1},transform={save_type=3},
    effect={effects={'LV_MetaAction','BlockAI_Infinite'}},animal={rank='Animal'},elite={rank='Elite'},
    turret={alias='WLB_M_DroidTurret_01'},
    ground={alias='M_LurkerAUnderGround'},nochr={chr=false},zero={chr=0},noalias={alias=false}}) do
    assert(R.kind(row(t))=='plain',what..' is plain')
end
assert(R.kind(nil)=='scripted' and R.kind({unread=true})=='scripted','An unread row keeps extras 50 m away')
assert(R.stronger('anchor','scripted')=='scripted' and R.stronger('boss','plain')=='boss'
    and R.stronger('anchor','plain')=='anchor','The stronger kind of two rows on one point')

-- The draw: none on Dawn, a higher tier keeps the lower tier's anchors, about the share in a thousand.
local picked={0,0,0,0,0,0}
for id=1,20000 do
    assert(not R.picked(id,1),'Dawn draws none')
    for t=2,6 do
        if R.picked(id,t) then
            picked[t]=picked[t]+1
            if t<6 then assert(R.picked(id,t+1),'tier '..(t+1)..' keeps tier '..t..'\'s anchor '..id) end
        end
    end
end
for t=2,6 do
    local share=picked[t]/20
    assert(math.abs(share-R.SHARE[t])<R.SHARE[t]*0.15+5,'tier '..t..': '..share..' in a thousand')
end
assert(R.hash(1234,1)==R.hash(1234,1) and R.hash(1234,1)~=R.hash(1234,2),'The hash is fixed and salted')

-- Eight places 25 to 40 m from the point, an eighth of a turn apart.
local P={X=1000,Y=-500,Z=300}
local first=R.place(P,777,0)
assert(R.PLACES==8)
for k=0,R.PLACES-1 do
    local q=R.place(P,777,k)
    local d=R.ground(q,P)
    assert(d>=R.RING_MIN-0.01 and d<=R.RING_MAX+0.01 and q.Z==P.Z,'place '..k..' at '..d)
    local turn=(math.deg(math.atan(q.Y-P.Y,q.X-P.X))-math.deg(math.atan(first.Y-P.Y,first.X-P.X))-45*k)%360
    assert(turn<0.01 or turn>359.99,'place '..k..' turns '..turn)
end
assert(R.eve_band({X=0,Y=0,Z=0},{X=6000,Y=0,Z=900}) and R.eve_band({X=0,Y=0,Z=0},{X=0,Y=11000,Z=0}))
assert(not R.eve_band({X=0,Y=0,Z=0},{X=5999,Y=0,Z=0}) and not R.eve_band({X=0,Y=0,Z=0},{X=11001,Y=0,Z=0}))

-- Refused places (far from every raid spot): too high, near another row's point by its kind, near a raid spot or
-- another extra. The anchor's own point never refuses.
local anchor={name='a',at={X=200000,Y=0,Z=0},kind='anchor'}
local at={X=203000,Y=0,Z=0}
local function pt(kind,x) return {name=kind,at={X=203000+x,Y=0,Z=0},kind=kind} end
assert(R.refused(at,anchor,{anchor},{})==nil,'Free')
assert(R.refused({X=203000,Y=0,Z=301},anchor,{anchor},{})=='height')
assert(R.refused({X=203000,Y=0,Z=-300},anchor,{},{})==nil)
assert(R.refused(at,anchor,{anchor,pt('plain',1999)},{})=='plain')
assert(R.refused(at,anchor,{pt('plain',2000)},{})==nil)
assert(R.refused(at,anchor,{pt('anchor',1999)},{})=='anchor','Another anchor point 20 m around')
assert(R.refused(at,anchor,{pt('scripted',4999)},{})=='scripted')
assert(R.refused(at,anchor,{pt('scripted',5000)},{})==nil)
assert(R.refused(at,anchor,{pt('boss',9999)},{})=='boss' and R.refused(at,anchor,{pt('boss',10000)},{})==nil)
local W3={X=2889+9999,Y=-5080,Z=2246} -- 99.99 m from raid spot W3.
assert(R.refused(W3,{at=W3},{},{})=='raid','A raid spot 100 m around')
assert(R.refused(at,anchor,{},{x={X=203000,Y=1999,Z=0}})=='extra')
assert(R.refused(at,anchor,{},{x={X=203000,Y=2000,Z=0}})==nil)

-- Keys: stage 4b's range with slot 4, never a summon's.
local key,index=R.key(1)
assert(key==0xE0000104 and index==4,string.format('0x%08X',key))
assert(select(1,R.key(R.MAX_N))==0xEFFFFE04 and R.MAX_N<0x100000-1,'The last key stays under 0xF0000000')
assert(not pcall(R.key,0) and not pcall(R.key,R.MAX_N+1),'n out of range')
for _,s in ipairs({0,1,0xEFFF,0xF000,1797296723}) do
    local n=R.first(s)
    assert(n>=1 and n+4096<=R.MAX_N,'first n '..n)
end
-- A group: 30 % more of the anchors for each player past the first, on Dawn too, the lower group's anchors kept, the
-- caps up to 8 near EVE and 24 a zone reset (MotherSphere's table of 25 December 2026).
for n,want in ipairs({{0,0,0},{300,2,6},{600,3,12},{900,4,18}}) do
    local share,near,total=R.limits(1,n)
    assert(share==want[1] and near==want[2] and total==want[3],n..' players on Dawn: '..share..' '..near..' '..total)
end
for t=1,6 do
    for n=2,4 do
        local share,near,total=R.limits(t,n)
        assert(share==math.min(R.SHARE[t]+300*(n-1),1000) and near<=8 and total<=24)
        local was,near_was=R.limits(t,n-1)
        assert(share>=was and (n==2 or near>=near_was),'a larger group never meets fewer')
    end
    assert(select(2,R.limits(t,1))==R.NEAR[t] and select(3,R.limits(t,1))==R.TOTAL[t],'alone as before')
end
for id=1,2000 do assert(not R.picked(id,3,2) or R.picked(id,3,3),'the same anchors and more') end
print('fight.density rules_test ok')
