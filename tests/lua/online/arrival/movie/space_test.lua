-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/space.lua with a fake engine: Earth and the stars made hidden, one a pass, shown together, gone
-- with clear(); a late asset, a missing one, a map change, an error. Then main.lua's wiring: the assets are asked for at
-- the start of the game and the first passes remove what an earlier Lua load left.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Space=require('online.arrival.movie.space')
function FName(s) return s end
local f
local function fake()
    f={made={},logs={},mem={},eve={GetWorld=function() return 'world' end}}
    f.space=Space.new({log=function(m) f.logs[#f.logs+1]=m end,player={her=function() return f.eve end},
        unreal={valid=function(x) return x end},
        load=function(path) -- As load.lua: false while it loads, nil when it does not come.
            if f.missing==path then return nil end
            if f.mem[path] then return path end
            f.mem[path]=true
            return false
        end,
        actors={same=function(a,path) return not a.gone and a.path==path and a or nil end,
            spawn=function(world,at,_,look)
                assert(world=='world' and look.static and at==Space.AT)
                local a={path='A'..#f.made+1}
                local d={actor=a,path=a.path,look=look.path,slots={},numbers={},shadow=true,shown=true}
                local function own() assert(not a.gone) end
                d.mesh={SetVisibility=function(_,on,all) own() assert(all==false) d.shown=on end,
                    SetRelativeScale3D=function(_,s) assert(s.X==s.Y and s.Y==s.Z) d.scale=s.X end,
                    SetCastShadow=function(_,on) d.shadow=on end,GetNumMaterials=function() return 2 end,
                    SetMaterial=function(_,slot,m) d.slots[slot]=m end,
                    CreateDynamicMaterialInstance=function(_,slot,m)
                        if f.fails then error('no instance',0) end
                        assert(slot==0)
                        return {of=m,SetScalarParameterValue=function(_,n,v) d.numbers[n]=v end}
                    end}
                f.made[#f.made+1]=d
                return d
            end,
            remove=function(d) d.actor.gone=true end},
        store={load=function() return f.stored end,save=function(p) f.stored=p end,clear=function() f.stored=nil end}})
end
local function ticks(n) for _=1,n do f.space.tick() end end
fake(); ticks(3); assert(next(f.mem)==nil and not f.space.is_on() and not f.space.ready(),'nothing before it is asked')
f.space.prepare(); ticks(1); assert(f.space.is_on() and #f.made==0,'they load')
ticks(1); assert(#f.made==1 and not f.space.ready() and f.stored=='+A1'); ticks(1); assert(#f.made==1,'the stars load')
ticks(1); assert(f.space.ready() and f.stored=='+A1 ~A2'); ticks(5); assert(#f.made==2)
local earth,stars=f.made[1],f.made[2]
assert(earth.look==Space.MARKS['+'] and earth.look:find('SM_PlanetUVSphere_LOW.SM_PlanetUVSphere_LOW',1,true))
assert(earth.scale==10000 and earth.numbers.Sea_Level==0.5 and earth.numbers.Texture_Tiles==4 and earth.shadow)
assert(earth.slots[0]==earth.slots[1] and earth.slots[0].of:find('M_PlanetTerran.M_PlanetTerran',1,true),'one for both')
assert(stars.look==Space.MARKS['~'] and stars.scale==500 and not stars.shadow and stars.slots[1]:find('001_A_MI',1,true))
assert(not earth.shown and not stars.shown,'hidden until show()'); f.space.show(); assert(earth.shown and stars.shown)
f.space.clear(); assert(earth.actor.gone and stars.actor.gone and f.stored==nil and not f.space.is_on())
ticks(3); assert(#f.made==2)
f.space.prepare(); ticks(2); assert(f.space.ready() and not f.made[3].shown,'made anew, hidden again')
-- shown before they are there (sbo arrival shot): each shows as it is made
fake(); f.space.prepare(); f.space.show(); ticks(4); assert(f.made[1].shown and f.made[2].shown)
-- a missing asset is said once and asked for again
fake(); f.missing=Space.PARTS[2].material; f.space.prepare(); ticks(9)
assert(#f.made==1 and not f.space.ready() and #f.logs==1 and f.logs[1]:find('001_A_MI is late or missing',1,true))
f.missing=nil; ticks(2); assert(f.space.ready())
-- EVE not there: later. Its map went: no call on them, all forgotten. An error: said once, nothing stays
fake(); f.eve=nil; f.space.prepare(); ticks(4); assert(#f.made==0 and f.space.is_on())
fake(); f.space.prepare(); ticks(4); f.made[1].actor.gone,f.made[2].actor.gone=true,true; f.space.show(); ticks(1)
assert(not f.space.is_on() and f.stored==nil and #f.logs==0)
fake(); f.fails=true; f.space.prepare(); ticks(2)
assert(#f.made==1 and f.made[1].actor.gone and f.logs[1]=='space: no instance' and not f.space.is_on())

-- main.lua's wiring
dofile('tests/lua/main/fixture.lua')
local files={['sbo-arrival-space.txt']='+L.M:P.Earth ~L.M:P.Stars'}
local store=fake_link.store
fake_link.store=function(name)
    if not name:find('^sbo%-arrival') then return store(name) end
    return {load=function() return files[name] end,save=function() end,clear=function() files[name]=nil end}
end
local actors,player=require('core.actors'),require('core.player')
local real_sweep,real_her,olds=actors.sweep,player.her,{}
actors.sweep=function(path,mesh) olds[#olds+1]=path..' '..tostring(mesh) end
player.her=function() return {} end
load_main(true)
for _=1,6 do loops[2].f() end
actors.sweep,player.her=real_sweep,real_her
local all=table.concat(olds,'|')
assert(all:find('L.M:P.Earth '..Space.MARKS['+'],1,true) and all:find('L.M:P.Stars '..Space.MARKS['~'],1,true),all)
assert(files['sbo-arrival-space.txt']==nil)
local Keep=require('core.keep')
assert(#Space.paths()==4)
for _,p in ipairs(Space.paths()) do assert(Keep.path_ok(p) and Keep.wanted(p),p..' is asked for at the start') end
print('arrival_space_test ok')
