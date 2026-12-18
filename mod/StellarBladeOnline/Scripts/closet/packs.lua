-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Stellar Closet's pack catalogue: every installed *.dekcns.json pack read into one table of outfits by UniqueFitID.
-- The DLL lists the packs at game start in sbo-cns-packs.txt (native closet/packs.h pack_list): a "<size> <time>
-- <path from Content\Paks>" line each. Each pack is read in place with closet/cns_import.lua and never changed. Lua's
-- io.open takes the ANSI code page while the list is UTF-8, so for a path with a byte outside ASCII the DLL writes a
-- copy of the pack beside the list and ends the line with a tab and the copy's name: that pack is read from the copy.
-- Packs.new{paks = SB\Content\Paks (core/pak_gate.lua paks_of) or nil, list = full path of sbo-cns-packs.txt,
--     read = function(path, limit) -> text | nil, message (core/link.lua Link.files.read), log = function(line),
--     index = closet/cache/index.lua's index or nil (each pack's outfits across game sessions),
--     size = function(path) -> bytes | nil (the load check; nil: no such file), clock = function() -> s}
--   loader.scan(fresh)   -> catalogue, report: the whole read in one call (a page that cannot wait); a read in steps
--                           going on is ended in this call. fresh (sbo closet rescan): every pack read again, none
--                           taken from the last read or the index
--   loader.begin(check, quiet) -> starts a read in steps (check: the load check first: each listed pack's size again;
--                           quiet: a read that ends with a why says no line, the caller reads again later)
--   loader.step(budget)  -> true, catalogue, report once the read ended; false while it goes on. Each call does at
--                           least one pack, then more while its time stays under budget s (checked before each). The
--                           index file is opened in steps of its own first (closet/cache/index.lua's open_step). A
--                           pack file to read and parse (not kept from the last read, not in the index) is the first
--                           of its step (a pack file a step); its decode goes on over steps; after a
--                           decode over steps its parse and its index line each start a step; the end (the index write)
--                           is a step of its own. A pack that raises is left out of the catalogue and index.
--   loader.busy()        -> whether a read in steps goes on
--   report {packs = listed packs, reused = of them kept from the last read, indexed = of them from the index,
--           read = of them read and parsed, new, changed, removed = against what the last read or the index knew,
--           items = outfits in the catalogue, failed = {[path] = why: no outfit came from it}, ms, steps,
--           why = nil | 'no pack folder' | 'no pack list'}
--   loader.catalogue()   -> the last read's {[UniqueFitID] = item with File = its path} ({} before the first)
--   loader.unread()      -> how many packs of the last read could not be opened (0 before the first)
--   loader.items(slot)   -> that slot's items, sorted by DisplayName in any case, then by UniqueFitID
-- A pack whose size and time match the last read's keeps its parsed items without a read; one the index holds with
-- that stamp is taken from it. A pack that could not be opened (the DLL's copy missing or locked) is neither kept nor
-- indexed: the next read opens it again, so its outfits come in once it opens. Each log line is said once per pack path
-- and stamp. Of two packs with one UniqueFitID the first by sorted path wins. The index is written when a read ends
-- with anything new in it. The load check (each save load, closet/wiring.lua) sizes each listed pack again (io.open and
-- seek, no read): a pack gone leaves the catalogue, a pack of another size is read again.
-- shortcut: the DLL lists packs only at game start, so a pack added in play shows after a restart; a native re-list
-- (a new closet export, registered in the shared glue/) would add it at the next save load.
-- A pack read in place also reads its sidecar beside it (<stem>.closet.json, the stem closet/fits.lua's pack_name
-- strips: closet/cns_import.lua's CnsImport.sidecar), whose lines are said like the pack's. No sidecar: no line. A pack
-- read from the DLL's copy reads none there. A pack with none beside it (or read from a copy) reads the closet's own,
-- env.compat's <same file name> (Scripts/closet/compat: the compatibility sidecars Stellar Closet ships for packs it
-- did not make, Ruling 16 of the mix and match plan), its lines named closet/compat/<file name>. One beside the pack
-- wins. Between the two: a listed sidecar of the same Packs.moved_key (game check 9 Dec 2026: Vortex deployed a pack
-- again under a new load order prefix and left its sidecar in the old folder).
-- A pack's stamp is its size and time, then +<bytes> of the sidecar it reads (beside it, else closet/compat's), so a
-- changed sidecar reads the pack again (game check 6 Dec 2026: an OnlyOn added in closet/compat came from the index
-- without it). With no env.size the stamp is the pack's alone.
-- shortcut: a sidecar edit that keeps its size keeps the stamp (Lua has no file time), so it is read after sbo closet
-- rescan; raise FORMAT for such a closet/compat change.
-- env.curated (Scripts\closet\curated, shipped with the mod): SBO's own catalogue (the curated plan), read before the
-- DLL's list, with no pack folder or pack list too. Its list.txt has the DLL list's lines with a file name of that
-- folder each (tools/closet/catalogue.py writes them, time 0). Such a pack is named closet/curated/<file name> and
-- reads its sidecar beside it. Its items carry Curated = true. Of one UniqueFitID the curated item wins.
local CnsImport = require('closet.cns_import')
local Json = require('closet.json')

local Packs = {}

Packs.MAX_BYTES = 1 << 20 -- the DLL's kMaxCnsBytes (link/pak_list.h): a longer pack is skipped, not parsed cut
-- Measured in game (an install's new mod version made closet-index.txt another version's, 155 packs
-- parsed again in passes of 16 to 51 ms): the format of what a pack's read gives (closet/json.lua's values,
-- closet/cns_import.lua's items, this file's {items, why}), the version closet/wiring.lua keys the index by. Raise it
-- with any change of that output: every pack is then parsed again once.
Packs.FORMAT = 7 -- 2: closet/cns_import.lua's piece_slot reads the words outside brackets first; 3: items carry
-- their sidecar's Closet; 4: the closet's own sidecars (closet/compat), a Closet's Variant, Variants, MorphAlias and
-- OnlyOn; 5: a Closet's Primary and Expect (the compat sidecars carry both); 6: a Closet's Base; 7: an item's
-- Curated and a Closet's Defaults
-- Measured in game ('packs' passes of 16-67 ms for about 3 s after an install): every pack file to
-- parse starts a step (113 KB took 8.6 ms), so no step parses two. A step goes on with packs kept or in the index
-- while under its budget.

