-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online state as sbo-online.txt (online/entry/shell.lua): the version line first, the place of SB's Xion, the
-- wallet as BetaCrystal before the inventory, the equip, quick and suit slots sorted and only for held items, end
-- last; bad names, counts, slots, a second entry of an item in any case and a second word for one slot left out and
-- counted; an empty or missing state gives the place alone. The server's camp is the place when its names pass and
-- its spot is known. Each open cosmetic the inventory lacks gets an item line of count 1.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Shell=require('online.entry.shell')
local Json=require('online.entry.json')

local state=Json.decode([[{"version":37,"name":"Lyra","character":"raven","betacrystal":1250,
 "inventory":[{"item":"Recovery_HP_Potion","count":4},{"item":"BetaCrystal","count":9},{"item":"Hair_000","count":1},
  {"item":"bad name","count":1},{"item":"Zero","count":0},{"item":"recovery_hp_potion","count":2},
  {"item":"Frac","count":1.5}],
 "owned":["BS_Green_Suit"],
 "equipped":{"suit_0":"Hair_000","equip_8":"Hair_000","quick_0":"Recovery_HP_Potion","equip_5":"BS_Green_Suit",
  "quick_16":"Hair_000","head":"Hair_000","equip_64":"Hair_000","suit_1":null,"equip_08":"Recovery_HP_Potion"},
 "progress":{},"last_seat":null,"camp":{"map":"/Game/Maps/Xion","alias":"Camp_Xion_01","at":1}}]])
local text,skipped=Shell.text(state)
assert(text==table.concat({'sbo-online 1','# GET /v1/me/online version 37','map E04','camp Xion_10_EnvS_060',
    'at -4898.648 7474.126 689.19 150.967','item BetaCrystal 1250','item Recovery_HP_Potion 4','item Hair_000 1',
    'equip 8 Recovery_HP_Potion','quick 0 Recovery_HP_Potion','suit 0 Hair_000','end',''},'\n'),text)
-- Left out: BetaCrystal 9, bad name, Zero, recovery_hp_potion, Frac; equip_5 (not held), quick_16, head, equip_64,
-- suit_1 (null), equip_8 (equip 8 again: equip_08 sorts first and holds it).
assert(skipped==11,skipped)
-- The relay's outfit slots (SBO-Server's suit, hair, ear, face, which online/entry/equip.lua puts) are equip types 5,
-- 8, 10 and 11, ahead of an equip_<type> of the same type.
text,skipped=Shell.text({inventory={{item='BS_07',count=1},{item='HR_Short',count=1},{item='ER_01',count=1},
    {item='FC_02',count=1}},equipped={suit='BS_07',hair='HR_Short',ear='ER_01',face='FC_02',equip_8='BS_07'}})
assert(text:find('\nequip 10 ER_01\nequip 11 FC_02\nequip 5 BS_07\nequip 8 HR_Short\nend\n',1,true) and skipped==1,text)
-- A piece the server keeps in an outfit slot is worn even when her Online inventory lacks it (an official SB cosmetic
-- open to every account, or an owned one): the server checked it at PUT /v1/me/equipped. Its item line comes first, as
-- shell.h wants every equip's item among the items. Another slot word still needs a held item.
text,skipped=Shell.text({betacrystal=10,inventory={{item='HR_Short',count=1}},owned={'BS_Green_Suit'},
    equipped={suit='BS_Green_Suit',hair='HR_Short',ear='bad name',face=Json.null,equip_8='Hair_000',quick_0='FC_02'}})
assert(text:find('\nitem BetaCrystal 10\nitem HR_Short 1\nitem BS_Green_Suit 1\nequip 5 BS_Green_Suit\n'
    ..'equip 8 HR_Short\nend\n',1,true) and skipped==4,text)
