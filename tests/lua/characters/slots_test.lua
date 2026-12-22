-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The characters' per-coop-slot store (characters/slots.lua) over a fake file. Covered: the example the DLL's test
-- parses too (tests/native/characters/sbo-character-slots.txt) is read and written back as it is; the five coop slots
-- kept apart; a line the store cannot read keeps the others; SB's slot 5 noted per slot (an SBOChar_ item, a Lily row,
-- SB's suit, SB's load fallback), with no write when nothing changes; the one-time read of an older
-- sbo-character.txt: one store line, one give and one equip at the first coop load, nothing at the next load, nothing
-- on SB's own saves, in Online or before the rows; a held item only equipped; a slot with its own line, a DLC
-- condition that fails, or meshes missing on this PC, gives nothing; a row with no SBOChar_ item (Raven in one of EVE's
-- suits, Online only) counts as no character.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Slots=require('characters.slots')
local function store(text)
    local w={text=text,logs={},gives={},equips={},old='lily_stargazer',items={},slot5='BS_05',writes=0}
    w.s=Slots.new({read=function() return w.text end,
        write=function(x) w.text=x; w.writes=w.writes+1; return true end,
        log=function(m) w.logs[#w.logs+1]=m end,old=function() return w.old end,
        sb=function() return {slot5=w.slot5,items=w.items} end,missing=function() return w.missing end,
        give=function(a) w.gives[#w.gives+1]=a; return true end,
        equip=function(a) w.equips[#w.equips+1]=a; return true end})
    return w
end

-- The shared example: what the DLL reads is what this file writes.
local f=assert(io.open('tests/native/characters/sbo-character-slots.txt','rb'))
local fixture=f:read('a')
f:close()
local t,old=Slots.parse(fixture)
assert(t[0].id=='kaya' and t[0].row==nil and t[0].worn=='SBOChar_kaya' and t[0].suit=='BS_05' and not old,
    'The example\'s slot 0 line')
assert(t[2].id=='lily_stargazer' and t[2].row=='lily_stargazer' and t[2].worn==nil and t[2].suit=='BS_37',
    'The example\'s slot 2 line')
assert(Slots.text(t,false)==fixture,'The writer writes the example as the DLL reads it')

-- Five coop slots kept apart.
local w=store(nil)
for slot=0,4 do assert(w.s.set(slot,'suit','BS_0'..slot)) end
w.s.set(3,{'id','row'},'lily_rainy')
for slot=0,4 do
    local r=w.s.get(slot)
    assert(r.suit=='BS_0'..slot and (r.row=='lily_rainy')==(slot==3) and (r.id=='lily_rainy')==(slot==3),
        'Slot '..slot..' keeps its own line')
end
local writes=w.writes
w.s.set(3,{'id','row'},'lily_rainy')
assert(w.writes==writes,'The same values again: no write')
w.s.set(3,{'id','row'},nil)
assert(w.s.get(3).row==nil and w.s.get(3).id==nil and w.s.get(3).suit=='BS_03','A row cleared, the suit kept')
assert(w.s.get(nil)==nil and not w.s.set(nil,'row','lily'),'No slot: nothing read or written')

-- A line the store cannot read keeps the others.
w=store('slot=1 id=kaya row=- worn=SBOChar_kaya suit=BS_05\nnonsense here\nslot=9 id=x\nslot=3 id=lily row=lily worn=SBOChar_lily suit=-\n')
assert(w.s.get(1).id=='kaya' and w.s.get(3).row=='lily' and w.s.get(9)==nil,'The lines it reads are kept')
w.s.set(3,'suit','BS_37')
assert(w.s.get(1).worn=='SBOChar_kaya' and w.s.get(3).suit=='BS_37' and not w.text:find('nonsense',1,true),
    'A write keeps the other slots and drops the unread line')

-- SB's slot 5 noted for the slot played.
w=store(nil)
w.s.note(1,'SBOChar_lily_rainy')
local r=w.s.get(1)
assert(r.id=='lily_rainy' and r.row=='lily_rainy' and r.worn=='SBOChar_lily_rainy','An SBOChar_ Lily item sets id, row and worn')
w.s.note(1,'BS_37')
r=w.s.get(1)
assert(r.suit=='BS_37' and r.worn==nil and r.row=='lily_rainy','One of SB\'s suits sets suit, clears worn, keeps the row')
w.s.note(1,'SBOChar_kaya')
w.s.note(1,'BS_Green_Suit')
r=w.s.get(1)
assert(r.id=='kaya' and r.row==nil and r.worn=='SBOChar_kaya' and r.suit=='BS_Green_Suit',
    'Kaya clears the Lily row; SB\'s load fallback keeps worn for late rows')
writes=w.writes
w.s.note(1,'BS_Green_Suit')
w.s.note(1,nil)
w.s.note(nil,'BS_37')
assert(w.writes==writes and w.s.get(0)==nil,'No write when nothing changes, slot 5 is unread or no slot is known')

-- The one-time read of an older sbo-character.txt.
w=store(nil)
w.s.first('coop',2,true)
t,old=Slots.parse(w.text)
assert(t[2].id=='lily_stargazer' and t[2].row=='lily_stargazer' and t[2].worn=='SBOChar_lily_stargazer'
    and t[2].suit=='BS_05' and old,'The first coop load: one store line with the suit kept, marked read')
assert(#w.gives==1 and w.gives[1]=='SBOChar_lily_stargazer' and #w.equips==1 and w.equips[1]=='SBOChar_lily_stargazer',
    'One give and one equip')
w.s.first('coop',2,true)
w.s.first('coop',4,true)
assert(#w.gives==1 and #w.equips==1 and w.s.get(4)==nil,'Nothing at the next load, on any slot')
for _,where in ipairs({'save','online'}) do
    w=store(nil)
    w.s.first(where,0,true)
    assert(w.writes==0 and #w.gives==0 and #w.equips==0,'Nothing on '..where)
end
w=store(nil)
w.s.first('coop',0,false)
w.s.first('coop',nil,true)
assert(w.writes==0 and #w.equips==0,'Nothing before the rows and EVE, or with no slot known')
w=store(nil)
w.items.lily_stargazer={held=true,pass=true}
w.s.first('coop',0,true)
assert(#w.gives==0 and w.equips[1]=='SBOChar_lily_stargazer','A held item is only equipped')
w=store('slot=0 id=kaya row=- worn=SBOChar_kaya suit=BS_05\n')
w.s.first('coop',0,true)
assert(#w.gives==0 and #w.equips==0 and select(2,Slots.parse(w.text)) and w.s.get(0).id=='kaya',
    'A slot with its own line: nothing given, the read marked done')
w=store(nil)
w.old,w.items.scarlet='scarlet',{held=false,pass=false}
w.s.first('coop',0,true)
assert(#w.gives==0 and #w.equips==0 and w.s.get(0)==nil,'A DLC condition that fails gives nothing')
w=store(nil)
w.missing='SBO_Lily_Stargazer_Body is missing on this PC'
w.s.first('coop',0,true)
assert(#w.gives==0 and #w.equips==0 and w.s.get(0)==nil and select(2,Slots.parse(w.text)),
    'Her meshes not on this PC: nothing given')
w=store(nil)
w.old='eve'
w.s.first('coop',0,true)
assert(#w.equips==0 and select(2,Slots.parse(w.text)),'No character in the old file: marked done')
for _,id in ipairs({'raven_47','raven_sbo'}) do
    assert(require('characters.roster').get(id),id..' is a row of the roster')
    w=store(nil)
    w.old=id
    w.s.first('coop',0,true)
    assert(#w.gives==0 and #w.equips==0 and select(2,Slots.parse(w.text)),id..' has no item: marked done')
    w.s.note(0,'BS_05')
    assert(w.s.get(0).suit=='BS_05','EVE\'s suit is kept for sbo character off')
end
print('characters_slots_test ok')
