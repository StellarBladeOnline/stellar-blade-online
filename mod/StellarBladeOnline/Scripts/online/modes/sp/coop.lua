-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Survival Protocol's online-session relay (online/modes/sp/). SP's own lines are SP's: they go through as they are,
-- never read here.
-- Out: SP writes sbo-link-out.txt in its folder (Mods\StellarBladeOnline\SurvivalProtocol\), lines <seq>|<line>, the
-- newest 64. Each line with a seq above the last one taken goes on the Link mode line with word sp, 2 a pass at most.
-- The first read of a Lua load takes none: they are from before it (SP sends its newest line again every 2 s). A line
-- that comes while no one is linked is not sent.
-- In: the members' sp lines and the link state go to sbo-sp-link-in.txt in Mods\StellarBladeOnline\: first
-- link=<up|down> role=<host|guest|none> n=<players>[ rev=<k>][ fail=alldown][ wait=1] (rev: online.group's revives of us
-- in this run, none while 0; fail: online.group's all_down() on the host; wait: a guest's lost link may come back: a
-- rejoin is under way or the host is silent), then
-- <seq>|<steamid>|<line> with the sender's SteamID, the newest 64. The seq only rises: a Lua load goes on after the old
-- file's highest. The first pass, the session's end and sbo off write link=down, so SP never takes an old
-- file's link=up for a session.
-- n is 1 + the linked members (in a run: 1 + the linked members of the run), else 1. sbo sp players <1-4> sets a
-- fake count for tests: it counts only while no one is linked. SP's sbo-wave.txt (run=<id> wave=<n> seq=<k>
-- state=<hold|run|end> [joined=<n>] [down=1] [away=1]) is read by wave(). Both files are rewritten whole through a
-- .tmp, a remove and a rename. A reader takes the .tmp while the file is missing.
-- The offer, mode word spoffer: every 2 s from SB's entry returned 1 the host's run sends "<SP's version> <tier> <run>
-- <wave> <SteamID>[,<SteamID>...]". The line reaches every member, so it names who is meant: the first linked guests who
-- are not in the run, while the players of the run stay at C.CAP or below. It stops when wave C.LAST_JOIN + 1 starts and
-- when SP's wave file says end. A guest it names starts her own run with role guest (run/run.lua, which leaves the
-- tier's lock to SP).
-- The answer, mode word spstate: "<run> <word> [reason]" at each change: coming, wait (the game cannot travel now), hold
-- (she waits for the next wave), play, away (paused for over 30 s), no (out of this run). The host counts it for its
-- sender only.
-- Mode word spnext: "<run> <SteamID>[,<SteamID>...]", once for each guest who comes too late or finds the run full.
-- The team vote on an enemy card (cards/vote.lua): mode words spvote, spvoted and spchosen, handed to card_line.
-- A spoffer, spnext, spvote or spchosen line or an SP line that speaks as host (h first) is taken only from the host of
-- the Coop session (link.host()): any other member's is refused and logged once.
-- Who can join (start's second word): me (no one is offered the run), friends (the linked guests are) or public (they
-- are, players who wait at the door are let in unasked, the offer ends with " public"). public is there only while
-- C.PUBLIC is on. With no session friends and public first open one with C.CAP places: the run starts once it is there.
-- In Online on an SBO server without invites it starts once a guest is linked: that server lets in only the guest the
-- start names.
-- A player who found a public run in the session list gives her place back (sbo leave) when she leaves the run or has
-- not come into the arena C.IDLE passes after her first offer.
-- Mode lines do not pass in a match lobby: the run is played in a normal SBO session we host (sbo host).
-- Without SP installed (o.installed() false) neither file is opened or written: the relay stays dormant.
-- Game calls are passed in (link, files, run), so tests run with plain Lua.
local VERSION=require('online.modes.sp.legacy.coop').VERSION -- SP's own: another one does not play along.
local Vote=require('online.modes.sp.cards.vote')
local C={}
C.MODE_WORD='sp'
C.OFFER_WORD='spoffer'
C.STATE_WORD='spstate'
C.NEXT_WORD='spnext'
C.WHO='sbo-sp-who.txt' -- Her last choice of who can join.
-- Public runs: "Anyone", strangers let in, the word on the session list, later Find a run and Quick join. Off until the
-- shared fight takes four players. Off, nothing of them shows, no lobby is made public and no stranger is let in.
C.PUBLIC=false
C.CAP=2 -- Players of one run, the host included: the shared fight takes one guest.
C.LAST_JOIN=17 -- The last wave with an open door: a wave 10 or 20 cannot be joined yet.
-- In passes of 250 ms. No pass runs in a loading screen: our own does not count here.
C.EVERY=8 -- From one offer to the next.
C.AGAIN=40 -- From a guest's refused start to the next try.
-- No offer names a waiting guest: her trip ends. Her passes go on while the host loads the arena right after his first
-- offer (about 8 s on one PC), so this is far above C.EVERY.
C.SILENT=240
-- A guest of the run whose link is lost keeps her place this long: over the 60 s she waits for the link on her side
-- (legacy/coop.lua's WAIT_S), so no one is let in whom she would make one too many.
C.STAY=300
C.OPENING=120 -- For the session to open before a friends or public run.
C.IDLE=360 -- For a player from the session list to come into a public run, travel not counted.
C.KEEP=64
C.PER_PASS=2 -- SP's lines sent a pass at most: the request queue holds 32, the link sends 16 mode lines a second.
C.MAX=400 -- Bytes of one line at most: the link's message holds 512 with its own words before the line.
C.IN='sbo-sp-link-in.txt'
C.OUT='sbo-link-out.txt'
C.WAVE='sbo-wave.txt'

-- A link file's numbered lines (in the in file the text starts with the sender's SteamID and a |): {top=the highest seq, lines={{seq,text}} in seq order}. Other lines are skipped.
function C.parse(text)
    local p={top=0,lines={}}
    for line in tostring(text or ''):gmatch('[^\r\n]+') do
        local n,rest=line:match('^(%d+)|(.*)$')
        n=n and math.tointeger(tonumber(n))
        if n then
            p.lines[#p.lines+1]={seq=n,text=rest}
            if n>p.top then p.top=n end
        end
    end
    table.sort(p.lines,function(a,b) return a.seq<b.seq end)
    return p
end
-- SP's sbo-wave.txt line: {run, wave, seq, state, joined (the first wave she plays, 1 without the word),
-- down and away (booleans)}, or nil when a field is missing or not as SP writes it.
function C.parse_wave(text)
    local t={}
    for k,v in tostring(text or ''):gmatch('(%a+)=(%S+)') do t[k]=v end
    local wave,seq=math.tointeger(tonumber(t.wave)),math.tointeger(tonumber(t.seq))
    if not (t.run and wave and seq and (t.state=='hold' or t.state=='run' or t.state=='end')) then return nil end
    return {run=t.run,wave=wave,seq=seq,state=t.state,joined=math.tointeger(tonumber(t.joined)) or 1,down=t.down=='1',
        away=t.away=='1'}
