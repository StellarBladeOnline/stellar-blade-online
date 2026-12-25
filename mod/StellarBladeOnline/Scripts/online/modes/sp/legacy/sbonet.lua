-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Survival Protocol's sbonet.lua at sp-port-base (2e9967b), loaded by online/modes/sp/legacy/host.lua; unchanged apart from this header, its comments (their version history, AI tool names and chat quotes removed) and the edit marked (v4): each line names its sender.
-- Version history: see Survival Protocol's repository at sp-port-base (2e9967b).
--[[
  Survival Protocol's co-op over Stellar Blade Online's link in SBO
  mode. Same interface as spnet.lua (available, cmd, tick, take, why), so coop.lua runs on it unchanged. In SBO mode
  coopmenu builds this net and spnet.dll is never loaded: SBO owns Steam, the online session and the partner.

  Two files. Each is rewritten whole (.tmp, remove, rename), lines <seq>|<payload> (in the second file
  <seq>|<sender's SteamID>|<payload>), the newest 64 kept. A reader takes the lines whose seq is above the last seq it took.
    sbo-link-out.txt     SP's folder (Mods\RoguelikeMode\): SP's own co-op lines ('send r <line>', the h / g line).
                         A new session goes on after the highest seq of the old file.
    sbo-sp-link-in.txt  SBO's folder (Mods\StellarBladeOnline\): the members' lines, plus link=<up|down> role=<host|guest|none>.
                         The first read of a load takes no line (they are from before it: coop.lua's heartbeat sends the
                         newest line again within 2 s). A seq below the last taken means SBO started over: all lines count.
  Every other command (send u, data, host, join, leave, invite, find, loopback) is dropped with one log line per word:
  SBO hosts, joins and invites. File access goes through o.io, so tests run without the game.
]]
local S = {}
S.VERSION = 1
S.KEEP = 64
S.OUT, S.IN = "sbo-link-out.txt", "sbo-sp-link-in.txt"
-- (SBO perf) while no partner is linked the link file is read at most once in IDLE_S seconds (coop.lua ticks every
-- 250 ms): two file opens on the game thread four times a second in a solo run, for a link that only SBO starts.
S.IDLE_S = 1
local ROLE = { host = true, guest = true, none = true }

local REAL = {
    read = function(p) local f = io.open(p, "rb"); if not f then return nil end; local t = f:read("*a"); f:close(); return t end,
    write = function(p, t) local f, e = io.open(p, "wb"); if not f then return false, e end; local w, we = f:write(t); f:close(); return w ~= nil, we end,
    remove = function(p) return os.remove(p) end,
    rename = function(a, b) return os.rename(a, b) end,
}

-- a link file: { linked, role, top = the highest seq, lines = { { seq, text } } in file order }
function S.parse(raw)
    local p = { linked = false, role = "none", top = 0, lines = {} }
    for line in tostring(raw or ""):gmatch("[^\r\n]+") do
        local up, role, pn, rest = line:match("^link=(%a+) role=(%a+) n=(%d+)(.*)$")
        local fail, rev, wait = nil, nil, nil
        for w in tostring(rest or ""):gmatch("%S+") do   -- (v2) fail=alldown, (v3) rev=<k>
            if w == "fail=alldown" then fail = "alldown"
            elseif w:match("^rev=%d+$") then rev = math.tointeger(tonumber(w:sub(5)))
            elseif w == "wait=1" then wait = true   -- (v5) a guest's lost link may come back
            else up = nil end
        end
        if not up then up, role = line:match("^link=(%a+) role=(%a+)$") end
        local n, text = line:match("^(%d+)|(.*)$")
        n = n and math.tointeger(tonumber(n))
        if up then p.linked, p.role = up == "up", ROLE[role] and role or "none"
            p.n = pn and math.tointeger(tonumber(pn)) -- 1-4, checked below
            p.fail, p.rev, p.wait = fail, rev or 0, wait   -- (v2) (v3) (v5)
        elseif n then
            p.lines[#p.lines + 1] = { seq = n, text = text }
            if n > p.top then p.top = n end
        end
    end
    if not (p.n and p.n >= 1 and p.n <= 4) then p.n = p.linked and 2 or 1 end
    p.rev = p.rev or 0
    return p
end

-- spnet's state (spnet.lua parse) with the fields coop.lua reads
local function state(loaded, linked, role, n, fail, rev, wait)
    return { fail = fail, rev = rev or 0, wait = wait == true, loaded = loaded, steam = loaded and "ready" or "off", role = role or "none", mode = "none", members = n or (linked and 2 or 1),
        max = 2, linked = linked == true, search = "idle", games = {}, ingame = {}, online = {}, notices = {}, msgs = {} }
end

-- o = { dir = SP's folder, sbo_dir = SBO's folder, log = fn, io = { read, write, remove, rename } (default: real files),
--       clock = fn (default: os.clock) }
function S.new(o)
    local fs, log, clock = o.io or REAL, o.log or function() end, o.clock or os.clock
    local self = { why = nil, seq = 0, out = {}, dirty = false, last = nil, inbox = {}, state = state(false), dropped = {} }
    if not (o.dir and o.sbo_dir) then self.why = "SP's or SBO's folder is unknown" end
    local outPath = tostring(o.dir) .. "\\" .. S.OUT
    local inPath = tostring(o.sbo_dir) .. "\\" .. S.IN
    if not self.why then self.seq = S.parse(fs.read(outPath) or fs.read(outPath .. ".tmp")).top end

    function self.available() return self.why == nil end
    function self.cmd(line)
        line = tostring(line or ""):gsub("[\r\n]", " ")
        local text = line:match("^send r (.+)$")
        if text then
            self.seq = self.seq + 1
            self.out[#self.out + 1] = self.seq .. "|" .. text
            if #self.out > S.KEEP then table.remove(self.out, 1) end
            self.dirty = true
            return
        end
        local word = line:match("^send %a") or line:match("^%S*")
        if not self.dropped[word] then
            self.dropped[word] = true
            log("SBONET: '" .. word .. "' dropped (SBO mode: SBO hosts and joins)")
        end
    end
    local function save()
        local tmp = outPath .. ".tmp"
        local ok, e = fs.write(tmp, table.concat(self.out, "\n") .. "\n")
        if ok then fs.remove(outPath); ok, e = fs.rename(tmp, outPath) end
        return ok, e
    end
    function self.tick()
        if self.why then return self.state end
        if self.dirty then
            local ok, e = save()
            if ok then self.dirty, self.failed = false, nil
            elseif not self.failed then
                self.failed = true
                log("SBONET: could not write " .. S.OUT .. " (" .. tostring(e or "no reason given") .. "), trying again at the next tick")
            end
        end
        local now = clock()
        if not self.state.linked and self.readAt and now - self.readAt < S.IDLE_S then return self.state end
        self.readAt = now
        local raw = fs.read(inPath) or fs.read(inPath .. ".tmp")
        local s
        if raw then
            local p = S.parse(raw)
            if self.last == nil then self.last = p.top elseif p.top < self.last then self.last = 0 end
            local new = {}
            for _, l in ipairs(p.lines) do if l.seq > self.last then new[#new + 1] = l end end
            table.sort(new, function(a, b) return a.seq < b.seq end)
            for _, l in ipairs(new) do   -- (v4) <steamid>|<line>
                local from, text = l.text:match("^(%d+)|(.*)$")
                if from then self.inbox[#self.inbox + 1] = { reliable = true, from = from, text = text }
                else log("SBONET: line " .. l.seq .. " has no sender: not read") end
            end
            self.last = math.max(self.last, p.top)
            s = state(true, p.linked, p.role, p.n, p.fail, p.rev, p.wait)
        else
            s = state(false)
        end
        local was = self.state
        if s.loaded ~= was.loaded or s.role ~= was.role or s.linked ~= was.linked then
            log(s.loaded and ("SBONET: " .. s.role .. (s.linked and " linked" or "")) or ("SBONET: no " .. S.IN .. " (SBO's relay is off)"))
        end
        self.state = s
        return s
    end
    -- the members' lines taken since the last take(), each with its sender (from)
    function self.take()
        local t = self.inbox
        self.inbox = {}
        return t
    end
    return self
end

return S
