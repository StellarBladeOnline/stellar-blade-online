-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The Online flow's screens (online/entry/ui/screen.lua) over a fake kit and the real flow with a fake server: the
-- three groups shown and hidden with the flow, the menu's input taken, given to the text box while the cursor is on it
-- (typing()) and given back BACK s after the close; the slots drawn (name and level, character and play time, last
-- place (the server's map hash as its region's name), last login; Empty slot; the restore deadline); the rows in the flow's order with the cursor's focus; a click
-- on a row or a slot picks it; in every language each row label within its column and each body within its five rows.
package.path='mod/StellarCoop/Scripts/?.lua;'..package.path
local Screen=require('online.entry.ui.screen')
local Flow=require('online.entry.flow')
local Json=require('online.entry.json')
local T=require('ui.text')
local Chat=require('core.line')

local calls,built,holder,inputting={},{},nil,false
local field_text=''
local kit={}
function kit.add(name,place,build)
    local b={}
    function b.panel() end
    function b.shade() end
    function b.text(_,_,s)
        local t={s=s}
        t.set=function(v) t.s=v end
        return t
    end
    function b.row()
        local r={}
        r.set=function(l,v,st) r.l,r.v,r.st=l,v,st end
        r.hovered=function() return r.hover==true end
        return r
    end
    function b.hints(_,_,_,list)
        local out={}
        for i in ipairs(list) do out[i]=b.text() end
        return out
    end
    function b.field()
        local f={}
        f.text=function() return field_text end
        f.set=function(s) field_text=s end
        f.hint=function(s) f.h=s end
        return f
    end
    built[name]={place=place,view=build(b)}
