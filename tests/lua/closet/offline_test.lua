-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- EVE's offline look kept aside while Online (closet/look.lua's Look.offline): going Online never replaces the line
-- sbo-closet.txt holds offline. The stores are core/link.lua's own, over files held in a table. The dress here writes
-- and reads its store as closet/dress.lua's keep() and kept_fields() do.
local run = dofile('tests/lua/closet/run.lua')
package.loaded.UEHelpers = {GetPlayer = function() return nil end} -- closet/dress.lua needs it to load
local Dress = require('closet.dress')
local Link = require('core.link')
local Look = require('closet.look')

local DIR = 'C:\\Mod\\'
local OFF = '/Game/EVE.EVE\t/Game/Own.Own\tmat\t\tA:BaseBody' -- The offline look's line.
local function line_of(choices) return '/Game/EVE.EVE\t/Game/Own.Own\tmat\t\t' .. Dress.words(choices) end
local function choices(words) return Dress.parse({words}) end

-- A game run: files outlive it (a new world() over the same s is a Lua reload or a game start).
local function game(s)
    s = s or {files = {}, refused = {}, stays = {}}
    local fs = {
        read = function(p)
            if s.refused[p] then return nil, p .. ': Permission denied', 13 end
            if s.files[p] then return s.files[p] end
            return nil, p .. ': No such file or directory', 2
        end,
        write = function(p, t) s.files[p] = t; return true end,
        append = function() return true end,
        remove = function(p)
            if s.stays[p] then return nil, p .. ': Permission denied', 13 end
            s.files[p] = nil
            return true
        end,
        rename = function(a, b) s.files[b], s.files[a] = s.files[a], nil; return true end,
    }
    local link = Link.new('C:\\Mod', fs)
    s.online, s.ready, s.busy, s.wore, s.logged = false, true, false, {}, {}
    local dress = {}
    s.look = Look.offline({store = link.store('sbo-closet.txt'), aside = link.store(Look.ASIDE),
        guard = link.store('sbo-closet-restoring.txt'),
        online = function() return s.online end, ready = function() return s.ready end,
        dress = function() return dress end, log = function(m) s.logged[#s.logged + 1] = m end})
    local store = s.look.store
    function dress.wear(c)
        if s.busy then return false, 'closet: not while the bike is out' end
        if s.fail then return false, 'closet: no such fit' end
        s.wore[#s.wore + 1] = Dress.words(c)
        store.save(line_of(c))
        return true, 'worn'
    end
    function dress.off() s.wore[#s.wore + 1] = 'off'; store.clear(); return true, 'closet: off' end
    function dress.restore() return store.load() end -- kept_fields' read, once a Lua load.
    s.dress = dress
    return s
end
local function closet(s) return s.files[DIR .. 'sbo-closet.txt'] end
local function aside(s) return s.files[DIR .. Look.ASIDE] end
local function guard(s) return s.files[DIR .. 'sbo-closet-restoring.txt'] end
local function offline_look(files)
    local s = game()
    if files ~= false then s.files[DIR .. 'sbo-closet.txt'] = OFF .. '\n' end
    s.dress.restore()
    return s
end

local tests = {
    -- 1. Online, then back to an offline save in the same game run.
    online_then_offline_in_one_run = function()
        local s = offline_look()
        s.online = true
        s.look.tick()
        eq(aside(s), nil, 'no write Online yet: nothing set aside')
        s.dress.wear(choices('B:BaseBody'))
        eq(aside(s), OFF .. '\n', 'set aside at the first Online write')
        eq(closet(s), line_of(choices('B:BaseBody')) .. '\n', 'the Online look in sbo-closet.txt')
        s.online, s.ready = false, false
        s.look.tick()
        eq(aside(s), OFF .. '\n', 'not back before ready()')
        s.ready = true
        s.look.tick()
        eq(s.wore[2], 'A:BaseBody', 'the offline look worn again')
        eq(closet(s), OFF .. '\n', 'back in sbo-closet.txt')
        eq(aside(s), nil, 'the aside file gone')
        ok(s.logged[1]:find('^offline look set aside in sbo%-closet%-offline%.txt: '), 'set aside said')
        ok(s.logged[2]:find('^offline look back from sbo%-closet%-offline%.txt: '), 'back said')
        eq(#s.logged, 2, 'one line each')
        s.look.tick()
        eq(#s.wore, 2, 'worn once')
    end,
    -- 2. A Lua reload while Online, then offline.
    a_reload_while_online_then_offline = function()
        local s = offline_look()
        s.online = true
        s.dress.wear(choices('B:BaseBody'))
        s = game(s) -- sbo reload, still Online.
        s.online = true
        eq(s.dress.restore(), line_of(choices('B:BaseBody')), 'Online: the restore reads the Online look')
        s.dress.wear(choices('C:BaseBody'))
        eq(aside(s), OFF .. '\n', 'the first offline line kept')
        s.online = false
        s.look.tick()
        same(s.wore, {'C:BaseBody', 'A:BaseBody'}, 'the offline look worn again')
        eq(closet(s), OFF .. '\n', 'back in sbo-closet.txt')
        eq(aside(s), nil, 'the aside file gone')
    end,
    -- 3. The game closed or crashed while Online, then an offline save loaded.
    a_crash_while_online_then_offline = function()
        local s = offline_look()
        s.online = true
        s.dress.wear(choices('B:BaseBody'))
        s = game(s) -- The game starts again.
        eq(s.dress.restore(), OFF, "the restore's read gets the offline look")
        eq(closet(s), OFF .. '\n', 'back in sbo-closet.txt')
        eq(aside(s), nil, 'the aside file gone')
        same(s.wore, {}, 'the restore wears it, not the tick')
        s.look.tick()
        same(s.wore, {}, 'nor later')
    end,
    -- 3 with the crash guard: an Online restore's guard (its words) left by a crash within Dress.GUARD.
    an_online_crash_guard_goes_with_the_put_back = function()
        local s = offline_look()
        s.online = true
        s.dress.wear(choices('B:BaseBody'))
        s.files[DIR .. 'sbo-closet-restoring.txt'] = 'B:BaseBody\n' -- The Online load's restore, then the crash.
        s = game(s) -- The game starts again, offline.
        eq(s.dress.restore(), OFF, "the restore's read gets the offline look")
        eq(guard(s), nil, "the Online look's guard gone")
        eq(closet(s), OFF .. '\n', 'the offline line kept')
        eq(aside(s), nil, 'the aside file gone')
    end,
    the_offline_look_s_own_guard_stays = function()
        local s = offline_look()
        s.online = true
        s.dress.wear(choices('B:BaseBody'))
        s.files[DIR .. 'sbo-closet-restoring.txt'] = 'A:BaseBody\n'
        s = game(s)
        s.dress.restore()
        eq(guard(s), 'A:BaseBody\n', "a guard naming the offline look kept: the restore drops it as before")
    end,
    -- 4. Online with no offline closet look: offline she has her own look again.
    no_offline_look = function()
        local s = offline_look(false)
        s.online = true
        s.dress.wear(choices('B:BaseBody'))
        eq(aside(s), '\n', 'an empty line set aside')
        s.online = false
        s.look.tick()
        same(s.wore, {'B:BaseBody', 'off'}, 'her own look back')
        eq(closet(s), nil, 'no sbo-closet.txt')
        eq(aside(s), nil, 'the aside file gone')
        s.online = true -- The game crashes Online once more and starts offline.
        s.dress.wear(choices('B:BaseBody'))
        s = game(s)
        eq(s.dress.restore(), nil, 'the restore reads no look')
        eq(closet(s), nil, 'no sbo-closet.txt')
        eq(aside(s), nil, 'the aside file gone')
    end,
    a_wear_while_online_leaves_the_offline_line = function()
        local s = offline_look()
        s.online = true
        for _, w in ipairs({'B:BaseBody', 'C:BaseBody', 'D:BaseBody'}) do s.dress.wear(choices(w)) end
        s.dress.off()
        s.dress.wear(choices('E:BaseBody'))
        eq(aside(s), OFF .. '\n', 'the offline line unchanged')
        eq(#s.logged, 1, 'set aside once')
    end,
    an_online_session_with_no_closet_look = function()
        local s = offline_look()
        s.online = true
        s.dress.off() -- The Online character keeps no look: her own look.
        eq(closet(s), nil, 'Online: no look in sbo-closet.txt')
        s.online = false
        s.look.tick()
        same(s.wore, {'off', 'A:BaseBody'}, 'the offline look worn again')
        eq(closet(s), OFF .. '\n', 'back in sbo-closet.txt')
        local t = offline_look() -- Online with no write at all: nothing to put back.
        t.online = true
        t.look.tick()
        t.online = false
        t.look.tick()
        same(t.wore, {}, 'nothing worn')
        eq(closet(t), OFF .. '\n', 'sbo-closet.txt as it was')
    end,
    repeated_flips_keep_the_first_offline_line = function()
        local s = offline_look()
        for _, w in ipairs({'B:BaseBody', 'C:BaseBody', 'D:BaseBody'}) do
            s.online = true
            s.look.tick()
            s.dress.wear(choices(w))
            eq(aside(s), OFF .. '\n', w .. ': the first offline line aside')
            s.online = false
            s.look.tick()
            eq(closet(s), OFF .. '\n', w .. ': the first offline line back')
        end
        same(s.wore, {'B:BaseBody', 'A:BaseBody', 'C:BaseBody', 'A:BaseBody', 'D:BaseBody', 'A:BaseBody'}, 'worn')
    end,
    a_read_error_writes_nothing = function()
        local s = offline_look()
        s.refused[DIR .. Look.ASIDE] = true
        s.online = true
        same({s.look.store.save('L')}, {false, 'cannot read sbo-closet-offline.txt'}, 'aside unread: refused')
        s.look.store.clear()
        eq(closet(s), OFF .. '\n', 'aside unread: sbo-closet.txt untouched')
        eq(aside(s), nil, 'aside unread: none written')
        s.refused = {[DIR .. 'sbo-closet.txt'] = true}
        same({s.look.store.save('L')}, {false, 'cannot read sbo-closet.txt'}, 'sbo-closet.txt unread: refused')
        eq(aside(s), nil, 'sbo-closet.txt unread: no aside written')
        s.refused = {}
        s.look.store.save('L')
        eq(aside(s), OFF .. '\n', 'read again: set aside')
        s.refused = {[DIR .. Look.ASIDE] = true}
        s.online = false
        s.look.tick()
        eq(closet(s), 'L\n', 'offline, aside unread: sbo-closet.txt untouched')
        same(s.wore, {}, 'nothing worn')
        s.refused = {}
        s.look.tick()
        eq(closet(s), OFF .. '\n', 'readable again: back')
        eq(#s.logged, 4, 'set aside, two refusals said once each, back: ' .. table.concat(s.logged, ' | '))
        local t = offline_look()
        t.online = true
        t.dress.wear(choices('B:BaseBody'))
        t = game(t) -- A game start with the aside file unreadable.
        t.refused[DIR .. Look.ASIDE] = true
        eq(t.dress.restore(), nil, 'no look this Lua load')
        eq(closet(t), line_of(choices('B:BaseBody')) .. '\n', 'sbo-closet.txt untouched')
        eq(aside(t), OFF .. '\n', 'the aside file kept')
    end,
    a_busy_dress_is_tried_again = function()
        local s = offline_look()
        s.online = true
        s.dress.wear(choices('B:BaseBody'))
        s.online, s.busy = false, true
        s.look.tick()
        s.look.tick()
        same(s.wore, {'B:BaseBody'}, 'refused while busy')
        eq(closet(s), OFF .. '\n', 'the line back already')
        s.busy = false
        s.look.tick()
        same(s.wore, {'B:BaseBody', 'A:BaseBody'}, 'worn once the dress takes it')
    end,
    a_failed_wear_keeps_the_line_for_the_next_load = function()
        local s = offline_look()
        s.online = true
        s.dress.wear(choices('B:BaseBody'))
        s.online, s.fail = false, true
        s.look.tick()
        same(s.wore, {'B:BaseBody', 'off'}, 'her own look, never the Online one')
        eq(closet(s), OFF .. '\n', 'the line kept for the next restore')
        eq(aside(s), nil, 'the aside file gone')
    end,
    -- core/link.lua's clear drops os.remove's answer: an aside file left after its line went back never comes back
    -- over a newer offline look.
    an_aside_file_that_stays_never_brings_an_older_look_back = function()
        local s = offline_look()
        s.online = true
        s.dress.wear(choices('B:BaseBody'))
        s.stays[DIR .. Look.ASIDE] = true
        s.online = false
        s.look.tick()
        eq(closet(s), OFF .. '\n', 'the offline look back')
        eq(aside(s), OFF .. '\n', 'the aside file stays')
        local said = #s.logged
        ok(s.logged[said]:find('sbo%-closet%-offline%.txt not removed'), 'said: ' .. s.logged[said])
        local C = line_of(choices('C:BaseBody'))
        same({s.look.store.save(C)}, {false, Look.ASIDE .. ' not removed'}, 'an offline write refused')
        s.look.store.clear()
        eq(closet(s), OFF .. '\n', 'sbo-closet.txt untouched')
        eq(#s.logged, said, 'said once')
        s.stays = {}
        eq(s.look.store.save(C), true, 'removed now: written')
        eq(aside(s), nil, 'the aside file gone')
        s = game(s)
        eq(s.dress.restore(), C, 'the next load: the newer look')
    end,
    an_aside_file_unread_at_the_load_holds_the_offline_writes = function()
        local s = offline_look()
        s.online = true
        s.dress.wear(choices('B:BaseBody'))
        s = game(s) -- A game start with the aside file unreadable.
        s.refused[DIR .. Look.ASIDE] = true
        eq(s.dress.restore(), nil, 'no look this Lua load')
        local C = line_of(choices('C:BaseBody'))
        same({s.look.store.save(C)}, {false, 'sbo-closet.txt not written while ' .. Look.ASIDE .. ' cannot be read'},
            'an offline write refused')
        s.look.store.clear()
        eq(closet(s), line_of(choices('B:BaseBody')) .. '\n', 'sbo-closet.txt untouched')
        ok(s.logged[#s.logged]:find('not written while'), 'why said: ' .. s.logged[#s.logged])
        s.refused = {}
        eq(s.look.store.save(C), true, 'readable again: written')
        eq(closet(s), C .. '\n', 'the newer look in sbo-closet.txt')
        eq(aside(s), nil, 'the older line put back first: the aside file gone')
        s = game(s)
        eq(s.dress.restore(), C, 'the next load: the newer look')
    end,
    an_aside_file_unread_at_the_tick_holds_the_offline_writes = function()
        local s = offline_look()
        s.online = true
        s.dress.wear(choices('B:BaseBody'))
        s.online = false -- Online then offline in one Lua load, the aside file unreadable at the tick.
        s.refused[DIR .. Look.ASIDE] = true
        s.look.tick()
        local C = line_of(choices('C:BaseBody'))
        same({s.look.store.save(C)}, {false, 'sbo-closet.txt not written while ' .. Look.ASIDE .. ' cannot be read'},
            'an offline write refused')
        eq(closet(s), line_of(choices('B:BaseBody')) .. '\n', 'sbo-closet.txt untouched')
        s.refused = {}
        eq(s.look.store.save(C), true, 'readable again: written')
        eq(aside(s), nil, 'the older line put back first: the aside file gone')
        local wore = #s.wore
        s.look.tick()
        eq(closet(s), C .. '\n', 'the tick leaves the newer look')
        eq(#s.wore, wore, 'the tick wears nothing')
        s = game(s)
        eq(s.dress.restore(), C, 'the next load: the newer look')
    end,
    never_online_changes_nothing = function()
        local s = offline_look()
        s.dress.wear(choices('B:BaseBody'))
        s.dress.off()
        s.dress.wear(choices('C:BaseBody'))
        s.look.tick()
        eq(aside(s), nil, 'no aside file')
        eq(closet(s), line_of(choices('C:BaseBody')) .. '\n', 'offline writes as before')
        same(s.logged, {}, 'nothing said')
    end,
}
run('offline_test', tests)
