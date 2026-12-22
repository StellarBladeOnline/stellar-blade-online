-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/passives/give.lua over fake live rows: a give is asked at once with its number in the row, 0.25 s at
-- least before the next of its kind; 8 % of max HP a second at most with the rest following, 40 % waiting at most, less
-- while an active's row heals; 400 Burst in 10 s, more is lost; shield and Beta as given; a heal past full HP to the
-- shield; dropped while EVE is away; a row that fails is said once. Burst given back whole passes the 400 and counts in
-- them. The 8 % are of what reaches her while her own rows make heals stronger.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local now,eve,healing,stronger,vitals,broken=100,true,0,0,nil,nil
local value,asks,logs={},{},{} -- value: by row the number in its live row; asks: what was asked, with it.
local KIND={[9101306]='heal',[9101307]='shield',[9101308]='burst',[9101309]='beta'}
function StaticFindObject(path)
    assert(path=='/Game/Local/Data/EffectTable.EffectTable')
    return {type=function() return 'UObject' end,IsValid=function() return true end,
        FindRow=function(_,key) value[key]=value[key] or {CalculationValue=1.0} return value[key] end}
end
local NAMES={}
for _,r in ipairs(require('fight.classes.rows.list').ROWS) do NAMES[r[3]]=r[2] end
local Give=require('fight.classes.passives.give')
local function new()
    return Give.new({clock=function() return now end,healing=function() return healing end,
        stronger=function() return stronger end,
        vitals=function() if vitals then return table.unpack(vitals) end end,
        target=function() if eve then return 228,'pc' end end,
        apply=function(pc,guid,row)
            assert(pc=='pc' and guid==228)
            if broken then error(broken,0) end
            asks[#asks+1]=('%s %.4g'):format(KIND[row],value[NAMES[row]].CalculationValue)
        end,log=function(m) logs[#logs+1]=m end})
end
local g=new()
-- What was asked since the last look, after s seconds of passes.
local function got(want,s)
    for _=1,(s or 0)/0.25 do now=now+0.25; g.flush() end
    local text=table.concat(asks,', ')
    asks={}
    assert(text==want,text..', not '..want)
end
g.flush(); got('')
-- at once, each kind with its row
g.heal(3); g.shield(15); g.burst(40); g.beta(20); g.flush()
got('heal 3, shield 15, burst 40, beta 20'); got('',2)
-- a second one of a kind waits 0.25 s, two that wait are one
g.shield(5); g.flush(); got('shield 5'); now=now+0.1; g.shield(5); g.flush(); g.shield(7); g.flush(); got('')
now=now+0.15; g.flush(); got('shield 12'); got('',1)
-- 10 % comes as 8 and 2 more a second later
g.heal(10); g.flush(); got('heal 8'); got('',0.75); got('heal 2',0.25); got('',2)
-- many small ones: 8 % in any second. The two that waited come as one
for _=1,4 do g.heal(4); g.flush(); now=now+0.25 end
got('heal 4, heal 4'); got('heal 8',0.25); got('',2)
-- 40 % wait at most
g.heal(50); g.flush(); got('heal 8'); for _=1,4 do got('heal 8',1) end; got('',2)
-- an active that heals takes its part of the 8 %. More than all of it holds the rest back
healing=3.75; g.heal(8); g.flush(); got('heal 4.25'); got('heal 3.75',1); healing=0; got('',1)
healing=9; g.heal(2); g.flush(); got('',1); healing=0; got('heal 2',0.25); got('',1)
-- 400 Burst in any 10 s. What is over is lost
now=now+10; g.burst(300); g.flush(); got('burst 300'); assert(g.spent()==300)
now=now+1; g.burst(300); g.flush(); got('burst 100'); assert(g.spent()==400)
now=now+1; g.burst(80); g.flush(); got('',7.75)
now=now+0.25; g.burst(80); g.flush(); got('burst 80'); assert(g.spent()==180)
-- whole: the 400 do not cut it, alone or beside what they cut. It counts in them, so nothing more comes for 10 s
now=now+10; g.burst(600,true); g.flush(); got('burst 600'); assert(g.spent()==600)
now=now+1; g.burst(80); g.flush(); got(''); g.burst(80); g.burst(200,true); g.flush(); got('burst 200')
now=now+1; g.burst(80); g.flush(); got('') -- The one before was whole. This one is not.
now=now+10; g.burst(80); g.burst(200,true); g.flush(); got('burst 280')
now=now+1; g.burst(200,true); g.flush(); g.drop(); now=now+0.25; g.burst(80); g.flush(); got('burst 200')
-- her own rows make every heal 25 % stronger: 6.4 % asked are the 8 %
stronger=25; g.heal(8); g.flush(); got('heal 6.4'); got('heal 1.6',1); got('',2)
stronger=40; g.heal(8); g.flush(); got('heal 5.714'); got('heal 2.286',1); got('',2) -- Triage with its steps.
stronger=25; healing=3; g.heal(8); g.flush(); got('heal 3.4'); healing,stronger=0,0; got('heal 4.6',1); got('',2)
-- past full HP to the shield: 950 of 1000 HP and 5 % more is full; 100 HP over are half of a shield of 200
vitals={950,1000,200}; now=now+1; g.heal(5,true); g.flush(); got('heal 5')
now=now+1; g.heal(15,true); g.flush(); got('heal 8, shield 50'); got('heal 7',1)
now=now+1; g.heal(4); g.flush(); got('heal 4')
vitals={1000,1000,0}; now=now+1; g.heal(4,true); g.flush(); got('heal 4') -- She has no shield.
vitals=nil; now=now+1; g.heal(4,true); g.flush(); got('heal 4') -- Not read.
-- EVE away: dropped, not kept for later
now=now+1; eve=false; g.heal(4); g.beta(20); g.flush(); eve=true; got('',1)
-- a row the game does not take: said once
broken='no controller'; g.beta(5); g.flush(); now=now+1; g.beta(5); g.flush(); got('')
assert(#logs==1 and logs[1]:find('no controller',1,true),logs[1]); broken=nil
now=now+1; g.beta(5); g.flush(); got('beta 5')
-- what was not taken counts for no limit
broken='no controller'; now=now+10; g.burst(400); g.flush(); broken=nil; now=now+1; g.burst(400); g.flush()
got('burst 400')
print('classes give_test ok')
