-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- ui/kit/hub_help.lua over fakes: the guide, the bug report, the titled pages and their rows (select and step), back,
-- the mouse (a click, a hover that takes the focus only when the mouse moved), leave and drop; the Modes tab (plain);
-- Help in Online (Report a problem alone); Report a problem (the bug report form as a page its view draws, its key
-- hints, its focus and mouse, its text box typing: back or a click off it ends it, its text to the view's tick each
-- frame, the form's own end, a drop and leaving the page end it, the form closed and hidden on leaving).
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local T=require('ui.text')
local G=require('ui.text.guide')
local H=require('ui.kit.hub_help')

local got,hover,dropped,calls={},nil,0,{}
local rows={draw=function(s,f,d,st) got.s,got.f,got.d,got.st=s,f,d,st end,drop=function() dropped=dropped+1 end,
  hovered=function() return hover end}
local function labels(s) local t={} for _,x in ipairs(s) do t[#t+1]=x.label end return table.concat(t,'|') end
local actions={}
actions.away=function(a) actions.away_got=a end
actions.act=function(a) actions.acted=a; return true,T.en.report end
local stepped
local page={title=function() return 'Dev' end,rows=function() return {{id='a',label='A',value='',
  select=function() return true,'did A' end,step=function(d) stepped=d; return true,'step '..d end}} end}
local hid={title=function() return nil end,rows=function() return {} end}
local help=H.new{rows=rows,words=function() return T.en end,guide_words=function() return G.en end,actions=actions,
  pages=function() return {page,hid} end,close=function() calls[#calls+1]='close' end,log=function() end}
assert(help.id=='help' and help.title(T.en)=='Help')
help.enter(); help.draw(); assert(labels(got.s)=='Guide|Write a bug report|Dev' and got.f==1)
help.nav('select'); assert(calls[1]=='close' and actions.away_got=='guide')
help.nav('down'); help.nav('select'); help.draw(); assert(actions.acted=='report' and got.d==T.en.report)
help.nav('down'); help.nav('select'); help.draw(); assert(labels(got.s)=='A')
help.nav('select'); help.draw(); assert(got.d=='did A')
help.nav('right'); help.draw(); assert(stepped==1 and got.d=='step 1')
help.nav('left'); assert(stepped==-1)
assert(help.nav('back')==nil); help.draw()
assert(labels(got.s)=='Guide|Write a bug report|Dev' and got.f==3,'back returns to the page row')
help.nav('right'); help.draw(); assert(labels(got.s)=='Guide|Write a bug report|Dev','right on the list does nothing')
assert(help.nav('back')=='close')

-- The mouse: a click presses the hovered row; a slot the mouse moved onto takes the focus after HOVER s.
help.enter(); help.draw()
hover=2; actions.acted=nil; help.nav('click'); assert(actions.acted=='report')
hover=nil; actions.acted=nil; help.nav('click'); assert(actions.acted==nil,'no slot under the mouse: no press')
help.enter(); help.draw()
hover=3; help.tick(H.HOVER); help.draw(); assert(got.f==1,'the first look only records the slot')
hover=2; help.tick(H.HOVER/2); help.draw(); assert(got.f==1,'not due yet')
help.tick(H.HOVER); help.draw(); assert(got.f==2,'the mouse moved onto slot 2')
help.nav('up'); help.tick(H.HOVER); help.draw(); assert(got.f==1,'a resting mouse does not take the focus back')
hover=9; help.tick(H.HOVER); help.draw(); assert(got.f==1,'an empty slot never takes it')
local left; help.leave(function(ok) left=ok end); assert(left==true and help.hints()==nil)
local n=dropped; help.drop(); assert(dropped==n+1)
help.tick(H.HOVER); help.tick(H.HOVER) -- a dropped tab does not look at the mouse

-- A page's headings (head=true, as cutmenus/ui/devmenu.lua's): drawn as headers, never focused. The focus opens on the
-- first row past them, up and down skip them and wrap, a click or a hover on one does nothing.
local headed={title=function() return 'Heads' end,rows=function()
  return {{id='h1',head=true,label='EVE'},{id='b',label='B',value='',select=function() return true,'did B' end},
    {id='h2',head=true,label='MORE'},{id='c',label='C',value=''}} end}
local help2=H.new{rows=rows,words=function() return T.en end,guide_words=function() return G.en end,actions=actions,
  pages=function() return {headed} end,close=function() end,log=function() end}
help2.enter(); help2.nav('down'); help2.nav('down'); help2.nav('select'); help2.draw()
assert(got.s[1].kind=='header' and got.s[1].label=='EVE' and got.s[3].kind=='header' and got.f==2,
  'headings drawn as headers, the focus on the first row past them')
help2.nav('down'); help2.draw(); assert(got.f==4,'down skips a heading')
help2.nav('down'); help2.draw(); assert(got.f==2,'down wraps over the first heading')
help2.nav('up'); help2.draw(); assert(got.f==4,'up wraps over the first heading')
hover=3; help2.nav('click'); help2.draw(); assert(got.f==4 and got.d=='','a click on a heading presses nothing')
hover=1; help2.tick(H.HOVER); hover=3; help2.tick(H.HOVER); help2.draw(); assert(got.f==4,'a heading never takes it')

-- A page longer than the SLOTS rows scrolls: the focused row and the ones around it stay in view; the slots hold the
-- rows from the first one shown, a click or a hover on a slot means the row drawn there.
assert(H.SLOTS==11)
local many={}
for i=1,15 do many[i]={id='r'..i,label='R'..i,value=''} end
local long={title=function() return 'Long' end,rows=function() return many end}
local help3=H.new{rows=rows,words=function() return T.en end,guide_words=function() return G.en end,actions=actions,
  pages=function() return {long} end,close=function() end,log=function() end}
help3.enter(); help3.nav('down'); help3.nav('down'); help3.nav('select'); help3.draw()
assert(#got.s==11 and got.s[1].label=='R1' and got.f==1)
help3.nav('up'); help3.draw(); assert(got.s[1].label=='R5' and got.s[11].label=='R15' and got.f==11,'up wraps: the end')
for _=1,5 do help3.nav('up') end
help3.draw(); assert(got.s[1].label=='R5' and got.f==6,'R10 in view: no scroll yet')
for _=1,5 do help3.nav('up') end
help3.draw(); assert(got.s[1].label=='R4' and got.f==2,'R5: the row above it shown')
hover=3; help3.nav('click'); help3.draw(); assert(got.f==3 and got.s[3].label=='R6','a click: the row drawn there')
assert(got.st=='','no version given: an empty status line')

-- The mod's version (o.version, main.lua's VERSION) on the status line, as the old F5 panel showed it.
local help4=H.new{rows=rows,words=function() return T.en end,guide_words=function() return G.en end,actions=actions,
  pages=function() return {} end,close=function() end,version='1.2.3',log=function() end}
help4.enter(); help4.draw(); assert(got.st=='1.2.3','the version on the status line')

-- The Modes tab (o.id='modes', o.plain): no Guide and bug report rows; its word only while a page has a title; the open
-- page's title on the status line; enter(p, pick) opens p as Select on its row does, the focus on its first row pick is
-- true for (never a heading), Back on p's row; a page not listed opens the list.
local page2={title=function() return 'SP' end,rows=function() return {{id='h',head=true,label='H'},
  {id='b',label='B',value=''},{id='c',label='C',value=''}} end}
local list={page,page2}
local modes=H.new{id='modes',plain=true,rows=rows,words=function() return T.en end,pages=function() return list end,
  close=function() end,log=function() end}
assert(modes.id=='modes' and modes.title(T.en)=='Modes')
modes.enter(); modes.draw(); assert(labels(got.s)=='Dev|SP' and got.f==1 and got.st=='','no Guide, no bug report')
modes.enter(page2,function(r) return r.id=='c' end); modes.draw()
assert(labels(got.s)=='H|B|C' and got.f==3 and got.st=='SP','opened on page2, its row C')
assert(modes.nav('back')==nil); modes.draw(); assert(labels(got.s)=='Dev|SP' and got.f==2,'Back: on its row')
modes.enter(page2,function() return true end); modes.draw(); assert(got.f==2,'pick never lands on a heading')
modes.enter(page2); modes.draw(); assert(labels(got.s)=='H|B|C' and got.f==2,'no pick: the first row past headings')
modes.enter(hid,function() return true end); modes.draw(); assert(labels(got.s)=='Dev|SP','not listed: the list')
list={hid}; assert(modes.title(T.en)==nil,'no titled page: no tab')

-- Report a problem: listed while the form and its view are there; a page the view draws over the cleared rows, the focus
-- on the rows that take a press.
local ff={typing=false,opens=0,closes=0,stops=0,presses={}}
local fform={open=function() ff.opens=ff.opens+1; return true end,close=function() ff.closes=ff.closes+1 end,
  stop=function() ff.stops=ff.stops+1; ff.typing=false end,typing=function() return ff.typing end,
  press=function(id,dir)
    ff.presses[#ff.presses+1]=id..' '..dir
    if id=='description' then ff.typing=true; return true,nil,'type' end
    return id=='reason'
  end,
  sections=function()
    return {{id='report',label='Report a problem',rows={{id='reason',kind='rolling',text='Reason',shown='Crash'},
        {id='description',kind='option',text='Description',shown='',box={text='',hint='Hint'}}}},
      {id='sent',label='What will be sent',rows={{id='log UE4SS.log',kind='line',text='UE4SS.log',shown='1 KB'},
        {id='send',kind='option',text='Send to staff',shown='Confirm'}}}}
  end}
local fb={types=0,stops=0,ticks=0,hides=0,changed=false,lit=nil,over=nil}
local fbox={type=function() fb.types=fb.types+1; return fb.refuse~=true end,stop=function() fb.stops=fb.stops+1 end,
  hide=function() fb.hides,fb.lit=fb.hides+1,nil end,draw=function(id) fb.lit=id end,
  hovered=function() return fb.over end,tick=function() fb.ticks=fb.ticks+1; return fb.changed end}
local present=true
local help5=H.new{rows=rows,words=function() return T.en end,guide_words=function() return G.en end,actions=actions,
  pages=function() return {} end,close=function() end,log=function() end,
  form=function() return present and fform or nil end,box=function() return present and fbox or nil end}
help5.enter(); help5.draw(); assert(labels(got.s)=='Guide|Write a bug report|Report a problem',labels(got.s))
present=false; help5.draw(); assert(labels(got.s)=='Guide|Write a bug report','No form: no row')
present=true
-- In Online: Report a problem alone (no guide, no Write a bug report, no page), opened as elsewhere; an open of a page
-- lands on the list. With no form: no tab. The Modes tab keeps its pages there.
local online=true
local help6=H.new{rows=rows,words=function() return T.en end,guide_words=function() return G.en end,actions=actions,
  pages=function() return {page} end,close=function() end,log=function() end,online=function() return online end,
  form=function() return present and fform or nil end,box=function() return present and fbox or nil end}
help6.enter(); help6.draw()
assert(help6.title(T.en)=='Help' and labels(got.s)=='Report a problem' and got.f==1,labels(got.s))
help6.enter(page); help6.draw(); assert(labels(got.s)=='Report a problem','A page asked in Online: the list')
help6.nav('select'); assert(ff.opens==1); help6.nav('back'); ff.opens,ff.closes,fb.hides=0,0,0
present=false; help6.draw(); assert(help6.title(T.en)==nil and labels(got.s)=='','No form in Online: no tab')
online=false; help6.draw()
assert(help6.title(T.en)=='Help' and labels(got.s)=='Guide|Write a bug report|Dev','Outside Online: every row')
online,present=true,true
local modes2=H.new{id='modes',plain=true,rows=rows,words=function() return T.en end,pages=function() return {page} end,
  close=function() end,log=function() end,online=function() return online end}
modes2.enter(); modes2.draw(); assert(modes2.title(T.en)=='Modes' and labels(got.s)=='Dev','Modes in Online: its pages')
help5.nav('down'); help5.nav('down'); hover=3
assert(help5.hints()==nil,'The list: the menu\'s own hints')
help5.nav('click'); help5.draw(); hover=nil
assert(ff.opens==1 and #got.s==0 and got.d=='' and got.st=='' and fb.lit=='reason','The view draws, the rows cleared')
local hints=help5.hints()
assert(hints[1][1]=='Change' and hints[1][2]=='UI_DPad_Left' and hints[1][3]=='UI_DPad_Right'
  and hints[2][1]=='Select' and hints[2][2]=='Positive' and hints[3][1]=='Back' and hints[3][2]=='Negative' and #hints==3)
help5.nav('right'); assert(ff.presses[1]=='reason 1','Reason steps')
help5.nav('left'); assert(ff.presses[2]=='reason -1')
-- Up and down: the three rows that take a press, never a header or a log line.
local seen={}
for _=1,4 do help5.nav('down'); help5.draw(); seen[#seen+1]=fb.lit end
assert(table.concat(seen,' ')=='description send reason description',table.concat(seen,' '))
-- The mouse: the row it moved onto takes the focus, a log line and a resting mouse never; a click presses the row.
fb.over='send'; help5.tick(H.HOVER); help5.draw(); assert(fb.lit=='description','The first look only records')
fb.over='reason'; help5.tick(H.HOVER); help5.draw(); assert(fb.lit=='reason')
fb.over='send'; help5.nav('click'); help5.draw(); assert(ff.presses[#ff.presses]=='send 1' and fb.lit=='send')
fb.over=nil; local n=#ff.presses; help5.nav('click'); assert(#ff.presses==n,'Off every row: nothing')
-- Description: its box types; every word but back and a click off it does nothing meanwhile.
fb.over='description'; help5.nav('click')
assert(fb.types==1 and ff.typing,'A click on the box types')
n=#ff.presses
for _,word in ipairs({'up','down','select','left','right','click'}) do assert(help5.nav(word)==nil) end
assert(#ff.presses==n and ff.typing,'Nothing pressed while it types, a click on the box included')
-- Each frame its text to the form (the view's tick), a draw only when it changed; the mouse look does nothing.
fb.lit=nil; fb.over='reason'; help5.tick(H.HOVER); help5.tick(H.HOVER); assert(fb.ticks==2 and fb.lit==nil)
fb.changed=true; help5.tick(H.HOVER); assert(fb.lit=='description','Drawn with the new words, the focus kept')
fb.changed=false
-- Back: the typing ends, still on the form.
assert(help5.nav('back')==nil and fb.stops==1 and ff.stops==1 and not ff.typing and ff.closes==0 and fb.hides==0)
-- A click off the box ends it and acts as a click.
help5.nav('select'); assert(ff.typing)
fb.over='send'; help5.nav('click')
assert(fb.stops==2 and not ff.typing and ff.presses[#ff.presses]=='send 1','The click pressed Send to staff')
fb.over='description'; help5.nav('click'); fb.over=nil; n=#ff.presses; help5.nav('click')
assert(fb.stops==3 and not ff.typing and #ff.presses==n,'Off every row: the typing ends alone')
-- The form's own end (the pad's B or Done) ends it at the next frame.
help5.nav('select'); assert(ff.typing); ff.typing=false; help5.tick(0); assert(fb.stops==4)
-- A view that refuses the typing: the form told, nothing typed.
fb.refuse=true; help5.nav('select'); assert(not ff.typing and fb.stops==4); fb.refuse=nil
-- A drop while it types ends it and hides the form; a new enter closes it.
help5.nav('select'); help5.drop(); assert(fb.stops==5 and not ff.typing and fb.hides==1)
help5.enter(); assert(ff.closes==1 and fb.hides==2,'A new enter closes the open form')
help5.draw(); assert(labels(got.s)=='Guide|Write a bug report|Report a problem')
-- Back leaves the page with the form hidden and closed, on its row.
help5.nav('down'); help5.nav('down'); hover=3; help5.tick(H.HOVER)
help5.nav('select'); assert(ff.opens==2)
fb.over='send'; help5.tick(H.HOVER); help5.draw(); assert(fb.lit=='reason','A resting mouse leaves the focus on Reason')
hover=2
-- The module gone meanwhile: the page keeps its view, so leaving still hides it.
present=false; help5.nav('back'); assert(ff.closes==2 and fb.hides==3); present=true
help5.tick(H.HOVER); help5.draw(); assert(got.f==3,'On its row, the resting mouse left alone'); assert(help5.nav('back')=='close')
hover=nil
print('ok')
