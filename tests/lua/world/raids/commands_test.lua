-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- world/raids/commands.lua: sbo raid [status|list|go <tier>|leave|spot|zones|grades|try <boss> <tier>|try off] over a fake
-- flow, a fake sp_raid and a fake EVE. Raid names and places are made up.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Commands=require('world.raids.commands')

local T=1800000000
local f={goes={},leaves=0,me={at={X=1234.4,Y=-50.6,Z=7},map='/game/wastelanda'}}
local c=Commands.new({
    status=function() return 'raid=idle why=none' end,
    list=function()
        if f.nolist then return nil,f.nolist end
        return {{tier=1,open=true,name='Made-up one'},{tier=2,open=false,name='Made-up two'},
            {tier=4,open=true,name='Made-up four'}}
    end,
    keys=function() return {{kind='pay',key='raid4@'..os.date('%Y-%m-%d',T)..'#'..T,amount=20,state='done'}} end,
    go=function(tier) f.goes[#f.goes+1]=tier; return true,'warping' end,
    leave=function() f.leaves=f.leaves+1; return true,'left' end,
    try=function(b,t) f.tries=(f.tries or 0)+1; return true,'try '..b..' '..tostring(t) end,
    gap=function(word) f.gap=word; return true,'gap '..word end,
    zones=function() return 'zone W3 WasteLandA max 1 fixed kills 0: no spot yet' end,
    grades=function() return 'grade points: 12 (3 kills paid, 0 spends)' end,
    me=function() return f.me end,
    unix=function() return T+65 end,
    spots={{tier=1,world='WasteLandA'},{tier=2,world='WasteLandA'},{tier=4,world='WasteLandB'}},
})
local USE='Use: sbo raid [status|list|go <tier>|leave|spot|zones|grades|try <boss> <tier>|try off|gap <0|1|2|auto>]'
local LIST='tier 1 Made-up one WasteLandA: arena\ntier 2 Made-up two WasteLandA: locked\n'
    ..'tier 4 Made-up four WasteLandB: back in 58:55'

local ok,m=c.raid('list'); assert(ok and m==LIST,m)
ok,m=c.raid(); assert(ok and m=='raid=idle why=none\n'..LIST,m)
ok,m=c.raid('status'); assert(ok and m=='raid=idle why=none\n'..LIST,m)
f.nolist='Survival Protocol is not installed'
ok,m=c.raid('list'); assert(not ok and m==f.nolist)
ok,m=c.raid('status'); assert(ok and m=='raid=idle why=none\nSurvival Protocol is not installed',m)
f.nolist=nil

ok,m=c.raid('go','2'); assert(ok and m=='warping' and f.goes[1]==2)
for _,bad in ipairs({{'go'},{'go','x'},{'go','1.5'},{'leave','now'},{'list','x'},{'nope'},{'go','1','2'}}) do
    ok,m=c.raid(bad[1],bad[2],bad[3]); assert(not ok and m==USE,table.concat(bad,' '))
end
assert(#f.goes==1)
ok,m=c.raid('leave'); assert(ok and m=='left' and f.leaves==1)

ok,m=c.raid('spot'); assert(ok and m=='raid spot: /game/wastelanda at=1234 -51 7',m)
f.me=nil
ok,m=c.raid('spot'); assert(not ok and m=='EVE is not read yet: try again in a moment',m)
-- zones: the zones' status
ok,m=c.raid('zones'); assert(ok and m=='zone W3 WasteLandA max 1 fixed kills 0: no spot yet',m)
ok,m=c.raid('try','mann','6'); assert(ok and m=='try mann 6' and f.tries==1,m)
ok,m=c.raid('try'); assert(not ok and m==USE)
ok,m=c.raid('zones','x'); assert(not ok and m==USE,m)
-- grades: the wallet's line
ok,m=c.raid('grades'); assert(ok and m=='grade points: 12 (3 kills paid, 0 spends)',m)
ok,m=c.raid('grades','x'); assert(not ok and m==USE,m)
-- gap: one of its four words, nothing after it
for _,word in ipairs({'0','1','2','auto'}) do
    ok,m=c.raid('gap',word); assert(ok and m=='gap '..word and f.gap==word,m)
end
for _,bad in ipairs({{},{'3'},{'x'},{'1','2'}}) do
    f.gap=nil; ok,m=c.raid('gap',bad[1],bad[2]); assert(not ok and m==USE and f.gap==nil,tostring(bad[1]))
end

print('raids_commands_test ok')
