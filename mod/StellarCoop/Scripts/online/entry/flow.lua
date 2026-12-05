-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The title's Online flow, the logic (online/entry/ui/screen.lua draws it on the kit). Accept on the title's Online entry
-- opens it:
-- 1. Connect: the sign-in and GET /v1/me/account (online/entry/api.lua). A build without the SBO sign-in, a server that
--    does not answer, a closed world, a ban or an error each show a message on the title with Try again and Back.
--    Solo play stays open.
-- 2. No account ID: the ID screen (one text field, the warning that the ID is permanent, the server's taken or bad).
--    A name sanction is a message on the title: staff lift it.
-- 3. The slot screen: GET /v1/me/characters, three slots. A filled slot offers Play and Delete, a deleted one Restore
--    until its purge_at (then Back alone: it is being deleted), an empty one opens the create screen. Back closes the
--    flow.
-- 4. Create: the character's name (free, not unique) and the character from the roster, POST, back to the slots.
-- 5. Delete: the character's name typed again, DELETE (the server keeps it 7 days), back to the slots.
-- 6. Play: POST select (the server's selected character: the realm join and the stored pick read it), never the slot-1
--    route PUT /v1/me/character; GET /v1/me/online?character=<id>, coop-online.txt written (online/entry/shell.lua),
--    "saves online <TEMPLATE>" asked (online.saves' native word: the shell written from the template, the save name
--    switched to Onln, Continue's pick held on the shell). The Online state's character goes to the characters module
--    (o.wear: worn after the load, as the GET of the sign-in was sent before the select). Then once the slot line
--    says saves=online SB's Continue
--    (online/entry/engine.lua's continue). After the load: SBO Xion's enter warp (world.maps.sboxion), then once EVE
--    stands in SBO Xion realm on (online.mmo). Every step logs one "entry: flow:" line.
-- view() gives the screen to draw: its kind, the words' keys and the focusable items with the cursor.
local Shell=require('online.entry.shell')
local Flow={}
-- The template of the shell (a shortcut save: online/saves/shell.h). shortcut: one fixed template; take the one she
-- picks for the Online world once she has picked it.
Flow.TEMPLATE='B07 1'
Flow.ONLINE_FILE='coop-online.txt' -- online/saves/shell.h's kInput.
-- 250 ms passes: the shell's write and switch at most; the world settled before the warp; the warp at most; the title
-- still shown with no world after Continue (SB refused it: its slot popup, a fade held, the early map exit).
Flow.SAVES_WAIT,Flow.SETTLE,Flow.XION_WAIT,Flow.TITLE_WAIT=120,8,240,240
Flow.SLOTS=3
local function text_of(v) return type(v)=='string' and v or nil end

-- o: api (online/entry/api.lua), log(line), signin() -> true, false (a build without the sign-in) or nil (unread),
-- ban() -> the auth line's ban reason or nil, roster() -> {{id=,name=},...}, write(name, text) -> ok, why,
-- request(line) -> ok, why, wear(id) -> true, false and why, or nil (the characters module off), saves() -> the slot line's saves word or nil, continue() -> ok, why, world() -> a save is
-- loaded, map() -> EVE's map or nil, xion (the SBO Xion map path), enter_xion() -> ok, why, realm_on() -> ok, why,
-- title() -> the title screen shows, now() -> Unix s (os.time by default).
function Flow.new(o)
    local api,log,now=o.api,o.log,o.now or os.time
    local self={}
    local screen='closed' -- closed, wait, message, account, slots, choose, create, delete.
    local cursor,body,note=1,nil,nil -- body: {key, arg}; note: {key, arg} under the field.
    local slots={} -- The server's three entries: nil (empty) or the character.
    local slot=1 -- The slot the choose, create and delete screens are about.
    local model=1 -- The create screen's roster index.
    local gen=0 -- Raised at each close: an answer of an older generation is dropped.
    local load=nil -- The load after Play: {step=, char=, passes=}.
    local typed='' -- The field's text as the view last gave it.

    local function items()
        if screen=='wait' then return {{id='back'}} end
        if screen=='message' then return {{id='retry'},{id='back'}} end
        if screen=='account' then return {{id='field'},{id='confirm'},{id='back'}} end
        if screen=='slots' then return {{id='slot',n=1},{id='slot',n=2},{id='slot',n=3},{id='back'}} end
        if screen=='choose' then
            local c=slots[slot]
            if c and c.purging then return {{id='back'}} end -- Past purge_at: the server answers 410.
            if c and c.deleted_at then return {{id='restore'},{id='back'}} end
            return {{id='play'},{id='delete'},{id='back'}}
        end
        if screen=='create' then return {{id='field'},{id='character'},{id='create'},{id='back'}} end
        if screen=='delete' then return {{id='field'},{id='delete'},{id='back'}} end
        return {}
    end
    local function show(kind,c,b,n)
        screen,cursor,body,note=kind,c or 1,b,n
        log('entry: flow: screen '..kind..(b and ' ('..b[1]..')' or '')..(n and ' note '..n[1] or ''))
    end
    -- A failed call as the title's message.
    local function failed(status,v)
        local err=type(v)=='table' and text_of(v.error) or nil
        local key='server_error'
        if status==0 or (status==502 or status==503 or status==504) and not err then key='down'
        elseif err=='world_unreachable' then key='world_closed'
        elseif status==403 and err=='banned' then key='banned'
        elseif status==426 or status==403 and err and err:find('version') then key='update' end
        local arg=key=='banned' and (text_of(v.reason) or o.ban()) or nil
        show('message',1,{key,arg})
    end
    -- call(verb, path, body, on(status, value)): on runs only while this generation stands.
    local function call(verb,path,b,on)
        local g=gen
        local ok,why=api.call(verb,path,b,function(status,v) if g==gen then on(status,v) end end)
        if not ok then
            log('entry: flow: call refused: '..tostring(why))
            failed(0,nil)
        end
    end
    local function load_slots(n)
        call('GET','/v1/me/characters',nil,function(status,v)
            local list=status==200 and type(v)=='table' and type(v.slots)=='table' and v.slots or nil
            if not list then return failed(status,v) end
            slots={}
            for _,e in ipairs(list) do
                local i=type(e)=='table' and math.tointeger(e.slot)
                if i and i>=1 and i<=Flow.SLOTS and type(e.character)=='table' and text_of(e.character.id) then
                    local c=e.character
                    slots[i]={id=c.id,name=text_of(c.name) or '',model=text_of(c.model) or '',
                        level=math.tointeger(c.level) or 1,xp=math.tointeger(c.xp) or 0,
                        play=math.tointeger(c.play_seconds) or 0,place=text_of(c.last_place),
                        login=text_of(c.last_login),deleted_at=text_of(c.deleted_at),purge_at=text_of(c.purge_at)}
                    local purge=slots[i].deleted_at and slots[i].purge_at
                    -- ISO 8601 UTC, compared on its first 19 characters (the server may add milliseconds).
                    slots[i].purging=purge and purge:sub(1,19)<=os.date('!%Y-%m-%dT%H:%M:%S',now()) or nil
                end
            end
            show('slots',math.min(slot,Flow.SLOTS),nil,n)
        end)
    end
    local function connect()
        if o.signin()==false then return show('message',1,{'local_only'}) end
        show('wait',1,{'connecting'})
        call('GET','/v1/me/account',nil,function(status,v)
            if status~=200 or type(v)~='table' then return failed(status,v) end
            if text_of(v.account_id) then
                log('entry: flow: account ID set')
                return load_slots()
            end
            show('account')
        end)
    end
    local function set_account(id)
        id=id:match('^%s*(.-)%s*$')
        if id=='' then return show('account',1,nil,{'id_bad'}) end
        show('wait',1,{'connecting'})
        call('PUT','/v1/me/account',{account_id=id},function(status,v)
            local err=type(v)=='table' and v.error
            if status==200 or status==409 and err=='account_id_locked' then return load_slots() end
            if status==409 and err=='account_id_taken' then return show('account',1,nil,{'id_taken'}) end
            if status==400 and err=='bad_account_id' then return show('account',1,nil,{'id_bad'}) end
            -- A name sanction with no account ID yet: only staff lift it.
            if status==403 and err=='name_sanction' then return show('message',1,{'name_sanction'}) end
            failed(status,v)
        end)
    end
    local function create(name)
        name=name:match('^%s*(.-)%s*$')
        if name=='' then return show('create',1,nil,{'bad_name'}) end
        local pick=o.roster()[model]
        if not pick then return show('create',2,nil,{'bad_model'}) end
        show('wait',1,{'connecting'})
        call('POST','/v1/me/characters',{slot=slot,name=name,model=pick.id},function(status,v)
            local err=type(v)=='table' and v.error
            if status==201 or status==200 then
                log('entry: flow: character created in slot '..slot..' as '..pick.id)
                return load_slots()
            end
            if status==409 and err=='slot_taken' then return load_slots({'slot_taken'}) end
            if status==409 and err=='account_id_required' then return show('account') end
            if status==400 and err=='bad_name' then return show('create',1,nil,{'bad_name'}) end
            if status==400 and err=='bad_model' then return show('create',2,nil,{'bad_model'}) end
            failed(status,v)
        end)
    end
    local function delete(typed_name)
        local c=slots[slot]
        if not c then return load_slots() end
        if typed_name~=c.name then return show('delete',1,nil,{'name_differs'}) end
        show('wait',1,{'connecting'})
        call('DELETE','/v1/me/characters/'..c.id,nil,function(status,v)
            if status~=200 then return failed(status,v) end
            log('entry: flow: character in slot '..slot..' deleted (restorable for 7 days)')
            load_slots()
        end)
    end
    local function restore()
        local c=slots[slot]
        if not c then return load_slots() end
        show('wait',1,{'connecting'})
        call('POST','/v1/me/characters/'..c.id..'/restore',nil,function(status,v)
            if status==200 then
                log('entry: flow: character in slot '..slot..' restored')
                return load_slots()
            end
            if status==410 then return load_slots({'purged'}) end
            failed(status,v)
        end)
    end
    -- The load's steps after the select (see the top). A load stopped after "saves online" releases the pick.
    local function stop_load(why)
        log('entry: flow: load stopped: '..why)
        if load and (load.step=='shell' or load.step=='world') then
            local _,off=o.request('saves online off')
            log('entry: flow: saves online off: '..tostring(off))
        end
        load=nil
        show('message',1,{'failed'})
    end
    local function play()
        local c=slots[slot]
        if not c or c.deleted_at then return load_slots() end
        show('wait',1,{'loading',c.name})
        log('entry: flow: play slot '..slot..' ('..c.model..')')
        call('POST','/v1/me/characters/'..c.id..'/select',nil,function(status,v)
            local err=type(v)=='table' and v.error
            if status==409 and err=='character_deleted' then return load_slots() end
            if status~=200 then return failed(status,v) end
            call('GET','/v1/me/online?character='..c.id,nil,function(st,state)
                if st~=200 or type(state)~='table' then return failed(st,state) end
                local id=text_of(state.character)
                local took,terr=o.wear(id)
                log('entry: flow: the slot\'s character '..tostring(id)..(took==true and ' handed to the characters module'
                    or took==nil and ' not handed: the characters module is off' or ' not handed: '..tostring(terr)))
                local text,skipped,why=Shell.text(state)
                local wrote,werr=o.write(Flow.ONLINE_FILE,text)
                if not wrote then return stop_load(Flow.ONLINE_FILE..' not written: '..tostring(werr)) end
                local place=Shell.place(state)
                log('entry: flow: '..Flow.ONLINE_FILE..' written ('..skipped..' entries left out); arrival at camp '
                    ..place.map..' '..place.camp..' ('..why..')')
                local asked,aerr=o.request('saves online '..Flow.TEMPLATE)
                if not asked then return stop_load('saves online refused: '..tostring(aerr)) end
                log('entry: flow: saves online '..Flow.TEMPLATE..' asked (its steps go to coop-link.log)')
                load={step='shell',char=c,passes=0}
            end)
        end)
    end

    function self.is_open() return screen~='closed' end
    function self.loading() return load~=nil end
    -- Accept on the title's Online entry: the flow, unless it is open or a load runs.
    function self.open()
        if screen~='closed' or load then
            log('entry: flow: already '..(load and 'loading' or 'open'))
            return false
        end
        log('entry: flow: open')
        connect()
        return true
    end
    -- Closed by Back, Esc, coop ui reset or the load's Continue. Before Continue a load is called off: the pick is
    -- released ("saves online off"); a save name already switched stays so until the game restarts.
    function self.close()
        if load and load.step=='shell' then
            load=nil
            local _,why=o.request('saves online off')
            log('entry: flow: load called off before Continue: '..tostring(why))
        end
        if screen=='closed' then return end
        gen=gen+1
        api.forget()
        log('entry: flow: closed')
        screen,body,note=('closed'),nil,nil
    end
    -- The screen to draw: {kind=, body={key, arg}, note={key, arg}, items=, cursor=, slots=, slot=, model= (the roster
    -- row), field (true when the cursor is on the field)}.
    function self.view()
        local list=items()
        return {kind=screen,body=body,note=note,items=list,cursor=cursor,slots=slots,slot=slot,
            model=o.roster()[model],field=list[cursor] and list[cursor].id=='field'}
    end
    -- The field's text as the view reads it, given at each select.
    -- what: up, down, left, right, select, back; pick (an item chosen by the mouse: n its index); text: the field's.
    function self.nav(what,text,n)
        if text then typed=text end
        local list=items()
        if what=='pick' then
            if not list[n] then return end
            cursor,what=n,'select'
        end
        if what=='up' or what=='down' then
            if #list>0 then cursor=(cursor-1+(what=='up' and -1 or 1))%#list+1 end
            return
        end
        local item=list[cursor]
        if (what=='left' or what=='right') and item and item.id=='character' then
            local n_rows=#o.roster()
            if n_rows>0 then model=(model-1+(what=='left' and -1 or 1))%n_rows+1 end
            return
        end
        if what=='back' then
            if screen=='choose' or screen=='create' or screen=='delete' then return show('slots',slot) end
            return self.close()
        end
        if what~='select' or not item then return end
        local id=item.id
        if id=='back' then return self.nav('back') end
        if screen=='message' and id=='retry' then return connect() end
        if screen=='account' then return set_account(typed) end
        if screen=='slots' then
            slot=item.n
            if slots[slot] then return show('choose') end
            model,typed=1,''
            return show('create')
        end
        if id=='play' then return play() end
        if id=='delete' and screen=='choose' then typed=''; return show('delete') end
        if screen=='delete' then return delete(typed) end
        if id=='restore' then return restore() end
        if id=='character' then return self.nav('right') end
        if screen=='create' then return create(typed) end
    end
    -- Each 250 ms: the call's answer, then the load's steps.
    function self.tick()
        api.tick()
        if not load then return end
        load.passes=load.passes+1
        if load.step=='shell' then
            if o.saves()=='online' then
                local ok,why=o.continue()
                if not ok then return stop_load('Continue: '..tostring(why)) end
                log('entry: flow: the shell is in (saves=online); Continue asked')
                load.step,load.passes,load.idle='world',0,0
                self.close()
            elseif load.passes>=Flow.SAVES_WAIT then
                stop_load('the save name did not switch to online in '..(Flow.SAVES_WAIT//4)..' s (coop-link.log says why)')
            end
        elseif load.step=='world' then
            local title=o.title()
            if title and o.world()~=true then
                load.idle=load.idle+1
                if load.idle>=Flow.TITLE_WAIT then
                    return stop_load('the title still shows '..(Flow.TITLE_WAIT//4)..' s after Continue (SB refused it)')
                end
            else load.idle=0 end
            if o.world()~=true or title then load.passes=0; return end
            if load.passes<Flow.SETTLE then return end
            local ok,why=o.enter_xion()
            log('entry: flow: SBO Xion warp: '..tostring(why))
            if not ok then load=nil; return end
            load.step,load.passes='xion',0
        elseif load.step=='xion' then
            if o.map()==o.xion then
                local ok,why=o.realm_on()
                log('entry: flow: in SBO Xion as '..load.char.model..'; realm on: '..tostring(ok and 'asked' or why))
                load=nil
            elseif load.passes>=Flow.XION_WAIT then
                log('entry: flow: EVE is not in SBO Xion '..(Flow.XION_WAIT//4)..' s after the warp: realm not asked')
                load=nil
            end
        end
    end
    -- coop off: nothing more.
    function self.stop()
        self.close()
        load=nil
    end
    return self
end
return Flow
