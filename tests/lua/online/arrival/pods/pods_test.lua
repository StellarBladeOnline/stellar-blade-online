-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/pods/fall.lua and pods.lua with a fake engine. The path: over Earth, then out of the crack with the
-- pod's top back along the line, it ends stuck in its place, leaning, still after a moment. The way: everything is made hidden and one actor a pass
-- before the first pod moves, the flames start with their second and the hits at the landing, pods that are late join it, the own pod is open after it; a mesh or an effect
-- that does not load or comes late, a second fall, clear, a map change, a Lua reload in the middle and an error in
-- a frame.
-- Then through main.lua: sbo arrival pods, clear, the map change and sbo off.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Fall=require('online.arrival.pods.fall')
local Pods=require('online.arrival.pods.pods')
local function near(a,b,by) return math.abs(a-b)<=(by or 0.01) end

-- the path
assert(#Fall.PODS==4)
local function top(turn) -- The rotation's Z axis (the engine's FRotationMatrix).
    local P,Y,R=math.rad(turn.Pitch),math.rad(turn.Yaw),math.rad(turn.Roll)
    return {X=-(math.cos(R)*math.sin(P)*math.cos(Y)+math.sin(R)*math.sin(Y)),
        Y=math.cos(Y)*math.sin(R)-math.cos(R)*math.sin(P)*math.sin(Y),Z=math.cos(R)*math.cos(P)}
end
local function points(turn,side,up,why)
    local v,a,b=top(turn),math.rad(side),math.rad(up)
    assert(near(v.X,math.cos(b)*math.cos(a),1e-6) and near(v.Y,math.cos(b)*math.sin(a),1e-6)
        and near(v.Z,math.sin(b),1e-6),why)
end
local opens,last=0,0
for i,p in ipairs(Fall.PODS) do
    opens,last=opens+(p.opens and 1 or 0),math.max(last,p.hit)
    -- Down the line from the crack, its top back to it, at one speed, into the ground.
    for _,t in ipairs({Fall.START,54.9,p.hit-0.01}) do
        local at,turn,down=Fall.at(p,t)
        local d={X=at.X-p.at.X,Y=at.Y-p.at.Y,Z=at.Z-p.at.Z+Fall.SUNK}
        local far=math.sqrt(d.X^2+d.Y^2+d.Z^2)
        assert(near(far,11000*(p.hit-t),0.1) and near(math.deg(math.asin(d.Z/far)),Fall.PITCH)
            and near(math.deg(math.atan(d.Y,d.X)),Fall.YAW) and not down and turn.Yaw==p.spin,'pod '..i..' at '..t)
        points(turn,Fall.YAW,Fall.PITCH,'pod '..i..' top')
    end
    local e,up,stands=Fall.at(p,p.hit)
    assert(stands and e.X==p.at.X and e.Y==p.at.Y and e.Z==p.at.Z-Fall.SUNK and up.Yaw==p.spin)
    points(up,Fall.YAW,Fall.PITCH+2.5*math.sin(0),'pod '..i..' at its hit')
    e,up=Fall.stands(p); assert(e.Z==p.at.Z-Fall.SUNK and up.Yaw==p.yaw); points(up,p.lean[1],p.lean[2],'pod '..i..' leans')
    assert(p.lean[2]>60 and p.lean[2]<85)
    up=select(2,Fall.at(p,p.hit+1.5)); local v=select(2,Fall.stands(p))
    assert(near(math.deg(math.acos(math.min(1,top(up).X*top(v).X+top(up).Y*top(v).Y+top(up).Z*top(v).Z))),0,0.1),'still')
    assert(select(2,Fall.at(p,Fall.TURN-0.01)).Yaw==p.spin and select(2,Fall.at(p,Fall.TURN)).Yaw==p.yaw,
        'as filmed until the black, then as the standing pods')
    -- Before it over Earth: no jump but at a cut of the movie.
    local was=Fall.at(p,0)
    for t=0.01,Fall.START-0.02,0.01 do
        local at=Fall.at(p,t)
        local step=math.sqrt((at.X-was.X)^2+(at.Y-was.Y)^2+(at.Z-was.Z)^2)
        local cut=false
        for _,c in ipairs({4,32,35,41.06,47,51.06,52.06}) do cut=cut or t>c-0.005 and t<c+0.015 end
        local sky=t>=32 and t<47 -- Up on their line over Xion.
        assert(cut or step<100 and (at.Z>7100000)==not sky,'pod '..i..' at '..t)
        was=at
    end
    points(select(2,Fall.at(p,49)),60,22); points(select(2,Fall.at(p,53)),60,72,'it dives')
