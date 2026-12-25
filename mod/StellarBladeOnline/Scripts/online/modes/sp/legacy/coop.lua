-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Survival Protocol's coop.lua at sp-port-base (2e9967b), loaded by online/modes/sp/legacy/host.lua; unchanged apart from this header, its comments (their version history, AI tool names and chat quotes removed) and the edits marked (v20): the lines of more than one guest.
-- Version history: see Survival Protocol's repository at sp-port-base (2e9967b).
--[[
  Host line:  h sp <ver> <n> <state> <run> <diff> <omega> <boss1> <boss2> <wave> <mk> <mtype> <malias> <players> <xs>
  Guest line: g sp <ver> <n> <state> <run> <diff> <wave> <why>
    state (host)  idle | ask | arena | run | end | win   (v12: win = his run ended in a victory)
    state (guest) idle | menu | loading | arena | run | end | refuse
    players 1-4, the online session size (SBO link head n=; 2 when linked without it)
    run    1-255, the host's co-op run number (0 = none)
    diff   1-5, omega 0/1, bossN the boss pool key in lower case ('-' = not chosen yet)
    mk     how many wave / boss phase events the host started this run; mtype / malias the last one ('-' = none).
           Phase 2 (debugflag coopfollow): a guest in follower mode starts the same phase events and none of her own.
    xs     (v19) <wave>:<size>, the wave size the host's extras were computed on ('-' = none yet); the guest uses it
    why    '-' or a refusal: ver | diff | busy | locked (the guest has not unlocked that difficulty)
  Host's state line (v20), for one who joins late or missed a line: h spst <ver> <run> <mods> <event> [<event> <event>]
    mods   <wave>:<place in GEN.MODS>, joined with / ('-' = none): the modifiers the host rolled
    event  <mk>:<mtype>:<malias>, the host's last phase events, at most EVENTS, oldest first ('-' = none)
           Sent once at each change and to each guest who comes into the run. It has no heartbeat.

  Everything game-facing is passed in (env), so tests can run it with plain Lua.
]]
local C = {}
C.VERSION = "021"   -- (v21: the upgrade cards) (v20: each line with its sender, more than one guest) (v19: xs, the host's wave size for the extras) (v12: host state win) (v4: spnet transport; a v3 player can't link with us anyway)
C.TICK_MS = 250
C.HEARTBEAT_S = 2.0
C.STALE_S = 8.0
C.EVENTS = 3   -- (v20) phase events in the state line
C.WAIT_S = 60  -- (v21) a guest whose link to the host is lost waits this long for it

local HOST_STATES = { idle = true, ask = true, arena = true, run = true, ["end"] = true, win = true }
local GUEST_STATES = { idle = true, menu = true, loading = true, arena = true, run = true, ["end"] = true, refuse = true }
local WHY = { ["-"] = true, ver = true, diff = true, busy = true, locked = true }

