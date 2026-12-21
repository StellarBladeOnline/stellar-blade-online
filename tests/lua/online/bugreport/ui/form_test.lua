-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/bugreport/ui/form.lua over a fake report: the rows of her mock in order (Report a problem over Reason and
-- Description with its counter, What will be sent over one row a log with its size, whole or its end, the versions and
-- Send to staff with Confirm), each with Report a problem and the mock's words in the pane; Reason rolls through the
-- six reasons both ways and wraps; the log and versions rows only show; Confirm refuses an empty or blank description
-- with its word and sends nothing; else it previews again with the reason and the words now, then sends: the report's
-- refusal word in the pane, or the answer above the mock's words once it comes (the report number), and a sent
-- report empties the description once; the text box's text is kept cut at 2000 characters; the typing starts on
-- Description, with the pad keyboard at once when a pad word came just before, else at the first pad word; the pad
-- keyboard moves, types, deletes, types a space with Y, ends on Done or on B with nothing typed, leaves the words it
-- does not take to the page and counts each edit; no pad word is taken while nothing is typed. The crash notice: said
-- once after a cut run as soon as a world shows, never after an exit or with no old log.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local T=require('ui.text')
local Form=require('online.bugreport.ui.form')
local REASONS=require('online.bugreport.report').REASONS
local w=T.en
local f=w.bugreport.form

