-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/probe.lua and commands.lua: sbo adam probe logs each Adam actor with its place, distances, bHidden and
-- its skeletal mesh components; a read that raises logs nil and the probe goes on; no actor logs that none is there.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Probe=require('story.adam.probe')
local Commands=require('story.adam.commands')
local function each(a,f) for i,v in ipairs(a or {}) do f(i,v) end end
local function named(n) return {GetFullName=function() return n end} end
local mesh={GetFullName=function() return 'SBSkeletalMeshComponent CharacterMesh0' end,
    GetClass=function() return 'SkeletalMeshComponent' end,SkeletalMesh=named('SkeletalMesh CH_NPC_Adam_01_Body'),
    AnimClass=named('AnimBlueprintGeneratedClass ABP_Adam_C'),AnimationMode=0,AttachSocketName='None',
    IsVisible=function() return true end,bHiddenInGame=false}
local hair=setmetatable({GetFullName=function() return 'SBSkeletalMeshComponent Hair' end},
    {__index=function(_,k) if k=='SkeletalMesh' then error('stale') end end})
local adam={GetFullName=function() return 'CH_NPC_Adam_01_Blueprint_C E04.Adam' end,
    K2_GetActorLocation=function() return {X=100,Y=0,Z=0} end,bHidden=true,Mesh=mesh,
    K2_GetComponentsByClass=function(_,cls) assert(cls=='SkeletalMeshComponent'); return {mesh,hair} end}
local lines={}
local o={find_all=function(n) assert(n=='CH_NPC_Adam_01_Blueprint_C'); return {adam} end,each=each,
    text=function(x) return x end,her=function() return {K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end} end,
    spot=function() return {X=100,Y=300,Z=0} end,log=function(l) lines[#lines+1]=l end}
assert(Probe.run(o)==1,'one actor logged')
local all=table.concat(lines,'\n')
assert(all:find('EVE at 0,0,0, talk spot at 100,300,0',1,true),'EVE and the spot')
assert(all:find('actor 1 CH_NPC_Adam_01_Blueprint_C E04.Adam at 100,0,0, 1.0 m from EVE, 3.0 m from the spot, bHidden=true',
    1,true),'the actor, its distances and bHidden')
assert(all:find('mesh=SkeletalMesh CH_NPC_Adam_01_Body anim=AnimBlueprintGeneratedClass ABP_Adam_C mode=0',1,true),
    'the body component')
assert(all:find('component SBSkeletalMeshComponent Hair mesh=none',1,true),'a read that raises logs none and goes on')
lines={}
o.find_all=function() return nil end
assert(Probe.run(o)==0 and lines[2]=='probe: no CH_NPC_Adam_01_Blueprint_C on this map','no actor on this map')
local c=Commands.new({probe=function() return 2 end})
local ok,said=c.adam('probe')
assert(ok and said=='adam probe: 2 actor(s) logged','sbo adam probe')
c=Commands.new({here=function() return 'Spot.AT={X=1,Y=2,Z=3}' end})
ok,said=c.adam('here')
assert(ok and said=='adam here: Spot.AT={X=1,Y=2,Z=3}','here says the line')
c=Commands.new({here=function() return nil,'no EVE' end})
ok,said=c.adam('here')
assert(not ok and said=='no EVE','here without EVE')
c=Commands.new({pod=function() return 'Stand.POD.X,Y,Z,yaw=1,2,3,4' end})
ok,said=c.adam('pod')
assert(ok and said=='adam pod: Stand.POD.X,Y,Z,yaw=1,2,3,4','pod says the numbers')
local shown={}
c=Commands.new({results=function(i) shown[#shown+1]=i return i~=4,i==4 and 'busy' or nil end})
ok,said=c.adam('results','13')
assert(ok and shown[1]==13 and said=='adam results: mission 13, made-up values','the results page of mission 13')
assert(c.adam('results') and shown[2]==2,'mission 2 unless given')
ok,said=c.adam('results','4')
assert(not ok and said=='adam results: busy','the page did not open')
for _,bad in ipairs({'0','16','2.5','x'}) do
    ok,said=c.adam('results',bad)
    assert(not ok and said==Commands.USE and #shown==3,'no mission '..bad)
end
ok,said=c.adam('x')
assert(not ok and said==Commands.USE,'another word shows the use')
print('probe_test ok')
