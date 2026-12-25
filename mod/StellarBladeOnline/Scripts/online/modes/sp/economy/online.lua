-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/economy/online.lua: Survival Protocol's economy in Online. The SBO server keeps the Beta Seeds, the
-- tier unlocks and the owned rewards per account (her decisions F1 and F2 of 2026-12-08). The mod never sends an
-- amount: it asks a run id, posts SP's result and asks a purchase. The calls go through online.entry's API client
-- (its entry_api export, one call at a time; SBO-Server docs/api.md, "Survival Protocol"):
--   GET /v1/me/sp                      {seeds, tiers:[{tier,open,clears,subwins,best}], owned:[id], open_run|null,
--                                      invites: true (an older server has no such field and no invite route)}
--   POST /v1/me/sp/runs                {character, tier, guest: SteamID or null} -> 201 {run, tier, expires_at}
--   POST /v1/me/sp/runs/<run>/invite   {character, steamid} -> {run, steamid}
--   POST /v1/me/sp/runs/<run>/join     {character} -> {run, tier, open}
--   POST /v1/me/sp/runs/<run>/result   {ended, waves, subboss, final (booleans), joined} -> {verdict, paid, held,
--                                      seeds, unlocked}
--   POST /v1/me/sp/buy                 {item, idem} -> {seeds, owned}
-- SP's result goes to the outbox sbo-sp-online-<steamid>.txt in the mod folder first (pending), then to the server
-- (done once it answers, refused on a 4xx that a retry cannot change). A pending line goes again every POST s. The
-- server's state goes to sbo-sp-online.txt for SP's own menu (legacy/spmenu.lua reads it in place of progress.txt);
-- forget() removes it out of Online. The request, its read-back and SP's result file stay the local economy's.
local Contract=require('online.modes.sp.economy.contract')
local Coop=require('online.modes.sp.coop')
local Rules=require('online.modes.sp.economy.rules')
local Shop=require('online.modes.sp.economy.shop')
local Online={}
Online.EVERY=2     -- Seconds between two works (each sends one call at most).
Online.REFRESH=60  -- Seconds between two reads of the server's state.
Online.POST=30     -- Seconds between two posts of one pending result.
Online.INVITE=10   -- Seconds between two asks of one invite the server did not answer or refused for now.
Online.STATE='sbo-sp-online.txt'
-- What Online leaves out (DESIGN 5.10): world.raids' arena, fight.tiers' world batches and the local wallet.
Online.NOT_HERE='not in Online: the SBO server keeps Survival Protocol\'s Beta Seeds there'
local NO_ENTRY='Survival Protocol in Online needs the Online entry (online.entry is off until the mod reloads)'
local NO_STATE='the SBO server has not sent Survival Protocol\'s state yet: try again in a moment'
local NO_CHAR='the played character is not known in this Lua load: quit to the title and Play again'
-- The server's refusal words of the start and join routes, as the log says them.
local REFUSED={run_open='an earlier Online run of this account is still open',locked='this tier is locked',
    not_together='the guest is not in your region and channel',rate_limited='one start a minute',banned='banned',
    character_unknown='no such character',character_deleted='the character was deleted',
    closed='Survival Protocol is closed on the SBO server',
    bad_request='the server did not take the request',no_run='the host\'s run is not open',
    not_listed='the host did not invite you into the run',
    late='the run is over for you: your result or the host\'s is in',
    not_seated='you are not seated in the shared world yet',world_unreachable='the SBO server\'s world does not answer'}

local function word(v) return type(v)=='table' and type(v.error)=='string' and v.error or nil end
local function int(v) return math.tointeger(v) end

