-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The team vote on an enemy card of a Survival Protocol run, without the game. Every player's game counts the same
-- votes for its screen. Only the host's count decides.
-- The mode lines: spvote "<run> <id> <a> <b> <c>" (the host's offer: three places in legacy/generated.lua's MODS),
-- spvoted "<run> <id> <1-3>" (a player's vote, to everyone) and spchosen "<run> <id> <place>" (the host's result). id is
-- the wave the cards come after.
local Vote={}
Vote.OFFER,Vote.CAST,Vote.CHOSEN='spvote','spvoted','spchosen'

function Vote.offer_text(run,id,places) return ('%s %d %d %d %d'):format(run,id,places[1],places[2],places[3]) end
function Vote.cast_text(run,id,n) return ('%s %d %d'):format(run,id,n) end
-- A line's parts: {run, id, places} for spvote, {run, id, n} for the two others. nil when it is not one.
function Vote.read(word,text)
    local run,id,rest=tostring(text):match('^(%S+) (%d%d?) ([%d ]+)$')
    if not run then return nil end
    id=math.tointeger(tonumber(id))
    if word==Vote.OFFER then
        local a,b,c=rest:match('^(%d%d?%d?) (%d%d?%d?) (%d%d?%d?)$')
        if not a or a==b or a==c or b==c then return nil end
        return {run=run,id=id,places={math.tointeger(tonumber(a)),math.tointeger(tonumber(b)),
            math.tointeger(tonumber(c))}}
    end
    local n=rest:match(word==Vote.CAST and '^([1-3])$' or '^(%d%d?%d?)$')
    return n and {run=run,id=id,n=math.tointeger(tonumber(n))} or nil
end

-- may(id): true for a player of the run who does not wait for the next wave. A down player may vote.
function Vote.new(may)
    local self={}
    local votes={} -- 1 to 3 by SteamID.
    -- A player's first vote counts. True when this one did.
    function self.cast(id,n)
        if votes[id] or not (n==1 or n==2 or n==3) or not may(id) then return false end
        votes[id]=n
        return true
    end
    function self.of(id) return votes[id] end
    -- The votes for each card and their sum. One who has left the run counts no more.
    function self.counts()
        local t,all={0,0,0},0
        for id,n in pairs(votes) do if may(id) then t[n],all=t[n]+1,all+1 end end
        return t,all
    end
    -- The card with the most votes: the lower number at a tie, the first one with no vote.
    function self.winner()
        local t,best=self.counts(),1
        for i=2,3 do if t[i]>t[best] then best=i end end
        return best
    end
    return self
end
return Vote
