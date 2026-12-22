-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The ghost's console commands: sbo puppet, basesuit, where, near, look, cns, loopback, record, replay and bench.
-- online/partner/wiring.lua builds them with new(o) at each Lua load and main/loader.lua merges them into the command
-- table.
-- o: puppet, native_tick (nil without the native part), ask (a line for the native part), look (the table the ghost
-- holds), looks, bench (online/partner/bench.lua's, nil without the native part) and story_replay() (story.replay's
-- export, nil while that module is off).
local Partner={}
local function whole(text,max) -- A whole number from 0 to max, or nil.
    local n=type(text)=='string' and text:match('^%d+$') and tonumber(text)
    return n and n<=max and n or nil
end
function Partner.new(o)
    local puppet,native_tick,ask,look,looks,bench=o.puppet,o.native_tick,o.ask,o.look,o.looks,o.bench
    local self={}
    self.puppet=puppet.toggle
    function self.loopback(delay,jitter,loss)
        if not native_tick then return false,'the native tick is unavailable' end
        if delay=='off' then return ask('loopback off')() end
        delay,jitter,loss=whole(delay,1000),whole(jitter,500),whole(loss,100)
        if not (delay and jitter and loss) then
            return false,'Use: sbo loopback <delay 0-1000 ms> <jitter 0-500 ms> <segment loss 0-100 %> | off'
        end
        if not puppet.active() then return false,'turn the ghost on first: sbo puppet' end
        return ask(string.format('loopback %d %d %d',delay,jitter,loss))()
    end
    self.basesuit,self.where,self.near=puppet.basesuit,puppet.where,puppet.near
    -- sbo cns [reset]: the CNS part's guard and the crash sentinel's set-aside assets (online/partner/puppet.lua).
    function self.cns(...) return puppet.cns(...) end
    function self.look(feature,state)
        if feature==nil then
            return true,looks()..' (sbo look <cloth|dyes|effects|drone|sounds|faces> <on|off> changes one until the '
                ..'mod reloads: game start or Ctrl+R)'
        end
        local named=({cloth='Cloth',dyes='Dyes',effects='Effects',drone='Drone',sounds='Sounds',faces='Faces'})[feature]
        if not named or (state~='on' and state~='off') then
            return false,'Use: sbo look [cloth|dyes|effects|drone|sounds|faces on|off]'
        end
        look[feature]=state=='on'
        local removed=puppet.rebuild('look')
        return true,named..' '..state..' until the mod reloads (game start or Ctrl+R; sbo-settings.txt unchanged); '
            ..'the ghost is built again.'..(removed and ' '..removed or '')
    end
    -- sbo record and sbo replay: on (with the ghost on, which publishes her capture) or off. sbo replay eidos7 is the
    -- story replay's.
    for _,name in ipairs({'record','replay'}) do
        self[name]=function(arg,...)
            if name=='replay' and arg=='eidos7' then
                local replay=o.story_replay and o.story_replay()
                if not replay then return false,'the story replay is off until the mod reloads' end
                return replay.eidos7(...)
            end
            if not native_tick then return false,'the native tick is unavailable' end
            if arg=='off' then return ask(name..' off')() end
            if arg~=nil then return false,'Use: sbo '..name..' [off]' end
            if not puppet.active() then return false,'turn the ghost on first: sbo puppet' end
            return ask(name)()
        end
    end
    -- sbo bench ghosts <0-64> [full|mid|far] [ring <m>] [nocloth] [noshadow] [add], sbo bench off, sbo bench: the
    -- ghost bench, a developer command (online/partner/bench.lua).
    function self.bench(word,...)
        if not bench then return false,'the native tick is unavailable' end
        if word=='ghosts' then return bench.ghosts(...) end
        if word=='off' and (...)==nil then return bench.off('sbo bench off') end
        if word==nil then return true,bench.status() end
        return false,require('online.partner.bench').USAGE
    end
    return self
end
return Partner
