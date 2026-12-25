-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Difficulty (story/escalation/): the difficulty tier of one coop save (tier.lua), its page on the SBO
-- menu's Modes tab (ui/page.lua, export escalation_page) and sbo difficulty. The runtime ticks M.escalation every 250 ms.
-- fight.tiers, fight.scaling, fight.enemies, world.raids and fight.classes read M.escalation.tier(), fight.classes
-- missions() too. open(i), done_at(i,t), ever_done(i), top() and name(i) are for the modules that open missions and
-- areas. A coop save has tier 1 at least. tier() and missions() give nil off a coop save, in Online, after sbo off and
-- while the file cannot be read, so nothing changes there. The same holds for open, done_at, ever_done and top.
-- name(i) answers there too: the game's title of mission i or SBO's name for it.
-- The page shows only while world.raids is on and SP with its SBO mode is installed (online.modes.sp's answer). It needs
-- no raid line of SP, as the Raid bosses page does: the raid zones have their own bosses.
-- One file a save, sbo-escalation-<SteamID>-<coop index>.txt. An old file (a v1 file, the file of the game before a new
-- game in that slot) is kept beside it as <the same>.old.txt, or .old2.txt to .old9.txt when that one is there.
-- The New Game+ count is link.cycles()'s, read only while EVE is in the world. The story missions are the status line
-- missions=<15 digits or -> (native/src/story/escalation/missions.h). On a coop save its places 13 to 15, the finales,
-- are each the native ending= read (native/src/story/escalation/ending.h), which sbo difficulty shows too. On the
-- Online save each finale reads its own quest.
-- Above tier 1 a mission counts only while world tiers run at this save's tier or above (M.tiers.base(): the host's on
-- a guest). Tier 1 is the game's own enemies: nothing fights below it.
-- On the Online save the SBO server keeps the mission record of the played character (online.lua, through
-- online.entry's entry_api): tier(), state(), open(i), done_at(i,t), ever_done(i) and top() answer from it there;
-- missions() stays nil (the server grants mission XP). start(i, t, done) asks the server to start mission i at tier t
-- (Adam's Start row); framing() and mark_framing() keep Adam's framing line heard. An SBO server without these routes
-- leaves them nil in Online, as before. Once the server marked the mission in play done, she is brought back to SBO
-- Xion (online.entry's entry_home), while quiet() finds nothing that holds her. The host tells his members with a mode
-- line. result() and result_seen(run) give the result of that mission for a results page. The notice of the done is not
-- said while story.adam's shows_results() answers true: his page shows it.
-- In a replay save (story.replay, read through M.story_replay.source()) the key is that of the save it came from. One
-- that names no save counts for nobody: no key.
return {
uses={'world.raids','online.entry','online.modes.sp','story.replay','fight.tiers','story.adam'},
exports={'escalation','escalation_page'},
new=function(M)
local log=function(m) M.print('[SBO][ESC] '..tostring(m)..'\n') end
local Tier=require('story.escalation.tier')
local Missions=require('story.escalation.missions')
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
    if hidden() or not M.sbo_slot('sbo difficulty') then return nil end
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
local PLACES='\nmissions=('..('[012]'):rep(Missions.COUNT)..')%f[^012]' -- Never the first 15 of a longer line.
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
    -- The first of .old.txt and .old2.txt to .old9.txt that is not there: an older one is never written over. An install
    -- keeps sbo-*.txt.
    keep=function(k,text)
        for i=1,9 do
            local name=file(k..'.old'..(i>1 and i or ''))
            local _,_,code=M.link.read_file(name)
            if code==2 then return M.link.write_file(name,text)==true end -- 2: there is none.
        end
        return false
    end,
    missions=function() return (M.link.status() or ''):match(PLACES) end,
    cycle=function() return me() and (reads()) or nil end,
    low=function(n) return n>1 and (M.tiers.base() or 0)<n end, -- fight.tiers' stub gives nil while it is off.
    -- mission: the tier and the missions done there; raised: the new tier. Each tier by its name.
    say=function(id,n,done)
        M.tell(function(w)
            local e=w.escalation
            if id=='raised' then return e.raised:format(w.difficulty[n],n) end
            return e.mission:format(w.difficulty[n],done)
        end)
    end,
    clock=os.clock,log=log,
})
-- The Online save's mission record, with mid-mission play: story.replay's mission save and missions' starts. Also the
-- Coop session (core/link.lua: the host's members past the handshake, or the host's SteamID on a member).
local story_replay=require('main.loader').get(M,'story.replay','story_replay')
local function replay(k,...)
    local r=story_replay()
    if r and r[k] then return r[k](...) end
    return false,'story.replay is off'
end
local function session()
    local link=M.link
    local h=link and link.host()
    if not h then return nil end
    if link.mode()~='host' then return {host=false,id=h.id} end
    local ids={}
    for _,m in ipairs(link.members() or {}) do if m.linked and not m.lost then ids[#ids+1]=m.id end end
    return {host=true,members=ids}
end
local view=require('main.loader').view
local sp_party,sp_world=view(M,'sp_party'),view(M,'sp_world')
-- Whether nothing holds her where she is, for the way home: true, or false and what does. A scene and EVE down are
-- fight.classes' copy of main/ui.lua's cutscene read. M.hud_shown: a world is loaded and neither photo mode is on.
-- After an ending (story.replay's held()) the last film stays paused for ever. Only the save, a Survival Protocol run,
-- a warp, an open SBO menu and, in a Coop session, a menu of SB's (menu_held) hold her then.
local Player=require('core.player')
local NEAR=3000 -- cm: an engaged enemy that near is a fight (the SBO menu's, main/ui.lua).
local function held() return replay('held')==true end
local function quiet()
    if M.off==true or not (M.slot_line() or ''):find('^slot=online ') then
        return false,'the Online save is not in play'
    end
    if sp_party.in_run()==true or sp_world.busy() then return false,'Survival Protocol runs' end
    local engine=status():match('\nengine=([^\r\n]*)') or ''
    local over=held()
    if not (over or M.hud_shown==true) or not engine:find(' warp=idle',1,true) then
        return false,'a load or photo mode'
    end
    if M.kit.menu_held(true) or M.open_screen() then return false,'a menu is open' end
    if over then return true end
    if engine:match(' bike_life=[2-5]%f[%D]') then return false,'EVE is down' end
    local theater=engine:match(' theater=(%S+)') -- '-' plays too: its name was not read.
    if theater and theater~='none' and theater~='fault' then return false,'a scene plays' end
    if M.kit.paused(true) then return false,'a menu is open' end
    local read,why=pcall(function()
        local her=Player.her()
        return her:IsAttachedToLevelSequenceWithoutPlayable()==true and 'a scene holds EVE'
            or Player.engaged(her,NEAR) and 'a fight'
    end)
    if not read then return false,'EVE was not read' end
    return not why,why or nil
end
local WORD=require('story.escalation.online').WORD
local online=require('story.escalation.online').new({api=require('main.loader').get(M,'online.entry','entry_api'),
    missions=function() return status():match(PLACES) end,
    tell=M.tell,log=log,clock=os.clock,
    saved=function() local r=story_replay() return r and r.saved and r.saved() or nil end,
    keep=function(c,run,step,mission) return replay('keep',c,run,step,mission) end,
    keep_off=function() return replay('keep_off') end,
    load=function(mission,on,run) return replay('online',mission,on,run) end,
    session=session,quiet=quiet,held=held,shows=function() local f=M.adam.shows_results return f and f() end,
    home=require('main.loader').get(M,'online.entry','entry_home'),
    send=function(run) return M.link.mode_line(WORD,run) end,
    heard=function() return M.link and M.link.take_mode(WORD) end})
local function here() return M.off~=true and M.online()==true end
local escalation={}
for _,k in ipairs({'tier','state','open','done_at','ever_done','top'}) do
    escalation[k]=function(...) if here() then return online[k](...) end return tier[k](...) end
end
function escalation.missions() if not here() then return tier.missions() end end
function escalation.tick()
    tier.tick()
    if not here() then return end
    replay('credits') -- SB's credits after an ending can be closed.
    online.tick()
end
function escalation.start(i,t,done)
    if not here() then return false,'online' end
    return online.start(i,t,done)
end
function escalation.framing() if here() then return online.framing() end end
-- Mid-mission play, in Online only: her open run, whether its mission save resumes, the host's invite, the host's run
-- she plays, the result of the mission she came home from and its seen, give up and join (each true once asked, or
-- false and why).
for _,k in ipairs({'run','resumable','invite','member','result','result_seen'}) do
    escalation[k]=function(...) if here() then return online[k](...) end end
end
for _,k in ipairs({'giveup','join'}) do
    escalation[k]=function(done)
        if not here() then return false,'online' end
        return online[k](done)
    end
end
function escalation.mark_framing() if here() then online.mark_framing() end end
M.escalation=escalation
-- The game's title of mission i in the player's language where one whole quest is the mission: the TitleName key of
-- its QuestTable row (build 26123051). The parts of a quest and the finales have none: the page shows SBO's name. Kept
-- once found: names[words][i].
local QUESTS='/Game/Local/Localize/QuestStringTable.QuestStringTable'
local TITLES={[4]='Quest_Epic_04_Title',[8]='Quest_Epic_08_Title',[9]='Quest_Epic_Hidden',
    [12]='Quest_Epic_12_Title'} -- Quest_Epic_Hidden's title key has no _Title.
local names={}
local function name(i)
    if not TITLES[i] then return nil end
    local words=M.words()
    local of=names[words] or {}
    names[words]=of
    of[i]=of[i] or M.game_words(TITLES[i],QUESTS)
    return of[i]
end
-- The name of mission i in the player's language, the game's title where there is one.
tier.name=function(i) return name(i) or M.words().escalation.names[i] end
escalation.name=tier.name
local raids,sp=require('main.loader').get(M,'world.raids','raid'),require('main.loader').view(M,'sp')
M.escalation_page=require('story.escalation.ui.page').new({tier=tier,name=name,slot=slot,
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
