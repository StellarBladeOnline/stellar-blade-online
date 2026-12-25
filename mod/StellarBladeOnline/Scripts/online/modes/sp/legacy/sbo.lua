-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Survival Protocol's sbo.lua at sp-port-base (2e9967b), loaded by online/modes/sp/legacy/host.lua; unchanged apart from this header, its comments (their version history, AI tool names and chat quotes removed) and the edits marked (SBO port): sbo_dir also finds SBO's folder from SP's folder StellarBladeOnline\SurvivalProtocol inside it; and (SBO Online): a run of Online is armed with the SBO server's open. M.online reads the server's state SBO writes. M.settle gives a result the words the server takes. party= in a request is the run id all players share.
-- Version history: see Survival Protocol's repository at sp-port-base (2e9967b).
-- SP's link to Stellar Blade Online's files. SP writes in its own folder
-- (Mods\RoguelikeMode\) and reads in SBO's sibling folder (Mods\StellarBladeOnline\). All file access goes through the
-- io table given to init, so tests run without the game.
local M = {}
local BS = string.char(92)
local env = { dir = nil, io = nil, log = function() end }

-- (lua486) io = {read, write, remove, rename, exists}; dir = SP's folder
function M.init(o)
    env.dir, env.io, env.log = o.dir, o.io, o.log or function() end
end

local function sep() return env.dir and env.dir:find(BS, 1, true) and BS or "/" end
local function trim(d) return (d:gsub("[/" .. BS .. "]+$", "")) end
local function read(path) return env.io.read(path) end

-- (lua486) SP's folder with its last part RoguelikeMode replaced by StellarBladeOnline; nil when it does not end that
-- way
-- (SBO port) SP's folder StellarBladeOnline\SurvivalProtocol inside SBO's folder gives that StellarBladeOnline folder
function M.sbo_dir()
    if not env.dir then return nil end
    local d = trim(env.dir)
    local inside = d:match("^(.*[/" .. BS .. "]StellarBladeOnline)[/" .. BS .. "]SurvivalProtocol$")
    if inside then return inside end
    local head = d:match("^(.*[/" .. BS .. "])RoguelikeMode$")
    return head and head .. "StellarBladeOnline"
end

-- (lua486) SBO's DLL is there and mods.txt (next to both folders) has "StellarBladeOnline : 1", or SBO's folder has
-- enabled.txt and mods.txt has no "StellarBladeOnline : 0" line. A UTF-8 BOM at the start of mods.txt is ignored.
function M.installed()
    local d = M.sbo_dir()
    if not d or not env.io.exists(d .. sep() .. "StellarBladeOnline.dll") then return false end
    local txt = (read(d:match("^(.*)[/" .. BS .. "]StellarBladeOnline$") .. sep() .. "mods.txt") or ""):gsub("^\239\187\191", "")
    local off = false
    for line in txt:gmatch("[^\r\n]+") do
        local v = line:match("^%s*StellarBladeOnline%s*:%s*([01])%s*$")
        if v == "1" then return true end
        off = off or v == "0"
    end
    return not off and env.io.exists(d .. sep() .. "enabled.txt") and true or false
end

-- (lua486) with <name> missing, its <name>.tmp: SBO's write removes the file before its rename, so a failed rename
-- leaves only the complete .tmp
local function sbo_file(name)
    local d = M.sbo_dir()
    local p = d and d .. sep() .. name
    return p and (read(p) or read(p .. ".tmp"))
end

-- (lua486) key=value lines after a first line version=1; nil when the first line is anything else
local function kv(text)
    if type(text) ~= "string" then return nil, "no file" end
    local first, out = true, {}
    for line in text:gmatch("[^\r\n]+") do
        local k, v = line:match("^([%w_]+)=(.*)$")
        if first then
            if k ~= "version" or v ~= "1" then return nil, "version is not 1" end
            first = false
        elseif k then out[k] = v end
    end
    if first then return nil, "empty file" end
    return out
end

local function num(v, lo, hi)
    local n = math.tointeger(tonumber(v))
    return n and n >= lo and n <= hi and n or nil
end

local ROLE = { solo = true, host = true, guest = true }

