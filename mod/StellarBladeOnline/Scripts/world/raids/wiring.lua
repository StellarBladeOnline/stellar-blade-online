-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of raid bosses (world/raids/): SP's raid lines fought for Beta Seeds through online.modes.sp's sp_raid
-- export (its ledger, its way out of SBO Xion and its arena trip). Without SP installed the page has no raid, the kiosk
-- shows no hint and the flow writes nothing.
-- main/pass.lua ticks M.raid every 250 ms and asks M.raid_kiosk.hint for the menu's hint. main/keys.lua and
-- main/input.lua ask M.raid_kiosk.press before they open the normal menu. The page (ui/page.lua, export raid_page) is a
-- page on the SBO menu's Modes tab while SP has raid lines or a sword glow is unlocked. sbo raid is
-- commands.lua's. The open-world raid zones (zones/flow.lua) tick right after M.raid, under its fault guard, then the
-- raid boss's colour (zones/paint.lua, its mark from the raid line's ch= through zones/look.lua; sbo off gives the boss
-- its own look back). The glow of EVE's sword for a raid tier beaten (glow/) ticks before them all: their fault never
-- leaves it on. Its export raid_glow gives online.partner the values it wrote.
-- story.escalation's difficulty tier is read through M.escalation. A coop save has tier 1 (Dawn) at least. Without that
-- module, or while its file cannot be read, it is nil and the zones run as they do without it. No kill raises it.
-- Grade points (grades.lua), one wallet a coop save in sbo-raid-grades-<steamid>-<index>.txt: each raid kill pays them
-- with its seeds. Export raid_grades for other modules: have() the points, or nil and why; spend(key, amount) true the
-- first time for that key, or false and why ('already spent' for a key spent before). Off in Online. While this module
-- is off its stub answers nil. A replay save (story.replay) has the wallet of the save it was made from, as
-- fight.classes has its class: one of an unknown save has none.
-- raid_icons(): the map icon data of the zones in open areas (zones/icons.lua), world.areas' area_open read late. With
-- world.areas off its stub gives nil: no area is open, no icon.
-- Nova (nova/), the raid NPC at the kiosk, Online save only: SB's interact button, menu_key or View held at the kiosk
-- starts her talk (kiosk.lua), subtitles only. Her talk box is the export nova_talk (main/base.lua's open_screen gives
-- it the keys), ticked in M.raid.tick. The first talk completes the Wasteland unlock event: nova_met() true once Nova
-- was met on this Steam account (nil while the SteamID cannot be read), for online.tour and world.areas. shortcut: one
-- local file an account, sbo-nova-<SteamID>.txt; it moves to the Online save's ledger with ESC-4 (Q86). Find a party
-- says it is not there yet: no party finder exists (Q28, Q52).
-- The raids of the Online save (online/): picked at Adam (story.adam opens raid_page) or on the Modes tab. The SBO server
-- opens, checks and pays them. The free zones and SP's raids stay off there. raid_page is the page of the save in play.
return {
uses={'online.modes.sp','online.entry','world.maps.sboxion','online.group','story.escalation','fight.classes','story.replay','world.areas'},
exports={'raid','raid_page','raid_kiosk','raid_glow','raid_grades','raid_icons','nova_talk','nova_met'},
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
-- The raid notices in the raids words of ui/text/: near; paid and refund with the amount and the total; capped. The
-- flow's back is the refund: the page's back is the boss's time until it is back. Two more numbers after the notice's
-- own: a kill's grade points and their total, said after it (graded).
local WORD={near='near',paid='paid',back='refund',capped='capped'}
local function tell(id,...)
    local args=table.pack(...)
    M.tell(function(t)
        local text=t.raids[WORD[id]]
        local n=select(2,text:gsub('%%%d*d',''))
        text=text:format(table.unpack(args,1,n))
        if args[n+1] then text=text..' '..t.raids.graded:format(args[n+1],args[n+2]) end
        return text
    end)
end
-- Grade points (grades.lua): the save's key as the glow's below, Online apart, a replay save's that of its source save;
-- the file through a .tmp and a rename.
local Grades=require('world.raids.grades')
local function grade_file(key) return 'sbo-raid-grades-'..key..'.txt' end
local grades=Grades.new({
    save=function()
        if M.online() then return nil,'grade points are off in Online' end
        if not M.slot_line() then return nil,Grades.UNREAD end
        local ok,why=M.sbo_slot('grade points')
        if not ok then return nil,why end
        local id,index=ids()
        if not id or not index then return nil,Grades.UNREAD end
        local from=M.story_replay.source() -- nil: no replay save in play (or story.replay off).
        if from==false then return nil,'a replay save of an unknown save has no grade points' end
        return id..'-'..(from or index)
    end,
    -- nil while the file cannot be read (an error code other than 2, no such file); '' when neither it nor its .tmp
    -- (a rename that failed after the remove) is there.
    read=function(key)
        for _,name in ipairs({grade_file(key),grade_file(key)..'.tmp'}) do
            local text,_,code=M.link.read_file(name)
            if text or code and code~=2 then return text end
        end
        return ''
    end,
    write=function(key,text) return M.link.write_file(grade_file(key),text)==true end,
    log=log,
})
M.raid_grades={have=grades.have,spend=grades.spend}
-- The glow of EVE's sword (glow/glow.lua), on a coop save only.
local U=require('core.unreal')
local function glow_file(key) return 'sbo-raid-glow-'..key..'.txt' end
M.raid_glow=require('world.raids.glow.sword').new({U=U,clock=os.clock,log=log,
    pawn=function() local pc=U.controller() return pc and U.valid(pc.Pawn) end})
local Glow=require('world.raids.glow.glow')
local glow=Glow.new({
    save=function()
        if M.off then return nil,M.OFF end
        if M.online() then return nil,'the sword glow is off in Online' end
        if not M.slot_line() then return nil,Glow.UNREAD end
        local ok,why=M.sbo_slot('the sword glow')
        if not ok then return nil,why end
        local id,index=ids()
        if not id or not index then return nil,Glow.UNREAD end
        return id..'-'..index
    end,
    read=function(key) return (M.link.read_file(glow_file(key))) end,
    write=function(key,text) return M.link.write_file(glow_file(key),text)==true end,
    keys=function() return sp.keys('raid') end,
    sword=M.raid_glow,log=log,
    tell=function(tier) M.tell(function(t) return t.raid_glow.new:format(tier,t.raid_glow.colours[tier]) end) end,
})
-- SP's raid view for both flows: a kill line the ledger took now is shown to the glow too. A fault there stops no pay.
-- owed: the kills whose pay gave no total. The wallet may have changed before the ledger's write failed: the retry then
-- says already paid, the first answer for that kill.
local owed={}
local paying=setmetatable({pay=function(key,amount)
    local total,why,mark=sp.pay(key,amount)
    if not total then
        if key then owed[key]=true end
    elseif why==nil or owed[key] then
        owed[key]=nil
        local fine,e=pcall(glow.paid,key)
        if not fine then log('glow: '..key..': '..tostring(e)) end
    end
    return total,why,mark
end},{__index=sp})
M.raid=require('world.raids.raid').new({
    sp=paying,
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
    grades=grades,
    tier=function() return M.escalation and M.escalation.tier() end,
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
-- The gap rule's rows (zones/gap_rows.lua): asked at the title, ticked with M.raid. Then the rows on EVE
-- (zones/gap.lua), through core/effect.lua's one call. Only once the native part's raidgap batch is in EffectTable and
-- read back as written: no unknown ID is ever asked. main/pass.lua asks the class tools' rows just before them.
local class_rows=require('main.loader').view(M,'class_rows')
local gap_rows=require('world.raids.zones.gap_rows').new({log=log,turn=function() return class_rows.ready()==true end,
    status=function() return M.link and M.link.status() end,ask=function(line) return M.ask(line)() end})
M.raid.title=gap_rows.title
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
    sp=paying,me=me,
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
    tier=function() return M.escalation and M.escalation.tier() end,apply=apply,
    say=function(key) M.tell(function(t) return t.raids[key] end) end,
    paused=function() return M.kit~=nil and M.kit.paused(true) end,
    blink=function() blink.tick(paint.actors()) end,
    grades=grades,
    -- The unpaid zone kill's file, beside raid.lua's: this coop save's own.
    path=function()
        local id,index=ids()
        return M.folder and id and index and M.folder..'\\sbo-raidz-'..id..'-'..index..'.txt' or nil
    end,
    files=require('core.link').files,
})
paint=require('world.raids.zones.paint').new({U=U,
    ctx=function() local pc=U.controller() return pc and pc.Pawn end,clock=os.clock,log=log})
blink=require('world.raids.zones.blink').new({U=U,clock=os.clock,random=math.random,log=log,
    eve=function() local pc=U.controller() return pc and U.valid(pc.Pawn) end})
local home=require('world.raids.zones.home').new({U=U,clock=os.clock,log=log})
local look=require('world.raids.zones.look')
-- Nova's talk (nova/talk.lua) and its box (nova/ui/talk_box.lua), made at the first tick with the kit.
local Player=require('core.player')
local function account()
    return ('\n'..(M.link and M.link.status() or '')):match('\nmod=[^\r\n]* steamid=([1-9]%d*)')
end
local function nova_file(id) return 'sbo-nova-'..id..'.txt' end
M.nova_met=function()
    local id=account()
    if not id then return nil end
    return ((M.link.read_file(nova_file(id))) or ''):find('met=1',1,true)~=nil
end
local FIGHT=3000 -- cm: an engaged enemy that near is a fight (copy of story.adam's, main/ui.lua's).
local function fighting()
    local read,yes=pcall(function() return Player.engaged(Player.her(),FIGHT) end)
    return read and yes==true
end
-- Whether EVE is down or in a cutscene (copy of story.adam's main/ui.lua cutscene read).
local function away()
    local text='\n'..(M.link and M.link.status() or '')
    if text:match('\nengine=[^\r\n]* bike_life=[2-5]%f[%D]') then return true end
    local theater=text:match('theater=(%S+)') -- '-' plays too: its name was not read.
    if theater and theater~='none' and theater~='fault' then return true end
    local read,held=pcall(function() return Player.her():IsAttachedToLevelSequenceWithoutPlayable()==true end)
    return read and held
end
local nova=require('world.raids.nova.talk').new({words=M.words,met=function() return M.nova_met()==true end,
    mark=function()
        local id=account()
        if id then M.link.write_file(nova_file(id),'met=1\n') end
    end,
    party=function() return false,M.words().nova.talk.party_off end, -- No party finder screen exists yet.
    say=M.tell,now=os.clock})
local nova_box=nil
M.nova_talk={is_open=function() return nova_box~=nil and nova_box.is_open() end,
    close=function() if nova_box then nova_box.close() end end,
    stop=function() if nova_box then nova_box.stop() else nova.stop() end end,
    nav=function(w) if nova_box then nova_box.nav(w) end end,
    tick=function()
        if not nova_box and M.kit then
            nova_box=require('world.raids.nova.ui.talk_box').new({kit=M.kit,talk=nova,words=M.words,log=log,
                now=os.clock,fighting=fighting,away=away})
        end
        if M.off then return M.nova_talk.stop() end
        if nova_box then nova_box.tick() end
    end}
-- The raids of the Online save (online/trip.lua).
local get=require('main.loader').get
local entry_home,sboxion=get(M,'online.entry','entry_home'),get(M,'world.maps.sboxion','sboxion')
-- Whether nothing holds her for the way home (a copy of story.escalation's quiet(), its slot and SP reads left out).
-- late: a fight no longer holds her.
local function quiet(late)
    local engine=(M.link and M.link.status() or ''):match('\nengine=([^\r\n]*)') or ''
    if M.hud_shown~=true or not engine:find(' warp=idle',1,true) then return false,'a load or photo mode' end
    if away() then return false,'EVE is down or a scene plays' end
    if M.kit.paused(true) or M.kit.menu_held(true) or M.open_screen() then return false,'a menu is open' end
    if not late and fighting() then return false,'a fight' end
    return true
end
local trip=require('world.raids.online.trip').new({api=get(M,'online.entry','entry_api'),
    out=function(at,name,still,on)
        local h=entry_home()
        if not (h and h.out) then return false,'online.entry is off' end
        return h.out(at,name,still,on)
    end,
    enter=function()
        local x=sboxion()
        if not x then return false,'world.maps.sboxion is off' end
        return x.enter('city')
    end,
    xion='/game/sbo_world/xion_p',me=me, -- world/maps/sboxion/data.lua's D.MAP.
    status=function() return M.link and M.link.status() end,
    ask=function(line) return M.ask(line)() end,
    online=function() -- nil: a load, the title or not read (native/src/game/slot.h's line()).
        local slot=(M.slot_line() or ''):match('^slot=(%a+)')
        if slot=='online' then return true end
        if slot=='coop' or slot=='main' then return false end
    end,
    off=function() return M.off==true end,
    mode=function() return M.link and M.link.mode() end,
    blocked=function()
        -- Just after the load the engine line still has SBO Xion's zone type. A boss asked then goes with the load's end.
        local engine=(M.link and M.link.status() or ''):match('\nengine=([^\r\n]*)') or ''
        if M.hud_shown~=true or not engine:find(' zonetype=1%f[%D]') then return 'a load' end
        if M.photo_state()~='0' then return 'photo mode is on' end
    end,
    elsewhere=function() -- A memory mission plays, or its end still brings her home (story.escalation's).
        local mission=M.link and ('\n'..(M.link.status() or '')):match('\nmission_save=%S+ %d+ %d (%d)')
        local r=M.escalation.result()
        return mission=='1' or r~=nil and r.home==false
    end,
    quiet=quiet,
    rows=function()
        if sp.installed()~=true then return false,'missing' end
        return sp.ready()==true,'no_rows'
    end,
    ever=function(i) return M.escalation.ever_done(i) end,
    title=require('world.raids.zones.title')(os.clock,log),words=M.words,tell=M.tell,log=log,clock=os.clock})
local raid_tick=M.raid.tick
M.raid.tick=function()
    M.nova_talk.tick() -- First: a fault further on never leaves her box holding the input.
    glow.tick()
    raid_tick()
    gap_rows.tick(M.off)
    zones.tick()
    trip.tick()
    if M.off then return paint.stop() end
    local marks=look(M.link and M.link.status())
    if marks then
        paint.tick('on',marks)
        home.tick(paint.actors())
    end
end
local coop_page=require('world.raids.ui.page').new({
    installed=installed,
    list=function() return sp.list() end,
    points=function() return sp.points() end,
    keys=function(prefix) return sp.keys(prefix) end,
    state=M.raid.state,go=M.raid.go,leave=M.raid.leave,
    menu=function() -- The SBO menu's Online tab in place of this page.
        local ok,why,shown,en=M.menu.open('online')
        if why then M.report(ok,why); M.say(shown or why,en) end
    end,
    clock=os.clock,unix=os.time,log=log,glow=glow,grades=grades.have,
})
local online_page=require('world.raids.ui.online_page').new({list=trip.list,state=trip.state,go=trip.go,leave=trip.leave,
    clock=os.clock})
local function page() return M.online() and online_page or coop_page end
M.raid_page={title=function(w) return page().title(w) end,rows=function(w) return page().rows(w) end}
M.raid_kiosk=require('world.raids.kiosk').new({
    me=me,
    installed=installed,
    under_way=function() return M.raid.state().phase~='idle' end,
    open=open,
    nova={shown=function() return M.off~=true and M.online()==true end, -- Nova is Online's.
        open=function()
            local why=not nova_box and 'the UI is not up yet' or not nova.start() and 'her talk is open already'
            if why then M.report(false,why); M.say(why) end
        end},
})
local Icons=require('world.raids.zones.icons')
M.raid_icons=function() return Icons.icons(function(world) return M.area_open(world) end) end
return require('world.raids.commands').new({status=M.raid.status,list=function() return sp.list() end,
    keys=function(prefix) return sp.keys(prefix) end,go=M.raid.go,leave=M.raid.leave,me=me,unix=os.time,
    zones=zones.status,try=zones.try,gap=zones.gap,grades=grades.status})
end,
}
