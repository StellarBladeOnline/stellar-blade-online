-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/bugreport/ui/hub_box.lua over a fake kit and the real form: three hit groups in the SBO menu's rows column,
-- the box's added last. draw lays the form out as the mock: Reason and Description (two rows high) under their header,
-- a compact line a log and one for the versions, Send to staff moved under the last line with the answer line and the
-- mock's words under it; six logs end above the menu's key hints. The box shows the form's words, its hint and its
-- count, and takes a sent report's empty description. The row lit; the row under the mouse, the box being
-- Description's. type makes the box typed and gives it the game's input; tick hands a changed text to the form, writes
-- a cut one back and answers true, an unchanged one answers false; draw never writes the box while it types; stop makes
-- it read-only and gives the input back to the SBO menu, or to the game with the kit down; hide ends the typing and
-- hides the groups; a kit that is not up refuses the typing and draws nothing.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local T=require('ui.text')
local Form=require('online.bugreport.ui.form')
local Report=require('online.bugreport.report')
local HubBox=require('online.bugreport.ui.hub_box')
local w=T.en
local f=w.bugreport.form
local THEME={text='text',grey='grey',teal='teal',error='error'}

local calls,views,places,order,shown,at,ready={},{},{},{},{},{},true
local function text(x,y,_,_,color,align,o)
    local t={x=x,y=y,s='',c=color,right=align and align.X==1,wrap=o and o.wrap}
    t.set,t.color=function(s) t.s=s end,function(c) t.c=c end
    return t
