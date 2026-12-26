-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/cards/vote.lua: the lines and back, one vote a player, no vote of a stranger or a waiting player, the
-- lower number at a tie, the first card with no vote, one who left counts no more.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local V=require('online.modes.sp.cards.vote')
local l=V.read('spvote',V.offer_text('sp-1',10,{3,14,50},12))
assert(l.run=='sp-1' and l.id==10 and l.places[1]==3 and l.places[2]==14 and l.places[3]==50 and l.left==12)
l=V.read('spvoted',V.cast_text('sp-1',10,3))
assert(l.run=='sp-1' and l.id==10 and l.n==3)
l=V.read('spchosen',V.chosen_text('sp-1',10,42,12))
assert(l.n==42 and l.id==10 and l.on==12)
for _,bad in ipairs({{'spvote','sp-1 10 3 14 12'},{'spvote','sp-1 10 3 3 14 12'},{'spvote','sp-1 10 3 14 50 2 12'},{'spvote','sp-1 10 3 14 50'},{'spvote',''},
    {'spvoted','sp-1 10 4'},{'spvoted','sp-1 10 0'},{'spvoted','sp-1 10 1 2'},{'spchosen','sp-1 x 4 12'},{'spchosen','10 4 12'},{'spchosen','sp-1 10 4'},{'spchosen','sp-1 10 4 10'}}) do
    assert(V.read(bad[1],bad[2])==nil,bad[1]..' '..bad[2])
end
local may={a=true,b=true,c=true,d=true} -- 'held' waits for the next wave, 'x' is no member.
local function vote() return V.new(function(id) return may[id]==true end) end
local v=vote()
assert(v.winner()==1,'no vote: not the first card')
assert(v.cast('a',3) and not v.cast('a',2) and v.of('a')==3,'a second vote counts')
assert(not v.cast('held',2) and not v.cast('x',2) and not v.cast('b',4))
local t,all=v.counts()
assert(all==1 and t[3]==1 and v.winner()==3)
assert(v.cast('b',2) and v.winner()==2,'a tie is not the lower number')
assert(v.cast('c',3) and v.winner()==3)
may.c=false
t,all=v.counts()
assert(all==2 and t[3]==1 and v.winner()==2,'the vote of one who left counts')
print('online/modes/sp/cards/vote_test ok')