function M.request()
    local t, why = kv(sbo_file("sbo-sp-request.txt"))
    if not t then return nil, why end
    local function id(v) return v and #v <= 40 and not v:find("[^%w_-]") and v ~= "" and v or nil end
    local r = {
        run = id(t.run), party = id(t.party),   -- (SBO Online) party: the host's run id, for a guest whose own differs
        steamid = t.steamid and t.steamid:match("^%d+$"), slot = num(t.slot, 0, 4), tier = num(t.tier, 1, 6),
        role = ROLE[t.role] and t.role, kind = t.kind,
        online = t.online == "1" or nil, open = t.open == "1",   -- (SBO Online) online=1: the open below is the SBO server's
    }
    for _, k in ipairs({ "run", "steamid", "slot", "tier", "role" }) do
        if r[k] == nil then return nil, "missing or bad " .. k end
    end
    if t.party and not r.party then return nil, "missing or bad party" end
    if r.kind ~= nil and r.kind ~= "raid" then return nil, "missing or bad kind" end   -- (lua490) SBO's own reader's rule
    return r
end

function M.player()
    local p = (sbo_file("sbo-sp-player.txt") or ""):match("^%s*(%d+)%s*$")
    if p then return p end
    local t = kv(sbo_file("sbo-sp-request.txt"))
    return t and t.steamid and t.steamid:match("^%d+$") or nil
end

function M.bought()
    local set, p = {}, M.player()
    local txt = p and sbo_file("sbo-sp-bought-" .. p .. ".txt")
    for line in (txt or ""):gmatch("[^\r\n]+") do
        local id = line:match("^%s*(.-)%s*$")
        if id ~= "" and id:sub(1, 1) ~= "#" then set[id] = true end
    end
    return set
end

