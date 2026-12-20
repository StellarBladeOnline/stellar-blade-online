-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Stellar Closet inside SB's Equipment page: the model of its sub-pages for ui/kit/online_page.lua (o.model). Pure Lua,
-- no engine call. One page at a time, opened by closet/equip/page.lua (its stack):
--   open_outfit(fit, look): Global colours (each role of closet/colour.lua a rolling On/Off row, then its R, G and B
--     sliders in 0-255 while it is on), then closet/ui/model.lua's options(fit) rows by section (the outfit's name over
--     its variant row, each section under its name, a piece's controls below it once select opened them), then Reset
--     this outfit. options gets the slots look wears of fit: a fit worn as pieces lists no toggle rows. A section
--     row turns every toggle off, or back to the pack's defaults when all are off; a piece's row flips its toggle.
--     look is the preview look (the worn choices with fit): shown on the studio at the open and at each change.
--     fit nil (an SB suit, an outfit with no options): Global colours only; with look nil the studio keeps SB's
--     preview (no show call). who a comrade's kind ('lily', 'adam', 'drone'): that comrade's page, its fit previewed
--     on the studio's comrade (studio.comrade), never on EVE, its Global colours its own palette.
--   open_preset(n): a preset's page over the Presets list: Load (presets.wear, every page closes), Overwrite with
--     current look (a Yes/No page first), Rename (the name page), Delete (a Yes/No page first).
--   open_name(n): 12 rolling places of PageModel.CHARS from the preset's label (cut to 12), then Save.
--   open_confirm(what): Yes, No. what: 'reset' (every layer off; a dress.off that raises stops it with one line),
--     'clear' (the preview pictures: its refusal logged, Busy told while pictures are made), {delete=n} (every page
--     closes), {overwrite=n} (presets.overwrite, then back to the preset's page).
--   open_shape(): the Body region's Shape page. With a base body on EVE (dress.plan's body, a fit of Role body): Skin
--     (its colours, numbers and finishes) and Shape (its ShapeKeys, the options layer's rows in the pack's range), each
--     row labelled by its DisplayName. Then one slider per closet/shape.lua row (0-100 %, under Shape), each change a
--     shape.step then the worn look on the studio.
-- region_rows(id): the rows of a region's page (closet/equip/region_list.lua, SB's list style), pure: per slot of the
--   region (closet/equip/buttons.lua's Buttons.slots: Head without hair) that slot's closet/ui/model.lua
--   tiles, no header row (SB's list draws one as a selected blank row): None {id='none:<slot>', text='<slot name>:
--   None' (closet.options.named), none=true, slot, worn, line=closet.tabs.<region>} first, then each piece
--   {id='<word>:<fit>', text, icon, slot=<word>, fit, worn, line='<slot name>: <pack>'} (word: the tile's, Slot.Key
--   for a keyed piece); a piece made for another body (closet/ui/model.lua's tile.unavailable: another body family
--   than the worn base body's, or an OnlyOn that leaves the base body out; a head slot's piece never: it fits any
--   base body) is not listed (Schizo 5 Dec 2026: on a base body every list shows only the pieces for it; they were
--   'Needs body: X' rows at the end). Body ends with a
--   Shape row {id='shape', action='shape'} while shape.rows() is not empty or the base body has controls: the
--   mouse's way to the Shape page (the HINT pick is no, as the Colour and options row).
--   Base Body's BaseBody slot is one flat list (Schizo 7 Dec 2026): {id='BaseBody:<fit>', text, icon, slot='BaseBody',
--   fit, worn, line, family=its skeleton, other=true on another skeleton than the worn one}, '<Outfit> · N parts'
--   (closet.equip.parts), most parts first (Schizo 7 Dec 2026), then by name. Only Base fits and the worn one. A base body with no part of another outfit over it (nothing to mix, Schizo 6 Dec 2026) is not listed.
-- region_rows(id, sub): the same, only the rows of subcategory sub (a piece's own Sub, else its slot's Slots.sub;
--   a None row its slot's). Body's skin lists the skin slots' tiles then a Skin row {id='skin', action='shape'} while the base body has skin controls
--   (the Shape page opens on its Skin category), its shape the Shape row while shape.rows() or its ShapeKeys are not
--   empty (Ruling 2 of the Mix and Match plan).
-- subs(id): region id's subcategories (Slots.MENUS) whose rows hold more than None rows; {} for a region with none
--   (a sub whose pieces are all for another body is none).
-- regions(): the Mix and Match page's regions in Slots.MENUS order (Base Body first, Head never: the Head page's):
--   one with such a sub, or (no subs) such rows.
-- grid(): the Mix and Match grid's regions {id, empty} (Head never), empty with nothing for her body (model.any).
-- hidden(): the worn pieces Dress.plan leaves off her (unmatched).
--   region_rows('presets'): the Presets page, the only home of presets (closet/presets.lua): Save current look
--   {id='save', action='save', glyph='presets', line=closet.equip.save_look_line} first, then one row per preset {id='preset:<n>', preset=n, text=its
--   name or closet.presets.name, fit=its whole outfit (the row's icon), line=that outfit's name, or
--   closet.equip.missing when a piece's pack is gone}.
-- Each category has one section and a label: the page has no list (at.list nil), so a category is a header row.
-- A change writes through its layer at once and answers 'set'. A select that leaves the page answers 'closet' and
-- what page.lua does: 'back' (one level), 'close' (every level), 'name' and n, 'confirm' and what. nil: refused.
--
-- o: {model=closet/ui/model.lua's, options, colour, comrade_colours={[kind]=a comrade's own palette: get, turn, step,
--     off; its page writes it, never colour} (lily_colour stands for comrade_colours.lily), shape (off, rows, get,
--     step), presets (wear, overwrite, delete, rename, list),
--     thumbs (clear), dress=M.closet (off, choices, plan), words=fn -> ui/text's words, studio (show, comrade, stock_tints),
--     tell=fn(key: 'closet.reset_done'), log, cam=nil (Task 9: forget on reset)}
local Fits = require('closet.fits')
local Colour = require('closet.colour')
local Slots = require('closet.slots')
local Buttons = require('closet.equip.buttons')
local PageModel = {PLACES = 12, CHARS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 -'}

local function byte(x) return math.floor(x * 255 + 0.5) end
-- The first of the words that says something (a string not empty): a row's line names its outfit, else its pack.
local function said(...)
    for i = 1, select('#', ...) do
        local v = select(i, ...)
        if type(v) == 'string' and v ~= '' then return v end
    end
end
local function digits(step) return math.min(3, #((('%g'):format(step or 1)):match('%.(%d+)$') or '')) end

function PageModel.new(o)
    local self = {LIST = 0} -- No list widgets.
    local palettes = {} -- Each comrade's own palette by kind.
    for k, v in pairs(o.comrade_colours or {}) do palettes[k] = v end
    palettes.lily = palettes.lily or o.lily_colour
    local log = o.log or function() end
    local page = nil -- {kind, fit, look, open} | {kind='preset', n} | {kind='name', n, chars} | {kind='confirm', what}
    local rows, mine = {}, {} -- The page's row tables by id (the page keeps its cursor by identity); ours.
    local function w() return o.words() end
    local function label(n)
        for _, p in ipairs(o.presets.list()) do if p.n == n and p.name then return p.name end end
        return w().closet.presets.name:format(n) -- closet/presets.lua's label rule, in the player's language.
    end
    local function show()
        local look = page.look
        -- A comrade's outfit page: its outfit on the studio's comrade, never on EVE.
        if page.who then
            if page.fit then o.studio.comrade(page.who, page.fit) end
        elseif look and #look > 0 then o.studio.show(look) end
        return 'set'
    end
    -- Row id with these fields (run: fn(dir, select) -> the owner's answer).
    local function row(id, fields)
        local r = rows[id] or {id = id}
        rows[id], mine[r] = r, true
        for k, v in pairs(fields) do r[k] = v end
        if r.kind ~= 'option' then r.key = id end -- left and right change a row with a key (Page.press).
        return r
    end
    local function rolling(id, text, shown, run)
        return row(id, {kind = 'rolling', text = text, shown = shown, run = run})
    end
    local function option(id, text, run) return row(id, {kind = 'option', text = text, run = run}) end
    -- step: one run(dir)'s move in the units of x, lo and hi (online_page's jump_step: a click or drag sets the
    -- place, run(n) takes n steps at once).
    local function slider(id, text, x, lo, hi, shown, run, step)
        return row(id, {kind = 'slider', text = text, shown = shown, default = x, min = lo, max = hi, run = run,
            jump_step = step})
    end
    local function cat(id, text, list)
        return {id = id, label = text, sections = {{id = id, label = text, rows = list}}}
    end
    -- A layer call that answers ok: shown on the studio; a refusal: nil.
    local function wrote(ok) if ok then return show() end end
    local function open(p) page, rows, mine = p, {}, {} end

    local function global_rows(t, roles)
        local list = {}
        -- A comrade's page: its own palette, never EVE's (none given: no colour rows).
        local pal = o.colour
        if page.who then pal = palettes[page.who] end
        for _, role in ipairs(pal and roles or {}) do
            local on, c = pal.get(role)
            list[#list + 1] = rolling('role:' .. role, t.closet.colour.roles[role], on and t.closet.options.on or
                t.closet.options.off, function() return wrote(pal.turn(role, not on)) end)
            for _, ch in ipairs(on and Colour.CHANNELS or {}) do -- A role that is off: its On/Off row alone.
                local x = byte(c[ch:upper()])
                list[#list + 1] = slider('rgb:' .. role .. ':' .. ch, t.closet.options.channels[ch], x, 0, 255,
                    tostring(x), function(dir, sel) if not sel then return wrote(pal.step(role, ch, dir)) end end,
                    255 * Colour.STEP)
            end
        end
        return list
    end
    -- Global colours: a stock suit with no outfit (fit nil) gets Primary when the studio read a tint parameter on its
    -- material (studio.stock_tints: BaseTint, Base Color Tint or Tint); with none the page says so (logged) and offers no
    -- sliders. Every stock slot is FullOutfit (closet/tints.lua), which takes Primary: the other roles reach no slot of
    -- a stock suit and are hidden (Schizo, 1 Dec 2026: sliders that changed nothing). A hair pack shows only the roles that map onto its VectorControls
    -- (Primary -> Root Color, Secondary -> Tip Color); roles with no param are hidden (note 30). A body pack lists the
    -- roles that reach a slot of the look the studio painted (studio.colour_roles), every role before its first paint
    -- (Schizo, 8 Dec 2026: Secondary, Accent and Glow often reached no slot and changed nothing).
    local function global(t, fit)
        local f = fit and Fits.get(fit) or nil
        local hair = f and (f.Slot == 'Hair' or f.Slot == 'Ponytail' or f.Slot == 'PonytailShort'
            or Slots.group(f.Slot or '') == 'head')
        if not fit then
            local n = o.studio.stock_tints and o.studio.stock_tints() or 0
            if (n or 0) > 0 then return cat('global', t.closet.equip.global, global_rows(t, {Colour.role('FullOutfit')})) end
            if not page.no_tint_said then
                page.no_tint_said = true
                log('colour: no tint parameter on the stock outfit (' .. tostring(page.who or 'eve') .. ')')
            end
            return cat('global', t.closet.equip.global, {
                option('no_tint', t.closet.equip.no_tint, function() end)})
        end
        if hair then
            local maps = Colour.maps_for(fit)
            local roles = {}
            for _, role in ipairs(Colour.ROLES) do if maps[role] then roles[#roles + 1] = role end end
            if #roles == 0 then return nil end
            return cat('global', t.closet.equip.global, global_rows(t, roles))
        end
        local reach = o.studio.colour_roles and o.studio.colour_roles()
        local roles = {}
        for _, role in ipairs(Colour.ROLES) do if not reach or reach[role] then roles[#roles + 1] = role end end
        if #roles == 0 then return nil end
        return cat('global', t.closet.equip.global, global_rows(t, roles))
    end
    -- The base body on EVE now (Fits.base_body of the worn look and its plan's body, a fit of Role body), or nil: the
    -- Body page lists its controls.
    local function base_body()
        local plan = o.dress and o.dress.plan and o.dress.plan()
        local worn = o.dress and o.dress.choices and o.dress.choices() or {}
        local fit = Fits.base_body(worn, nil, plan and plan.body and plan.body.fit)
        if fit and (Fits.get(fit) or {}).Role == 'body' then return fit end
    end
    -- The options rows of the outfit, as the closet's old menu (closet/ui/menu.lua, since removed) drew them. body: the
    -- base body's fit (the Body page): its controls only, Skin and Shape, each labelled by its DisplayName.
    local function outfit(t, out, body)
        local fit, opt = body or page.fit, o.options
        local v = opt.variant(fit)
        local f = Fits.get(fit) or {}
        local ctl = f.Controls or {}
        local to = t.closet.options
        local function kind_title(item, kind)
            local name = item.name
            if body and name and name ~= '' then return name end
            if name and name ~= '' and name ~= item.of then return to.named:format(to.kinds[kind], name) end
            return to.kinds[kind]
        end
        -- A section row: any toggle on, every one off; all off, the pack's defaults. Never every one on: a section
        -- holds alternates the pack keeps off, drawn on one surface (user39: Pubic Hair 1-4 on at once).
        local function section(list)
            local any = false
            for _, i in ipairs(list) do any = any or opt.get(fit, v, 'toggle:' .. i) == true end
            local ok, changed = true, false
            for _, i in ipairs(list) do
                local key = 'toggle:' .. i
                local want = not any and opt.default(fit, key) == true
                if (opt.get(fit, v, key) == true) ~= want then
                    changed = true
                    ok = opt.set(fit, v, key, want) and ok
                end
            end
            if changed then return wrote(ok) end -- Nothing to change (all off, the defaults all off): refused.
        end
        local cur
        local function custom(n) return opt.choice(fit, v, n) == 'custom' end
        -- The slots the preview look wears of the fit (nil: worn whole, or not in the look).
        local worn
        for _, c in ipairs(page.look or {}) do if c.fit == fit then worn = c.slots end end
        if body then worn = {'BaseBody'} end -- Worn as pieces: no toggle rows, every control a row of Other.
        for _, item in ipairs(o.model.options(fit, page.open, custom, worn)) do
            if body and (item.header or item.reset_fit or item.variant) then -- The outfit page's rows.
            elseif item.header then
                cur = cat('outfit', item.header, {})
                out[#out + 1] = cur
            elseif item.reset_fit then
                out[#out + 1] = cat('reset_fit', to.reset, {option('reset_fit', to.reset,
                    function() return wrote(opt.reset(fit)) end)})
            elseif item.toggles then -- A section row (a piece names its section too).
                local name = item.section == 'Shape' and to.shape or body and t.closet.subs.skin
                    or item.section == 'Parts' and to.parts
                    or t.closet.slots[item.section] or to.other
                cur = cat('section:' .. item.section, name, {})
                out[#out + 1] = cur
                if #item.toggles > 0 then
                    local on = 0
                    for _, i in ipairs(item.toggles) do if opt.get(fit, v, 'toggle:' .. i) then on = on + 1 end end
                    table.insert(cur.sections[1].rows, rolling('section:' .. item.section, name,
                        ('%d/%d'):format(on, #item.toggles), function() return section(item.toggles) end))
                end
            else
                local r
                if item.variant then
                    local all = f.Variants or {}
                    r = rolling('variant', to.variant, all[v] and all[v].Name or ('%d/%d'):format(v, #all),
                        function(dir)
                            for k = 1, #all - 1 do
                                if opt.set_variant(fit, (v - 1 + dir * k) % #all + 1) then return show() end
                            end
                        end)
                elseif item.toggle then
                    local on = opt.get(fit, v, 'toggle:' .. item.toggle)
                    -- A hair part made from a mesh slot: 'Part 2 (Material #26)', 'Part 3' when the slot has no name.
                    local label = item.name or ''
                    if item.part then
                        label = label ~= '' and to.part_named:format(item.part, label) or to.part:format(item.part)
                    end
                    r = rolling('toggle:' .. item.toggle, label, on and to.on or to.off, function(_, sel)
                        if sel and item.controls then -- Select shows or hides its controls.
                            page.open = page.open ~= item.toggle and item.toggle or nil
                            return 'set'
                        end
                        local key = 'toggle:' .. item.toggle
                        return wrote(opt.set(fit, v, key, opt.get(fit, v, key) ~= true))
                    end)
                elseif item.colour or item.channel then
                    local n = item.colour or item.channel
                    local key = 'colour:' .. n
                    local c = opt.get(fit, v, key)
                    if item.channel then
                        local x = byte(c[item.c:upper()])
                        r = slider('channel:' .. n .. ':' .. item.c, to.channels[item.c], x, 0, 255, tostring(x),
                            function(dir, sel) if not sel then return wrote(opt.step(fit, v, key, dir, item.c)) end end,
                            255 * (select(3, opt.range(fit, key, item.c)) or 1 / 20))
                    else
                        local choice = opt.choice(fit, v, n)
                        local shown = choice == 'pack' and to.pack or choice == 'custom' and
                            byte(c.R) .. ' ' .. byte(c.G) .. ' ' .. byte(c.B) or t.closet.colour.swatches[choice]
                        r = rolling('colour:' .. n, kind_title(item, 'colour'), shown,
                            function(dir) return wrote(opt.cycle(fit, v, n, dir)) end)
                    end
                elseif item.finish then
                    local key = 'finish:' .. item.finish
                    local at = opt.get(fit, v, key)
                    local names = type((ctl.TextureOptions or {})[item.finish]) == 'table'
                        and ctl.TextureOptions[item.finish].OptionNames
                    local name = type(names) == 'table' and names[at + 1]
                    r = rolling(key, kind_title(item, 'finish'), type(name) == 'string' and name or tostring(at + 1),
                        function(dir)
                            local list, k = opt.finishes(fit, item.finish), nil
                            for j, i in ipairs(list) do if i == at then k = j end end
                            local to_i = k and list[(k - 1 + dir) % #list + 1] or list[dir > 0 and 1 or #list]
                            if to_i then return wrote(opt.set(fit, v, key, to_i)) end
                        end)
                elseif item.number or item.shape then
                    local key = item.number and 'number:' .. item.number or 'shape:' .. item.shape
                    local lo, hi, step = opt.range(fit, key)
                    local x = opt.get(fit, v, key)
                    r = slider(key, item.number and kind_title(item, 'number') or item.name or '', x, lo or 0, hi or 1,
                        ('%.' .. digits(step) .. 'f'):format(x),
                        function(dir, sel) if not sel then return wrote(opt.step(fit, v, key, dir)) end end, step)
                end
                if r then
                    if not cur then cur = cat('outfit', f.Outfit or fit, {}); out[#out + 1] = cur end
                    table.insert(cur.sections[1].rows, r)
                end
            end
        end
    end

    function self.categories()
        local t = w()
        local eq = t.closet.equip
        if not page then return {} end
        if page.kind == 'outfit' then
            local out = {}
            local g = global(t, page.fit)
            if g then out[#out + 1] = g end
            if page.fit then outfit(t, out) end
            return out
        elseif page.kind == 'preset' then
            local n = page.n
            return {cat('preset', label(n), {
                option('load', eq.load, function()
                    -- A refused Load (pieces gone, no EVE, a look that does not read) says so and keeps the page.
                    local good, why = o.presets.wear(n)
                    if good then return 'closet', 'close' end
                    log('presets: Load refused: ' .. tostring(why))
                    o.tell('closet.equip.load_failed')
                end),
                option('overwrite', eq.overwrite, function() return 'closet', 'confirm', {overwrite = n} end),
                option('rename', eq.rename, function() return 'closet', 'name', n end),
                option('delete', eq.delete, function() return 'closet', 'confirm', {delete = n} end)})}
        elseif page.kind == 'shape' then
            local out, list = {}, {}
            local body = base_body()
            if body then outfit(t, out, body) end
            for _, name in ipairs(o.shape and o.shape.rows() or {}) do
                local x = o.shape.get(name)
                list[#list + 1] = slider('morph:' .. name, name, x, 0, 100, t.closet.shape.value:format(x),
                    function(dir, sel) if not sel then return wrote(o.shape.step(name, dir)) end end,
                    require('closet.shape').STEP)
            end
            local last = out[#out]
            if last and last.id == 'section:Shape' then -- After the base body's shape keys.
                for _, r in ipairs(list) do table.insert(last.sections[1].rows, r) end
            elseif #list > 0 or #out == 0 then out[#out + 1] = cat('shape', t.closet.options.shape, list) end
            return out
        elseif page.kind == 'name' then
            local list, C = {}, PageModel.CHARS
            for i = 1, PageModel.PLACES do
                local k = page.chars[i]
                local ch = C:sub(k, k)
                local r = rolling('c' .. i, tostring(i), ch == ' ' and '_' or ch, function(dir)
                    page.chars[i] = (k - 1 + dir) % #C + 1
                    return 'set'
                end)
                r.char = ch
                list[i] = r
            end
            local name = ''
            for i = 1, PageModel.PLACES do name = name .. list[i].char end
            name = name:match('^(.-)%s*$')
            list[#list + 1] = row('save', {kind = 'option', text = eq.save, shown = name, run = function()
                o.presets.rename(page.n, name)
                return 'closet', 'back'
            end})
            return {cat('name', eq.name, list)}
        end
        local what = page.what
        local ask = what == 'reset' and eq.reset_ask or what == 'clear' and eq.clear_ask or
            what.overwrite and eq.overwrite_ask:format(label(what.overwrite)) or eq.delete_ask:format(label(what.delete))
        return {cat('confirm', ask, {
            option('yes', eq.yes, function()
                if what == 'reset' then
                    local ran, why = pcall(o.dress.off)
                    if not ran then
                        log('page: reset failed: ' .. tostring(why))
                        return 'closet', 'close'
                    end
                    o.colour.off()
                    for _, pal in pairs(palettes) do pal.off() end
                    o.shape.off()
                    o.options.off()
                    o.tell('closet.reset_done')
                    if o.cam then o.cam.forget() end
                elseif what == 'clear' then
                    local ran, good, why = pcall(o.thumbs.clear)
                    if ran and good then o.tell('closet.thumbs.cleared')
                    else
                        log('page: preview pictures not cleared: ' .. tostring(ran and why or good))
                        local busy = ran and o.thumbs.running and o.thumbs.running()
                        o.tell(busy and 'closet.thumbs.busy' or 'closet.thumbs.failed')
                    end
                elseif what.overwrite then
                    o.presets.overwrite(what.overwrite)
                    return 'closet', 'back' -- The preset's page again.
                else o.presets.delete(what.delete) end
                return 'closet', 'close'
            end),
            option('no', eq.no, function() return 'closet', 'back' end)})}
    end
    -- online_page's owner of one of our rows (online_model.lua's contract): change for left and right, select.
    local pressed = nil -- The id of the row selected last (the row a page opened from it lands on at its back).
    function self.owner(r)
        if not mine[r] then return nil end
        local pointed = nil
        return {point = function(_, x) pointed = x end, current = function() return pointed end,
            change = function(_, _, dir) return r.run(dir, false) end,
            select = function() pressed = r.id; return r.run(1, true) end}
    end
    function self.pressed() return pressed end
    function self.forget() end -- No confirm window: Yes and No are rows.

    function self.open_outfit(fit, look, who)
        open({kind = 'outfit', fit = fit, look = look, who = who})
        show() -- The edited outfit on the studio at once.
    end
    function self.open_preset(n) open({kind = 'preset', n = n}) end
    function self.open_name(n)
        local chars, C = {}, PageModel.CHARS
        local text = label(n):sub(1, PageModel.PLACES)
        for i = 1, PageModel.PLACES do
            local ch = text:sub(i, i)
            chars[i] = C:find(ch ~= '' and ch or ' ', 1, true) or C:find(' ', 1, true) -- Outside CHARS: a space.
        end
        open({kind = 'name', n = n, chars = chars})
    end
    function self.open_confirm(what) open({kind = 'confirm', what = what}) end
    -- The open page's kind ('outfit', 'preset', 'name', 'confirm', 'shape') or nil: the hint line's page.
    function self.kind() return page and page.kind or nil end
    function self.open_shape() open({kind = 'shape', look = o.dress.choices and o.dress.choices() or nil}) end
    local said_worn = false -- The worn marks logged last (one line a change, for the game check).
    -- The Presets page's rows (region_rows('presets')).
    local function preset_rows(t)
        local eq, region = t.closet.equip, t.closet.tabs.presets
        -- Its line says what it does (SB's detail panel under the row).
        local out = {{id = 'save', text = eq.save_look, action = 'save', glyph = 'presets', line = eq.save_look_line or region}}
        -- Marked worn only while EVE's look still equals its snapshot (presets.worn: each preset that does).
        local on = o.presets.worn and o.presets.worn() or {}
        local list, marked = o.presets.list(), {}
        for _, p in ipairs(list) do if on[p.n] then marked[#marked + 1] = label(p.n) end end
        local said = #marked > 0 and table.concat(marked, ', ') or 'no preset'
        if said ~= said_worn then
            said_worn = said
            log('presets page: worn mark on ' .. said)
        end
        for _, p in ipairs(list) do
            local f = p.fit and Fits.get(p.fit)
            out[#out + 1] = {id = 'preset:' .. p.n, preset = p.n, text = p.name or t.closet.presets.name:format(p.n),
                fit = p.fit, line = p.gone and eq.missing or f and (f.Outfit or p.fit) or region,
                worn = on[p.n] or nil}
        end
        return out
    end
    -- What is read from the catalogue alone, kept until it changes (Fits.PACKS, Fits.REV, Fits.BY_ID) or the model
    -- lists another curated fit (closet/ui/model.lua's m.rev, bumped by its warm).
    local counted = {}
    local function fresh()
        local mrev = o.model and o.model.rev
        if counted.packs ~= Fits.PACKS or counted.rev ~= Fits.REV or counted.hand ~= Fits.BY_ID
            or counted.mrev ~= mrev then
            counted = {packs = Fits.PACKS, rev = Fits.REV, hand = Fits.BY_ID, mrev = mrev}
        end
        return counted
    end
    -- The base body's controls by kind: skin (colours, numbers, finishes) and shape (its ShapeKeys); any: a row the
    -- Shape page draws of it (outfit's body rows: those, or a section's toggles). Review of PR 65 (F9): grid() reads
    -- them each tick through can_shape. Its options rows come from the catalogue alone, so each body's are kept.
    local function controls(body)
        local c = fresh()
        c.controls = c.controls or {}
        local got = body and c.controls[body]
        if got then return got[1], got[2], got[3] end
        local skin, shape, any = false, false, false
        for _, item in ipairs(body and o.model.options(body, nil, nil, {'BaseBody'}) or {}) do
            shape = shape or item.shape ~= nil
            skin = skin or item.colour ~= nil or item.channel ~= nil or item.finish ~= nil or item.number ~= nil
            any = any or item.toggles ~= nil and #item.toggles > 0
        end
        any = any or skin or shape
        if body then c.controls[body] = {skin, shape, any} end
        return skin, shape, any
    end
    -- Whether the Shape page has a row: closet/shape.lua's sliders or the base body's controls. Game check of
    -- 9143fd6f6: the Right arrow on a base body with neither opened an empty page, which turned the closet off.
    function self.can_shape()
        if o.shape and #(o.shape.rows() or {}) > 0 then return true end
        return (select(3, controls(base_body())))
    end
    -- The parts listed over base body fit base (every slot of the Body page's regions but BaseBody and the head's):
    -- those it can wear, the pieces its lists show (Schizo 5 Dec 2026: body-only lists; a family's piece only on another
    -- of its base bodies counted once, when the lists still showed it as a Needs body row).
    -- others: the outfits but base itself with a part listed over it (Schizo 6 Dec 2026: a body with none has
    -- nothing to mix).
    -- Measured nowhere yet: a count reads every slot's tiles, so each is kept until the catalogue changes (Fits.PACKS,
    -- Fits.REV; fresh above).
    local function parts(base)
        fresh()
        if counted[base] then return table.unpack(counted[base]) end
        if not counted.slots then
            counted.slots = {}
            for _, m in ipairs(Slots.MENUS) do
                for _, slot in ipairs(m.id ~= 'head' and Buttons.slots(m.id, Slots) or {}) do
                    if slot ~= 'BaseBody' then counted.slots[#counted.slots + 1] = slot end
                end
            end
        end
        -- Game check of c62583f72 (1041 packs): reading each slot's tiles over every base body froze the game 91 s.
        local n, others = o.model.count(counted.slots, {{fit = base, slots = {'BaseBody'}}})
        counted[base] = {n, others}
        return n, others
    end
    -- Base Body's rows for its BaseBody slot, one flat list (Schizo 7 Dec 2026, region grid): '<Outfit> · N parts',
    -- most parts first, the fewest at the bottom, then by name; other=true on another skeleton than the worn one.
    -- on: the worn base body. Schizo 6 Dec 2026: nothing to mix. A base body with no part of another outfit over it is not listed.
    -- Only Base fits (a compat sidecar's base body) and the worn one.
    local function base_rows(t, worn, on, name)
        local rows, count = {}, {}
        for _, tile in ipairs(o.model.tiles('BaseBody', worn)) do
            local f = not tile.none and Fits.get(tile.fit)
            -- Schizo 7 Dec 2026 ("Why are there TONS of base bodies? I thought there were only supposed to be a few"):
            -- any outfit with its own skin has the BaseBody slot. About 280 packs' sidecars say Role body. Only a
            -- sidecar's Base body (the closet's compat sidecars mark 8) is listed, and the worn one.
            if f and (f.Base or tile.fit == on) and select(2, parts(tile.fit)) > 0 then
                rows[#rows + 1], count[tile.fit] = tile, parts(tile.fit)
            end
        end
        local function key(tile) return tile.name or tile.fit end
        local mine = Fits.family(worn)
        -- Schizo 7 Dec 2026: each body's parts count, most first, the smallest at the bottom (then by name).
        table.sort(rows, function(a, b)
            if count[a.fit] ~= count[b.fit] then return count[a.fit] > count[b.fit] end
            if key(a) ~= key(b) then return key(a) < key(b) end
            return a.fit < b.fit
        end)
        local out = {}
        for _, tile in ipairs(rows) do
            local fam, n = (Fits.get(tile.fit).Body or 'eve'), count[tile.fit]
            local text = (n == 1 and t.closet.equip.part or t.closet.equip.parts):format(key(tile), n)
            -- The outfit's name (Peak Form, not its folder FitBase).
            out[#out + 1] = {id = 'BaseBody:' .. tile.fit, text = text, icon = (Fits.get(tile.fit) or {}).Image,
                slot = 'BaseBody', fit = tile.fit, worn = on == tile.fit or nil, family = fam,
                other = fam ~= mine or nil,
                line = t.closet.options.named:format(name, said(tile.outfit, tile.pack, t.closet.tabs.base))}
        end
        return out
    end
    function self.region_rows(id, sub)
        local t = w()
        if id == 'presets' then return preset_rows(t) end
        local worn = o.dress.choices and o.dress.choices() or {}
        local region = t.closet.tabs[id]
        local out, subs = {}, {}
        for _, m in ipairs(Slots.MENUS) do
            if m.id == id then for _, s in ipairs(m.subs or {}) do subs[s] = true end end
        end
        for _, slot in ipairs(Buttons.slots(id, Slots)) do
            local name = t.closet.slots[slot] or slot
            local on, word = o.model.worn(worn, slot)
            local tiles = o.model.tiles(slot, worn)
            -- BaseBody: its None, then the flat body list (base_rows) in place of a tile per base body.
            if slot == 'BaseBody' then tiles = {tiles[1], {bodies = base_rows(t, worn, on, name)}} end
            -- Review of b4548f6d6: after a body family switch the old family's piece stays in the choices but is off
            -- her (Dress.plan): its row is not listed, the slot's None is worn.
            local off_her, mine = false, 0
            for _, tile in ipairs(tiles) do
                if not tile.none and tile.unavailable and on == tile.fit then off_her = true end
                if not tile.none and not tile.unavailable then mine = mine + 1 end
            end
            -- Game check of 6d682fc76: with the other bodies' pieces gone, a slot with nothing for her body still
            -- listed its None row alone (Skin suit: None, four tattoo Nones on Hips). Such a slot lists no row; Base
            -- Body's None (No base body) stays. Review: its pieces are counted in every sub (a piece's own Sub can put
            -- them under another sub than the slot's None). A slot with a choice (one off her too) keeps its None,
            -- the only way to take the choice off.
            local none_at = nil
            for _, tile in ipairs(tiles) do
                -- A piece's own Sub (its sidecar's) wins over its slot's when it is a sub of this region (Ruling 9);
                -- None goes with the slot's.
                if sub == nil or (not tile.none and subs[tile.sub] and tile.sub or Slots.sub(slot)) == sub then
                    if tile.none then
                        -- Base Body's None: No base body (task 9e), the look worn on EVE's own body.
                        local none = slot == 'BaseBody' and t.closet.equip.no_base
                            or t.closet.options.named:format(name, t.closet.row.none)
                        out[#out + 1] = {id = 'none:' .. slot, text = none, none = true, slot = slot,
                            worn = (on == nil or off_her) or nil, line = region}
                        if slot ~= 'BaseBody' then none_at = #out end
                    elseif tile.bodies then table.move(tile.bodies, 1, #tile.bodies, #out + 1, out)
                    elseif not tile.unavailable then -- Schizo 5 Dec 2026: pieces for another body are not listed.
                        -- Worn: the worn word's piece (an old look's Slot is the first piece in it).
                        local mine = on == tile.fit and (word == tile.slot
                            or Fits.piece(on, word) ~= nil and Fits.piece(on, word) == Fits.piece(on, tile.slot))
                        -- Game check of 6d682fc76: 'Top · Battle Queen' read 'Top' once its twin of another body
                        -- left the list. A Mix and Match piece's row names its outfit after it (unless its name
                        -- already does); the Head page's rows keep their own names (a head pack is mostly one piece).
                        local text = tile.name or tile.outfit or tile.fit
                        -- Game check of 2fb4381b6: EVE's own eyes (closet/head/stock.lua's EYES_ID, no SB name) read
                        -- 'Eyes_Own'.
                        if tile.fit == 'SB.Eyes_Own' then text = t.closet.equip.own_eyes or text end
                        if id ~= 'head' and tile.outfit and tile.outfit ~= text and not text:find(tile.outfit, 1, true) then
                            text = text .. ' · ' .. tile.outfit
                        end
                        out[#out + 1] = {id = tile.slot .. ':' .. tile.fit, text = text,
                            icon = (Fits.get(tile.fit) or {}).Image, slot = tile.slot, fit = tile.fit,
                            worn = mine or nil,
                            -- The outfit's name (Battle Queen, not its folder StageFighter), its pack's when the
                            -- outfit is the piece itself (a head pack). Game check of 3e0f0c0e4: EVE's own eyes
                            -- (no pack) read 'Eyes: ', blank; a stock piece reads Stock.
                            line = t.closet.options.named:format(name, said(tile.outfit ~= tile.name and tile.outfit
                                or nil, tile.pack, tile.display and t.closet.equip.sorts.stock, region)),
                            outfit = tile.outfit or tile.pack}
                    end
                end
            end
            if none_at and mine == 0 and on == nil then table.remove(out, none_at) end
        end
        -- Game check of b4548f6d6: Intimate listed two rows both named 'Pubic hair' (two packs). Pieces of one name
        -- get their outfit's name after it.
        local named = {}
        for _, r in ipairs(out) do if r.fit and not r.action then named[r.text] = (named[r.text] or 0) + 1 end end
        for _, r in ipairs(out) do
            if r.fit and r.outfit and named[r.text] and named[r.text] > 1 and r.outfit ~= r.text then
                r.text = r.text .. ' · ' .. r.outfit
            end
        end
        if id ~= 'body' then return out end
        local body = base_body()
        local skin, shape, any = controls(body)
        local morphs = o.shape and #(o.shape.rows() or {}) > 0
        -- Skin: one row to the Shape page, which opens on its Skin category (Ruling 2).
        if sub == 'skin' and skin then
            out[#out + 1] = {id = 'skin', text = t.closet.subs.skin, action = 'shape', line = region}
        end
        if sub == nil and (morphs or any)
            or sub == 'shape' and (morphs or shape) then
            out[#out + 1] = {id = 'shape', text = t.closet.options.shape, action = 'shape', line = region}
        end
        return out
    end
    -- A list of rows with something to wear or open: a row past the None rows.
    local function filled(rows)
        for _, r in ipairs(rows) do if not r.none then return true end end
        return false
    end
    -- The subcategories of region id with a filled row, in Slots.MENUS order ({} for a region with none).
    function self.subs(id)
        local out = {}
        for _, m in ipairs(Slots.MENUS) do
            if m.id == id then
                for _, sub in ipairs(m.subs or {}) do
                    if filled(self.region_rows(id, sub)) then out[#out + 1] = sub end
                end
            end
        end
        return out
    end
    -- The Mix and Match page's regions, in Slots.MENUS order: each with a filled sub, or filled rows when it has none.
    -- Head is not one: it has a page of its own (Schizo 5 Dec 2026).
    function self.regions()
        local out = {}
        for _, m in ipairs(Slots.MENUS) do
            if m.id == 'head' then -- The Head page's.
            elseif m.subs and #self.subs(m.id) > 0 or not m.subs and filled(self.region_rows(m.id)) then
                out[#out + 1] = m.id
            end
        end
        return out
    end
    -- The Mix and Match grid (Schizo 7 Dec 2026): {id, empty} per region in Slots.MENUS order, Head not one. empty: nothing
    -- for her body (no Base Body row past None; no part that fits; Body also no Shape page). No counts (parts' 91 s):
    -- model.any stops at the first fit, kept per worn base body until the catalogue changes.
    function self.grid()
        local worn = o.dress.choices and o.dress.choices() or {}
        local c = fresh()
        c.grid = c.grid or {}
        local key = tostring(Fits.base_body(worn))
        if not c.grid[key] then
            local any = {}
            for _, m in ipairs(Slots.MENUS) do
                -- A base body worn: No base body has a job, even with no body to mix (review of the region grid).
                if m.id == 'base' then any.base = filled(self.region_rows('base'))
                    or o.model.worn(worn, 'BaseBody') ~= nil
                elseif m.id ~= 'head' then any[m.id] = o.model.any(Buttons.slots(m.id, Slots), worn) end
            end
            c.grid[key] = any
        end
        -- Read every tick (page.lua's grid_tick, wiring's buttons): the same list while nothing it reads changed.
        local shape = not c.grid[key].body and self.can_shape() or false
        local last = c.grid_last
        if last and last.key == key and last.shape == shape then return last.list end
        local out = {}
        for _, m in ipairs(Slots.MENUS) do
            if m.id ~= 'head' then
                local has = c.grid[key][m.id] or m.id == 'body' and shape
                out[#out + 1] = {id = m.id, empty = not has}
            end
        end
        c.grid_last = {key = key, shape = shape, list = out}
        return out
    end
    -- How many worn pieces Dress.plan leaves off her: a choice of another body all its pieces (a whole outfit one),
    -- any other refusal one. The Base Body list's line after a body of another skeleton.
    function self.hidden()
        local plan = o.dress.plan and o.dress.plan()
        local worn = o.dress.choices and o.dress.choices() or {}
        local n = 0
        for _, u in ipairs(plan and plan.unmatched or {}) do
            if u.why:match('^needs body ') then
                for _, c in ipairs(worn) do if c.fit == u.fit then n = n + (c.slots and #c.slots or 1) end end
            else n = n + 1 end
        end
        return n
    end
    return self
end

return PageModel
