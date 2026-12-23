-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The chosen character's Online state (the SBO server's GET /v1/me/online?character=<id> answer, decoded) as the text
-- of sbo-online.txt, in the format native/src/online/saves/shell.h defines (its parse() is the reference): the
-- version line, the place, one item line a held item, the equip, quick and suit lines, then end.
-- - The place (Shell.place): the server's camp ({map, alias}: SB's MapName and CampAlias as the game sent them) when
--   both pass shell.h's name rule and CAMPS knows the camp's spot (the "at" line: the server keeps no spot). Else
--   PLACE, a camp of SB's Xion: the flow warps to SBO Xion right after the load. last_seat is a realm seat (a map
--   hash and a spot in SBO's own maps): it names no camp of SB. shortcut: CAMPS holds PLACE alone; add a camp's spot
--   once a load at it is tested in game.
-- - BetaCrystal is an item of the save: the wallet ("betacrystal") becomes its line, an inventory entry of that name
--   gives way to it.
-- - Every official SB cosmetic is open to every account in Online (her decision 1 of 2026-12-08). The answer's "open"
--   lists their ItemTable rows: each one the inventory lacks gets an item line of count 1 after the inventory, so SB's
--   equipment menu lists every open cosmetic and a new character holds the template's suit (online/saves/shell.h
--   clears a template equip whose item is not among the items).
-- - The Tumbler (SB's Recovery_HP_Potion) is held from the start: a character whose inventory names none gets TUMBLER,
--   full. SB refills it at a camp and after a death only when it is held, so a memory mission began without a heal
--   (seen in game on 2026-12-22). An inventory that names it keeps its count.
-- - The equipped slots are the mod's words: equip_<0-63> (the game's equip type), quick_<0-15> and suit_<0-15>, plus the
--   four outfit slots the relay shows (SBO-Server's suit, hair, ear and face, which online/entry/equip.lua puts): equip
--   5, 8, 10 and 11, before an equip_<type> of the same type. A slot of another word, or one whose item she does not
--   hold, is left out (shell.h refuses those). An outfit slot's piece she does not hold gets an item line of count 1
--   first: the server took it at PUT /v1/me/equipped (an official SB cosmetic open to every account, or an owned
--   one), so EVE wears it after the load. shell.h wants every equip's item among the items.
-- - Names are 1 to 64 of A-Z, a-z, 0-9 and _; counts 1 to 999999999; 4096 items at most. Anything else is left out and
--   counted in the answer's second value.
local Shell={}
Shell.VERSION='sbo-online 1'
Shell.MONEY='BetaCrystal'
-- online.entry's copy of online/saves/commands.lua's sample place: a camp of SB's Xion as one of the player's own saves
-- holds it (MapName E04, CampAlias Xion_10_EnvS_060 and that spot).
Shell.PLACE={map='E04',camp='Xion_10_EnvS_060',at='-4898.648 7474.126 689.19 150.967'}
-- 6 held, 6 charged: what SB refills an Online character's Tumbler to (read off its HUD in game, 2026-12-22). The charge
-- is given, for the template save holds an empty Tumbler and online/saves/shell.h keeps the charge of an item it holds.
Shell.TUMBLER='Recovery_HP_Potion 6 6'
-- The camps whose spot is known, by "<map> <alias>": the at line written with them.
Shell.CAMPS={['E04 Xion_10_EnvS_060']=Shell.PLACE.at}
local MAX_COUNT,MAX_ITEMS=999999999,4096
local SLOTS={equip={'equip',63},quick={'quick',15},suit={'suit',15}}
-- The outfit slots by SBO-Server's words, as SB's equip types (ESBEquipType, read in Ghidra on build 26123051:
-- NanoSuit 5, Hair1 8, Accessory1 10, Accessory2 11).
Shell.OUTFIT={suit=5,hair=8,ear=10,face=11}
local function name_ok(s) return type(s)=='string' and #s>=1 and #s<=64 and s:find('^[%w_]+$')~=nil end
local function count_ok(n) return math.type(n)=='integer' and n>=1 and n<=MAX_COUNT end
-- n as an integer when it is a whole JSON number, else nil.
local function whole(n) return type(n)=='number' and math.tointeger(n) or nil end

-- The place the shell names ({map=, camp=, at=}) and why, for the log.
function Shell.place(state)
    local c=type(state)=='table' and state.camp
    if type(c)~='table' then return Shell.PLACE,'the server names no camp' end
    if not (name_ok(c.map) and name_ok(c.alias)) then
        return Shell.PLACE,'the server\'s camp is no name the shell takes'
    end
    local at=Shell.CAMPS[c.map..' '..c.alias]
    if not at then return Shell.PLACE,'no spot known for the server\'s camp '..c.map..' '..c.alias end
    return {map=c.map,camp=c.alias,at=at},'the server\'s camp'
end

-- text, skipped (the entries left out), why (Shell.place's). at ({map=, camp=, at=}), when given, is the place
-- instead: the Online map's arrival (online/entry/map/data.lua's SHELL) for the connect's shell, which has no state.
function Shell.text(state,at)
    state=type(state)=='table' and state or {}
    local place,why=Shell.place(state)
    if at then place,why=at,'the place asked' end
    local out={Shell.VERSION,'# GET /v1/me/online version '..tostring(whole(state.version) or '?'),
        'map '..place.map,'camp '..place.camp,'at '..place.at}
    local skipped,held,n=0,{},0
    local function item(name,count) -- held: by lower case, as shell.h refuses an item given twice in any case.
        if type(name)=='string' and held[name:lower()] then skipped=skipped+1; return end
        if n>=MAX_ITEMS or not name_ok(name) or not count_ok(count) then skipped=skipped+1; return end
        held[name:lower()],n=true,n+1
        out[#out+1]='item '..name..' '..count
    end
    local money=whole(state.betacrystal)
    if money and money>0 then item(Shell.MONEY,math.min(money,MAX_COUNT)) end
    for _,e in ipairs(type(state.inventory)=='table' and state.inventory or {}) do
        if type(e)~='table' then skipped=skipped+1
        else item(e.item,whole(e.count)) end -- A BetaCrystal entry after the wallet's line is left out.
    end
    for _,row in ipairs(type(state.open)=='table' and state.open or {}) do
        if not (type(row)=='string' and held[row:lower()]) then item(row,1) end
    end
    -- Only for an answer with an inventory: the connect's shell has none. First of the items, while the limit has room.
    if type(state.inventory)=='table' and not held['recovery_hp_potion'] and n<MAX_ITEMS then
        table.insert(out,6,'item '..Shell.TUMBLER)
    end
    local slots,taken={},{} -- taken: "equip 5", once (equip_5 and equip_05 are one slot for shell.h).
    local equipped=type(state.equipped)=='table' and state.equipped or {}
    local names={}
    for slot in pairs(equipped) do names[#names+1]=tostring(slot) end
    -- pairs has no order: the same state gives the same file. The outfit slots first, so they hold their equip type.
    table.sort(names,function(a,b)
        if (Shell.OUTFIT[a]~=nil)~=(Shell.OUTFIT[b]~=nil) then return Shell.OUTFIT[a]~=nil end
        return a<b
    end)
    for _,slot in ipairs(names) do
        local it=equipped[slot]
        if Shell.OUTFIT[slot] and name_ok(it) and not held[it:lower()] then item(it,1) end
        local word,index=tostring(slot):match('^(%a+)_(%d+)$')
        if Shell.OUTFIT[slot] then word,index='equip',tostring(Shell.OUTFIT[slot]) end
        local kind=SLOTS[word or '']
        local i=index and #index<=2 and tonumber(index)
        local key=kind and i and kind[1]..' '..i
        if key and i<=kind[2] and not taken[key] and type(it)=='string' and name_ok(it) and held[it:lower()] then
            taken[key]=true
            slots[#slots+1]=key..' '..it
        else skipped=skipped+1 end
    end
    table.sort(slots)
    for _,l in ipairs(slots) do out[#out+1]=l end
    out[#out+1]='end'
    return table.concat(out,'\n')..'\n',skipped,why
end
return Shell
