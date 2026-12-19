-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- characters/sb.lua: the ids follow the batch's ItemTable rows; the native text parses into slot 5 and per id held and
-- pass (2 unread); a short text or 'none' is refused; the reader joins the characters until the end and answers off.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Sb=require('characters.sb')
local ids=Sb.ids()
assert(#ids==18 and ids[1]=='tachy' and ids[4]=='scarlet' and ids[17]=='lily_yorha','The batch order')
local function text(slot,set)
    local t={}
    for k,id in ipairs(ids) do t[k]=set[id] or '01' end
    return slot..' '..table.concat(t)
end
local r=Sb.parse(text('BS_05',{kaya='11',scarlet='00',lily_yorha='22'}))
assert(r.slot5=='BS_05' and r.items.kaya.held==true and r.items.kaya.pass==true,'Held and passing')
assert(r.items.scarlet.held==false and r.items.scarlet.pass==false,'Not held, failing')
assert(r.items.lily_yorha.held==nil and r.items.lily_yorha.pass==nil,'Unread')
assert(Sb.parse(text('-',{})).slot5==false and Sb.parse(text('?',{})).slot5==nil,'Slot 5 empty or unread')
assert(Sb.parse('none')==nil and Sb.parse('BS_05 0101')==nil,"'none' and a short text are refused")
local want=text('SBOChar_kaya',{})
local at=0
local reader=Sb.new(function(name)
    assert(name=='sbo_char_items')
    return function(...)
        assert(select('#',...)==129)
        at=at+1
        local n=at<=#want and 1+want:byte(at) or 1
        if n==1 then at=0 end
        return table.unpack({...},1,n)
    end
end)
local t=reader.read()
assert(t and t.slot5=='SBOChar_kaya' and t.items.tachy.pass==true,'The reader joins the text')
-- sbo character probe live: the same loop reads sbo_char_probe's line as it is.
local line='characters probe live: EquipmentTable row SBOChar_tachy unread (a read failed)'
at=0
local live=Sb.new(function(name)
    assert(name=='sbo_char_probe')
    return function(...)
        at=at+1
        local n=at<=#line and 1+line:byte(at) or 1
        return table.unpack({...},1,n)
    end
end)
assert(live.live()==line,'The probe line is read whole')
local off=Sb.new(function() return function() end end)
assert(off.live()==nil,'0 results: the probe is off')
assert(off.read()==nil,'0 results: off')
assert(Sb.new(nil).read()==nil,'No native part')
print('characters_sb_test ok')
