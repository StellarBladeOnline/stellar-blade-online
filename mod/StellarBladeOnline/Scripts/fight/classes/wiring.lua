-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Classes (fight/classes/): one class a save, chosen on the class page (ui/page.lua, export
-- classes_page, on the SBO menu's Modes tab) or with sbo class pick. Classes work on a coop save, alone or in a Coop
-- session, never on the player's own saves or in Online: the SBO server decides there.
-- The choice is one file a coop save, sbo-class-<SteamID>-<coop index>.txt. classes (choice.lua) answers state() for
-- the other modules. The tools have their data (classes.lua) and their table rows (rows/rows.lua, export class_rows,
-- with the native link only: main/pass.lua asks them at the title and ticks them).
-- classes.use(i) uses tool i of the class (tools/use.lua) and says a refusal on screen. main/pass.lua runs
-- classes.tick for the cooldowns (tools/cooldown.lua) while SBO is on. The tools are off in a race, a match lobby, the
-- SBO lobby and the PvP test, with SBO's rifle out and on the bike. They run in raids, world tiers, Survival Protocol
-- and Night Operation. The tier band is the highest of world tiers', the raid boss's and the Survival Protocol run's.
-- A module of these that is off answers nothing, so it bars nothing and has no tier.
-- classes.open(device, held) opens the class wheel (ui/wheel.lua) and says a refusal on screen. It refuses and closes
-- where the tools are off, while EVE is down and in a cutscene. Whether a wheel is up: M.wheel.is_open().
-- The grenade button held opens it too (wheel/button.lua): classes.tick asks the native part for the button where the
-- tools are on, main/frame.lua runs classes.frame each frame. With no class or with SBO's UI off the button is the
-- game's.
return {
uses={'fight.gunmode','fight.tiers','online.lobby','online.modes.race','online.modes.sp','world.raids'},
exports={'classes','classes_page','class_rows'},
new=function(M)
-- This save's key: the SteamID and the coop index; nil and why where classes are off.
local function save()
    if M.off then return nil,M.OFF end
    if not M.link then return nil,'link' end
    if M.online() then return nil,'online' end
    local index=(M.slot_line() or ''):match('^slot=coop index=(%d+)')
    if not index then return nil,'save' end
    local id=('\n'..(M.link.status() or '')):match('\nmod=[^\r\n]* steamid=([1-9]%d*)')
    if not id then return nil,'link' end
    return id..'-'..index
end
local function file(key) return 'sbo-class-'..key..'.txt' end
local U=require('core.unreal')
local log=function(m) M.print('[SBO][CL] '..tostring(m)..'\n') end
local Player,Effect=require('core.player'),require('core.effect')
local Classes=require('fight.classes.classes')
local FIGHT=3000 -- cm: an engaged enemy that near is a fight (the SBO menu's, main/ui.lua).
local use
M.classes=require('fight.classes.choice').new({
    save=save,
    read=function(key) return (M.link.read_file(file(key))) end,
    write=function(key,text) return M.link.write_file(file(key),text) end,
    cooling=function() return use.cooling() end,
    -- Read at a choice only. An EVE who cannot be read bars nothing.
    fighting=function()
        local read,yes=pcall(function() return Player.engaged(Player.her(),FIGHT) end)
        return read and yes==true
    end,
})
local Page=require('fight.classes.ui.page')
M.classes_page=Page.new(M.classes)
-- The Mending field's shows, loaded off the frame: its first use of a session gave a 280 ms frame (classes.lua).
if M.link then require('core.keep').want(Classes.SHOWS) end
M.class_rows=M.link and require('fight.classes.rows.rows').new({log=log,
    status=function() return M.link.status() end,ask=function(line) return M.ask(line)() end}) or nil
local NEAR=30 -- Metres within which an enemy of world tiers sets the band.
local BODY=3  -- Metres added to a tool's range: SB measures to an enemy's side (TargetFilterRadius, 2.91 m at most).
-- The native status text. The tools read the link only past state(), which needs it.
local function status() return '\n'..(M.link.status() or '') end
-- Her life state on the engine line: 2 (Coma) to 5 (Destroy) is down, as gun mode reads it.
local function down(text) return text:match('\nengine=[^\r\n]* bike_life=[2-5]%f[%D]')~=nil end
-- Whether EVE cannot use a tool: she is down or in a cutscene (fight.classes' copy of main/ui.lua's cutscene read).
local function away(text)
    if down(text) then return true end
    local theater=text:match('theater=(%S+)') -- '-' plays too: its name was not read.
    if theater and theater~='none' and theater~='fault' then return true end
    local read,held=pcall(function() return Player.her():IsAttachedToLevelSequenceWithoutPlayable()==true end)
    return read and held
end
local button
local cooldown=require('fight.classes.tools.cooldown').new({clock=os.clock,paused=M.logic_paused})
use=require('fight.classes.tools.use').new({state=M.classes.state,cooldown=cooldown,log=log,
    taken=function() end, -- No node yet: no file holds them.
    rows=function() return M.class_rows.ready()==true end,
    barred=function()
        local match=M.link.match() -- Score attack, the Doro races and the PvP modes: one match lobby each.
        if match and match.state~='searching' or M.race.armed()==true or M.sbo.in_lobby()==true
            or status():find('\nfight=%a+ mode=pvp ') then return 'mode' end
        if M.gun.out()==true then return 'rifle' end
        if M.riding()==true then return 'bike' end
    end,
    target=function()
        local text=status()
        if away(text) then return nil end
        return Effect.target(text)
    end,
    enemy=function(metres) return Player.enemy(Player.her(),(metres+BODY)*100) end,
    locked=function(metres) return button.locked(metres) end, -- From side to side already: no BODY.
    tier=function()
        local tier=math.max(M.tiers.near(NEAR) or 0,M.raid.tier() or 0)
        if M.sp_party.in_run()==true then tier=math.max(tier,M.sp_party.tier() or 6) end -- Unread: the shortest.
        return tier
    end,
    linked=function() return M.link~=nil and M.link.others()>0 end,
    apply=Effect.apply})
-- Why no tool may be used where EVE is, or nil and the class.
local function off()
    local why,id=use.off()
    if why then return why end
    if away(status()) then return 'eve' end
    -- Off until the mod reloads: the kit's UI, or a wheel that did not build (main/ui.lua's stub answers nothing).
    if M.kit.off() or M.wheel.is_open()==nil then return 'wheel' end
    return nil,id
end
-- A grenade's name in the player's language, from the game's item names. Looked up once a language: names[words].
local names={}
local function named(alias)
    local words=M.words()
    local of=names[words] or {}
    names[words]=of
    if of[alias]==nil then
        of[alias]=U.game_text('Item_'..alias..'_Name','/Game/Local/Localize/ItemStringTable.ItemStringTable') or false
    end
    return of[alias] or nil
end
button=require('fight.classes.wheel.button').new({native=function(name)
        if not (M.link and M.folder) then return nil,'no native part' end
        return package.loadlib(M.folder..'\\StellarBladeOnline.dll',name)
    end,
    ask=function(line) return M.ask(line)() end,status=function() return M.link and status() or '' end,off=off,
    page=function() return (M.pause_page()) end,open=function(device,held) return M.classes.open(device,held) end,
    named=named,clock=os.clock,log=log})
local wheel=require('fight.classes.ui.wheel').new({wheel=function() return M.wheel end,words=M.words,left=use.left,
    log=log,off=off,use=function(i) return M.classes.use(i) end,grenades=button.grenades,grenade=button.grenade})
function M.classes.tick()
    use.tick()
    wheel.tick()
    button.tick()
end
M.classes.frame=button.frame
function M.classes.open(device,held)
    local ok,why=wheel.open(device,held)
    if not ok then M.tell(function(w) return Page.why(w.classes,why) end) end
    return ok,why
end
function M.classes.use(i)
    local ok,why,n=use.use(i)
    if not ok then M.tell(function(w) return Page.why(w.classes,why,n) end) end
    return ok,why,n
end
return require('fight.classes.commands').new({state=M.classes.state,pick=M.classes.pick,use=M.classes.use,
    open=function() return M.classes.open('key') end,left=use.left,band=use.band,fix=use.fix,ready=use.ready,
    button=button.line,rows=function() return M.class_rows~=nil and M.class_rows.ready()==true end})
end,
}
