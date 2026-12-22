-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The character creator's screen (characters/ui/creator_view.lua) over a fake kit and the real model
-- (characters/ui/creator.lua) with fakes: its two kit groups; the open (the guards, then the stage entered; a refused
-- entry, or one that raises, closes the model again); the input held as the screen's group, or the name box's on the
-- Identity tab with the sign-in (typing); Select ignored for ARM s after the open; the list, the count, Lily's outfit
-- row and the right pane drawn in ui/text's words (the height in metres, '?' when the row has none); the Identity tab's
-- text read at Select; clicks on a list row and an arrow; Retour on the first tab closing it, the input back BACK s
-- later; a failed guard closing it at the next check; sbo off's stop.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local View=require('characters.ui.creator_view')
local Creator=require('characters.ui.creator')
local T=require('ui.text')
local c=T.en.characters.creator

local clock=0
local function text()
    local t={s=''}
    t.set,t.color,t.show=function(s) t.s=s end,function(x) t.c=x end,function(on) t.on=on end
    return t
end
local function image()
    local g={on=true}
    g.show,g.tint,g.turn=function(on) g.on=on end,function() end,function(a) g.angle=a end
    return g
end
local kit={added={},views={},inputs={},shown={},sounds={}}
local field_text=''
local function builder()
    local b={}
    function b.text() return text() end
    function b.image() return image() end
    function b.row()
        local r={}
        r.set=function(l,v,st) r.l,r.v,r.st=l,v,st end
        r.hovered=function() return r.hover==true end
        return r
    end
    function b.field()
        return {text=function() return field_text end,set=function(s) field_text=s end,hint=function(s) kit.hint=s end}
    end
    function b.hints(_,_,_,list)
        local out={icons={}}
        for i=1,#list do out[i],out.icons[i]=text(),image() end
        return out
    end
    return b
