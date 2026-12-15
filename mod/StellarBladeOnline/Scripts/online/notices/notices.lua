-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/notices/notices.lua: the SBO staff's announcements on a banner, one at a time. They come from the relay's push
-- (online.mmo's realm_announcements) and from the SBO server through online.entry's API client (its entry_api export,
-- one call at a time): GET /v1/announcements every POLL s while signed in and not seated on the relay, GET /v1/notices
-- once after each sign-in. Each live announcement shows once a Lua load, the lowest id first, for SHOW[level] s counted
-- from when it shows. A lost or rebuilt banner view hides it: it shows again from the start once the view is back. An
-- announcement that ends while shown goes at once. The notices go to online/notices/inbox.lua: block() is the Online
-- page's Notices block, its Read again row asks them again. When the notices asked at a sign-in hold new ones, the
-- banner says how many after the live announcements, as an info one.
local Board=require('online.notices.board')
local Inbox=require('online.notices.inbox')
local Notices={POLL=60,RETRY=60,SHOW={info=8,warn=12,urgent=20},SOUND={info='chat',warn='alert',urgent='alert'},
    ANNOUNCEMENTS='/v1/announcements',NOTICES='/v1/notices'}

-- Its copy of characters/wiring.lua's signed: signed in to SBO when the first auth= line of the status text says ok
-- (online/auth/auth.lua reads the same line).
local function signed(status)
    local line=('\n'..(status or '')):match('\nauth=([^\r\n]*)')
    return line~=nil and (line:match('^local (.*)$') or line):match('^ok ')~=nil
end

-- o: api() online.entry's entry_api ({call, busy, ready, null}) or nil; relay() online.mmo's realm_announcements list or
-- nil; seated() true while the realm is joined; status() the status text or nil; banner() the banner ({up, put, show,
-- hide}) or nil; sound(name); words() the language table; clock() in s; now_ms() the PC's UTC clock in ms; log(line).
function Notices.new(o)
    local self={}
    local board=Board.new({log=o.log})
    local inbox=Inbox.new()
    local was,ever=false,false -- Signed in at the last tick; at any tick of this Lua load.
    local want,want_at=false,0 -- The notices are wanted from want_at on.
    local tell=false -- The notices wanted are a sign-in's: the banner says how many are new.
    local items={} -- The new notices' counts the banner has yet to say, oldest first.
    local read=nil -- The last notices answer: nil before the first, 'ok' or 'failed'.
    local ann_at=0 -- The clock of the next announcements call.
    local failed={} -- route -> the failure line last logged.
    local current=nil -- The item on the banner: {id, level, text, view, at} or a count's {mine, level, k, view, at};
                      -- view nil while hidden.

    local function fail(route,line)
        if failed[route]~=line then failed[route]=line o.log(line) end
    end
    -- One GET; done(status, v) true when the answer is taken. A failure is logged once until that route answers.
    -- api.busy() holds while it waits (one client). A call the entry flow forgets at its close is asked again in
    -- wait s.
    local function call(route,wait,done)
        local ok,why=o.api().call('GET',route,nil,function(status,v)
            if done(status,v) then failed[route]=nil; return end
            fail(route,route..': '..(status==0 and 'no answer' or 'http '..status)..', asked again in '..wait..' s')
        end)
        if not ok then fail(route,route..': not asked: '..tostring(why)) end
    end
    local function hide()
        local b=o.banner()
        if b then b.hide() end
    end
    local function put(b)
        local t=o.words().notices
        if current.mine then
            b.put(t.head,current.k==1 and t.arrived_one or t.arrived:format(current.k),current.level)
        else
            b.put(t.levels[current.level],current.text,current.level)
        end
        b.show(o.clock())
    end

    function self.tick(off)
        if off then
            if current then hide() end
            current=nil
            return
        end
        local clock,now_ms=o.clock(),o.now_ms()
        local now=signed(o.status())
        if now and not was then want,want_at,tell=true,clock,true end -- Each sign-in asks the notices.
        was,ever=now,ever or now
        board.set('relay',o.relay())
        local api=now and o.api()
        if api and api.ready()==true and api.busy()~=true then
            if want and clock>=want_at then
                want_at=clock+Notices.RETRY -- Asked again then unless an answer clears want.
                call(Notices.NOTICES,Notices.RETRY,function(status,v)
                    if status~=200 or type(v)~='table' or type(v.notices)~='table' then read='failed'; return false end
                    local new=inbox.take(v.notices,api.null)
                    if tell and new>0 then items[#items+1]=new end
                    want,read,tell=false,'ok',false
                    return true
                end)
            elseif o.seated()~=true and clock>=ann_at then
                ann_at=clock+Notices.POLL
                call(Notices.ANNOUNCEMENTS,Notices.POLL,function(status,v)
                    if status~=200 or type(v)~='table' or type(v.announcements)~='table' then return false end
                    board.set('http',v.announcements)
                    return true
                end)
            end
        end
        local b=o.banner()
        local view=b and b.up()
        if current and not current.mine and not board.live(current.id,now_ms) then -- Ended while shown: never done.
            if current.view then hide() end
            current=nil
        end
        if current then
            if not view then
                if current.view then hide() end
                current.view=nil
            elseif view~=current.view then
                current.view,current.at=view,clock
                put(b)
            elseif clock-current.at>=Notices.SHOW[current.level] then
                hide()
                if current.mine then table.remove(items,1) else board.done(current.id) end
                current=nil
            end
        end
        if not current and view then
            local r=board.next(now_ms)
            if r then current={id=r.id,level=r.level,text=r.text,view=view,at=clock}
            elseif items[1] then current={mine=true,level='info',k=items[1],view=view,at=clock} end
            if current then
                put(b)
                o.sound(Notices.SOUND[current.level])
            end
        end
    end
    -- The Read again press: the notices asked at the next free tick. true and why, or false and why.
    function self.ask()
        local t=o.words().notices
        if not signed(o.status()) then return false,t.signed_out end
        want,want_at,tell=true,o.clock(),false
        return true,t.asked
    end
    -- The Online page's Notices block in words w (ui/kit/online_page.lua's Page.blocks): nil until a sign-in this Lua
    -- load; then Read again (its value: Not read yet, the failure, None or how many) and the notices.
    function self.block(w)
        if not ever then return nil end
        local t=w.notices
        local n=inbox.counts()
        local rows={{id='refresh',text=t.refresh,
            shown=read==nil and t.unread or read=='failed' and t.failed or n==0 and t.none or tostring(n),
            desc=t.about,press=self.ask}}
        for _,r in ipairs(inbox.rows(w)) do rows[#rows+1]=r end
        return {id='notices',label=t.head,rows=rows}
    end
    -- For sbo notices: {signed, live, done, notices, new}.
    function self.state()
        local live,done=board.counts(o.now_ms())
        local n,new=inbox.counts()
        return {signed=signed(o.status()),live=live,done=done,notices=n,new=new}
    end
    return self
end
return Notices
