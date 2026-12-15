-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/notices/inbox.lua: the player's notices from the SBO server (GET /v1/notices, SBO-Server docs/api.md) as the
-- rows of the Online page's Notices block, the newest first, at most ROWS. A notice the server answered with read_at
-- null is new: the server sets read_at on that first answer, so the id stays new for the rest of this Lua load. Each
-- row shows the kind's name, New or the day it was written, the notice in the player's words and that day. A sanction
-- that offers an appeal gets its Appeal row under it (POST /v1/appeals, online/notices/notices.lua).
local Inbox={ROWS=20}

local function int(v) return type(v)=='number' and math.tointeger(v) or nil end
local function day(s) return os.date('!%Y-%m-%d',s) end

-- A notice as kept, or nil: id and at integers, kind 1 to 32 bytes of a-z and _, read_at an integer or null, body a
-- table or null (kept as an empty table). sanction_id is kept when it is an integer.
local function valid(r,null)
    if type(r)~='table' then return nil end
    local id,at,kind=int(r.id),int(r.at),r.kind
    if not id or not at or type(kind)~='string' or #kind>32 or not kind:match('^[a-z_]+$') then return nil end
    if r.read_at~=null and not int(r.read_at) then return nil end
    if r.body~=null and type(r.body)~='table' then return nil end
    return {id=id,kind=kind,at=at,unread=r.read_at==null,body=r.body~=null and r.body or {},
        sanction=int(r.sanction_id)}
end

-- Whether the sanction notice n offers an appeal from the game: its body has the appeal text and its sanction keeps
-- the sign-in or gives it back. A play sanction refuses the sign-in (login answers 403 banned) while it lasts. One with
-- an end is appealed once it ends (its appeal text says so). One with no end never gives the sign-in back.
function Inbox.appealable(n)
    return n.kind=='sanction' and n.sanction~=nil and n.sanction>=1 and type(n.body.appeal)=='string'
        and (n.body.scope~='play' or int(n.body.ends)~=nil)
end

-- The notice n in words w. A missing field reads w.notices.none; a kind or answer this SBO does not know reads newer.
local function detail(w,n)
    local t,b=w.notices,n.body
    local function s(v) return type(v)=='string' and v or t.none end
    local function on(v) return int(v) and day(v) or t.none end
    local function scope(v) return type(v)=='string' and (t.scopes[v] or v) or t.none end
    local k=n.kind
    if k=='sanction' then
        return t.sanction:format(scope(b.scope),on(b.starts),int(b.ends) and day(b.ends) or t.no_end,s(b.reason))
    elseif k=='lift' then return t.lift:format(scope(b.scope),s(b.reason))
    elseif k=='appeal_answer' and (b.answer=='keep' or b.answer=='lift') then
        return (b.answer=='keep' and t.appeal_kept or t.appeal_lifted):format(s(b.reason))
    elseif k=='report_outcome' and b.outcome=='action_taken' then return t.report_acted
    elseif k=='report_outcome' and b.outcome=='no_action' then return t.report_closed
    elseif k=='name_reset' then return t.name_reset:format(s(b.reason))
    elseif k=='removal' then return t.removal
    elseif k=='message' then return s(b.text)
    elseif k=='character_rename' then return t.character_rename:format(s(b.old),s(b.new),s(b.reason))
    end
    return t.newer
end

function Inbox.new()
    local self={}
    local list={} -- The last answer's valid notices, the newest first.
    local fresh={} -- id -> true: answered with read_at null this Lua load.

    -- A 200's notices list (null: the API client's JSON null): it replaces the one kept. Returns how many of them have
    -- read_at null. Invalid notices are left out.
    function self.take(notices,null)
        list={}
        local unread=0
        for _,r in ipairs(notices) do
            local n=valid(r,null)
            if n then
                list[#list+1]=n
                if n.unread then unread,fresh[n.id]=unread+1,true end
            end
        end
        table.sort(list,function(a,b) if a.at~=b.at then return a.at>b.at end return a.id>b.id end)
        return unread
    end
    -- The block rows in words w (ui/kit/online_page.lua's Page.blocks), the newest first, at most ROWS notices. A
    -- notice's row has no press. appeal(n), when given, makes the row under each notice that offers an appeal
    -- ({id, sanction}: the notice's number, its sanction's).
    function self.rows(w,appeal)
        local out={}
        for i=1,math.min(#list,Inbox.ROWS) do
            local n=list[i]
            out[#out+1]={id=tostring(n.id),text=w.notices.kinds[n.kind] or w.notices.kinds.other,
                shown=fresh[n.id] and w.notices.new or day(n.at),desc=detail(w,n)..' '..w.notices.at:format(day(n.at))}
            if appeal and Inbox.appealable(n) then out[#out+1]=appeal({id=n.id,sanction=n.sanction}) end
        end
        return out
    end
    -- How many notices the last answer held, how many of them are new.
    function self.counts()
        local new=0
        for _,n in ipairs(list) do if fresh[n.id] then new=new+1 end end
        return #list,new
    end
    return self
end
return Inbox
