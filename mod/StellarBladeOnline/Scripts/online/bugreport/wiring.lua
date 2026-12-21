-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Bug reports (online/bugreport/): online/bugreport/report.lua over the mod's folder and UE4SS's (two
-- folders above it, as main/base.lua finds UE4SS-settings.ini) and its form (online/bugreport/ui/form.lua), set as the
-- export bugreport: preview(reason, description), send(), last(), last_run(), reasons (the reason ids; their names are
-- T.<language>.bugreport.reasons), form (the pause menu's Online page shows it: main/input.lua; the SBO menu's Help
-- page too: main/ui.lua), pad(word) (the pad's words while its description is typed), typing() (true while it is typed:
-- main/keys.lua) and, after the build step box (main/ui.lua, after the SBO menu), box (its text box on the SBO menu:
-- online/bugreport/ui/hub_box.lua). While the description is typed the form calls the native part's sbo_pause_typing
-- each frame (ui/pause_tab.h: Q and E do not switch the pause menu's tab then). sbo bugreport. Its one late read, at
-- call time: online.entry's entry_api (the SBO server's API client; nil while that module is off or before its build
-- step: the send is refused with the unavailable word). With the Steam link, after a cut run (last_run 'cut'), a loop
-- on the game thread says once, in a world with our HUD, the notice that offers the form. Log lines start with
-- [SBO][BR].
local Report=require('online.bugreport.report')
local Form=require('online.bugreport.ui.form')
return {
uses={'online.entry'},
exports={'bugreport'},
new=function(M)
local folder=M.folder
local ue4ss=folder and folder:match('^(.*)[\\/][^\\/]+[\\/][^\\/]+$')
local report=Report.new({
    where=function(name)
        if name=='UE4SS.log' then return ue4ss and ue4ss..'\\'..name end
        return folder and folder..'\\'..name
    end,
    api=require('main.loader').get(M,'online.entry','entry_api'),
    status=function() return M.link and M.link.status() end,
    title=function() return M.at_title==true end,
    write=function(name,text) return M.link~=nil and M.link.write_file(name,text)==true end,
    remove=function(name) if folder then os.remove(folder..'\\'..name) end end,
    words=M.words,
    tell=M.tell,
    clock=os.clock,
    log=function(line) M.print('[SBO][BR] '..tostring(line)..'\n') end,version=M.VERSION})
-- An older DLL without the export: no hold (Q and E may switch the tab while she types).
local hold=folder and package and package.loadlib
    and package.loadlib(folder..'\\StellarBladeOnline.dll','sbo_pause_typing') or nil
if type(hold)~='function' then hold=nil end
local form=Form.new({report=report,reasons=Report.REASONS,words=M.words,version=M.VERSION,game=Report.GAME,
    clock=os.clock,hold=hold and function() hold() end})
M.bugreport={preview=report.preview,send=report.send,last=report.last,last_run=report.last_run,
    reasons=Report.REASONS,form=form,pad=form.pad,typing=form.typing}
if M.link then
    local crash=Form.crash({run=report.last_run,ready=function() return M.hud_shown==true end,tell=M.tell,
        log=function(line) M.print('[SBO][BR] '..line..'\n') end})
    if not crash() then -- Due: looked at once a second, on the game thread, until said.
        LoopInGameThreadWithDelay(1000,function()
            if M.off_modules['online.bugreport'] then return true end
            if M.off then return true end
            return crash()
        end)
    end
end
return require('online.bugreport.commands').new({report=report})
end,
build={
-- The form's text box on the SBO menu's Help page, over the menu's groups.
box=function(M,Ui) -- Ui unused: the shape of a build step.
    M.bugreport.box=require('online.bugreport.ui.hub_box').new({kit=M.kit,form=M.bugreport.form,words=M.words})
end,
},
}
