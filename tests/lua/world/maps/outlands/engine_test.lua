-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Outlands' engine calls (world/maps/outlands/engine.lua) over fake UE4SS objects, for the calls of its own: move
-- gives her capsule's half height too; pending counts the streaming levels that read IsStreamingStatePending, a dead
-- one not listed; ground traces straight down on the Visibility channel from top to bottom with EVE ignored and gives
-- the hit's Z, nil with no hit; hold and unhold through SetIgnoreMoveInput, given back once on the controller that
-- took it and never on another; freeze stops her, asks MOVE_None and reads it back, with zero gravity in its place
-- when SB keeps another mode; its let-go puts the gravity back and asks MOVE_Falling only while the mode still reads
-- none, on the movement component it held only, nothing with nothing held; off reads the actor's three states before
-- it hides it, turns its collision off with
-- inFastUpdate false and stops its tick; back writes the three states read, nothing on an actor gone or another one at
-- its path; actors refuses a class that is gone; water asks SB's GetWorldWaterHeight on its library's default object
-- with the place as one location and gives its float; clouds runs r.VolumetricCloud with the value through the
-- controller's console command and gives the value read back, nothing run with no controller. The calls copied
-- from SBO Xion's and the lift's engines keep their own tests there.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local function object(t)
    t.type=t.type or function() return 'UObject' end
    t.IsValid=t.IsValid or function(self) return not self.dead end
    t.GetFullName=t.GetFullName or function(self) return 'Class '..(self.path or '?') end
    t.GetAddress=t.GetAddress or function() return 0x1000 end
    return t
