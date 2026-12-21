-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo bugreport, the console's way to a bug report before the form exists (online/bugreport/report.lua):
--   sbo bugreport <reason> [<description>]   the preview: each log that would go and its size; nothing leaves
--   sbo bugreport send                       sends that preview to the SBO server; the answer comes as a notice
--   sbo bugreport [status]                   the last send and how the game's last run ended
-- main/input.lua gives this word its whole text (as sbo gm's), so the description keeps its spaces. online/bugreport/
-- wiring.lua builds it with new(o) at each Lua load. o: report (online/bugreport/report.lua's).
local Report=require('online.bugreport.report')
local Commands={}
Commands.USE='Use: sbo bugreport <'..table.concat(Report.REASONS,'|')..'> [<description>], sbo bugreport send or '
    ..'sbo bugreport status'
local RUN={exit='ended normally',fault='ended normally after a fault of the native part',
    cut='ended without the native part\'s exit line (a crash, a kill or a power cut)'}
-- n bytes as KB with one decimal, or MB past 1 MB.
local function size(n)
    if n>=1048576 then return string.format('%.1f MB',n/1048576) end
    return string.format('%.1f KB',n/1024)
end
function Commands.new(o)
    local self={}
    function self.bugreport(text)
        local sub,rest=tostring(text or ''):match('^%s*(%S*)%s*(.-)%s*$')
        if sub=='' or sub=='status' then
            if rest~='' then return false,Commands.USE end
            local l,run=o.report.last(),o.report.last_run()
            return true,'bug report: '..(l and l.state..': '..l.text or 'none sent this Lua load')
                ..(o.report.pending() and '; a preview waits for sbo bugreport send' or '')
                ..'; the last run '..(RUN[run] or 'is unknown (no sbo-link.old.log)')
        end
        if sub=='send' then
            if rest~='' then return false,Commands.USE end
            return o.report.send()
        end
        local p,why=o.report.preview(sub,rest)
        if not p then return false,why..'. '..Commands.USE end
        local parts={}
        for i,l in ipairs(p.logs) do parts[i]=l.name..' '..size(l.bytes)..(l.whole and '' or ' (its end)') end
        return true,'bug report ready, '..size(p.bytes)..', '..p.reason..', '..utf8.len(p.description)
            ..' characters of description: '..(parts[1] and table.concat(parts,', ') or 'no log')
            ..(p.missing[1] and '; not found: '..table.concat(p.missing,', ') or '')
            ..'. Windows user names are out of the paths. Chat lines are out. sbo bugreport send sends it to the SBO '
            ..'server.'
    end
    return self
end
return Commands
