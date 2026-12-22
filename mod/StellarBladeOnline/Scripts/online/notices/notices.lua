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
-- banner says how many after the live announcements, as an info one. The Appeal row under a sanction that keeps the
-- sign-in or gives it back (online/notices/inbox.lua) sends POST /v1/appeals on a second Select within CONFIRM s,
-- before any other call of the next free tick; its pane then says the SBO server's answer (sent, already appealed, too
-- late or failed: Select tries again). The sanction card (online/notices/card.lua): at each tick its watch picks the
-- card to show on the card's view (online/notices/ui/card.lua), which it hides once online.saves' hold ends. Her chat
-- mute: the relay's card of it (the rmute= line, realm wire 8) shows at once on the banner as a warning, in front of
-- what waits, with the chat's feed saying until when; its end shows as an info with the feed saying the chat is open
-- again (only after a mute was said). A chat sanction in the notices' answer (its sanctions list) gets the same banner
-- once a Lua load after the sign-in: the fallback while she was not seated. One mute is said once either way.
local Board=require('online.notices.board')
local Card=require('online.notices.card')
local Inbox=require('online.notices.inbox')
local Notices={POLL=60,RETRY=60,SHOW={info=8,warn=12,urgent=20},SOUND={info='chat',warn='alert',urgent='alert'},
    ANNOUNCEMENTS='/v1/announcements',NOTICES='/v1/notices',APPEALS='/v1/appeals',CONFIRM=3,
    -- shortcut: one fixed text, the player adds no words of her own. A text box for them needs a screen of its own (a
    -- mock she approves) and the typing gate of main/keys.lua, a shared piece. Upgrade when she asks for it.
    APPEAL_TEXT='I ask SBO staff to review this sanction. Sent from the Notices page in game.'}
-- An appeal's state -> the key of its words in the pane (w.notices).
local APPEAL_WORDS={wait='appeal_sending',sending='appeal_sending',sent='appeal_sent',twice='appeal_twice',
    late='appeal_late',failed='appeal_failed'}

-- Its copy of characters/wiring.lua's signed: signed in to SBO when the first auth= line of the status text says ok
-- (online/auth/auth.lua reads the same line).
local function signed(status)
    local line=('\n'..(status or '')):match('\nauth=([^\r\n]*)')
    return line~=nil and (line:match('^local (.*)$') or line):match('^ok ')~=nil
end

