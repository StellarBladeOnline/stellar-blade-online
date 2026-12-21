-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Its copy of tests/lua/online/session/chat/keys_test.lua, for online/bugreport/ui/keys.lua: the pages, row 5 with
-- Done, the focus moves, shift and accents, and the edits within 2000 characters.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Keys=require('online.bugreport.ui.keys')
for _,p in ipairs({'letters','shift','accents'}) do
    local r=Keys.PAGES[p]; assert(#r==5)
    for i,n in ipairs({10,10,10,10,5}) do assert(#r[i]==n,p..' row '..i) end
    assert(table.concat(r[5],',')=='shift,accents,space,delete,done')
end
assert(table.concat(Keys.PAGES.letters[2])=='qwertyuiop' and table.concat(Keys.PAGES.letters[3])=="asdfghjkl'")
local k=Keys.new()
assert(k.focus()=='1' and select(3,k.at())=='letters')
k.move('right'); assert(k.focus()=='2'); k.move('left'); k.move('left'); assert(k.focus()=='0','left wraps in the row')
k.move('up'); assert(k.focus()=='0','up on the top row stays')
k.move('right'); k.move('down'); assert(k.focus()=='q')
local kind,ch=k.press(); assert(kind=='type' and ch=='q')
k.shift(); assert(select(3,k.at())=='shift' and select(2,k.press())=='Q'); k.shift(); assert(k.focus()=='q')
k.move('right'); k.page(); assert(k.focus()=='ë' and select(3,k.at())=='accents'); k.page(); assert(k.focus()=='w')
assert(k.rows()==Keys.PAGES.letters)
for _=1,2 do k.move('down') end; k.move('left'); k.move('left'); assert(k.focus()=='?')
k.move('down'); assert(k.focus()=='done' and select(2,k.at())==5,'column clamped to the short row')
k.move('down'); assert(k.focus()=='done','down on the last row stays')
assert(k.press()=='done'); k.move('left'); assert(k.press()=='delete')
k.move('left'); kind,ch=k.press(); assert(kind=='type' and ch==' ','space types a space')
k.move('left'); assert(k.press()==nil and select(3,k.at())=='accents'); assert(k.press()==nil and select(3,k.at())=='letters')
k.move('left'); assert(k.press()==nil and select(3,k.at())=='shift')
k.move('up'); assert(select(2,k.at())==1 and select(1,k.at())==4)
-- 2000 characters at most, counted as characters: a two-byte one is one.
local full=('é'):rep(2000)
assert(Keys.type('ab','c')=='abc' and Keys.type(('a'):rep(1999),'é')==('a'):rep(1999)..'é','The 2000th: taken')
assert(Keys.type(full,'a')==full and Keys.type(('a'):rep(2000),'b')==('a'):rep(2000),'Full: refused')
assert(Keys.delete('café')=='caf' and Keys.delete('a😀')=='a' and Keys.delete('')=='' and Keys.delete('é')=='')
assert(Keys.delete(full)==('é'):rep(1999),'delete removes a whole multi-byte character')
io.stdout:write('bugreport_keys_test ok\n')
