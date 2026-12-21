-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The bug report form, the approved mock ("Signaler un problème", 2026-12-21) as rows for the pause menu's Online page
-- (ui/kit/online_page.lua's report sub-page, which Help's Report a problem opens) and for the SBO menu's Help page
-- (ui/kit/hub_help.lua): a header Report a problem over Reason (a rolling row through the six reasons) and Description
-- (a text box of 2000 characters with its counter), a header What will be sent over one compact line a log with its
-- size and one for the SBO and game versions, then Send to staff with Confirm and the answer line under it. The pane
-- shows Report a problem and the mock's words; hints() gives the mock's key hints. Confirm refuses an empty
-- description with its word on the answer line, else previews again (the logs now, her words now) and sends through
-- online/bugreport/report.lua: its refusal word, or the sending words, then the report number or the word for the
-- server's answer, on the answer line. New words typed clear the answer line. A sent report empties the description,
-- unless new words were typed since.
-- While the description is typed the page's text box has the keys; the pad's words (main/input.lua's pad_event) go to
-- pad(): the first one shows the pad keyboard (online/bugreport/ui/keys.lua), at once when the press that started the
-- typing was the pad's own. D-pad moves, A presses the key, B deletes one character and ends the typing on an empty
-- description, Y types a space, Done ends it. Each typing() call while typed runs o.hold (the native part's
-- sbo_pause_typing: SB's shoulder actions do nothing on SBO's pause menu page meanwhile). Pure: no engine call.
-- tests/lua/online/bugreport/ui/form_test.lua.
local Keys=require('online.bugreport.ui.keys')
local Form={}
Form.MAX=2000 -- Characters: online/bugreport/report.lua's WORDS.
Form.ARMED=0.05 -- s: a pad word this close before the press that starts the typing shows the pad keyboard at once.
-- A log's size on its row: whole KB, at least 1.
function Form.kb(bytes) return math.max(1,math.ceil(bytes/1024)) end
-- o: {report= online/bugreport/report.lua's (preview, send, last), reasons= its REASONS, words=function() the menu's
-- language table, version= SBO's, game= the game's (Report.GAME), clock=function() s, hold=function() or nil}.
function Form.new(o)
    local self={}
    local reason,text,typing,keys=1,'',false,nil
    local shown=nil -- The last preview: the rows of What will be sent.
    local asked=false -- A send was asked since the form opened: the answer line shows the last answer.
    local said=nil -- A refusal of Confirm for the answer line: {text=, tone='bad'}.
    local quiet=false -- Words typed since the last send: the answer line is empty.
    local cleared=nil -- The report number whose description was emptied.
    local armed=-math.huge -- When the last pad word came while nothing was typed.
    local revision=0 -- Counts the pad's edits: the page draws again when it changes.
    -- A sent report empties the description, once a number; words written since that send stay.
    local function settle()
        local l=asked and o.report.last()
        if l and l.state=='sent' and l.report~=cleared then cleared,text=l.report,quiet and text or '' end
    end
    -- The form opens (the sub-page shows): a preview for the rows, nothing typed, no answer shown. true.
    -- Her words now: a change empties the answer line.
    local function set(s)
        if s~=text then text,said,quiet=s,nil,true end
    end
    function self.open()
        typing,keys,asked,said=false,nil,false,nil
        shown=o.report.preview(o.reasons[reason],text)
        return true
    end
    function self.close() typing,keys=false,nil end
    -- The answer line: {text=, tone='good'|'bad'|nil} or nil.
    local function answer()
        if said then return said end
        local l=asked and not quiet and o.report.last()
        if not l then return nil end
        return {text=l.text,tone=l.state=='sent' and 'good' or l.state=='failed' and 'bad' or nil}
    end
    -- Its sections in words w: {{id, label, rows={{id, kind, text, shown, desc, pane, info, box, said}}}}, the page's
    -- rows. The log and versions rows are compact lines (kind 'line').
    function self.sections(w)
        settle()
        local b=w.bugreport
        local f=b.form
        local function row(id,kind,label,value,more)
            local r={id=id,kind=kind,text=label,shown=value,desc=f.about,pane=f.title}
            for k,v in pairs(more or {}) do r[k]=v end
            return r
        end
        local sent={}
        for _,log in ipairs(shown and shown.logs or {}) do
            local size=(log.whole and f.kb or f.kb_end):format(Form.kb(log.bytes))
            sent[#sent+1]=row('log '..log.name,'line',log.name,size)
        end
        sent[#sent+1]=row('versions','line',f.versions,tostring(o.version)..' · '..o.game)
        sent[#sent+1]=row('send','option',f.send,f.confirm,{said=answer()})
        return {{id='report',label=f.title,rows={
                row('reason','rolling',f.reason,b.reasons[o.reasons[reason]]),
                row('description','option',f.description,'',{info=true,
                    box={text=text,hint=f.hint,count=(utf8.len(text) or #text)..'/'..Form.MAX}})}},
            {id='sent',label=f.sent,rows=sent}}
    end
    -- The mock's key hints in words w.
    function self.hints(w) return w.bugreport.form.hints end
    -- A press on row id (dir: -1 or 1, a rolling row's step): ok, a note (nil: the form's words are on its answer
    -- line) and 'type' when the description's typing starts.
    function self.press(id,dir)
        local f=o.words().bugreport.form
        if id=='reason' then
            reason=(reason-1+(dir or 1))%#o.reasons+1
            return true
        elseif id=='description' then
            typing=true
            keys=o.clock()-armed<Form.ARMED and Keys.new() or nil
            return true,nil,'type'
        elseif id=='send' then
            settle()
            said=nil
            if not text:find('%S') then said={text=f.empty,tone='bad'}; return false end
            shown=o.report.preview(o.reasons[reason],text)
            local ok,why=o.report.send()
            if not ok then said={text=why,tone='bad'}; return false end
            asked,quiet=true,false
            return true
        end
        return false -- A log row and the versions row only show.
    end
    -- The text box's text while typed: kept, cut at Form.MAX characters; the text kept.
    function self.text(s)
        local at=utf8.len(s) and utf8.offset(s,Form.MAX+1)
        set(at and s:sub(1,at-1) or s)
        return text
    end
    function self.value() return text end
    function self.typing()
        if typing and o.hold then o.hold() end
        return typing
    end
    function self.stop() typing,keys=false,nil end
    function self.revision() return revision end
    -- A pad word: true when the typing took it (the pad keyboard), false when it goes on to the page.
    function self.pad(word)
        if not typing then armed=o.clock(); return false end
        if word~='up' and word~='down' and word~='left' and word~='right' and word~='select' and word~='back'
            and word~='refresh' then return false end
        revision=revision+1
        if not keys then keys=Keys.new(); return true end -- The first pad word shows the keyboard.
        if word=='refresh' then set(Keys.type(text,' '))
        elseif word=='back' then
            if text=='' then typing,keys=false,nil else set(Keys.delete(text)) end
        elseif word=='select' then
            local what,ch=keys.press()
            if what=='type' then set(Keys.type(text,ch))
            elseif what=='delete' then set(Keys.delete(text))
            elseif what=='done' then typing,keys=false,nil end
        else keys.move(word) end
        return true
    end
    -- The pad keyboard while it shows: {rows={{label, ...}, ...}, row=, col=}; nil otherwise.
    function self.keys()
        if not keys then return nil end
        local w=o.words()
        local k=w.chat.keys
        local row,col,pg=keys.at()
        local out={rows={},row=row,col=col}
        for r,list in ipairs(keys.rows()) do
            out.rows[r]={}
            for c,key in ipairs(list) do
                out.rows[r][c]=utf8.len(key)==1 and key or key=='accents' and (pg=='accents' and k.letters or k.accents)
                    or key=='done' and w.bugreport.form.done or k[key]
            end
        end
        return out
    end
    return self
end
-- The notice at the launch after a cut run (o.run: Report's last_run, 'cut'), once a Lua load, as soon as o.ready()
-- holds (a world with our HUD): o.tell(build) says it, o.log(line) logs it. Each call answers true once nothing is due
-- any more (said, or no cut run), so a loop can stop.
function Form.crash(o)
    local due=o.run()=='cut'
    return function()
        if not due then return true end
        if not o.ready() then return false end
        due=false
        o.log('bug report: the last run ended without the native part\'s exit line; the notice offers the form')
        o.tell(function(w) return w.bugreport.crash end)
        return true
    end
end
return Form
