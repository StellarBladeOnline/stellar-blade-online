-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/notices/card.lua: the sanction card (realm wire 8, SBO-Server's sanction card design) as the native part
-- writes it. It also says what shows of it. The rcard= line holds the realm's last card (online/mmo/card.h: bye kicked,
-- a realm join refused for a ban), the acard= line the sign-in's (online/auth/card.h: POST /v1/login refused for a ban),
-- the okick= line online.saves' kick hold (online/saves/play.h: wait, then shown once the game is paused), the rmute=
-- line the last message of her chat mute (online/mmo/card.h: the relay's mute with its card, or mute_end). watch()
-- picks the card to show at each pass: the realm's while the hold is shown, with its pause; a refused sign-in's once per
-- refusal, with no pause; a realm card the hold did not show (a realm join refused for a ban returns to the title with
-- no card) once at the title, with no pause; a call of the Online flow refused for a ban (online.entry's entry_card)
-- once per refusal, with no pause. texts() writes a card in the player's words. mute_watch() says each new message of
-- her chat mute once. muted() writes the notice of a live mute's card, mute() the one of a chat sanction in
-- GET /v1/notices' sanctions. A reason the server's cleaning left empty reads as the words' no_reason. No text names a
-- staff member: the card has none. Pure: tests/lua/online/notices/card_test.lua checks it.
local Card={}
Card.KINDS={kick=true,ban=true,ban_owner=true}

local function unhex(h)
    if h=='-' then return '' end
    if #h%2==1 or h:find('[^0-9a-f]') then return nil end
    return (h:gsub('..',function(x) return string.char(tonumber(x,16)) end))
end
local function int(s) return s and math.tointeger(tonumber(s)) end

-- The card of a status text's <word>= line: {n=, kind=, appeal=, ['until']= (UTC ms: 0 for a kick, -1 for no end),
-- case=, rule= ('' for none), reason= ('' when the server's cleaning left none)}; {n=0} before the first card; nil when
-- the text has no such line or it does not read (an older DLL, a broken line). kinds: the kinds the line may hold,
-- Card.KINDS unless said.
function Card.read(text,word,kinds)
    local line=('\n'..(text or '')):match('\n'..word..'=([^\r\n]*)')
    if not line then return nil end
    if line=='0' then return {n=0} end
    local n,kind,appeal,stop,case,rule,reason=line:match('^(%d+) (%S+) ([01]) (%-?%d+) (%d+) (%S+) (%S+)$')
    n,stop,case,rule,reason=int(n),int(stop),int(case),rule and unhex(rule),reason and unhex(reason)
    if not (n and n>0 and (kinds or Card.KINDS)[kind] and stop and case and rule and reason) then return nil end
    return {n=n,kind=kind,appeal=appeal=='1',['until']=stop,case=case,rule=rule,reason=reason}
end
-- The rmute= line: {n=0} before the first message; {n=, ended=true} when her mute ended; else the card of kind mute
-- (Card.read's fields, with no appeal). nil when the text has none or it does not read.
function Card.mute_read(text)
    local line=('\n'..(text or '')):match('\nrmute=([^\r\n]*)')
    local n=line and int(line:match('^(%d+) end$'))
    if n then return n>0 and {n=n,ended=true} or nil end
    local c=Card.read(text,'rmute',{mute=true})
    if c and c.n>0 and (c.appeal or c['until']==0) then return nil end
    return c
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
-- The reason line of a card in words w: its reason, or w.no_reason when the server's cleaning left none.
local function reason(w,text) return w.reason:format(text=='' and w.no_reason or Card.shown(text)) end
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
        add(reason(w,c.reason))
        if c.rule~='' then add(w.rule:format(c.rule)) end
    end
    if c.kind~='kick' then add(c['until']==-1 and w.permanent or w.ends:format(Card.date(c['until']))) end
    if c.kind=='ban_owner' and c['until']~=-1 then add(w.owner_wait) end
    if c.kind=='ban' and c.appeal then add(w.appeal) end
    return {title=c.kind=='kick' and w.title_kick or w.title_ban,desc=table.concat(lines,'\n'),
        sign=c.case>0 and c.kind~='ban_owner' and w.signed_case:format(c.case) or w.signed}
end

-- watch() -> step(text, shown, title, pressed, flow): what this pass does, from the status text, the id of the card on
-- screen (nil for none), whether the title shows, the id of the hold's card whose button was pressed (nil for none)
-- and online.entry's entry_card() (the card of the last call of the Online flow refused for a ban, its n= their count
-- in this Lua load; nil for none).
-- {show=card, hold=true|false, id=, dimmed=}: show it (in place of another; dimmed: the hold's dim was made by an
-- earlier Lua load); 'hide': take the shown hold's card away (the hold ended: the return started, sbo off or a fault);
-- nil: nothing. The realm's card shows while the hold is shown, again after a Lua load (the game stays paused), never
-- again once pressed (the native part ends the hold at its next frame). A refused sign-in's card shows once per new
-- count, asked again at each pass until it is on screen; the first pass only remembers the count, so a Lua load shows
-- none again. A realm card the hold did not show does the same at the title, once no hold is under way. The Online
-- flow's card shows once per new count from the first, with no pause. Each waits while the hold's card shows.
function Card.watch()
    local seen,waiting=nil,nil -- The acard= count last read; a sign-in's card not on screen yet.
    local rseen,left=nil,nil -- The rcard= count last read; a realm card the hold did not show, for the title.
    local fseen,flown=0,nil -- The Online flow's count last read; its card not on screen yet.
    return function(text,shown,title,pressed,flow)
        local r,a,h=Card.read(text,'rcard'),Card.read(text,'acard'),Card.hold(text)
        if a then
            if seen and a.n>seen then waiting=a end
            seen=a.n
        end
        if r then
            if rseen and r.n>rseen then left=r end
            rseen=r.n
        end
        if flow and flow.n>fseen then flown,fseen=flow,flow.n end
        if waiting and shown=='signin '..waiting.n then waiting=nil end
        if flown and shown=='entry '..flown.n then flown=nil end
        if left and shown=='realm '..left.n then left=nil end
        if h and h.stage=='shown' and r and r.n>0 then
            left=nil
            local id='kick '..h.n
            if shown~=id and pressed~=id then return {show=r,hold=true,id=id,dimmed=h.dimmed} end
            return nil
        end
        if shown and shown:find('^kick ') then return 'hide' end
        if waiting and not shown then return {show=waiting,hold=false,id='signin '..waiting.n} end
        if flown and not shown then return {show=flown,hold=false,id='entry '..flown.n} end
        if left and not shown and title and not (h and h.stage~='none') then
            return {show=left,hold=false,id='realm '..left.n}
        end
    end
end

-- The head of a mute that ends at stop (Unix s) or never (nil) in words w: what the banner and the chat's feed say.
function Card.mute_head(w,stop) return stop and w.mute_head:format(Card.date(stop*1000)) or w.mute_head_permanent end

-- The notice of a live mute's card c (Card.mute_read's) in words w: {head=, text=, key=}. Its text: the reason, then
-- the rule with SBO staff and the case number. key: its end in Unix s, -1 for none, as mute()'s, so the caller says one
-- mute once whichever way it came.
function Card.muted(w,c)
    local stop=c['until']~=-1 and c['until']//1000 or nil
    local sign=c.case>0 and w.signed_case:format(c.case) or w.signed
    return {head=Card.mute_head(w,stop),text=reason(w,c.reason)..'\n'..(c.rule~='' and w.rule:format(c.rule)..' · ' or '')
        ..sign,key=tostring(stop or -1)}
end

-- The notice of the first chat sanction of a GET /v1/notices answer's sanctions list ({scope, until (Unix s or null),
-- reason}) in words w (the card table), with null the API client's JSON null: {head=, text=, key=} or nil for none.
-- The answer holds no rule and no case: its text is the reason and SBO staff. key: as muted()'s.
function Card.mute(w,list,null)
    if type(list)~='table' then return nil end
    for _,s in ipairs(list) do
        if type(s)=='table' and s.scope=='chat' and type(s.reason)=='string' then
            local stop=s['until']~=null and math.tointeger(s['until']) or nil
            if s['until']==null or stop then
                return {head=Card.mute_head(w,stop),text=reason(w,s.reason)..'\n'..w.signed,key=tostring(stop or -1)}
            end
        end
    end
    return nil
end

-- mute_watch() -> step(text): each new message of her chat mute on the rmute= line, once: the card ({kind='mute',
-- ...}) of a new mute, {ended=true} for its end, nil for none. The first read only remembers the count, so a Lua load
-- says none again (GET /v1/notices tells her after the sign-in).
function Card.mute_watch()
    local seen=nil
    return function(text)
        local m=Card.mute_read(text)
        if not m then return nil end
        local new=seen and m.n>seen
        seen=m.n
        if new then return m end
    end
end
return Card