-- o: api() online.entry's entry_api ({call, busy, ready, null}) or nil; relay() online.mmo's realm_announcements list or
-- nil; seated() true while the realm is joined; status() the status text or nil; banner() the banner ({up, put, show,
-- hide}) or nil; card() the card's view ({shown, pressed, show, hide, slow, stop}) or nil; flow_card() online.entry's
-- entry_card() (the card of the last call of the Online flow refused for a ban) or nil; title() true while the title
-- shows; sound(name); tell(build) a line into the chat's feed (main/base.lua's M.tell: build(words) gives it);
-- words() the language table; clock() in s; now_ms() the PC's UTC clock in ms; log(line).
function Notices.new(o)
    local self={}
    local board=Board.new({log=o.log})
    local inbox=Inbox.new()
    local was,ever=false,false -- Signed in at the last tick; at any tick of this Lua load.
    local want,want_at=false,0 -- The notices are wanted from want_at on.
    local tell=false -- The notices wanted are a sign-in's: the banner says how many are new.
    local items={} -- The new notices' counts the banner has yet to say, oldest first.
    -- The mute notices the banner has yet to say ({head, text, live}: live for the relay's, which go first); the key of
    -- the last mute said; whether a mute was said with no end since.
    local notes,muted,said={},nil,false
    local mutes=Card.mute_watch()
    local watch=Card.watch()
    local read=nil -- The last notices answer: nil before the first, 'ok' or 'failed'.
    local ann_at=0 -- The clock of the next announcements call.
    local failed={} -- route -> the failure line last logged.
    local current=nil -- The item on the banner: {id, level, text, view, at}, a count's {mine, level, k, view, at} or a
                      -- mute's {note, level, view, at}; view nil while hidden.
    local appeals={} -- sanction id -> 'wait' (sent at the next free tick), 'sending', 'sent', 'twice', 'late', 'failed'.
    local asked=nil -- {id, at}: the first Select of an Appeal row (its sanction id, the clock).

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
    -- The waiting appeal of the lowest sanction id, posted. Its answer is its new state, logged.
    local function appeal(api)
        local sid=nil
        for id,st in pairs(appeals) do if st=='wait' and (not sid or id<sid) then sid=id end end
        if not sid then return false end
        appeals[sid]='sending'
        local ok,why=api.call('POST',Notices.APPEALS,{sanction_id=sid,text=Notices.APPEAL_TEXT},function(status,v)
            local e=type(v)=='table' and v.error or nil
            appeals[sid]=status==200 and type(v)=='table' and math.type(v.appeal)=='integer' and 'sent'
                or status==409 and e=='already_appealed' and 'twice' or status==403 and e=='too_late' and 'late'
                or 'failed'
            o.log(Notices.APPEALS..' for sanction '..sid..': '..(status==0 and 'no answer' or 'http '..status)
                ..(type(e)=='string' and ' '..e or '')..': '..appeals[sid])
        end)
        if not ok then
            appeals[sid]='failed'
            o.log(Notices.APPEALS..' for sanction '..sid..': not asked: '..tostring(why))
        end
        return true
    end
    local function hide()
        local b=o.banner()
        if b then b.hide() end
    end
    local function put(b)
        local t=o.words().notices
        if current.mine then
            b.put(t.head,current.k==1 and t.arrived_one or t.arrived:format(current.k),current.level)
        elseif current.note then
            b.put(current.note.head,current.note.text,current.level)
        else
            b.put(t.levels[current.level],current.text,current.level)
        end
        b.show(o.clock())
    end

    -- A new message of her chat mute from the relay: its notice at once, in front of what waits, with a line in the
    -- chat's feed. An announcement or a count cut short shows again from the start later. An end says so only after a
    -- mute was said.
    local function mute()
        local m=mutes(o.status())
        if not m then return end
        local t=o.words().card
        local note
        if m.ended then
            if not said then return end
            note,muted,said={head=t.chat_open,text='',level='info',live=true},nil,false
            o.tell(function(w) return w.card.chat_open end)
        else
            note=Card.muted(t,m)
            if note.key==muted then return end
            note.level,note.live,muted,said='warn',true,note.key,true
            local stop=m['until']~=-1 and m['until']//1000 or nil
            o.tell(function(w) return Card.mute_head(w.card,stop) end)
        end
        notes={note} -- Every mute notice that waits is older than this one.
        if current then
            if current.view then hide() end
            current=nil
        end
    end
    -- The sanction card at this tick: shown, made again or hidden as Card.watch says.
    local function card()
        local v=o.card and o.card()
        if not v then return end
        local act=watch(o.status(),v.shown(),o.title()==true,v.pressed(),o.flow_card and o.flow_card())
        if act=='hide' then v.hide('close')
        elseif act then v.show(act.show,act.hold,act.id,act.dimmed) end
        v.slow()
    end
    function self.tick(off)
        if off then
            if current then hide() end
            current=nil
            local v=o.card and o.card()
            if v then v.stop() end
            return
        end
        card()
        mute()
        local clock,now_ms=o.clock(),o.now_ms()
        local now=signed(o.status())
        if now and not was then want,want_at,tell=true,clock,true end -- Each sign-in asks the notices.
        was,ever=now,ever or now
        board.set('relay',o.relay())
        local api=now and o.api()
        if api and api.ready()==true and api.busy()~=true and not appeal(api) then
            if want and clock>=want_at then
                want_at=clock+Notices.RETRY -- Asked again then unless an answer clears want.
                call(Notices.NOTICES,Notices.RETRY,function(status,v)
                    if status~=200 or type(v)~='table' or type(v.notices)~='table' then read='failed'; return false end
                    local new=inbox.take(v.notices,api.null)
                    if tell and new>0 then items[#items+1]=new end
                    local m=Card.mute(o.words().card,v.sanctions,api.null)
                    if m and m.key~=muted then muted,said,notes[#notes+1]=m.key,true,m end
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
        -- An announcement that ended while shown: never done.
        if current and not current.mine and not current.note and not board.live(current.id,now_ms) then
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
                if current.mine then table.remove(items,1)
                elseif current.note then table.remove(notes,1)
                else board.done(current.id) end
                current=nil
            end
        end
        if not current and view then
            local r=not (notes[1] and notes[1].live) and board.next(now_ms)
            if r then current={id=r.id,level=r.level,text=r.text,view=view,at=clock}
            elseif items[1] and not (notes[1] and notes[1].live) then
                current={mine=true,level='info',k=items[1],view=view,at=clock}
            elseif notes[1] then current={note=notes[1],level=notes[1].level or 'warn',view=view,at=clock} end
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
    -- The Appeal row in words w under the notice n ({id, sanction}). Its pane says the appeal's state. Select: refused
    -- with why once sent, answered or waiting; else the first asks for a second within CONFIRM s, which sends it.
    local function appeal_row(w,n)
        local sid=n.sanction
        return {id='appeal '..n.id,text=w.notices.appeal,shown='',
            desc=w.notices[APPEAL_WORDS[appeals[sid]] or 'appeal_about'],press=function()
                local t=o.words().notices
                local st=appeals[sid]
                if st and st~='failed' then asked=nil; return false,t[APPEAL_WORDS[st]] end
                if not signed(o.status()) then asked=nil; return false,t.signed_out end
                if not o.api() then asked=nil; return false,t.appeal_failed end -- online.entry is off.
                local now=o.clock()
                if not (asked and asked.id==sid and now-asked.at<=Notices.CONFIRM) then
                    asked={id=sid,at=now}
                    return true,t.appeal_confirm
                end
                asked,appeals[sid]=nil,'wait'
                return true
            end}
    end
    -- The Online page's Notices block in words w (ui/kit/online_page.lua's Page.blocks): nil until a sign-in this Lua
    -- load; then Read again (its value: Not read yet, the failure, None or how many) and the notices, each sanction
    -- that offers an appeal with its Appeal row.
    function self.block(w)
        if not ever then return nil end
        local t=w.notices
        local n=inbox.counts()
        local rows={{id='refresh',text=t.refresh,
            shown=read==nil and t.unread or read=='failed' and t.failed or n==0 and t.none or tostring(n),
            desc=t.about,press=self.ask}}
        for _,r in ipairs(inbox.rows(w,function(x) return appeal_row(w,x) end)) do rows[#rows+1]=r end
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