end
function kit.add(name,place,build)
    kit.added[#kit.added+1]=name
    kit.views[name]=build(builder())
    kit.hit=kit.hit or {}
    kit.hit[name]=place.hit==true
end
function kit.view(name) return kit.views[name] end
function kit.off() return false end
function kit.ready() return true end
function kit.show(name,on) kit.shown[name]=on end
function kit.move(name,x,y) kit.moved=kit.moved or {}; kit.moved[name]=y end
function kit.sound(name) kit.sounds[#kit.sounds+1]=name end
function kit.input(on,who,mouse,again)
    kit.inputs[#kit.inputs+1]=tostring(on)..' '..who..(mouse and ' mouse' or '')..(again and ' again' or '')
end

local calls,signed,guard_why,enter_ok,stored={},false,nil,true,nil
local function rec(s) calls[#calls+1]=s end
local named=nil
local model=Creator.new({
    guards={function() if guard_why then return false,guard_why end return true end},
    signed=function() return signed end,
    name_state=function() return named end,
    name_check=function(t) rec('check '..t); return true end,
    set_name=function(t) rec('name '..t) end,
    put_character=function(id) rec('server '..id) end,
    store={save=function(id) rec('file '..id) end},unsent={save=function(id) rec('unsent '..id) end},
    put=function(id) rec('put '..id) end,off=function() rec('off') end,
    show=function(id) rec('show '..id) end,restore=function() rec('restore') end,leave=function() rec('leave') end})
local logs={}
local view=View.new({kit=kit,model=model,words=function() return T.en end,log=function(m) logs[#logs+1]=m end,
    enter=function()
        rec('enter')
        if enter_ok=='raise' then error('loadlib failed') end
        if enter_ok then return true end
        return false,'no stage'
    end,
    signed=function() return signed end,steam=function() return 'Nine' end,stored=function() return stored end,
    now=function() return clock end})
local function joined() return table.concat(calls,', ') end
local function clear() calls,kit.inputs,kit.sounds={},{},{} end
local v=kit.views[View.GROUP]

-- Five groups: the screen (it takes the mouse), the name box, the title's two boxes and the title's click zones (rows
-- alone, they take the mouse). No group with a text box takes the mouse: Slate's own navigation would move the keys
-- between the boxes (17 Dec game test: Down did nothing, Enter on the name's box went back to the ID's).
assert(table.concat(kit.added,' ')=='character_creator character_creator_name character_creator_title_id '
    ..'character_creator_title_name character_creator_title_zones',table.concat(kit.added,' '))
assert(kit.hit.character_creator and not kit.hit.character_creator_name and not kit.hit.character_creator_title_id
    and not kit.hit.character_creator_title_name and kit.hit.character_creator_title_zones)

-- A failed guard: no stage entered, nothing held.
guard_why='EVE is in a fight'
local ok,why=view.open(2)
assert(ok==false and why=='EVE is in a fight' and joined()=='' and not view.is_open())
guard_why=nil
-- A refused entry: the model closes again, its stage look given back and left.
enter_ok=false
ok,why=view.open(2)
assert(ok==false and why=='no stage' and not model.is_open())
assert(joined()=='show eve, enter, restore, leave',joined())
-- An entry that raises: the same, the model closed, so the next open is not refused as open.
enter_ok='raise'
clear()
ok,why=view.open(2)
assert(ok==false and why:find('the menu stage could not be entered: ',1,true) and not model.is_open(),tostring(why))
assert(joined()=='show eve, enter, restore, leave',joined())
enter_ok=true
clear()

-- Open on the Character tab with sbo-creator.txt's kaya: the screen's group holds the input with the mouse.
stored='kaya'
assert(view.open(2))
assert(view.is_open() and model.id()=='kaya' and joined()=='show kaya, enter',joined())
assert(kit.shown.character_creator==true and kit.shown.character_creator_name==false)
assert(table.concat(kit.inputs,'|')=='true character_creator mouse again',table.concat(kit.inputs,'|'))
assert(not view.typing() and kit.sounds[1]=='open')
assert(v.tabs[2].s=='Character' and v.bars[2].on and not v.bars[1].on)
assert(v.user.s=='Username: Nine',v.user.s)
assert(v.head.s=='Characters' and v.rows[1].l=='EVE' and v.rows[4].l=='Kaya' and v.rows[4].st=='focus')
assert(v.rows[10].l=='Lily' and v.rows[12].l=='Kara')
for i=1,#v.rows do assert(v.rows[i].v=='',i..': '..tostring(v.rows[i].v)) end -- The mock's list: names only.
assert(v.more.on and v.more.angle==180,'13 entries in 12 rows: the more arrow')
assert(v.name.s=='Kaya' and v.count.s=='4 / 13' and v.outfit.s=='' and not v.outfit_left.on)
assert(v.title.s=='Kaya' and v.pane[1][1].s=='Size' and v.pane[1][2].s=='1.53 m' and v.pane[2][1].s=='Outfits'
    and v.pane[2][2].s=='1' and v.pane[3][1].s=='' and v.pane[4][2].s=='' and v.online.s=='Online' and v.note.s==c.note,
    v.pane[1][2].s)
assert(v.hints[1].s=='Change' and v.hints[2].s=='Select' and v.hints[3].s=='Back')

-- Select within ARM s of the open does nothing: the console's Enter that typed sbo character pick.
view.nav('select')
assert(model.state().tab==2,'Select right after the open: nothing')
clock=1

-- Right moves to the next entry; a click on a list row picks it; a click on the right arrow moves on.
clear(); view.nav('right')
assert(model.id()=='scarlet' and joined()=='show scarlet' and kit.sounds[1]=='move')
v.rows[10].hover=true; view.nav('click'); v.rows[10].hover=false
assert(model.id()=='lily' and v.outfit.s=='Default outfit   1 / 7' and v.outfit_left.on,v.outfit.s)
v.outfit_right_zone.hover=true; view.nav('click'); v.outfit_right_zone.hover=false
assert(model.id()=='lily_stargazer' and model.state().focus=='outfit' and v.outfit.s=='Stargazer Coat   2 / 7')
assert(v.pane[2][2].s=='7')
v.right_zone.hover=true; view.nav('click'); v.right_zone.hover=false
assert(model.id()=='iberis' and model.state().focus=='character')

-- The pane: Hazel's own height, EVE's, then Tachy's (shown at EVE's size) in French with its decimal comma. A row
-- with no height_cm shows '?'.
local f=View.facts(c,'hazel',1)
assert(#f==2 and f[1][2]=='1.88 m' and f[2][1]=='Outfits' and f[2][2]=='1',f[1][2])
f=View.facts(c,'eve',1)
assert(#f==2 and f[1][2]=='1.70 m',f[1][2])
f=View.facts(T.fr.characters.creator,'tachy',1)
assert(f[1][1]=='Taille' and f[1][2]=='1,70 m',f[1][2])
local Roster=require('characters.roster')
local kept=Roster.get('enya').height_cm
Roster.get('enya').height_cm=nil
f=View.facts(c,'enya',2)
Roster.get('enya').height_cm=kept
assert(f[1][2]=='?' and f[2][2]=='2',f[1][2])

-- Q goes to Identity: without the sign-in the screen's group keeps the input; its line names the Steam name.
clear(); view.nav('tab_left')
assert(model.state().tab==1 and not view.typing() and #kit.inputs==0 and v.head.s=='' and v.rows[1].l=='')
assert(v.line.s=='Steam name: Nine\n'..c.signin,v.line.s)
-- With the sign-in the name box's group holds it (typing), shown with the model's text.
signed=true
named={state='set',name='Mother',note=1,word='shown',why='-',['until']=0,busy=false}
view.close(); clear()
assert(view.open(1))
assert(view.typing() and kit.shown.character_creator_name==true and field_text=='Mother' and kit.hint==c.hint)
assert(table.concat(kit.inputs,'|')=='true character_creator_name mouse again',table.concat(kit.inputs,'|'))
-- Select reads the box: a new name is checked.
clock=3
field_text='Nova'; clear(); view.nav('select')
assert(joined()=='check Nova' and model.state().checking and v.answer.s==c.checking,joined())
view.tick() -- A check with no answer yet; the next one CHECK s later.
assert(model.state().checking)
-- The check's answer comes at the next model tick (each CHECK s): taken, shown under the box.
named={state='set',name='Mother',note=2,word='name_taken',why='-',['until']=0,busy=false}
clock=3.5; view.tick()
assert(model.state().checking,'before CHECK s: not read yet')
clock=4.1; view.tick()
assert(v.answer.s==T.en.sboname.taken and model.state().tab==1,v.answer.s)

-- Retour on Identity with nothing changed: closed with nothing saved, the input back BACK s later.
clear(); view.nav('back')
assert(not view.is_open() and joined()=='restore, leave' and kit.shown.character_creator==false)
assert(kit.sounds[1]=='back' and kit.sounds[2]=='close' and #kit.inputs==0)
clock=4.2; view.tick(); assert(#kit.inputs==0,'before BACK s')
clock=4.3; view.tick()
assert(table.concat(kit.inputs,'|')=='false character_creator_name',table.concat(kit.inputs,'|'))

-- A failed guard at a check closes it with nothing saved; its why is logged.
signed,named=false,nil
clear(); assert(view.open(2))
guard_why='a cutscene plays'
clock=5.0; view.tick()
assert(view.is_open(),'before CHECK s')
clock=5.4; view.tick()
assert(not view.is_open() and joined()=='show kaya, enter, restore, leave' and logs[#logs]=='creator: closed: a cutscene plays',
    logs[#logs])
guard_why=nil

-- Confirm: the file, the wear, the stage given back and left.
clock=10
clear(); assert(view.open(2))
clock=11; view.nav('select'); assert(model.state().tab==3 and v.pane[2][2].s=='Kaya' and v.pane[1][2].s=='Nine')
view.nav('select')
assert(not view.is_open() and joined()=='show kaya, enter, file kaya, unsent kaya, put kaya, restore, leave',joined())

-- sbo off's stop: closed, the input back at once.
clear(); assert(view.open(2))
view.stop()
assert(not view.is_open() and joined()=='show kaya, enter, restore, leave')
assert(kit.inputs[#kit.inputs]=='false character_creator',kit.inputs[#kit.inputs])

-- On the title (a model in title mode behind the same screen, as characters/wiring.lua's proxy opens it on slot 3,
-- the first time): the two boxes, the ID's box with the keys, the pane's slot, SBO ID and name rows.
local got=nil
named={state='set',name='',note=1,word='shown',why='-',['until']=0,busy=false}
local tmodel=Creator.new({title=true,guards={function() return true end},signed=function() return true end,
    name_state=function() return named end,name_check=function(t) rec('check '..t); return true end,
    show=function(id) rec('show '..id) end,restore=function() rec('restore') end,leave=function() rec('leave') end,
    done=function(r) got=r or false end})
local first=true
local proxy=setmetatable({open=function() return tmodel.open(1,'eve',3,first) end},{__index=tmodel})
local tview=View.new({kit=kit,model=proxy,words=function() return T.en end,log=function() end,
    enter=function() return true end,signed=function() return true end,steam=function() return 'Nine' end,
    stored=function() return nil end,now=function() return clock end})
v=kit.views[View.GROUP]
local id,nm,zones=kit.views[View.TITLE_ID],kit.views[View.TITLE_NAME],kit.views[View.TITLE_ZONES]
clock=20; clear(); assert(tview.open(1))
assert(kit.shown.character_creator_title_id==true and kit.shown.character_creator_title_name==true
    and kit.shown.character_creator_title_zones==true and kit.shown.character_creator_name==false
    and kit.moved.character_creator_title_name==0)
assert(table.concat(kit.inputs,'|')=='true character_creator_title_id mouse again',table.concat(kit.inputs,'|'))
assert(tview.typing() and v.user.s=='' and v.head.s==c.identity and v.title.s==c.slot_row..' 3',v.title.s)
assert(v.pane[1][1].s==c.sbo_id and v.pane[2][1].s==c.char_name and v.note.s==c.title_note and v.line.s=='')
assert(id.label.s==c.id_label and id.line.s==c.id_warn and nm.label.s==c.name_label and nm.line.s==c.name_note)
-- A left click on a box gives it the keys (mouse parity with Up and Down), Tab the other box; each keeps its text
-- (17 Dec game test: a click on the name's box left the keys on the ID's, Tab did nothing).
field_text='Ly'; zones.name[2].hover=true; tview.nav('click'); zones.name[2].hover=false
assert(tmodel.state().field=='name' and tmodel.state().text=='Ly')
assert(kit.inputs[#kit.inputs]=='true character_creator_title_name mouse again',kit.inputs[#kit.inputs])
field_text='Lin'; tview.nav('next_field')
assert(tmodel.state().field=='id' and tmodel.state().name=='Lin')
assert(kit.inputs[#kit.inputs]=='true character_creator_title_id mouse again',kit.inputs[#kit.inputs])
tview.nav('next_field'); assert(tmodel.state().field=='name')
field_text='Lin'; zones.id[1].hover=true; tview.nav('click'); zones.id[1].hover=false
assert(tmodel.state().field=='id' and tmodel.state().name=='Lin')
-- The ID typed and checked free: the name's box takes the keys; then the name moves on to Character.
clock=21; field_text='Lyra'; clear(); tview.nav('select')
assert(joined()=='check Lyra' and id.line.s==c.checking,id.line.s)
named={state='set',name='',note=2,word='free',why='-',['until']=0,busy=false}
clock=22.1; tview.tick()
assert(id.line.s==c.id_free and kit.inputs[#kit.inputs]=='true character_creator_title_name mouse again')
assert(v.pane[1][2].s=='Lyra')
field_text='Lin'; tview.nav('up') -- Up gives the ID's box the keys: the name typed stays.
assert(tmodel.state().name=='Lin' and kit.inputs[#kit.inputs]=='true character_creator_title_id mouse again')
field_text='Lyra'; tview.nav('down')
field_text='Lin'; tview.nav('select')
assert(tmodel.state().tab==2 and kit.shown.character_creator_title_id==false and not tview.typing())
assert(v.note.s==c.title_note,'the title note on Character')
-- Confirm: SBO ID, name, character, outfit, slot; no Online note; Enter hands the result.
tview.nav('select')
assert(v.pane[1][2].s=='Lyra' and v.pane[2][2].s=='Lin' and v.pane[3][2].s=='EVE' and v.pane[4][2].s==c.base
    and v.pane[5][1].s==c.slot_row and v.pane[5][2].s=='3' and v.online.s=='' and v.note.s=='',v.pane[4][2].s)
tview.nav('select')
assert(got and got.slot==3 and got.id=='eve' and got.name=='Lin' and got.sbo_id=='Lyra' and not tview.is_open())
-- Not the first time: the ID's box stays hidden, the name's box takes its place and the keys.
first=false
named={state='set',name='Lyra',note=3,word='shown',why='-',['until']=0,busy=false}
clock=30; clear(); assert(tview.open(1))
assert(kit.shown.character_creator_title_id==false and kit.shown.character_creator_title_name==true
    and kit.moved.character_creator_title_name==530-818 and v.pane[1][2].s=='Lyra')
assert(kit.inputs[#kit.inputs]=='true character_creator_title_name mouse again')
-- A click in the ID's place is on the name's box then; Down changes nothing and Enter opens Character.
field_text='Lin'; zones.id[1].hover=true; tview.nav('click'); zones.id[1].hover=false
assert(tmodel.state().field=='name' and kit.inputs[#kit.inputs]=='true character_creator_title_name mouse again')
clock=31; tview.nav('down'); tview.nav('select')
assert(tmodel.state().tab==2 and tmodel.state().name=='Lin',tmodel.state().tab)
tview.stop()
-- The first time again: the ID typed, Down, the name typed, Enter: the ID's check, its note under the ID's box, the
-- keys left on the name's; free goes on to Character.
first=true
clock=40; clear(); assert(tview.open(1))
field_text='Nova'; tview.nav('down')
field_text='Lin'; clock=41; tview.nav('select')
assert(joined()=='show eve, check Nova' and id.line.s==c.checking and nm.line.s==c.name_note,joined()..' | '..nm.line.s)
assert(kit.inputs[#kit.inputs]=='true character_creator_title_name mouse again')
named={state='set',name='',note=named.note+1,word='free',why='-',['until']=0,busy=false}
clock=42.1; tview.tick()
assert(tmodel.state().tab==2 and not tview.typing())
tview.stop()
print('characters_ui_creator_view_test ok')