end
-- The words of who can join there are now, in the menu's order.
function C.choices() return {'me','friends',C.PUBLIC and 'public' or nil} end
function C.choice(word)
    for i,w in ipairs(C.choices()) do if w==word then return i end end
end
-- A line the link carries for SP: h or g first, printable ASCII only, C.MAX bytes at most.
function C.lineOk(text)
    return #text<=C.MAX and text:match('^[hg] [\32-\126]*$')~=nil
end

-- On a guest: her link to the host is lost for now. A rejoin is under way, or he is silent (the native part keeps him
-- linked then). A host who left is neither: her session ends.
function C.waits(link)
    if link.rejoining and link.rejoining() then return true end
    if link.mode()~='guest' then return false end
    local h=link.host and link.host()
    for _,m in ipairs(link.members and link.members() or {}) do
        if h and m.id==h.id then return m.linked and m.lost==true end
    end
    return select(3,link.friend())==true
end
-- Status from core/link.lua: mode(), friend(), loopback(), waits().
function C.fromLink(link)
    if not link then return {online=false,mode='none',linked=false} end
    local mode=link.mode()
    local name,linked=link.friend()
    return {online=true,steam=mode~=nil and 'ready' or 'off',mode=(mode=='host' or mode=='guest') and mode or 'none',
        linked=linked==true or (link.loopback and link.loopback()==true) or false,friend=name,wait=C.waits(link)}
end

-- The words of spstate: true while she holds a place in the run.
local WORDS={coming=false,wait=false,hold=true,play=true,away=true,no=false}

