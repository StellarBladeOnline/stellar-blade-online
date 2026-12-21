-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/bugreport/report.lua over real files: the preview reads only the server's six logs, a small one whole and a
-- large one's end from a line start, each cleaned (no control, no user name, no chat line), with a body that is the
-- JSON she saw and never over 2 MiB, even when every byte needs an escape; a kept end with no line end in it (one
-- line longer than the room) keeps its end from a character's start, read and fitted; the preview's first log
-- starts with the versions line; her words are cleaned and cut at 2000 characters; another reason is refused. The
-- send: refused with her word with no preview, with online.entry off, at the title, for a known ban, while the client
-- is not ready (its own word) or busy, when the file cannot be written or the call is refused (the file and its
-- temporary file then removed, as at each load); else the body written to sbo-bug-report.json and POST
-- /v1/bug-reports asked with no body. Every answer of docs/api.md (SBO-Server) becomes its word (the number, the
-- hours of daily_limit's retry_after, the minutes of rate_limited's, the field of bad_text), a notice and last();
-- storage_full names no day; no answer reads the sign-in's state; a call never answered ends as no answer. last_run()
-- reads the end of sbo-link.old.log. Every language has each word within the feed's 200 bytes with its longest value;
-- no
-- English word joins two clauses with ", and" or ", but".
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Report=require('online.bugreport.report')
local T=require('ui.text')

local paths={} -- Log name to a temporary file.
local function put(name,text)
    paths[name]=paths[name] or os.tmpname()
    local f=assert(io.open(paths[name],'wb'))
    f:write(text)
    f:close()
end
local function where(name) return paths[name] end

-- Collection: a small log whole, a large one's end, a missing one and an empty one left out, the order kept.
put('UE4SS.log',('[12:00:00] [SBO] line of UE4SS\n'):rep(100000)) -- 3.1 MB
put('sbo-link.log','2026-12-21T10:00:00.000Z #1 realm chat say Ann: secret\r\n'
    ..'C:\\Users\\Jane Doe\\AppData\x1b[31m\r\nend\r\n')
