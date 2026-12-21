-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- A bug report for the SBO server (SBO-Server docs/api.md, "POST /v1/bug-reports"): preview() reads the end of each log
-- the server knows, cleans it (online/bugreport/clean.lua) and keeps the JSON body that she sees; send() writes that
-- body to Report.FILE and asks online.entry's API client for the POST, which the native part makes with the API token
-- (native/src/online/entry/api.h takes the body from that file); last() is the last result in her words; last_run()
-- says how the game's last run ended. Nothing leaves before send(). Log lines start with [SBO][BR].
local Clean=require('online.bugreport.clean')
local Report={}
Report.FILE='sbo-bug-report.json' -- native/src/online/entry/api.h's kReportFile, beside sbo-request.txt.
Report.PATH='/v1/bug-reports'
Report.MAX=2097152 -- The JSON body's 2 MiB (SBO-Server api/src/bugs.ts, MAX_BYTES; api.h's kMaxReportBody).
Report.WORDS=2000 -- Her description's characters at most.
Report.WAIT=70 -- s: online/entry/api.lua's WAIT and a margin. A call its flow forgot never answers.
Report.REASONS={'crash','visual','connection','coop','online','other'} -- SBO-Server's bug_report_reasons.
-- The Stellar Blade version SBO is made for: Steam build 26123051 (AGENTS.md). The report's versions line names it.
Report.GAME='1.5.0'
-- SBO-Server's bug_log_names, in the order a report lists them. UE4SS.log is in UE4SS's folder, the others in ours.
Report.LOGS={'UE4SS.log','sbo-link.log','sbo-link.old.log','sbo-fight.log','sbo-quests.log','sbo-report.txt'}
-- The server's error words and the player's word each one gets (T.<language>.bugreport). Another word, or none,
-- gets refused with the status.
Report.CODES={https_required='bad_request',bad_request='bad_request',too_large='bad_request',bad_text='bad_text',
    bad_token='signed_out',banned='banned',daily_limit='daily_limit',storage_full='storage_full',
    server_error='server_error',too_slow='too_slow',report_in_progress='report_in_progress',
    rate_limited='rate_limited',share_full='share_full',not_found='not_found'}

local function reason_known(r)
    for _,k in ipairs(Report.REASONS) do if k==r then return true end end
    return false
end

-- text from byte at on, from its first UTF-8 character's start: no character is cut.
local function from(text,at) return (text:sub(at):gsub('^[\128-\191]+','')) end
-- The file's size and its last max bytes, cut to begin after a line end when the file is longer (so no line and no
-- UTF-8 character is cut). A kept end with no line end in it (one line longer than max) keeps its end from a
-- character's start. nil when it cannot be opened.
function Report.read(path,max)
    local f=path and io.open(path,'rb')
    if not f then return nil end
    local size=f:seek('end')
    local take=math.min(size or 0,max)
    f:seek('set',size-take)
    local text=f:read(take) or ''
    f:close()
    if take<size then
        local nl=text:find('\n',1,true)
        text=nl and text:sub(nl+1) or from(text,1)
    end
    return text,size
end

