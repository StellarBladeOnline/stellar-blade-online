-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/limp.lua with a fake engine: her clips and the smoke once each and in their order, the way
-- she limps along without a jump and stops past her landing, her slowed way up, a stop in the middle, no smoke, no EVE.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Limp=require('online.arrival.movie.limp')
local Movie=require('online.arrival.movie.movie')
local AT=require('online.arrival.landing').AT
local f
local function fake()
    f={asked={},logs={},puts=0}
    local eve={CustomTimeDilation=1,K2_GetActorLocation=function() return {X=1,Y=2,Z=644} end,
        K2_SetActorLocation=function(_,p,sweep,_,teleport) assert(sweep==false and teleport==true) f.at=p f.puts=f.puts+1 end}
    f.eve=eve
    f.smoke={solo=false,SetForceSolo=function(s,on) assert(on and not s.on) s.solo=true end,
        Activate=function(s) assert(s.solo and s.CustomTimeDilation==Limp.RATE) s.on=true end,
        Deactivate=function(s) s.on=false end}
    f.limp=Limp.new({at=AT,log=function(m) f.logs[#f.logs+1]=m end,ask=function(l) f.asked[#f.asked+1]=l end,
        player={her=function() return not f.gone and eve or nil end},get=function(p) return not f.missing and {path=p} end,
        unreal={value_of=function(x) return x end,valid=function(x) return x end,find=function()
            return {SpawnSystemAtLocation=function(_,_,_,at,_,_,auto,active)
                assert(at==Limp.SMOKE_AT and auto==true and active==false) f.made=(f.made or 0)+1 return f.smoke
            end}
        end}})
end
-- cm behind her landing, below 0 past it
local function far() local w=math.rad(AT.yaw) return (AT.X-f.at.X)*math.cos(w)+(AT.Y-f.at.Y)*math.sin(w) end
local function go(from,to) for t=from,to,1/60 do f.limp.frame(t) end end

-- the table: the native part takes these paths, all of it between the lift of the black and the end
for i,c in ipairs(Limp.CUES) do
    assert(c[1]>=Movie.LIFT and c[1]<Movie.GIVE and (i==1 or c[1]>Limp.CUES[i-1][1]) and (c.clip or c.smoke))
end
assert(Limp.CUES[#Limp.CUES][1]<Movie.GIVE and not Limp.CUES[#Limp.CUES].loop,'she is up again in time')
for i,p in ipairs(Limp.paths()) do
    assert(i==1 or p:find('^/Game/Art/Character/PC/CH_P_EVE_01/Animation/[%w_/]+%.[%w_]+$') and #p<=192,p)
end
assert(#Limp.paths()==4)
assert(Limp.back(0)==150 and math.abs(Limp.back(68)-50)<0.01 and Limp.back(Movie.GIVE)==-130)
local was=150
for t=61,75,1/60 do local b=Limp.back(t) assert(b<=was and was-b<0.9,'no jump at '..t) was=b end

-- her slow way up: SB's clip (0.83 s, its last 0.25 s blend out) runs over at least two seconds and is over before the
-- player has control, at her own speed again
local ran,over=0,nil
for t=Limp.CUES[#Limp.CUES][1],Movie.END,1/60 do ran=ran+Limp.pace(t)/60 if ran>=0.83 then over=over or t end end
assert(over and over>=Limp.CUES[#Limp.CUES][1]+2 and over<Movie.END and Limp.pace(Movie.END)==1 and Limp.pace(71)==1,over)

-- all of it
fake(); f.limp.frame(62); f.limp.stop(); assert(#f.asked==0 and f.puts==0,'nothing before the landing')
f.limp.play(); assert(math.abs(far()-150)<0.01 and f.at.Z==644 and f.at.X<AT.X and f.at.Y>AT.Y,'back at her pod')
go(56.05,60.9); assert(#f.asked==0 and f.puts==1)
go(61,71.5); assert(f.eve.CustomTimeDilation==1); go(71.6,72.5); assert(f.eve.CustomTimeDilation<0.2,'slowed')
go(72.5,74.5); assert(math.abs(far()+130)<0.01,'she stands past her landing')
assert(#f.asked==3 and f.made==1 and f.smoke.on and f.puts>350 and f.puts<385)
local ids={}
for i,l in ipairs(f.asked) do
    local id,clip,how=l:match('^anim play (%d+) %S+%.(%S+) (%a+)$')
    assert(id and not ids[id],l) ids[id]=true
    f.asked[i]=clip..' '..how
end
assert(table.concat(f.asked,', ')=='Eve_Sand_Idle loop, Eve_Sand_WalkSlow loop, Proto_Hit_Groggy_End once',table.concat(f.asked,', '))
assert(f.eve.CustomTimeDilation<1); f.limp.stop(); assert(f.eve.CustomTimeDilation==1,'her own speed back at a skip')
assert(f.asked[4]=='anim stop' and not f.smoke.on); f.limp.stop(); f.limp.frame(75); assert(#f.asked==4 and f.eve.CustomTimeDilation==1)
fake(); f.limp.play(); go(61,76); assert(f.eve.CustomTimeDilation==1,'at the end too')
-- a skip in the middle, then again from the start
fake(); f.limp.play(); go(61,66.5); f.limp.stop(); local n=#f.asked; assert(f.asked[n]=='anim stop')
go(66.5,74); assert(#f.asked==n); f.limp.play(); go(61,62); assert(#f.asked==n+1)
-- without the smoke, without EVE
fake(); f.missing=true; f.limp.play(); go(61,64); assert(not f.made and #f.asked==1 and f.logs[1]:find('no smoke'))
fake(); f.gone=true; f.limp.play(); go(61,67); assert(f.puts==0 and not f.made); f.limp.stop()
print('arrival_limp_test ok')
