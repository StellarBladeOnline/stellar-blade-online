-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/notices/card.lua: the sanction card (realm wire 8, SBO-Server's sanction card design) as the native part
-- writes it, and what shows of it. The rcard= line holds the realm's last card (online/mmo/card.h: bye kicked, a realm
-- join refused for a ban), the acard= line the sign-in's (online/auth/card.h: POST /v1/login refused for a ban), the
-- okick= line online.saves' kick hold (online/saves/play.h: wait, then shown once the game is paused). watch() picks
-- the card to show at each pass: the realm's while the hold is shown, with its pause; a refused sign-in's once per
-- refusal, with no pause; a realm card the hold did not show (a realm join refused for a ban returns to the title with
-- no card) once at the title, with no pause. texts() writes a card in the player's words. mute() writes the notice of a chat sanction
-- (GET /v1/notices' sanctions). No text names a staff member: the card has none. Pure:
-- tests/lua/online/notices/card_test.lua checks it.
local Card={}
Card.KINDS={kick=true,ban=true,ban_owner=true}

local function unhex(h)
    if h=='-' then return '' end
    if #h%2==1 or h:find('[^0-9a-f]') then return nil end
    return (h:gsub('..',function(x) return string.char(tonumber(x,16)) end))
end
local function int(s) return s and math.tointeger(tonumber(s)) end

-- The card of a status text's <word>= line: {n=, kind=, appeal=, ['until']= (UTC ms: 0 for a kick, -1 for no end),
-- case=, rule= ('' for none), reason=}; {n=0} before the first card; nil when the text has no such line or it does not
-- read (an older DLL, a broken line).
function Card.read(text,word)
    local line=('\n'..(text or '')):match('\n'..word..'=([^\r\n]*)')
    if not line then return nil end
    if line=='0' then return {n=0} end
    local n,kind,appeal,stop,case,rule,reason=line:match('^(%d+) (%S+) ([01]) (%-?%d+) (%d+) (%S+) (%x+)$')
    n,stop,case,rule,reason=int(n),int(stop),int(case),rule and unhex(rule),reason and unhex(reason)
    if not (n and n>0 and Card.KINDS[kind] and stop and case and rule and reason and reason~='') then return nil end
    return {n=n,kind=kind,appeal=appeal=='1',['until']=stop,case=case,rule=rule,reason=reason}
end
-- The okick= line: {stage= ('none', 'wait' or 'shown'), n= (the last kick asked), dimmed= (its dim's FGuid came
-- already)}, nil when the text has none.
function Card.hold(text)
    local stage,n,dim=('\n'..(text or '')):match('\nokick=(%a+) (%d+) ?([01]?)')
    if not stage then return nil end
    return {stage=stage,n=int(n) or 0,dimmed=dim=='1'}
end

-- A text for SB's rich text blocks: no < or >, which would open a tag (the bytes the server sent stay as they are).
function Card.shown(text) return (text:gsub('[<>]','')) end
-- An end in UTC ms as her local date and time.
function Card.date(ms) return os.date('%Y-%m-%d %H:%M',ms//1000) end

-- The card c in words w (ui/text's card table): {title=, desc= (its lines), sign=}. A kick shows its reason and rule; a
-- ban its reason, rule, end and the appeal line when it has one; a ban of the license owner the owner's lines and its
-- end, never the owner's reason, rule or case.
function Card.texts(w,c)
    local lines={}
    local function add(s) lines[#lines+1]=s end
    if c.kind=='ban_owner' then add(w.owner_body)
    else
        add(w.reason:format(Card.shown(c.reason)))
        if c.rule~='' then add(w.rule:format(c.rule)) end
    end
    if c.kind~='kick' then add(c['until']==-1 and w.permanent or w.ends:format(Card.date(c['until']))) end
    if c.kind=='ban_owner' and c['until']~=-1 then add(w.owner_wait) end
    if c.kind=='ban' and c.appeal then add(w.appeal) end
    return {title=c.kind=='kick' and w.title_kick or w.title_ban,desc=table.concat(lines,'\n'),
        sign=c.case>0 and c.kind~='ban_owner' and w.signed_case:format(c.case) or w.signed}
end

-- watch() -> step(text, shown, title, pressed): what this pass does, from the status text, the id of the card on
-- screen (nil for none), whether the title shows and the id of the hold's card whose button was pressed (nil for none).
-- {show=card, hold=true|false, id=, dimmed=}: show it (in place of another; dimmed: the hold's dim was made by an
-- earlier Lua load); 'hide': take the shown hold's card away (the hold ended: the return started, sbo off or a fault);
-- nil: nothing. The realm's card shows while the hold is shown, again after a Lua load (the game stays paused), never
-- again once pressed (the native part ends the hold at its next frame). A refused sign-in's card shows once per new
-- count, asked again at each pass until it is on screen; the first pass only remembers the count, so a Lua load shows
-- none again. A realm card the hold did not show does the same at the title, once no hold is under way. Both wait while
-- the hold's card shows.
function Card.watch()
    local seen,waiting=nil,nil -- The acard= count last read; a sign-in's card not on screen yet.
    local rseen,left=nil,nil -- The rcard= count last read; a realm card the hold did not show, for the title.
    return function(text,shown,title,pressed)
        local r,a,h=Card.read(text,'rcard'),Card.read(text,'acard'),Card.hold(text)
        if a then
            if seen and a.n>seen then waiting=a end
            seen=a.n
        end
        if r then
            if rseen and r.n>rseen then left=r end
            rseen=r.n
        end
        if waiting and shown=='signin '..waiting.n then waiting=nil end
        if left and shown=='realm '..left.n then left=nil end
        if h and h.stage=='shown' and r and r.n>0 then
            left=nil
            local id='kick '..h.n
            if shown~=id and pressed~=id then return {show=r,hold=true,id=id,dimmed=h.dimmed} end
            return nil
        end
        if shown and shown:find('^kick ') then return 'hide' end
        if waiting and not shown then return {show=waiting,hold=false,id='signin '..waiting.n} end
        if left and not shown and title and not (h and h.stage~='none') then
            return {show=left,hold=false,id='realm '..left.n}
        end
    end
end

-- The notice of the first chat sanction of a GET /v1/notices answer's sanctions list ({scope, until (Unix s or null),
-- reason}) in words w (the card table), with null the API client's JSON null: {head=, text=, key=} or nil for none.
-- key: the same sanction gives the same key, so the caller says it once.
function Card.mute(w,list,null)
    if type(list)~='table' then return nil end
    for _,s in ipairs(list) do
        if type(s)=='table' and s.scope=='chat' and type(s.reason)=='string' then
            local stop=s['until']~=null and math.tointeger(s['until']) or nil
            if s['until']==null or stop then
                local body=stop and w.mute_body:format(Card.date(stop*1000)) or w.mute_body_permanent
                return {head=w.mute_title,text=body..' '..w.reason:format(Card.shown(s.reason)),
                    key=tostring(stop or -1)..' '..s.reason}
            end
        end
    end
    return nil
end
return Card