-- o: api() online.entry's entry_api ({call, busy, ready, character, null}) or nil while that module is off; local_ the
-- local economy (economy/economy.lua's: catalogue, tiers, installed, paid_up, requested, ended, unrequest); files
-- (core/link.lua's read, write, remove, rename); folder (the mod's) and sp_folder (SP's); status() the native status
-- text; trip() true while an SP trip is on; tell(build) a notice; log(m); clock() in seconds; now() os.time by default.
function Online.new(o)
    local files=o.files
    local self={}
    local state=nil -- The last GET /v1/me/sp: {seeds, tier={[t]={open,clears,subwins,best}}, owned, open_run, invites, at}.
    local invited={} -- By run and SteamID: true (on the run's list), false (never) or the clock of the next ask.
    local last=nil -- The last work's clock.
    local calling=false -- One of our calls waits for its answer.
    local due={} -- Pending results: run -> the clock of the next post.
    local said={} -- Log lines said once.
    local written=true -- sbo-sp-online.txt may be on disk (one a crash left): forget() removes it.
    local counter=0
    local now=o.now or os.time

    local function once(m) if not said[m] then said[m]=true o.log(m) end end
    local function path(name) return o.folder..'\\'..name end
    -- Through a .tmp file and a rename, as the local economy writes its files.
    local function write(name,text)
        if not files.write(path(name)..'.tmp',text) then return false end
        files.remove(path(name))
        return files.rename(path(name)..'.tmp',path(name))==true
    end
    -- This player's SteamID from the status text, or nil and why.
    function self.ids()
        if not o.folder then return nil,'the mod cannot write its files' end
        local id=('\n'..(o.status() or '')):match('\nmod=[^\r\n]* steamid=([1-9]%d*)')
        if not id then return nil,'the Steam link is not ready yet: try again in a moment' end
        return id
    end
    -- The outbox: <run> <pending|done|refused> <role> <ended> <waves> <subboss 0/1> <final 0/1> <joined>, a line a run.
    local function outbox(id) return 'sbo-sp-online-'..id..'.txt' end
    local function out_read(id)
        local list={}
        local p=path(outbox(id))
        local text=files.read(p) or files.read(p..'.tmp')
        for line in (text or ''):gmatch('[^\r\n]+') do
            local run,st,role,ended,waves,sub,fin,joined=line:match('^(%S+) (%a+) (%a+) (%a+) (%d+) ([01]) ([01]) (%d+)$')
            if run then
                list[#list+1]={run=run,state=st,role=role,ended=ended,waves=int(tonumber(waves)),subboss=sub=='1',
                    final=fin=='1',joined=int(tonumber(joined))}
            end
        end
        return list
    end
    local function out_write(id,list)
        local t={}
        for _,e in ipairs(list) do
            t[#t+1]=string.format('%s %s %s %s %d %d %d %d\n',e.run,e.state,e.role,e.ended,e.waves,e.subboss and 1 or 0,
                e.final and 1 or 0,e.joined)
        end
        return write(outbox(id),table.concat(t))
    end
    local function find(list,run) for _,e in ipairs(list) do if e.run==run then return e end end end
    -- A line pending for run, unless the outbox has one: written before any post.
    local function add(id,e)
        local list=out_read(id)
        if find(list,e.run) then return true end
        e.state='pending'
        list[#list+1]=e
        if not out_write(id,list) then
            once('outbox '..outbox(id)..' not written: tried again at the next work')
            return false
        end
        o.log('outbox: run '..e.run..' '..e.ended..' pending for the SBO server')
        return true
    end
    -- SP's sbo-result.txt when it holds an Online run (sp-<n>) of this player: into the outbox once.
    local function record(id)
        local text=o.sp_folder and files.read(o.sp_folder..'\\sbo-result.txt')
        local r=text and Contract.result(text)
        if not (r and r.run:find('^sp%-') and r.steamid==id) then return end
        add(id,{run=r.run,role=r.role,ended=r.ended,waves=r.waves,subboss=r.subboss,final=r.final,joined=r.joined})
        return r.run
    end
    -- The server's state for SP's own menu: tier=<t>|<open 0/1>|<clears>|<subwins>|<best>, owned=<id>.
    local function publish()
        local t={'version=1\n'}
        for tier=1,6 do
            local s=state.tier[tier]
            if s then
                t[#t+1]=string.format('tier=%d|%d|%d|%d|%d\n',tier,s.open and 1 or 0,s.clears,s.subwins,s.best)
            end
        end
        for _,item in ipairs(state.owned) do t[#t+1]='owned='..item..'\n' end
        if write(Online.STATE,table.concat(t)) then written=true else once(Online.STATE..' not written') end
    end
    -- A GET /v1/me/sp answer kept: true, or false when it is not one.
    local function take(v)
        if type(v)~='table' or not int(v.seeds) or type(v.tiers)~='table' then return false end
        local s={seeds=int(v.seeds),tier={},owned={},invites=v.invites==true,at=o.clock()}
        for _,e in ipairs(v.tiers) do
            local t=type(e)=='table' and int(e.tier)
            if t and t>=1 and t<=6 then
                s.tier[t]={open=e.open==true,clears=int(e.clears) or 0,subwins=int(e.subwins) or 0,best=int(e.best) or 0}
            end
        end
        for _,item in ipairs(type(v.owned)=='table' and v.owned or {}) do
            if type(item)=='string' and item:match('^[%w_-]+$') then s.owned[#s.owned+1]=item end
        end
        local r=type(v.open_run)=='table' and v.open_run or nil
        s.open_run=r and type(r.run)=='string' and {run=r.run,role=r.role} or nil
        state=s
        publish()
        return true
    end
    -- An open run on the server that no trip of ours plays and no result of ours names (a crash, sbo off, a Lua reload
    -- after the trip): quit (left for a guest) through the outbox, so the account is not held until it expires. A guest
    -- whose game crashed is paid to the last wave SP's wave file names for that run.
    local function clean(id)
        local r=state and state.open_run
        if not r or not r.run:match('^sp%-%d+$') or o.trip() then return end
        record(id)
        if find(out_read(id),r.run) then return end
        o.log('run '..r.run..' is still open on the SBO server with no result here: it is closed')
        local p=o.sp_folder and r.role=='guest' and o.sp_folder..'\\'..Coop.WAVE
        local w=p and Coop.parse_wave(files.read(p) or files.read(p..'.tmp'))
        if not (w and w.run==r.run) then w={wave=0,joined=1} end
        add(id,{run=r.run,role=r.role=='guest' and 'guest' or 'solo',ended=r.role=='guest' and 'left' or 'quit',
            waves=math.max(0,math.min(20,w.wave)),subboss=false,final=false,joined=math.max(1,math.min(20,w.joined))})
    end
    local function api() return o.api and o.api() end
    -- A call of ours through the shared client: true, or false and why (the client busy, not signed in).
    local function call(verb,url,body,done)
        local a=api()
        if not a then return false,NO_ENTRY end
        if calling or a.busy() then return false,'a call to the SBO server runs' end
        if not a.ready() then return false,'the SBO sign-in is not ready' end
        local ok,why=a.call(verb,url,body,function(status,v)
            calling=false
            done(status,v)
        end)
        if ok then calling=true end
        return ok,why
    end
    -- One pending result posted: true when a call went.
    local function post(id)
        local t=o.clock()
        for _,e in ipairs(out_read(id)) do
            if e.state=='pending' and t>=(due[e.run] or 0) then
                local body={ended=e.ended,waves=e.waves,subboss=e.subboss,final=e.final,joined=e.joined}
                local ok=call('POST','/v1/me/sp/runs/'..e.run..'/result',body,function(status,v)
                    if status==200 and type(v)=='table' then
                        local list=out_read(id)
                        local mine=find(list,e.run)
                        if mine then mine.state='done' out_write(id,list) end
                        local paid,seeds=int(v.paid) or 0,int(v.seeds)
                        o.log(string.format('run %s: the SBO server took the result: %s, +%d Beta Seeds%s',e.run,
                            tostring(v.verdict),paid,seeds and ', '..seeds..' in all' or ''))
                        if state and seeds then state.seeds=seeds end
                        if paid>0 and seeds then o.tell(function(w) return w.spseeds.paid:format(paid,seeds) end) end
                        if state then state.at=nil end -- Unlocks: the state is read again.
                    -- 409 away: she was not in the run's region when she posted; sent again once she is back.
                    elseif status>=400 and status<500 and status~=429 and status~=401
                        and not (status==409 and word(v)=='away') then
                        local list=out_read(id)
                        local mine=find(list,e.run)
                        if mine then mine.state='refused' out_write(id,list) end
                        o.log('run '..e.run..': the SBO server refused the result (http '..status..', '
                            ..tostring(word(v))..'): not sent again')
                    else
                        due[e.run]=o.clock()+Online.POST
                        once('run '..e.run..': the result waits for the SBO server ('..(status==0 and 'no answer'
                            or 'http '..status)..'): sent again every '..Online.POST..' s')
                    end
                end)
                if ok then return true end
                return false
            end
        end
        return false
    end
    local function refresh(id)
        return call('GET','/v1/me/sp',nil,function(status,v)
            if status==200 and take(v) then
                said.state=nil
                clean(id)
            else
                if state then state.at=o.clock() end -- The last state stays; asked again after REFRESH.
                once('the SBO server\'s Survival Protocol state: '..(status==0 and 'no answer' or 'http '..status))
            end
        end)
    end
    -- The work: SP's result into the outbox, then one call: a pending result, else the state when it is old.
    local function work()
        local id=self.ids()
        if not id then return end
        record(id)
        if post(id) then return end
        if not state or not state.at or o.clock()-state.at>=Online.REFRESH then refresh(id) end
    end
    -- The 250 ms tick while no trip is on (run/run.lua's): the work at most every EVERY seconds.
    function self.tick()
        local t=o.clock()
        if last and t-last<Online.EVERY then return end
        last=t
        if not o.local_.installed() then return end
        work()
    end
    -- Out of Online: the state is dropped and its file removed (SP's menu then reads progress.txt again).
    function self.forget()
        state=nil
        if not (written and o.folder) then return end
        local gone,_,code=files.remove(path(Online.STATE))
        files.remove(path(Online.STATE)..'.tmp')
        if gone or code==2 then written=false end
    end
    -- sbo sp pay: the work now, then what waits.
    function self.pay()
        local id,why=self.ids()
        if not id then return false,why end
        last=o.clock()
        work()
        local n=0
        for _,e in ipairs(out_read(id)) do if e.state=='pending' then n=n+1 end end
        return true,'Survival Protocol: the SBO server pays the runs in Online; '..n..' result(s) wait for it'
    end

    -- The run's start (run/run.lua's ask phase). role solo or host: a new run (guest: the guest's SteamID or nil);
    -- role guest: the join of the host's run party. done(run, open) once the server answered with a run, or done(nil,
    -- why, word) on a refusal (word: the server's, or nil with no answer). True once asked; else false, why and
    -- whether to ask again (the client busy, the sign-in not ready).
    function self.ask(tier,role,party,guest,done)
        local a=api()
        if not a then return false,NO_ENTRY,false end
        local char=a.character()
        if not char then return false,NO_CHAR,false end -- shortcut: no character after a Lua reload; keep it on disk if reloads in Online become common.
        local url,body='/v1/me/sp/runs',{character=char,tier=tier,guest=guest or a.null}
        if role=='guest' then url,body='/v1/me/sp/runs/'..tostring(party)..'/join',{character=char} end
        -- A pending result first (the ask phase runs no tick): the server holds that run open until it has it.
        local id=self.ids()
        if id then
            record(id)
            if post(id) then return false,'a result of an earlier run goes to the SBO server first',true end
        end
        local ok,why=call('POST',url,body,function(status,v)
            local run=type(v)=='table' and type(v.run)=='string' and v.run:match('^sp%-%d+$') and v.run or nil
            if (status==200 or status==201) and run then
                local open
                if role=='guest' then open=v.open==true
                else open=state~=nil and state.tier[tier]~=nil and state.tier[tier].open==true end
                if state then state.at=nil end
                return done(run,open)
            end
            local w=word(v)
            -- The open run is never this ask's (it has no run id yet): an earlier start whose answer was lost is closed
            -- with quit, a pending result goes at the next work, the state is read again.
            if status==409 and w=='run_open' and run and id then
                add(id,{run=run,role=role=='guest' and 'guest' or 'solo',ended=role=='guest' and 'left' or 'quit',
                    waves=0,subboss=false,final=false,joined=1})
                due[run]=nil
                if state then state.at=nil end
            end
            if status==0 then return done(nil,'the SBO server does not answer') end
            local text=REFUSED[w or '']
            if w=='rate_limited' and int(type(v)=='table' and v.retry_after) then
                text=text..': try again in '..int(v.retry_after)..' s'
            end
            done(nil,'the SBO server refused the run (http '..status..', '..(text or tostring(w))..')',w or ('http '..status))
        end)
        if not ok then return false,why,true end
        return true
    end
    -- True when the server takes invites. Else its start route names the one guest it lets in.
    function self.invites() return state~=nil and state.invites end
    -- The host's invite of a guest into his run (coop.lua asks before each offer): true once the server has her on the
    -- run's list, false when it never will, nil while its answer is out or an ask waits.
    function self.invite(run,id)
        local key=run..' '..id
        local was=invited[key]
        if type(was)=='boolean' then return was end
        local a=api()
        local char=a and a.character()
        if not char or (was and o.clock()<was) then return nil end
        call('POST','/v1/me/sp/runs/'..run..'/invite',{character=char,steamid=id},function(status,v)
            local why=status==0 and 'no answer' or 'http '..status..', '..tostring(word(v))
            if status==200 then
                invited[key]=true
                o.log('run '..run..': the SBO server lets '..id..' in')
            elseif status>=400 and status<500 and status~=401 and status~=429 then
                invited[key]=false
                o.log('run '..run..': the SBO server refused the invite of '..id..' ('..why..'): not asked again')
            else
                invited[key]=o.clock()+Online.INVITE
                once('run '..run..': the invite of '..id..' waits ('..why..'): asked again every '..Online.INVITE..' s')
            end
        end)
    end
    -- True for a run with a result of ours in the outbox: the server takes no second one.
    function self.done(run)
        local id=self.ids()
        return id~=nil and find(out_read(id),run)~=nil
    end
    -- A run the server made that no trip plays now (a refused trip, a start answered too late): quit, or left for a
    -- guest, through the outbox.
    function self.abandon(run,role)
        local id=self.ids()
        if not (id and type(run)=='string' and run:match('^sp%-%d+$')) then return end
        record(id)
        add(id,{run=run,role=role=='guest' and 'guest' or (role or 'solo'),ended=role=='guest' and 'left' or 'quit',
            waves=0,subboss=false,final=false,joined=1})
    end
    -- Whether a start may go now: true, or false and why.
    function self.check()
        local a=api()
        if not a then return false,NO_ENTRY end
        if not a.character() then return false,NO_CHAR end
        local id,why=self.ids()
        if not id then return false,why end
        return o.local_.paid_up(id)
    end
    -- SP's tiers with the server's open, or nil and why.
    function self.tiers()
        local list,why=o.local_.tiers()
        if not list then return nil,why end
        if not state then return nil,NO_STATE end
        local out={}
        for _,e in ipairs(list) do
            local s=state.tier[e.tier]
            out[#out+1]={tier=e.tier,stage=e.stage,name=e.name,open=s~=nil and s.open}
        end
        return out
    end
    -- SP's request for this run (DESIGN 5.7): online=1, open as the server answered, slot 0. True and the run id, or
    -- false and why. A result of an earlier Online run goes into the outbox first, so SP's next one never hides it.
    function self.request(tier,role,kind,run,party,open)
        if kind~=nil then return false,'a raid is '..Online.NOT_HERE end
        local id,why=self.ids()
        if not id then return false,why end
        local paid,pw=o.local_.paid_up(id) -- A Coop result that SP's Online one would write over.
        if not paid then return false,pw end
        record(id)
        local text=Contract.request_text({run=run,steamid=id,slot=0,tier=tier,role=role,party=party~=run and party or nil,
            online=true,open=open==true})
        if not write('sbo-sp-request.txt',text) then return false,'sbo-sp-request.txt not written' end
        o.log(string.format('request: run %s, tier %d, %s, Online, open=%d',run,tier,role,open and 1 or 0))
        return true,run
    end
    function self.requested() return o.local_.requested() end
    function self.ended(run) return o.local_.ended(run) end
    function self.unrequest() return o.local_.unrequest() end
    function self.installed() return o.local_.installed() end
    function self.shelf() return {} end
    -- The win screen's summary (as the local economy's won): earned is SP's rule, which the server's port pays unless
    -- the day's cap holds; new stays empty.
    function self.won(run)
        local text=o.sp_folder and files.read(o.sp_folder..'\\sbo-result.txt')
        local r=text and Contract.result(text)
        if not (r and r.run==run and (r.ended=='clear' or r.ended=='host' or r.ended=='fail')) then return nil end
        local lost=r.ended=='fail' or r.ended=='host' and not r.final
        if lost and r.kind=='raid' then return nil end
        local name
        for _,t in ipairs(o.local_.tiers() or {}) do if t.tier==r.tier then name=t.name end end
        return {tier=r.tier,name=name,waves=math.max(0,r.waves-r.joined+1),kind=r.kind,lost=lost,
            earned=Rules.earned(r),new={}}
    end
    -- The offers of SP's catalogue with the server's clears and owned set (SP's local owned marks count for nothing).
    local function offers()
        local c,why=o.local_.catalogue()
        if not c then return nil,why end
        if not state then return nil,NO_STATE end
        local items,cleared,owned={},{},{}
        for _,it in ipairs(c.items) do
            items[#items+1]={id=it.id,tier=it.tier,kind=it.kind,name=it.name,owned=false,needs=it.needs}
        end
        for t,s in pairs(state.tier) do cleared[t]=s.clears end
        for _,item in ipairs(state.owned) do owned[item]=true end
        return Shop.offers({items=items,cleared=cleared},owned),cleared
    end
    function self.list()
        local list,cleared=offers()
        if not list then return false,cleared end
        local tiers,why=self.tiers()
        if not tiers then return false,why end
        return true,{tiers=tiers,cleared=cleared,offers=list,points=state.seeds}
    end
    function self.seeds()
        if not state then return false,NO_STATE end
        return true,string.format('Survival Protocol: %d Beta Seeds on the SBO server.',state.seeds)
    end
    function self.shop()
        local list,why=offers()
        if not list then return false,why end
        if #list==0 then return true,'Survival Protocol: the reward list is empty' end
        local rows={}
        for _,of in ipairs(list) do
            local st=of.owned and ' owned' or not of.price and ' not for sale' or of.locked and ' locked'
                or #of.missing>0 and ' needs '..table.concat(of.missing_names,', ') or ''
            rows[#rows+1]=string.format('%d %s (tier %d)%s%s',of.n,of.name,of.tier,of.price and ' '..of.price or '',st)
        end
        return true,table.concat(rows,'\n')
    end
    -- sbo sp buy <n|id> and the menus' buy: the server's purchase. True once asked (its answer is a notice), or false
    -- and why.
    function self.buy(n)
        local id,why=self.ids()
        if not id then return false,why end
        local list,lw=offers()
        if not list then return false,lw end
        local of=list[n]
        for _,x in ipairs(list) do if x.id==n then of=x end end
        if not of then return false,'no reward '..tostring(n)..' in sbo sp shop ('..#list..' listed)' end
        local ok,cw=Shop.check(of,state.seeds)
        if not ok then return false,cw end
        counter=counter+1
        local idem=string.format('%s-%d-%d',id,now(),counter)
        local asked,aw=call('POST','/v1/me/sp/buy',{item=of.id,idem=idem},function(status,v)
            if status==200 and type(v)=='table' and int(v.seeds) and type(v.owned)=='table' then
                if state then
                    state.seeds,state.owned=int(v.seeds),{}
                    for _,item in ipairs(v.owned) do
                        if type(item)=='string' and item:match('^[%w_-]+$') then state.owned[#state.owned+1]=item end
                    end
                    publish()
                end
                o.log('bought '..of.id..' on the SBO server: '..int(v.seeds)..' Beta Seeds left')
                o.tell(function(w) return w.sp.online.bought:format(of.name,int(v.seeds)) end)
            else
                local w=status==0 and 'no answer' or word(v) or 'http '..status
                o.log('buy '..of.id..': the SBO server refused it ('..w..')')
                o.tell(function(t) return t.sp.online.buy_refused:format(w) end)
            end
        end)
        if not asked then return false,aw end
        return true,string.format('Survival Protocol: %s is asked of the SBO server for %d Beta Seeds',of.name,of.price)
    end
    return self
end

return Online
