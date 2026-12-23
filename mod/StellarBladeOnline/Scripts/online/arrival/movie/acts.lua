-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/movie/acts.lua: what the people of the city do in their cuts (shots.lua), so nobody only stands there.
-- Each act starts a moment before its cut: the person moves when the picture comes. The bodies and the clips are
-- their modules' own, reached by o.act. Someone who is not there, or whose module is off, stands as before.
local Acts={LATE=1} -- s after its time that an act is still worth its start.
-- Second, who, the name of the act in that person's module.
Acts.CUES={
    {13.5,'lily','amazed'},{39.4,'lily','joy'},
    {19,'kasim','proud'},{43.9,'kasim','laugh'},
    {21.6,'aria','reach'},{41.5,'aria','no'},{45.7,'aria','resolve'},
    {25.4,'kaya','laugh'},{44.4,'kaya','clap'},
    {29.2,'adam','look'},{44.9,'adam','laugh'},
    {32,'nova','praise'},{43.4,'nova','clap'},{46.1,'nova','wave'},
}
table.sort(Acts.CUES,function(a,b) return a[1]<b[1] end)
-- act(who,name): the person does it.
function Acts.new(act)
    local self={}
    local at=1
    -- The movie starts at its second from.
    function self.play(from)
        at=1
        while Acts.CUES[at] and Acts.CUES[at][1]+Acts.LATE<from do at=at+1 end
    end
    -- Each frame of the movie, t its second.
    function self.frame(t)
        local c=Acts.CUES[at]
        if not c or t<c[1] then return end
        at=at+1 -- First: one that raises is not tried again.
        act(c[2],c[3])
    end
    return self
end
return Acts
