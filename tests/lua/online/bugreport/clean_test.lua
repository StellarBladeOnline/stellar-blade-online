-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/bugreport/clean.lua, pure: Clean.text keeps valid UTF-8 with line feeds and tabs only (every C0 control but
-- those two, DEL, a terminal's ANSI escapes, the CR of CR LF, a lone CR, bytes that are not UTF-8, lone surrogates,
-- overlong forms, C1 and the server's refused code points out; other text untouched); the result passes the server's
-- own refusal rule; Clean.user writes <user> for the name in C:\Users\<name>\ in any case, with either slash, with
-- spaces in the name, at the line's end, in Proton's Z:\home\<name>\ or Linux's /home/<name>/ where home starts a path,
-- leaving other paths alone (a folder named Home inside one among them); Clean.chat drops
-- the shared world's chat say and chat channel lines and keeps the rest, the chat mute's line included; Clean.json
-- escapes quotes, backslashes, line feeds and tabs.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Clean=require('online.bugreport.clean')

-- The controls.
assert(Clean.text('a\r\nb\rc\0d\1e\8f\11g\12h\31i\127j\tk\nl')=='a\nbcdefghij\tk\nl')
assert(Clean.text('\27[31mred\27[0m \27[1;32mgreen\27[m \27x')=='red green x') -- A lone ESC goes as a control.
-- Not UTF-8: a stray continuation byte, a cut sequence, an overlong slash, a lone surrogate, past U+10FFFF.
assert(Clean.text('a\x80b\xC3c\xC0\xAFd\xED\xA0\x80e\xF4\x90\x80\x80f')=='abcdef')
-- The refused code points: C1 (U+0085), U+061C, U+200B, U+200F, U+2028, U+202E, U+2060, U+206F, U+FEFF.
assert(Clean.text('a\xC2\x85b\xD8\x9Cc\xE2\x80\x8Bd\xE2\x80\x8Fe\xE2\x80\xA8f\xE2\x80\xAEg\xE2\x81\xA0h\xE2\x81\xAFi'
    ..'\xEF\xBB\xBFj')=='abcdefghij')
-- Their neighbours stay: U+00A0, U+00E9, U+200A, U+2010, U+2027, U+202F, U+205F, U+2070, U+FEFE, an emoji.
local kept='\xC2\xA0\xC3\xA9\xE2\x80\x8A\xE2\x80\x90\xE2\x80\xA7\xE2\x80\xAF\xE2\x81\x9F\xE2\x81\xB0\xEF\xBB\xBE'
    ..'\xF0\x9F\x98\x80 日本語 [SBO] OK: 1/2 "x" C:\\Games'
assert(Clean.text(kept)==kept)
-- The server's rule (SBO-Server api/src/bugs.ts, REFUSED, after its tidy) finds nothing in any cleaned text: every
-- byte value and every two-byte and three-byte lead with each continuation, run through it.
local all={}
for b=0,255 do all[#all+1]=string.char(b) end
for lead=0xC2,0xEF do for c=0x80,0xBF do all[#all+1]=string.char(lead,c)..(lead>=0xE0 and '\x80' or '') end end
local cleaned=Clean.text(table.concat(all,'x'))
assert(utf8.len(cleaned),'not UTF-8')
for _,cp in utf8.codes(cleaned) do
    assert(not (cp<=8 or cp>=11 and cp<=31 or cp>=127 and cp<=159 or cp==0x61C or cp>=0x200B and cp<=0x200F
        or cp>=0x2028 and cp<=0x202E or cp>=0x2060 and cp<=0x206F or cp==0xFEFF or cp>=0xD800 and cp<=0xDFFF),
        ('U+%04X left'):format(cp))
end

-- The Windows user name, any case, either slash, with a space, at the end of a line, twice in a line.
assert(Clean.user('C:\\Users\\Jane Doe\\AppData\\Local\\SB')=='C:\\Users\\<user>\\AppData\\Local\\SB')
assert(Clean.user('open C:\\users\\steamuser\\Documents x')=='open C:\\users\\<user>\\Documents x')
assert(Clean.user('d:/USERS/bob/save and C:\\\\Users\\\\bob\\\\x')=='d:/USERS/<user>/save and C:\\\\Users\\\\<user>\\\\x')
assert(Clean.user('profile C:\\Users\\Ann\nnext line')=='profile C:\\Users\\<user>\nnext line')
assert(Clean.user('Z:\\home\\mother\\Games\nZ:/home/mother/x')=='Z:\\home\\<user>\\Games\nZ:/home/<user>/x')
assert(Clean.user('S:\\steamapps\\common\\StellarBlade users home')=='S:\\steamapps\\common\\StellarBlade users home')
-- Linux's /home/<name>/ at the text's start, after a space, a quote or file://; a folder named Home inside a path
-- keeps the name after it (a game path, a folder of her own).
assert(Clean.user('/home/jane/x "/home/jane/y" file:///home/jane/z')=='/home/<user>/x "/home/<user>/y" file:///home/<user>/z')
assert(Clean.user('/Game/UI/Home/WBP_Home_C D:\\Games\\Home\\SB x_home\\a my.home/b')
    =='/Game/UI/Home/WBP_Home_C D:\\Games\\Home\\SB x_home\\a my.home/b')
assert(Clean.user('Z:\\\\home\\\\jane\\\\x')=='Z:\\\\home\\\\<user>\\\\x','JSON-escaped')

-- Chat lines out, every other line kept, the chat mute's too.
local log='a\n2026-12-20T12:00:00.000Z #4 realm chat say Ann: hello\nb\n#5 realm chat channel Bo: my words\n'
    ..'#6 realm chat mute: until 1766000000\nlast'
assert(Clean.chat(log)=='a\nb\n#6 realm chat mute: until 1766000000\nlast')
assert(Clean.all('x\r\n#1 realm chat say Ann: C:\\Users\\Ann\\a\r\nC:\\Users\\Ann\\b\r\n')=='x\nC:\\Users\\<user>\\b\n')

-- JSON.
assert(Clean.json('a"b\\c\nd\te')=='"a\\"b\\\\c\\nd\\te"')
print('bugreport_clean_test ok')
