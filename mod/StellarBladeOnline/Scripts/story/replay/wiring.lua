-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of the story replay (story/replay/): sbo replay eidos7, as the export story_replay. online.partner's
-- sbo replay hands eidos7 to it, since a console word has one owner. The rest is the native part's: the save, its
-- write and the quest it asks for once EVE stands in the mission's area (native/src/story/replay/).
-- story.escalation and fight.classes read M.story_replay.source(): the coop save (0 to 3) the replay save in play came
-- from. false while that is not known, so it counts for nobody. nil when no replay save is in play.
-- story.adam asks M.story_replay.has_start(mission) before it starts or joins one. It calls online(mission) once the
-- SBO server started the run: the Online save written again as that mission's start and reloaded from the zone EVE
-- stands in (the link's engine line names it). story.escalation arms the mission save of her open run (keep, keep_off,
-- saved) and loads the host's mission after a join (online(mission)). Adam's Resume calls resume(mission).
return {
uses={},
exports={'story_replay'},
new=function(M)
local function state() return ('\n'..(M.link and M.link.status() or '')):match('\n(replay=[^\r\n]*)') end
local function saved() return ('\n'..(M.link and M.link.status() or '')):match('\n(mission_save=[^\r\n]*)') end
local function starts() return ('\n'..(M.link and M.link.status() or '')):match('\nmission_starts=([01]+)') end
-- story.replay's copy of world/maps/sboxion/engine.lua's zone_index: an FName's index, or nil when this game run has
-- not made the name.
local function zone_index(alias)
    local U=require('core.unreal')
    local n=U.value_of(FName(alias,EFindName.FNAME_Find))
    local index=n:GetComparisonIndex()
    if not index or index==0 or U.text(n):lower()~=alias:lower() then return nil end
    return index
end
M.story_replay=require('story.replay.commands').new({ask=M.ask,tell=M.tell,clock=os.clock,saved=saved,starts=starts,
    online=function() return M.online() end,state=state,
    session=function()
        if not M.link then return false end
        local mode=M.link.mode()
        return mode=='host' or mode=='guest' or M.link.chatting()~=nil
    end,
    coop=function() return (M.slot_line() or ''):find(' saves=coop$')~=nil end,
    zone=function()
        if not M.link then return nil end
        local _,area=M.link.zone()
        local ok,index=pcall(zone_index,area)
        return area and ok and index or nil
    end})
function M.story_replay.source()
    local from=(state() or ''):match(' from=([0-3?])$')
    return from~='?' and tonumber(from)
end
end,
}