end
assert(opens==1 and near(Fall.TURN,56.98) and last==56.03 and Fall.PODS[1].hit==last and Fall.OVER==last+Fall.REST)
-- as filmed: the own pod at second 2 and 53, a frame's two frames of reference
local at=Fall.at(Fall.PODS[1],2); assert(near(at.X,6000000-920,0.1) and near(at.Y,-1593.49,0.1) and near(at.Z,7149420))
at=Fall.at(Fall.PODS[1],53.03); assert(near(at.X,6000000-350,0.1) and near(at.Z,7150000-1600-1358,0.1))
-- in the sky: up the line, nearer and larger from shot to shot, the own one the last, before the rock hides them
local size=1
for i,s in ipairs(Fall.SKY) do
    assert(s[1]==(i==1 and Fall.LIT+Fall.GROW or Fall.SKY[i-1][2]) and s[5]>size and Fall.size(s[1])==s[5]); size=s[5]
    local own,first=Fall.at(Fall.PODS[1],s[1]),Fall.at(Fall.PODS[4],s[1])
    assert(own.Z>first.Z and own.Z<504+40000*math.sin(math.rad(Fall.PITCH)))
    local line=Fall.line(s[3]); assert(near(own.X,line.X) and near(own.Y,line.Y) and near(own.Z,line.Z))
    assert(first.Z>3000,'over the city')
