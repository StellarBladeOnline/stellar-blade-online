-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/acts.lua: a cue a cut with a person in it, started before the cut. Whether a module has the act
-- is in that module's own test. The start from a later second; an act that raises is not tried again.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Acts=require('online.arrival.movie.acts')
local Faces=require('online.arrival.movie.faces')
local Shots=require('online.arrival.movie.shots')
local seen={}
for i,c in ipairs(Acts.CUES) do
    assert(i==1 or Acts.CUES[i-1][1]<=c[1],'in their order')
    assert(Shots.HEADS[c[2]] and (c[3]==nil)==(c.turn~=nil),c[1])
    if c[3] and c[3]~='sky' then assert(not seen[c[2]..c[3]],'not the same twice'); seen[c[2]..c[3]]=true end
end
-- every cut on a face has its cue, up to 2 s before it: an act or a mood (the head held up to the sky lasts 12.9 s)
local people=0
for _,cut in ipairs(Shots.CUTS) do
    local a=cut.from
    if a.focus then -- A face: whose head is as far as the focus.
        people=people+1
        local who,near=nil,nil
        for name,h in pairs(Shots.HEADS) do
            local far=math.sqrt((a[1]-h[1])^2+(a[2]-h[2])^2)
            if not near or far<near then who,near=name,far end
        end
        local cue=false
        for _,list in ipairs({Acts.CUES,Faces.CUES}) do
            for _,c in ipairs(list) do cue=cue or c[2]==who and c[1]<cut.t and cut.t-c[1]<=(c[3]=='sky' and 12 or 2) end
        end
        assert(cue,who..' only stands there at '..cut.t)
    end
end
assert(people>=12,people)
local did,turns={},{}
local acts=Acts.new(function(who,name) did[#did+1]=who if name=='proud' then error('broke',0) end end,
    function(who,yaw) turns[#turns+1]=who..' '..tostring(yaw) end)
acts.play(0); acts.frame(13.5); assert(#did==0); acts.frame(13.6); acts.frame(13.7); assert(#did==1 and did[1]=='lily')
assert(not pcall(acts.frame,19)); acts.frame(19.1); assert(#did==2)
-- Lily turns to the sky behind the cut of her smile, before the camera is behind her, and back with the end
for t=19.2,36,0.1 do acts.frame(t) end; assert(#turns==0); acts.frame(36.05)
assert(turns[1]=='lily '..Shots.TO_SKY); acts.stop(); acts.stop(); assert(#turns==2 and turns[2]=='lily nil','back once')
did,turns={},{}; acts.play(41.2); assert(turns[1]=='lily '..Shots.TO_SKY,'turned long before'); acts.frame(41.2)
assert(did[1]=='aria','just before: still worth it'); for t=41.3,53,0.1 do acts.frame(t) end
assert(#did==3 and did[2]=='kaya' and did[3]=='adam',#did)
print('arrival acts_test ok')
