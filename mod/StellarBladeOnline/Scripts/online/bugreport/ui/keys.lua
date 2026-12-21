-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Its copy of online/session/chat/keys.lua (the chat's pad keyboard model), for the bug report form's description:
-- row 5 ends with Done (no Send, no Replies) and a text keeps 2000 characters. Pages, focus and the text edits; no
-- game calls. The Online page draws rows() and at().
local MAX=2000 -- Characters a description keeps (online/bugreport/report.lua's WORDS).
local function split(s) local t={} for _,c in utf8.codes(s) do t[#t+1]=utf8.char(c) end return t end
local TAIL={'shift','accents','space','delete','done'}
local function page(a,b,c,d) return {split(a),split(b),split(c),split(d),TAIL} end
local Keys={PAGES={
    letters=page('1234567890','qwertyuiop',"asdfghjkl'",'zxcvbnm,.?'),
    shift=page('!@#$%^&*()','QWERTYUIOP','ASDFGHJKL"','ZXCVBNM;:-'),
    accents=page('àâäáãåæçéè','êëíìîïñóòô','öõøœßúùûüý','ÀÉÈÇÔÜÖÄ¡¿'),
}}
function Keys.type(text,ch) return (utf8.len(text) or #text)+utf8.len(ch)>MAX and text or text..ch end
function Keys.delete(text) return text:sub(1,(utf8.offset(text,-1) or 1)-1) end
function Keys.new()
    local k,pg,row,col={},'letters',1,1
    local function toggle(to) pg=pg==to and 'letters' or to end
    function k.rows() return Keys.PAGES[pg] end
    function k.at() return row,col,pg end
    function k.focus() return Keys.PAGES[pg][row][col] end
    function k.shift() toggle('shift') end
    function k.page() toggle('accents') end
    function k.move(dir)
        local rows=Keys.PAGES[pg]
        if dir=='left' or dir=='right' then
            local n=#rows[row]; col=(col-1+(dir=='right' and 1 or -1))%n+1
        else
            row=math.max(1,math.min(#rows,row+(dir=='down' and 1 or -1))); col=math.min(col,#rows[row])
        end
    end
    function k.press()
        local key=k.focus()
        if key=='shift' then k.shift() elseif key=='accents' then k.page()
        elseif key=='delete' or key=='done' then return key
        else return 'type',key=='space' and ' ' or key end
    end
    return k
end
Keys.TAIL=TAIL -- Row 5 on every page.
return Keys