end
local builder={text=text,row=function(x,y,width)
        local r={x=x,y=y,w=width}
        r.set=function(l,v,st) r.l,r.v,r.st=l,v,st end
        r.hovered=function() return r.over==true end
        return r
    end,
    field=function(x,y,width,height,_,multi)
        assert(multi==true,'The box of several lines')
        local b={x=x,y=y,w=width,h=height,s='',sets=0}
        b.set,b.text=function(s) b.s,b.sets=s,b.sets+1 end,function() return b.s end
        b.hint,b.hovered=function(s) b.said=s end,function() return b.over==true end
        b.edit=function(on) calls[#calls+1]='edit '..tostring(on) end
        return b
    end}
local kit={add=function(name,p,build) order[#order+1],places[name],views[name]=name,p,build(builder) end,
    view=function(name) return ready and views[name] or nil end,ready=function() return ready end,
    move=function(name,x,y) at[name]={x,y} end,show=function(name,on) shown[name]=on end,
    part=function() return nil,'part x: the UI is not up' end,alive=function() end,drop=function() end,
    input=function(on,who,mouse) calls[#calls+1]='input '..tostring(on)..' '..who..' '..tostring(mouse) end}
local logs,last={},nil
local report={last=function() return last end,preview=function() return {logs=logs} end,
    send=function() last={state='sending',text=w.bugreport.sending}; return true,w.bugreport.sending end}
local form=Form.new({report=report,reasons=Report.REASONS,words=function() return w end,version='test-1',game='1.5.0',
    clock=function() return 10 end})
local box=HubBox.new({kit=kit,form=form,words=function() return w end,theme=THEME,log=function(l) error(l) end})
assert(table.concat(order,' ')=='bugreport_form bugreport_send bugreport_box','The box over the rows')
for _,name in ipairs(order) do assert(places[name].hit and places[name].fixed) end
local top,send,area=views.bugreport_form,views.bugreport_send,views.bugreport_box
local field=area.field
-- The box over the value part of the third slot (x 160 + 60 + 610, y 300 + 2 * 130 + 10), its counter under its end.
assert(places.bugreport_box.x==830 and places.bugreport_box.y==570 and field.w==960 and field.h==196)
assert(area.count.x==960 and area.count.y==202 and area.count.right)

-- Two logs: the mock's rows, the lines, then Send to staff under the last one.
logs={{name='UE4SS.log',bytes=421000,whole=false},{name='sbo-link.log',bytes=10,whole=true}}
form.open()
box.draw('reason')
local function rows()
    local out={}
    for _,r in ipairs(top.rows) do out[#out+1]=r.l..'|'..r.v..'|'..r.st end
    for _,l in ipairs(top.lines) do if l.name.s~='' or l.size.s~='' then out[#out+1]=l.name.s..'|'..l.size.s end end
    out[#out+1]=send.rows[1].l..'|'..send.rows[1].v..'|'..send.rows[1].st
    return table.concat(out,'\n')
end
assert(rows()==table.concat({'Report a problem||disabled','Reason|Crash|focus','Description||normal','||normal',
    'What will be sent||disabled','UE4SS.log|412 KB, the end of the file','sbo-link.log|1 KB',
    'SBO and game versions|test-1 · 1.5.0','Send to staff|Confirm|normal'},'\n'),rows())
for i,l in ipairs(top.lines) do assert(l.name.y==650+(i-1)*64+12 and l.size.y==l.name.y and l.size.right) end
assert(at.bugreport_send[1]==160 and at.bugreport_send[2]==300+5*130+3*64,'Under the last line')
assert(send.note.s=='' and send.note.y>=130 and send.status.s==f.about and send.status.y>send.note.y
    and send.status.wrap,'The answer line under Send to staff, then the mock\'s words')
assert(field.s=='' and field.said==f.hint and area.count.s=='0/2000')
assert(shown.bugreport_form and shown.bugreport_send and shown.bugreport_box)
-- The row lit.
box.draw('description'); assert(top.rows[3].st=='focus' and top.rows[2].st=='normal')
box.draw('send'); assert(send.rows[1].st=='focus' and top.rows[3].st=='normal')
-- The row under the mouse: the box is Description's; a header and a line are none.
assert(box.hovered()==nil)
top.rows[1].over=true; assert(box.hovered()==nil); top.rows[1].over=nil
top.rows[2].over=true; assert(box.hovered()=='reason'); top.rows[2].over=nil
top.rows[3].over=true; assert(box.hovered()=='description'); top.rows[3].over=nil
field.over=true; assert(box.hovered()=='description'); field.over=nil
send.rows[1].over=true; assert(box.hovered()=='send'); send.rows[1].over=nil

-- Confirm with no words: the refusal on the answer line, in red.
form.press('send',1); box.draw('send')
assert(send.note.s==f.empty and send.note.c=='error')

-- Typed: no longer read-only, then the input (the mouse cursor kept).
form.press('description',1)
assert(box.type()==true and box.typing())
assert(table.concat(calls,'|')=='edit true|input true bugreport_box true',table.concat(calls,'|'))
-- Each frame: a changed text to the form, the counter at the next draw; the same text: nothing.
assert(box.tick()==false)
field.s='Hello\nworld'
assert(box.tick()==true and form.value()=='Hello\nworld' and box.tick()==false)
local sets=field.sets
box.draw('description')
assert(area.count.s=='11/2000' and send.note.s=='' and field.sets==sets,'New words empty the answer line')
field.s=('x'):rep(2001)
assert(box.tick()==true and field.s==('x'):rep(2000) and form.value()==field.s,'Cut at 2000, written back')
-- Stop: read-only, the input back to the SBO menu.
calls={}
box.stop()
assert(not box.typing() and table.concat(calls,'|')=='edit false|input true sbo_menu true',table.concat(calls,'|'))
box.stop(); assert(#calls==2,'Once')
-- Sent: the sending words, then the number in teal; the box emptied with the form.
form.press('send',1); box.draw('send'); assert(send.note.s==w.bugreport.sending and send.note.c=='text')
last={state='sent',text='Sent 12',report=12}; box.draw('send')
assert(send.note.s=='Sent 12' and send.note.c=='teal' and field.s=='' and area.count.s=='0/2000')

-- Six logs: Send to staff, its answer line and five lines of words end above the menu's key hints (y 1990).
logs={}
for i,name in ipairs(Report.LOGS) do logs[i]={name=name,bytes=10,whole=true} end
form.open(); box.draw('reason')
assert(#logs==6 and top.lines[7].name.s==f.versions and at.bugreport_send[2]==1398)
assert(at.bugreport_send[2]+send.status.y+6*50<=1990)
logs={}; form.open(); box.draw('reason')
assert(top.lines[1].name.s==f.versions and top.lines[2].name.s=='' and top.lines[7].size.s=='','The rest empty')

-- Hide while typing: the typing ends, the groups go; shown again, the box is written again.
form.press('description',1); box.type(); calls={}
box.hide()
assert(not box.typing() and #calls==2 and not (shown.bugreport_form or shown.bugreport_send or shown.bugreport_box))
field.s,field.said='','' -- A root built again meanwhile.
form.text('Kept'); box.draw('reason'); assert(field.s=='Kept' and field.said==f.hint)
-- The kit down at the stop: the input back to the game. Not up: no typing, nothing drawn.
box.type(); ready=false; calls={}
box.stop()
assert(table.concat(calls,'|')=='input false bugreport_box nil',table.concat(calls,'|'))
assert(box.type()==false and not box.typing() and box.hovered()==nil)
box.draw('reason')
print('bugreport_hub_box_test ok')
