-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/landing.lua with a fake EVE: the move is declared before it is made, her speed and her camera follow;
-- refused once, a second try at the next pass; refused twice, she stays and it is said once. Then through main.lua:
-- sbo arrival land, declared with online.mmo's realm_travel, another map and sbo off end the second try.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Landing=require('online.arrival.landing')
local AT=Landing.AT
local did,refuse,logs,eve,view,arm
local function fake()
    did,refuse,logs,view,arm={},0,{},nil,nil
    eve={CharacterMovement={StopMovementImmediately=function() did[#did+1]='stop' end},
        CameraBoom={K2_SetWorldRotation=function(_,r,sweep,_,teleport)
            assert(sweep==false and teleport==true)
            arm=r.Yaw
        end},
        K2_TeleportTo=function(_,at,turn)
            assert(at.X==AT.X and at.Y==AT.Y and at.Z==AT.Z and turn.Yaw==AT.yaw and turn.Pitch==0)
            did[#did+1]='put'
            if refuse>0 then refuse=refuse-1 return false end
            return true
        end}
    return Landing.new({log=function(m) logs[#logs+1]=m end,player={her=function() return eve end},
        unreal={valid=function(x) return x end,
            controller=function() return {SetControlRotation=function(_,r) view=r.Yaw end} end},
        travel=function(what,x,y,z) did[#did+1]=table.concat({what,x,y,z},' ') end})
end
local DECLARED='put -18438 17607 660'
local function story() return table.concat(did,', ') end
local l=fake()
assert(l.land()==true and story()==DECLARED..', put, stop' and view==AT.view.Yaw and arm==view,story())
l.tick(); assert(#did==3 and #logs==0)
l=fake(); refuse=1
local ok,why=l.land(); assert(ok==false and why=='the game refused the spot' and view==nil and arm==nil)
l.tick(); assert(story()==DECLARED..', put, '..DECLARED..', put, stop' and #logs==1 and logs[1]:find('second try'))
l.tick(); assert(#did==5 and #logs==1)
l=fake(); refuse=9; l.land(); l.tick(); l.tick(); l.tick()
assert(story()==DECLARED..', put, '..DECLARED..', put' and view==nil and #logs==1 and logs[1]:find('refused twice, EVE stays'))
l=fake(); refuse=9; l.land(); l.stop(); l.tick(); assert(#did==2 and #logs==0)
l=fake(); eve=nil; ok,why=l.land(); assert(ok==false and why:find('no EVE') and #did==0)
l.tick(); assert(#logs==1); l.tick(); assert(#logs==1)

-- main.lua's wiring
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M,made
local run=Loader.run
Loader.run=function(m,list) M=m; return run(m,list) end
Landing.new=function(o)
    made={o=o,lands=0,ticks=0,stops=0}
    return {land=function() made.lands=made.lands+1; if made.no then return false,'no' end return true end,
        tick=function() made.ticks=made.ticks+1 end,stop=function() made.stops=made.stops+1 end}
end
load_main(true)
bt.me={map='/game/x',at={X=0,Y=0,Z=0}}
ok,why=M.commands.arrival('land'); assert(not ok and why=='EVE is not in SBO Xion' and made.lands==0)
bt.me.map='/game/sbo_world/xion_p'
ok,why=M.commands.arrival('land'); assert(ok and why=='arrival: EVE is at her landing' and made.lands==1)
made.no=true
ok,why=M.commands.arrival('land'); assert(not ok and why=='landing: no, one more try follows',why)
assert(not M.commands.arrival('land','x') and made.lands==2)
quarter(); assert(made.ticks>0 and made.stops==0)
local declared
M.realm_travel=function(...) declared=table.concat({...},' ') end
made.o.travel('put',1,2,3); assert(declared=='put 1 2 3')
M.off_modules['online.mmo']=true; declared=nil; made.o.travel('put',1,2,3); assert(declared==nil,'online.mmo is off')
M.off_modules['online.mmo']=nil
bt.me.map='/game/x'; M.arrival.tick(); assert(made.stops==1)
bt.me.map='/game/sbo_world/xion_p'; sbo('off'); quarter(); assert(made.stops>1)
