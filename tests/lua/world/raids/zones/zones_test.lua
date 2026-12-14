-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/zones/: the bosses, the zones, the draw and the pay of the open-world raid zones.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Bodies=require('world.raids.zones.bodies')
local List=require('world.raids.zones.list')
local Draw=require('world.raids.zones.draw')
local Z=require('world.raids.zones.rules')

-- 22 bosses, each with a title at every raid tier in every ui/text/ language (D10) and integer CharacterTable IDs
assert(#Bodies.LIST==22)
local T=require('ui.text')
local CULTURES=require('ui.text.culture').CULTURES
local languages=0
for culture,words in pairs(T) do
    if type(words)=='table' and CULTURES[culture] and next(words) then
        languages=languages+1
        local n=0
        for key in pairs(words.raid_bosses) do n=n+1; assert(Bodies.of(key),culture..': no body '..key) end
        assert(n==22,culture..': '..n..' title sets')
        for _,b in ipairs(Bodies.LIST) do
            for t=1,6 do
                local name=Bodies.name(b.key,t,words)
                assert(type(name)=='string' and #name>0,culture..' '..b.key..' '..t)
            end
            assert(Bodies.name(b.key,7,words)==nil)
        end
    end
end
assert(languages==22,languages..' languages')
assert(Bodies.name('mann',6,T.fr)=='Mann Dernier garde' and Bodies.name('tachy',1,T.ja)=='翠玉の怒りTachy')
local homes={}
for _,b in ipairs(Bodies.LIST) do
    assert(#b.rows>=1 and #b.rows<=2,b.key)
    for _,r in ipairs(b.rows) do assert(type(r[1])=='string' and math.type(r[2])=='integer',b.key) end
    -- The spawned row gets SB's boss bar only with ActorType 4: RL_B_DblGrubDash_001 (985040113) has 3.
    assert(b.rows[1][2]~=985040113,b.key..': the first row has no boss bar')
    if b.home then homes[b.home]=(homes[b.home] or 0)+1 end
end
for t=1,6 do assert(homes[t],'no boss at home on tier '..t) end
assert(Bodies.of('scarlet').home==nil and Bodies.of('providence').home==6 and Bodies.of('mann').home==6)
-- native/src/world/raids/raid.h's kTachy: her dead body goes down, then under the warp
assert(Bodies.of('tachy').rows[1][2]==985040110)
assert(Bodies.name('mann',6)=='Last Guard Mann' and Bodies.name('belial',1)=='Thornblade Belial')
assert(Bodies.name('nope',1)==nil and Bodies.name('raven',7)==nil)

-- each row's blueprint class, as raid.h's parse_warm takes it: object paths of core/keep.lua's kind, 6 a body at most
-- and, with "raid warm ", inside the native part's 2048 bytes. A pair of one row names its class once.
local Keep=require('core.keep')
local classes={}
for _,b in ipairs(Bodies.LIST) do
    local n,line=0,Bodies.warm(b.key)
    for p in line:gmatch('%S+') do n=n+1; classes[p]=true; assert(Keep.path_ok(p) and #p<=192,p) end
    assert(n>=1 and n<=6 and #line<2000,b.key)
end
-- every body's load has the warp it arrives under, after its classes
local warp=' '..table.concat(Bodies.WARP,' ')
assert(#Bodies.WARP==3)
for _,b in ipairs(Bodies.LIST) do assert(Bodies.warm(b.key):find(warp,1,true),b.key) end
assert(Bodies.warm('royal_guards')
    =='/Game/Art/Character/NPC/CH_NPC_Rael/Blueprints/CH_NPC_Rael_Blueprint.CH_NPC_Rael_Blueprint_C'..warp)
assert(select(2,Bodies.warm('corrupter_pack'):gsub('%S+',''))==5)
assert(classes['/Game/Art/Character/Monster/CH_M_NA_46/BluePrints/CH_M_NA_46_Var01_BluePrint.CH_M_NA_46_Var01_BluePrint_C'])
-- Tachy's load has the two shows of her death too, the paths of raid.h's kCoverAssets and kFallAssets
local cover={}
for p in Bodies.warm('tachy'):gmatch('%S+') do cover[#cover+1]=p end
assert(#cover==6 and cover[1]:match('CH_M_NA_21_Blueprint_C$'))
local f=assert(io.open('native/src/world/raids/raid.h','rb'))
local source=f:read('a')
f:close()
for i=2,6 do assert(source:find('"'..cover[i]..'"',1,true),cover[i]) end
-- a map load drops a dead body still to cover: raid_game.inc's raid_frame clears raid_fallen while it loads
f=assert(io.open('native/src/world/raids/raid_game.inc','rb'))
local game=f:read('a')
f:close()
local loading=game:match('void raid_frame%(%) {.-\n  if %(load%) {(.-)\n  }')
assert(loading and loading:find('for %(auto &%w+ : raid_fallen%)%s+%w+ = 0;'),'raid_fallen outlives a map load')
-- the next boss's spawn leaves it alone: it may come while Tachy still goes down, as after sbo raid try tachy
local spawning=game:match('case raids::Do::spawn: {(.-)\n  case raids::Do::watch')
assert(spawning and not spawning:find('raid_fallen',1,true),'a spawn drops the cover of the last dead body')
-- her body is hidden as a character, which SB undoes when it takes her from its pool again, not by its components,
-- whose hidden flags the pool keeps
assert(source:find('kHideCharacter = 0x142044220',1,true) and not source:find('0x14410e1a0',1,true))
assert(game:find('raids::kHideCharacter)(reinterpret_cast<void *>(ch), 1, 0)',1,true),'the hide is no character hide')

-- 12 zones, 6 per map, max tiers 1 to 6, a tier-6 zone only in the Great Desert
assert(#List.LIST==12 and #List.of_world('WasteLandA')==6 and #List.of_world('WasteLandB')==6)
for _,z in ipairs(List.LIST) do
    assert(z.max>=1 and z.max<=6)
    if z.max==6 then assert(z.world=='WasteLandB') end
end
-- the known zones are fixed at their max tier, three per map; the other six draw theirs
local known,fixed={W3=1,W1=3,W4=5,G4=3,G1=4,G2=5},0
for _,z in ipairs(List.LIST) do
    if z.fixed then fixed=fixed+1; assert(z.fixed==true and known[z.id]==z.max,z.id) end
end
assert(fixed==6,fixed..' fixed zones')
-- escalation closed: every zone as it is. Open: one god spot a map, fixed at 6, and no other zone rolls 6; the known
-- zones keep their tier
local gods={}
for _,z in ipairs(List.LIST) do
    assert(List.now(z,false)==z)
    local o=List.now(z,true)
    assert(o.id==z.id and o.world==z.world and o.at==z.at and o.yaw==z.yaw,z.id)
    if o.max==6 then assert(o.god and o.fixed and not gods[o.world],z.id) gods[o.world]=z.id
    else assert(o==z or z.id=='G6' and o.max==5 and not o.fixed,z.id) end
    if known[z.id] then assert(o==z,z.id) end
end
assert(gods.WasteLandA=='W6' and gods.WasteLandB=='G3')
assert(List.of('W6').max==4 and List.of('G3').max==6 and List.of('G6').max==6)
-- every spot is read in game; spots stand APART m from each other. EVE leaves one zone's leash before she enters
-- another's core
assert(Z.CORE+Z.LEASH<=Z.APART and Z.CORE<Z.LEASH)
for _,z in ipairs(List.LIST) do assert(z.at and #z.at==3,z.id) end
for i,a in ipairs(List.LIST) do for j,b in ipairs(List.LIST) do
    if i<j and a.at and b.at and a.world==b.world then assert(Z.metres(a.at,b.at)>=Z.APART,a.id..' '..b.id) end
end end

-- pay: 40 x tier first kill of the zone that day, 10 x tier after; no pay for a bad tier
assert(Z.reward(1,true)==40 and Z.reward(6,true)==240 and Z.reward(3,false)==30)
assert(Z.reward(0,true)==nil and Z.reward(7,false)==nil and Z.reward(2.5,true)==nil)
-- with escalation open: {own tier, boss tier, first, later}, the pay table; above EVE's tier at her own
for _,c in ipairs({{1,1,40,10},{2,2,80,20},{2,1,20,5},{3,3,120,30},{3,2,40,10},{3,1,8,2},{4,4,160,40},{4,3,60,15},
    {4,2,16,4},{4,1,8,2},{5,5,200,50},{5,4,80,20},{5,3,24,6},{5,1,8,2},{6,6,240,60},{6,5,100,25},{6,4,32,8},{6,1,8,2},
    {1,6,40,10},{2,5,80,20},{0,1,40,10},{0,6,40,10}}) do
    local own,boss=c[1],c[2]
    assert(Z.open_reward(boss,own,true,0)==c[3] and Z.open_reward(boss,own,false,0)==c[4],own..' '..boss)
end
-- the day's cap is 100 x her tier (tier 0 as 1): the last kill pays the rest, then 0
assert(Z.open_reward(2,2,true,119)==80 and Z.open_reward(2,2,true,150)==50 and Z.open_reward(2,2,true,200)==0)
assert(Z.open_reward(2,2,true,900)==0 and Z.open_reward(1,0,true,90)==10 and Z.open_reward(6,6,true,599)==1)
assert(Z.open_reward(0,3,true,0)==nil and Z.open_reward(7,7,true,0)==nil)
assert(Z.REST==900 and Z.CORE==90 and Z.LEASH==100)
assert(Z.WARM==160 and Z.CLOSE==60)
assert(math.abs(Z.metres({0,0,0},{3000,4000,999})-50)<1e-9)

-- tier weights
local function same(a,b) for k,v in pairs(a) do if math.abs(v-b[k])>1e-9 then return false end end return true end
assert(same(Draw.tiers(2),{[1]=60,[2]=40}))
assert(same(Draw.tiers(3),{[1]=25,[2]=35,[3]=40}))
assert(same(Draw.tiers(6),{[1]=6.25,[2]=6.25,[3]=6.25,[4]=6.25,[5]=35,[6]=40}))

-- the draw is the same for the same seed, and the seed changes per zone and per kill
local z6=List.of('G6')
local k1,t1=Draw.draw(z6,12345)
local k2,t2=Draw.draw(z6,12345)
assert(k1==k2 and t1==t2)
assert(Draw.seed(7,'G6',0)~=Draw.seed(7,'G3',0) and Draw.seed(7,'G6',0)~=Draw.seed(7,'G6',1))
for s=1,200 do local u=Draw.unit(s,1); assert(u>=0 and u<1) end
-- a fixed zone rolls no tier: each boss comes at the zone's max, and the body still changes with the seed
assert(same(Draw.tiers(5,true),{[5]=100}) and Draw.tiers(5,true)[4]==nil)
for _,z in ipairs(List.LIST) do
    local tiers,bodies,n={},{},0
    for s=1,400 do
        local k,t=Draw.draw(z,Draw.seed(99,z.id,s))
        tiers[t]=true
        if not bodies[k] then bodies[k]=true; n=n+1 end
    end
    assert(tiers[z.max] and n>3,z.id)
    local lower=next(tiers)~=z.max or next(tiers,z.max)~=nil
    assert(lower==not z.fixed,z.id)
end

-- over many seeds: the odds of revision 6
local function odds(z,n)
    local by,bt,top={},{},{}
    for s=1,n do
        local k,t=Draw.draw(z,Draw.seed(99,z.id,s))
        assert(t>=1 and t<=z.max and Bodies.of(k))
        by[k]=(by[k] or 0)+1
        bt[k..t]=(bt[k..t] or 0)+1
    end
    for k,c in pairs(by) do top[#top+1]={k,c} end
    table.sort(top,function(a,b) return a[2]>b[2] end)
    return by,bt,top
end
local N=200000
local _,_,top5=odds(List.of('G5'),N)
local by6,bt6,top6=odds(z6,N)
-- tier 5 and 6 zones do not share their two most likely bosses
local lead5={[top5[1][1]]=true,[top5[2][1]]=true}
assert(not lead5[top6[1][1]] and not lead5[top6[2][1]],top6[1][1]..' '..top6[2][1])
assert(lead5.raven or lead5.elder or lead5.unidentified)
assert((top6[1][1]=='providence' or top6[1][1]=='mann') and (top6[2][1]=='providence' or top6[2][1]=='mann'))
-- Providence and Mann about 11.3 % each in a tier-6 zone; Omega Scarlet rare, below 1.5 %
assert(math.abs(by6.providence/N-0.113)<0.01 and math.abs(by6.mann/N-0.113)<0.01)
assert((bt6.scarlet6 or 0)/N<0.015 and (bt6.scarlet6 or 0)>0)
-- every boss at every tier can be met in some zone; tier-1 Scarlet in the tier-1 zone
local seen={}
for _,z in ipairs(List.LIST) do
    for t,w in pairs(Draw.tiers(z.max,z.fixed)) do
        for _,e in ipairs(Draw.bodies(t)) do if w>0 and e[2]>0 then seen[e[1]..t]=true end end
    end
end
for _,b in ipairs(Bodies.LIST) do for t=1,6 do assert(seen[b.key..t],b.key..' tier '..t) end end
local _,bt2=odds(List.of('W3'),N)
assert((bt2.scarlet1 or 0)>0)

print('zones_test ok')