-- Left out: ear (bad name), face (null), equip_8 (equip 8 is the hair's), quick_0 (not held).
-- Every official SB cosmetic is open to every account in Online (the server's "open" rows, her decision 1 of
-- 2026-12-08): each one the inventory lacks gets an item line of count 1 after the inventory, so SB's equipment menu
-- lists it and a worn open piece is held. A row the inventory holds (in any case) keeps its count and is no left-out
-- entry; a bad name or a non-string is left out and counted.
text,skipped=Shell.text({inventory={{item='HR_Short',count=2}},open={'BS_Green_Suit','hr_short','bad name','ER_01',7},
    equipped={suit='BS_Green_Suit'}})
assert(text:find('\nitem HR_Short 2\nitem BS_Green_Suit 1\nitem ER_01 1\nequip 5 BS_Green_Suit\nend\n',1,true)
    and skipped==2,text)
-- No "open" (an older server), null or not a list: nothing added.
for _,o in ipairs({Json.null,'BS_Green_Suit',{}}) do
    text,skipped=Shell.text({inventory={{item='HR_Short',count=1}},open=o})
    assert(not text:find('BS_Green_Suit',1,true) and skipped==0,text)
end
-- The Tumbler: an inventory without one gets SB's full count, once, before the other items. One the server names keeps
-- its count. An answer without an inventory gets none.
text,skipped=Shell.text(Json.decode('{"inventory":[]}'))
assert(text:find('\nat [^\n]+\nitem Recovery_HP_Potion 6 6\nend\n') and skipped==0,text)
text,skipped=Shell.text({inventory={{item='HR_Short',count=1}}})
assert(text:find('\nat [^\n]+\nitem Recovery_HP_Potion 6 6\nitem HR_Short 1\nend\n') and skipped==0,text)
text=Shell.text({inventory={{item='recovery_hp_potion',count=2}}})
assert(text:find('\nitem recovery_hp_potion 2\nend\n',1,true) and not text:find('Recovery_HP_Potion',1,true),text)
assert(not Shell.text(nil,Shell.PLACE):find('Potion',1,true))
-- Inside the 4096 items: the open rows past it are left out and counted.
local full={inventory={},open={'BS_A','BS_B','BS_C'}}
for i=1,4095 do full.inventory[i]={item='I'..i,count=1} end
text,skipped=Shell.text(full)
assert(text:find('\nitem BS_A 1\nend\n',1,true) and not text:find('BS_B',1,true) and skipped==2,text)
assert(not text:find('Potion',1,true) and select(2,text:gsub('\nitem ',''))==4096)

-- The place: the server's camp when its names pass and its spot is known, else E04's camp with why.
local _,_,why=Shell.text(state)
assert(why=='the server\'s camp is no name the shell takes',why)
assert(select(2,Shell.place({}))=='the server names no camp')
local place
place,why=Shell.place({camp={map='E04',alias='Xion_10_EnvS_060',at=1}})
assert(place.camp=='Xion_10_EnvS_060' and why=='the server\'s camp',why)
place,why=Shell.place({camp={map='F02',alias='Camp_Eidos7_01',at=1}})
assert(place==Shell.PLACE and why=='no spot known for the server\'s camp F02 Camp_Eidos7_01',why)
Shell.CAMPS['F02 Camp_Eidos7_01']='1 2 3 90'
text,_,why=Shell.text({camp={map='F02',alias='Camp_Eidos7_01',at=1}})
assert(text:find('\nmap F02\ncamp Camp_Eidos7_01\nat 1 2 3 90\n',1,true) and why=='the server\'s camp',text)
Shell.CAMPS['F02 Camp_Eidos7_01']=nil
-- No wallet: an inventory BetaCrystal stands.
text=Shell.text({betacrystal=0,inventory={{item='BetaCrystal',count=7}}})
assert(text:find('\nitem BetaCrystal 7\n',1,true))
-- An empty or missing state: the place alone.
for _,s in ipairs({{},nil,'x'}) do
    text,skipped=Shell.text(s)
    assert(text=='sbo-online 1\n# GET /v1/me/online version ?\nmap E04\ncamp Xion_10_EnvS_060\n'
        ..'at -4898.648 7474.126 689.19 150.967\nend\n' and skipped==0,text)
end
-- 4096 items at most; a wallet over the count limit is cut to it.
local many={betacrystal=2000000000,inventory={}}
for i=1,4100 do many.inventory[i]={item='I'..i,count=1} end
text,skipped=Shell.text(many)
local n=0
for _ in text:gmatch('\nitem ') do n=n+1 end
assert(n==4096 and skipped==5 and text:find('\nitem BetaCrystal 999999999\n',1,true))
-- The connect's shell: no state, the Online map's arrival as the place, nothing else.
local Map=require('online.entry.map.data')
local bare,none,said=Shell.text(nil,Map.SHELL)
assert(bare=='sbo-online 1\n# GET /v1/me/online version ?\nmap Online_Studio\ncamp SBO_Online_Arrival\n'
    ..'at 58200.15 -13961.312 42.7 0\nend\n' and none==0 and said=='the place asked',bare)
print('online.entry shell_test ok')