-- A path with its ~mods folder's Vortex load order prefix dropped, in lower case: a sidecar Vortex left in the folder
-- of an older prefix has the key of the one beside its pack. Vortex's prefix is three capitals and a dash ("BGD-"), so
-- folders named Fox-Outfit and Box-Outfit keep their own keys (review of 208fb197).
function Packs.moved_key(path)
    return (path:gsub('/', '\\'):gsub('^(~mods\\)%u%u%u%-', '%1'):lower())
end

-- The list's lines CnsImport.should_read accepts, as {path=, size=, time=, copy=}, sorted by path, then its
-- .closet.json lines as {[Packs.moved_key] = path} (the newest kept, then the first by path: Vortex can leave one in
-- each of several older folders). Other lines are dropped. copy: the name of the DLL's copy beside the list
-- (sbo-cns-pack-<n>.json), or nil; another name is no copy.
function Packs.entries(text)
    local out, sides, when = {}, {}, {}
    for line in (text or ''):gmatch('[^\r\n]+') do
        local size, time, path, copy = line:match('^(%d+) (%d+) ([^\t]+)\t?(.*)$')
        if path and CnsImport.should_read(path) then
            out[#out + 1] = {path = path, size = tonumber(size), time = tonumber(time),
                copy = copy:match('^sbo%-cns%-pack%-%d+%.json$')}
        elseif path and path:lower():find('%.closet%.json$') then
            local key, t = Packs.moved_key(path), tonumber(time)
            if not sides[key] or t > when[key] or t == when[key] and path < sides[key] then
                sides[key], when[key] = path, t
            end
        end
    end
    table.sort(out, function(a, b) return a.path < b.path end)
    return out, sides
end

-- A read's report as one line (the log, sbo closet rescan).
function Packs.line(report)
    if report.why == 'no pack list' then
        return 'closet packs: no pack list (sbo-cns-packs.txt: an older DLL or no start yet)'
    elseif report.why then
        return 'closet packs: ' .. report.why
    end
    local failed = 0
    for _ in pairs(report.failed) do failed = failed + 1 end
    return ('closet packs: %s%d packs (%d reused, %d from the index, %d read), %d new, %d changed, %d removed, '
        .. '%d outfits, %d failed, %.0f ms in %d steps'):format(report.check and 'load check: ' or '', report.packs,
        report.reused, report.indexed or 0, report.read or 0, report.new or 0, report.changed or 0,
        report.removed or 0, report.items, failed, report.ms or 0, report.steps or 0)
