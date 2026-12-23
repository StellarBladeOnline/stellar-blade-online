-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/faces.lua over fake faces: the moods and who has them, the way to a mood and on to the next one,
-- the blink, a face that is not there, every shape 0 at the end, a start in the middle, an error said once.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Faces=require('online.arrival.movie.faces')
local Shots=require('online.arrival.movie.shots')
for name,mood in pairs(Faces.MOODS) do for shape,v in pairs(mood) do assert(v>0 and v<=1,name..' '..shape) end end
local used={}
for i,c in ipairs(Faces.CUES) do
    assert(i==1 or Faces.CUES[i-1][1]<=c[1]); assert(Shots.HEADS[c[2]] and Faces.MOODS[c[3]],c[3]); used[c[3]]=true
end
for name in pairs(Faces.MOODS) do assert(used[name],name..' is used') end
-- Aria's mask covers her mouth: only shapes of brows, lids and eyes
for _,c in ipairs(Faces.CUES) do if c[2]=='aria' then for shape in pairs(Faces.MOODS[c[3]]) do
    assert(shape:find('Brow') or shape:find('Lid') or shape:find('squint') or shape:find('eye'),shape)
end end end
local f
local function fake()
    f={w={},calls=0,logs={}}
    f.faces=Faces.new({face=function(who) return who~=f.away and who or nil end,log=function(m) f.logs[#f.logs+1]=m end,
        set=function(face,name,v)
            if f.fails then error('no face',0) end
            f.calls=f.calls+1; f.w[face..' '..name]=v
        end})
end
local function go(a,b) for t=a,b,1/60 do f.faces.frame(t) end end
fake(); f.faces.frame(20); assert(f.calls==0,'nothing before play'); f.faces.play(0); go(0,13); assert(f.calls==0)
go(13,13.5); local v=f.w['lily lipCorner_up']; assert(v>0 and v<Faces.MOODS.happy.lipCorner_up,'on its way')
go(13.5,15.5); assert(f.w['lily lipCorner_up']==Faces.MOODS.happy.lipCorner_up,'there')
-- it blinks and opens again
local most,shut=0,0
for t=15.5,22,1/60 do
    f.faces.frame(t) local lid=f.w['lily upLid_down_L'] assert(lid==f.w['lily upLid_down_R'])
    most=math.max(most,lid or 0) if (lid or 0)>0 then shut=shut+1 end
end
assert(most>0.7 and shut>10 and shut<40,most..' '..shut)
-- the next mood: the shapes of the last one go
go(22,36.5); assert(f.w['lily jaw_open']>0.29 and f.w['lily lipCorner_up']==0 and f.w['lily dimple']==0)
-- someone who is not there costs nothing
fake(); f.away='lily'; f.faces.play(0); go(13,16); assert(f.calls==0)
-- the end: all 0, and still
fake(); f.faces.play(0); go(13,47); local n=0
f.faces.stop(); for k,w in pairs(f.w) do n=n+1 assert(w==0,k) end; assert(n>40,n); local calls=f.calls
f.faces.stop(); f.faces.frame(48); assert(f.calls==calls)
-- from the middle: the moods of before are on
fake(); f.faces.play(44); go(44,45); assert(f.w['lily jaw_open']>0.2 and f.w['kaya jaw_open']>0.2)
fake(); f.fails=true; f.faces.play(44); go(44,45); assert(#f.logs==1 and f.logs[1]=='faces: no face'); f.faces.stop()
print('arrival faces_test ok')
