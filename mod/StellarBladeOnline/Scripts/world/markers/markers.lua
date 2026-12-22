-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/markers/markers.lua: SBO's targets handed to the native part (native/src/world/markers/markers.h), which keeps
-- them in SB's own list of quest targets. SB then draws them as its own quests: the mark on the compass, and the marker
-- over the nearest one with its metres. In SBO Xion SB shows both for some seconds after a new target and after a scan,
-- as it does in its own Xion. The status line markers=<on|off|build|fault> held=<0|1> all=<n> set=<5 digits or -> says
-- what the native part holds; the fourth digit is 1 while SB shows its compass and markers.
local Markers={MAX=8,AGAIN=40} -- markers.h's kMaxMarks; passes of 250 ms before a line the DLL did not take goes again.
local OFF='markers off'
local function whole(v) return string.format('%d',math.floor(v+0.5)) end
local function place(t) return whole(t.at.X)..':'..whole(t.at.Y)..':'..whole(t.at.Z) end
local SAME=200 -- cm on the ground: two targets closer than this are one place.
local function same(a,b) return (a.at.X-b.at.X)^2+(a.at.Y-b.at.Y)^2<SAME^2 end
-- o: ask(line) hands the native part a line, true when it was written; status() its status text, or nil.
function Markers.new(o)
    local self={}
    local sent,passes=nil,0 -- The last line asked and the passes since.
    local led=nil -- The place of the main target SB was last asked to show.
    local extra,fresh={},false -- follow()'s targets, and whether SB has yet to be asked to show a new one.
    -- The places the player follows from the map, as want()'s targets. They come after the list of each want(), without
    -- the ones that stand at one of its places.
    function self.follow(list)
        for _,t in ipairs(list) do
            local known=false
            for _,was in ipairs(extra) do known=known or same(t,was) end
            fresh=fresh or not known
        end
        extra=list
        fresh=fresh and #list>0
    end
    -- Every 250 ms: the targets now, the main one first, each {type=0 the main quest's orange icon, 1 a side quest's
    -- teal, 2 a request's, at={X,Y,Z}}. {}: none. hide: out of SB's list while a screen of ours is open, with no new show
    -- after it. Returns true and whether SB shows them now; nil when the native part does not draw them (the caller
    -- draws its own).
    function self.want(list,hide)
        local line=('\n'..(o.status() or '')):match('\nmarkers=([^\r\n]*)') or ''
        if not line:find('^on ') then
            sent,led=nil,nil
            return nil
        end
        local held=line:find(' held=1',1,true)~=nil
        local all,words={},{}
        for _,t in ipairs(list) do all[#all+1]=t end
        for _,t in ipairs(extra) do
            local there=false
            for _,was in ipairs(list) do there=there or same(t,was) end
            if not there then all[#all+1]=t end
        end
        for i=1,math.min(#all,Markers.MAX) do words[i]=whole(all[i].type)..':'..place(all[i]) end
        local ask=(hide or not words[1]) and OFF or 'markers set '..table.concat(words,' ')
        passes=passes+1
        -- Nothing asked and nothing held needs no line. A line that could not be written goes again at the next pass.
        if ask~=sent and (sent or held or ask~=OFF) or held~=(ask~=OFF) and passes>=Markers.AGAIN then
            if o.ask(ask) then sent,passes=ask,0 end
        end
        local main=list[1] and list[1].type==0 and place(list[1]) or nil
        if not main then led=nil end
        if (main and main~=led or fresh) and not hide and ask==sent and o.ask('markers show') then led,fresh=main,false end
        return true,held and line:match(' set=%d%d%d(%d)')=='1'
    end
    return self
end
return Markers
