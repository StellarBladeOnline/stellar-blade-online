-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/progress/respec.lua: the price of a respec, the XP spent, the ledger key, whether a tree holds
-- anything to clear and the class line after a respec.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Respec=require('fight.classes.progress.respec')
local Classes=require('fight.classes.classes')

-- 100 + ceil(spent / 256) Beta Seeds.
for spent,price in pairs({[0]=100,[1]=101,[256]=101,[257]=102,[205000]=901}) do
    assert(Respec.price(spent)==price,spent..' '..Respec.price(spent))
end
-- Online: free while the XP spent is under 5,000.
assert(Respec.price(4999,true)==0 and Respec.price(0,true)==0)
assert(Respec.price(5000,true)==120 and Respec.price(4999,false)==120 and Respec.price(4999)==120)
assert(Respec.spent({earned=20110,xp=1200})==18910)
assert(Respec.key('vitalist',0)=='class-respec-vitalist-1')
assert(Respec.key('lancer',4)=='class-respec-lancer-5')
-- Every key passes SP's ledger key rule for the class prefix (economy.lua's step).
for _,c in ipairs(Classes.LIST) do
    local key=Respec.key(c.id,999999)
    assert(#key<=80 and key:match('^class[%w@#%-]+$'),key)
end

local FREE={heal_pulse={0,0,0,0,0,0},vital_strike={0,0,0,0,0,0}}
local p={earned=20110,xp=1200,resets=0,skills={heal_pulse={10,10,4,0,0,0,variant=true},
    second_wind={2,0,0,variant=false}}}
local q=Respec.clear(p,FREE)
assert(q.xp==20110 and q.earned==20110 and q.resets==1)
assert(q.skills.second_wind==nil and q.skills.vital_strike==nil)
for i=1,6 do assert(q.skills.heal_pulse[i]==0) end
assert(#q.skills.heal_pulse==6 and q.skills.heal_pulse.variant==true)
-- A variant is bought once (Schizo, 15 December): a closed skill's bought variant is kept for its reopening.
assert(q.kept.second_wind==true and q.kept.heal_pulse==nil)
assert(Respec.clear({earned=1,xp=0,skills={second_wind={1,0,0}},kept={guard_up=true}},FREE).kept.guard_up==true)
assert(next(Respec.clear({earned=1,xp=0,skills={second_wind={1,0,0}}},FREE).kept)==nil)
-- The input is not changed.
assert(p.xp==1200 and p.resets==0 and p.skills.heal_pulse[1]==10 and p.skills.second_wind[1]==2)
-- A line with no resets counts as 0.
assert(Respec.clear({earned=5,xp=0,skills={}},FREE).resets==1)

-- Whether the tree holds anything a respec clears.
assert(not Respec.any({earned=500,xp=500,skills={}},FREE))
assert(not Respec.any({earned=500,xp=500,skills={heal_pulse={0,0,0,0,0,0,variant=true}}},FREE))
assert(Respec.any({earned=500,xp=400,skills={heal_pulse={1,0,0,0,0,0}}},FREE))
assert(Respec.any({earned=500,xp=500,skills={heal_pulse={1,0,0,0,0,0}}},FREE))
assert(Respec.any({earned=500,xp=500,skills={second_wind={0,0,0}}},FREE))
print('respec_test: ok')