end

function Packs.new(env)
    local self = {}
    local cache = {} -- [path] = {stamp=, items=, why=}
    local said = {}
    local current, unread = {}, 0
    local sides = {} -- The last list's sidecars (Packs.entries).
    local function say(key, line)
        if said[key] then return end
        said[key] = true
        env.log(line)
    end

    local beside = env.list and env.list:match('^(.*)[\\/]') -- The folder of the list and of the DLL's copies.
    -- A pack's file p (its path or its sidecar's) in full: in Content\Paks, or a curated pack's in env.curated.
    local function full(e, p) return e.dir and e.dir .. '\\' .. p:match('([^\\/]*)$') or env.paks .. '\\' .. p end
    -- A pack file's read: {rec} when it gives no text, else {text, decode = closet/json.lua's Json.steps over it}.
    local function read_pack(entry, stamp)
        local file = entry.copy and beside and beside .. '\\' .. entry.copy or full(entry, entry.path)
        local text, message = env.read(file, Packs.MAX_BYTES + 1)
        local why = not text and 'cannot open: ' .. tostring(message)
            or #text > Packs.MAX_BYTES and ('larger than %d bytes'):format(Packs.MAX_BYTES)
        if why then
            say(stamp .. ' ' .. entry.path, entry.path .. ': ' .. why)
            return {rec = {stamp = stamp, items = {}, why = why, unread = not text or nil}}
        end
        -- Its sidecar (a failed open: none, no line): {side = text, side_path = from Content\Paks or closet/compat}.
        local side_path, ends = entry.path:gsub('%.?[Dd][Ee][Kk][Cc][Nn][Ss]%.[Jj][Ss][Oo][Nn]$', '.closet.json')
        if ends == 0 then return {text = text, decode = Json.steps(text)} end -- Another ending: never the pack itself.
        local side = not entry.copy and env.read(full(entry, side_path), Packs.MAX_BYTES + 1)
        local moved = not side and not entry.copy and sides[Packs.moved_key(side_path)]
        if moved then side, side_path = env.read(env.paks .. '\\' .. moved, Packs.MAX_BYTES + 1), moved end
        -- None beside it: the closet's own for that file name (Ruling 16 of the mix and match plan).
        local name = side_path:match('([^\\/]*)$')
        if not side and env.compat then
            side, side_path = env.read(env.compat .. '\\' .. name, Packs.MAX_BYTES + 1), 'closet/compat/' .. name
        end
        return {text = text, decode = Json.steps(text), side = side or nil, side_path = side_path}
    end

    -- A listed pack's stamp (once a read, after the load check's size): the sidecar read_pack would read, by size.
    local function stamp_of(e)
        if e.stamp then return e.stamp end
        local stamp = e.size .. ':' .. e.time
        local side_path, ends = e.path:gsub('%.?[Dd][Ee][Kk][Cc][Nn][Ss]%.[Jj][Ss][Oo][Nn]$', '.closet.json')
        if ends > 0 and env.size then
            local side = not e.copy and env.size(full(e, side_path))
            local moved = not side and not e.copy and sides[Packs.moved_key(side_path)]
            if moved then side = env.size(env.paks .. '\\' .. moved) end
            if not side and env.compat then side = env.size(env.compat .. '\\' .. side_path:match('([^\\/]*)$')) end
            if side then stamp = stamp .. '+' .. side end
        end
        e.stamp = stamp
        return stamp
    end

    local clock = env.clock or os.clock
    -- Measured in game ('packs' passes of 16 to 51 ms, each a pack file parsed whole; a 929 KB pack
    -- decodes in about 156 ms and its index line takes about 66 ms): a pack's parse goes on over steps, to the budget
    -- left (left s) a step: its decode, then CnsImport.parse (it takes that decode: closet/json.lua keeps it), then its
    -- index line (the index's put_steps). p: read_pack's. true once p.rec is made and kept.
    -- Review (a 679 KB pack with 2160 MaterialToggles: CnsImport.parse took 16 to 19 ms after its decode,
    -- the step that ended the decode 21 ms at a 4 ms budget): a decode that went over steps (p.long) used the budget of
    -- the step it ends in, so with a later step (left < math.huge) its parse starts a step of its own. So does the
    -- index line after it. A decode done in its first step took less than the budget: its parse goes on in that step
    -- (a pack file a step).
    local function parse_step(p, entry, stamp, left)
        local began, wait = clock(), left < math.huge
        if p.decode then
            if not p.decode(left, clock) then p.long = true; return false end
            p.decode = nil
            if wait and p.long then return false end
        end
        if p.text then
            local t = p.long and clock()
            local out = CnsImport.parse(p.text, entry.path)
            if entry.dir then for _, item in ipairs(out.items) do item.Curated = true end end
            if t then p.ms = (clock() - t) * 1000 end -- The parse's own step: its time for the read's log line.
            p.text = nil
            if p.side then
                for _, line in ipairs(CnsImport.sidecar(p.side, p.side_path, out.items)) do
                    say(stamp .. ' ' .. line, line)
                end
                p.side = nil
            end
            for _, line in ipairs(out.errors) do say(stamp .. ' ' .. line, line) end
            p.rec = {stamp = stamp, items = out.items, why = #out.items == 0 and out.errors[1] or nil}
            if wait and p.long and env.index then return false end
        end
        if env.index and p.put == nil and not p.rec.unread then
            if env.index.put_steps then p.put = env.index.put_steps(entry.path, stamp, p.rec)
            else env.index.put(entry.path, stamp, p.rec); p.put = true end
        end
        if p.put and p.put ~= true then
            if not p.put(left - (clock() - began), clock) then return false end
            p.put = true
        end
        return true
    end
    -- the read in steps: {entries, i, catalogue, seen, report, before, spent, checking, quiet, longs, long_ms, long_path}
    local job = nil
    local function begin(check, quiet, fresh)
        local report = {packs = 0, reused = 0, indexed = 0, read = 0, new = 0, changed = 0, removed = 0, items = 0,
            failed = {}, steps = 0, check = check or nil}
        local text
        if not env.paks then
            report.why = 'no pack folder'
        else
            text = env.list and env.read(env.list)
            if not text then report.why = 'no pack list' end
        end
        -- What was known before: the last read's packs, else (the first read of a Lua load) the index's, once the
        -- steps opened it (opening).
        local before = {}
        for path, known in pairs(cache) do before[path] = known.stamp end
        local entries
        entries, sides = Packs.entries(text)
        -- SBO's curated packs first: of one UniqueFitID the first merged wins.
        local curated = env.curated and Packs.entries(env.read(env.curated .. '\\list.txt'))
        for i, e in ipairs(curated or {}) do
            e.dir, e.path = env.curated, 'closet/curated/' .. e.path:match('([^\\/]*)$')
            table.insert(entries, i, e)
        end
        job = {entries = entries, i = 1, catalogue = {}, seen = {}, report = report, before = before,
            spent = 0, checking = check and 1 or nil, quiet = quiet or nil, fresh = fresh or nil, unread = 0,
            opening = next(cache) == nil and env.index ~= nil or nil}
    end
    -- Measured in game ('restore 40.0' on the title, the index file read whole in one pass): one step of
    -- the index's open; true once it is open and its packs are what was known before.
    local function open_one()
        local index = env.index
        job.opened = (job.opened or 0) + 1
        if index.open_step then
            if not index.open_step() then return false end
            if job.opened > 1 then -- A file read over several steps (none: a step, quiet).
                env.log(('closet index: opened in %d steps, %d pack(s) known'):format(job.opened,
                    index.count or 0))
            end
        else
            index.open()
        end
        for path, stamp in pairs(index.known()) do job.before[path] = stamp end
        job.opening = nil
        return true
    end
    -- Whether a pack is to be read and parsed: not kept from the last read with its stamp, not in the index with it.
    local function to_parse(e)
        if job.fresh then return true end
        local stamp = stamp_of(e)
        local known = cache[e.path]
        if known and known.stamp == stamp then return false end
        return not (env.index and env.index.has and env.index.has(e.path, stamp))
    end
    -- The load check's step: one listed pack's size; a pack gone leaves the list, one of another size is read again.
    local function check_one(e)
        if e.copy or not env.size then return end -- A copy is the DLL's of start; its original Lua cannot open.
        local size = env.size(full(e, e.path))
        if size == nil then e.gone = true elseif size ~= e.size then e.size, e.time = size, 0 end
    end
    -- One listed pack into the catalogue: true, or false while its parse goes on (job.parse, at the next step; left: s
    -- of this step's budget left).
    local function one(entry, left)
        local stamp = stamp_of(entry)
        local report, known = job.report, cache[entry.path]
        if known and known.stamp == stamp and not job.fresh then
            report.reused = report.reused + 1
        else
            local rec = not job.parse and not job.fresh and env.index and env.index.get(entry.path, stamp)
            if rec then
                known = {stamp = stamp, items = rec.items, why = rec.why}
                report.indexed = report.indexed + 1
            else
                job.parse = job.parse or read_pack(entry, stamp)
                if not parse_step(job.parse, entry, stamp, left or math.huge) then return false end
                local p = job.parse
                known, job.parse = p.rec, nil
                if p.ms then
                    job.longs = (job.longs or 0) + 1
                    if p.ms > (job.long_ms or -1) then job.long_ms, job.long_path = p.ms, entry.path end
                end
                report.read = report.read + 1
            end
            if known.unread then job.unread = job.unread + 1 end
            cache[entry.path] = not known.unread and known or nil
        end
        local was = job.before[entry.path]
        if was == nil then report.new = report.new + 1 elseif was ~= stamp then report.changed = report.changed + 1 end
        job.seen[entry.path] = true
        report.packs = report.packs + 1
        report.failed[entry.path] = known.why
        for _, line in ipairs(CnsImport.merge(job.catalogue, known.items, entry.path)) do say(line, line) end
        return true
    end
    local function finish()
        local report, catalogue = job.report, job.catalogue
        for path in pairs(job.before) do
            if not job.seen[path] then report.removed = report.removed + 1 end
        end
        for path in pairs(cache) do
            if not job.seen[path] then cache[path] = nil end
        end
        if env.index and not report.why then env.index.save(job.seen) end
        for _ in pairs(catalogue) do report.items = report.items + 1 end
        current, unread = catalogue, job.unread
        report.ms = job.spent * 1000
        local quiet, longs, long_ms, long_path = job.quiet, job.longs, job.long_ms, job.long_path
        job = nil
        local line = Packs.line(report)
        if not report.why then env.log(line) elseif not quiet then say(line, line) end
        if longs then
            env.log(('closet packs: %d pack(s) parsed in a step of their own, the longest parse '
                .. '%.1f ms: %s'):format(longs, long_ms, long_path))
        end
        return catalogue, report
    end

    function self.begin(check, quiet) begin(check, quiet) end
    function self.unread() return unread end
    function self.busy() return job ~= nil end
    function self.step(budget)
        if not job then begin() end
        local began = clock()
        local did, wait = false, budget < math.huge -- did: a pack this step; wait: a later step may take the rest.
        job.report.steps = job.report.steps + 1
        repeat
            if job.opening then
                open_one()
                did = true
            elseif job.checking then
                local e = job.entries[job.checking]
                if e then
                    check_one(e)
                    job.checking = job.checking + 1
                else
                    local keep = {}
                    for _, x in ipairs(job.entries) do if not x.gone then keep[#keep + 1] = x end end
                    job.entries, job.checking = keep, nil
                end
            else
                local e = job.entries[job.i]
                -- The index is written on a step of its own (1.3 MB for 155 packs).
                if not e and did and wait then break end
                if not e then
                    job.spent = job.spent + clock() - began
                    return true, finish()
                end
                -- A pack file to read and parse is the first of its step; its parse goes on over the next steps.
                if did and wait and to_parse(e) then break end
                local ok, why = pcall(one, e, budget - (clock() - began))
                if not ok then -- A pack that raised (a bad index line, a bad item) is left out of this read.
                    cache[e.path], job.seen[e.path], job.parse = nil, nil, nil
                    job.report.failed[e.path] = tostring(why)
                    say('raised ' .. e.path .. ' ' .. e.size .. ':' .. e.time,
                        'closet packs: ' .. e.path .. ' left out: ' .. tostring(why))
                elseif why == false then -- Its parse goes on at the next step.
                    job.spent = job.spent + clock() - began
                    return false
                end
                job.i = job.i + 1
                did = true
            end
        until clock() - began >= budget
        job.spent = job.spent + clock() - began
        return false
    end
    function self.scan(fresh)
        if fresh then begin(nil, nil, true) end
        local _, catalogue, report = self.step(math.huge)
        return catalogue, report
    end

    function self.catalogue() return current end

    function self.items(slot)
        local out = {}
        for _, item in pairs(current) do
            if item.Slot == slot then out[#out + 1] = item end
        end
        table.sort(out, function(a, b)
            local x, y = a.DisplayName:lower(), b.DisplayName:lower()
            if x ~= y then return x < y end
            return a.UniqueFitID < b.UniqueFitID
        end)
        return out
    end

    return self
end

return Packs
