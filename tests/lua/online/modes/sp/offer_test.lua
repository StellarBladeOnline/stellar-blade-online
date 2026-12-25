-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/coop.lua on a host and on a guest over one fake link, with the guest's own run/run.lua and
-- economy/online.lua on a fake native part and a fake SBO server: an offer whose start is refused twice is accepted at
-- the third try, one result is posted for the run, she never plays it a second time. A guest who gives up while she
-- waits posts one result too and is not offered the run again.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
package.loaded.UEHelpers={}
local C=require('online.modes.sp.coop')
local Run=require('online.modes.sp.run.run')
local Online=require('online.modes.sp.economy.online')
local T=require('ui.text').en

local function files(disk)
    return {read=function(p) return disk[p] end,write=function(p,t) disk[p]=t return true end,
        remove=function(p) if disk[p]==nil then return nil,'no file',2 end disk[p]=nil return true end,
        rename=function(a,b) disk[b],disk[a]=disk[a],nil return true end}
end
-- The guest 22 of host 11's Online run sp-5, tier 1.
local function session()
    local w={now=0,asks=0,told={},results={},joins=0,sent={}}
    local inbox={['11']={},['22']={}}
    local function link(me,other,mode)
        return {mode=function() return mode end,friend=function() return 'Ada',true end,
            host=function() return {id='11'} end,members=function() return {{id=other,linked=true,slot=0}} end,
            mode_line=function(word,text)
                w.sent[#w.sent+1]=me..' '..word..' '..text
                local box=inbox[other]
                box[word]=box[word] or {}
                table.insert(box[word],{from=me,text=text})
                return true
            end,
            take_mode=function(word) local t=inbox[me][word] or {} inbox[me][word]=nil return t end}
    end
    w.host_trip={phase='run',tier=1,run='sp-5',online=true,guest='22'}
    local host=C.new({link=link('11','22','host'),files=files({}),folder='HF',sp_folder='HS',me=function() return '11' end,
        run={state=function() return w.host_trip end}})
    w.disk={}
    local fs=files(w.disk)
    local function status()
        return 'mod=x steamid=22\nslot=online index=0\n'..string.format('sprun=start asks=%d why=%s tier=1 saved=0 start=%s '
            ..'arrived=0 back=- returned=%s left=0 ended=none newest=0 slot=0 held=0\n',w.asks,w.why or 'none',
            w.why=='none' and '1' or '-',w.home and '1' or '0')
    end
    local run
    local function log(m) w[#w+1]=m end
    local economy=Online.new({files=fs,folder='F',sp_folder='S',status=status,log=log,now=function() return 1 end,
        clock=function() return w.now end,tell=function(b) w.told[#w.told+1]=b(T) end,
        trip=function() return run.state().phase~='idle' end,
        api=function() return {null='null',busy=function() return w.answer~=nil end,ready=function() return true end,
            character=function() return 'c' end,
            call=function(_,url,body,answer) -- Answered at the next pass.
                local function done(...) local a=table.pack(...) w.answer=function() answer(table.unpack(a,1,a.n)) end end
                if url:find('/join$') then
                    w.joins=w.joins+1
                    if w.late then done(410,{error='late'}) else done(200,{run='sp-5',tier=1,open=true}) end
                elseif url:find('/result$') then
                    w.results[#w.results+1]=url:match('(sp%-%d+)')..' '..body.ended..' '..body.waves
                    done(200,{verdict='ok',paid=0,held=0,seeds=0,unlocked={}})
                else done(200,{seeds=0,tiers={{tier=1,open=true,clears=0,subwins=0,best=0}},owned={}}) end
                return true
            end} end,
        local_={tiers=function() return {{tier=1,open=true,stage='BC_RL_D1',name='One'}} end,
            installed=function() return true end,paid_up=function() return true end,
            ended=function(id) local r=w.disk['S\\sbo-result.txt'] return r and r:find('run='..id,1,true) and 'left' or nil end,
            unrequest=function() w.disk['F\\sbo-sp-request.txt']=nil return true end}})
    local function served() local a=w.answer w.answer=nil if a then a() end end
    economy.tick() served() -- The server's tiers.
    run=Run.new({status=status,mode=function() return 'guest' end,slot=function() return true end,off=function() end,
        tables=function() end,me=function() end,online=function() return true end,home=function() return true end,
        log=log,clock=function() return w.now end,tell=function(b) w.told[#w.told+1]=b(T) end,economy=economy,
        ask=function(line)
            if line:find('^sprun start') then
                assert(w.disk['F\\sbo-sp-request.txt'],'sprun start with no request on disk')
                w.asks,w.why=w.asks+1,table.remove(w.answers,1)
            elseif line=='sprun back' then w.asks,w.home=w.asks+1,true end
            return true
        end})
    local guest
    function w.load() -- The guest's relay of a new Lua load.
        guest=C.new({link=link('22','11','guest'),files=fs,folder='F',sp_folder='S',run=run,me=economy.ids,
            done=economy.done,tell=function(b) w.told[#w.told+1]=b(T) end,log=log,after=run.tick})
    end
    w.load()
    w.run=run
    function w.pass(seconds)
        for _=1,seconds*4 do w.now=w.now+0.25 served() if not w.host_loads then host.tick() end guest.tick() end
    end
    return w
end
local function count(list,what)
    local n=0
    for _,l in ipairs(list) do if l==what then n=n+1 end end
    return n
end

local w=session()
w.answers={'theater','theater','none'}
w.pass(1.5)
assert(w.run.state().wait=='theater' and #w.results==0 and w.disk['F\\sbo-sp-request.txt']==nil,table.concat(w,'\n'))
w.pass(5)
assert(w.run.state().phase=='run' and #w.answers==0 and w.joins==1,table.concat(w,'\n'))
assert(count(w.told,T.sp.start.wait_theater)==1 and #w.results==0,table.concat(w.told,'\n'))
assert(count(w.sent,'22 spstate sp-5 wait theater')==1 and count(w.sent,'22 spstate sp-5 coming')==2)
-- She plays from wave 4 on, leaves in wave 6 and comes home. Her one result is SP's.
w.disk['S\\sbo-wave.txt']='run=sp-5 wave=6 seq=3 state=run joined=4\n'
w.pass(3)
assert(count(w.sent,'22 spstate sp-5 play')==1)
w.disk['S\\sbo-wave.txt']='run=sp-5 wave=6 seq=3 state=end joined=4\n'
w.disk['S\\sbo-result.txt']='version=1\nrun=sp-5\nsteamid=22\nslot=0\ntier=1\nwaves=6\nsubboss=0\nfinal=0\nended=left\n'
    ..'role=guest\nopen=1\njoined=4\n'
w.pass(40)
assert(w.run.state().phase=='idle' and #w.results==1 and w.results[1]=='sp-5 left 6',table.concat(w.results,', '))
assert(w.joins==1 and count(w.sent,'22 spstate sp-5 no')==1)
-- An offer all the same (the host's Lua load is new): no join, no trip, the word again.
w.host_trip={phase='idle'} w.pass(1)
w.host_trip={phase='run',tier=1,run='sp-5',online=true,guest='22'} w.pass(5)
assert(w.joins==1 and w.run.state().phase=='idle' and #w.results==1 and count(w.sent,'22 spstate sp-5 no')==2)
-- The same after her own Lua reload: the outbox names the run.
w.load()
w.host_trip={phase='idle'} w.pass(1)
w.host_trip={phase='run',tier=1,run='sp-5',online=true,guest='22'} w.pass(5)
assert(w.joins==1 and w.run.state().phase=='idle' and count(w.sent,'22 spstate sp-5 no')==3)

-- The host loads the arena right after his first offer: none of his passes runs for 30 s while she waits in photo mode.
-- She keeps her trip and gets in once she closes it.
w=session()
w.answers={}
for i=1,60 do w.answers[i]='photo' end
w.pass(0.5)
w.host_loads=true
w.pass(30)
assert(w.run.state().wait=='photo' and #w.results==0 and count(w.told,T.sp.start.over)==0,table.concat(w,'\n'))
w.host_loads,w.answers=false,{'none'}
w.pass(6)
assert(w.run.state().phase=='run' and #w.answers==0 and #w.results==0,table.concat(w,'\n'))

-- The host's door closes while she waits: C.SILENT passes later her trip ends, with one result.
w=session()
w.answers={}
for i=1,60 do w.answers[i]='photo' end
w.pass(6)
assert(w.run.state().wait=='photo' and #w.results==0)
w.host_trip={phase='back'}
w.pass(C.SILENT/4-3)
assert(w.run.state().phase=='start')
w.pass(8)
assert(w.run.state().phase=='idle' and #w.results==1 and w.results[1]=='sp-5 left 0',table.concat(w.results,', '))
assert(count(w.told,T.sp.start.over)==1,table.concat(w.told,'\n'))
-- late: the host's result is in. She reads once that the run is over, not the server's word. No result, no second join.
w=session()
w.late,w.answers=true,{}
w.pass(20)
assert(w.run.state().phase=='idle' and w.joins==1 and #w.results==0,table.concat(w,'\n'))
assert(#w.told==1 and w.told[1]==T.sp.start.over and count(w.sent,'22 spstate sp-5 no')==1,table.concat(w.told,'\n'))
print('sp_offer_test ok')
