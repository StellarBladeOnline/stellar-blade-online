-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Gun mode's wiring (fight/gunmode/): the NIKKE rifle in EVE's hands, logging [GM] lines; sbo gun [status].
-- Gun mode reads its own gun_ lines of sbo-settings.txt. main/frame.lua ticks it each frame. sbo off stops it
-- (main/commands.lua). Its notices and its reticle words come in the menu's words (ui/text.lua's gun). The bike asks
-- out() before it starts. gunshot() -> the count of her shots and reloads, the last one's clip name: online.mmo replays
-- them on her realm body.
return {
uses={},
exports={'gun','gunrounds','gunshot','gunmode_wheel'},
new=function(M)
local function log(m) M.print('[SBO][GM] '..tostring(m)..'\n') end
-- No round store: the magazines are 6b095696's free ones (fight/gunmode/ammo.lua). fight/gunmode/nikke.lua and
-- rows.lua (SB's Bullet_Nikke as the rifle's rounds) are not started: main.lua's gunrounds stays nil.
M.gunrounds=nil
-- The SBO menu's HUD entry (ui/kit/menu_hud.lua's lead(), the runtime's M.menu_hud): HUD units it takes at the start of
-- the entry row, so gun mode's entry starts right of it. nil without the Steam link or before it is placed: gun mode's
-- own spot.
M.gun=require('fight.gunmode.mode').new({log=log,folder=M.folder,words=M.words,
    lead=function() local h=M.menu_hud; return h and h.lead and h.lead() or nil end,
    notice=function(key) M.tell(function(w) return w.gun[key or 'rebuilding'] end) end,
    -- EVE down: her life state on the native status line (gun_life=, fight/gunmode/life_worker.inc), 2 (Coma) to 5
    -- (Destroy), read on any save. Her body's timer moves 3 (Dead) on to 4 and 5 while the death screen waits. false
    -- without it, nil when the read was refused.
    fallen=function()
        if M.link==nil then return false end
        local status=M.link.status()
        if not status then return nil end
        local line=('\n'..status):match('\nengine=([^\r\n]*)')
        return line~=nil and line:match(' gun_life=[2-5]%f[%D]')~=nil
    end,
    -- An SB menu held while the world runs on (no_pause: the link's nopause_held). false without the Steam link.
    held=function() return M.link~=nil and M.link.menu_held() end,
    -- The HUD entry's hook on SB's HUD Construct (fight/gunmode/ui/dpad.lua), once a Lua load (d2de021b). It raises
    -- when UE4SS cannot hook the function. The hook stays registered while the module is off.
    hook_hud=function(path,cb)
        RegisterHook(path..':Construct',function(ctx)
            if M.off_modules['fight.gunmode'] then return end
            cb(ctx)
        end)
    end})
M.gun.start()
M.gunshot=function() return M.gun.shots() end
-- A new controller (map load, death, camp warp) resets gun mode: its tick notices it on the game thread
-- (fight/gunmode/mode.lua). No NotifyOnNewObject: its callback runs Lua on the thread that builds the object.
-- The function wheel's entry (main/functions.lua gathers it): the tap's toggle, run as sbo gun.
M.gunmode_wheel=require('fight.gunmode.ui.wheel').new({run=function(...) return M.run(...) end})
return require('fight.gunmode.commands').new(function() return M.gun end)
end,
}