put('sbo-quests.log','')
local logs,body=Report.collect(where,'crash','',Report.MAX)
assert(#logs==2 and logs[1].name=='UE4SS.log' and logs[2].name=='sbo-link.log')
assert(logs[2].whole and logs[2].text=='C:\\Users\\<user>\\AppData\nend\n' and logs[2].size==93)
assert(not logs[1].whole and logs[1].size==3100000 and #body<=Report.MAX and #body>Report.MAX*0.99)
assert(logs[1].text:sub(1,11)=='[12:00:00] ' and logs[1].text:sub(-1)=='\n') -- Whole lines, its end kept.
-- The JSON she saw, in the server's shape: these three fields, each log a name and a text.
assert(body==Report.body('crash','',logs))
local head,tail='{"reason":"crash","description":"","logs":[{"name":"UE4SS.log","text":"[12:00:00] ',
    '\\n"},{"name":"sbo-link.log","text":"C:\\\\Users\\\\<user>\\\\AppData\\nend\\n"}]}'
assert(body:sub(1,#head)==head and body:sub(-#tail)==tail,body:sub(-#tail))
-- Every byte an escape: the body still fits.
put('UE4SS.log',('"\\\t\n'):rep(700000))
put('sbo-fight.log',('\\'):rep(300000)..'\n')
logs,body=Report.collect(where,'other','',Report.MAX)
assert(#body<=Report.MAX and #logs==3 and logs[3].name=='sbo-fight.log' and body==Report.body('other','',logs))
-- A file not on the server's list is never read.
put('sbo-say.txt','typed chat')
logs=Report.collect(where,'other','',Report.MAX)
for _,l in ipairs(logs) do assert(l.name~='sbo-say.txt') end
-- The cap itself: a smaller one is kept the same way.
put('UE4SS.log',('abcdefghi\n'):rep(1000))
put('sbo-fight.log','') -- One line of 300001 bytes: cut from a line start, it would go whole.
logs,body=Report.collect(where,'other','',5000)
assert(#body<=5000 and #body>4900,#body)
-- One line longer than the room, its end kept from a character's start: read, then fitted to the cap.
put('UE4SS.log','')
put('sbo-link.log','')
put('sbo-fight.log',('é'):rep(3000)) -- 6000 bytes, no line end.
logs,body=Report.collect(where,'other','',5000)
assert(#logs==1 and logs[1].name=='sbo-fight.log' and not logs[1].whole and #body<=5000 and #body>4900,#body)
assert(utf8.len(logs[1].text) and logs[1].text:sub(1,2)=='é','Its end, from a character\'s start')
local text=Report.read(where('sbo-fight.log'),4001)
assert(#text==4000 and utf8.len(text)==2000,'A cut character left out')
-- Every byte an escape, no line end: the fit keeps as much of the end as fits.
put('sbo-fight.log',('\\'):rep(6000))
logs,body=Report.collect(where,'other','',5000)
assert(#logs==1 and #body<=5000 and #body>4990 and #logs[1].text>2400,#body..' '..#logs[1].text)
put('sbo-fight.log','')
put('sbo-link.log','end\n')

-- The module, with a fake client.
local clock,told,written,removed,log,n=0,{},{},{},{},0
local state='auth=ok 0 0 0'
local api={ready=function() return true end,busy=function() return false end}
local calls={}
function api.call(verb,path,b,done)
    calls[#calls+1]={verb=verb,path=path,body=b,done=done}
    return true
end
local on={api=true,title=false,write=true}
local r=Report.new({where=where,api=function() return on.api and api or nil end,status=function() return state end,
    title=function() return on.title end,
    write=function(name,text) if not on.write then return false end written[name]=text; return true end,
    remove=function(name) removed[#removed+1]=name end,words=function() return T.en end,
    tell=function(build) told[#told+1]=build(T.en) end,clock=function() return clock end,
    log=function(line) log[#log+1]=line end,version='test-1'})
-- One left by an earlier load and the temporary file of a write whose rename failed.
assert(removed[1]=='sbo-bug-report.json' and removed[2]=='sbo-bug-report.json.tmp')
local w=T.en.bugreport
local ok,why=r.send()
assert(not ok and why==w.nothing)
assert(r.preview('bad')==nil and select(2,r.preview('bad')):find('crash, visual, connection, coop, online, other'))
put('UE4SS.log','[SBO] one line\n')
local p=r.preview('visual','  The map\r\n froze \27[2J at C:\\Users\\Ann\\x '..('é'):rep(2100))
assert(p.reason=='visual' and utf8.len(p.description)==2000 and p.description:sub(1,23)=='  The map\n froze  at C:')
assert(p.description:find('C:\\Users\\<user>\\x',1,true))
local head='[SBO bug report] SBO test-1, made for Stellar Blade 1.5.0 (Steam build 26123051)\n'
assert(Report.versions('test-1')==head and p.logs[1].text==head..'[SBO] one line\n')
assert(p.logs[1].name=='UE4SS.log' and p.logs[1].bytes==#head+15 and p.logs[1].whole and p.logs[1].size==15)
assert(table.concat(p.missing,',')=='sbo-link.old.log,sbo-fight.log,sbo-quests.log,sbo-report.txt')
assert(#p.logs==2 and p.logs[2].name=='sbo-link.log' and p.bytes==#Report.body('visual',p.description,p.logs))

-- Each refusal before the call, with her word.
on.api=false; ok,why=r.send(); assert(not ok and why==w.unavailable); on.api=true
on.title=true; ok,why=r.send(); assert(not ok and why==w.title); on.title=false
state='auth=banned 1 0 0 cheating'; ok,why=r.send(); assert(not ok and why==w.banned); state='auth=local ok 0 0 0'
api.ready=function() return false end; ok,why=r.send(); assert(not ok and why==w.not_ready and w.not_ready~=w.busy)
api.ready=function() return true end; api.busy=function() return true end
ok,why=r.send(); assert(not ok and why==w.busy); api.busy=function() return false end
removed={}
on.write=false; ok,why=r.send(); assert(not ok and why==w.failed and #calls==0); on.write=true
assert(removed[1]=='sbo-bug-report.json' and removed[2]=='sbo-bug-report.json.tmp','A failed write: both removed')
local call=api.call
api.call=function() return false,'a call runs' end
removed={}
ok,why=r.send(); assert(not ok and why==w.failed and removed[1]=='sbo-bug-report.json'
    and removed[2]=='sbo-bug-report.json.tmp')
api.call=call
assert(r.last()==nil and #told==0)

-- The send: the previewed body in the file, the POST with no body; the answer as a word, a notice and last().
ok,why=r.send()
assert(ok and why==w.sending and #calls==1 and calls[1].verb=='POST' and calls[1].path=='/v1/bug-reports')
assert(calls[1].body==nil and written['sbo-bug-report.json']==Report.body('visual',p.description,p.logs))
assert(r.last().state=='sending' and r.last().text==w.sending)
ok,why=r.send(); assert(not ok and why==w.nothing) -- Sent once: a second send needs a new preview.
removed={}
calls[1].done(200,{report=12})
assert(told[1]=='Bug report 12 sent. Thank you.' and removed[1]=='sbo-bug-report.json')
assert(r.last().state=='sent' and r.last().report==12 and r.last().text==told[1])
-- Each other answer.
local function answer(status,v)
    r.preview('other','x')
    assert(r.send())
    calls[#calls].done(status,v)
    return r.last()
end
local cases={
    {400,{error='https_required'},w.bad_request},{400,{error='bad_request'},w.bad_request},
    {400,{error='bad_text',field='description'},w.bad_text:format(w.your_words)},
    {400,{error='bad_text',field='UE4SS.log'},w.bad_text:format('UE4SS.log')},
    {401,{error='bad_token'},w.signed_out},{403,{error='banned',reason='x'},w.banned},
    {413,{error='too_large'},w.bad_request},{429,{error='daily_limit',retry_after=3601},w.daily_limit:format(2)},
    {429,{error='daily_limit',retry_after=10},w.daily_limit:format(1)},{503,{error='storage_full'},w.storage_full},
    {500,{error='server_error'},w.server_error},{502,nil,w.refused:format(502)},{200,{},w.refused:format(200)},
    {408,{error='too_slow'},w.too_slow},{409,{error='report_in_progress'},w.report_in_progress},
    {429,{error='rate_limited',retry_after=1800},w.rate_limited:format(30)},
    {429,{error='rate_limited',retry_after=61},w.rate_limited:format(2)},
    {429,{error='rate_limited',retry_after=1},w.rate_limited:format(1)},{507,{error='share_full'},w.share_full},
    {404,{error='not_found'},w.not_found},
    {0,nil,w.no_answer}}
-- The storage cap frees at the nightly prune or when staff delete reports, not on a given day.
assert(not w.storage_full:find('tomorrow',1,true),w.storage_full)
for _,c in ipairs(cases) do
    local l=answer(c[1],c[2])
    assert(l.state=='failed' and l.text==c[3] and told[#told]==c[3],c[1]..': '..l.text)
end
state='auth=banned 2 0 0 cheating'
r.preview('other','x'); state='auth=ok 0 0 0'; assert(r.send()); state='auth=banned 2 0 0 cheating'
calls[#calls].done(0,nil); assert(r.last().text==w.banned)
state='auth=update 2 0 0 0.13.0'; assert(answer(0,nil).text==w.signed_out); state='auth=ok 0 0 0'
-- A call its flow forgot: no answer after Report.WAIT.
r.preview('other','x'); assert(r.send())
clock=clock+Report.WAIT-1; assert(r.last().state=='sending')
clock=clock+1; assert(r.last().state=='failed' and r.last().text==w.no_answer)
r.preview('other','x'); assert(r.send()) -- The same, with no last() between: the next send ends it first.
clock=clock+Report.WAIT; r.preview('other','x'); n=#told
assert(r.send() and told[n+1]==w.no_answer and r.last().state=='sending')
for _,line in ipairs(log) do assert(not line:find('froze',1,true)) end -- Her words never reach the log.

-- How the last run ended.
assert(r.last_run()==nil)
put('sbo-link.old.log','x\r\n2026-12-20T12:03:49.057Z worker stopped: process exit\r\n')
assert(r.last_run()=='exit')
put('sbo-link.old.log','x\r\n2026-12-20T12:03:49.057Z worker stopped: process exit (after a fault)\r\n')
assert(r.last_run()=='fault')
put('sbo-link.old.log',('2026-12-20T12:03:46.389Z #433 gap\r\n'):rep(100))
assert(r.last_run()=='cut')

-- Every language: each word within the feed's 200 bytes with its longest value, each reason named.
for culture,t in pairs(T) do
    if type(t)=='table' and rawget(t,'bugreport') then
        for k,s in pairs(t.bugreport) do
            if type(s)=='string' then
                s=s:gsub('%%d','999999999'):gsub('%%s',k=='bad_text' and 'sbo-link.old.log' or '')
                assert(#s<=200,culture..'.'..k..': '..#s..' bytes')
                assert(#t.bugreport.bad_text:format(t.bugreport.your_words)<=200,culture)
            end
        end
        for _,id in ipairs(Report.REASONS) do assert(rawget(t.bugreport.reasons,id),culture..' '..id) end
    end
end
-- Her rule for English: no two clauses joined with ", and" or ", but".
local function plain(t,at)
    for k,v in pairs(t) do
        if type(v)=='table' then plain(v,at..k..'.')
        else assert(not v:find(', and ',1,true) and not v:find(', but ',1,true),at..k..': '..v) end
    end
end
plain(T.en.bugreport,'en.bugreport.')
for _,f in pairs(paths) do os.remove(f) end
print('bugreport_report_test ok')
