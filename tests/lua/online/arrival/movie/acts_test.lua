-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/acts.lua: a cue a cut with a person in it, started before the cut. Whether a module has the act
-- is in that module's own test. The start from a later second; an act that raises is not tried again.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Acts=require('online.arrival.movie.acts')
local Shots=require('online.arrival.movie.shots')
local seen={}
for i,c in ipairs(Acts.CUES) do
    assert(i==1 or Acts.CUES[i-1][1]<=c[1],'in their order')
    assert(Shots.HEADS[c[2]],c[2]..' '..c[3])
    assert(not seen[c[2]..c[3]],'not the same twice'); seen[c[2]..c[3]]=true
end
-- every cut on a face has its cue, up to 1.6 s before it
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
        for _,c in ipairs(Acts.CUES) do cue=cue or c[2]==who and c[1]<cut.t and cut.t-c[1]<=2 end
        assert(cue,who..' only stands there at '..cut.t)
    end
end
assert(people>=#Acts.CUES,people)
local did={}
local acts=Acts.new(function(who,name) did[#did+1]=who if name=='proud' then error('broke',0) end end)
acts.play(0); acts.frame(13.4); assert(#did==0); acts.frame(13.5); acts.frame(13.6); assert(#did==1 and did[1]=='lily')
assert(not pcall(acts.frame,19)); acts.frame(19.1); assert(#did==2)
did={}; acts.play(44); acts.frame(44); assert(did[1]=='nova','just before: still worth it'); acts.frame(44.02); assert(did[2]=='kasim' and #did==2,'one a frame')
for t=44.1,56,0.1 do acts.frame(t) end; assert(#did==6,#did)
print('arrival acts_test ok')
