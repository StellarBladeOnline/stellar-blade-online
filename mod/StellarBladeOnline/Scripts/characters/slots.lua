-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The characters' per-coop-slot store sbo-character-slots.txt (plan C). One line per coop slot 0 to 4 of
-- space-separated key=value fields, '-' for none: slot, id (the roster id chosen there), row (its Lily row, which the
-- DLL's cut swap reads: native/src/characters/cut.h's parse_slots), worn (the SBOChar_ item last worn, which late rows
-- give back: characters/rows/rows.lua) and suit (the last of SB's own suits worn, which sbo character off equips:
-- characters/front.lua). The line old=read marks the one-time read of an older build's sbo-character.txt as done. A line
-- this file cannot read is skipped. tests/native/characters/sbo-character-slots.txt is the example both sides parse.
-- The one-time read: at the first coop load with the characters rows in and EVE in the world, a slot with no line takes
-- the id of sbo-character.txt (today's wear, characters/wear.lua). Its item is given unless SB says she holds it, then
-- equipped. Then old=read, so it runs once; never on SB's own saves or in Online.
local Roster=require('characters.roster')
local List=require('characters.rows.list')
local Slots={}
Slots.KEYS={'id','row','worn','suit'}
Slots.FALLBACK='BS_Green_Suit' -- SB's load fallback for slot 5 (characters/rows/rows.lua's Rows.FALLBACK).
-- The store's text -> {[slot]={id=,row=,worn=,suit=}} (nil for '-'), and whether old=read is there.
function Slots.parse(text)
    local t,old={},false
    for line in tostring(text or ''):gmatch('[^\r\n]+') do
        if line=='old=read' then old=true end
        local slot=tonumber((line..' '):match('^slot=([0-4])%s') or '')
        if slot then
            local r={}
            for _,k in ipairs(Slots.KEYS) do
                local v=line:match('%f[%w]'..k..'=(%S+)')
                if v and v~='-' then r[k]=v end
            end
            t[slot]=r
        end
    end
    return t,old
end
-- The store's text for t, slots in order, then old=read when old.
function Slots.text(t,old)
    local out={}
    for slot=0,4 do
        local r=t[slot]
        if r then
            local f={'slot='..slot}
            for _,k in ipairs(Slots.KEYS) do f[#f+1]=k..'='..(r[k] or '-') end
            out[#out+1]=table.concat(f,' ')
        end
    end
    if old then out[#out+1]='old=read' end
    return #out>0 and table.concat(out,'\n')..'\n' or ''
end
-- o: read() the store's text or nil; write(text) true once written; log(line); old() the first tab field of
-- sbo-character.txt or nil; sb() characters/sb.lua's read; give(alias) and equip(alias), SB's requests, true once sent;
-- missing(row) (optional) which asset of a roster row is not on this PC (characters/wear.lua's), nil for none.
function Slots.new(o)
    local self={}
    local function load() return Slots.parse(o.read()) end
    local function save(t,old)
        local ok=o.write(Slots.text(t,old))
        if not ok then o.log('sbo-character-slots.txt not written') end
        return ok
    end
    -- slot's record, or nil.
    function self.get(slot) return slot and (load())[slot] or nil end
    -- Sets k of slot's record to v (nil: none), or each key of the list k; written only on a change. Returns true once
    -- kept.
    function self.set(slot,k,v)
        if not slot then return false end
        local t,old=load()
        local r=t[slot] or {}
        local same=t[slot]~=nil
        for _,key in ipairs(type(k)=='table' and k or {k}) do same,r[key]=same and r[key]==v,v end
        if same then return true end
        t[slot]=r
        return save(t,old)
    end
    -- Each characters tick on a coop slot with SB's slot 5 alias: an SBOChar_ item there sets id, row (a Lily row, else
    -- none) and worn; one of SB's suits sets suit. It sets worn to none unless it is SB's load fallback (late rows
    -- then give worn back).
    function self.note(slot,alias)
        if not (slot and type(alias)=='string') then return end
        local t,old=load()
        local r=t[slot] or {}
        local id=alias:match('^SBOChar_(.+)$')
        local want={id=r.id,row=r.row,worn=r.worn,suit=r.suit}
        if id then
            local row=Roster.get(id)
            want.id,want.row,want.worn=id,row and row.of=='lily' and id or nil,alias
        else
            want.suit=alias
            if alias~=Slots.FALLBACK then want.worn=nil end
        end
        local same=t[slot]~=nil
        for _,k in ipairs(Slots.KEYS) do same=same and r[k]==want[k] end
        if same then return end
        t[slot]=want
        save(t,old)
    end
    -- The one-time read, at each characters tick: where 'coop', 'save' or 'online'; slot the coop slot played; ready
    -- true once the rows are in and EVE is in the world.
    function self.first(where,slot,ready)
        if where~='coop' or not (slot and ready) then return end
        local t,old=load()
        if old then return end
        local id=o.old()
        local row=id and Roster.get(id)
        local item=row and List.BY_ID[id] -- None for the test tries (Roster.tries), which are for Online only.
        if t[slot] or not item then
            save(t,true)
            return o.log('sbo-character.txt read once: '..(t[slot] and 'slot '..slot..' has its own line'
                or 'no character in it'))
        end
        local alias=item.alias
        local sb=o.sb()
        local it=sb and sb.items[id]
        if it and it.pass==false then
            save(t,true)
            return o.log('sbo-character.txt read once: '..id..' refused, its DLC condition fails')
        end
        local gone=o.missing and o.missing(row)
        if gone then
            save(t,true)
            return o.log('sbo-character.txt read once: '..id..' refused, '..gone)
        end
        t[slot]={id=id,row=row.of=='lily' and id or nil,worn=alias,
            suit=sb and type(sb.slot5)=='string' and not sb.slot5:match('^SBOChar_') and sb.slot5 or nil}
        if not save(t,true) then return end
        local gave=not (it and it.held) and o.give(alias)
        o.log('sbo-character.txt read once: '..id..' for coop slot '..slot..', '..alias
            ..(gave and ' given, ' or ' held, ')..(o.equip(alias) and 'equipped' or 'not equipped'))
    end
    return self
end
return Slots
