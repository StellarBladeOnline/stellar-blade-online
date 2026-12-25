-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- sbo sp: status, start <tier> [me|friends] (coop.lua: who can join), back, players <1-4|off>, seeds, shop,
-- buy <n|id>, pay, clerk [status|here|go], menu [protocol|rewards|jukebox|settings], gc <keep|generational [minormul [majormul]]|incremental [pause [stepmul]]>
-- (the Lua GC of the next run, to compare them). While public runs are open (coop.lua's C.PUBLIC) also find (the session
-- list with the public runs alone) and quick <tier>|off (Quick join, run/find.lua): the usage line leaves them out until then. start with friends opens a session when none is open. SP has no host,
-- join, invite or leave of its own: a Coop session is
-- SBO's own (sbo host, sbo join, sbo invite, sbo leave) and SP runs inside it.
-- online/modes/sp/wiring.lua builds it with new(o) at each Lua load.
-- o: sp (online/modes/sp/coop.lua's: start picks solo or host), economy (online/modes/sp/economy/economy.lua's), run
-- (online/modes/sp/run/run.lua's), clerk (online/modes/sp/xion/clerk.lua's: status and here, the in-game checks), menu
-- (online/modes/sp/ui/menu.lua's: open(tab) opens SP's menu on that tab, else on the last one), gc (legacy/host.lua's
-- legacy.gc, nil when SP's scripts did not load), find (run/find.lua's Quick join) and list() (opens the public runs'
-- list): both used only while find.on() holds.
local Commands={}
local USE='Use: sbo sp [status|start <tier> [me|friends]|back|players <1-4|off>|seeds|shop|'
    ..'buy <n|id>|pay|clerk [status|here|go]|menu [protocol|rewards|jukebox|settings]|'
    ..'gc <keep|generational [minormul [majormul]]|incremental [pause [stepmul]]>]'
local TABS={protocol=true,rewards=true,jukebox=true,settings=true} -- online/modes/sp/ui/menu.lua's tabs.
function Commands.new(o)
    local self={}
    function self.sp(sub,extra,more,last,beyond)
        if sub=='gc' and beyond==nil then
            if not o.gc then return false,"Survival Protocol: SP's scripts are not loaded" end
            local pause,stepmul=math.tointeger(tonumber(more)),math.tointeger(tonumber(last))
            if (more~=nil)~=(pause~=nil) or (last~=nil)~=(stepmul~=nil) or extra=='keep' and more~=nil
                or not o.gc(extra,pause,stepmul) then return false,USE end
            return true,"Survival Protocol: the next run's Lua GC: "..table.concat({extra,more,last},' ')
        end
        if more~=nil and (sub~='start' or last~=nil) then return false,USE end
        if sub==nil or sub=='status' then
            if extra~=nil then return false,USE end
            o.sp.poll()
            return true,o.sp.status_line()
        end
        if sub=='start' then
            local n=math.tointeger(tonumber(extra))
            if not n then return false,USE end
            return o.sp.start(n,more)
        end
        if sub=='back' then
            if extra~=nil then return false,USE end
            return o.run.back()
        end
        if (sub=='quick' or sub=='find') and o.find and o.find.on() then
            if sub=='find' and extra==nil then return o.list() end
            if sub=='quick' and extra=='off' then return o.find.cancel() end
            local n=sub=='quick' and math.tointeger(tonumber(extra))
            if n then return o.find.start(n) end
            return false,'Use: sbo sp [find|quick <tier>|quick off]'
        end
        if sub=='players' then
            if extra=='off' then o.sp.set_fake(nil) return true,'Survival Protocol: fake player count off' end
            local n=math.tointeger(tonumber(extra))
            if not n or n<1 or n>4 then return false,USE end
            o.sp.set_fake(n)
            return true,'Survival Protocol: n='..n..' (fake) while no one is linked'
        end
        if sub=='seeds' or sub=='shop' or sub=='pay' then
            if extra~=nil then return false,USE end
            return o.economy[sub]()
        end
        if sub=='clerk' and (extra==nil or extra=='status') then return o.clerk.status() end
        if sub=='clerk' and extra=='here' then return o.clerk.here() end
        if sub=='clerk' and extra=='go' then return o.clerk.go() end
        if sub=='menu' then
            if extra~=nil and not TABS[extra] then return false,USE end
            local ok,why=o.menu.open(extra)
            if not ok then return false,why end
            return true,'Survival Protocol: the menu opens'..(extra and ' on '..extra or '')
        end
        if sub=='buy' then
            local n=math.tointeger(tonumber(extra))
            if n and n>=1 then return o.economy.buy(n) end
            -- An id is a word with an underscore, as SP's catalogue writes them (d1_c2).
            if extra and extra:find('_') and not extra:find('[^%w_-]') then return o.economy.buy(extra) end
            return false,USE
        end
        return false,USE
    end
    return self
end
return Commands
