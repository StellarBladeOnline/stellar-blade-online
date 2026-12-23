-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/acts.lua: what the people of the city do in their cuts (shots.lua), so nobody only stands there.
-- Each act starts a moment before its cut: the person moves when the picture comes. The bodies and the clips are
-- their modules' own, reached by o.act. Someone who is not there, or whose module is off, stands as before.
local Shots=require('online.arrival.movie.shots')
local Acts={LATE=1} -- s after its time that an act is still worth its start.
-- Second, who, the name of the act in that person's module. Or a turn: the way the person faces from then on, for a
-- cut to them or away from them only. up and raise lift the head, sky holds it up for 12.9 s (measured
-- in game on 23 December 2026). Their bodies move only while they are in the picture: an act waits for its cut.
Acts.CUES={
    {13.6,'lily','smile'},{34.4,'lily','up'},{36.04,'lily',turn=Shots.TO_SKY},{39,'lily','sky'},
    {19,'kasim','proud'},
    {21.6,'aria','reach'},{40.4,'aria','sky'},{53.5,'aria','sky'},
    {25.4,'kaya','laugh'},{41.6,'kaya','think'},
    {29.2,'adam','talk'},{42.83,'adam','raise'},
}
table.sort(Acts.CUES,function(a,b) return a[1]<b[1] end)
-- act(who,name): the person does it. turn(who,yaw): faces that way, nil: as the module stands them.
function Acts.new(act,turn)
    local self={}
    local at=1
    local turned={}
    -- The movie starts at its second from. Who has turned before it stands turned.
    function self.play(from)
        at=1
        while Acts.CUES[at] and Acts.CUES[at][1]+Acts.LATE<from do
            local c=Acts.CUES[at]
            at=at+1
            if c.turn then turned[c[2]]=true turn(c[2],c.turn) end
        end
    end
    -- Each frame of the movie, t its second.
    function self.frame(t)
        local c=Acts.CUES[at]
        if not c or t<c[1] then return end
        at=at+1 -- First: one that raises is not tried again.
        if c.turn then
            turned[c[2]]=true
            turn(c[2],c.turn)
        else act(c[2],c[3]) end
    end
    -- Everyone as they stood before.
    function self.stop()
        local list=turned
        turned={}
        for who in pairs(list) do turn(who,nil) end
    end
    return self
end
return Acts
