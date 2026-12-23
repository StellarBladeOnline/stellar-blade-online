-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/faces.lua: what the faces of the people show in the movie. A mood is a set of weights of the
-- face's shapes (morph targets), read from SB's own photo mode clips PT_* of Lily, Adam and EVE's friends in the running
-- game (build 26123051, 23 December 2026). Each frame the weights go toward the mood of the last cue, and everybody
-- blinks. After stop() every shape is 0 again, as the modules of these people keep them outside of a talk.
-- Lily, Adam and Kaya have SB's whole face. Aria's mask covers her mouth: brows, lids and eyes only. Kasim has no
-- shapes (a machine is before his eyes).
local Faces={TAU=0.14,LEAST=0.004,LATE=30,BLINK=0.16,EVERY=3.1} -- s, a change worth a call, s, s, s.
Faces.MOODS={
    smile={brow_up=0.2,squint_lower=0.25,lipCorner_pull=0.13,chin_up=0.05,outerBrow_up=0.08,lipCorner_up=0.6,
        wholeMouth_up=0.05},
    happy={brow_up=0.15,innerBrow_up=0.07,squint=0.07,squint_lower=0.44,lipCorner_pull=0.13,lowerLip_down=0.35,
        upperLip_up=0.07,dimple=0.31,outerBrow_up=0.26,outerSquint=0.16,lipCorner_up=0.63},
    laugh={jaw_open=0.36,brow_up=0.17,innerBrow_up=0.31,squint=0.12,squint_lower=0.55,lipCorner_pull=0.4,
        lowerLip_down=0.18,upperLip_up=0.2,dimple=0.68,outerBrow_up=0.05,outerSquint=0.21,lipCorner_up=0.3},
    -- Up to the sky, the mouth open. SB's Surprised with the eyes of its Daydream.
    awe={jaw_open=0.3,brow_up=0.58,innerBrow_up=0.91,squint_lower=0.1,lowerLip_up=0.09,upperLip_funnel=0.1,
        upperLip_up=0.05,outerBrow_up=0.22,suck=0.21,upLid_up_L=0.33,upLid_up_R=0.33,eye_up_L=0.55,eye_up_R=0.55},
    worry={brow_furrow=0.15,innerBrow_up=0.6,squint_lower=0.09,lipCorner_down=0.21,brow_in=0.3,upLid_up_L=0.15,
        upLid_up_R=0.15,eye_up_L=0.35,eye_up_R=0.35},
    fear={jaw_open=0.42,brow_up=0.6,innerBrow_up=1,brow_in=0.3,outerBrow_up=0.2,suck=0.1,upLid_up_L=0.6,
        upLid_up_R=0.6,eye_up_L=0.45,eye_up_R=0.45,lipCorner_down=0.2},
    grave={brow_furrow=0.39,squint=0.12,squint_lower=0.15,lipCorner_down=0.1,brow_in=0.37},
    -- Behind a mask: the eyes smile, then they are wide.
    warm={squint_lower=0.4,squint=0.18,loLid_up_L=0.25,loLid_up_R=0.25,outerBrow_up=0.15},
    alert={innerBrow_up=0.9,outerBrow_up=0.6,upLid_up_L=0.6,upLid_up_R=0.6,eye_up_L=0.4,eye_up_R=0.4},
}
-- Second, who, the mood from then on.
Faces.CUES={
    {13.4,'lily','happy'},{34.5,'lily','smile'},{35.05,'lily','worry'},{35.7,'lily','awe'},{46.2,'lily','fear'},
    {21.9,'aria','warm'},{40.7,'aria','alert'},
    {25.4,'kaya','smile'},{26.6,'kaya','laugh'},{41.3,'kaya','awe'},{45,'kaya','fear'},
    {29.4,'adam','smile'},{42.2,'adam','awe'},{45.6,'adam','grave'},
}
table.sort(Faces.CUES,function(a,b) return a[1]<b[1] end)
Faces.LIDS={'upLid_down_L','upLid_down_R'}
-- o: face(who) the face component while the person stands, else nil; set(face,name,weight); log(m).
function Faces.new(o)
    local self={}
    local at,last=1,nil
    local people={} -- By who: {mood=, now= the weights by shape, wide= the lids as sent, own= shifts the blinks}.
    local failed=false
    local function each(who,p,dt,t)
        local face=o.face(who)
        if not face then return end
        local step=1-math.exp(-dt/Faces.TAU)
        for name in pairs(p.mood) do p.now[name]=p.now[name] or 0 end
        for name,v in pairs(p.now) do
            local to=p.mood[name] or 0
            local new=v+(to-v)*step
            if math.abs(new-to)<Faces.LEAST then new=to end
            if new~=v then
                p.now[name]=new
                o.set(face,name,new)
            end
        end
        local b=((t+p.own)%Faces.EVERY)/Faces.BLINK
        local lid=b<1 and 1-math.abs(2*b-1) or 0
        if lid~=p.lid then
            p.lid=lid
            for _,name in ipairs(Faces.LIDS) do o.set(face,name,lid) end
        end
    end
    -- The movie starts at its second from.
    function self.play(from)
        at,last,people,failed=1,from,{},false
        while Faces.CUES[at] and Faces.CUES[at][1]+Faces.LATE<from do at=at+1 end
    end
    -- Each frame of the movie, t its second. An error is said once and the faces rest.
    function self.frame(t)
        if failed or not last then return end
        while Faces.CUES[at] and Faces.CUES[at][1]<=t do
            local c=Faces.CUES[at]
            at=at+1
            local p=people[c[2]] or {now={},lid=0,own=#c[2]*0.7+c[1]%1}
            p.mood=Faces.MOODS[c[3]]
            people[c[2]]=p
        end
        local dt=math.max(0,t-last)
        last=t
        for who,p in pairs(people) do
            local ok,why=pcall(each,who,p,dt,t)
            if not ok then
                failed=true
                o.log('faces: '..tostring(why))
                return
            end
        end
    end
    -- Every shape that was set is 0 again.
    function self.stop()
        local list=people
        people,last={},nil
        for who,p in pairs(list) do
            pcall(function()
                local face=o.face(who)
                if not face then return end
                for name in pairs(p.now) do o.set(face,name,0) end
                for _,name in ipairs(Faces.LIDS) do o.set(face,name,0) end
            end)
        end
    end
    return self
end
return Faces
