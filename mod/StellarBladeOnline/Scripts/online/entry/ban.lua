-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The play ban as the Online flow knows it (online/entry/flow.lua): a card with the fields of SBO-Server's sanction
-- card, {kind= ('ban' or 'ban_owner'), appeal=, until= (UTC ms, -1 for no end, nil when no end is known), case= (0 for
-- none), rule= ('' for none), reason= ('' when the server's cleaning left none)}. It comes from a 403 banned answer of
-- an SBO server call (answer()), from the status text's auth= and acard= lines once the sign-in was refused for a ban
-- (signin()) or from its rcard= line (read(): a realm card). lines() writes the Online flow's banned pane. Pure:
-- tests/lua/online/entry/ban_test.lua checks it.
local Ban={}
local KINDS={kick=true,ban=true,ban_owner=true}

-- online.entry's copy of online/notices/card.lua's Card.read (December 2026): a fix there does not reach it.
-- The card of a status text's <word>= line (online/auth/card.h and online/mmo/card.h write it): {n=, kind=, appeal=,
-- ['until']= (0 for a kick), case=, rule=, reason=}; {n=0} before the first card; nil when the text has no such line or
-- it does not read.
local function unhex(h)
    if h=='-' then return '' end
    if #h%2==1 or h:find('[^0-9a-f]') then return nil end
    return (h:gsub('..',function(x) return string.char(tonumber(x,16)) end))
end
local function int(s) return s and math.tointeger(tonumber(s)) end
function Ban.read(text,word)
    local line=('\n'..(text or '')):match('\n'..word..'=([^\r\n]*)')
    if not line then return nil end
    if line=='0' then return {n=0} end
    local n,kind,appeal,stop,case,rule,reason=line:match('^(%d+) (%S+) ([01]) (%-?%d+) (%d+) (%S+) (%S+)$')
    n,stop,case,rule,reason=int(n),int(stop),int(case),rule and unhex(rule),reason and unhex(reason)
    if not (n and n>0 and KINDS[kind] and stop and case and rule and reason) then return nil end
    return {n=n,kind=kind,appeal=appeal=='1',['until']=stop,case=case,rule=rule,reason=reason}
end

-- The card of a 403 banned answer's body v, and true when it is the server's own card (every field as the sanction
-- card design says). A body with no such card (an older server) gives a ban of its reason alone, with no end, and
-- false; a broken card of kind ban_owner a license borrower's ban with no reason (never the server's English one).
function Ban.answer(v)
    local c=type(v)=='table' and v.card
    if type(c)=='table' and (c.kind=='ban' or c.kind=='ban_owner') then
        local stop,case=math.tointeger(c['until']),math.tointeger(c.case)
        if type(c.reason)=='string' and #c.reason<=200 and type(c.rule)=='string' and #c.rule<=16
            and c.rule:match('^[%w%.%(%)%-]*$') and stop and (stop==-1 or stop>=1) and case and case>=0
            and type(c.appeal)=='boolean' then
            return {kind=c.kind,appeal=c.appeal,['until']=stop,case=case,rule=c.rule,reason=c.reason},true
        end
        if c.kind=='ban_owner' then return {kind='ban_owner',appeal=false,case=0,rule='',reason=''},false end
    end
    local reason=type(v)=='table' and type(v.reason)=='string' and v.reason or ''
    return {kind='ban',appeal=false,case=0,rule='',reason=reason},false
end

-- The sign-in's ban in a status text: nil unless its auth= line says banned (the sign-in refused for a ban, so the
-- native part holds no token). Then the acard= line's card, or a ban of the auth= line's reason alone (a server older
-- than the card).
function Ban.signin(text)
    local line=('\n'..(text or '')):match('\nauth=([^\r\n]*)')
    local reason=line and (line:match('^local (.*)$') or line):match('^banned %d+ %d+ %d+ ?(.*)$')
    if not reason then return nil end
    local c=Ban.read(text,'acard')
    if c and c.n>0 and c.kind~='kick' then return c end
    return {kind='ban',appeal=false,case=0,rule='',reason=reason}
end

-- The banned pane's text for card c in words w (ui/text's language table): the reason (no_reason when the cleaning
-- left none), the rule, the end in her local date and time or Permanent, SBO staff with the case, the appeal line when
-- the card offers one, then that solo play stays open. A ban of the license owner shows the owner's lines, never its
-- reason, rule or case. < and > dropped, as the sanction card drops them. No line names a staff member.
function Ban.lines(w,c)
    local k,lines=w.card,{}
    local function add(s) lines[#lines+1]=s end
    local stop=c['until']
    if c.kind=='ban_owner' then add(k.owner_body)
    else
        add(k.reason:format(c.reason=='' and k.no_reason or (c.reason:gsub('[<>]',''))))
        if c.rule~='' then add(k.rule:format(c.rule)) end
    end
    if stop then add(stop==-1 and k.permanent or k.ends:format(os.date('%Y-%m-%d %H:%M',stop//1000))) end
    if c.kind=='ban_owner' and stop and stop~=-1 then add(k.owner_wait) end
    add(c.case>0 and c.kind~='ban_owner' and k.signed_case:format(c.case) or k.signed)
    if c.kind=='ban' and c.appeal then add(k.appeal) end
    add(w.entry.solo_open)
    return table.concat(lines,'\n')
end
return Ban
