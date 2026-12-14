-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Escalation (story/escalation/): the tier of one coop save (tier.lua), its page on the SBO menu's Modes
-- tab (ui/page.lua, export escalation_page) and sbo escalation. The runtime ticks M.escalation every 250 ms.
-- world.raids and fight.classes read M.escalation.tier(), fight.classes missions() too. Both give nil while escalation
-- is closed, off a coop save, in Online and after sbo off, so nothing changes there.
-- The page shows only while world.raids is on and SP with its SBO mode is installed (online.modes.sp's answer). It needs
-- no raid line of SP, as the Raid bosses page does: the raid zones have their own bosses.
-- One file a save, sbo-escalation-<SteamID>-<coop index>.txt. A v1 file is kept beside it as <the same>.old.txt.
-- The story is finished when the New Game+ count is above 0 (link.cycles()) or the achievement Nest_Ending is completed
-- (the native status line ending=0|1, native/src/story/escalation/ending.h; no line: not read).
-- The story missions are the status line missions=<14 digits or -> (native/src/story/escalation/missions.h).
-- A mission counts only while world tiers run at this save's tier or above (M.tiers.base(): the host's on a guest).
-- In a replay save (story.replay, read through M.story_replay.source()) the key is that of the save it came from. One
-- that names no save counts for nobody: no key.
return {
uses={'world.raids','online.modes.sp','story.replay','fight.tiers'},
exports={'escalation','escalation_page'},
new=function(M)
local log=function(m) M.print('[SBO][ESC] '..tostring(m)..'\n') end
local Tier=require('story.escalation.tier')
local me=require('core.where').me
local function status() return '\n'..(M.link and M.link.status() or '') end
local function hidden() return M.off==true or M.online()==true end
-- The coop index of this save, in a replay save that of the save it was made from. nil or false: none.
local function slot()
    local from=M.story_replay.source()
    if from~=nil then return from end
    return tonumber((M.slot_line() or ''):match('^slot=coop index=(%d+)') or '')
end
-- This save's key: the SteamID and the coop index. Then whether a replay save made from it is loaded.
local function key()
    if hidden() or not M.sbo_slot('sbo escalation') then return nil end
    local id,index=status():match('\nmod=[^\r\n]* steamid=([1-9]%d*)'),slot()
    if not (id and index) then return nil end
    return id..'-'..index,M.story_replay.source()~=nil
end
local function file(k) return 'sbo-escalation-'..k..'.txt' end
-- The New Game+ count and the achievement, each nil when not read.
local function reads()
    local mine=M.link and M.link.cycles()
    return mine and mine.count,status():match('\nending=([01])')
end
local PLACES='\nmissions=('..('[012]'):rep(14)..')'
local tier=Tier.new({
    save=key,
    read=function(k)
        local text,_,code=M.link.read_file(file(k))
        if text then return text end
        if code and code~=2 then return nil,true end -- 2: there is none.
        -- A write that stopped between its remove and its rename (core/link.lua's put) left the whole text here.
        local beside,_,held=M.link.read_file(file(k)..'.tmp')
        if not beside and held and held~=2 then return nil,true end
        return Tier.parse(beside) and beside or nil
    end,
    write=function(k,text) return M.link.write_file(file(k),text)==true end,
    keep=function(k,text) return M.link.write_file(file(k..'.old'),text)==true end, -- .old.txt: an install keeps sbo-*.txt
    missions=function() return (M.link.status() or ''):match(PLACES) end,
    cycle=function() return (reads()) end,
    low=function(n) return (M.tiers.base() or 0)<n end,
    finished=function()
        if not me() then return nil end
        local count,ending=reads()
        if (count or 0)>0 or ending=='1' then return true end
        if count and ending then return false end
        return nil
    end,
    say=function(id,...)
        local a=table.pack(...)
        M.tell(function(w) return w.escalation[id]:format(table.unpack(a,1,a.n)) end)
    end,
    clock=os.clock,log=log,
})
M.escalation=tier
-- The game's title of mission i in the player's language: the TitleName of its QuestTable row (build 26123051), the
-- story's end by that of its last chapter, Quest_Epic_14_1 to _3 (one title). Kept once found: names[words][i].
local QUESTS='/Game/Local/Localize/QuestStringTable.QuestStringTable'
local names={}
local function name(i)
    local words=M.words()
    local of=names[words] or {}
    names[words]=of
    of[i]=of[i] or M.game_words(('Quest_Epic_%02d%s_Title'):format(i,i==14 and '_1' or ''),QUESTS)
    return of[i]
end
local raids,sp=require('main.loader').get(M,'world.raids','raid'),require('main.loader').view(M,'sp')
M.escalation_page=require('story.escalation.ui.page').new({tier=tier,clock=os.clock,name=name,slot=slot,
    hidden=function() return hidden() or not (raids() and sp.installed()==true) end})
return require('story.escalation.commands').new({tier=tier,reads=function()
    local count,ending=reads()
    local from=M.story_replay.source()
    return 'New Game+ count '..(count or 'not read')..', ending '..(ending or 'not read')..', '
        ..(status():match('\n(missions=[^\r\n]*)') or 'missions not read')
        ..(from==nil and '' or ', a replay of '..(from and 'coop save '..from or 'an unknown save'))
end})
end,
}