local previews,sends,last,send_ok,send_why={},0,nil,true,nil
local report={last=function() return last end,
    preview=function(reason,text)
        previews[#previews+1]=reason..'|'..text
        return {logs={{name='UE4SS.log',bytes=421000,whole=false},{name='sbo-link.log',bytes=10,whole=true}}}
    end,
    send=function()
        sends=sends+1
        if send_ok then last={state='sending',text=w.bugreport.sending} end
        return send_ok,send_ok and w.bugreport.sending or send_why
    end}
local clock=10
local form=Form.new({report=report,reasons=REASONS,words=function() return w end,version='test-1',game='1.5.0',
    clock=function() return clock end})
assert(form.open()==true and previews[1]=='crash|','The open previews: the first reason, no words yet')

-- The rows of the mock, in order.
local function rows()
    local out={}
    for _,sec in ipairs(form.sections(w)) do
        out[#out+1]='# '..sec.label
        for _,r in ipairs(sec.rows) do
            out[#out+1]=r.id..'|'..r.kind..'|'..r.text..'|'..r.shown..(r.info and '|info' or '')
            assert(r.pane==f.title,'The pane\'s title: '..r.id)
        end
    end
    return table.concat(out,'\n')
end
assert(rows()==table.concat({'# Report a problem','reason|rolling|Reason|Crash','description|option|Description||info',
    '# What will be sent','log UE4SS.log|option|UE4SS.log|412 KB, the end of the file|info',
    'log sbo-link.log|option|sbo-link.log|1 KB|info','versions|option|SBO and game versions|test-1 · 1.5.0|info',
    'send|option|Send to staff|Confirm'},'\n'),rows())
local secs=form.sections(w)
local box=secs[1].rows[2].box
assert(box.text=='' and box.count=='0/2000' and box.hint==f.hint and secs[1].rows[1].desc==f.about)

-- Reason rolls both ways and wraps; the rows that only show refuse.
for _,want in ipairs({'Visual bug','Connection','Coop','Online','Other','Crash'}) do
    assert(form.press('reason',1)==true and form.sections(w)[1].rows[1].shown==want,want)
end
assert(form.press('reason',-1) and form.sections(w)[1].rows[1].shown=='Other','Left from the first: the last')
form.press('reason',1)
assert(form.press('log UE4SS.log',1)==false and form.press('versions',1)==false and sends==0)

-- Confirm with nothing written: refused with its word, nothing previewed or sent.
local ok,note=form.press('send',1)
assert(not ok and note==f.empty and sends==0 and #previews==1)
form.text('  \n\t ')
ok,note=form.press('send',1)
assert(not ok and note==f.empty and sends==0,'Blank words: the same')

-- The typing: started on Description, the box's text kept cut at 2000 characters.
local how
ok,note,how=form.press('description',1)
assert(ok and how=='type' and form.typing() and form.keys()==nil,'Typed with the keys: no pad keyboard yet')
assert(form.text(('é'):rep(2100))==('é'):rep(2000) and form.value()==('é'):rep(2000))
assert(form.sections(w)[1].rows[2].box.count=='2000/2000')
form.text('The map froze')
form.stop()
assert(not form.typing())

-- Confirm: previews again with the reason and the words now, then sends; the answer shows above the mock's words.
ok,note=form.press('send',1)
assert(ok and note==nil and sends==1 and previews[#previews]=='crash|The map froze',previews[#previews])
assert(form.sections(w)[1].rows[1].desc==w.bugreport.sending..'\n\n'..f.about)
last={state='sent',text='Bug report 12 sent. Thank you.',report=12}
local s=form.sections(w)
assert(s[2].rows[#s[2].rows].desc=='Bug report 12 sent. Thank you.\n\n'..f.about)
assert(form.value()=='' and s[1].rows[2].box.count=='0/2000','A sent report empties the description')
form.text('Again')
assert(form.sections(w) and form.value()=='Again','Emptied once a number: her new words stay')
-- A refusal of the report: its word in the pane.
send_ok,send_why=false,w.bugreport.daily_limit:format(5)
ok,note=form.press('send',1)
assert(not ok and note==w.bugreport.daily_limit:format(5) and sends==2)
send_ok=true
-- A new open: no answer shown, nothing typed.
form.open()
assert(form.sections(w)[1].rows[1].desc==f.about and not form.typing())

-- The pad: no word taken while nothing is typed; one just before the press shows the keyboard at once.
assert(form.pad('down')==false and form.pad('select')==false)
clock=clock+1
form.press('description',1)
assert(form.typing() and form.keys()==nil,'A pad word 1 s before: the keys typed, no keyboard')
assert(form.pad('down')==true and form.keys()~=nil and form.value()=='Again','The first pad word shows the keyboard')
form.stop()
assert(form.pad('select')==false)
form.press('description',1) -- At once after the pad's select: the pad's own press.
local k=form.keys()
assert(k and k.row==1 and k.col==1 and k.rows[1][1]=='1' and #k.rows==5,'The keyboard at once')
assert(table.concat(k.rows[5],',')=='Shift,àé¿,Space,Delete,Done',table.concat(k.rows[5],','))
local before=form.revision()
form.pad('down'); form.pad('select') -- q
form.pad('refresh') -- Y: a space.
assert(form.value()=='Againq ' and form.revision()==before+3,form.value())
form.pad('back') -- B: one character out.
assert(form.value()=='Againq')
assert(form.pad('menu')==false and form.pad('tab_left')==false,'Words the keyboard does not take go on')
for _=1,3 do form.pad('down') end
form.pad('select'); assert(form.keys().rows[5][2]=='àé¿','Shift on row 5: the shifted page')
form.pad('select'); assert(form.keys().rows[2][1]=='q','Shift again: the letters')
form.pad('right'); form.pad('select'); assert(form.keys().rows[5][2]=='abc','The accents page: its key says abc')
form.pad('select')
for _=1,3 do form.pad('right') end
form.pad('select') -- Done.
assert(not form.typing() and form.keys()==nil and form.value()=='Againq','Done ends the typing, the words kept')
form.text('')
form.press('description',1); form.pad('up') -- The keyboard shows.
form.pad('back')
assert(not form.typing(),'B with nothing typed ends the typing')

-- The crash notice: once after a cut run, as soon as a world shows; never otherwise.
local told,ready,logged={},false,{}
local tick=Form.crash({run=function() return 'cut' end,ready=function() return ready end,
    tell=function(build) told[#told+1]=build(w) end,log=function(line) logged[#logged+1]=line end})
assert(tick()==false and #told==0,'No world yet: nothing said, still due')
ready=true
assert(tick()==true and told[1]==w.bugreport.crash and #logged==1)
assert(tick()==true and #told==1,'Said once')
for _,run in ipairs({'exit','fault',false}) do
    local t=Form.crash({run=function() return run or nil end,ready=function() return true end,
        tell=function(build) told[#told+1]=build(w) end,log=function() end})
    assert(t()==true and #told==1,tostring(run))
end
assert(#w.bugreport.crash<=200 and w.bugreport.crash:find(w.row.bug_form,1,true),'The notice names the row')
print('bugreport_form_test ok')
