-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of raid bosses (world/raids/): SP's raid lines fought for Beta Seeds through online.modes.sp's sp_raid
-- export (its ledger, its way out of SBO Xion and its arena trip). Without SP installed the page has no row, the kiosk
-- shows no hint and the flow writes nothing.
-- main/pass.lua ticks M.raid every 250 ms and asks M.raid_kiosk.hint for the menu's hint. main/keys.lua and
-- main/input.lua ask M.raid_kiosk.press before they open the normal menu. The page (ui/page.lua, export raid_page) is a
-- page on the SBO menu's Modes tab while SP has raid lines. sbo raid is commands.lua's. The open-world raid zones
-- (zones/flow.lua) tick right after M.raid, under its fault guard, then the raid boss's colour (zones/paint.lua, its
-- mark from the raid line's ch= through zones/look.lua; sbo off gives the boss its own look back).
-- story.escalation's tier and its raise at a kill are read through M.escalation. Without that module, or while
-- escalation is closed, both are nil and the zones run as they do without it.
return {
uses={'online.modes.sp','online.group','story.escalation'},
exports={'raid','raid_page','raid_kiosk'},
new=function(M)
local print=M.print
local log=function(m) print('[SBO][RAID] '..tostring(m)..'\n') end
local sp=require('main.loader').view(M,'sp_raid')
local me=require('core.where').me
-- This save's SteamID and coop index from the status text, as online.modes.sp reads them; nil off a coop save.
local function ids()
    local raw='\n'..(M.link and M.link.status() or '')
    return raw:match('\nmod=[^\r\n]* steamid=([1-9]%d*)'),raw:match('\nslot=coop index=(%d+)')
end
-- The raid notices in the raids words of ui/text/: near; paid and refund with the amount and the total. The flow's
-- back is the refund: the page's back is the boss's time until it is back.
local WORD={near='near',paid='paid',back='refund'}
local function tell(id,...)
    local args=table.pack(...)
    M.tell(function(t) return t.raids[WORD[id]]:format(table.unpack(args,1,args.n)) end)
end
M.raid=require('world.raids.raid').new({
    sp=sp,
    travel=function(world,x,y,z) return M.travel.spot(world,x,y,z) end,
    me=me,
    status=function() return M.link and M.link.status() end,
    ask=function(line) return M.ask(line)() end,
    off=function() return M.off end,
    slot=function() return M.sbo_slot('sbo raid') end,
    mode=function() return M.link and M.link.mode() end,
    -- Photo mode here. The native part refuses a spawn in a cutscene; SP's run start does the same.
    blocked=function() if M.photo_state()~='0' then return 'photo mode is on' end end,
    path=function()
        local id,index=ids()
        return M.folder and id and index and M.folder..'\\sbo-raid-'..id..'-'..index..'.txt' or nil
    end,
    files=require('core.link').files,
    tell=tell,
    log=log,
    clock=os.clock,
    unix=os.time,
})
-- Opens the menu on the raid page, its cursor on the first row pick is true for; a refusal logged and said.
local function open(pick)
    local ok,why,shown,en=M.menu.toggle('modes',M.raid_page,pick)
    if why then M.report(ok,why); M.say(shown or why,en) end
end
-- SP installed with at least one raid line.
local function installed()
    local list=sp.list()
    return type(list)=='table' and #list>0
end
-- SP installed: its ledger pays the open-world zones, which need no raid line.
local function zoned()
    local list=sp.list() -- No value at all while online.modes.sp is off.
    return type(list)=='table'
end
-- The gap rule's rows (zones/gap_rows.lua): asked at the title, ticked with M.raid. Then the rows on EVE
-- (zones/gap.lua), through core/effect.lua's one call. Only once the native part's raidgap batch is in EffectTable and
-- read back as written: no unknown ID is ever asked.
local gap_rows=require('world.raids.zones.gap_rows').new({log=log,installed=zoned,
    status=function() return M.link and M.link.status() end,ask=function(line) return M.ask(line)() end})
M.raid.title=gap_rows.title
M.raid.zoned=zoned
local Effect=require('core.effect')
local unsaid=nil
local function apply(rows)
    local why='the raidgap rows are not in'
    if gap_rows.ready() then
        local guid,pc=Effect.target(M.link and M.link.status())
        if guid then
            for _,id in ipairs(rows) do Effect.apply(pc,guid,id) end
            unsaid=nil
            return true
        end
        why=pc
    end
    if why~=unsaid then unsaid=why log('raid zone: no gap rule: '..why) end
    return false,'no gap rows on EVE: '..why
end
-- The god spot boss's blink and the boss's colour, made below.
local blink,paint
-- The raid zones: single play on a coop save, never in Online; seeded by this save's SteamID and coop index.
local zones=require('world.raids.zones.flow').new({
    sp=sp,me=me,
    status=function() return M.link and M.link.status() end,
    ask=function(line) return M.ask(line)() end,
    off=function() return M.off end,
    online=function() return M.online() end,
    slot=function() return M.sbo_slot('sbo raid') end,
    mode=function() return M.link and M.link.mode() end,
    blocked=function() if M.photo_state()~='0' then return 'photo mode is on' end end,
    busy=function() return M.raid.state().phase~='idle' end,
    seed=function()
        local id,index=ids()
        return id and index and ((math.tointeger(tonumber(id)) or 0)*8+math.tointeger(tonumber(index)))
    end,
    title=require('world.raids.zones.title')(os.clock,log),words=M.words,
    tell=tell,log=log,clock=os.clock,unix=os.time,
    tier=function() return M.escalation and M.escalation.tier() end,
    beaten=function(tier,key) if M.escalation then return M.escalation.beaten(tier,key) end end,apply=apply,
    say=function(key) M.tell(function(t) return t.raids[key] end) end,
    paused=function() return M.kit~=nil and M.kit.paused(true) end,
    blink=function() blink.tick(paint.actors()) end,
})
local U=require('core.unreal')
paint=require('world.raids.zones.paint').new({U=U,
    ctx=function() local pc=U.controller() return pc and pc.Pawn end,clock=os.clock,log=log})
blink=require('world.raids.zones.blink').new({U=U,clock=os.clock,random=math.random,log=log,
    eve=function() local pc=U.controller() return pc and U.valid(pc.Pawn) end})
local look=require('world.raids.zones.look')
local raid_tick=M.raid.tick
M.raid.tick=function()
    raid_tick()
    gap_rows.tick(M.off)
    zones.tick()
    if M.off then return paint.stop() end
    local marks=look(M.link and M.link.status())
    if marks then paint.tick('on',marks) end
end
M.raid_page=require('world.raids.ui.page').new({
    installed=installed,
    list=function() return sp.list() end,
    points=function() return sp.points() end,
    keys=function(prefix) return sp.keys(prefix) end,
    state=M.raid.state,go=M.raid.go,leave=M.raid.leave,
    menu=function() -- The SBO menu's Online tab in place of this page.
        local ok,why,shown,en=M.menu.open('online')
        if why then M.report(ok,why); M.say(shown or why,en) end
    end,
    clock=os.clock,unix=os.time,log=log,
})
M.raid_kiosk=require('world.raids.kiosk').new({
    me=me,
    installed=installed,
    under_way=function() return M.raid.state().phase~='idle' end,
    open=open,
})
return require('world.raids.commands').new({status=M.raid.status,list=function() return sp.list() end,
    keys=function(prefix) return sp.keys(prefix) end,go=M.raid.go,leave=M.raid.leave,me=me,unix=os.time,
    zones=zones.status,try=zones.try,gap=zones.gap})
end,
}
