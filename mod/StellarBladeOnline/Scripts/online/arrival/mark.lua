-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/arrival/mark.lua: which characters have had their arrival. One small file a character,
-- sbo-arrival-<character id>.txt:
--   no file    the arrival never started: 'movie'
--   v1 try=1   it started and did not end (a crash, a map change, a closed game): 'again', one more movie
--   v1 try=2   the second one did not end either: 'place', no movie, EVE is put at her landing
--   v1 seen    it is over: 'seen'
-- A character that had Lily's intro before this module came is not new: 'seen', without a file. An unknown line counts
-- as 'seen' too, so a broken file never plays the movie at each entry. With no character, or when nothing can tell an
-- old character from a new one, there is no answer (nil and why). Then nothing plays and nothing is written.
local Mark={}
local WORDS={['v1 seen']='seen',['v1 try=1']='again',['v1 try=2']='place'}
local ENOENT=2 -- io.open's errno for a file that does not exist.
-- o: id() the played character's id or nil, met() whether this character had Lily's intro (nil: unknown),
-- read(name) (core/link.lua's read_file: text, or nil, message, errno), write(name,text) true once written.
function Mark.new(o)
    local self={}
    local function file(id) return 'sbo-arrival-'..id..'.txt' end
    -- 'movie', 'again', 'place' or 'seen'; nil and why.
    function self.state()
        local id=o.id()
        if not id then return nil,'no character' end
        local met=o.met()
        if met==nil then return nil,"Lily's guide does not answer" end
        if met then return 'seen' end
        local text,why,code=o.read(file(id))
        if text then return WORDS[text:match('^[^\r\n]*')] or 'seen' end
        if code and code~=ENOENT then return nil,'the mark does not read: '..tostring(why) end
        return 'movie'
    end
    -- The movie starts: true once the try is on the disk. Without it the movie must not play.
    function self.try()
        local at=self.state()
        local n=at=='movie' and 1 or at=='again' and 2
        return n~=false and o.write(file(o.id()),'v1 try='..n..'\n')==true
    end
    -- The arrival is over: true once written.
    function self.done()
        local id=o.id()
        return id~=nil and o.write(file(id),'v1 seen\n')==true
    end
    return self
end
return Mark
