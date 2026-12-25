-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/ui/page.lua: Survival Protocol's page on the SBO menu's Modes tab over a fake economy, a fake run and a fake clock.
-- No title without SP's SBO mode. The tiers start through sbo sp start, a locked one refuses with no run. Leave the run
-- shows while a trip is on. The page has no online rows: the Coop session is SBO's own and SP runs inside it. A buy
-- and Leave the run run on a second Select of the same row within 3 s. The page never gives an empty or all-heading
-- row list.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Page=require('online.modes.sp.ui.page')
local W=require('ui.text').en

local function fake()
    local f={installed=true,mode='none',phase='idle',now=0,runs={}}
    f.view={tiers={{tier=1,open=true,stage='Stage_a',name='One'},{tier=2,open=false,stage='Stage_b',name='Two'}},
        cleared={[1]=1},points=40,
        offers={
            {n=1,id='a_one',tier=1,kind='colour',name='Red',price=15,owned=false,locked=false,missing={},missing_names={}},
            {n=2,id='a_two',tier=1,kind='colour',name='Blue',price=15,owned=true,locked=false,missing={},missing_names={}},
            {n=3,id='b_one',tier=2,kind='track',name=('Long name '):rep(5),price=22,owned=false,locked=true,missing={},
                missing_names={}},
            {n=4,id='odd',tier=2,kind='other',name='Odd',owned=false,locked=false,missing={},missing_names={}}}}
    f.page=Page.new({
        installed=function()
            if f.installed then return true end
            return false,'this Survival Protocol has no SBO mode: update it'
        end,
        list=function()
            if f.nolist then return false,f.nolist end
            return true,f.view
        end,
        state=function() return {phase=f.phase} end,
        run=function(...)
            f.runs[#f.runs+1]=table.concat({...},' ')
            if f.refuse then return false,f.refuse end
            return true,'ran'
        end,
        clock=function() return f.now end,
    })
    return f
end
local function ids(rows)
    local out={}
    for _,r in ipairs(rows) do out[#out+1]=r.head and 'head:'..r.label or r.id..'|'..r.label..'|'..r.value end
    return table.concat(out,'\n')
end
local function row(f,id) for _,r in ipairs(f.page.rows(W)) do if r.id==id then return r end end end
-- Never empty, never all headings: the menu's cursor would find no row.
local function usable(rows)
    for _,r in ipairs(rows) do if not r.head then return true end end
    return false
end

-- The title: SP's name while SP's SBO mode is installed, else nil (the page leaves the Modes tab).
local f=fake()
assert(f.page.title(W)=='Survival Protocol')
f.installed=false
assert(f.page.title(W)==nil,'No SBO mode: no title, no row')

-- The rows: tiers, the wallet, the offers by tier, the restart note.
f=fake()
local rows=f.page.rows(W)
assert(ids(rows)=='head:Runs\ntier1|One|Open\ntier2|Two|Locked\n'
    ..'head:Beta Seeds: 40\nhead:One\nbuy a_one|Red|15 Beta Seeds\nbuy a_two|Blue|Owned\n'
    ..'head:Two\nbuy b_one|Long name Long name Long name Long|Locked\nbuy odd|Odd|Not for sale\n'
    ..'head:Outfits show after a game restart',ids(rows))
-- A long name is cut to the menu's 34 label columns.
assert(#row(f,'buy b_one').label<=34)

-- Start: an open tier runs sbo sp start <tier>; a locked one answers why with no run.
local ok,note=row(f,'tier1').select()
assert(ok==true and note=='ran' and f.runs[1]=='sp start 1',f.runs[1])
ok,note=row(f,'tier2').select()
assert(ok==false and note==W.spmenu.locked_why and #f.runs==1)
f.refuse='a trip is under way'
ok,note=row(f,'tier1').select()
assert(ok==false and note=='a trip is under way','The run\'s refusal is the note')
f.refuse=nil

-- Leave the run while a trip is on: a second Select within 3 s runs sbo sp back.
assert(row(f,'back')==nil,'No trip: no Leave the run')
f.phase='run'
rows=f.page.rows(W)
assert(rows[2].id=='back' and rows[2].label=='Leave the run',ids(rows))
local n=#f.runs
ok,note=row(f,'back').select()
assert(ok==true and note==W.confirm_leave and #f.runs==n,'First Select: asks')
f.now=f.now+3.5
ok,note=row(f,'back').select()
assert(note==W.confirm_leave and #f.runs==n,'Past 3 s: asks again')
f.now=f.now+3
ok,note=row(f,'back').select()
assert(ok==true and f.runs[#f.runs]=='sp back','Within 3 s: runs')
f.phase='idle'

-- no_online_rows: no session row (h_online, host, join, invite, leave) with no session, as the host or as a guest, nor
-- before the Steam link is up.
-- The page no longer reads the session state: each mode must give the same rows.
for _,mode in ipairs({'none','host','guest','joining',false}) do
    f=fake(); f.mode=mode or nil
    for _,id in ipairs({'h_online','host','join','invite','leave'}) do
        assert(row(f,id)==nil,tostring(mode)..': '..id..' row')
    end
    assert(not ids(f.page.rows(W)):find('Online',1,true),tostring(mode)..': '..ids(f.page.rows(W)))
end

-- Buy: a refused offer answers the shop's why with no run; a buyable one asks, then buys on a second Select within
-- 3 s of the same row; a Select of another row in between asks again.
f=fake()
ok,note=row(f,'buy a_two').select()
assert(ok==false and note=='already owned' and #f.runs==0)
ok,note=row(f,'buy b_one').select()
assert(ok==false and note=='clear difficulty 2 first')
ok,note=row(f,'buy odd').select()
assert(ok==false and note=='not for sale')
f.view.points=10
ok,note=row(f,'buy a_one').select()
assert(ok==false and note=='needs 15 Beta Seeds; you have 10' and #f.runs==0)
f.view.points=40
ok,note=row(f,'buy a_one').select()
assert(ok==true and note==W.spmenu.confirm:format(15) and #f.runs==0,note)
row(f,'tier2').select()
ok,note=row(f,'buy a_one').select()
assert(note==W.spmenu.confirm:format(15) and #f.runs==0,'Another row between: asks again')
f.now=f.now+2
ok,note=row(f,'buy a_one').select()
assert(ok==true and note==W.spmenu.bought and f.runs[1]=='sp buy a_one',f.runs[1])
-- A refused buy shows the console's why. An id sbo sp buy cannot read goes by its number.
f.refuse='the Night Operation shop screen is open'
row(f,'buy a_one').select(); ok,note=row(f,'buy a_one').select()
assert(ok==false and note=='the Night Operation shop screen is open')
f.refuse=nil
f.view.offers[4].price=10
row(f,'buy odd').select(); row(f,'buy odd').select()
assert(f.runs[#f.runs]=='sp buy 4',f.runs[#f.runs])
-- No wallet (Night Operation off): the heading names the shop, the buy goes to the economy, which says why.
f.view.points=nil
assert(ids(f.page.rows(W)):find('head:Shop\nhead:One',1,true))
ok,note=row(f,'buy a_one').select()
assert(ok==true and note==W.spmenu.confirm:format(15))

-- Not on a coop save (or no catalogue): one row that says why; never all headings.
f=fake()
f.nolist='not on a coop save'
rows=f.page.rows(W)
assert(usable(rows) and ids(rows)=='head:Runs\nnone|Not available now|',ids(rows))
ok,note=row(f,'none').select()
assert(ok==false and note=='not on a coop save')
rows=f.page.rows(W)
assert(usable(rows) and ids(rows)=='head:Runs\nnone|Not available now|',ids(rows))
-- A catalogue with no tier and no offer: still a row.
f=fake()
f.view.tiers,f.view.offers={},{}
rows=f.page.rows(W)
assert(usable(rows) and row(f,'none'),ids(rows))
assert(select(2,row(f,'none').select())==W.spmenu.no_tier)
-- No tier listed: no Runs heading over nothing.
f=fake()
f.view.tiers={}
assert(ids(f.page.rows(W)):find('^head:Beta Seeds: 40\nhead:Difficulty 1\nbuy a_one'),ids(f.page.rows(W)))
-- open_menu_row: with close and open, the first row is Open Survival Protocol; its Select closes the SBO menu, then
-- opens SP's menu. The row gives open's answer.
f=fake()
assert(row(f,'sp_menu')==nil,'no open: no row')
local calls={}
local p=Page.new({installed=function() return true end,list=function() return true,f.view end,
    state=function() return {phase='idle'} end,
    run=function() return true end,clock=function() return 0 end,
    close=function() calls[#calls+1]='close' end,
    open=function() calls[#calls+1]='open'; return false,'refused' end})
local first=p.rows(W)[1]
assert(first.id=='sp_menu' and first.label==W.spmenu.open_menu and not first.head,ids(p.rows(W)))
local ok,why=first.select()
assert(ok==false and why=='refused' and table.concat(calls,',')=='close,open',table.concat(calls,','))
-- Ids are unique on the page (the menu's mouse finds rows by id).
f=fake()
local seen={}
for _,r in ipairs(f.page.rows(W)) do
    if not r.head then assert(not seen[r.id],r.id); seen[r.id]=true end
end

print('sp_page_test ok')