end
assert(Fall.SKY[#Fall.SKY][2]==47 and Fall.size(31.9)==1 and Fall.size(47)==1 and Fall.size(56)==1)
at=Fall.beside(0,0,0); assert(at.X==-18600 and at.Y==17725 and at.Z==504)

-- the fall
FName=function(s) return s end
local f
local function fake(loader) -- loader: in place of the load below.
    f={logs={},made={},craters={},t=100,mem={},eve={GetWorld=function() return 'world' end}}
    local function alive(a,path)
        for _,d in ipairs(f.made) do if d.actor==a and d.path==path and not d.gone then return a end end
    end
    local library={SpawnSystemAttached=function(_,system,mesh,socket,at,turn,rule,auto,active,pool,cull)
        assert(socket=='None' and rule==0 and auto==false and active==false and pool==0 and cull==false)
        if f.no_effect then return nil end
        local c={name=system.path:match('[^.]+$'),z=at.Z,pitch=turn.Pitch}
        c.Activate=function(_,reset) assert(reset==true); c.on,c.ran=true,true end
        c.Deactivate=function() c.on=false end
        c.SetForceSolo=function(_,on) assert(on==true and not c.ran); c.solo=true end
        mesh.fx[#mesh.fx+1]=c
        return c
    end}
    f.pods=Pods.new({now=function() return f.t end,log=function(m) f.logs[#f.logs+1]=m end,
        player={her=function() return f.eve end},
        unreal={valid=function(x) return x end,find=function(p)
            assert(p=='/Script/Niagara.Default__NiagaraFunctionLibrary',p)
            return library
        end},
        crater=function(d,i,hidden)
            assert(hidden==true)
            local c={i=i,n=0,d=d,builds=0}
            c.build=function() assert(not d.gone) c.builds=c.builds+1 return c.builds>=(f.digs or 1) end
            c.show=function(on) c.on=on c.n=c.n+1 end
            c.cool=function() c.cold=true end
            f.craters[#f.craters+1]=c
            return c
        end,
        load=loader or function(path)
            if path==f.missing then return nil end
            if f.mem[path] then return {path=path} end
            f.mem[path]=true
            return false
        end,
        actors={same=alive,
            spawn=function(world,at,turn,look)
                assert(world=='world' and look.static and turn.Pitch==turn.Pitch and turn.Roll==turn.Roll and at.Z==at.Z,'NaN')
                local d={actor={},path='Pod'..#f.made+1,look=look.path}
                d.mesh={fx={},shown=true,at=at,turn=turn,moves=0,
                    SetVisibility=function(m,on,all) assert(all==false); m.shown=on end,
                    SetWorldScale3D=function(m,s) assert(s.X==s.Y and s.Y==s.Z); m.size,m.sizes=s.X,(m.sizes or 0)+1 end,
                    K2_SetWorldLocationAndRotation=function(m,p,r,sweep,_,teleport)
                        assert(not d.gone and sweep==false and teleport==true)
                        if f.fails then error('no move',0) end
                        m.at,m.turn,m.moves=p,r,m.moves+1
                    end}
                f.made[#f.made+1]=d
                return d
            end,
            remove=function(d) d.gone=true end},
        store={load=function() return f.stored end,save=function(p) f.stored=p end,clear=function() f.stored=nil end}})
end
local function ticks(n) for _=1,n do f.pods.tick() end end
local function left() local n=0 for _,d in ipairs(f.made) do if not d.gone then n=n+1 end end return n end
local function go(t) f.t=f.began+t; f.pods.frame() end
local function start() f.pods.play(); ticks(7); f.began=f.t; assert(f.logs[#f.logs]=='pods: they fall') end
fake(); ticks(3); f.pods.frame()
assert(not f.pods.is_on() and not f.pods.over() and #f.made==0 and next(f.mem)==nil,'nothing is loaded before it is asked')
f.pods.play(); ticks(1); assert(f.pods.is_on() and #f.made==0,'they load')
ticks(1); assert(#f.made==1,'one actor a pass'); ticks(3); assert(#f.made==4 and not f.pods.ready())
f.pods.frame(); assert(#f.logs==0 and f.made[1].mesh.moves==0,'none falls before all are there')
ticks(1); f.began=f.t
assert(#f.made==5 and f.pods.ready() and f.logs[1]=='pods: they fall' and select(2,f.stored:gsub('Pod','Pod'))==5)
for _,d in ipairs(f.made) do assert(not d.mesh.shown,'hidden until it falls') end
local own,open,first=f.made[1].mesh,f.made[2].mesh,f.made[3].mesh
assert(f.made[1].look==Pods.CLOSED and f.made[2].look==Pods.OPEN and f.made[3].look==Pods.CLOSED and #open.fx==0)
local trail,hit=own.fx[1],own.fx[3]
assert(trail.name=='NS_A_Dropshuttle_Thruster_Far' and trail.z==526 and trail.pitch==90 and hit.name=='NS_A_PodCollision')
for k=3,5 do assert(own.fx[k].z==Fall.SUNK+Fall.GROUND,'on the ground, not on its foot') end
assert(#f.craters==4 and f.craters[1].d==f.made[1] and f.craters[2].i==2 and f.craters[2].n==0,'one a closed pod')
go(0.1); assert(first.shown and first.moves==1 and own.shown and trail.on and not hit.on and not open.shown,'they fall')
assert(own.at.Z>Fall.PODS[1].at.Z+15000)
go(2.4); assert(first.at.Z==Fall.PODS[2].at.Z-Fall.SUNK and first.fx[3].on and first.fx[5].on and not first.fx[1].on,'down: the hit, no trail')
assert(f.craters[2].on and not f.craters[1].on and not f.craters[2].cold,'its crater with the hit')
first.fx[3].ran=false
go(2.6); assert(not first.fx[3].ran,'one hit'); assert(own.shown and first.turn.Yaw==Fall.PODS[2].spin and not open.shown and not hit.on)
go(2.79); assert(own.at.X==Fall.PODS[1].at.X and hit.on and not trail.on and own.shown and not open.shown)
go(3.64); assert(not open.shown,'open only once the picture is black')
go(3.74); assert(open.shown and not own.shown and hit.on and open.moves==0,'the open one in its place, the hit goes on')
assert(first.turn.Yaw==Fall.PODS[2].yaw and first.shown); local moves=first.moves
go(4); assert(first.moves==moves,'one that stands is not moved any more')
assert(open.at.Z==Fall.PODS[1].at.Z-Fall.SUNK and open.turn.Yaw==Fall.PODS[1].yaw)
assert(not f.pods.over()); go(Fall.OVER-Fall.START+0.01)
assert(f.pods.over() and f.pods.is_on() and left()==5,'they stand until clear')
-- the movie's: over Earth from its second on, the flames at 30; late pods are where they should be by then
fake(); f.pods.prepare(); ticks(7); f.pods.play(0); f.began=f.t; go(3); own,trail=f.made[1].mesh,f.made[1].mesh.fx[1]
assert(own.shown and own.at.X>5000000 and not trail.on and not own.fx[3].on); go(29.9); assert(not trail.on and not own.sizes)
assert(trail.solo and own.fx[2].solo and not own.fx[3].solo,'the flames have their own clock')
go(30); assert(trail.on and own.fx[2].on and not own.fx[3].on and not own.sizes and not trail.CustomTimeDilation)
go(32.01); assert(own.size==Fall.size(32) and trail.CustomTimeDilation==Fall.SLOW and own.fx[2].CustomTimeDilation==Fall.SLOW,'slow motion')
assert(not own.fx[3].CustomTimeDilation); go(34); assert(own.sizes==1,'written once a size')
go(47); assert(own.size==1 and trail.CustomTimeDilation==1 and own.fx[2].CustomTimeDilation==1); go(56.04); assert(own.fx[3].on and not trail.on)
-- drawn first under the movie's black: the closed ones at second 0, no flames
fake(); f.pods.prepare(); f.pods.show(); ticks(7); f.pods.show(); own=f.made[1].mesh; at=Fall.at(Fall.PODS[1],0)
assert(own.shown and f.craters[1].on and near(own.at.X,at.X) and not own.fx[1].on and not f.made[2].mesh.shown and #f.logs==0)
f.pods.play(0); assert(#f.made==5,'the same ones play'); f.pods.frame(); assert(f.craters[1].on==false,'drawn once, then away')
-- the craters take their passes before anything falls
fake(); f.digs=3; f.pods.play(); ticks(6); assert(#f.made==5 and not f.pods.ready() and #f.logs==0)
ticks(20); assert(f.pods.ready() and f.logs[1]=='pods: they fall' and f.craters[4].builds==3)
fake(); f.pods.prepare(); f.pods.play(44); f.t=f.t+5; ticks(7); f.pods.frame()
at=Fall.at(Fall.PODS[1],49); assert(near(f.made[1].mesh.at.X,at.X) and f.made[1].mesh.fx[1].on,'second 49')
-- again: made anew
f.pods.play(); assert(left()==0 and not f.pods.over()); ticks(7); f.began=f.t; go(0.1); assert(left()==5 and #f.made==10)
f.pods.clear(); assert(left()==0 and f.stored==nil and not f.pods.is_on()); go(1); ticks(2); assert(#f.made==10)
-- made ready ahead of the fall
fake(); f.pods.prepare(); ticks(9); assert(f.pods.ready() and #f.logs==0 and not f.pods.over())
f.pods.play(); assert(f.logs[1]=='pods: they fall' and #f.made==5,'at once, not at the next pass'); f.began=f.t
ticks(1); go(0.1); assert(#f.logs==1 and f.made[3].mesh.shown)
-- a mesh that is missing: nothing falls. An effect: said once, they fall without it, and it is not waited for again
fake(); f.missing=Pods.OPEN; f.pods.play(); ticks(5)
assert(#f.made==0 and not f.pods.is_on() and #f.logs==1 and f.logs[1]:find('DropPod_Open_Static did not load',1,true))
fake(); f.missing=Pods.FX[1].path; start()
assert(#f.logs==2 and f.logs[1]:find('NS_A_Dropshuttle_Thruster_Far did not load',1,true) and #f.made[1].mesh.fx==4)
go(3); f.missing=nil; start(); assert(#f.logs==3 and #f.made[6].mesh.fx==4)
fake(); f.no_effect=true; start(); go(3.74); assert(f.made[2].mesh.shown,'effects that do not start stop nothing')
-- late assets, with the real loader: while the pods are only made ready they are asked for again
local Load=require('online.arrival.pods.load')
local function slow(at) -- at(path): the second the asset is in memory from.
    fake(Load.new({clock=function() return f.t end,ask=function() end,loaded=function() return true end,
        find=function(path) return f.t-100>=at(path) and {path=path} or nil end}))
end
local function wait(s) for _=1,s*4 do f.t=f.t+0.25 f.pods.tick() end end
slow(function() return 11 end); f.pods.prepare(); wait(11); f.pods.prepare(); wait(2)
assert(f.pods.ready() and f.made[1].mesh.fx[3] and #f.logs==7 and f.logs[1]:find('DropPod_Static is late',1,true),
    f.logs[1])
f.pods.play(); assert(f.logs[8]=='pods: they fall')
-- past LATE an effect is left out, a mesh ends it; all long before they fall onto the road
assert(Pods.LATE+Load.WAIT+5<=Fall.START)
slow(function(path) return path==Pods.FX[2].path and math.huge or 0 end); f.pods.prepare(); wait(Pods.LATE-1)
assert(#f.made==0 and f.pods.is_on()); wait(Load.WAIT+4); assert(f.pods.ready() and #f.made[1].mesh.fx==4)
slow(function(path) return path==Pods.OPEN and math.huge or 0 end); f.pods.prepare(); wait(Pods.LATE+Load.WAIT+4)
assert(not f.pods.is_on() and #f.made==0 and f.logs[#f.logs]:find('DropPod_Open_Static did not load',1,true))
-- the movie waits as long once it plays; a fall that is asked for does not
slow(function() return 20 end); f.pods.prepare(); f.pods.play(0); wait(24); assert(f.pods.is_on() and #f.made==5)
slow(function() return math.huge end); f.pods.play(); wait(Load.WAIT+1); assert(not f.pods.is_on())
-- the map went in the middle: no call on the actors, all forgotten
fake(); start(); go(1); for _,d in ipairs(f.made) do d.gone=true end
go(1.2); assert(not f.pods.is_on() and f.stored==nil and #f.logs==1,f.logs[2])
fake(); f.pods.prepare(); ticks(4); f.made[1].gone=true; ticks(1); assert(not f.pods.is_on() and left()==0)
-- a Lua reload in the middle: swept once EVE is there, by the mesh each shows
-- (Pods.sweeper; Earth and the stars too, by movie/space.lua's marks): one look-up a pass, also for a path
-- that is not there any more
fake(); f.pods.prepare(); ticks(7)
assert(f.stored=='Pod1 *Pod2 Pod3 Pod4 Pod5' and Pods.entries({{path='A',open=true},{path='B'}})=='*A B')
local cleared,looks,eve=0,{},nil
local function store(text) return {load=function() return text end,clear=function() cleared=cleared+1 end} end
local function sweeper(...)
    cleared,looks=0,{}
    return Pods.sweeper({stores={...},marks={['+']='E.Earth'},player={her=function() return eve end},
        actors={sweep=function(path,mesh) looks[#looks+1]=path..' '..mesh:match('[^.]+$') end}})
end
local step=sweeper(store('L.M:P.Pod1 *L.M:P.Pod2'),store('L.M:P.Pod3 +L.M:P.Pod4'),store(nil))
assert(step()==false and step()==false and #looks==0 and cleared==0,'EVE is not there yet'); eve={}
for i=1,4 do assert(step()==false and #looks==i and cleared==(i==4 and 3 or 0),'one a pass, '..i) end
assert(table.concat(looks,', ')=='L.M:P.Pod1 DropPod_Static, L.M:P.Pod2 DropPod_Open_Static, '
    ..'L.M:P.Pod3 DropPod_Static, L.M:P.Pod4 Earth')
assert(step()==true and #looks==4 and cleared==3)
eve=nil; assert(sweeper(store(nil),store(nil))()==true and cleared==0,'none left: done at once')
-- an error in a frame: said once, the pods are gone
fake(); start(); f.fails=true; go(1); assert(left()==0 and f.logs[#f.logs]=='pods: no move'); go(1.1); ticks(2)

-- main.lua's wiring
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M,made
local run=Loader.run
Loader.run=function(m,list) M=m; return run(m,list) end
Pods.new=function(o)
    made={o=o,on=false,frames=0,ticks=0,plays=0}
    return {play=function() made.on,made.plays=true,made.plays+1 end,is_on=function() return made.on end,
        over=function() return made.over==true end,frame=function() made.frames=made.frames+1 end,
        tick=function() made.ticks=made.ticks+1 end,clear=function() made.on=false end}
end
local Keep=require('core.keep')
-- The pods an earlier Lua load left: three passes with one look-up each, none in the pass in which the camera does its
-- own, none while EVE is missing. No pod is made before the last one is gone.
local files={['sbo-arrival-pods.txt']='L.M:P.Old1 *L.M:P.Old2',['sbo-arrival-stand.txt']='L.M:P.Old3'}
local store=fake_link.store
fake_link.store=function(name)
    if not name:find('^sbo%-arrival') then return store(name) end
    return {load=function() return files[name] end,save=function() end,clear=function() files[name]=nil end}
end
local actors,player=require('core.actors'),require('core.player')
local real_sweep,real_her,olds,camera_looks=actors.sweep,player.her,{},nil
actors.sweep=function(path) olds[#olds+1]=path end
player.her=function() end
require('online.arrival.movie.camera').new=function()
    return {tick=function() return camera_looks end,is_on=function() return false end,frame=function() end,
        stop=function() end}
end
load_main(true)
M.arrival.tick(); assert(#olds==0,'no EVE'); player.her=function() return {} end; camera_looks=true
M.arrival.tick(); assert(#olds==0,"the camera's own look-up"); camera_looks=nil
for i=1,3 do M.arrival.tick() assert(#olds==i and made.ticks==0,'pass '..i) end
assert(next(files)==nil); M.arrival.tick(); assert(#olds==3 and made.ticks==1)
actors.sweep,player.her=real_sweep,real_her
for _,p in ipairs(Pods.paths()) do assert(Keep.wanted(p),p..' is asked for at the start of the game') end
assert(#Pods.paths()==7)
for _,p in ipairs(require('online.arrival.pods.crater').paths()) do assert(Keep.wanted(p),p) end
local function arrival(...) return M.commands.arrival(...) end
bt.me={map='/game/x',at={X=0,Y=0,Z=0}}
local ok,why=arrival('pods'); assert(not ok and why=='EVE is not in SBO Xion' and not made.on)
bt.me.map='/game/sbo_world/xion_p'
ok,why=arrival('pods'); assert(ok and why=='arrival: the pods fall once they are loaded' and made.on,why)
assert(M.open_screen()==nil,'the pods are no screen')
local frames,n=made.frames,made.ticks
loops[1].f(); quarter(); assert(made.frames==frames+1 and made.ticks>n and made.on)
ok,why=arrival('pods','clear'); assert(ok and why=='arrival: the pods are gone' and not made.on)
assert(not arrival('pods','x') and not arrival('pods','clear','x') and not made.on)
arrival('pods'); bt.me.map='/game/x'; M.arrival.tick(); assert(not made.on,'another map')
bt.me.map='/game/sbo_world/xion_p'; arrival('pods'); sbo('off'); quarter(); assert(not made.on,'sbo off')
print('arrival_pods_test ok')
