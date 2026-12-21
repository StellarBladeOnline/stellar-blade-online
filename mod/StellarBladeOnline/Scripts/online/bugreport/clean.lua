-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- What a log or her words become before a bug report shows them to her and sends them (SBO-Server docs/api.md, "POST
-- /v1/bug-reports"): UTF-8 text whose only controls are the line feed and the tab, no Windows user name in a path and
-- no line of another player's chat. Pure: tests/lua/online/bugreport/clean_test.lua checks it.
local Clean={}

-- Each byte that is not UTF-8 dropped. utf8.len refuses a lone surrogate, an overlong form and a code point past
-- U+10FFFF too.
local function utf8_only(s)
    local out,at={},1
    while at<=#s do
        local n,bad=utf8.len(s,at)
        if n then out[#out+1]=s:sub(at); break end
        out[#out+1]=s:sub(at,bad-1)
        at=bad+1
    end
    return table.concat(out)
end
-- The code points the server refuses besides the C0 controls and DEL: C1 (U+0080-009F), U+061C, U+200B-200F,
-- U+2028-202E, U+2060-206F and U+FEFF, as their UTF-8 bytes.
local REFUSED={'\xC2[\x80-\x9F]','\xD8\x9C','\xE2\x80[\x8B-\x8F\xA8-\xAE]','\xE2\x81[\xA0-\xAF]','\xEF\xBB\xBF'}

-- s as the server takes it: bytes that are not UTF-8, a terminal's ANSI escapes (ESC [ ... a final byte from @ to ~),
-- every C0 control but tab and line feed (the CR of a CR LF among them), DEL and the refused code points removed.
function Clean.text(s)
    s=utf8_only(s):gsub('\27%[[\48-\63]*[\32-\47]*[\64-\126]',''):gsub('[\0-\8\11-\31\127]','')
    for _,p in ipairs(REFUSED) do s=s:gsub(p,'') end
    return s
end

-- The name in C:\Users\<name>\ (any drive, either slash, any case: Proton's C:\users\steamuser) and in Proton's
-- Z:\home\<name>\ or Linux's /home/<name>/ (her Linux name) written <user>, up to the next slash or the line's end.
-- A home folder counts only where it starts a path: after the text's start or a character no folder name ends with
-- (a drive's colon, a slash, a space, a quote), never after a letter, a digit, _, . or - (a game path's
-- /Game/UI/Home/WBP_x keeps its name).
function Clean.user(s)
    s=s:gsub('([\\/][Uu][Ss][Ee][Rr][Ss][\\/]+)[^\\/\n]+','%1<user>')
    return (('\n'..s):gsub('([^%w_%.%-][\\/][Hh][Oo][Mm][Ee][\\/]+)[^\\/\n]+','%1<user>'):sub(2))
end

-- Each line that holds another player's chat text removed: the shared world's "realm chat say <who>: <text>" and
-- "realm chat channel <who>: <text>" events (online/mmo/session.h), which sbo-link.log keeps and sbo-report.txt's last
-- events repeat. shortcut: these two words only; a new chat event of the native part needs its words added here.
function Clean.chat(s)
    return (s:gsub('[^\n]*\n?',function(line)
        if line:find('realm chat say ',1,true) or line:find('realm chat channel ',1,true) then return '' end
    end))
end

-- A text through the three rules above, in the order they need: the controls first (a CR LF is one line end then).
function Clean.all(s) return Clean.user(Clean.chat(Clean.text(s))) end

-- s as a JSON string. Clean.text leaves no control but the line feed and the tab.
local ESCAPE={['"']='\\"',['\\']='\\\\',['\n']='\\n',['\t']='\\t'}
function Clean.json(s) return '"'..s:gsub('["\\\n\t]',ESCAPE)..'"' end

return Clean
