-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/trainer/ground/ground.lua with a fake game: nothing without Aria's body, the root first, one prop a
-- pass, a late or failed prop said once and tried again while the rest stands, all gone with her body, made again at her
-- new place, the sweep of the last Lua load's; the places beside her; the textures of the foe's slots.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Ground=require('fight.classes.trainer.ground.ground')
local N=#Ground.PROPS
local f
local function fake()
    f={logs={},made={},shows={},alive=0,at={X=0,Y=0,Z=90,yaw=0}}
    f.ground=Ground.new({at=function() return f.at end,talking=function() return f.talking end,log=function(m) f.logs[#f.logs+1]=m end,
        store={load=function() return f.kept end,save=function(p) f.kept=p end},
        game={load=function(x)
                if f.slow then return false end
                if f.missing and x.path:find(f.missing,1,true) then return nil end
                return {x.path}
            end,
            start=function(at,p,got)
                assert(at==f.at and got.mesh)
                f.made={p.key}; f.alive=f.alive+1
                return {path='Actor '..f.alive}
            end,
            add=function(d,p,got)
                assert(d.path and got[p.parts[1].key])
                if f.raise==p.key then error('no look',0) end
                f.made[#f.made+1]=p.key
                if p.key=='foe' then d.foe,d.shown=true,true end
            end,
            show=function(d,on) if f.no_show then error('gone',0) end f.shows[#f.shows+1]=on end,
            same=function() return not f.travelled end,remove=function() f.alive=f.alive-1 end,
            sweep=function(path,mesh) f.swept=path..' '..mesh end}})
end
local function passes(n) for _=1,n do f.ground.tick() end end

-- no body of hers: nothing
fake(); f.at=nil; passes(5); assert(f.alive==0 and f.ground.status()=='training ground: away')
-- one prop a pass, the root first, then no more work
fake(); passes(1); assert(#f.made==1 and f.made[1]==Ground.PROPS[1].key and f.kept=='Actor 1')
passes(N-1); assert(#f.made==N and f.ground.status()=='training ground: here' and #f.logs==1)
passes(20); assert(#f.made==N and f.alive==1)
-- her talk: the hologram is out of sight while it is open, asked once each way, also when it comes in during one
f.talking=true; passes(3); assert(#f.shows==1 and f.shows[1]==false)
f.talking=nil; passes(3); assert(#f.shows==2 and f.shows[2]==true)
fake(); f.talking=true; passes(N+2); assert(#f.shows==1 and f.shows[1]==false)
f.talking=nil; f.no_show=true; passes(5); assert(#f.logs==2 and f.logs[2]=='aria: her hologram: gone')
fake(); passes(N)
-- gone with her body, back with it
local at=f.at
f.at=nil; passes(1); assert(f.alive==0 and f.kept=='')
f.at=at; passes(N); assert(f.alive==1 and #f.made==N)
-- her new place (sbo class trainer here), and a map loaded again
f.at={X=5,Y=5,Z=90,yaw=10}; passes(N); assert(f.alive==1 and #f.made==N)
f.travelled=true; passes(1); f.travelled=nil; assert(f.alive==1 and #f.made==1)
-- parts that load: nothing stands, nothing is said
fake(); f.slow=true; passes(30); assert(f.alive==0 and #f.logs==0)
f.slow=nil; passes(N); assert(#f.made==N)
-- a prop that is missing: said once, the rest stands, asked for again after SOON, then RETRY
fake(); f.missing='CH_M_NA_17.'; passes(N+100)
assert(#f.made==N-1 and #f.logs==1 and f.logs[1]:find('no foe: CH_M_NA_17 is not loaded yet or missing',1,true),f.logs[1])
assert(f.ground.status()=='training ground: 1 props to come')
f.missing=nil; passes(Ground.RETRY+2); assert(#f.made==N,'the late prop came')
-- a prop that raises: the same
fake(); f.raise='foe'; passes(N+100); assert(#f.made==N-1 and #f.logs==1 and f.logs[1]=='aria: no foe: no look')
f.raise=nil; passes(Ground.RETRY+2); assert(#f.made==N)
-- no root, no props
fake(); f.missing='023_A'; passes(N+3); assert(f.alive==0 and #f.logs==1)
-- what the last Lua load left goes once
fake(); f.kept='Actor old'; f.at=nil; passes(2)
assert(f.swept=='Actor old '..Ground.PROPS[1].parts[1].path)
-- places: ahead and right of the way she faces (the engine's axes: yaw 90 looks along +Y, its right is -X)
local p,yaw=Ground.world({X=100,Y=200,yaw=0},50,{ahead=10,right=20,up=5,turn=30})
assert(math.abs(p.X-110)<1e-6 and math.abs(p.Y-220)<1e-6 and p.Z==55 and yaw==30)
p,yaw=Ground.world({X=100,Y=200,yaw=90},50,{ahead=10,right=20,up=0,turn=-15})
assert(math.abs(p.X-80)<1e-6 and math.abs(p.Y-210)<1e-6 and yaw==75)
-- every prop has its key, parts and place, no key twice; the foe stands on the plate
local seen,by={},{}
for _,x in ipairs(Ground.PROPS) do
    assert(not seen[x.key] and x.parts[1] and x.ahead and x.right and x.up and x.turn,x.key)
    seen[x.key],by[x.key]=true,x
    for _,q in ipairs(x.parts) do assert(q.path:match('^/Game/.+/([^/.]+)%.([^/.]+)$'),q.path) end
end
assert(by.foe.ahead==by.plate.ahead and by.foe.right==by.plate.right and by.foe.up>0)
-- the bench: her work place is behind her and to one side, never on her; what blocks EVE stands on the floor
local blocks=0
for _,x in ipairs(Ground.PROPS) do
    assert(math.sqrt(x.ahead^2+x.right^2)>90,x.key..' stands on her')
    if x.solid then blocks=blocks+1; assert(x.up<10,x.key) end
end
assert(blocks==3 and by.bench==Ground.PROPS[1] and by.bench.solid and by['sword 1'].pitch==88 and by['sword 1'].parts[1].key=='sword')
assert(not by['sword 1'].parts[1].asset,'a skinned mesh waits for its Skeleton')
-- the foe's slots, whatever case the engine gives the name in; another mod's material has none
local t=Ground.textures('MI_M_NA_17_Body')
assert(t.BaseColor=='/Game/Art/Character/Monster/CH_M_NA_17/Textures/CH_M_NA_17_Body_A.CH_M_NA_17_Body_A')
assert(t.AORM:find('_Body_ORM',1,true) and t.Normal:find('_Body_N',1,true) and Ground.textures('MI_M_NA_17_body'))
assert(Ground.textures('MI_M_NA_17_Tantacle') and Ground.textures('MI_M_NA_17_Hammer') and not Ground.textures('MI_X'))
print('classes trainer ground_test ok')
