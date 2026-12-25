-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The crash reports' wiring (online/crash/): the question on the title screen. online/saves/wiring.lua puts it in front
-- of the coop saves' question, so it gets that question's keys and loops. With online.saves off it does not show.
return {
uses={},
exports={'crash_ask'},
new=function() end,
build={
ask=function(M,Ui)
    M.crash_ask=require('online.crash.ask').new({kit=M.kit,link=M.link,settings=M.settings,theme=Ui.THEME,
        words=M.words,say=M.say,log=M.log,wait=M.guide.waiting,busy=function() return M.open_screen()~=nil end})
end,
},
}
