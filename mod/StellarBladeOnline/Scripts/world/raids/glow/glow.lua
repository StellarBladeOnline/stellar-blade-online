-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/glow/glow.lua: the raid tier glow of EVE's sword, looks only. A kill of a raid boss of tier n unlocks glow
-- n on that coop save. SP's ledger is the one record of the kills: an arena kill is a line raid<tier>@<day>#<id>, a zone
-- kill raidz<zone>t<tier>@<day>#<unix>, with the boss's tier even above the player's and with amount 0 once the day's
-- seeds are earned. SP never trims those lines. A zone kill whose pay still waits when the game closes has no line: it
-- gives no seeds and no glow (zones/flow.lua).
-- The pick is one file a save (o.read, o.write), one line: v1 glow=<0-6>, 0 for Off. No file, another version or a bad
-- line means Off. The lock is checked at the pick only: the glow of a save stays while SP's ledger cannot be read.
local Glow={UNREAD='the save slot is not read yet: try again in a moment'}
function Glow.parse(text) return math.tointeger(tonumber((text or ''):match('^v1 glow=([0-6])%s*$'))) or 0 end
function Glow.text(n) return 'v1 glow='..n..'\n' end
-- The tier a ledger key's kill was at; nil for a warp, its refund or another key.
function Glow.tier_of(key)
    return math.tointeger(tonumber(key:match('^raid([1-6])@') or key:match('^raidz[^@]-t([1-6])@')))
end
-- {[tier]=true} for each tier with a kill line. lines: sp_raid.keys('raid')'s. except: a key that does not count. A
-- dropped line changed nothing. A pending or unclear one may have paid, so it counts, as in clock.lua.
function Glow.unlocked(lines,except)
    local out={}
    for _,e in ipairs(lines) do
        local tier=e.kind=='pay' and e.state~='dropped' and e.key~=except and Glow.tier_of(e.key)
        if tier then out[tier]=true end
    end
    return out
end

-- o: save() the save's key (its own file), or nil and why while the glow is off here (Glow.UNREAD while the native
-- status cannot be read, which keeps the last answer: a missed read is no save left); read(key) and write(key, text)
-- that file; keys() this save's raid lines, or nil and why; sword (sword.lua's); tell(tier) the new glow's notice;
-- log(m).
function Glow.new(o)
    local self={}
    local key,pick=nil,nil -- The save's key and its pick.
    -- The pick, or nil and why while the glow is off here. The file is read once a save.
    function self.state()
        local k,why=o.save()
        if why==Glow.UNREAD and key then return pick end
        if k~=key then key,pick=k,k and Glow.parse(o.read(k)) or nil end
        return pick,why
    end
    -- n: a tier, 0 for Off. True, or false and why: 'locked', 'write' or a sentence shown as it is.
    function self.pick(n)
        local now,why=self.state()
        if not now then return false,why end
        if n~=0 then
            local lines,unread=o.keys()
            if not lines then return false,unread end
            if not Glow.unlocked(lines)[n] then return false,'locked' end
        end
        if n~=now and not o.write(key,Glow.text(n)) then return false,'write' end
        pick=n
        return true
    end
    -- After SP's ledger took a new line: one notice when it is the first kill of its tier on this save.
    function self.paid(paid_key)
        local tier=Glow.tier_of(paid_key)
        if not tier then return end
        local lines,why=o.keys()
        if not lines then return o.log('glow: no notice for '..paid_key..': '..tostring(why)) end
        if not Glow.unlocked(lines,paid_key)[tier] then
            o.log('glow: tier '..tier..' unlocked by '..paid_key)
            o.tell(tier)
        end
    end
    -- Every 250 ms. No engine call while the pick is Off and the sword has no glow.
    function self.tick()
        local n=self.state()
        o.sword.tick(n and n>0 and n or nil)
    end
    return self
end
return Glow