end
package.loaded.UEHelpers={}
local function level(pending) return object({IsStreamingStatePending=function() return pending end}) end
local streaming={level(true),level(false),object({dead=true}),level(true)}
local traced,ignored={},{}
local trace_hit=true
local kismet=object({path='/Script/Engine.Default__KismetSystemLibrary',
    LineTraceSingle=function(_,ctx,from,to,channel,complex,ignore,draw,hit,self_ignored,c1,c2,time)
        traced[#traced+1]={ctx=ctx,from=from,to=to,channel=channel,complex=complex,draw=draw,self=self_ignored,
            time=time}
        assert(type(ignore)=='table' and #ignore==0 and c1 and c2,'No actor ignored but EVE')
        if not trace_hit then return false end
        hit.ImpactPoint={X=from.X,Y=from.Y,Z=-4150.5}
        return true
    end})
local statics={['/Script/Engine.Default__KismetSystemLibrary']=kismet}
StaticFindObject=function(path) return statics[path] end
local capsule=object({GetScaledCapsuleHalfHeight=function() return 89.5 end})
local gameplay=object({GetTimeSeconds=function() return 12.5 end})
statics['/Script/Engine.Default__GameplayStatics']=gameplay
local eve=object({path='/Game/EVE.EVE_C',CapsuleComponent=capsule,
    K2_GetActorLocation=function() return {X=1,Y=2,Z=3} end,K2_GetActorRotation=function() return {Yaw=40} end,
    CharacterMovement=object({path='/Game/EVE.EVE_C:CharacterMovement',MovementMode=3,GravityScale=1.5,calls={},
        StopMovementImmediately=function(self) self.calls[#self.calls+1]='stop' end,
        SetMovementMode=function(self,mode,custom)
            self.calls[#self.calls+1]='mode '..mode..' '..custom
            if not self.keeps then self.MovementMode=mode end
        end}),
    GetWorld=function() return object({StreamingLevels=streaming}) end})
local pc_moves={}
local pc=object({path='/Game/PC.PC_0',SetIgnoreMoveInput=function(_,on) pc_moves[#pc_moves+1]=on end})
local controller=pc
package.loaded['core.player']={her=function() return eve end,controller=function() return controller end}
local Engine=require('world.maps.outlands.engine')

-- move: the half height with the rest.
local m=Engine.move()
assert(m.at.X==1 and m.yaw==40 and m.mode==3 and m.time==12.5 and m.half==89.5,'move')
-- pending: two of three living levels.
local p,listed=Engine.pending()
assert(p==2 and listed==3,p..' of '..listed)
-- ground: down from top to bottom at (x, y), Visibility, simple collision, EVE the context and ignored.
assert(Engine.ground(189000,-30000,6800,-26000)==-4150.5)
local t=traced[1]
assert(t.ctx==eve and t.from.X==189000 and t.from.Y==-30000 and t.from.Z==6800 and t.to.X==189000 and t.to.Y==-30000
    and t.to.Z==-26000 and t.channel==0 and t.complex==false and t.draw==0 and t.self==true and t.time==0)
trace_hit=false
assert(Engine.ground(0,0,100,-100)==nil,'No hit, no ground')
-- hold: on, then back once on the same controller; another controller after a map change is not touched.
assert(Engine.hold(true)=='/Game/PC.PC_0' and pc_moves[1]==true)
Engine.hold(false)
assert(pc_moves[2]==false and #pc_moves==2)
Engine.hold(false)
assert(#pc_moves==2,'Given back once')
Engine.hold(true)
pc.dead=true
Engine.hold(false)
assert(#pc_moves==3,'A dead controller gets nothing')
-- freeze: stopped, then MOVE_None asked and read back; the let-go asks MOVE_Falling while the mode still reads none.
local move=eve.CharacterMovement
assert(Engine.freeze(true)=='mode none' and table.concat(move.calls,',')=='stop,mode 0 0' and move.GravityScale==1.5)
assert(Engine.freeze(false)==3 and move.calls[3]=='mode 3 0' and move.GravityScale==1.5)
assert(Engine.freeze(false)==nil and #move.calls==3,'Nothing held, nothing done')
-- A mode set since the hold (a put, SB) is left.
Engine.freeze(true); move.MovementMode=1
assert(Engine.freeze(false)==1 and #move.calls==5,'No mode asked over walking')
-- SB keeps its mode: zero gravity in its place, the old gravity back at the let-go, no mode asked.
move.calls,move.MovementMode,move.keeps=({}),3,true
assert(Engine.freeze(true)=='no gravity (SB kept mode 3)' and move.GravityScale==0)
assert(Engine.freeze(false)==3 and move.GravityScale==1.5 and table.concat(move.calls,',')=='stop,mode 0 0')
-- The movement component gone (a map change): nothing written, false.
Engine.freeze(true); move.dead=true
assert(Engine.freeze(false)==false and move.GravityScale==0,'Nothing written on a component gone')
move.dead,move.keeps,move.GravityScale,move.calls=nil,nil,1.5,{}
-- off and back: the three states read first, then written back as they were.
local writes={}
local a=object({path='/Game/L.L:PersistentLevel.Env_VendingMachine2',bHidden=false,
    GetActorEnableCollision=function() return true end,IsActorTickEnabled=function() return false end,
    SetActorHiddenInGame=function(_,v) writes[#writes+1]='hidden '..tostring(v) end,
    SetActorEnableCollision=function(_,v,fast) writes[#writes+1]='collide '..tostring(v)..' '..tostring(fast) end,
    SetActorTickEnabled=function(_,v) writes[#writes+1]='tick '..tostring(v) end})
local entry=Engine.off(a)
assert(table.concat(writes,',')=='hidden true,collide false false,tick false',table.concat(writes,','))
assert(entry.was.hidden==false and entry.was.collide==true and entry.was.tick==false)
writes={}
assert(Engine.back(entry)==true)
assert(table.concat(writes,',')=='hidden false,collide true false,tick false',table.concat(writes,','))
writes={}
a.path='/Game/L.L:PersistentLevel.Other'
assert(Engine.back(entry)==false and #writes==0,'Another actor at its address')
a.dead=true
assert(Engine.back(entry)==false and #writes==0,'An actor gone')
-- actors: a class that is gone raises before any call.
local ok,why=pcall(Engine.actors,object({dead=true}),'Env_VendingMachine_C')
assert(not ok and tostring(why):find('its class is gone',1,true),tostring(why))
-- water: one call on SB's library default object, the place as one location, its float back.
local asked_water={}
statics['/Script/SB.Default__SBBlueprintLibrary']=object({path='/Script/SB.Default__SBBlueprintLibrary',
    GetWorldWaterHeight=function(_,at,more)
        asked_water[#asked_water+1]={X=at.X,Y=at.Y,Z=at.Z,more=more}
        return 1380.5
    end})
assert(Engine.water({X=13150,Y=12276,Z=103})==1380.5 and #asked_water==1,'The water height')
assert(asked_water[1].X==13150 and asked_water[1].Y==12276 and asked_water[1].Z==103 and asked_water[1].more==nil,
    'One location asked')
-- clouds: the console command through the controller, then the value read back.
local consoled,value={},1
kismet.ExecuteConsoleCommand=function(_,ctx,line,player)
    consoled[#consoled+1]={ctx=ctx,line=line,player=player}
    value=tonumber(line:match(' (%d+)$'))
end
kismet.GetConsoleVariableIntValue=function(_,name) assert(name=='r.VolumetricCloud',name); return value end
pc.dead=false
assert(Engine.clouds(0)==0 and #consoled==1,'Clouds off')
assert(consoled[1].ctx==pc and consoled[1].player==pc and consoled[1].line=='r.VolumetricCloud 0',consoled[1].line)
assert(Engine.clouds(1)==1 and consoled[2].line=='r.VolumetricCloud 1','Clouds on')
assert(Engine.clouds(7)==0 and consoled[3].line=='r.VolumetricCloud 0','Any value but 1 runs 0')
controller=nil
assert(Engine.clouds(0)==nil and #consoled==3,'No controller, nothing run')
print('outlands_engine_test ok')