-- text without the shortest start whose JSON takes at least excess bytes (Clean.json: a quote, a backslash, a line
-- feed or a tab takes two), from a character's start: a line with no line end in it, fitted.
local function cut(text,excess)
    local at=1
    while excess>0 do
        local e=text:find('["\\\n\t]',at)
        local run=(e or #text+1)-at
        if run>=excess then return from(text,at+excess) end
        if not e then return '' end
        excess,at=excess-run-2,e+1
    end
    return from(text,at)
end

-- The JSON body of reason, her words and the logs ({name, text} each).
function Report.body(reason,words,logs)
    local parts={}
    for i,l in ipairs(logs) do parts[i]='{"name":'..Clean.json(l.name)..',"text":'..Clean.json(l.text)..'}' end
    return '{"reason":'..Clean.json(reason)..',"description":'..Clean.json(words)..',"logs":['
        ..table.concat(parts,',')..']}'
end

-- The logs that exist and are not empty, each {name, text, size (on disk), whole (true when nothing was left out)},
-- their texts cleaned, in Report.LOGS's order, with a body that fits max bytes. The small logs are read first and
-- whole, so the room they leave goes to the large ones; a body still too long (the JSON escapes) loses the start of its
-- largest log, from a line end.
function Report.collect(where,reason,words,max)
    local found={}
    for _,name in ipairs(Report.LOGS) do
        local f=where(name) and io.open(where(name),'rb')
        local size=f and f:seek('end')
        if f then f:close() end
        if size and size>0 then found[#found+1]={name=name,size=size,text=''} end
    end
    local order={}
    for i,l in ipairs(found) do order[i]=l end
    table.sort(order,function(a,b) return a.size<b.size end)
    local room=max-#Report.body(reason,words,found)
    for i,l in ipairs(order) do
        local raw=Report.read(where(l.name),math.max(0,room//(#order-i+1))) or ''
        room=room-#raw
        l.whole=#raw==l.size
        l.text=Clean.all(raw)
    end
    local body=Report.body(reason,words,found)
    while #body>max do
        local big=order[1]
        for _,l in ipairs(order) do if #l.text>#big.text then big=l end end
        if not big or big.text=='' then break end -- Her words and the names alone never pass max.
        -- Each byte taken out shortens the body by one or two bytes: once the excess is out, it fits. A text with no
        -- line end past the excess loses only the start whose JSON is the excess (cut).
        local nl=big.text:find('\n',#body-max,true)
        big.text,big.whole=nl and big.text:sub(nl+1) or cut(big.text,#body-max),false
        body=Report.body(reason,words,found)
    end
    return found,body
end

-- How the game's last run ended, from the last line of sbo-link.old.log (at its start the native part moves the
-- last run's sbo-link.log there; its DllMain writes "worker stopped: process exit" at a process exit, with
-- " (after a fault)" once the native part had faulted): 'exit', 'fault' or 'cut' (no such line: the process ended
-- without it, as a crash, a kill or a power cut do); nil with no sbo-link.old.log.
function Report.ended(path)
    local text=Report.read(path,512)
    if not text then return nil end
    local last=text:match('([^\r\n]+)[\r\n]*$') or ''
    if last:find('worker stopped: process exit (after a fault)',1,true) then return 'fault' end
    if last:find('worker stopped: process exit',1,true) then return 'exit' end
    return 'cut'
end

-- The state word of the first auth= line of a status text (its copy of online/notices/notices.lua's signed, which
-- reads ok alone), or nil.
local function auth_state(status)
    local line=('\n'..(status or '')):match('\nauth=([^\r\n]*)')
    return line and (line:match('^local (.*)$') or line):match('^(%a+)')
end

-- The line the first log sent starts with: SBO's version and the game's it is made for. The server takes no other
-- field, so the versions go in a log's text.
function Report.versions(version) return '[SBO bug report] SBO '..tostring(version)..', made for Stellar Blade '
    ..Report.GAME..' (Steam build 26123051)\n' end

-- o: where(name) the path of a log of Report.LOGS, nil without a folder; api() online.entry's entry_api ({call, busy,
-- ready}) or nil while that module is off; status() the status text or nil; title() true while the title shows;
-- write(name, text) a whole file beside sbo-request.txt (true when written); remove(name); words() the language
-- table; tell(build) a notice (build(words) gives it); clock() in s; log(line); version: SBO's (main.lua's VERSION).
function Report.new(o)
    local self={}
    local pending=nil -- {body=, logs=} of the last preview, until it is sent.
    local last=nil -- {state=, key=, arg=, at=}: the last send.
    -- The words of a result r in words w.
    local function said(w,r)
        local t=w.bugreport
        if r.key=='bad_text' then return t.bad_text:format(r.arg=='description' and t.your_words or r.arg) end
        if r.arg~=nil then return t[r.key]:format(r.arg) end
        return t[r.key]
    end
    -- The body's file and the temporary file core/link.lua's write leaves beside it when its rename fails.
    local function clear()
        o.remove(Report.FILE)
        o.remove(Report.FILE..'.tmp')
    end
    local function finish(state,key,arg)
        clear() -- Taken by the native part, unless it refused the call first.
        last={state=state,key=key,arg=arg,at=o.clock()}
        o.log('bug report: '..state..': '..key..(arg~=nil and ' '..tostring(arg) or ''))
        local r=last
        o.tell(function(w) return said(w,r) end)
    end
    -- A send whose call its flow forgot (the Online flow opened and closed meanwhile) never answers: no answer.
    local function expire()
        if last and last.state=='sending' and o.clock()-last.at>=Report.WAIT then finish('failed','no_answer') end
    end
    local function answered(status,v)
        local e=type(v)=='table' and v.error or nil
        if status==200 and type(v)=='table' and math.tointeger(v.report) then
            return finish('sent','sent',math.tointeger(v.report))
        end
        if status==0 then
            local state=auth_state(o.status())
            if state=='banned' then return finish('failed','banned') end
            if state=='integrity' or state=='update' or state=='expired' then return finish('failed','signed_out') end
            return finish('failed','no_answer')
        end
        local key=Report.CODES[e]
        if key=='daily_limit' then
            return finish('failed',key,math.max(1,math.ceil((tonumber(v.retry_after) or 0)/3600)))
        end
        -- retry_after: the seconds to the next UTC hour, said in minutes rounded up.
        if key=='rate_limited' then
            return finish('failed',key,math.max(1,math.ceil((tonumber(v.retry_after) or 0)/60)))
        end
        if key=='bad_text' then return finish('failed',key,tostring(v.field)) end
        if key then return finish('failed',key) end
        return finish('failed','refused',status)
    end
    -- The report of reason (one of Report.REASONS) and her words (cut to Report.WORDS characters), cleaned, ready to
    -- send: {reason, description, logs ({name, text, bytes, size, whole} each: bytes the text's, size the file's),
    -- bytes (the body's), missing (the names of Report.LOGS not sent: no file or an empty one)}. The first log's text
    -- starts with the versions line (Report.versions). nil and why (English, for the console) for another reason. It
    -- replaces
    -- the last preview not sent.
    function self.preview(reason,description)
        if not reason_known(reason) then return nil,'the reason is not one of '..table.concat(Report.REASONS,', ') end
        local words=Clean.all(type(description)=='string' and description or '')
        local cut=utf8.offset(words,Report.WORDS+1)
        if cut then words=words:sub(1,cut-1) end
        local head=Clean.text(Report.versions(o.version))
        local logs,body=Report.collect(o.where,reason,words,Report.MAX-#Clean.json(head))
        if logs[1] then
            logs[1].text=head..logs[1].text
            body=Report.body(reason,words,logs)
        end
        local out,sent={reason=reason,description=words,logs={},bytes=#body,missing={}},{}
        for i,l in ipairs(logs) do
            out.logs[i]={name=l.name,text=l.text,bytes=#l.text,size=l.size,whole=l.whole}
            sent[l.name]=true
        end
        for _,name in ipairs(Report.LOGS) do if not sent[name] then out.missing[#out.missing+1]=name end end
        pending={body=body,logs=#logs}
        return out
    end
    -- The last preview to the SBO server: true and her word for sending, or false and her word why not. The answer
    -- comes later as a notice and in last().
    function self.send()
        local w=o.words().bugreport
        if not pending then return false,w.nothing end
        expire()
        if last and last.state=='sending' then return false,w.busy end
        local api=o.api()
        if type(api)~='table' then return false,w.unavailable end
        if o.title() then return false,w.title end
        if auth_state(o.status())=='banned' then return false,w.banned end
        if api.ready()~=true then return false,w.not_ready end -- The Online flow open or loading.
        if api.busy()==true then return false,w.busy end
        if not o.write(Report.FILE,pending.body) then
            clear()
            o.log('bug report: '..Report.FILE..' could not be written')
            return false,w.failed
        end
        local asked,why=api.call('POST',Report.PATH,nil,answered)
        if not asked then
            clear()
            o.log('bug report: not asked: '..tostring(why))
            return false,w.failed
        end
        o.log('bug report: sending '..#pending.body..' bytes, '..pending.logs..' logs')
        pending,last=nil,{state='sending',key='sending',at=o.clock()}
        return true,w.sending
    end
    -- The last send: {state ('sending', 'sent' or 'failed'), text (her words now), report (its number once sent)}, or
    -- nil before the first.
    function self.last()
        expire()
        if not last then return nil end
        return {state=last.state,text=said(o.words(),last),report=last.state=='sent' and last.arg or nil}
    end
    -- How the game's last run ended (Report.ended), read each time.
    function self.last_run() return Report.ended(o.where('sbo-link.old.log')) end
    function self.pending() return pending~=nil end
    clear() -- One an earlier Lua load left (the game ended while it waited), or its temporary file.
    return self
end
return Report
