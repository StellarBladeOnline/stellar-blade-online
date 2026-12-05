-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The SBO server's play rules: GET /v1/rules (SBO-Server docs/api.md) answers {"rules":{<name>:<value>,...},
-- "version":<n>}, through the Online flow's API client (online/entry/api.lua: one call at a time, the API token stays
-- in the native part). Asked once the sign-in holds, again every REFRESH s, RETRY s after a failure. A call waits
-- while the Online flow is open or loads, or the title shows (the flow opens there): the flow's own calls never meet
-- one of ours. The last good answer is kept for this Lua load only, never in a file the player could edit. A failed
-- call keeps it. main/rules.lua applies it through the export entry_rules (core/link.lua checks each value).
local Rules={PATH='/v1/rules',REFRESH=600,RETRY=60}

-- o: api (online/entry/api.lua's), signin() -> true once the SBO sign-in holds, idle() -> true while no flow call can
-- come, clock() -> s, log(line).
function Rules.new(o)
    local self={}
    local last=nil -- {values=, version=}: the last good answer.
    local at=nil -- When the next call may go; nil: at once.
    local said=nil -- The last failure logged, not logged again (a server without the route fails each minute).
    local function fail(line)
        if line~=said then said=line o.log(line) end
    end
    function self.tick()
        if o.signin()~=true or not o.idle() or o.api.busy() then return end
        local now=o.clock()
        if at and now<at then return end
        local ok,why=o.api.call('GET',Rules.PATH,nil,function(status,v)
            local values=status==200 and type(v)=='table' and type(v.rules)=='table' and v.rules or nil
            local version=values and math.tointeger(v.version)
            if version then
                last,at,said={values=values,version=version},o.clock()+Rules.REFRESH,nil
                o.log('entry: rules: version '..version..' from the SBO server')
            else
                at=o.clock()+Rules.RETRY
                fail('entry: rules: '..(status==0 and 'no answer' or 'http '..tostring(status)..', not the rules')
                    ..(last and ': version '..last.version..' kept' or ': the fixed rules stay'))
            end
        end)
        if not ok then
            at=now+Rules.RETRY
            fail('entry: rules: not asked: '..tostring(why))
        end
    end
    -- The last good answer ({values=, version=}), or nil before one.
    function self.get() return last end
    return self
end
return Rules
