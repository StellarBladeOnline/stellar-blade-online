-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/looks/lights.lua over a fake Niagara: each light of a skill at its time on EVE's own mesh, its colours
-- and values set before it starts, taken away after its seconds; the light of a passive by its id, once at a time; a
-- pause that holds both; none for a skill without lights, while they are off or EVE is away or unread, and all gone
-- when that comes later; nothing touched on the body of another world; a light that fails logged once, the others
-- still lit; a frame with no light asks nothing.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local List=require('fight.classes.looks.list')
FName=function(t) return {name=t} end
local now=100
local calls={} -- What the engine was asked, as text with the time since the last start.
local since=0
local function say(...) calls[#calls+1]=('%.2f %s'):format(now-since,string.format(...)) end
local next_address=0x1000
local function object(o)
    next_address=next_address+0x10
    local at=next_address
    o.type=function() return 'UObject' end
    o.IsValid=function(s) return not s.gone end
    o.GetAddress=function() return at end
    return o
end
local fail={} -- fail[call]: that call raises.
local function component(system)
    local c={system=system.name}
    local function did(name,...)
        if fail[name] then error('no '..name,0) end
        say(...)
    end
    function c:SetVariableLinearColor(n,v)
        assert(not self.on,'after its start')
        did('colour','%s=%g,%g,%g,%g',n.name,v.R,v.G,v.B,v.A)
    end
    function c:SetVariableFloat(n,v)
        assert(not self.on and type(v)=='number')
        did('float','%s=%g',n.name,v)
    end
    function c:SetVariableBool(n,v)
        assert(not self.on and type(v)=='boolean')
        did('bool','%s=%s',n.name,v)
    end
    function c:Activate(reset) assert(reset==true); did('start','%s starts',self.system); self.on=true end
    function c:SetWorldScale3D(v) assert(v.X==v.Y and v.Y==v.Z); did('scale','scale %g',v.X) end
    function c:K2_DestroyComponent(by) assert(by==self); did('end','%s ends',self.system); self.gone=true end
    return object(c)
end
local library=object({SpawnSystemAttached=function(_,system,mesh,socket,at,turn,how,destroys,active,pool,cull)
    if fail.spawn then error('no spawn',0) end
    assert(system.name and mesh.of and at.X==0 and at.Y==0 and at.Z==0)
    assert(turn.Yaw==0 and turn.Pitch==0 and turn.Roll==0)
    assert(how==2 and destroys==false and active==false and pool==0 and cull==false)
    if fail.none then return nil end
    say('%s on %s of %s',system.name,socket.name,mesh.of)
    return component(system)
end})
function StaticFindObject(path)
    assert(path=='/Script/Niagara.Default__NiagaraFunctionLibrary',path) -- Nothing is looked up by its path but this.
    return library
end
local function body(name)
    local her=object({})
    her.Mesh=object({of=name})
    return her
end
local eve=body('EVE')
local off,paused,missing,unread=false,false,{},false
local logs,looks={},0
local lights
local function new()
    logs={}
    lights=require('fight.classes.looks.lights').new({
        eve=function() if unread then error('unread') end return eve end,
        off=function() looks=looks+1 if off=='raises' then error('no status') end return off end,
        paused=function() return paused end,
        get=function(path) return not missing[path] and object({name=path:match('[^.]+$')}) or nil end,
        clock=function() return now end,log=function(m) logs[#logs+1]=m end})
end
local function start(id) since,calls=now,{} lights.start(id) end
-- s seconds in frames of 1/1024 s, then what was asked in them.
local function frames(s)
    for _=1,math.floor(s*1024+0.5) do now=now+1/1024; lights.frame() end
    local text=table.concat(calls,'\n')
    calls={}
    return text
end
local function check(got,want) assert(got==want,'\n'..got..'\n-- not\n'..want) end

for _,id in ipairs({'purge','guard_slam'}) do List.LOOKS[id].rows={} end -- As with their rows.
new()
for _=1,9 do lights.frame() end; assert(looks==0,'a frame with no light reads nothing')
-- Two lights: each at its time, its values before its start, gone after its seconds
local PURGE=[[
0.05 NS_A_ClothChange on FX_CenterofMass of EVE
0.05 Color=0.5,1.2,0.9,1
0.05 NS_A_ClothChange starts
0.15 NS_A_LightningForce_radial on RootSocket of EVE
0.15 Color=0.5,1.2,0.9,1
0.15 UseCustomColor=true
0.15 NS_A_LightningForce_radial starts
1.35 NS_A_LightningForce_radial ends
1.55 NS_A_ClothChange ends]]
start('purge'); check(frames(3),PURGE)
looks=0; frames(1); assert(looks==0)
-- Long after the last one the next has its own times. A light with no colour, numbers, a scale
now=now+500; start('purge'); check(frames(3),PURGE)
List.LOOKS.guard_slam.lights[1].scale=2
start('guard_slam'); local text=frames(0.7); List.LOOKS.guard_slam.lights[1].scale=nil
assert(text:find('0.62 NS_C_Juggernaut_ShockWv_02 on RootSocket of EVE\n0.62 NS_C_Juggernaut_ShockWv_02 starts\n'
    ..'0.62 scale 2',1,true),text)
frames(3); List.LOOKS.shockwave.lights[1].values={Brightness=3}; start('shockwave')
text=frames(0.4); List.LOOKS.shockwave.lights[1].values={}; assert(text:find('Brightness=3',1,true),text); frames(3)
-- A passive's by its id, at once and once at a time. A second skill's go on beside it
start('second_wind'); lights.start('second_wind')
check(frames(0.01),'0.00 NS_A_ClothChange on FX_CenterofMass of EVE\n0.00 Color=0.15,1.6,0.35,1\n'
    ..'0.00 NS_A_ClothChange starts')
start('second_wind'); start('ricochet')
check(frames(0.3),'0.25 NS_A_LightningForce on FX_WeaponFX_Begin of EVE\n0.25 Color=2,0.25,0.2,1\n'
    ..'0.25 NS_A_LightningForce starts')
frames(3); start('second_wind'); assert(frames(2)~='','again once it is over')
-- No lights: the game's own show, a move with no row yet, a skill of another class, no skill
looks=0
local rows=List.LOOKS.afterimage.rows; List.LOOKS.afterimage.rows=nil
for _,id in ipairs({'blink_strike','afterimage','scanner','nothing'}) do start(id); assert(frames(1)=='',id) end
assert(looks==0); List.LOOKS.afterimage.rows=rows
-- A pause holds what waits and what shines
start('purge'); frames(0.1); paused=true; assert(frames(5)==''); paused=false
text=frames(0.1); assert(text:find('^5.15 NS_A_LightningForce_radial'),text); paused=true; assert(frames(5)=='')
paused=false; text=frames(3); assert(text:find('NS_A_ClothChange ends',1,true)); assert(#logs==0)

-- Off, a cutscene, EVE down: none begins. What shines goes when that comes later. A status that does not read is off
for _,state in ipairs({true,'raises'}) do
    off=state; start('purge'); assert(frames(1)==''); off=false; assert(frames(1)=='','it does not come later')
    start('purge'); frames(0.2); off=state; since=now
    check(frames(1),'0.00 NS_A_ClothChange ends\n0.00 NS_A_LightningForce_radial ends')
    off=false; assert(frames(2)=='')
end
start('purge'); frames(0.1); calls={}; lights.stop(); check(frames(2),'0.10 NS_A_ClothChange ends') -- sbo off.
lights.stop(); assert(#calls==0)
-- No EVE: none
unread=true; start('purge'); assert(frames(1)==''); unread=false
local her=eve
eve=nil; start('purge'); assert(frames(1)==''); eve=her
-- A map change: her body is gone, or another one is there. The old lights went with their world
for _,next_body in ipairs({false,body('EVE of the next map')}) do
    eve=her; start('purge'); frames(0.1); eve=next_body or nil; assert(frames(3)=='','an old light was touched')
    eve=her; start('purge'); frames(0.1); calls={}; eve=next_body or nil; lights.stop(); assert(#calls==0)
end
start('purge'); text=frames(3); assert(text:find('of EVE of the next map',1,true)); eve=her
-- The start on another body drops those of the old one
start('purge'); frames(0.1); eve=body('EVE again'); start('second_wind'); text=frames(3)
assert(not text:find('radial') and select(2,text:gsub('ends',''))==1,text)

-- What fails is said once and stops nothing else. A light that was made and did not start goes too
eve=her; new(); fail={colour=true}
for _=1,2 do
    start('guard_slam')
    check(frames(4),[[
0.62 NS_C_Juggernaut_ShockWv_02 on RootSocket of EVE
0.62 NS_C_Juggernaut_ShockWv_02 starts
0.62 NS_A_LightningForce_radial on RootSocket of EVE
1.82 NS_A_LightningForce_radial ends
3.12 NS_C_Juggernaut_ShockWv_02 ends]])
end
assert(#logs==1 and logs[1]=='looks: a light of guard_slam failed: no colour',logs[1])
for name,why in pairs({spawn='no spawn',none='not made',start='no start',['end']='no end'}) do
    new(); fail={[name]=true}
    for _=1,2 do start('second_wind'); frames(2) end
    assert(#logs==1 and logs[1]:find('looks: a light of second_wind failed: ',1,true),logs[1])
    assert(logs[1]:sub(-#why)==why,logs[1])
end
fail={}
-- A system that is not in memory is not loaded: no light
local cloth=List.LOOKS.purge.lights[1].system
new(); missing[cloth]=true; start('purge'); text=frames(3)
assert(not text:find('ClothChange') and text:find('radial starts') and #logs==1)
assert(logs[1]:find(cloth..' is not in memory',1,true),logs[1])
print('looks lights_test ok')
