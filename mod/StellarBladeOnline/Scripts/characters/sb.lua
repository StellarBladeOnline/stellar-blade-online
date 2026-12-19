-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- SB's view of the characters' items for our EVE (native/src/characters/dlc.h through sbo_char_items, on the game
-- thread, one character a call: how many of 129 arguments come back is 1 + the character, 1 at the text's end, 0 off):
-- the item in her slot 5, and per SBOChar_ item whether she holds it and whether its DLC condition passes for her, as
-- SB's own functions answer. The reader is characters' copy of closet/native.lua's M.closet_sb loop.
local List=require('characters.rows.list')
local Sb={}
-- The roster ids of the batch's ItemTable rows, in the batch's order (the native text's order).
function Sb.ids()
    local by,out={},{}
    for id,r in pairs(List.BY_ID) do by[r.alias]=id end
    for _,r in ipairs(List.ROWS) do if r[1]=='ItemTable' then out[#out+1]=by[r[2]] end end
    return out
end
-- The text read: {slot5=<alias>, false for none, nil unread; items={[id]={held=, pass=}}, each true, false or nil
-- unread}, or nil and why ('none' while EVE's FSB or her inventory is not there).
function Sb.parse(text)
    if text=='none' then return nil,'no EVE in the logic world yet' end
    local slot,pairs_=tostring(text):match('^(%S+) ([012]*)$')
    local ids=Sb.ids()
    if not slot or #pairs_~=2*#ids then return nil,'sbo_char_items gave '..tostring(text) end
    local function bit(c) if c=='2' then return nil end return c=='1' end
    local out={items={}}
    if slot=='-' then out.slot5=false elseif slot~='?' then out.slot5=slot end
    for k,id in ipairs(ids) do
        out.items[id]={held=bit(pairs_:sub(2*k-1,2*k-1)),pass=bit(pairs_:sub(2*k,2*k))}
    end
    return out
end
-- native(name): the DLL export (package.loadlib's answers), nil without the native part.
function Sb.new(native)
    local self={}
    local f,why
    -- The text read now, parsed, or nil and why.
    function self.read()
        if f==nil and native then f,why=native('sbo_char_items') end
        if type(f)~='function' then return nil,'the native part has no sbo_char_items ('..tostring(why)..')' end
        local zeros,out={},{}
        for i=1,129 do zeros[i]=0 end
        for _=1,600 do -- The native text holds 511 characters at most.
            local n=select('#',f(table.unpack(zeros)))
            if n==0 then return nil,'sbo_char_items is off (not the pinned game build, sbo off, or after its fault)' end
            if n==1 then return Sb.parse(table.concat(out)) end
            out[#out+1]=string.char(n-1)
        end
        return nil,'sbo_char_items gave no end'
    end
    return self
end
return Sb