local function words(text)
    local t = {}
    for w in tostring(text or ""):gmatch("%S+") do t[#t + 1] = w end
    return t
end
local function int(s, lo, hi) local n = tonumber(s); if not n or n ~= math.floor(n) or n < lo or n > hi then return nil end; return n end
local function tok(s) return (s and s ~= "" and tostring(s):lower():gsub("[^0-9a-z/_:%-]", "")) or "-" end
C.tok = function(s) local t = tok(s); return t ~= "" and t or "-" end

-- the line's characters (native night_ok), checked here too so a bad field never reaches the worker
function C.lineOk(line)
    if type(line) ~= "string" or #line < 3 or #line > 300 then return false end
    if not line:match("^[hg] ") or line:sub(-1) == " " or line:find("  ", 1, true) then return false end
    return line:sub(3):match("^[0-9a-z/_: %-]+$") ~= nil
end

function C.encodeHost(h)
    local line = table.concat({ "h", "sp", C.VERSION, tostring(h.n or 0), h.state or "idle", tostring(h.run or 0),
        tostring(h.diff or 0), h.omega and "1" or "0", C.tok(h.boss1), C.tok(h.boss2), tostring(h.wave or 0),
        tostring(h.mk or 0), tostring(h.mtype or 0), C.tok(h.malias), tostring(math.max(1, math.min(4, h.players or 1))), C.tok(h.xs) }, " ")
    return C.lineOk(line) and line or nil
end
function C.encodeGuest(g)
    local line = table.concat({ "g", "sp", C.VERSION, tostring(g.n or 0), g.state or "idle", tostring(g.run or 0),
        tostring(g.diff or 0), tostring(g.wave or 0), WHY[g.why or "-"] and (g.why or "-") or "-" }, " ")
    return C.lineOk(line) and line or nil
end
-- (v20) the state line and back: {run, mods = {[wave] = place}, events = {[mk] = {mtype, malias}}}, nil for another version
function C.encodeState(run, mods, events)
    local m = {}
    for w, place in pairs(mods or {}) do if math.type(place) == "integer" then m[#m + 1] = w .. ":" .. place end end
    table.sort(m)
    local line = table.concat({ "h", "spst", C.VERSION, tostring(run), #m > 0 and table.concat(m, "/") or "-",
        #events > 0 and table.concat(events, " ") or "-" }, " ")
    return C.lineOk(line) and line or nil
end
function C.decodeState(text)
    local f = words(text)
    local run = int(f[4], 1, 255)
    if f[1] ~= "h" or f[2] ~= "spst" or f[3] ~= C.VERSION or not run or not f[6] then return nil end
    local t = { run = run, mods = {}, events = {} }
    for w, place in f[5]:gmatch("(%d+):(%d+)") do t.mods[tonumber(w)] = tonumber(place) end
    for i = 6, #f do
        local mk, ty, alias = f[i]:match("^(%d+):(%d+):(.+)$")
        if mk then t.events[tonumber(mk)] = { tonumber(ty), alias } end
    end
    return t
end
-- nil when the text is not an sp line at all; { bad = "ver", ver = ... } when it is one from another version
function C.decode(text)
    local f = words(text)
    if f[2] ~= "sp" or (f[1] ~= "h" and f[1] ~= "g") then return nil end
    if f[3] ~= C.VERSION then return { bad = "ver", ver = f[3], role = f[1] } end
    if f[1] == "h" then
        if #f ~= 16 or not HOST_STATES[f[5]] then return nil end
        local h = { role = "h", ver = f[3], n = int(f[4], 0, 1e9), state = f[5], run = int(f[6], 0, 255), diff = int(f[7], 0, 5),
            omega = f[8] == "1", boss1 = f[9] ~= "-" and f[9] or nil, boss2 = f[10] ~= "-" and f[10] or nil,
            wave = int(f[11], 0, 99), mk = int(f[12], 0, 1e6), mtype = int(f[13], 0, 255), malias = f[14] ~= "-" and f[14] or nil, players = int(f[15], 1, 4) }
        if f[16] ~= "-" then
            local xw, xs = f[16]:match("^(%d+):(%d+)$")
            h.xw, h.xs = int(xw, 1, 99), int(xs, 0, 999)
            if not (h.xw and h.xs) then return nil end
        end
        if not (h.n and h.run and h.diff and h.wave and h.mk and h.mtype and h.players) then return nil end
        return h
    end
    if #f ~= 9 or not GUEST_STATES[f[5]] or not WHY[f[9]] then return nil end
    local g = { role = "g", ver = f[3], n = int(f[4], 0, 1e9), state = f[5], run = int(f[6], 0, 255), diff = int(f[7], 0, 5),
        wave = int(f[8], 0, 99), why = f[9] }
    if not (g.n and g.run and g.diff and g.wave) then return nil end
    return g
end

-- the bridge's status from spnet's state (spnet.lua parse): the same fields v3 read from Online's status file
function C.fromNet(n, available)
    local s = { online = available and n.loaded or false }
    if not s.online then return s end
    s.steam = n.steam
    s.mode = (n.role == "host" or n.role == "creating") and "host" or ((n.role == "guest" or n.role == "joining") and "guest" or "none")
    s.role = n.role
    s.lobbyMode = n.mode
    s.linked = n.linked == true
    s.members = n.members
    s.friend = n.partnerName
    s.loopback = n.loopback
    s.fail = n.fail   -- (v8) sbonet: SBO's fail=alldown on the host
    s.rev = n.rev     -- (v13) sbonet: how many times SBO's group revived us in this run
    s.wait = n.wait == true   -- (v21) sbonet: a guest's lost link may come back
    local last = n.notices[#n.notices]
    if last then s.noticeN, s.noticeText = last.n, last.text end
    s.ingame = {}
    for _, f in ipairs(n.ingame or {}) do s.ingame[#s.ingame + 1] = { id = f.id, lobby = f.lobby, name = f.name } end
    table.sort(s.ingame, function(a, b) if (a.lobby ~= nil) ~= (b.lobby ~= nil) then return a.lobby ~= nil end; return a.name:lower() < b.name:lower() end)
    s.friendsOnline = {}
    for _, f in ipairs(n.online or {}) do s.friendsOnline[#s.friendsOnline + 1] = { id = f.id, name = f.name } end
    table.sort(s.friendsOnline, function(a, b) return a.name:lower() < b.name:lower() end)
    s.games, s.search, s.searchId = n.games or {}, n.search or "idle", n.searchId
    return s
end

-- obj = C.new{ net = <spnet object>, clock = fn, log = fn }
function C.new(o)
    local self = { net = o.net, clock = o.clock or os.clock, log = o.log or function() end, status = { online = false },
        n = 0, lastLine = nil, lastSentAt = -100, run = 0, state = "idle", gstate = "idle", host = nil, guests = {},
        mk = 0, mtype = 0, malias = nil, events = {}, told = {}, applied = 0, notices = {}, follower = false }
    local net = self.net

    -- (v20) a member's line: a guest keeps the host's in self.host and leaves the other guests' alone. The host keeps
    -- each guest's in self.guests by her SteamID. at: when it came, for each line (a heartbeat is the same text again).
    local function hear(from, text)
        local p, mode = C.decode(text), self.status.mode
        if not p or not ((mode == "host" and p.role == "g") or (mode == "guest" and p.role == "h")) then return end
        local was = p.role == "g" and self.guests[from] or p.role == "h" and self.host or nil
        p.at = self.clock()
        if p.role == "g" then self.guests[from] = p else self.host = p end
        if p.bad then
            if not (was and was.bad) then self.log("COOP partner runs Survival Protocol " .. tostring(p.ver) .. ", we run " .. C.VERSION) end
        elseif not was or was.state ~= p.state or was.run ~= p.run or was.mk ~= p.mk then self.log("COOP in: " .. from .. " " .. text) end
    end

    function self.poll()
        local was = self.status
        local n = net and net.tick() or { loaded = false }
        self.status = C.fromNet(n, net and net.available())
        local s = self.status
        if s.mode ~= was.mode or s.linked ~= was.linked then
            self.log(string.format("COOP link: %s%s%s", s.mode or "none", s.linked and " linked" or "", s.friend and (" with " .. s.friend) or ""))
            self.host, self.guests, self.shared = nil, {}, nil   -- another role or link: no old line counts
        end
        -- the members' host / guest lines (reliable messages; anything else is for other modules)
        for _, m in ipairs(net and net.take() or {}) do
            if m.reliable and (m.text:sub(1, 5) == "h sp " or m.text:sub(1, 5) == "g sp ") then
                if s.linked then hear(m.from or "-", m.text) end
            elseif m.reliable and m.text:sub(1, 7) == "h spst " then
                if s.linked and s.mode == "guest" then self.shared = C.decodeState(m.text) or self.shared end
            elseif self.onMessage then pcall(self.onMessage, m) end
        end
        return s
    end
    -- (v2) the friends who host right now (in a lobby), in menu order; pick = which one J joins (cycled by K)
    function self.hosting()
        local t = {}
        for _, f in ipairs(self.status.ingame or {}) do if f.lobby then t[#t + 1] = f end end
        return t
    end
    function self.joinTarget()
        local h = self.hosting()
        if #h == 0 then return nil end
        self.pick = ((self.pick or 1) - 1) % #h + 1
        return h[self.pick], #h
    end
    -- (v3) the invite popup's list: friends in Stellar Blade first (not already hosting), then online ones; max entries.
    -- nil when Online's DLL can't invite one friend directly (no online lines).
    function self.inviteList(max)
        local st = self.status
        if not st.friendsOnline then return nil end
        local t = {}
        for _, f in ipairs(st.ingame or {}) do
            if #t >= (max or 9) then break end
            t[#t + 1] = { id = f.id, name = f.name, tag = f.lobby and "IN A CO-OP GAME" or "IN STELLAR BLADE", lit = not f.lobby }
        end
        for _, f in ipairs(st.friendsOnline) do
            if #t >= (max or 9) then break end
            t[#t + 1] = { id = f.id, name = f.name, tag = "ONLINE", lit = false }
        end
        return t, #(st.ingame or {}) + #st.friendsOnline
    end
    function self.role() local m = self.status.mode; return (m == "host" or m == "guest") and m or nil end
    function self.linked() return self.status.linked == true end
    function self.friend() return self.status.friend or "your friend" end
    -- (v9) the run's players: the host counts a guest only while her line is in his run (arena or run) and (v20) at most
    -- STALE_S old: a guest who left sends none
    function self.players()
        if self.role() ~= "host" then return self.host and self.host.players or 1 end
        local n = 1
        for _, p in pairs(self.guests) do
            if self.state ~= "idle" and not p.bad and p.run == self.run and (p.state == "arena" or p.state == "run")
                and self.clock() - p.at <= C.STALE_S then n = n + 1 end
        end
        return math.min(4, n)
    end
    -- host public | host friends | host (= friends) | join <lobby> | leave | invite [<steam id>] | find | loopback on|off
    function self.request(word)
        if not (net and net.available()) then return false, "co-op is unavailable (spnet.dll not loaded)" end
        if self.status.steam ~= "ready" and word ~= "loopback on" and word ~= "loopback off" then return false, "Steam is not ready yet" end
        if word == "host" then word = "host friends" end
        net.cmd(word)
        self.log("COOP request " .. word)
        return true
    end
    function self.send(line, force)
        if not line or not self.linked() then return false end
        local now = self.clock()
        if line == self.lastLine and not force and now - self.lastSentAt < C.HEARTBEAT_S then return true end
        net.cmd("send r " .. line)
        if line ~= self.lastLine then self.log("COOP out: " .. line) end
        self.lastLine, self.lastSentAt = line, now
        return true
    end
    -- (v20) the state line goes out when it changed or a guest of the run has not had it (told: by SteamID). A guest who
    -- left the run or sends no line any more is forgotten, so she gets it again when she is back.
    function self.sendState(mods)
        local line, news = C.encodeState(self.run, mods, self.events), false
        for id in pairs(self.told) do if not self.guests[id] then self.told[id] = nil end end
        for id, p in pairs(self.guests) do
            local here = not p.bad and p.run == self.run and self.clock() - p.at <= C.STALE_S
            if here and self.told[id] ~= line then news = true end
            self.told[id] = here and line or nil
        end
        if news and line then net.cmd("send r " .. line); self.log("COOP out: " .. line) end
    end
    -- (v20) on a guest: the modifier the host rolled on wave w of this run (its place in GEN.MODS), nil when not known
    function self.hostMod(w)
        local t = self.role() == "guest" and self.shared
        return t and t.run == self.run and t.mods[w] or nil
    end
    -- unreliable (positions and the like): the newest replaces the older, nothing is resent
    function self.sendFast(text)
        if not self.linked() or not text or text == "" then return false end
        net.cmd("send u " .. text)
        return true
    end
    -- what the browser shows: lobby data the host keeps up to date (sp_diff, sp_state)
    function self.lobbyData(key, value)
        if net and self.status.mode == "host" then net.cmd("data " .. key .. " " .. tostring(value)) end
    end
    -- (v21) a guest in the host's run whose link is lost for now: she is held at her wave (no wave of her own, a death is
    -- down) for C.WAIT_S. Back in his run she plays on when he is still in her wave. Else she is held until his next wave,
    -- as a late joiner. True while she waits. gone(why) ends her run.
    function self.waitLink(s, p, env, gone)
        local now, w = self.clock(), self.away
        local mine = self.inHost ~= nil and self.inHost == self.run and self.hostEnd ~= self.run and self.role() ~= "host"
        if not mine then self.away = nil; return false end   -- her run is over, off or not his
        if s.wait and not w then
            w = { at = now, held = self.hold ~= nil }
            self.away, self.hold, self.joinNow = w, self.hold or (env.wave and env.wave()) or 0, nil
            self.log(string.format("COOP: the link to the host is lost - held at wave %d for %d s at most", self.hold, C.WAIT_S))
        end
        if not w then return false end
        if s.wait then w.last = now end
        local fresh = not s.wait and self.linked() and p and not p.bad and p.at > w.last
        if not fresh and now - w.at >= C.WAIT_S then
            self.away = nil
            gone(string.format("no way back to the host in %d s", C.WAIT_S))
            return false
        end
        if not fresh then
            if not s.wait and not self.linked() then self.away = nil; return false end   -- no rejoin any more: he is gone
            if env.held then env.held(self.hold) end
            return true
        end
        self.away, self.joinNow = nil, nil
        if p.state ~= "arena" and p.state ~= "run" or p.run ~= self.run then   -- his end is read from his line, with her hold
            if p.state ~= "win" and p.state ~= "end" then gone("the host is in another run") end
            return false
        end
        if not w.held and p.wave == (env.wave and env.wave()) then
            self.hold = nil
            self.log("COOP: back with the host in the same wave")
            if env.back then env.back() end
        else
            self.hold, self.applied = p.wave, p.mk
            self.log(string.format("COOP: back with the host at wave %d - held until his next wave", p.wave))
        end
        return false
    end
    -- the host's phase events (wave / boss phases), for the guest's follower mode
    function self.mark(zeType, alias)
        if self.role() ~= "host" or self.state == "idle" then return end
        self.mk, self.mtype, self.malias = self.mk + 1, zeType or 0, C.tok(alias)
        self.events[#self.events + 1] = self.mk .. ":" .. self.mtype .. ":" .. self.malias
        if #self.events > C.EVENTS then table.remove(self.events, 1) end
    end
    return self
end

-- One step of the bridge (every TICK_MS). env (all optional except as used):
--   inMenu()       our difficulty menu is up and no run is armed
--   inRun()        a run is armed / running;  arena() Eve is on the arena floor (load-in done)
--   runDiff()      difficulty of the armed run (1-5), omega() its Omega flag
--   bossKeys()     the two boss pool keys of this run (nil before the arena load)
--   mods()         (v20) host: the modifiers rolled so far, {[wave] = place in GEN.MODS}
--   wave()         the counted wave;  over() the run ended (death or win)
--   canPlay(d, omega)    this player has unlocked that difficulty
--   selectRow(d, omega)  move the menu list onto that difficulty
--   setBosses(k1, k2)    use the host's two bosses
--   runPhase(zeType, alias)  start a phase event as the host did (follower mode)
--   notice(big, small, key)  a message on screen (v5: key = which notice, e.g. r3menu);  followOn() follower mode allowed (debugflag coopfollow)
--   joinAtWave(w)  (v7) the counter goes to w-1; gives the phase event (type, alias) that spawns wave w;  held(w) (v7) held at host wave w
--   revived(k)  (v13) SBO's revive count of this run rose to k
--   back()  (v21) guest: her link came back while the host is still in her wave: she plays on
--   allDown()  (v8) host: every player of the run is down (SBO);  hostEnded(won)  (v8) guest: the host's run ended
--              (v9: or he left; won = he cleared the last wave)
function C.step(self, env)
    local s = self.poll()
    local role = self.role()
    local p = self.host   -- the host's line, on a guest
    local function say(key, big, small)
        if self.notices[key] then return end
        self.notices[key] = true
        self.log("COOP notice: " .. big .. (small and (" | " .. small) or ""))
        if env.notice then env.notice(big, small, key) end   -- (v5) the key too
    end
    local function forget(prefix) for k in pairs(self.notices) do if k:sub(1, #prefix) == prefix then self.notices[k] = nil end end end
    -- (v9) the host's run is gone while hers (in his run) is on: hers ends, once per run
    local function hostGone(why, won)
        if self.inHost ~= self.run or self.hostEnd == self.run or self.gstate == "refuse" then return end
        if not (env.inRun and env.inRun()) or (env.over and env.over()) then return end
        self.hostEnd = self.run
        self.log("COOP: " .. why .. " - ending ours")
        if env.hostEnded then env.hostEnded(won == true) end
    end
    -- (v13) SBO's group revived us (the same pawn): its count rose. (v14) Only a read, linked head counts: a failed
    -- read or sbo off's head (no rev) keeps the base, so the next good read is no false rise.
    if s.online and s.linked then
        local rev = s.rev or 0
        if rev > (self.rev or 0) and env.revived then env.revived(rev) end
        self.rev = rev
    end
    -- (v11) her run is over or off: she is in no host run any more (N1)
    if not (env.inRun and env.inRun()) or (env.over and env.over()) then self.inHost, self.hostEnd = nil, nil end
    if self.waitLink(s, p, env, hostGone) then return end
    local inRun = env.inRun and env.inRun()
    local function hostLine()
        local k1, k2 = nil, nil
        if env.bossKeys then k1, k2 = env.bossKeys() end
        return { n = self.n, state = self.state, run = self.state ~= "idle" and self.run or 0,
            diff = inRun and env.runDiff and env.runDiff() or 0, omega = inRun and env.omega and env.omega() or false,
            boss1 = k1, boss2 = k2, wave = env.wave and env.wave() or 0, mk = self.mk, mtype = self.mtype, malias = self.malias, players = self.players(), xs = self.xs }
    end
    -- (v22) the host won: his line of that moment stands for WAIT_S or until his next run, at home and with no one linked
    -- too. A guest who lost the link before the win reads it when she is back.
    if role ~= "host" then self.won = nil
    elseif not inRun then
        if self.won then self.won.home = true end
        if self.won and self.clock() - self.won.at >= C.WAIT_S then self.won = nil end
    elseif self.won and self.won.home then self.won, self.state = nil, "idle"   -- his next run
    elseif not self.won and (self.state == "arena" or self.state == "run") and env.won and env.won() then
        self.state = "win"
        self.won = { at = self.clock(), line = hostLine() }
    end
    if not role or not self.linked() then
        hostGone("the link to the host dropped")
        -- (v10) the host down when the guest's link dropped: SBO's fail=alldown still fails his run
        if role == "host" and s.fail == "alldown" and env.allDown and env.inRun and env.inRun() and not (env.over and env.over()) then
            self.log("COOP: all players down (no one linked) - the run fails")
            env.allDown()
        end
        if self.follower then self.follower = false; self.log("COOP follower mode off (no link)") end
        self.hold, self.joinNow = nil, nil
        -- (v21) a host whose last guest is gone keeps his run's number and its phase marks: she may come back to it
        if role == "host" and self.state ~= "idle" and (inRun or self.won) then return end
        if self.state ~= "idle" or self.gstate ~= "idle" then self.state, self.gstate = "idle", "idle"; forget("") end
        return
    end
    local old = p and p.bad and p or nil   -- another version of Survival Protocol: the host's, or a guest's
    for _, q in pairs(self.guests) do if q.bad then old = q end end
    if old then
        say("ver", "CO-OP: VERSION MISMATCH", string.format("You run Survival Protocol %s, %s runs %s", C.VERSION, self.friend(), tostring(old.ver)))
    end
    local ok = p and not p.bad
    if role == "host" then
        local over = env.over and env.over()
        if inRun then
            if self.state == "idle" then
                self.run = self.run % 255 + 1; self.state = "ask"; self.mk, self.mtype, self.malias, self.xs, self.events = 0, 0, nil, nil, {}
                forget("r"); self.log(string.format("COOP host run %d: difficulty %s%s", self.run, tostring(env.runDiff and env.runDiff()), env.omega and env.omega() and " (Omega)" or ""))
            end
            if s.fail == "alldown" and not over and env.allDown then   -- (v8) SBO: every player is down
                self.log("COOP: all players down - the run fails")
                env.allDown()
                over = env.over and env.over()
            end
            if over then self.state = (env.won and env.won()) and "win" or "end"   -- (v12)
            elseif env.arena and env.arena() then self.state = ((env.wave and env.wave() or 0) >= 1) and "run" or "arena" end
        else
            if self.state ~= "idle" and not self.won then self.state = "idle"; forget("r") end
        end
        if inRun then self.sendState(env.mods and env.mods()) end   -- before the host line: a guest reads both in one step
        self.send(C.encodeHost(self.won and self.won.line or hostLine()))
        local told = false   -- a guest's line said more than "on the way"
        for _, mine in pairs(inRun and self.guests or {}) do
            if not mine.bad and mine.run == self.run then
                if mine.state == "refuse" then told = true; say("r" .. self.run .. "refuse", "CO-OP", string.format("%s can't join this run (%s)", self.friend(), mine.why))
                elseif mine.state == "arena" or mine.state == "run" then told = true; say("r" .. self.run .. "ready", "PARTNER READY", self.friend() .. " is in the arena")
                elseif mine.state == "end" then told = true; say("r" .. self.run .. "end", "CO-OP", self.friend() .. " is out of the run") end
            end
        end
        if not told and (self.state == "arena" or self.state == "run") then
            say("r" .. self.run .. "wait", "WAITING FOR PARTNER", self.friend() .. " is still on the way")
        end
        return
    end
    -- guest
    local hostRun = ok and p.state ~= "idle" and p.run > 0 and p or nil
    local why = "-"
    if hostRun and self.run ~= hostRun.run then
        self.run = hostRun.run; forget("r"); self.applied = hostRun.mk; self.bossSet = nil   -- (v7) old marks are not replayed
        self.log(string.format("COOP host started run %d on difficulty %d%s", hostRun.run, hostRun.diff, hostRun.omega and " (Omega)" or ""))
        self.hold, self.joinNow = hostRun.wave >= 1 and hostRun.wave or nil, nil
        if self.hold then self.log(string.format("JOIN: held until the host's next normal wave (host wave %d)", hostRun.wave)) end
    end
    if hostRun and hostRun.boss1 and hostRun.boss2 and self.bossSet ~= hostRun.boss1 .. "/" .. hostRun.boss2 and env.setBosses then
        if env.setBosses(hostRun.boss1, hostRun.boss2) then self.bossSet = hostRun.boss1 .. "/" .. hostRun.boss2 end
    end
    if inRun then
        local d, om = env.runDiff and env.runDiff(), env.omega and env.omega() or false
        if hostRun and (d ~= hostRun.diff or om ~= hostRun.omega) then
            self.gstate, why = "refuse", "diff"
            say("r" .. self.run .. "diff", "CO-OP", "You started another difficulty than the host - this run is solo")
        elseif env.over and env.over() then self.gstate = "end"
        elseif env.arena and env.arena() then self.gstate = ((env.wave and env.wave() or 0) >= 1) and "run" or "arena"
        else self.gstate = "loading" end
    elseif hostRun and env.canPlay and not env.canPlay(hostRun.diff, hostRun.omega) then
        self.gstate, why = "refuse", "locked"
        say("r" .. self.run .. "locked", "CO-OP", "The host's difficulty is still locked for you - finish the one before it first")
    elseif hostRun and env.inMenu and env.inMenu() then
        self.gstate = "menu"
        if not self.notices["r" .. self.run .. "row"] and env.selectRow then env.selectRow(hostRun.diff, hostRun.omega) end
        say("r" .. self.run .. "row", "CO-OP RUN STARTED", string.format("%s is starting - press Start to join", self.friend()))
    elseif hostRun then
        self.gstate = "idle"
        say("r" .. self.run .. "menu", "CO-OP RUN STARTED", string.format("%s is starting - open Survival Protocol and press Start", self.friend()))
    else
        self.gstate = "idle"
    end
    local done = hostRun and (hostRun.state == "end" or hostRun.state == "win")   -- (v12) the host's run is over
    if hostRun and not done and inRun and (self.gstate == "loading" or self.gstate == "arena" or self.gstate == "run") then self.inHost = self.run end
    -- (v8) the host's run ended while hers is on: it ends too (once per run). (v12) win is the team's win at once; a host who left ends it.
    if hostRun and hostRun.state == "win" then hostGone("the host won the run", true)   -- (v12) the team's win
    elseif done then hostGone("the host's run ended")
    elseif not hostRun then hostGone("the host left the run") end
    -- follower mode (Phase 2, debugflag coopfollow): the host's run, the same difficulty, both in it
    local follow = env.followOn and env.followOn() and hostRun and inRun and self.gstate ~= "refuse" and self.gstate ~= "end"
        and not done or false
    if follow ~= self.follower then self.follower = follow; self.log("COOP follower mode " .. (follow and "ON" or "off")) end
    -- (v7) drop-in: the hold ends with the host's run. Until she is in the arena the next wave counts from the host's newest.
    if self.hold and not (hostRun and not done) then self.hold, self.joinNow = nil, nil end
    if self.hold then
        local hw = hostRun.wave
        local here = inRun and (self.gstate == "arena" or self.gstate == "run")
        if not here then self.hold, self.joinNow = math.max(self.hold, hw), nil end
        local w = here and (self.joinNow and hw + 1 or (hw > self.hold and hw)) or nil
        if w == 10 and self.joinNow then w = 11 end   -- her starter died: the next normal wave
        if w and w >= 2 and w < 20 and w ~= 10 then
            self.hold, self.joinNow, self.applied = nil, nil, hostRun.mk
            self.log(string.format("JOIN: wave %d with the host", w))
            local ty, alias = nil, nil
            if env.joinAtWave then ty, alias = env.joinAtWave(w) end
            if alias and env.runPhase then env.runPhase(ty, alias) end
        elseif env.held then env.held(self.hold) end
    end
    if self.follower and not self.hold and hostRun.mk > self.applied and hostRun.malias and env.runPhase then
        -- (v20) the host's line names his newest event. One she missed between two reads comes from his state line, in order.
        for mk = math.max(self.applied + 1, hostRun.mk - C.EVENTS + 1), hostRun.mk do
            local e = mk == hostRun.mk and { hostRun.mtype, hostRun.malias } or self.shared and self.shared.run == self.run and self.shared.events[mk]
            if e then
                self.log(string.format("COOP follow: host phase event #%d %s (type %d)", mk, e[2], e[1]))
                env.runPhase(e[1], e[2])
            else self.log(string.format("COOP follow: host phase event #%d is not known - skipped", mk)) end
        end
        self.applied = hostRun.mk
    end
    if inRun and hostRun and (self.gstate == "arena" or self.gstate == "run") then
        if hostRun.state == "arena" or hostRun.state == "run" then say("r" .. self.run .. "ready", "PARTNER READY", self.friend() .. " is in the arena")
        elseif done then say("r" .. self.run .. "end", "CO-OP", self.friend() .. " is out of the run")
        else say("r" .. self.run .. "wait", "WAITING FOR PARTNER", self.friend() .. " is still on the way") end
    end
    self.send(C.encodeGuest({ n = self.n, state = self.gstate, run = hostRun and self.run or 0,
        diff = inRun and env.runDiff and env.runDiff() or 0, wave = env.wave and env.wave() or 0, why = why }))
end

return C
