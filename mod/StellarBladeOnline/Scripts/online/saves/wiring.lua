-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The coop saves' wiring (online/saves/): the coop saves' question on the title screen and their commands. The crash
-- reports' question (online.crash) shows before it: its front takes the keys first. Off, its stub gives nothing.
return {
uses={'online.crash'},
exports={'saves_ui'},
new=function(M)
local print,log=M.print,M.log
return require('online.saves.commands').new({ask=M.ask,settings=M.settings,
    write=function(name,text)
        if not M.link then return false,'the link is not ready' end
        return M.link.write_file(name,text)
    end})
end,
build={
saves=function(M,Ui)
    local pair=M.guide.front(require('online.saves.saves').new({kit=M.kit,link=M.link,settings=M.settings,
        theme=Ui.THEME,
        say=M.say,log=M.log,
        wait=function() return M.guide.waiting() or M.crash_ask.waiting()==true end,
        online=function() return M.online() end}))
    M.saves_ui=M.crash_ask.front(pair) or pair
end,
},
}
