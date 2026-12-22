-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online flow's screen (online/entry/ui/screen.lua) over a fake kit and the real flow with a fake server and title
-- stage: nothing shown while SB's loading screen is up; the list in the mock's layout (the tab, "SBO ID: <id> · 3
-- slots", the slots: name and level, character and play time; Empty slot; a deleted one in grey with its restore
-- date; the focused one with its bar), the pane's rows for a filled and a deleted slot with its head and text moved
-- under them, the key hints by slot; the delete screen's text box (typing()); a click on a slot picks it; the menu's
-- input taken, released while the creator is open, given back BACK s after the close; the shade and the top bar only
-- at the title (a message there), never over the Online map's stage; the message screen; the banned pane (a ban's
-- card in her language, a license borrower's ban as the card's owner_body); in every language the slot lines and the
-- pane's rows within their columns.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Screen=require('online.entry.ui.screen')
local Flow=require('online.entry.flow')
local Ban=require('online.entry.ban')
local Json=require('online.entry.json')
local T=require('ui.text')
local Chat=require('core.line')

local calls,built,holder,inputting,moved={},{},nil,false,{}
local retakes={} -- By group: its take asked for the mouse cursor and for a retake.
local field_text=''
local kit={}
function kit.add(name,place,build)
    local b={}
    function b.shade() end
    function b.text(_,_,s)
        local t={s=s,on=true}
        t.set=function(v) t.s=v end
        t.color=function(c) t.c=c end
        t.show=function(on) t.on=on end
        return t
    end
    function b.image()
        local g={on=true}
        g.show=function(on) g.on=on end
        return g
    end
    function b.row()
        local r={}
        r.set=function(l,v,st) r.l,r.v,r.st=l,v,st end
        r.hovered=function() return r.hover==true end
        return r
    end
    function b.hints(_,_,_,list)
        local out={icons={}}
        for i in ipairs(list) do out[i],out.icons[i]=b.text(),b.image() end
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
local ready,whole=true,false
-- SB's hint parts (ui/kit/parts.lua): not up until parts_up, then made with what their fill set.
_G.FText=function(x) return x end
_G.FName=function(x) return x end
local parts,parts_up,warmed={},false,0
function kit.part(_,_,x,_,_,_,fill)
    if not parts_up then return nil,'the UI is not up' end
    local w={}
    function w.SetText(_,x) w.text=x end
    function w.SetResourceAction(_,a) w.action=a end
    function w.SetResourceAction2() end
    function w.SetButtonClickable() end
    local rec={o=w,x=x}
    fill(w)
    parts[#parts+1]=rec
    return rec
end
function kit.alive(rec) return rec and not rec.dropped and rec.o or nil end
function kit.drop(rec) if rec then rec.dropped=true end end
function kit.warm_part() warmed=warmed+1 end
local function live_hints()
    local out={}
    for _,r in ipairs(parts) do if not r.dropped then out[#out+1]=r.o.text..' '..r.o.action end end
    return table.concat(out,' | ')
end
function kit.ready() return ready end
function kit.whole() return ready and whole end
function kit.view(name) return ready and built[name] and built[name].view or nil end
local shown={}
function kit.show(name,on) shown[name]=on end
function kit.move(name,_,y) moved[name]=y end
function kit.sound(name) calls[#calls+1]='sound '..name end
function kit.input(on,who,mouse,again)
    if on then
        if inputting and holder==who then return end
        holder,inputting=who,true
        retakes[who]=mouse==true and again==true
        calls[#calls+1]='input true '..who
    elseif inputting and holder==who then
        inputting=false
        calls[#calls+1]='input false '..who
    end
end
local pending=nil
local api={call=function(_,_,_,done) pending=done; return true end,tick=function() end,forget=function() end}
local function answer(status,v) local d=pending; pending=nil; d(status,v) end
local ROSTER={{id='eve',name='EVE'},{id='raven',name='Raven'},{id='lily',name='Lily'}}
local lang=T.fr
local black,creator_done=false,nil
local stage={loading={show=function() black=true; return true end,hide=function() black=false; return true end}}
local chars={open=function(o) creator_done=o.done; return true end,close=function() end}
-- EVE on the Online map: the connect's list shows with no load.
local flow=Flow.new({api=api,log=function() end,signin=function() return true end,status=function() end,
    write=function() return true end,request=function() return true end,
    saves=function() end,continue=function() return true end,world=function() return false end,
    title=function() return true end,map=function() return '/game/sbo_online/online_studio' end,xion='x',enter_xion=function() end,realm_on=function() end,
    stage=function() return stage end,words=function() return lang.entry end,creator=function() return chars end,
    zone_index=function() return 7 end,
    now=function() return 1796515200 end}) -- 2026-12-06T00:00:00Z: slot 2 below is deleted, its purge_at not reached.
local now=0
local THEME={white='white',grey='grey',text='text',warn='warn',dim='dim'}
local at_title=false -- The list on the Online map.
local logs={}
local s=Screen.new({kit=kit,flow=flow,theme=THEME,words=function() return lang end,
    roster=function() return ROSTER end,log=function(l) logs[#logs+1]=l end,clock=function() return now end,
    title=function() return at_title end})
assert(built.entry and built.entry_note and built.entry_text and built.entry_shade and built.entry.place.hit
    and built.entry_shade.place.hit and not built.entry_note.place.hit)
local v,nv,fv=built.entry.view,built.entry_note.view,built.entry_text.view
local w=lang.entry

-- Open: SB's loading screen is up, nothing of ours over it. The kit's root still in its partial look (a fresh title):
-- the input not taken yet, the wait said once. The whole look in: the menu's input is ours.
-- played(): the flow's, which online.tour reads through M.entry_flow; no Play asked yet.
assert(s.played()==nil and flow.played()==nil)
assert(s.open() and s.is_open() and black and not shown.entry and not shown.entry_note and not shown.entry_text)
s.tick()
assert(#calls==0,'No input while the UI look warms: '..table.concat(calls,','))
assert(table.concat(logs,',')=='entry: screen waits for the UI look',table.concat(logs,','))
-- The list read while the look still warms: the keys do not drive a list the player cannot see.
answer(200,{account_id='MotherSphere'})
answer(200,{slots={
    {slot=1,character={id='c1',name='Lin',model='lily',level=12,xp=0,play_seconds=52320,
        last_place='2009219326', -- The server's shape: the realm map hash of /game/sbo_world/xion_p in decimal.
        last_login='2026-12-05T20:00:00Z',deleted_at=Json.null,purge_at=Json.null}},
    {slot=2,character={id='c2',name='Nyx',model='raven',level=3,xp=0,play_seconds=7500,last_place=Json.null,
        last_login=Json.null,deleted_at='2026-12-05T10:00:00Z',purge_at='2026-12-12T10:00:00Z'}},
    {slot=3,character=Json.null}}})
s.tick()
local cursor,kind=flow.view().cursor,flow.view().kind
s.nav('down'); s.nav('select'); s.nav('delete')
assert(flow.view().cursor==cursor and flow.view().kind==kind and #calls==0,
    'Keys ignored before the look is whole: '..table.concat(calls,','))
whole=true
s.tick()
assert(calls[#calls]=='input true entry')
assert(retakes.entry,'The list keeps the input when SB takes it back (an alt-tab)')
-- The list: the loading screen gone, the list shown in French.
assert(not black and shown.entry and shown.entry_note and not shown.entry_text and not s.typing())
assert(not shown.entry_shade,'No shade over the stage')
assert(v.tab.s=='Personnages' and v.q.s=='Q' and v.e.s=='E' and v.head.s=='Personnages')
assert(v.who.s=='ID SBO : MotherSphere \u{B7} 3 emplacements',v.who.s)
local one,two,three=v.slots[1],v.slots[2],v.slots[3]
assert(one.name.s=='Lin' and one.level.s=='Niv. 12' and one.sub.s=='Lily \u{B7} 14 h 32 min' and one.bar.on
    and one.tint.on and one.level.c=='warn' and one.name.c=='text',one.sub.s)
assert(two.name.s=='Nyx' and two.level.s=='Supprimé' and two.sub.s=='Raven \u{B7} à restaurer avant le 2026-12-12'
    and two.name.c=='dim' and not two.bar.on,two.sub.s)
assert(three.name.s=='Emplacement vide' and three.sub.s=='Créer un personnage' and three.name.c=='dim')
-- The pane: the name in orange, five rows, the Online head and text under them.
assert(v.title.s=='Lin' and v.rows[1][1].s=='Personnage' and v.rows[1][2].s=='Lily' and v.rows[2][2].s=='12'
    and v.rows[3][1].s=='Temps de jeu' and v.rows[3][2].s=='14 h 32 min' and v.rows[4][2].s=='Xion'
    and v.rows[5][1].s=='Dernière connexion' and v.rows[5][2].s=='2026-12-05',v.rows[4][2].s)
assert(nv.head.s=='En ligne' and nv.text.s==w.play_about and moved.entry_note==624+5*84+38)
-- The hints: Enter Play, Del Delete, Esc Back.
assert(v.enter[1].s=='Jouer' and v.enter.icons[1].on and v.del.s=='Suppr  Supprimer' and v.esc[1].s=='Retour'
    and v.enter2[1].s=='' and not v.enter2.icons[1].on)
-- The deleted slot: four rows, its restore date in orange, the head moved up; Enter restores.
s.nav('down')
assert(two.bar.on and not one.bar.on and v.title.s=='Nyx' and v.rows[3][1].s=='Supprimé le'
    and v.rows[3][2].s=='2026-12-05' and v.rows[4][1].s=="Restaurable jusqu'au" and v.rows[4][2].c=='warn'
    and v.rows[5][1].s=='' and nv.head.s=='Suppression' and nv.text.s==w.deletion_about:format('Nyx'))
assert(moved.entry_note==624+4*84+38)
assert(v.enter2[1].s=='Restaurer' and v.enter2.icons[1].on and v.enter[1].s=='' and v.del.s=='')
-- SB's hint parts up: Enter and Esc show the device's glyphs (Positive, Negative), the kit's keyboard icons hidden; Delete
-- keeps its words. A root rebuild drops them: the keyboard icons stand in again.
assert(warmed==1,'the hint part warmed')
parts_up=true; s.nav('up')
assert(live_hints()=='Jouer Positive | Retour Negative',live_hints())
assert(v.enter[1].s=='' and not v.enter.icons[1].on and v.esc[1].s=='' and not v.esc.icons[1].on
    and v.del.s=='Suppr  Supprimer','the parts stand in for the keyboard icons')
parts_up=false; for _,r in ipairs(parts) do r.dropped=true end
s.nav('down')
assert(live_hints()=='' and v.enter2[1].s=='Restaurer' and v.enter2.icons[1].on and v.esc[1].s=='Retour'
    and v.esc.icons[1].on,'parts gone: the keyboard icons again')
-- The empty slot: Create.
s.nav('down')
assert(v.title.s=='Emplacement vide' and v.rows[1][1].s=='' and nv.text.s==w.create_about and v.enter2[1].s=='Créer')
-- Enter on it opens the creator: nothing of ours shows, the creator takes the input; its close gives it back.
s.nav('select')
assert(flow.view().kind=='creator' and not shown.entry and not shown.entry_note)
kit.input(true,'character_creator') -- The creator holds it now.
creator_done(nil)
s.tick()
assert(shown.entry and calls[#calls]=='input true entry',calls[#calls])
-- A click on slot 1: Play (the loading screen up, nothing of ours over it).
one.zone.hover=true
s.nav('click')
one.zone.hover=false
assert(black and not shown.entry and flow.view().kind=='wait')
s.tick() -- Play's load under the black on the map: the input goes back to the game at once.
assert(not inputting and calls[#calls]=='input false entry',calls[#calls])
s.nav('back')
assert(not s.is_open() and not black and calls[#calls]=='sound close')
assert(s.loading(),'SB is on its way back to the title')
now=Screen.BACK
s.tick()
assert(not s.loading())
assert(not inputting and calls[#calls]=='sound close','Nothing left to give back')

-- Delete on slot 1: the text box in the pane has the keys; a wrong name says so under it.
assert(s.open()); answer(200,{account_id='MotherSphere'})
answer(200,{slots={{slot=1,character={id='c1',name='Lin',model='lily',level=12,xp=0,play_seconds=0}}}})
s.tick()
s.nav('delete')
assert(shown.entry_text and s.typing() and calls[#calls]=='input true entry_text' and fv.field.h=='Lin')
assert(retakes.entry_text,'So does the text box')
assert(v.title.s=='Supprimer Lin' and nv.text.s==w.delete_about:format('Lin') and v.enter2[1].s=='Supprimer')
field_text='Lim'
s.nav('select')
assert(fv.note.s==w.name_differs and v.note.s=='')
s.nav('back')
assert(not shown.entry_text and not s.typing() and calls[#calls]=='input true entry')
s.nav('back')
s.tick() -- Back on the Online map: SB's return to the title, seen at the title.
-- The server down: the message on the title over the shade, Try again; the close takes the shade away.
at_title=true
assert(s.open()); answer(0,nil)
s.tick()
assert(shown.entry and v.title.s=='En ligne' and nv.text.s==w.down and v.who.s=='' and v.slots[1].name.s==''
    and v.enter2[1].s=='Réessayer' and not nv.mark.on)
assert(shown.entry_shade,'The shade over the title')
-- A ban: the banned pane on the title over the shade: Banned from Online, the card's lines in her language, Try
-- again and Back. A license borrower's: the card's owner_body, never the server's English reason.
local CARD={kind='ban',reason='Speed hack',rule='4.2',case=12,['until']=1764724800000,appeal=true}
s.nav('select'); answer(403,{error='banned',reason='Speed hack',card=CARD})
s.tick()
assert(shown.entry and shown.entry_shade and v.title.s==lang.card.title_ban and v.enter2[1].s=='Réessayer')
assert(nv.text.s==Ban.lines(lang,(Ban.answer({card=CARD}))) and nv.text.s:find(lang.entry.solo_open,1,true),nv.text.s)
assert(nv.text.s:find(lang.card.signed_case:format(12),1,true) and not nv.mark.on and v.who.s=='')
s.nav('select'); answer(403,{error='banned',reason='The owner of the Steam license you play on is banned from Online.',
    card={kind='ban_owner'}})
s.tick()
assert(nv.text.s:find(lang.card.owner_body,1,true)==1 and not nv.text.s:find('Steam license',1,true),nv.text.s)
s.nav('back')
assert(not shown.entry_shade and not shown.entry)

-- Every language: the slot lines and the pane's rows within their columns (1120 and 1000 units: 30 and 26 columns of
-- the item and body styles), the notes within three lines of 60 columns.
for name,t in pairs(T) do
    if type(t)=='table' and t.entry then
        local e=t.entry
        assert(Chat.columns(e.who:format(string.rep('W',16),3))<=60,name..' who')
        assert(Chat.columns(e.level_short:format(999))<=10 and Chat.columns(e.deleted_tag)<=12,name..' level')
        assert(Chat.columns('Scarlet \u{B7} '..e.restore_by:format('2026-12-12'))<=56,name..' restore_by')
        for _,k in ipairs({'level_row','play_row','place_row','login_row','deleted_row','until_row','character'}) do
            assert(Chat.columns(e[k])<=24,name..' '..k)
        end
        for _,k in ipairs({'play_about','create_about','no_map','creator_off','purging','slot_taken',
                'purged','id_taken','id_bad','bad_name','bad_model','name_differs','name_sanction','down','failed'}) do
            assert(#Chat.wrap(e[k],60)<=4,name..' '..k)
        end
        assert(#Chat.wrap(e.deletion_about:format(string.rep('W',48)),60)<=4,name..' deletion_about')
    end
end
-- A map load under SB's black after the title: the input goes back to the game; the list on the map takes it anew.
do
    local view={black=false,kind='wait',listed=false}
    local fake={is_open=function() return true end,view=function() return view end,tick=function() end,
        close=function() end,stop=function() end,played=function() return 'c9' end}
    at_title=true
    local m=Screen.new({kit=kit,flow=fake,theme=THEME,words=function() return lang end,roster=function() return ROSTER end,
        log=function() end,clock=function() return now end,title=function() return at_title end})
    assert(m.played()=='c9','the flow\'s played() through the screen')
    calls,inputting,holder={},false,nil
    local function took(word) for i=#calls,1,-1 do if calls[i]:find('^input ') then return calls[i]==word end end end
    m.tick()
    assert(took('input true entry'),table.concat(calls,','))
    view.black,at_title=true,false
    m.tick()
    assert(took('input false entry'),'Given back for the map load: '..table.concat(calls,','))
    view.black=false
    m.tick()
    assert(took('input true entry'),'Taken anew on the map: '..table.concat(calls,','))
    local n=#calls
    view.black,at_title=true,true
    m.tick()
    for i=n+1,#calls do assert(not calls[i]:find('^input '),'Kept under the black on the title: '..calls[i]) end
end
print('online.entry screen_test ok')