-- (lua486) the run id of the result SP last wrote (sbo-result.txt in SP's folder); nil when there is none
function M.last_result_run()
    local t = env.dir and kv(read(trim(env.dir) .. sep() .. "sbo-result.txt"))
    return t and t.run or nil
end

-- (lua486) the run SBO asked for, or nil and why. Refused: no request, a run that already has a result, a tier not
-- 1-6, a tier the run does not play (played, when given), a locked tier for a solo or a host. A guest plays the host's
-- tier: open says whether it was open for the guest at the start (its clear counts only then).
-- (lua488) a refusal SBO waits for (a locked tier, a stage that plays another tier) also gives the word for why=.
function M.arm(req, last_run, unlocked, played)
    if not req then return nil, "no request" end
    if req.run == last_run then return nil, "run " .. tostring(req.run) .. " already has a result" end
    if math.type(req.tier) ~= "integer" or req.tier < 1 or req.tier > 6 then return nil, "tier is not 1-6" end
    -- (lua491) kind=raid is armed like any run of its tier (the same stage, the same lock rule). main.lua plays the tier's
    -- final boss alone (rlRaidBegin) and ends the raid as a loss with why=waves when the stage's waves start (rlRaidWaves).
    if played and played ~= req.tier then return nil, "the run plays tier " .. tostring(played) .. ", not " .. req.tier, "stage" end
    local open
    if req.online then open = req.open == true      -- (SBO Online) the SBO server's answer, never progress.txt
    else open = unlocked(req.tier) and true or false end
    if req.role ~= "guest" and not open then return nil, "tier " .. req.tier .. " is locked", "locked" end
    return { run = req.run, party = req.party, steamid = req.steamid, slot = req.slot, tier = req.tier, role = req.role, open = open, kind = req.kind,
        online = req.online }
end

-- (SBO Online) the SBO server's SP state, which SBO writes to sbo-sp-online.txt in its folder while in Online and removes
-- out of it: {tiers = {[t] = {open, clears, subwins, best}}, owned = set of ids}, or nil (not in Online, or a bad file)
function M.online()
    local text = sbo_file("sbo-sp-online.txt")
    if type(text) ~= "string" or not text:match("^version=1\r?\n") then return nil end
    local st = { tiers = {}, owned = {} }
    for line in text:gmatch("[^\r\n]+") do
        local t, open, clears, subwins, best = line:match("^tier=(%d)|([01])|(%d+)|(%d+)|(%d+)$")
        local id = line:match("^owned=([%w_%-]+)$")
        if t and num(t, 1, 6) then
            st.tiers[num(t, 1, 6)] = { open = open == "1", clears = tonumber(clears), subwins = tonumber(subwins), best = tonumber(best) }
        elseif id then st.owned[id] = true end
    end
    return st
end

-- (lua488) a Boss Challenge SBO started natively from the co-op save (SP's menu never open): at the LoadMap pre-hook,
-- {difficulty, omega} from the request's tier (6 = difficulty 5 as Omega), or nil, why and the word of M.arm. Refused
-- by M.arm's rules plus one: a request seen at an earlier map load (seen_run) is stale. SBO writes a new run after its
-- reload, right before its start. A request left by a crash is seen at the title (no stage world) and arms no run. A
-- request left by a failed start arms the next load once: SBO removes it after a refused start.
function M.start(req, last_run, seen_run, unlocked)
    if req and req.run == seen_run then return nil, "run " .. tostring(req.run) .. " was seen at an earlier map load" end
    local a, why, word = M.arm(req, last_run, unlocked)
    if not a then return nil, why, word end
    return { difficulty = math.min(a.tier, 5), omega = a.tier == 6 }
end

-- (SBO Online) the word for a host who leaves a run that had 2 or more players: fail pays her the cleared waves as a lost
-- run does, quit pays her nothing. This one line decides it.
M.HOST_LEFT = "fail"
-- (SBO Online) a run's end in the words the SBO server takes from that role: a guest says fail, left or host, final only
-- with 20 waves. It takes one result for each player and run, so a refused one is lost. played: she counted a wave
-- herself; shared: the run had 2 or more players at some wave. Gives ended, waves, subboss and final. A raid's result goes
-- to world.raids and keeps its words.
function M.settle(a, ended, waves, subboss, final, played, shared)
    final = final == true or ended == "clear"
    if a.role == "guest" and ended == "quit" then return "left", waves, subboss, final end   -- she leaves the host's run
    if a.kind == "raid" then return ended, waves, subboss, final end
    if a.role == "guest" and final then   -- the team won, on her own screen or on the host's line
        if ended == "clear" or played then return "host", 20, subboss, true end
        return "host", 0, false, false
    end
    if ended == "quit" and shared then ended = M.HOST_LEFT end
    return ended, waves, subboss, final
end

-- (lua486) the result of an armed run: ended clear, fail or quit. Waves stay in 0-20, the range SBO's reader accepts.
-- (v5) joined: the first wave this player played, 1-20 (SBO's reader's range), 1 when not given (present from the start).
function M.result_for(a, ended, waves, subboss, final, joined)
    return { run = a.run, steamid = a.steamid, slot = a.slot, tier = a.tier, role = a.role, open = a.open, kind = a.kind, ended = ended,
        waves = math.max(0, math.min(20, math.floor(tonumber(waves) or 0))), subboss = subboss and true or false, final = final and true or false,
        joined = math.max(1, math.min(20, math.floor(tonumber(joined) or 1))),
        why = a.why }   -- (lua491) set on an armed run only by a raid lost to the waves
end

local function b(v) return v and 1 or 0 end
function M.result_text(r)
    return string.format("version=1\nrun=%s\nsteamid=%s\nslot=%d\ntier=%d\nwaves=%d\nsubboss=%d\nfinal=%d\nended=%s\nrole=%s\nopen=%d\njoined=%d\n",
        r.run, r.steamid, r.slot, r.tier, r.waves, b(r.subboss), b(r.final), r.ended, r.role, b(r.open), r.joined or 1)
        .. (r.kind and ("kind=" .. r.kind .. "\n") or "")   -- (lua490) kind=raid only
        .. (r.why and ("why=" .. r.why .. "\n") or "")   -- (lua488) a refused start only
end

-- (lua488) the result of a refused start SBO waits for: ended=quit, nothing played, why=<word>
function M.refused_text(req, word)
    local r = M.result_for(req, "quit", 0)
    r.open, r.why = false, word
    return M.result_text(r)
end

local function failed(why) env.log("sbo: " .. why) return false, why end

-- (lua486) tmp file, then remove the target, then rename: a reader never sees half a file. A failed write of the
-- .tmp or a failed rename logs one line and returns false plus the reason.
function M.write(name, text)
    if not env.dir then return false end
    local path = trim(env.dir) .. sep() .. name
    local tmp = path .. ".tmp"
    local ok, e = env.io.write(tmp, text)
    if not ok then return failed("could not write " .. name .. ".tmp (" .. tostring(e or "no reason given") .. ")") end
    env.io.remove(path)
    ok, e = env.io.rename(tmp, path)
    if not ok then return failed("could not rename " .. name .. ".tmp to " .. name .. " (" .. tostring(e or "no reason given") .. ")") end
    return true
end

return M
