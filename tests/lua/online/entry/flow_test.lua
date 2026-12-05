-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The title's Online flow (online/entry/flow.lua) over a fake server and fake game calls: a build without the sign-in,
-- a server down, a closed world, a ban, then Try again; the account ID screen (empty, taken, bad, set); the slot screen
-- with a filled, a deleted and an empty slot; create (the name, the character list, the POST and its refusals); delete
-- (the name typed again); restore (and a purged one); Play's steps in order (select with no slot-1 character call, the Online
-- state, coop-online.txt, saves online, Continue once saves=online, the warp after the load, realm on in SBO Xion);
-- Back during the shell's write calls the load off; an answer that comes after a close is dropped.
package.path='mod/StellarCoop/Scripts/?.lua;'..package.path
local Flow=require('online.entry.flow')
local Shell=require('online.entry.shell')
local Json=require('online.entry.json')

local calls,logs,asked,wrote={},{},{},{}
local api={}
function api.call(verb,path,body,done)
    calls[#calls+1]={verb=verb,path=path,body=body,done=done}
    return true
end
function api.tick() end
function api.forget() end
local function last() return calls[#calls] end
local function answer(status,value) last().done(status,value) end
local env={now=1796515200,wear_answer=true,signin=true,saves='main',world=false,title=true,map=nil,ban=nil,continued=0,xion=0,realm=0,chr=nil}
local ROSTER={{id='eve',name='EVE'},{id='tachy',name='Tachy'},{id='raven',name='Raven'}}
local f=Flow.new({now=function() return env.now end,api=api,log=function(l) logs[#logs+1]=l end,
    signin=function() return env.signin end,ban=function() return env.ban end,roster=function() return ROSTER end,
    write=function(name,text) wrote[name]=text; return true end,
    request=function(line) asked[#asked+1]=line; return true,'asked' end,
    wear=function(id) env.worn=id; return env.wear_answer,'unknown' end,
    saves=function() return env.saves end,
    continue=function() env.continued=env.continued+1; return true end,
    world=function() return env.world end,title=function() return env.title end,map=function() return env.map end,
    xion='/game/sbo_world/xion_p',
    enter_xion=function() env.xion=env.xion+1; return true,'coop xion: asked' end,
    realm_on=function() env.realm=env.realm+1; return true end,
    -- The slot-1 route (PUT /v1/me/character) would rewrite slot 1: the flow never calls it.
    realm_character=function() error('the flow called the slot-1 character route') end})
local function has(p) for _,l in ipairs(logs) do if l:find(p,1,true) then return true end end return false end
local function kind() return f.view().kind end
local function ids()
    local out={}
    for _,it in ipairs(f.view().items) do out[#out+1]=it.id..(it.n or '') end
    return table.concat(out,',')
end

-- A build without the sign-in: the message, no call.
env.signin=false
assert(f.open() and kind()=='message' and f.view().body[1]=='local_only' and #calls==0)
assert(ids()=='retry,back')
f.nav('back')
assert(not f.is_open() and has('entry: flow: closed'))

-- The server down, then a closed world, then a ban (its reason from the answer, else from the auth line).
env.signin=nil -- Unread: the call is tried.
assert(f.open() and kind()=='wait' and f.view().body[1]=='connecting' and ids()=='back')
assert(last().verb=='GET' and last().path=='/v1/me/account')
assert(not f.open(),'a second accept while open does nothing')
answer(0,nil)
assert(kind()=='message' and f.view().body[1]=='down')
f.nav('select') -- Try again.
answer(503,{error='world_unreachable',retry_after=60})
assert(f.view().body[1]=='world_closed')
f.nav('select')
answer(502,nil)
assert(f.view().body[1]=='down','a proxy with no sbo-api behind it')
f.nav('select')
answer(403,{error='banned',reason='cheating'})
assert(f.view().body[1]=='banned' and f.view().body[2]=='cheating')
f.nav('select')
env.ban='spam'
answer(403,{error='banned'})
assert(f.view().body[2]=='spam')
f.nav('select')
answer(500,{error='server_error'})
assert(f.view().body[1]=='server_error')
f.nav('select')
answer(426,{error='update_required'})
assert(f.view().body[1]=='update')

-- No account ID: the ID screen.
f.nav('select')
answer(200,{account_id=Json.null,steam_id='7656'})
assert(kind()=='account' and ids()=='field,confirm,back' and f.view().field)
local sent=#calls
f.nav('select','   ')
assert(kind()=='account' and f.view().note[1]=='id_bad' and #calls==sent,'an empty ID is not sent')
f.nav('select',' Lyra ')
assert(last().verb=='PUT' and last().path=='/v1/me/account' and last().body.account_id=='Lyra')
answer(409,{error='account_id_taken'})
assert(kind()=='account' and f.view().note[1]=='id_taken')
f.nav('down') -- On Confirm: the field's text still goes.
f.nav('select','Lyra2')
answer(400,{error='bad_account_id'})
assert(f.view().note[1]=='id_bad')
-- A name sanction: the title's message (staff lift it), then Try again.
f.nav('select','Lyra3')
answer(403,{error='name_sanction'})
assert(kind()=='message' and f.view().body[1]=='name_sanction' and ids()=='retry,back')
f.nav('select')
answer(200,{account_id=Json.null,steam_id='7656'})
assert(kind()=='account')
f.nav('select','Lyra3')
answer(200,{account_id='Lyra3'})
assert(last().verb=='GET' and last().path=='/v1/me/characters')

-- The slots: 1 filled, 2 deleted, 3 empty.
local SLOTS={slots={
    {slot=1,character={id='c1',name='Ana',model='raven',level=3,xp=120,play_seconds=7500,last_place='Xion',
        last_login='2026-12-04T20:00:00Z',deleted_at=Json.null,purge_at=Json.null}},
    {slot=2,character={id='c2',name='Bea',model='tachy',level=1,xp=0,play_seconds=0,last_place=Json.null,
        last_login=Json.null,deleted_at='2026-12-05T10:00:00Z',purge_at='2026-12-12T10:00:00Z'}},
    {slot=3,character=Json.null}}}
answer(200,SLOTS)
local v=f.view()
assert(v.kind=='slots' and ids()=='slot1,slot2,slot3,back' and v.cursor==1)
assert(v.slots[1].name=='Ana' and v.slots[1].level==3 and v.slots[1].play==7500 and v.slots[1].place=='Xion')
assert(v.slots[2].deleted_at and v.slots[2].purge_at=='2026-12-12T10:00:00Z' and v.slots[3]==nil)

-- Create in the empty slot: the name and the character, the refusals, then the POST.
f.nav('down'); f.nav('down')
f.nav('select')
assert(kind()=='create' and ids()=='field,character,create,back' and f.view().model.id=='eve')
f.nav('down')
f.nav('right'); f.nav('right'); f.nav('right'); f.nav('right') -- Round the three, to Tachy.
assert(f.view().model.id=='tachy')
f.nav('left')
assert(f.view().model.id=='eve')
f.nav('right')
f.nav('down')
local n=#calls
f.nav('select','  ')
assert(kind()=='create' and f.view().note[1]=='bad_name' and #calls==n)
f.nav('select','Cleo')
assert(last().verb=='POST' and last().path=='/v1/me/characters' and last().body.slot==3
    and last().body.name=='Cleo' and last().body.model=='tachy')
answer(400,{error='bad_model'})
assert(kind()=='create' and f.view().note[1]=='bad_model' and f.view().cursor==2)
f.nav('select','Cleo') -- On the character row: the next one.
assert(f.view().model.id=='raven' and #calls==n+1)
f.nav('down')
f.nav('select','Cleo')
answer(409,{error='slot_taken'})
assert(last().path=='/v1/me/characters')
answer(200,SLOTS)
assert(kind()=='slots' and f.view().note[1]=='slot_taken')
f.nav('select') -- Slot 3 still empty here: create again.
f.nav('select','Cleo')
answer(201,{character={id='c3'}})
assert(last().verb=='GET' and last().path=='/v1/me/characters' and has('character created in slot 3 as eve'))
answer(200,SLOTS)

-- Delete slot 1: Back on the choose screen, then the name typed again.
f.nav('up'); f.nav('up')
assert(f.view().cursor==1)
f.nav('select')
assert(kind()=='choose' and ids()=='play,delete,back')
f.nav('back')
assert(kind()=='slots')
f.nav('select'); f.nav('down'); f.nav('select')
assert(kind()=='delete' and ids()=='field,delete,back')
n=#calls
f.nav('select','ana')
assert(f.view().note[1]=='name_differs' and #calls==n)
f.nav('select','Ana')
assert(last().verb=='DELETE' and last().path=='/v1/me/characters/c1')
answer(200,{character={id='c1'}})
assert(has('deleted (restorable for 7 days)'))
answer(200,SLOTS)

-- Restore slot 2; a purged one says so.
f.nav('down'); f.nav('select')
assert(kind()=='choose' and ids()=='restore,back')
f.nav('select')
assert(last().verb=='POST' and last().path=='/v1/me/characters/c2/restore')
answer(410,{error='purged'})
answer(200,SLOTS)
assert(kind()=='slots' and f.view().note[1]=='purged')
f.nav('select'); f.nav('select')
answer(200,{character={id='c2'}})
assert(has('slot 2 restored'))
answer(200,SLOTS)
-- Past purge_at, not purged yet: no Restore (the server answers 410), Back alone.
assert(not f.view().slots[2].purging)
env.now=1797120000 -- 2026-12-13T00:00:00Z, after the purge_at of slot 2.
f.nav('back'); assert(f.open())
answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
assert(f.view().slots[2].purging and not f.view().slots[1].purging)
f.nav('select') -- The cursor stays on slot 2.
assert(kind()=='choose' and ids()=='back')
f.nav('select')
assert(kind()=='slots' and f.view().cursor==2)
env.now=1796515200

-- Play slot 1, step by step.
f.nav('up'); f.nav('select'); f.nav('select')
assert(kind()=='wait' and f.view().body[1]=='loading' and f.view().body[2]=='Ana')
assert(last().verb=='POST' and last().path=='/v1/me/characters/c1/select')
answer(200,{character_id='c1'})
assert(last().path=='/v1/me/online?character=c1')
local STATE={version=3,character='raven',character_id='c1',betacrystal=1250,
    inventory={{item='Recovery_HP_Potion',count=4}},equipped={suit_0='Recovery_HP_Potion'}}
answer(200,STATE)
assert(wrote['coop-online.txt']==Shell.text(STATE) and asked[#asked]=='saves online B07 1')
-- The slot's character goes to the characters module (the GET of the sign-in named the previous pick).
assert(env.worn=='raven' and has("the slot's character raven handed to the characters module"))
assert(has('written (0 entries left out); arrival at camp E04 Xion_10_EnvS_060 (the server names no camp)'))
-- Continue waits for saves=online.
f.tick(); f.tick()
assert(env.continued==0 and f.is_open())
env.saves='online'
f.tick()
assert(env.continued==1 and not f.is_open() and f.loading())
-- The load: nothing at the title or before the world settled; the warp once; realm on in SBO Xion.
for _=1,Flow.SETTLE+2 do f.tick() end
assert(env.xion==0)
env.world,env.title=true,false
for _=1,Flow.SETTLE-1 do f.tick() end
assert(env.xion==0)
f.tick()
assert(env.xion==1 and env.realm==0)
f.tick()
assert(env.xion==1 and env.realm==0)
env.map='/game/sbo_world/xion_p'
f.tick()
assert(env.realm==1 and not f.loading() and has('in SBO Xion as raven; realm on: asked'))

-- The characters module off (its stub answers nothing) or a refused id: said, the load goes on.
env.wear_answer=nil
assert(f.open()); answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
f.nav('select'); f.nav('select'); answer(200,{character_id='c1'}); answer(200,STATE)
assert(has("the slot's character raven not handed: the characters module is off") and f.loading())
f.close(); f.stop()
env.wear_answer=false
assert(f.open()); answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
f.nav('select'); f.nav('select'); answer(200,{character_id='c1'}); answer(200,STATE)
assert(has("the slot's character raven not handed: unknown") and f.loading())
f.close(); f.stop()
env.wear_answer=true
-- Back while the shell is written: the load called off, the pick released.
env.saves,env.world,env.title,env.map='main',false,true,nil
assert(f.open())
answer(200,{account_id='Lyra3'})
answer(200,SLOTS)
f.nav('select'); f.nav('select')
answer(200,{character_id='c1'})
answer(200,STATE)
assert(asked[#asked]=='saves online B07 1' and f.loading())
f.nav('back')
assert(not f.is_open() and not f.loading() and asked[#asked]=='saves online off')
-- An answer after a close is dropped.
assert(f.open())
local pending=last()
f.close()
pending.done(200,{account_id='Lyra3'})
assert(not f.is_open() and last()==pending)
-- No shell in time: the message.
assert(f.open())
answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
f.nav('select'); f.nav('select')
answer(200,{character_id='c1'}); answer(200,STATE)
for _=1,Flow.SAVES_WAIT do f.tick() end
assert(kind()=='message' and f.view().body[1]=='failed' and not f.loading() and env.continued==1)
assert(asked[#asked]=='saves online off','the shell timeout releases the pick')
-- Continue asked but SB stays on the title: the load stops, the pick is released, the entry opens again.
f.nav('select'); answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
f.nav('select'); f.nav('select')
answer(200,{character_id='c1'}); answer(200,STATE)
env.saves='online'
f.tick()
assert(env.continued==2 and not f.is_open() and f.loading())
env.saves='main'
for _=1,Flow.TITLE_WAIT-1 do f.tick() end
assert(f.loading() and not f.is_open() and asked[#asked]=='saves online B07 1')
f.tick()
assert(not f.loading() and kind()=='message' and f.view().body[1]=='failed' and asked[#asked]=='saves online off')
assert(has('the title still shows 60 s after Continue'))
-- A deleted character's select: back to the slots.
f.nav('select'); answer(200,{account_id='Lyra3'}); answer(200,SLOTS)
f.nav('select'); f.nav('select')
answer(409,{error='character_deleted'})
assert(last().path=='/v1/me/characters')
f.stop()
assert(not f.is_open())
print('online.entry flow_test ok')
