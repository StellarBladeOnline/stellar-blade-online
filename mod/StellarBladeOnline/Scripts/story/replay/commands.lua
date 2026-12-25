-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo replay eidos7 <0-3>: Eidos 7 again on a save of its own. The native part (native/src/story/replay/) reads that
-- coop save, leaves the story's state out, puts EVE at the start of the area and writes the result as coop slot 5's
-- copy, the old one backed up first. The slots count from 0, as in sbo saves refresh. The command is asked of the
-- native part once the same words come twice within 10 s. The first says what it replaces. The native part checks all
-- of it again and refuses while a save is loaded. Without a slot: the status line.
-- online.partner owns the word sbo replay (the ghost's) and hands eidos7 over.
-- has_start(mission): whether the native part has a start for that story mission (1 to 15), from its status line's
-- mission_starts= line (native/src/story/replay/starts.h). A native part without that line has none.
-- online(mission, on, run): that mission's start on the Online save for that run (story.adam's Start, once the SBO
-- server started it, or the host's run after a join). It is made from sbo-online.txt, which holds her state of the
-- last Play. So online.entry reads her state again from the SBO server into that file first. Without that answer
-- nothing starts: her outfit of now would be lost. Then the native part writes the Online save again as a replay save's
-- start (the story's state left out, EVE at the start of the mission) and SB reloads it, only from the zone EVE stands
-- in. The native part remembers the run: only its own mission save is copied (keep.h). Once she stands in the area the
-- game thread asks the mission's quest, as on a replay save. A mission without a start is refused here and again by the
-- native part.
-- true once the state is asked, then on(true and the native part's word, or false and why); or false and why with no
-- on().
-- The mission save of an Online run (native/src/story/replay/keep.h, story.escalation's): keep(character, run, step,
-- mission) arms the copies of SB's saves of that mission for that run from the SBO server's step, keep_off() ends them,
-- resume(mission) writes the run's copy over the Online save and SB reloads it from the zone EVE stands in. saved()
-- reads the status line's mission_save= line.
local Replay={}
local USE='Use: sbo replay eidos7 <0-3> (the coop save it starts from, counted from 0)'
local WINDOW=10 -- Seconds between the two.
-- o: ask(line) a request as a function, state() the status line's text or nil, online(), session() a session is open,
-- coop() the game uses the coop saves, tell(build) a notice, clock(), zone() the FName index and number of the zone EVE
-- stands in or nil, saved() the status line's mission_save= line or nil, starts() the digits of its mission_starts=
-- line or nil, fresh(on) online.entry's read of her state: true once asked, or false and why, then on(true) or
-- on(false, why).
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
    function self.has_start(mission) return (o.starts() or ''):sub(mission,mission)=='1' end
    -- The request of that word, from the zone EVE stands in, with the run when given, or nil and why not.
    local function from_zone(word,mission,run)
        local what='mission '..mission..' in Online: '
        if not o.online() then return nil,what..'not on the Online save' end
        if not self.has_start(mission) then return nil,what..'the native part has no start for it' end
        local zone,number=o.zone()
        if not zone then return nil,what..'the zone EVE stands in is not known' end
        return o.ask(('replay eidos7 %s %d %d %d'):format(word,zone,number,mission)..(run and ' '..run or ''))
    end
    -- true and the native part's word, or false and why.
    local function ask(word,mission,run)
        local request,why=from_zone(word,mission,run)
        if not request then return false,why end
        return request()
    end
    local function hex16(s) return type(s)=='string' and #s==16 and s:find('^[0-9a-f]+$')~=nil end
    function self.online(mission,on,run)
        local request,why=from_zone('online',mission,run)
        if not request then return false,why end
        if not hex16(run) then return false,'mission '..mission..' in Online: a run not 16 hex digits' end
        return o.fresh(function(written,said)
            if not written then return on(false,said) end
            on(ask('online',mission,run)) -- The zone again: the answer took time.
        end)
    end
    function self.resume(mission) return ask('resume',mission) end
    function self.keep(character,run,step,mission)
        if not (hex16(character) and hex16(run) and math.tointeger(step) and step>=0) then
            return false,'mission save: a character or a run not 16 hex digits, or a step below 0'
        end
        return o.ask(('replay eidos7 keep %s %s %d %d'):format(character,run,step,mission))()
    end
    function self.keep_off() return o.ask('replay eidos7 keep off')() end
    -- {run (nil unarmed), step, resumable, playing} or nil.
    function self.saved()
        local run,step,res,play=(o.saved() or ''):match('^mission_save=(%S+) (%d+) ([01]) ([01])$')
        if not run then return nil end
        return {run=run~='-' and run or nil,step=tonumber(step),resumable=res=='1',playing=play=='1'}
    end
    return self
end
return Replay
