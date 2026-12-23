-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/stumble.lua with a fake engine: her clips and the smoke once each and in their order, the way
-- she trips along without a jump until she stands at her landing, a stop in the middle, no smoke, no EVE.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Stumble=require('online.arrival.movie.stumble')
local Movie=require('online.arrival.movie.movie')
local AT=require('online.arrival.landing').AT
local f
local function fake()
    f={asked={},logs={},puts=0}
    local eve={K2_GetActorLocation=function() return {X=1,Y=2,Z=644} end,
        K2_SetActorLocation=function(_,p,sweep,_,teleport) assert(sweep==false and teleport==true) f.at=p f.puts=f.puts+1 end}
    f.smoke={solo=false,SetForceSolo=function(s,on) assert(on and not s.on) s.solo=true end,
        Activate=function(s) assert(s.solo and s.CustomTimeDilation==Stumble.RATE) s.on=true end,
        Deactivate=function(s) s.on=false end}
    f.stumble=Stumble.new({at=AT,log=function(m) f.logs[#f.logs+1]=m end,ask=function(l) f.asked[#f.asked+1]=l end,
        player={her=function() return not f.gone and eve or nil end},get=function(p) return not f.missing and {path=p} end,
        unreal={value_of=function(x) return x end,valid=function(x) return x end,find=function()
            return {SpawnSystemAtLocation=function(_,_,_,at,_,_,auto,active)
                assert(at==Stumble.SMOKE_AT and auto==true and active==false) f.made=(f.made or 0)+1 return f.smoke
            end}
        end}})
end
local function far() return math.sqrt((f.at.X-AT.X)^2+(f.at.Y-AT.Y)^2) end
local function go(from,to) for t=from,to,1/60 do f.stumble.frame(t) end end

-- the table: the native part takes these paths, all of it between the lift of the black and the end
for i,c in ipairs(Stumble.CUES) do
    assert(c[1]>=Movie.LIFT and c[1]<Movie.GIVE and (i==1 or c[1]>Stumble.CUES[i-1][1]) and (c.clip or c.smoke))
end
assert(Stumble.CUES[#Stumble.CUES][1]+0.8<=Movie.GIVE and not Stumble.CUES[#Stumble.CUES].loop,'she is up again in time')
for i,p in ipairs(Stumble.paths()) do
    assert(i==1 or p:find('^/Game/Art/Character/PC/CH_P_EVE_01/Animation/[%w_/]+%.[%w_]+$') and #p<=192,p)
end
assert(#Stumble.paths()==4)
assert(Stumble.back(0)==110 and Stumble.back(67.1)==55 and Stumble.back(Movie.GIVE)==0)
local was=110
for t=61,75,1/60 do local b=Stumble.back(t) assert(b<=was and was-b<3,'no jump at '..t) was=b end

-- all of it
fake(); f.stumble.frame(62); f.stumble.stop(); assert(#f.asked==0 and f.puts==0,'nothing before the landing')
f.stumble.play(); assert(math.abs(far()-110)<0.01 and f.at.Z==644 and f.at.X<AT.X and f.at.Y>AT.Y,'back at her pod')
go(56.05,60.9); assert(#f.asked==0 and f.puts==1)
go(61,74.5); assert(far()<0.01 and f.at.X==AT.X,'she stands at her landing')
assert(#f.asked==6 and f.made==1 and f.smoke.on and f.puts>90 and f.puts<130)
local ids={}
for i,l in ipairs(f.asked) do
    local id,clip,how=l:match('^anim play (%d+) %S+%.(%S+) (%a+)$')
    assert(id and not ids[id],l) ids[id]=true
    f.asked[i]=clip..' '..how
end
assert(table.concat(f.asked,', ')=='Result_State_Groggy_L loop, P_EVE_LevelAction_Stumble_01 once, Result_State_Groggy_L loop, '
    ..'P_EVE_LevelAction_Stumble_01 once, Result_State_Groggy_L loop, Proto_Hit_Groggy_End once',table.concat(f.asked,', '))
f.stumble.stop(); assert(f.asked[7]=='anim stop' and not f.smoke.on); f.stumble.stop(); f.stumble.frame(75); assert(#f.asked==7)
-- a skip in the middle, then again from the start
fake(); f.stumble.play(); go(61,66.5); f.stumble.stop(); local n=#f.asked; assert(f.asked[n]=='anim stop')
go(66.5,74); assert(#f.asked==n); f.stumble.play(); go(61,62); assert(#f.asked==n+1)
-- without the smoke, without EVE
fake(); f.missing=true; f.stumble.play(); go(61,64); assert(not f.made and #f.asked==1 and f.logs[1]:find('no smoke'))
fake(); f.gone=true; f.stumble.play(); go(61,67); assert(f.puts==0 and not f.made); f.stumble.stop()
print('arrival_stumble_test ok')
