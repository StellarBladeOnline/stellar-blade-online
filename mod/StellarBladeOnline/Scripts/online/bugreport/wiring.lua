-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The wiring of Bug reports (online/bugreport/): online/bugreport/report.lua over the mod's folder and UE4SS's (two
-- folders above it, as main/base.lua finds UE4SS-settings.ini), set as the export bugreport for the form to come:
-- preview(reason, description), send(), last(), last_run() and reasons (the reason ids; their names are
-- T.<language>.bugreport.reasons). sbo bugreport. Its one late read, at call time: online.entry's entry_api (the SBO
-- server's API client; nil while that module is off or before its build step: the send is refused with the
-- unavailable word). Log lines start with [SBO][BR].
local Report=require('online.bugreport.report')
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
    log=function(line) M.print('[SBO][BR] '..tostring(line)..'\n') end})
M.bugreport={preview=report.preview,send=report.send,last=report.last,last_run=report.last_run,
    reasons=Report.REASONS}
return require('online.bugreport.commands').new({report=report})
end,
}