end
local ready=true
function kit.ready() return ready end
function kit.view(name) return ready and built[name] and built[name].view or nil end
local shown={}
function kit.show(name,on) shown[name]=on end
function kit.sound(name) calls[#calls+1]='sound '..name end
function kit.input(on,who)
    if on then
        if inputting and holder==who then return end
        holder,inputting=who,true
        calls[#calls+1]='input true '..who
    elseif inputting and holder==who then
        inputting=false
        calls[#calls+1]='input false '..who
    end
end
local pending=nil
local api={call=function(_,_,_,done) pending=done; return true end,tick=function() end,forget=function() end}
local function answer(status,v) local d=pending; pending=nil; d(status,v) end
local ROSTER={{id='eve',name='EVE'},{id='raven',name='Raven'}}
local lang=T.en
local flow_now=1796515200 -- 2026-12-06T00:00:00Z: slot 2 below is deleted, its purge_at not reached.
local flow=Flow.new({api=api,log=function() end,signin=function() return true end,ban=function() end,
    roster=function() return ROSTER end,write=function() return true end,request=function() return true end,
    saves=function() end,continue=function() return true end,world=function() return false end,
    title=function() return true end,map=function() end,xion='x',enter_xion=function() end,realm_on=function() end,
    now=function() return flow_now end})
local now=0
local s=Screen.new({kit=kit,flow=flow,theme={shade=1,warn=2,grey=3},words=function() return lang end,
    roster=function() return ROSTER end,log=function() end,clock=function() return now end})
assert(built.entry and built.entry_slots and built.entry_text and built.entry.place.hit)
local main,slots=built.entry.view,built.entry_slots.view

-- Open: the wait screen, the menu's input.
assert(s.open() and s.is_open() and shown.entry and not shown.entry_slots and not shown.entry_text)
assert(calls[#calls]=='input true entry' and main.title.s=='Online' and main.body[1].s=='Connecting to SBO...')
assert(main.rows[1].l=='Back' and main.rows[1].st=='focus' and main.rows[2].l=='')
-- No account: the text box shown with its hint; the cursor on it gives it the keys.
answer(200,{account_id=Json.null})
s.tick()
assert(shown.entry_text and s.typing() and calls[#calls]=='input true entry_text')
assert(main.title.s=='Choose your SBO ID' and built.entry_text.view.field.h=='SBO ID')
assert(main.rows[1].l=='Confirm' and main.rows[2].l=='Back' and main.rows[1].st=='normal')
s.nav('down')
assert(not s.typing() and calls[#calls]=='input true entry' and main.rows[1].st=='focus')
-- Confirm sends the box's text.
field_text='Lyra'
s.nav('select')
answer(200,{account_id='Lyra'})
-- The slots.
answer(200,{slots={
    {slot=1,character={id='c1',name='Ana',model='raven',level=3,xp=0,play_seconds=7500,
        last_place='2009219326', -- The server's shape: the realm map hash of /game/sbo_world/xion_p in decimal.
        last_login='2026-12-04T20:00:00Z',deleted_at=Json.null,purge_at=Json.null}},
    {slot=2,character={id='c2',name='Bea',model='eve',level=1,xp=0,play_seconds=59,last_place=Json.null,
        last_login=Json.null,deleted_at='2026-12-05T10:00:00Z',purge_at='2026-12-12T10:00:00Z'}},
    {slot=3,character=Json.null}}})
s.tick()
assert(shown.entry_slots and not shown.entry_text and not s.typing())
assert(slots[1].row.l=='Ana' and slots[1].row.v=='Level 3' and slots[1].row.st=='focus')
assert(slots[1].lines[1].s=='Raven   2 h 05 min' and slots[1].lines[2].s=='Last place: Xion'
    and slots[1].lines[3].s=='Last login: 2026-12-04',slots[1].lines[1].s)
assert(slots[2].row.l=='Bea' and slots[2].lines[1].s=='EVE' and slots[2].lines[2].s=='Deleted. Restore before 2026-12-12.')
assert(slots[3].row.l=='Empty slot' and slots[3].lines[1].s=='' and slots[3].row.st=='normal')
assert(main.rows[1].l=='Back' and main.rows[2].l=='' and main.title.s=='Characters')
-- A click on slot 3: the create screen; its character row's value.
slots[3].row.hover=true
s.nav('click')
slots[3].row.hover=false
assert(flow.view().kind=='create' and shown.entry_text and s.typing())
assert(main.rows[1].l=='Character' and main.rows[1].v=='EVE' and main.rows[2].l=='Create')
s.nav('down'); s.nav('right')
assert(main.rows[1].v=='Raven' and main.rows[1].st=='focus')
-- A click on Back's row: the slots again.
main.rows[3].hover=true
s.nav('click')
main.rows[3].hover=false
assert(flow.view().kind=='slots')
-- Back closes: hidden at once, the input back BACK s later at a tick.
s.nav('back')
assert(not s.is_open() and not shown.entry and not shown.entry_slots and calls[#calls]=='sound close')
now=Screen.BACK/2
s.tick()
assert(inputting)
now=Screen.BACK
s.tick()
assert(not inputting and calls[#calls]=='input false entry')
-- Past its purge_at (the server not purged yet): the slot says it is being deleted.
flow_now=1797120000 -- 2026-12-13T00:00:00Z.
assert(s.open())
answer(200,{account_id='Lyra'})
answer(200,{slots={{slot=1,character=Json.null},
    {slot=2,character={id='c2',name='Bea',model='eve',level=1,xp=0,play_seconds=59,last_place=Json.null,
        last_login=Json.null,deleted_at='2026-12-05T10:00:00Z',purge_at='2026-12-12T10:00:00Z'}},
    {slot=3,character=Json.null}}})
s.tick()
assert(slots[2].row.l=='Bea' and slots[2].lines[2].s=='Being deleted for good: it can no longer be restored.',
    slots[2].lines[2].s)
s.nav('back')

-- Every language: row labels within 24 columns, each body within its five rows of 96 columns.
for name,t in pairs(T) do
    if type(t)=='table' and t.entry then
        local w=t.entry
        for _,k in ipairs({'retry','back','confirm','play','delete','restore','create','character','empty'}) do
            assert(Chat.columns(w[k])<=24,name..' '..k)
        end
        for _,k in ipairs({'down','world_closed','update','server_error','local_only','failed','account_about',
                'create_about','connecting','slot_taken','purged','id_taken','id_bad','bad_name','bad_model',
                'name_differs','name_sanction','purging'}) do
            assert(#Chat.wrap(w[k],96)<=5,name..' '..k)
        end
        assert(#Chat.wrap(w.delete_about:format(string.rep('W',48)),96)<=5,name..' delete_about')
        assert(#Chat.wrap(w.banned:format(string.rep('W',60)),96)<=5,name..' banned')
        assert(Chat.columns(w.level:format(999))<=24 and Chat.columns(w.play_time:format(99999,59))<=60,name)
    end
end
print('online.entry screen_test ok')
