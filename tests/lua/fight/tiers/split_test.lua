-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/tiers/split.lua: a burst is two create requests for SB's DED_M_ClriketA_01 (ID 15003001) only, 1 m apart
-- across the facing, cheat on and key 0; no controller: nothing asked. A fake controller stands in for UE4SS's.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
package.loaded.UEHelpers={}
local calls={}
local pc={}
function FName(text) return {text=text} end
package.loaded['core.unreal']={controller=function() return pc end}
pc.ServerRequest_CreateActor=function(_,id,at,rot,player,cheat,p,key,index,name,possess)
    calls[#calls+1]={id=id,at=at,yaw=rot.Yaw,cheat=cheat,key=key,index=index,name=name.text,player=player,
        possess=possess,p=p}
end
local Split=require('fight.tiers.split')
assert(Split.ID==15003001 and Split.NAME=='DED_M_ClriketA_01')
local ok=Split.burst({X=1000,Y=0,Z=50},0)
assert(ok and #calls==2)
for _,c in ipairs(calls) do
    assert(c.id==15003001 and c.cheat==true and c.player==false and c.key==0 and c.index==0 and c.p==0)
    assert(c.name=='None' and c.possess==false and c.yaw==0 and c.at.Z==50 and math.abs(c.at.X-1000)<1e-9)
end
assert(math.abs(calls[1].at.Y-50)<1e-9 and math.abs(calls[2].at.Y+50)<1e-9)
-- No controller: false and why, nothing asked.
package.loaded['core.unreal'].controller=function() return nil end
local why
ok,why=Split.burst({X=0,Y=0,Z=0},0)
assert(ok==false and why=='no SB player controller' and #calls==2)
print('split_test ok')
