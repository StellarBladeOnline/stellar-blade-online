-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- coop sp: status, host, join, leave, invite. online/modes/sp/wiring.lua builds it with new(o) at each Lua load.
-- Spike, throwaway (branch bc-start-spike): coop sp bc list|start <n> [preset 0-3]|back|status, SB's Boss Challenge
-- entry from the loaded save and the way back (native/src/online/modes/sp/bc.h). Left out of the usage line.
-- o: sp (online/modes/sp/coop.lua's), ask(line) the native part's request (ok, why), status() the native status text,
-- coop_slot() whether a co-op save is loaded (ok, why): start runs only on one.
local Commands={}
local USE='Use: coop sp [status|host [public|friends|invitation|closed]|join|leave|invite]'
local BC_USE='Use: coop sp bc [status|list|start <n> [preset 0-3]|back]'
local WHO={public=true,friends=true,invitation=true,closed=true}
-- A whole number from text, within lo..hi, or nil.
local function whole(text,lo,hi)
    local n=tonumber(text)
    if not n or n<lo or n>hi then return nil end
    return math.tointeger(n)
end
function Commands.new(o)
    local self={}
    -- The spike's words: one native request each; the answer and the stages go to coop-link.log and UE4SS.log.
    local function bc(verb,a,b,c)
        if c~=nil then return false,BC_USE end
        if verb==nil or verb=='status' then
            if a~=nil then return false,BC_USE end
            local line=('\n'..((o.status and o.status()) or '')):match('\n(spbc=[^\r\n]*)')
            return true,line or 'spbc: no status line (no native part with the spike)'
        end
        local line
        if verb=='list' or verb=='back' then
            if a~=nil then return false,BC_USE end
            line='spbc '..verb
        elseif verb=='start' then
            local n,p=whole(a,0,63),(b==nil and 0 or whole(b,0,3))
            if not n or not p then return false,BC_USE end
            if not o.coop_slot then return false,'coop sp bc start needs the co-op save check' end
            local on,why=o.coop_slot()
            if not on then return false,why end
            line=string.format('spbc start %d %d',n,p)
        else
            return false,BC_USE
        end
        if not o.ask then return false,'the Steam link needs the native part' end
        local ok,why=o.ask(line)
        if not ok then return false,why end
        return true,'Survival Protocol bc: '..line..' asked; the answer goes to the log, then coop sp bc status'
    end
    function self.sp(sub,extra,more,fourth,fifth)
        if sub=='bc' then return bc(extra,more,fourth,fifth) end
        if more~=nil then return false,USE end
        if sub==nil or sub=='status' then
            if extra~=nil then return false,USE end
            o.sp.poll()
            return true,o.sp.status_line()
        end
        if sub=='host' then
            if extra~=nil and not WHO[extra] then return false,USE end
            local who=extra or 'friends'
            local word=who=='friends' and 'host' or 'host '..who
            local ok,why=o.sp.request(word)
            if not ok then return false,why end
            return true,'Survival Protocol: '..word..' (2 players)'
        end
        if sub=='join' or sub=='leave' or sub=='invite' then
            if extra~=nil then return false,USE end
            local ok,why=o.sp.request(sub)
            if not ok then return false,why end
            return true,'Survival Protocol: '..sub
        end
        return false,USE
    end
    return self
end
return Commands
