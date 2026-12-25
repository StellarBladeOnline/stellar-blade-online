-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online flow (online/entry/flow.lua) over a fake server, a fake title stage, a fake characters module and fake
-- game calls: a build without the sign-in; SB's loading screen at the accept, lifted at a message (server down, closed
-- world, ban, a license borrower's ban, then Try again) or once the list is read; no account ID: three empty slots, no list call; on the Online
-- map EVE held, the stage held for the flow and entered, the list once the stage answers on (a stage that never does:
-- the message); the creator opened on an empty slot of the map (kept, its where; refused), its result: the account ID put the
-- first time (taken, then set), the character posted, then Play; delete (the name typed again) and restore (and a purged
-- one); Play's steps from the Online map in order with its loading screen (select with no slot-1 character call, the
-- Online state, sbo-online.txt, saves online play with Zone_SBO_Online's index, the screen closed, the reload seen as
-- EVE on another map, the warp, realm on in SBO Xion, the loading screen up until then); no zone name, a refused word
-- and a reload SB never starts each show the message; an answer that comes after a close is dropped; sbo off lifts
-- the loading screen. The load to the Online map after the connect's list: the pak gate, the
-- rows, the shell with the map's arrival and no character data, saves online, Continue once saves=online, the list once
-- EVE stands on the map; Try again on the map reads the list only; a missing pak, refused rows, a shell not in time, a
-- Continue SB refused and a load that ends on another map each show 'failed' and release the pick once asked; Back
-- during the rows or the shell calls the load off; Back past Continue does nothing; a missing pak says no_map. Back on
-- the map asks SB's return to the title (EVE freed if it never comes); sbo off on the map frees EVE, asks nothing.
-- A map load declares load first (o.travel, online.mmo's realm_travel: realm wire 5): Continue, saves online play, the
-- SBO Xion warp and saves online back. Home from a mission: the state read again and written over the last Play's, the
-- reload asked from the zone she stands in, the way seen by the title's map, then Play's steps; nothing written while
-- something holds her or the server gives no state; a reload SB never starts lifts the loading screen with no message.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Flow=require('online.entry.flow')
local Shell=require('online.entry.shell')
local Json=require('online.entry.json')
local Map=require('online.entry.map.data')
local T=require('ui.text')

local calls,logs,asked,wrote,ev,loads={},{},{},{},{},{}
local api={}
function api.call(verb,path,body,done)
    calls[#calls+1]={verb=verb,path=path,body=body,done=done}
    return true
end
function api.tick() end
function api.busy() return api.held==true end
function api.forget() end
local function last() return calls[#calls] end
local function answer(status,value) last().done(status,value) end
local env={now=1796515200,wear_answer=true,signin=true,saves='main',world=false,title=true,map=nil,continued=0,
    zone_id=4321,
    xion=0,realm=0,black=false,ready=false,open_ok=true,done=nil,looks={},look_answer=true,keep_answer=true}
local stage={loading={}}
function stage.loading.show(a,b) env.black=true; ev[#ev+1]='show '..a..' | '..b; return true end
function stage.loading.hide() env.black=false; ev[#ev+1]='hide'; return true end
-- The characters module's character_title: the creator and the map's menu stage.
local chars={word='on',enter_ok=true}
function chars.open(o)
    ev[#ev+1]='creator '..o.slot..' '..tostring(o.first_time)
    if not env.open_ok then return false,'the characters module is off' end
    assert(o.keep==true and type(o.where)=='function')
    env.done,env.where=o.done,o.where
    return true
end
function chars.close() ev[#ev+1]='close creator' end
function chars.enter() ev[#ev+1]='stage enter'; return chars.enter_ok,chars.enter_ok and nil or 'no menu stage' end
function chars.state() return chars.word end
function chars.leave() ev[#ev+1]='stage leave' end
function chars.hold(fn) chars.held=fn end
-- The Online map (online/entry/map/map.lua): its pak and its rows, answered at once unless held.
local studio={pak='543_54241',rows_ok=true,hold=false,asks=0,stops=0}
function studio.gate() return studio.pak,studio.pak==nil and 'no zSBO_Online' or nil end
function studio.rows(done)
    studio.asks=studio.asks+1
    if studio.hold then studio.done=done else done(studio.rows_ok,studio.rows_ok and nil or 'ID 7132 taken') end
    return true
end
function studio.tick() studio.ticks=(studio.ticks or 0)+1 end
function studio.stop() studio.stops=studio.stops+1 end
local f=Flow.new({now=function() return env.now end,api=api,log=function(l) logs[#logs+1]=l end,
    signin=function() return env.signin end,status=function() return env.status end,
    write=function(name,text) wrote[name]=text; return true end,
    request=function(line)
        if env.refuse and line:find(env.refuse,1,true) then return false,'no link' end
        asked[#asked+1]=line
        local word=line:match('^saves online (%l+) ')
        if word=='play' or word=='hub' or word=='back' then loads[#loads+1]=line end
        return true,'asked'
    end,
    travel=function(what) loads[#loads+1]='travel '..what; return true end,
    zone_index=function(alias) env.zone=alias; return env.zone_id,env.zone_number or 0 end,
    area=function() return env.area end,
    wear=function(id) env.worn=id; return env.wear_answer,'unknown' end,
    played=function(id) env.played=id end,
    keep=function(id,look) env.kept={id=id,look=look}; return env.keep_answer,env.keep_why end,
    look=function(look)
        env.looks[#env.looks+1]=look and look.body..':'..(look.pieces.Chest or '') or 'nil'
        if env.order then env.order[#env.order+1]='look '..env.looks[#env.looks] end
        return env.look_answer,env.look_why
    end,
    saves=function() return env.saves end,
    continue=function() env.continued=env.continued+1; loads[#loads+1]='continue'; return true end,
    world=function() return env.world end,title=function() return env.title end,map=function() return env.map end,
    xion='/game/sbo_world/xion_p',stage=function() return stage end,words=function() return T.en.entry end,
    enter_xion=function() env.xion=env.xion+1; loads[#loads+1]='xion'; return true,'sbo xion: asked' end,
    realm_on=function() env.realm=env.realm+1; return true end,studio=function() return studio end,
    creator=function() return chars end,moving=function() return env.moving end,
    pawn=function(on,here) ev[#ev+1]='pawn '..tostring(on)..(here and ' here' or ''); return true end})
local function has(p) for _,l in ipairs(logs) do if l:find(p,1,true) then return true end end return false end
local function kind() return f.view().kind end
local function note() return f.view().note and f.view().note[1] end
local w=T.en.entry
-- A close on the Online map: SB's return asked, then the title seen.
local function closed()
    f.close()
    if f.loading() then
        env.title=true
        f.tick()
        env.title=false
    end
end
-- The load to the Online map once the list is read: saves=online, Continue, then EVE on the map.
local function arrive()
    env.saves='online'
    f.tick()
    env.world,env.title,env.map=true,false,Map.MAP
    f.tick()
end

-- A build without the sign-in: the message, no call, no loading screen.
env.signin=false
assert(f.open() and kind()=='message' and f.view().body[1]=='local_only' and #calls==0 and #ev==0)
f.nav('back')
assert(not f.is_open() and has('entry: flow: closed'))

-- The accept: SB's loading screen with our two lines, then the account call.
env.signin=nil -- Unread: the call is tried.
assert(f.open() and kind()=='wait' and f.view().black)
assert(ev[1]=='show '..w.connecting..' | '..w.connect_sub and #ev==1,ev[1])
assert(last().verb=='GET' and last().path=='/v1/me/account')
assert(not f.open(),'a second accept while open does nothing')
-- The server down: the loading screen goes, the message shows; then a closed world, a ban, an error, an update.
answer(0,nil)
assert(kind()=='message' and f.view().body[1]=='down' and not env.black and not f.view().black)
f.nav('select') -- Try again: the loading screen again.
assert(env.black and kind()=='wait')
answer(503,{error='world_unreachable',retry_after=60})
assert(f.view().body[1]=='world_closed' and not env.black)
f.nav('select'); answer(502,nil)
assert(f.view().body[1]=='down','a proxy with no sbo-api behind it')
-- A ban: a 403 banned with its card shows the banned pane with that card, never a load. Each such answer to a call of
-- the flow counts once for online.notices' sanction card (card()). An older server's 403 with no card: the pane with
-- its reason, no card for the notices.
local before_ban=#asked
local CARD={kind='ban',reason='Speed hack',rule='4.2',case=12,['until']=1764724800000,appeal=true}
assert(not f.banned() and f.card()==nil)
f.nav('select'); answer(403,{error='banned',reason='Speed hack',['until']=1764724800,card=CARD})
assert(kind()=='message' and f.view().body[1]=='ban' and f.view().body[2].reason=='Speed hack' and not env.black)
assert(f.banned() and f.card().n==1 and f.card().kind=='ban' and f.card().case==12 and f.card().appeal)
f.nav('select'); answer(403,{error='banned',reason='cheating'})
assert(f.view().body[1]=='ban' and f.view().body[2].reason=='cheating' and f.card().n==1)
-- A license borrower: the card's kind ban_owner, never the server's English reason.
f.nav('select'); answer(403,{error='banned',reason='The owner of the Steam license you play on is banned from Online.',
    card={kind='ban_owner',reason='x',rule='',case=0,['until']=-1,appeal=false}})
assert(f.view().body[2].kind=='ban_owner' and f.card().n==2 and f.card().kind=='ban_owner')
-- No answer because the sign-in was refused for a ban (auth=banned: the native part holds no token): the banned pane
-- with the sign-in's card, never the server-down text. A real network failure keeps the server-down text.
env.status='auth=banned 1 0 0\nacard=4 ban_owner 0 -1 0 - 78\n'
f.nav('select'); answer(0,nil)
assert(f.view().body[1]=='ban' and f.view().body[2].kind=='ban_owner' and f.view().body[2].n==4 and f.card().n==2)
-- No answer while the flow holds a ban (the sign-in's 429 after five tries in a minute, its retry wait, a network
-- failure): the ban, never the server-down text. A proxy with no sbo-api behind it: the same.
env.status='auth=unreachable 1 0 0\n'
f.nav('select'); answer(0,nil)
assert(f.view().body[1]=='ban' and f.view().body[2].kind=='ban_owner' and f.banned() and f.card().n==2)
f.nav('select'); answer(502,nil)
assert(f.view().body[1]=='ban' and f.banned())
-- Try again asks the server again: still banned, the card counts again and the pane shows; a 2xx answer says the ban
-- is gone: the flow goes on. Nothing was asked of the native part while banned.
env.status=nil
f.nav('select')
assert(last().verb=='GET' and last().path=='/v1/me/account' and kind()=='wait')
answer(403,{error='banned',card=CARD})
assert(f.view().body[1]=='ban' and f.card().n==3)
assert(#asked==before_ban,'no load while banned')
f.nav('select'); answer(200,{account_id='Lyra'})
assert(not f.banned() and has('the SBO server answered: the ban is gone') and last().path=='/v1/me/characters')
f.nav('back')
-- The sign-in's ban alone (its auth= line, no call of the flow refused): the ban is known at the next pass.
env.status='auth=banned 3 0 0 cheating\nacard=0\n'
f.tick()
assert(f.banned() and not f.is_open(),'the auth= line alone')
env.status=nil
assert(f.open()); answer(200,{account_id='Lyra'}); f.nav('back')
assert(not f.banned())
-- With no ban known, no answer shows the server-down text. The sign-in's state read after the answer (both files of
-- one native pass, read in two Lua passes): the pane at the next tick.
assert(f.open()); answer(0,nil)
assert(f.view().body[1]=='down' and not f.banned())
env.status='auth=banned 2 0 0 cheating\nacard=0\n'
f.tick()
assert(f.banned() and f.view().body[1]=='ban' and f.view().body[2].reason=='cheating')
f.nav('back')
env.status=nil
assert(f.open()); answer(200,{account_id='Lyra'}); f.nav('back')
assert(not f.banned())
-- Another caller's 403 banned (online.notices, Survival Protocol, the outfit, the rules: online/entry/api.lua's
-- banned): the ban is known, no card for the notices.
f.refused({error='banned',card=CARD})
assert(f.banned() and f.card().n==3)
-- A realm card of a ban since the first read (a kick-ban in the world, a realm join refused): the ban is known; a kick
-- is none. The next entry asks the server before anything loads.
assert(f.open()); answer(200,{account_id='Lyra'}); f.nav('back')
assert(not f.banned())
env.status='rcard=1 ban 0 -1 0 - 78\n'
f.tick()
assert(not f.banned(),'the first read only remembers')
env.status='rcard=2 kick 0 0 0 - 78\n'
f.tick()
assert(not f.banned(),'a kick is no ban')
env.status='rcard=3 ban 1 1764724800000 7 - 78\n'
f.tick()
assert(f.banned() and has('a realm card of a ban'))
assert(f.open() and last().path=='/v1/me/account' and kind()=='wait' and #asked==before_ban)
answer(403,{error='banned',card=CARD})
assert(f.view().body[1]=='ban' and #asked==before_ban)
env.status=nil
f.nav('select'); answer(500,{error='server_error'})
assert(f.view().body[1]=='server_error')
f.nav('select'); answer(426,{error='update_required'})
assert(f.view().body[1]=='update')
-- Back on a wait closes the flow and lifts the loading screen.
f.nav('select')
assert(env.black)
f.nav('back')
assert(not f.is_open() and not env.black)

-- No account ID yet: no list call; the load to the Online map: its rows, the shell with its arrival, saves online,
-- Continue, then three empty slots on the map once EVE stands there; the loading screen goes then.
local n=#calls
assert(f.open()); answer(200,{account_id=Json.null,steam_id='7656'})
assert(#calls==n+1 and kind()=='wait' and env.black and studio.asks==1 and f.loading())
assert(wrote['sbo-online.txt']==Shell.text(nil,Map.SHELL) and asked[#asked]=='saves online B07 1')
assert(wrote['sbo-online.txt']:find('\ncamp SBO_Online_Arrival\n',1,true) and not wrote['sbo-online.txt']:find('item'))
assert(has('the Online map pak zSBO_Online 543_54241: its rows asked'))
f.tick()
assert(env.continued==0 and f.is_open(),'Continue waits for saves=online')
env.saves='online'
f.tick()
assert(env.continued==1 and f.is_open() and kind()=='wait' and env.black and has('Continue asked for the Online map'))
assert(#loads==2 and loads[1]=='travel load' and loads[2]=='continue','a map load declares load first')
f.nav('back')
assert(f.is_open() and f.loading(),'Back past Continue does nothing')
f.tick()
assert(kind()=='wait','the title still shows')
env.world,env.title,env.map=true,false,Map.MAP
chars.word='entering'
ev={}
f.tick()
-- On the map: EVE held, the stage held for the flow and entered; the black stays until the stage answers on.
assert(table.concat(ev,',')=='pawn true here,stage enter' and kind()=='wait' and env.black and f.loading(),table.concat(ev,','))
assert(chars.held and chars.held()==true and has('EVE stands on the Online map: its menu stage entered'))
f.nav('back'); f.nav('select')
assert(kind()=='wait' and f.loading(),'No key while the stage enters')
f.tick()
assert(kind()=='wait' and env.black)
chars.word='on'
local under_black=nil -- The stage dressed while the black still hides it (2026-12-08: EVE showed 0.65 s first).
chars.dress=function(id) under_black=env.black and id or false; return true end
f.tick()
chars.dress=nil
assert(under_black=='eve','The stage dressed under the black, before the list shows: '..tostring(under_black))
assert(#calls==n+1 and kind()=='slots' and f.view().account==nil and next(f.view().slots)==nil and not env.black)
assert(not f.loading() and has('the menu stage answers on: the list shows'))
assert(has('account ID not chosen yet: the creator asks it') and f.view().cursor==1 and f.view().listed)
-- Up and down walk the three slots round.
f.nav('up'); assert(f.view().cursor==3); f.nav('down'); assert(f.view().cursor==1)
-- Delete on an empty slot does nothing.
f.nav('delete'); assert(kind()=='slots')
-- Enter on the empty slot: the creator on the map's stage, kept entered at its close, only on the map.
ev={}
f.nav('select')
assert(ev[1]=='creator 1 true' and kind()=='creator','the first time: the ID asked')
assert(env.where()==true)
env.map=nil; assert(env.where()==false); env.map=Map.MAP
-- Back from the creator: nothing (its own Retour); its close with nothing: the list again.
f.nav('back'); assert(kind()=='creator')
env.done(nil)
assert(kind()=='slots')
-- A refused open: the note.
env.open_ok=false
f.nav('select')
assert(kind()=='slots' and note()=='creator_off' and has('the creator did not open: the characters module is off'))
env.open_ok=true
-- The creator's result: the account ID first (taken: the list's note), then set, then the character, then Play.
f.nav('down'); f.nav('down') -- Slot 3.
f.nav('select')
assert(ev[#ev]=='creator 3 true')
local result={slot=3,id='tachy',name='Lin',sbo_id='Lyra'}
env.done(result)
assert(kind()=='wait' and last().verb=='PUT' and last().path=='/v1/me/account' and last().body.account_id=='Lyra')
answer(409,{error='account_id_taken'})
assert(kind()=='slots' and note()=='id_taken' and f.view().account==nil)
f.nav('select')
env.done(result)
answer(400,{error='bad_account_id'})
assert(note()=='id_bad')
f.nav('select'); env.done(result)
answer(200,{account_id='Lyra'})
assert(f.view().account=='Lyra' and has('account ID set'))
assert(last().verb=='POST' and last().path=='/v1/me/characters' and last().body.slot==3 and last().body.name=='Lin'
    and last().body.model=='tachy')
answer(400,{error='bad_name'})
assert(last().path=='/v1/me/characters' and last().verb=='GET')
local NEW={slots={{slot=3,character={id='c3',name='Lin',model='tachy',level=1,xp=0,play_seconds=0}}}}
answer(200,NEW)
assert(kind()=='slots' and note()=='bad_name')
-- Not the first time any more: the creator is asked with first false; created: the list, then Play on slot 3.
closed()
assert(f.open()); answer(200,{account_id='Lyra'})
answer(200,{slots={}})
f.nav('up') -- Slot 3.
f.nav('select')
assert(ev[#ev]=='creator 3 false')
env.done({slot=3,id='tachy',name='Lin'})
assert(last().verb=='POST' and last().path=='/v1/me/characters')
answer(201,{character={id='c3'}})
assert(has('character created in slot 3 as tachy') and last().verb=='GET' and last().path=='/v1/me/characters')
answer(200,NEW)
assert(kind()=='wait' and env.black and ev[#ev]=='show Loading SBO Xion... | Lin \u{B7} Level 1',ev[#ev])
assert(last().verb=='POST' and last().path=='/v1/me/characters/c3/select' and has('play slot 3 (tachy)'))
assert(f.played()==nil,'no load asked yet')
closed()
assert(not env.black,'Back before the load lifts the loading screen')

-- The slots: 1 filled, 2 deleted, 3 empty.
local SLOTS={slots={
    {slot=1,character={id='c1',name='Ana',model='raven',level=3,xp=120,play_seconds=7500,last_place='Xion',
        last_login='2026-12-04T20:00:00Z',deleted_at=Json.null,purge_at=Json.null}},
    {slot=2,character={id='c2',name='Bea',model='tachy',level=1,xp=0,play_seconds=0,last_place=Json.null,
        last_login=Json.null,deleted_at='2026-12-05T10:00:00Z',purge_at='2026-12-12T10:00:00Z'}},
    {slot=3,character=Json.null}}}
assert(f.open()); answer(200,{account_id='Lyra3'})
assert(last().verb=='GET' and last().path=='/v1/me/characters' and env.black)
answer(200,SLOTS)
local v=f.view()
assert(v.kind=='slots' and v.cursor==1 and not env.black and v.account=='Lyra3')
assert(v.slots[1].name=='Ana' and v.slots[1].level==3 and v.slots[1].play==7500 and v.slots[1].place=='Xion')
assert(v.slots[2].deleted_at and v.slots[2].purge_at=='2026-12-12T10:00:00Z' and v.slots[3]==nil)

-- Delete slot 1: the name typed again.
f.nav('delete')
assert(kind()=='delete' and f.view().field)
f.nav('back'); assert(kind()=='slots' and f.view().cursor==1)
f.nav('delete')
n=#calls
f.nav('select','ana')
assert(note()=='name_differs' and #calls==n)
f.nav('select','Ana')
assert(last().verb=='DELETE' and last().path=='/v1/me/characters/c1')
answer(200,{character={id='c1'}})
assert(has('deleted (restorable for 7 days)'))
answer(200,SLOTS)

-- Restore slot 2 (Delete does nothing on it); a purged one says so.
f.nav('down'); f.nav('delete')
assert(kind()=='slots')
f.nav('select')
assert(last().verb=='POST' and last().path=='/v1/me/characters/c2/restore')
answer(410,{error='purged'})
answer(200,SLOTS)
assert(kind()=='slots' and note()=='purged')
f.nav('select')
answer(200,{character={id='c2'}})
assert(has('slot 2 restored'))
answer(200,SLOTS)
-- Past purge_at, not purged yet: Enter does nothing (the server answers 410).
env.now=1797120000 -- 2026-12-13T00:00:00Z, after the purge_at of slot 2.
closed(); assert(f.open())
answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
assert(f.view().slots[2].purging and not f.view().slots[1].purging)
f.nav('down'); n=#calls; f.nav('select')
assert(kind()=='slots' and #calls==n and f.view().cursor==2)
env.now=1796515200
-- A click on a slot picks it: slot 1 plays.
closed(); assert(f.open()); answer(200,{account_id='Lyra3'}); answer(200,SLOTS)

-- Play slot 1, step by step, from the Online map.
assert(env.map==Map.MAP and env.world and not env.title)
ev={}
f.nav('pick',nil,1)
assert(kind()=='wait' and ev[1]=='show Loading SBO Xion... | Ana \u{B7} Level 3',ev[1])
assert(last().verb=='POST' and last().path=='/v1/me/characters/c1/select')
assert(f.played()==nil,'no character is played before the server selects one')
answer(200,{character_id='c1'})
assert(f.played()=='c1','the selected character is played (Survival Protocol names it in Online)')
assert(last().path=='/v1/me/online?character=c1')
local STATE={version=3,character='raven',character_id='c1',betacrystal=1250,
    inventory={{item='Recovery_HP_Potion',count=4}},equipped={suit_0='Recovery_HP_Potion'}}
assert(f.equipped()==nil)
answer(200,STATE)
assert(f.equipped().suit_0=='Recovery_HP_Potion','the Play keeps the server\'s equipped map (online/entry/equip.lua)')
-- The character's shell, then SB's reload of it asked with Zone_SBO_Online's FName index; the screen closes, the
-- loading screen stays.
assert(wrote['sbo-online.txt']==Shell.text(STATE) and asked[#asked]=='saves online play 4321' and env.zone==Map.ZONE)
assert(loads[#loads-1]=='travel load' and loads[#loads]=='saves online play 4321')
assert(f.played()=='c1','the played slot\'s character id, for online.tour\'s intro file')
assert(not f.is_open() and f.loading() and env.black and env.continued==1)
-- The slot's character goes to the characters module (the GET of the sign-in named the previous pick).
assert(env.worn=='raven' and has("the slot's character raven handed to the characters module"))
assert(has('written (0 entries left out); arrival at camp E04 Xion_10_EnvS_060 (the server names no camp)'))
-- The reload: nothing while EVE stands on the Online map or no world shows; then the world settles, the warp once;
-- the loading screen through both loads; realm on in SBO Xion.
f.tick(); f.tick()
assert(env.xion==0 and env.black)
env.world,env.title,env.map=false,false,'/game/art/bg/worldmap/level_p/e04'
f.tick()
assert(env.xion==0 and not has('SB reloaded the Online save'))
env.world=true
f.tick()
assert(has('SB reloaded the Online save: EVE stands on /game/art/bg/worldmap/level_p/e04'))
for _=1,Flow.SETTLE-1 do f.tick() end
assert(env.xion==0 and env.black)
f.tick()
assert(env.xion==1 and env.realm==0 and env.black)
assert(loads[#loads-1]=='travel load' and loads[#loads]=='xion')
f.tick()
assert(env.xion==1 and env.realm==0 and env.black)
-- SB refused the first warp (not in game yet): asked again each XION_RETRY passes, XION_TRIES warps at most.
for _=2,Flow.XION_RETRY do f.tick() end
assert(env.xion==2 and has('SBO Xion warp again (2 of '..Flow.XION_TRIES..')'),env.xion)
for _=1,Flow.XION_RETRY*(Flow.XION_TRIES+2) do if env.xion<Flow.XION_TRIES+1 then f.tick() end end
assert(env.xion==Flow.XION_TRIES,'At most XION_TRIES warps: '..env.xion)
env.map='/game/sbo_world/xion_p'
f.tick()
assert(env.realm==1 and not f.loading() and not env.black and has('in SBO Xion as raven: the loading screen goes'))

-- Home from a mission (home(), story.escalation's).
do
    local plays,said,calm=f.plays(),nil,true
    assert(plays==1)
    local function on(ok,why) said={ok,why} end
    local function still() if calm then return true end return false,'a scene plays' end
    env.map,env.area,env.zone_id,env.zone_number='/game/art/bg/worldmap/level_p/f02','Zone_WLA_10',77,11
    local NEW={version=3,character='raven',character_id='c1',betacrystal=1650,inventory={},equipped={}}
    -- The server gives no state, or a scene began while it answered: nothing written, nothing asked.
    n=#asked
    local old=wrote['sbo-online.txt']
    assert(f.home(still,on)==true and last().verb=='GET' and last().path=='/v1/me/online?character=c1')
    answer(0,nil)
    assert(said[1]==false and wrote['sbo-online.txt']==old and #asked==n and not f.loading() and not f.is_open())
    assert(f.home(still,on)==true)
    calm=false answer(200,NEW) calm=true
    assert(said[1]==false and said[2]:find('a scene plays',1,true) and wrote['sbo-online.txt']==old and #asked==n)
    -- No zone read, another call under way, the word refused.
    env.area=nil assert(f.home(still,on)==true) answer(200,NEW)
    assert(said[1]==false and #asked==n and wrote['sbo-online.txt']==old) env.area='Zone_WLA_10'
    api.held=true assert(f.home(still,on)==false) api.held=nil
    env.refuse='saves online hub' assert(f.home(still,on)==true) answer(200,NEW)
    assert(said[1]==false and not f.loading() and not env.black) env.refuse=nil
    -- fresh() alone, before a mission's start is made from the file: the state of now written, nothing asked, no load.
    n,old=#asked,wrote['sbo-online.txt']
    assert(f.fresh(on)==true and last().path=='/v1/me/online?character=c1')
    said=nil answer(0,nil)
    assert(said[1]==false and wrote['sbo-online.txt']==old)
    api.held=true assert(f.fresh(on)==false) api.held=nil
    assert(f.fresh(on)==true) answer(200,{version=3,character='raven',character_id='c1',betacrystal=3,inventory={},
        equipped={}})
    assert(said[1]==true and #asked==n and wrote['sbo-online.txt']~=old and not f.loading() and not env.black)
    -- Asked: the state of now, not the last Play's; the zone she stands in, not the Online map's.
    ev,said={},nil
    local looks,worn=f.look(),env.worn
    env.worn=nil
    assert(f.home(still,on)==true) answer(200,NEW)
    assert(wrote['sbo-online.txt']==Shell.text(NEW) and Shell.text(NEW)~=Shell.text(STATE))
    assert(env.zone=='Zone_WLA_10' and loads[#loads-1]=='travel load' and loads[#loads]=='saves online hub 77 11')
    assert(ev[1]=='show Loading SBO Xion... | Ana' and env.black and f.loading() and said==nil)
    assert(f.home(still,on)==false,'one way home at a time')
    -- SB started no reload: the loading screen goes, no message, she plays on. The caller asks again.
    for _=1,Flow.HOME_START do f.tick() end
    assert(said[1]==false and not f.loading() and not env.black and not f.is_open())
    -- sbo off in that wait: the load goes and the caller hears it, so it asks again after sbo on.
    said=nil
    assert(f.home(still,on)==true) answer(200,NEW)
    assert(f.loading() and said==nil)
    f.stop()
    assert(said and said[1]==false and said[2]=='sbo off' and not f.loading() and not env.black)
    -- SB's reload: the title's map, then the world, the warp, the realm. A world that never went away is no reload.
    local xion,realm=env.xion,env.realm
    said=nil
    assert(f.home(still,on)==true) answer(200,NEW)
    f.tick() f.tick()
    assert(said==nil and env.xion==xion)
    env.world,env.title=false,true f.tick()
    assert(said[1]==true and env.black)
    env.world,env.title,env.map=true,false,'/game/art/bg/worldmap/level_p/e04'
    for _=1,Flow.SETTLE+1 do f.tick() end
    assert(env.xion==xion+1)
    env.map='/game/sbo_world/xion_p' f.tick()
    assert(env.realm==realm+1 and not f.loading() and not env.black)
    -- No Play of hers, and what the last one kept stays: her outfit and her look are not sent again for it.
    assert(f.plays()==plays and f.played()=='c1' and env.worn==nil and f.look()==looks)
    assert(f.equipped().suit_0=='Recovery_HP_Potion')
    -- Out from SBO Xion to a place of SB's own maps (world.raids'): the place asked is written, SB reloads, and the load
    -- ends on that map with no warp and no realm.
    local AT={map='E03_WasteLand_P',camp='WLA_10_EnvS_179',at='1.0 2.0 3.0 4.0'}
    env.area,env.zone_id,env.zone_number,xion,realm='Zone_SBO_Xion',9,5,env.xion,env.realm
    said=nil
    assert(f.out(AT,'Wasteland',still,on)==true) answer(200,NEW)
    assert(wrote['sbo-online.txt']==Shell.text(NEW,AT) and Shell.text(NEW,AT)~=Shell.text(NEW))
    assert(loads[#loads]=='saves online hub 9 5' and env.black and f.loading())
    assert(ev[#ev]=='show Loading Wasteland... | Ana',ev[#ev])
    env.world,env.title=false,true f.tick()
    assert(said[1]==true and env.black)
    env.world,env.title,env.map=true,false,'/game/art/bg/worldmap/level_p/e03_wasteland_p'
    for _=1,Flow.SETTLE+1 do f.tick() end
    assert(not f.loading() and not env.black and env.xion==xion and env.realm==realm)
    f.tick()
    assert(env.xion==xion and env.realm==realm)
    -- The next way home writes her own place again.
    assert(f.home(still,on)==true) answer(200,NEW)
    assert(wrote['sbo-online.txt']==Shell.text(NEW))
    f.stop()
    env.worn,env.zone_id=worn,4321
end
env.map=Map.MAP -- The opens below list on the map.

-- The characters module off (its stub answers nothing) or a refused id: said, the load goes on.
env.wear_answer=nil
assert(f.open()); answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
f.nav('select'); answer(200,{character_id='c1'})
assert(f.equipped()==nil,'a new Play drops the last Play\'s equipped map until its GET answers')
answer(200,STATE)
assert(has("the slot's character raven not handed: the characters module is off") and f.loading())
f.close(); f.stop()
env.wear_answer=false
assert(f.open()); answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
f.nav('select'); answer(200,{character_id='c1'}); answer(200,STATE)
assert(has("the slot's character raven not handed: unknown") and f.loading())
f.close(); f.stop()
env.wear_answer=true
-- No Zone_SBO_Online name in this game: nothing asked, the message on the map, the loading screen lifted.
env.zone_id=nil
local n_asked=#asked
assert(f.open()); answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
f.nav('select'); answer(200,{character_id='c1'}); answer(200,STATE)
assert(#asked==n_asked and kind()=='message' and f.view().body[1]=='failed' and not f.loading() and not env.black)
assert(has('Zone_SBO_Online is no name in this game'))
env.zone_id=4321
-- The native part refuses the word: the message.
env.refuse='saves online play'
f.nav('select'); answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
f.nav('select'); answer(200,{character_id='c1'}); answer(200,STATE)
assert(kind()=='message' and not f.loading() and has('saves online play refused: no link'))
env.refuse=nil
-- An answer after a close is dropped.
closed()
assert(f.open())
local pending=last()
closed()
pending.done(200,{account_id='Lyra3'})
assert(not f.is_open() and last()==pending)
-- SB never starts the reload (its guard refused it): the message on the map after RELOAD_WAIT passes.
assert(f.open())
answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
f.nav('select')
answer(200,{character_id='c1'}); answer(200,STATE)
for _=1,Flow.RELOAD_WAIT-1 do f.tick() end
assert(f.loading() and env.black and not f.is_open())
f.tick()
assert(kind()=='message' and f.view().body[1]=='failed' and not f.loading() and not env.black)
assert(has('EVE still stands on the Online map 60 s after the reload was asked'))
-- A deleted character's select: back to the list.
f.nav('select'); answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
f.nav('select')
answer(409,{error='character_deleted'})
assert(last().path=='/v1/me/characters')
-- The creator open at a close: closed with nothing saved.
answer(200,SLOTS)
f.nav('down'); f.nav('down'); ev={}
f.nav('select')
assert(kind()=='creator' and ev[1]=='creator 3 false')
closed()
assert(ev[2]=='close creator' and not f.is_open())
env.done({slot=3,id='eve',name='X'}) -- Late: dropped.
assert(last().path=='/v1/me/characters' and last().verb=='GET')
-- sbo off: the loading screen lifted.
assert(f.open() and env.black)
f.stop()
assert(not f.is_open() and not env.black)

-- The load to the Online map's ends. On the map Try again reads the list only, with no load.
env.map=Map.MAP
local asks=studio.asks
assert(f.open()); answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
assert(kind()=='slots' and studio.asks==asks and not f.loading())
-- The stage shows the slot under the cursor: its character, EVE for a deleted or empty slot; once per change.
local worn={}
chars.dress=function(id) worn[#worn+1]=id; return true end
f.tick(); f.tick()
assert(table.concat(worn,',')=='raven','Slot 1 dressed once: '..table.concat(worn,','))
f.nav('down'); f.tick()
f.nav('down'); f.tick()
assert(table.concat(worn,',')=='raven,eve','Deleted and empty slots show EVE: '..table.concat(worn,','))
f.nav('down'); f.tick()
assert(table.concat(worn,',')=='raven,eve,raven',table.concat(worn,','))
chars.word='entering'; f.nav('down'); f.tick(); chars.word='on'
assert(#worn==3,'Nothing dressed before the stage answers on')
chars.dress=nil
closed()
-- From the title: the list read, then the load. A missing pak: the message, nothing asked of the native part.
local function title_state() env.saves,env.world,env.title,env.map='main',false,true,nil end
local function to_list() assert(f.open()); answer(200,{account_id='Lyra3'}); answer(200,SLOTS) end
title_state()
studio.pak=nil
n=#asked
to_list()
assert(kind()=='message' and f.view().body[1]=='no_map' and #asked==n and not env.black and not f.loading())
assert(has('stopped: no Online map pak: no zSBO_Online'))
studio.pak='543_54241'
-- Refused rows: the message, no shell asked.
studio.rows_ok=false
f.nav('select'); answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
assert(kind()=='message' and #asked==n and has("the Online map's rows: ID 7132 taken"))
studio.rows_ok=true
-- Back during the rows: the ask ends, a late answer is dropped.
f.close()
studio.hold=true
local stops=studio.stops
to_list()
assert(kind()=='wait' and f.loading())
local ticks=studio.ticks or 0
f.tick()
assert(studio.ticks==ticks+1,'the rows ticked while they wait')
f.nav('back')
assert(not f.is_open() and not f.loading() and studio.stops==stops+1 and not env.black and has('during its rows'))
studio.done(true)
assert(#asked==n,'a late answer writes nothing')
studio.hold=false
-- Back during the shell: the pick released.
to_list()
assert(asked[#asked]=='saves online B07 1')
f.nav('back')
assert(not f.loading() and asked[#asked]=='saves online off' and not env.black)
-- No shell in time: the message, the pick released.
to_list()
for _=1,Flow.SAVES_WAIT do f.tick() end
assert(kind()=='message' and f.view().body[1]=='failed' and asked[#asked]=='saves online off' and not f.loading())
-- Continue refused at once: the message, the pick released.
local continue=env.continued
env.saves='online'
f.nav('select'); answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
f.close() -- Not past Continue yet: called off.
assert(asked[#asked]=='saves online off' and not f.loading())
-- Continue asked but SB stays on the title: the message after TITLE_WAIT passes.
to_list()
f.tick()
assert(env.continued==continue+1 and f.loading())
for _=1,Flow.TITLE_WAIT-1 do f.tick() end
assert(f.loading() and env.black)
f.tick()
assert(kind()=='message' and asked[#asked]=='saves online off' and not f.loading() and not env.black)
assert(has('the title still shows 60 s after Continue'))
-- A load that ends on another map: the message after MAP_WAIT passes there.
f.nav('select'); answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
f.tick()
env.world,env.title,env.map=true,false,'/game/art/bg/worldmap/level_p/e04'
for _=1,Flow.MAP_WAIT-1 do f.tick() end
assert(f.loading())
f.tick()
assert(kind()=='message' and not f.loading() and has('EVE stands on /game/art/bg/worldmap/level_p/e04, not on the Online map'))
f.close()

-- The map's stage never answers on: the message on the map after STUDIO_WAIT passes, nothing released (the name goes
-- back at the title). A refused entry: the message at once.
local function to_map()
    title_state()
    to_list()
    env.saves='online'
    f.tick()
    env.world,env.title,env.map=true,false,Map.MAP
    f.tick()
end
chars.word='entering'
n=#asked
to_map()
assert(f.loading() and kind()=='wait')
for _=1,Flow.STUDIO_WAIT-1 do f.tick() end
assert(f.loading() and env.black)
f.tick()
assert(kind()=='message' and f.view().body[1]=='failed' and not f.loading() and not env.black)
assert(has('the menu stage answers entering 20 s after its entry') and asked[#asked]=='saves online B07 1')
f.close() -- On the map: SB's return asked.
f.stop()
chars.enter_ok=false
to_map()
assert(kind()=='message' and has('the menu stage not entered: no menu stage'))
chars.enter_ok,chars.word=true,'on'
f.stop()
-- Back on the list on the map: saves online back with Zone_SBO_Online's index, the screen closes, our black goes; the
-- title seen ends the wait. EVE stays held: the map change replaces her.
to_map()
f.tick()
assert(kind()=='slots')
ev={}
f.nav('back')
assert(asked[#asked]=='saves online back 4321' and not f.is_open() and f.loading() and not env.black)
assert(loads[#loads-1]=='travel load' and loads[#loads]=='saves online back 4321')
assert(not table.concat(ev,','):find('pawn') and has('saves online back asked'))
assert(not f.open(),'no open while SB returns')
env.title,env.world,env.map=true,false,nil
f.tick()
assert(not f.loading() and has('back at the title'))
-- A 403 banned on the Online map (here Play's select): SB's return to the title as Back asks it, the screen closed
-- while SB returns, then the banned pane at the title. Nothing of the Online save stays loaded.
to_map()
f.tick()
assert(kind()=='slots')
f.nav('select')
assert(last().path=='/v1/me/characters/c1/select')
answer(403,{error='banned',card={kind='ban',reason='Speed hack',rule='4.2',case=12,['until']=-1,appeal=false}})
assert(asked[#asked]=='saves online back 4321' and not f.is_open() and f.loading() and not env.black)
assert(has('banned on the Online map: saves online back asked'))
f.tick()
assert(not f.is_open(),'no pane before the title shows')
env.title,env.world,env.map=true,false,nil
f.tick()
assert(not f.loading() and kind()=='message' and f.view().body[1]=='ban' and f.view().body[2].reason=='Speed hack')
assert(f.banned())
f.nav('back')
assert(not f.is_open())
-- SB never shows the title: EVE freed and the stage left on the map after TITLE_BACK passes.
to_map()
f.tick()
f.nav('back')
ev={}
for _=1,Flow.TITLE_BACK-1 do f.tick() end
assert(f.loading() and #ev==0)
f.tick()
assert(not f.loading() and table.concat(ev,',')=='pawn false here,stage leave' and has('SB did not return to the title'))
-- No way back (the word refused): EVE freed at once.
to_map()
f.tick()
env.refuse='saves online back'
ev={}
f.nav('back')
assert(not f.loading() and table.concat(ev,',')=='pawn false here,stage leave' and has('no way back to the title: no link'))
env.refuse=nil
-- SB sets EVE's movement again on the map while the list shows: held again on the next pass, once.
to_map()
f.tick()
ev={}
env.moving=true
f.tick()
assert(table.concat(ev,',')=='pawn true here' and has('EVE moves on the Online map: held again'))
env.moving=false
f.tick()
assert(table.concat(ev,',')=='pawn true here')
-- After Back no hold: SB's return to the title runs.
env.moving=true
f.nav('back')
ev={}
f.tick()
assert(#ev==0 and f.loading())
env.moving=false
env.title,env.world,env.map=true,false,nil
f.tick()
-- sbo off on the list on the map: EVE shown, never asked to walk (the map has no collision), the stage left, nothing
-- asked. No hold after it.
to_map()
f.tick()
n=#asked
ev={}
f.stop()
assert(#asked==n and not f.is_open() and table.concat(ev,',')=='pawn false here,stage leave')
env.moving=true
f.tick()
assert(table.concat(ev,',')=='pawn false here,stage leave')
env.moving=false

-- The server's look of a slot (character.look): read when it holds a body and pieces of words; none for JSON null,
-- a missing look or another shape. Its key sorts the pieces by slot.
local L=Flow.look_of({body='SBO_Eve',pieces={Chest='CI_Tee',Cape='CI_Scarf'}})
assert(L.body=='SBO_Eve' and L.pieces.Chest=='CI_Tee' and Flow.look_key(L)=='SBO_Eve Cape=CI_Scarf Chest=CI_Tee')
assert(Flow.look_of(Json.null)==nil and Flow.look_of(nil)==nil and Flow.look_of({body='SBO_Eve'})==nil)
assert(Flow.look_of({body='SBO_Eve',pieces={Chest=3}})==nil and Flow.look_of({body=1,pieces={}})==nil)
assert(Flow.look_key(nil)=='-' and Flow.look_key(Flow.look_of({body='SBO_Eve',pieces={}}))=='SBO_Eve ')
-- SB stock pieces over the suit of her save: body JSON null, a piece needed. A look of nothing is no look.
local B=Flow.look_of({body=Json.null,pieces={Hair='SB.Hair_01'}})
assert(B and B.body==nil and B.pieces.Hair=='SB.Hair_01' and Flow.look_key(B)=='- Hair=SB.Hair_01')
assert(Flow.look_of({body=Json.null,pieces={}})==nil and Flow.look_of({body=false,pieces={Hair='SB.Hair_01'}})==nil)
-- Only JSON null means no body: a look with no body key is a shape this client does not read.
assert(Flow.look_of({pieces={Hair='SB.Hair_01'}})==nil)
assert(Flow.look_key(Flow.look_of({body='SB.BS_Nikke_06',pieces={}}))=='SB.BS_Nikke_06 ')
-- A look this client cannot read is no known look: the closet keeps its own then. JSON null is a known 'none'.
local ODD={slots={{slot=1,character={id='q1',name='Q',model='eve',level=1,deleted_at=Json.null,purge_at=Json.null,
    look={body='SBO_Eve',pieces={Chest=7}}}}}}
-- The stage wears the slot under the cursor's closet look on EVE: asked once, again while the closet says no studio
-- (logged once), SB's look back for an EVE slot with no look, never on another character, taken off before another
-- character's dress (its give-back would put EVE's parts over hers), again on EVE after another character.
local LOOKS={slots={
    {slot=1,character={id='e1',name='Ana',model='eve',level=3,deleted_at=Json.null,purge_at=Json.null,
        look={body='SBO_Eve',pieces={Chest='CI_Tee'}}}},
    {slot=2,character={id='e2',name='Bea',model='eve',level=1,deleted_at=Json.null,purge_at=Json.null,look=Json.null}},
    {slot=3,character={id='r3',name='Cy',model='raven',level=1,deleted_at=Json.null,purge_at=Json.null,
        look={body='SBO_Eve',pieces={Chest='CI_Tee'}}}}}}
title_state()
assert(f.open()); answer(200,{account_id='Lyra3'}); answer(200,LOOKS)
env.saves='online'; f.tick()
env.world,env.title,env.map=true,false,Map.MAP; f.tick()
local worn={}
chars.dress=function(id) worn[#worn+1]=id; return true end
env.looks,env.look_answer,env.look_why={},false,'no studio'
f.tick()
assert(kind()=='slots' and table.concat(worn,',')=='eve' and table.concat(env.looks,',')=='SBO_Eve:CI_Tee',
    table.concat(env.looks,','))
f.tick()
assert(table.concat(env.looks,',')=='SBO_Eve:CI_Tee,SBO_Eve:CI_Tee','asked again while the studio is not found')
local waits=0
for _,l in ipairs(logs) do if l:find('closet look SBO_Eve Chest=CI_Tee waits: no studio',1,true) then waits=waits+1 end end
assert(waits==1,'the wait logged once: '..waits)
env.look_answer,env.look_why=true,nil
f.tick(); f.tick()
assert(#env.looks==3 and has('the stage wears the slot\'s closet look SBO_Eve Chest=CI_Tee'),#env.looks)
f.nav('down'); f.tick() -- EVE with no look: SB's look back, no new dress (the same character).
assert(table.concat(worn,',')=='eve' and env.looks[4]=='nil' and #env.looks==4)
f.nav('down'); f.tick() -- Raven: her dress, no look (none is on).
assert(table.concat(worn,',')=='eve,raven' and #env.looks==4)
f.nav('up'); f.nav('up'); f.tick() -- EVE again after Raven: dressed, then her look again.
assert(table.concat(worn,',')=='eve,raven,eve' and env.looks[5]=='SBO_Eve:CI_Tee' and #env.looks==5)
env.order={}
chars.dress=function(id) worn[#worn+1]=id; env.order[#env.order+1]='dress '..id; return true end
f.nav('up'); f.tick() -- From EVE in her look straight to Raven (the cursor wraps): the look off first.
assert(table.concat(env.order,',')=='look nil,dress raven',table.concat(env.order,','))
env.order=nil
chars.dress=function(id) worn[#worn+1]=id; return true end
f.nav('down'); f.tick()
assert(env.looks[#env.looks]=='SBO_Eve:CI_Tee' and worn[#worn]=='eve')
-- Play: the closet told the slot's id and keeps the server's look; the look comes off the stage with the list.
local n_looks=#env.looks
f.nav('select')
assert(env.looks[n_looks+1]=='nil' and #env.looks==n_looks+1,'the stage\'s look taken off when the list goes')
answer(200,{character_id='e1'})
assert(env.played=='e1' and env.kept.id=='e1' and Flow.look_key(env.kept.look)=='SBO_Eve Chest=CI_Tee')
assert(f.look().look==env.kept.look and has('the closet keeps SBO_Eve Chest=CI_Tee for e1'))
local first=f.look()
chars.dress=nil
f.stop()
-- A Play of a slot with no look: the closet keeps none; refused: logged. A new table each Play.
title_state()
assert(f.open()); answer(200,{account_id='Lyra3'}); answer(200,LOOKS)
env.saves='online'; f.tick()
env.world,env.title,env.map=true,false,Map.MAP; f.tick(); f.tick()
assert(kind()=='slots')
f.nav('down')
env.keep_answer,env.keep_why=false,'unknown_body'
f.nav('select'); answer(200,{character_id='e2'})
assert(env.kept.id=='e2' and env.kept.look==nil and f.look()~=first and f.look().look==nil)
assert(has('the closet keeps - for e2: refused (unknown_body)'))
env.keep_answer,env.keep_why=true,nil
f.stop()
-- sbo off on the list takes the look off the stage. A server with no look route (no look key): the closet keeps its
-- own, no look is known for the sender.
local OLD={slots={{slot=1,character={id='o1',name='Ola',model='eve',level=1,deleted_at=Json.null,purge_at=Json.null}},
    {slot=2,character={id='e1',name='Ana',model='eve',level=3,deleted_at=Json.null,purge_at=Json.null,
        look={body='SBO_Eve',pieces={Chest='CI_Tee'}}}}}}
local function to_old()
    title_state()
    assert(f.open()); answer(200,{account_id='Lyra3'}); answer(200,OLD)
    env.saves='online'; f.tick()
    env.world,env.title,env.map=true,false,Map.MAP; f.tick(); f.tick()
    assert(kind()=='slots')
end
chars.dress=function() return true end
to_old()
f.nav('down'); f.tick()
assert(env.looks[#env.looks]=='SBO_Eve:CI_Tee')
f.stop()
assert(env.looks[#env.looks]=='nil','sbo off takes the stage\'s look off')
to_old()
env.kept=nil
f.nav('select'); answer(200,{character_id='o1'})
assert(env.played=='o1' and env.kept==nil and f.look()==nil)
assert(has('the SBO server gives no closet look for o1: the closet keeps its own'))
f.stop()
title_state()
assert(f.open()); answer(200,{account_id='Lyra3'}); answer(200,ODD)
env.saves='online'; f.tick()
env.world,env.title,env.map=true,false,Map.MAP; f.tick(); f.tick()
env.kept=nil
f.nav('select'); answer(200,{character_id='q1'})
assert(env.kept==nil and f.look()==nil and has('gives no closet look for q1'))
-- The closet module off: nothing put on, so nothing taken off and no line says so.
f.stop()
env.look_answer,env.look_why=nil,nil
to_old()
f.nav('down'); f.tick()
local offs=0
for _,l in ipairs(logs) do if l:find('closet look taken off',1,true) then offs=offs+1 end end
f.stop()
local offs2=0
for _,l in ipairs(logs) do if l:find('closet look taken off',1,true) then offs2=offs2+1 end end
assert(offs2==offs,'nothing was put on: nothing taken off')
env.look_answer=true
chars.dress=nil
f.stop()
print('online.entry flow_test ok')