-- o: link (core/link.lua's, or a fake), files (core/link.lua's read, write, remove, rename), folder (the mod's) and
-- sp_folder (SP's), run (run/run.lua's: ready, start, state, back), me() our SteamID, online() (optional: true in
-- Online), done(run) (optional: true for a run whose result of ours is in Online's outbox), invites() (optional: true
-- when Online's server takes invites) and invite(run, SteamID) (its answer: true, false for never, nil for not yet),
-- off() true after sbo off, log(m), tell(build) (optional: an on-screen line, main/base.lua's M.tell), after()
-- (optional: called at the end of each pass), card_line(word, SteamID, text) (optional: a line of the card vote), after_off() (optional: called in the passes after sbo off), installed() (optional: true while SP is installed; the relay's files wait for it).
function C.new(o)
    local link,files,log=o.link,o.files,o.log or function() end
    local inPath=files and o.folder and o.folder..'\\'..C.IN
    local outPath=files and o.sp_folder and o.sp_folder..'\\'..C.OUT
    local wavePath=files and o.sp_folder and o.sp_folder..'\\'..C.WAVE
    local self={status={online=false},sent=0,heard=0}
    local incoming,offers={},{} -- Lines taken from the link by poll(), handled by the next pass.
    local inSeq,inLines,inHead,inDirty,inFailed=nil,{},nil,true,false -- inSeq: nil until the first pass.
    local outLast=nil -- SP's last seq taken: nil until the first pass.
    local fake=nil -- sbo sp players: a test player count, used while no one is linked.
    local alldown=false -- online.group's all-down on the host (all_down()): SP fails the run on fail=alldown.
    local rev,revParty=0,0 -- Teammates' revives of us in the run of party id revParty (revived()): the head's rev=<k>.
    local answers={} -- On the host: the run's id at run, then each linked guest's last spstate word by SteamID.
    local gone={} -- On the host: passes a guest who dropped out of the run keeps her place, by SteamID.
    local beat,named=0,nil -- On the host: passes to the next offer; the names in the last one.
    -- On a guest: the offered run {run, quiet (passes since an offer named her), word (her state now), sent (as the host
    -- has it)}. over: runs she plays no more, by id: true, or 'version'. told: her notices, each once a run.
    local mine,over,told=nil,{},{}
    local again=0 -- On a guest: passes to the next start after a refused one.
    -- shortcut: Lua memory only: after a Lua reload a run is open to the linked guests, as with friends.
    local open_to=nil -- On the host: who can join the run that starts or is on (a C.choices word), nil for no word.
    -- On the host: the run that waits for its session {tier, left (passes), there (it is open, no guest is linked)}.
    local opening=nil
    local door=nil -- On the host: {tier, wave} of the last beat while a new player may join, else nil.
    local late,met={},false -- On the host: guests who had their spnext, by SteamID; someone was linked a pass ago.
    local waits={} -- On the host of a public run: passes to the next allow of each player at the door, by SteamID.
    -- On a guest who found a public run in the session list: {run, left (passes), came (into the arena), ended}.
    local stray=nil
    local who=nil -- Her choice for the menu's next run: nil until read, false for none kept.
    local heard={} -- Each member's last spstate line, by SteamID: {run, word}.
    local spoken=nil -- On the host: his own spstate line as his guests have it.
    local known={} -- The members linked at the last pass, by SteamID.
    local waited=false -- On a guest: her link was lost and is not back.
    local refused={} -- A member's offer or h line refused, by kind and SteamID: logged once.

    -- A file's text, or its .tmp's while the file is missing; nil when neither is there.
    local function read(p)
        local text=files.read(p)
        if text==nil then text=files.read(p..'.tmp') end
        return text
    end
    local function first()
        if inSeq then return end
        local p=C.parse(inPath and read(inPath))
        inSeq,inLines=p.top,p.lines
        while #inLines>C.KEEP do table.remove(inLines,1) end
    end
    local function head(text)
        if text~=inHead then inHead,inDirty=text,true end
    end
    local function flush()
        if not (inDirty and inPath) then return end
        local t={inHead}
        for _,l in ipairs(inLines) do t[#t+1]=l.seq..'|'..l.text end
        local ok=files.write(inPath..'.tmp',table.concat(t,'\n')..'\n')
        if ok then
            files.remove(inPath) -- rename never replaces on Windows.
            ok=files.rename(inPath..'.tmp',inPath)==true
        end
        if ok then inDirty,inFailed=false,false
        elseif not inFailed then inFailed=true; log(C.IN..' not written: tried again at the next pass') end
    end
    -- SP's new lines on mode line sp. up: someone is linked.
    -- While no one is linked the file is not read: the first read after the link comes up takes none of its lines.
    local function relay(up)
        if not outPath then return end
        if not up then outLast=nil return end
        local text=read(outPath)
        -- No file: SP has written none yet (its first lines are new) or it is between its remove and its rename.
        if text==nil then outLast=outLast or 0 return end
        local p=C.parse(text)
        if outLast==nil then outLast=p.top return end
        if p.top<outLast then outLast=0 end -- SP started its seq over.
        local n=0
        for _,l in ipairs(p.lines) do
            if l.seq>outLast then
                if n>=C.PER_PASS then return end
                if not C.lineOk(l.text) then
                    log('SP line '..l.seq..' not sent: not a line the link carries')
                elseif link.mode_line(C.MODE_WORD,l.text)==false then
                    return -- Tried again at the next pass.
                else
                    n,self.sent=n+1,self.sent+1
                end
                outLast=l.seq
            end
        end
    end
    local function tell(run,key,build)
        if told[run..' '..key] then return end
        told[run..' '..key]=true
        if o.tell then o.tell(build) end
    end
    local function tell_over(run)
        local key=over[run]=='version' and 'version' or 'over'
        tell(run,'over',function(w) return w.sp.start[key] end)
    end
    local function names_us(ids)
        local id=o.me and o.me()
        return id~=nil and (','..ids..','):find(','..id..',',1,true)~=nil
    end
    -- Whether she found this lobby in the session list and its host is no Steam friend of hers.
    local function from_list()
        if not (link.list and link.lobby) then return false end
        local _,rows=link.list()
        for _,r in ipairs(rows or {}) do if r.lobby==link.lobby() then return not r.pal end end
        return false
    end
    -- One of the host's offers, heard as guest: our own run with role guest and his run id (one party).
    local function offered(text,sp)
        local version,tier,run,wave,ids,open=tostring(text):match('^(%S+) ([1-6]) (%S+) (%d+) ([%d,]+)(.*)$')
        if not version or (open~='' and open~=' public') then
            return log('SP offer line "'..tostring(text)..'" not read')
        end
        if not names_us(ids) then return end
        if open~='' and not over[run] and not (stray and stray.run==run) and from_list() then
            stray={run=run,left=C.IDLE}
        end
        local st=o.run.state()
        if st.phase~='idle' then
            if mine and mine.run==run then
                mine.quiet=0
                -- He still names a guest who said more than on the way: he has not heard it.
                if mine.word~='coming' and not mine.word:find('^wait') then mine.sent=nil end
            end
            return
        end
        if version~=VERSION or not sp then
            if not over[run] then
                log('run '..run..": the host's Survival Protocol is "..version..', ours is '
                    ..(sp and VERSION or 'not installed')..': no start')
            end
            over[run]='version'
        elseif not over[run] and o.done and o.done(run) then over[run]=true end
        if over[run] then
            mine={run=run,quiet=0,word='no'}
            return tell_over(run)
        end
        if again>0 then return end
        local ok,why=o.run.start(math.tointeger(tonumber(tier)),'guest',nil,run)
        log(string.format('the host offers tier %s (run %s, wave %s): %s%s',tier,run,wave,ok and '' or 'refused: ',
            tostring(why)))
        if ok then mine={run=run,quiet=0,word='coming'}
        else
            again=C.AGAIN
            tell(run,'wait',function(w) return w.sp.start.wait end)
        end
    end
    -- A guest's state: her word from the trip and SP's wave file, sent to the host at each change. A trip that waits
    -- while no offer names her ends. Before the pass's offers: a trip that has just ended is over for her by then.
    local function guest(s)
        if again>0 then again=again-1 end
        local st=o.run.state()
        local trip=st.phase~='idle' and st.role=='guest' and st.party or nil
        if trip and not (mine and mine.run==trip) then mine={run=trip,quiet=0,word='coming'} end -- After a Lua reload.
        if not mine then return end
        local word='no'
        if trip==mine.run and st.phase=='run' then
            local w=self.wave()
            if not (w and w.run==st.run) then word='coming'
            elseif w.state~='end' then word=w.state=='hold' and 'hold' or w.away and 'away' or 'play' end
        elseif trip==mine.run and st.phase~='back' and st.phase~='home' then
            word=st.wait and 'wait '..st.wait or 'coming'
            mine.quiet=mine.quiet+1
            if mine.quiet==C.SILENT then
                log('run '..mine.run..': no offer names us any more: the trip ends')
                o.run.back()
            end
        end
        if word~=mine.word then
            if word=='no' then
                over[mine.run]=over[mine.run] or true
                -- She never got to a wave: it says so. After that SP's own screens do.
                if mine.word=='coming' or mine.word:find('^wait') then tell_over(mine.run) end
            elseif st.wait and st.wait~='server' then -- run.lua's own notice says the server's.
                local key=(st.wait=='theater' or st.wait=='photo') and 'wait_'..st.wait or 'wait'
                tell(mine.run,key,function(w) return w.sp.start[key] end)
            end
            mine.word=word
        end
        if s.wait or not s.linked then mine.sent=nil end -- He dropped it with the link: said again once she is back.
        if mine.sent~=word and s.linked and s.mode=='guest' and link.mode_line(C.STATE_WORD,mine.run..' '..word)~=false then
            mine.sent=word
        end
    end
    -- The host's own word, for the group's lines on his guests' screens. no: he leaves the run before SP's result. It
    -- names him as the one who ended it (host_left).
    local function speak(s)
        local st=o.run and o.run.state()
        local leaves=st~=nil and st.phase=='back' and st.run~=nil and not st.ended
        if s.mode~='host' or not s.linked or open_to=='me' or not st or st.phase~='run' and not leaves then
            spoken=nil
            return
        end
        local w=self.wave()
        local line=st.run..' '..(leaves and 'no' or not (w and w.run==st.run) and 'coming' or w.away and 'away' or 'play')
        if line~=spoken and link.mode_line(C.STATE_WORD,line)~=false then spoken=line end
    end
    -- She came into a public run by the session list and does not play it: she leaves the session, so another player
    -- can have her place. A run that ended without her leaving it keeps her there for the next one.
    local function vacate(s)
        if not stray or s.wait then return end -- A lost link is no goodbye.
        if s.mode~='guest' then stray=nil return end
        local st=o.run.state()
        local trip=st.party==stray.run and st.phase~='idle' and st.phase~='home'
        if trip then
            stray.ended=st.ended
            stray.came=stray.came or st.phase=='run'
            if stray.came or not (st.wait or st.phase=='ask') then return end -- In the arena or on the way.
        elseif stray.came and stray.ended and stray.ended~='left' then stray=nil return
        elseif stray.came or over[stray.run] then stray.left=0 end
        stray.left=stray.left-1
        if stray.left>0 then return end
        log('run '..stray.run..': not played: the place in the session goes back')
        stray=nil
        if trip then o.run.back() end
        link.request('leave')
    end
    -- The linked guests' SteamIDs now (link.members(): linked, not lost), or {} without the roster.
    local function guests()
        local t={}
        for _,m in ipairs(link and link.members and link.members() or {}) do
            if m.linked and not m.lost then t[#t+1]=m.id end
        end
        return t
    end
    -- Whether the SBO server lets this guest into the host's run: true, false for never, nil until it has answered.
    -- Without Online every guest may. A server without invites lets in only the guest the start named.
    -- shortcut: after a Lua reload of the host in Online nothing of this is known: no one new is offered the run.
    local function lets_in(st,id)
        if not st.online then return true end
        if o.invites and o.invites() then return o.invite(st.run,id) end
        return id==st.guest
    end
    -- True while a run for others cannot start yet: Online's server has no invites and there is no guest to name.
    local function no_guest()
        return o.online~=nil and o.online()==true and not (o.invites and o.invites()) and guests()[1]==nil
    end
    -- Our start of a run: role solo or host, to is who can join it.
    local function begin(tier,role,to)
        -- The host's first linked guest, for an SBO server without invites: its start route lists her SteamID for the
        -- join (run/run.lua uses it only in Online). A server with invites is asked for each guest (announce).
        local guest=role=='host' and to~='me' and not (o.invites and o.invites()) and guests()[1] or nil
        local ok,why,id=o.run.start(tier,role,nil,nil,guest)
        if ok then open_to=to end
        return ok,why,id
    end
    -- The run that waits for its session: started once we host, with no_guest() once a guest is linked. The host
    -- reads that. The wait for her has no limit: sbo leave or another start ends it.
    local function opened(s)
        if not opening then return end
        if s.mode=='host' and no_guest() then
            if not opening.there and o.tell then o.tell(function(w) return w.sp.start.first end) end
            opening.there=true
            return
        end
        opening.left=opening.left-1
        if s.mode=='none' and opening.left>0 and not opening.there then return end
        local tier,there,ok,why=opening.tier,opening.there,false,'no session in '..C.OPENING//4 ..' s'
        opening=nil
        if there and s.mode=='none' then return log('the run that waited for a guest ended with its session') end
        if s.mode=='host' then ok,why=begin(tier,'host',open_to)
        elseif s.mode=='guest' then why='EVE is a guest of another session' end
        if ok then return end
        log('the run did not start: '..tostring(why))
        if o.tell then o.tell(function(w) return w.sp.start.not_open end) end
    end
    -- A public run lets in each player who waits at the door, unasked. The block list comes before (native).
    local function let_in(s)
        local now={}
        for _,p in ipairs(self.public() and s.mode=='host' and link.pendings() or {}) do
            local left=(waits[p.id] or 0)-1
            if left<0 then left=C.EVERY; link.request('allow '..p.id) end
            now[p.id]=left
        end
        waits=now
    end
    -- The host's offer, every C.EVERY passes of his run (its phase run). A guest who holds a place keeps it. A guest on
    -- her way or waiting comes before a new one. A guest who said no, or who is not linked, is not named: one who links
    -- again is asked anew. A guest who drops out keeps her place for C.STAY passes: no one new is offered it meanwhile.
    -- Back before that she comes before a new one.
    local function announce(s)
        if not (link and o.run) then return end
        local st=o.run.state()
        if st.phase=='idle' and not opening then open_to=nil end
        if st.phase~='run' then answers,gone,beat,named,door={},{},0,nil,nil return end
        if answers.run~=st.run then answers,gone,beat,named,door,late={run=st.run},{},0,nil,nil,{} end
        if s.linked and not met then beat=0 end
        met=s.linked
        beat=beat-1
        if beat>0 then return end
        door=nil
        if s.mode~='host' or not st.tier or open_to=='me' then return end
        beat=C.EVERY
        local w=self.wave()
        if not (w and w.run==st.run) then w={wave=0,state='run'} end -- SP has counted no wave of this run yet.
        if w.state=='end' then return end
        -- An Online run that named no guest on a server without invites: no one can come in any more.
        local shut=st.online and not st.guest and not (o.invites and o.invites())
        if w.wave<=C.LAST_JOIN and not shut then door={tier=st.tier,wave=w.wave} end
        local kept,ids,new,players,held,here={run=st.run},{},{},1,0,{}
        for _,id in ipairs(guests()) do
            local word=answers[id]
            kept[id],here[id]=word,true
            if word~=nil then gone[id]=nil end
            if WORDS[word] then players=players+1
            elseif word==nil and not gone[id] then new[#new+1]=id
            elseif word~='no' then ids[#ids+1]=id end
        end
        for id,word in pairs(answers) do if WORDS[word] and not here[id] then gone[id]=C.STAY end end
        for id,left in pairs(gone) do
            gone[id]=left>C.EVERY and left-C.EVERY or nil
            if gone[id] and not here[id] then held=held+1 end
        end
        answers=kept
        if not s.linked then return end
        if not door or players>=C.CAP then
            local names={}
            for _,id in ipairs(new) do if not late[id] then names[#names+1]=id end end
            if names[1] and link.mode_line(C.NEXT_WORD,tostring(st.run)..' '..table.concat(names,','))~=false then
                for _,id in ipairs(names) do late[id]=true end
            end
        end
        if not door then return end
        for _,id in ipairs(new) do ids[#ids+1]=id end
        local names,places={},C.CAP-players-held
        for _,id in ipairs(ids) do
            if places<=0 then break end
            local may=lets_in(st,id)
            if may~=false then places=places-1 end -- One whose invite is on its way keeps her place.
            if may then names[#names+1]=id end
        end
        local text=table.concat(names,',')
        if text~='' then
            link.mode_line(C.OFFER_WORD,string.format('%s %d %s %d %s%s',VERSION,st.tier,tostring(st.run),w.wave,text,
                open_to=='public' and ' public' or ''))
        end
        if text~=(named or '') then
            log(string.format('run %s, wave %d: offered to %s',tostring(st.run),w.wave,text=='' and 'no one' or text))
        end
        named=text
    end
    -- A guest's spstate line, on the host.
    local function answered(m)
        local run,word=tostring(m.text):match('^(%S+) (%l+)[ %l]*$')
        if WORDS[word]==nil or run~=answers.run or answers[m.from]==word then return end
        answers[m.from]=word
        log('guest '..tostring(m.from)..': '..m.text)
    end

    -- The link's state as of the pass's own changes() (main/pass.lua reads the status once a pass).
    function self.poll()
        local was=self.status
        self.status=C.fromLink(link)
        local s=self.status
        if link and link.take_mode then
            -- Only the host's lines offer a run or speak as SP's host (h): a member's is refused, logged once.
            local h=link.host and link.host()
            local function host(m,what)
                if h and m.from==h.id then return true end
                local key=what..' '..tostring(m.from)
                if not refused[key] then
                    refused[key]=true
                    log('SP '..what..' line from '..tostring(m.from)..' refused: only the host of the Coop session '
                        ..'sends it')
                end
            end
            for _,m in ipairs(link.take_mode(C.MODE_WORD) or {}) do
                if not tostring(m.text):find('^h ') or host(m,'host') then incoming[#incoming+1]=tostring(m.from)..'|'..tostring(m.text) end
            end
            for _,m in ipairs(link.take_mode(C.OFFER_WORD) or {}) do
                if host(m,'offer') then offers[#offers+1]=m.text end
            end
            for _,m in ipairs(link.take_mode(C.NEXT_WORD) or {}) do
                local run,ids=tostring(m.text):match('^(%S+) ([%d,]+)$')
                if run and host(m,'next') and names_us(ids) and not over[run] then
                    local st=o.run and o.run.state()
                    if mine and mine.run==run and st and st.phase~='idle' then
                        mine.sent=nil -- She is back in it after a lost link. He has not heard it yet.
                    else tell(run,'next',function(w) return w.sp.start.next end) end
                end
            end
            for _,word in ipairs({Vote.OFFER,Vote.CAST,Vote.CHOSEN}) do
                for _,m in ipairs(link.take_mode(word) or {}) do
                    if o.card_line and (word==Vote.CAST or host(m,'card')) then
                        o.card_line(word,tostring(m.from),tostring(m.text))
                    end
                end
            end
            for _,m in ipairs(link.take_mode(C.STATE_WORD) or {}) do
                local run,word=tostring(m.text):match('^(%S+) (%l+)[ %l]*$')
                if WORDS[word]~=nil then heard[tostring(m.from)]={run=run,word=word} end
                if s.mode=='host' then answered(m) end
            end
        end
        if s.mode~=was.mode or s.linked~=was.linked then
            log(string.format('SP link: %s%s%s',s.mode,s.linked and ' linked' or '',
                s.friend and (' with '..s.friend) or ''))
        end
        return s
    end
    -- sbo sp start <tier> [<who can join>]: solo with no Coop session, the host's run in any SBO session we host that
    -- is not a match lobby (its mode lines do not pass). A guest's run starts from the host's. to: a C.choices word.
    -- Without one no session is opened and the linked guests are offered the run. friends and public with no session
    -- open one: the run starts by itself once it is there.
    function self.start(tier,to)
        if to~=nil and not C.choice(to) then
            return false,'sbo sp start: who can join is '..table.concat(C.choices(),' or ')
        end
        local mode=self.poll().mode
        if mode=='guest' then return false,'sbo sp start: in a Coop session the host starts the run' end
        if link and link.match and link.match() then
            return false,'sbo sp start: a match lobby does not carry Survival Protocol: host a normal session'
        end
        if opening and mode~='host' then return false,'sbo sp start: the session for the run is on its way' end
        if mode=='host' and to=='public' and link.who()~='public' then
            return false,'sbo sp start: this session is not public: leave it first (sbo leave)'
        end
        opening=nil -- One that waits for its first guest: this start takes its place.
        local waits_for_her=mode=='host' and to~=nil and to~='me' and no_guest()
        if not waits_for_her and (mode=='host' or to==nil or to=='me') then
            return begin(tier,mode=='host' and 'host' or 'solo',to)
        end
        local ok,why=o.run.ready(tier) -- A refusal comes before a session opens for nothing.
        if ok and waits_for_her then
            opening,open_to={tier=tier,left=0},to
            return true,'Survival Protocol: tier '..tier..': the run starts once a friend has joined'
        end
        if ok then ok,why=link.request('host '..to..' '..C.CAP) end
        if not ok then return false,why end
        opening,open_to={tier=tier,left=C.OPENING},to
        return true,'Survival Protocol: tier '..tier..': a session opens ('..to..'), then the run starts'
    end
    -- True while the session of a run opens. close_opening gives the run and its session up (Quick join's cancel).
    function self.opening() return opening~=nil end
    function self.close_opening()
        if not opening then return end
        opening,open_to=nil,nil
        link.request('leave')
    end
    -- The menu's row "Who can join": her last choice. Before the first one: friends while we host, else me, which is
    -- what a start did before there was a choice.
    function self.who()
        if self.status.mode=='guest' then return nil end -- The host starts the run.
        if who==nil then who=files and o.folder and (files.read(o.folder..'\\'..C.WHO) or ''):match('^%l+') or false end
        return C.choice(who) and who or self.status.mode=='host' and 'friends' or 'me'
    end
    function self.step_who(dir)
        local list,at=C.choices(),C.choice(self.who())
        if not at then return true end
        who=list[(at-1+dir)%#list+1]
        if not (files and o.folder and files.write(o.folder..'\\'..C.WHO,who..'\n')) then
            log(C.WHO..' not written: the choice holds until the mod reloads')
        end
        return true
    end
    -- True from a public run's start until its end: no question about a player at the door (online.session).
    function self.public() return open_to=='public' end
    -- True while a new player may still join the run we host, or its start waits for her.
    function self.open() return door~=nil or opening~=nil and opening.there==true end
    -- The end of our row's rules word in the session list, '_sp<tier><wave, two digits>', or nil. Online only: a run on
    -- a coop save is not known to the SBO server.
    -- shortcut: Steam cannot filter on this word and lists 50 lobbies at most. Upgrade to a lobby key of its own above
    -- about 50 public lobbies.
    function self.list_word()
        if self.public() and door and o.online and o.online() then return ('_sp%d%02d'):format(door.tier,door.wave) end
    end
    -- On the host: a guest of the run who waits for the next wave or has been in the pause menu for over 30 s.
    function self.absent(id) return answers[id]=='hold' or answers[id]=='away' end
    -- The players: in a run (run.party() not 0) with someone linked, 1 + the linked members whose vitals carry our
    -- party id (a member who left the run counts no more). Else 1 + the linked members (2 in the loopback, which has
    -- none), else the fake count if one is set, else 1.
    function self.n()
        local s=self.status
        if not (s.linked and s.mode~='none') then return fake or 1 end
        if open_to=='me' then return 1 end
        local id=o.run and o.run.party and o.run.party() or 0
        local n=1
        if id==0 then
            for _,m in ipairs(link.members and link.members() or {}) do if m.linked then n=n+1 end end
            return math.max(2,n)
        end
        for _,m in ipairs(link.members and link.members() or {}) do
            local v=m.linked and self.vitals(m)
            if v and v.party==id then n=n+1 end
        end
        return n
    end
    -- A member's vitals as online.group reads them: link.mate() for slot 0, else link.vitals(id). Nil without them.
    function self.vitals(m) return m.slot==0 and link.mate and link.mate() or link.vitals and link.vitals(m.id) or nil end
    -- A member's last spstate word for that run, or nil.
    function self.word(id,run)
        local h=heard[id]
        if h and h.run==run then return h.word end
    end
    -- The other players of our run who may vote on a card: linked and in its waves, a down one too. One who waits for
    -- the next wave or is on her way may not.
    function self.voters()
        local st,t=o.run and o.run.state(),{}
        if not st or st.phase~='run' then return t end
        for _,id in ipairs(guests()) do
            local word=self.word(id,st.party)
            if word=='play' or word=='away' then t[#t+1]=id end
        end
        return t
    end
    -- True on a guest whose host left the run (his last word for it is no). Also when her session with him is over and
    -- was not lost before: he left it (or removed her).
    function self.host_left()
        local h=link and link.host and link.host()
        return h~=nil and self.word(h.id,o.run.state().party)=='no' or not self.status.linked and not waited
    end
    -- sbo sp players: n 1 to 4 sets the fake count, nil clears it. Returns the count.
    function self.set_fake(n) fake=n return n end
    -- on true: every player of our run is down (online.group's read on the host); the head carries fail=alldown.
    function self.all_down(on) alldown=on==true end
    -- The revive count starts at 0 again when run.party() changes (a new run, or none).
    local function revs()
        local id=o.run and o.run.party and o.run.party() or 0
        if id~=revParty then rev,revParty=0,id end
        return rev
    end
    -- online.group: a teammate revived us in our SP run. SP clears its down when the head's rev=<k> rises.
    function self.revived() rev=revs()+1 end
    -- SP's wave line, or nil without the file (its .tmp counts while the file is missing) or with a bad one.
    function self.wave()
        return wavePath and C.parse_wave(read(wavePath)) or nil
    end
    function self.status_line()
        local s=self.status
        local linked=s.linked and s.mode~='none'
        return string.format('sp: %s%s%s, n=%d%s, relay %d out %d in',s.mode,s.linked and ' linked' or '',
            s.friend and (' with '..s.friend) or '',self.n(),(fake and not linked) and ' (fake)' or '',self.sent,self.heard)
    end
    -- The 250 ms pass (main/pass.lua), also after sbo off.
    function self.tick()
        local sp=not o.installed or o.installed()==true
        if sp then first() end
        if o.off and o.off() then -- SP reads the session's end. Nothing is relayed any more.
            if o.after_off then o.after_off() end
            if not sp then return end
            head('link=down role=none n=1')
            return flush()
        end
        local s=self.poll()
        local up=s.linked and s.mode~='none' and open_to~='me' -- Only me: SP plays with no one linked.
        if sp then
            local k=revs()
            head(string.format('link=%s role=%s n=%d%s%s%s',up and 'up' or 'down',s.mode,self.n(),
                k>0 and ' rev='..k or '',alldown and ' fail=alldown' or '',s.wait and ' wait=1' or ''))
            for _,text in ipairs(incoming) do
                if up and not text:find('[\r\n]') then
                    inSeq,self.heard=inSeq+1,self.heard+1
                    inLines[#inLines+1]={seq=inSeq,text=text}
                    if #inLines>C.KEEP then table.remove(inLines,1) end
                    inDirty=true
                end
            end
            relay(up)
            flush()
        else
            outLast=nil -- Once SP is there, its first read takes none of its old lines.
        end
        incoming={}
        if s.wait then waited=true elseif s.linked then waited=false end
        local now={}
        for _,id in ipairs(guests()) do
            now[id]=true
            if not known[id] then spoken=nil; if mine then mine.sent=nil end end -- She has not heard our word yet.
        end
        known=now
        if s.mode=='guest' or mine then guest(s) end
        speak(s)
        for _,text in ipairs(offers) do offered(text,sp) end
        offers={}
        vacate(s)
        opened(s)
        let_in(s)
        if o.after then o.after() end
        announce(s)
    end
    return self
end

return C
