-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo replay eidos7 <0-3>: Eidos 7 again on a save of its own. The native part (native/src/story/replay/) reads that
-- coop save, leaves the story's state out, puts EVE at the start of the area and writes the result as coop slot 5's
-- copy, the old one backed up first. The slots count from 0, as in sbo saves refresh. The command is asked of the
-- native part once the same words come twice within 10 s. The first says what it replaces. The native part checks all
-- of it again and refuses while a save is loaded. Without a slot: the status line.
-- online.partner owns the word sbo replay (the ghost's) and hands eidos7 over.
-- online(): Eidos 7's start on the Online save (story.adam's Start, once the SBO server started the run). The native
-- part writes the Online save again as a replay save's start (the story's state left out, EVE at the start of Eidos 7)
-- and SB reloads it, only from the zone EVE stands in. Once she stands in the area the game thread asks Quest_Epic_02,
-- as on a replay save.
local Replay={}
local USE='Use: sbo replay eidos7 <0-3> (the coop save it starts from, counted from 0)'
local WINDOW=10 -- Seconds between the two.
-- o: ask(line) a request as a function, state() the status line's text or nil, online(), session() a session is open,
-- coop() the game uses the coop saves, tell(build) a notice, clock(), zone() the FName index of the zone EVE stands in
-- or nil.
function Replay.new(o)
    local self={}
    local first,at=nil,nil -- The first of the two: its slot and when it came.
    function self.eidos7(slot,extra)
        if slot==nil then return true,'replay save: '..(o.state() or 'no status line yet') end
        if slot=='4' then return false,'coop save 4 (slot 5) is the one the replay save replaces. '..USE end
        if extra~=nil or not slot:find('^[0-3]$') then return false,USE end
        local why=o.online() and 'there is no story replay in Online'
            or o.session() and 'leave the session first: the replay save is for one player'
            or not o.coop() and 'the game uses your own saves: choose Convert and play coop at the title first'
        if why then first=nil; return false,'replay save refused: '..why end
        local now=o.clock()
        if first~=slot or now-at>WINDOW then
            first,at=slot,now
            o.tell(function(w) return w.story_replay.again end)
            return false,'type sbo replay eidos7 '..slot..' again within 10 s: it replaces coop slot 5 '
                ..'(StellarBladeCoop04.sav, backed up first) with a replay save of Eidos 7 made from coop save '..slot
                ..', which is only read'
        end
        first=nil
        local ok,said=o.ask('replay eidos7 '..slot)()
        if not ok then return ok,said end
        o.tell(function(w) return w.story_replay.asked end)
        return true,tostring(said)..': sbo replay eidos7 shows how it went, sbo-link.log has the steps'
    end
    -- true and the native part's word, or false and why.
    function self.online()
        if not o.online() then return false,'Eidos 7 in Online: not on the Online save' end
        local zone=o.zone()
        if not zone then return false,'Eidos 7 in Online: the zone EVE stands in is not known' end
        return o.ask('replay eidos7 online '..zone)()
    end
    return self
end
return Replay
