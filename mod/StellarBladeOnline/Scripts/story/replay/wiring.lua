-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of the story replay (story/replay/): sbo replay eidos7, as the export story_replay. online.partner's
-- sbo replay hands eidos7 to it, since a console word has one owner. The rest is the native part's: the save, its
-- write and the quest it asks for once EVE stands in the mission's area (native/src/story/replay/).
-- story.escalation and fight.classes read M.story_replay.source(): the coop save (0 to 3) the replay save in play came
-- from. false while that is not known, so it counts for nobody. nil when no replay save is in play.
-- story.adam asks M.story_replay.has_start(mission) before it starts or joins one. It calls online(mission, on, run)
-- once the SBO server started the run: her state read again (online.entry's entry_home), then the Online save written
-- again as that mission's start and reloaded from the zone EVE stands in (the link's engine line names it).
-- story.escalation arms the mission save of her open run (keep, keep_off, saved) and loads the host's mission after a
-- join (online(mission, on, run)). Adam's Resume calls resume(mission). held() is true while SB's ending screen is over
-- on the Online save and the native part holds the game there (native/src/story/replay/ending_guard.h): she goes home
-- from it. credits() lets SB's own close work on the credits after an ending (credits.lua): story.escalation's tick calls
-- it.
return {
uses={'online.entry'},
exports={'story_replay'},
new=function(M)
local function state() return ('\n'..(M.link and M.link.status() or '')):match('\n(replay=[^\r\n]*)') end
local function saved() return ('\n'..(M.link and M.link.status() or '')):match('\n(mission_save=[^\r\n]*)') end
local function starts() return ('\n'..(M.link and M.link.status() or '')):match('\nmission_starts=([01]+)') end
-- story.replay's copy of online/entry/engine.lua's zone_index: an FName's index, or nil when this game run has not made
-- the name. Then the FName's number: 1 more than the last _<digits> of the text, which SB keeps out of the name
-- (0x142953420: at most 10 digits, no leading 0). 0 without one. The native guard compares both with the client's zone.
local function zone_index(alias)
    local U=require('core.unreal')
    local n=U.value_of(FName(alias,EFindName.FNAME_Find))
    local index=n:GetComparisonIndex()
    if not index or index==0 or U.text(n):lower()~=alias:lower() then return nil end
    local digits=alias:match('^.+_(%d+)$')
    if not digits or #digits>10 or #digits>1 and digits:sub(1,1)=='0' then return index,0 end
    return index,math.tointeger(tonumber(digits))+1
end
local entry_home=require('main.loader').get(M,'online.entry','entry_home')
M.story_replay=require('story.replay.commands').new({ask=M.ask,tell=M.tell,clock=os.clock,saved=saved,starts=starts,
    online=function() return M.online() end,state=state,
    fresh=function(on)
        local home=entry_home()
        if not (home and home.fresh) then return false,'online.entry is off' end
        return home.fresh(on)
    end,
    session=function()
        if not M.link then return false end
        local mode=M.link.mode()
        return mode=='host' or mode=='guest' or M.link.chatting()~=nil
    end,
    coop=function() return (M.slot_line() or ''):find(' saves=coop$')~=nil end,
    zone=function()
        if not M.link then return nil end
        local _,area=M.link.zone()
        local ok,index,number=pcall(zone_index,area)
        if ok then return index,number end
    end})
function M.story_replay.source()
    local from=(state() or ''):match(' from=([0-3?])$')
    return from~='?' and tonumber(from)
end
local credits=require('story.replay.credits').new({
    won=function() return ('\n'..(M.link and M.link.status() or '')):find('\nmissions=%d%d%d%d%d%d%d%d%d%d%d%d%d?%d?2')~=nil end,
    all=function() return FindAllOf('SBCommonCreditWidget') end,
    log=function(line) M.print('[SBO][REPLAY] '..line..'\n') end})
M.story_replay.credits=credits.tick
function M.story_replay.held()
    return ('\n'..(M.link and M.link.status() or '')):find('\nmission_end=held',1,true)~=nil
end
end,
}
