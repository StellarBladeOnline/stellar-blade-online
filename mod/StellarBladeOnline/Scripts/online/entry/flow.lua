-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title's Online flow, the logic (online/entry/ui/screen.lua draws it on the kit). Accept on the title's Online
-- entry opens it:
-- 1. Connect: SB's loading screen with "Connecting to the SBO server..." over "Reading your characters" (o.stage's
--    loading, online/entry/title/stage.lua). Then the sign-in, GET /v1/me/account and GET /v1/me/characters
--    (online/entry/api.lua). A build without the SBO sign-in, a server that does not answer, a closed world or an
--    error each show a message on the title with Try again and Back. Solo play stays open. A ban shows the banned pane
--    instead (see Bans below).
--    With the list read, the load to the Online map (online/entry/map/, one level load): the zSBO_Online pak gate, the
--    map's rows asked and read back, sbo-online.txt written with no character data and the map's arrival as the place
--    (the env row SBO_Online_Arrival as the camp: SB's load takes its ZoneList[0], Zone_SBO_Online, as the zone),
--    "saves online <TEMPLATE>" asked, then SB's Continue once the slot line says saves=online. SB's loading screen with
--    our lines stays up through it. Once EVE stands on the map: EVE (the pawn) hidden and held still (o.pawn), SB's
--    menu stage held for the flow (o.creator()'s hold: no in-game creator, no wear there) and entered through the
--    characters module (o.creator()'s enter: SB's own world scan finds the map's studio by its StudioTag, SB's HUD
--    hidden, the stage EVE dressed). The black lifts and the list shows once the stage answers on (STUDIO_WAIT passes
--    at most: then the message). Try again on the map reads the list again with no load. A missing pak shows the
--    message 'no_map'. Refused rows, a shell not written in time or a Continue SB refused shows 'failed' (the log says
--    why) and releases the pick.
-- 2. The list: three slots. Enter plays a filled slot, restores a deleted one until its purge_at (past it, nothing:
--    it is being deleted) and opens the character creator on an empty one. Delete on a filled slot asks for its name
--    typed again. Back closes the flow. On the Online map every close (Back, Esc, sbo ui reset) asks "saves online back
--    <Zone_SBO_Online's FName index>": SB's own return to the title. The native part gives the save name back and
--    releases the pick once the title shows (online/saves/request.h). Not at the title in TITLE_BACK passes: EVE
--    shown and the stage left on the map (SB's game menu has Quit to Title). sbo off on the map: EVE shown and the
--    stage left, she stays on the map. On the map EVE stays held still (MOVE_None) when shown: it has no collision.
--    While the flow holds her there, a movement mode SB sets again is undone on the next pass.
-- 3. Create: the characters module's creator on the map's stage (o.creator()'s open, kept entered at its close). Its
--    tab asks the account ID the first time (no account ID yet) and the character's name. Its result: PUT
--    /v1/me/account the first time, POST /v1/me/characters, then Play on that slot. Closed with nothing: the list.
-- 4. Delete: the character's name typed again, DELETE (the server keeps it 7 days), the list again.
-- 5. Play, from the Online map: SB's loading screen with "Loading SBO Xion..." over "<name> · Level <n>" through both
--    loads, until EVE stands in SBO Xion. POST select (the server's selected character: the realm join and the stored
--    pick read it), never the slot-1 route PUT /v1/me/character; GET /v1/me/online?character=<id>, sbo-online.txt
--    written (online/entry/shell.lua: the character's state and its place, SB's Xion camp unless the server's camp is
--    known), then "saves online play <Zone_SBO_Online's FName index>" (online.saves' native word: the file written into
--    the template kept from the connect over the shell, then SB's in-game reload of it, only from that zone). The
--    Online state's character goes to the characters module (o.wear: worn after the load, as the GET of the sign-in
--    was sent before the select). The flow's screen closes. Once EVE stands on another map after the reload: SBO
--    Xion's enter warp (world.maps.sboxion), then once EVE stands in SBO Xion realm on (online.mmo). A reload SB did
--    not start in RELOAD_WAIT passes shows the message on the map. Every step logs one "entry: flow:" line.
-- 6. Home from a mission (home(), story.escalation's through the entry_home export): the played character's state read
--    again from the server, sbo-online.txt written from it, then "saves online hub <the zone EVE stands in>" and
--    Play's steps from there. The file still holds the state of the last Play, so it is always written new (fresh()).
--    No select and no closet look: the character is the one she plays. SB's reload shows the title's map for some
--    seconds. That tells it from a load SB starts by itself. story.replay asks fresh() alone before a mission's start,
--    which is made from the same file. out() goes the other way with the same steps: the save is written with a place of
--    SB's own maps and the load ends once EVE stands on another map than SBO Xion. No warp, no realm on.
-- Bans (online/entry/ban.lua): a 403 banned answer to a call of the flow, or no answer while a ban is known (the status
-- text's auth= line says banned: the sign-in refused for a ban, so the native part holds no token; or the flow holds
-- one), shows the banned pane with the ban's card in place of the message: the flow loads nothing. On the Online map it
-- asks SB's return to the title first, as Back does. The pane then shows at the title. Each such 403 with the server's
-- card counts once for online.notices' sanction card (card()). The flow holds the ban (banned()) from then on, from a
-- 403 banned to any caller of the API client (refused()), from the sign-in's ban and from a realm card of a ban that
-- came since the first read (rcard=: a kick-ban in the world, a realm join refused). The next entry and Try again ask
-- the server again; only a 2xx answer to a call of the flow says the ban is gone. online.entry's other callers wait
-- while the flow holds a ban.
-- view() gives the screen to draw: its kind, the words' keys, the slots and the cursor.
local Ban=require('online.entry.ban')
local Shell=require('online.entry.shell')
local Map=require('online.entry.map.data')
local Json=require('online.entry.json')
local Flow={}
-- The template of the shell (a shortcut save: online/saves/shell.h). shortcut: one fixed template; take the one she
-- picks for the Online world once she has picked it.
Flow.TEMPLATE='B07 1'
Flow.ONLINE_FILE='sbo-online.txt' -- online/saves/shell.h's kInput.
-- 250 ms passes: the shell's write and switch at most; the world settled before the warp; the warp at most; the title
-- still shown with no world after Continue (SB refused it: its slot popup, a fade held, the early map exit).
Flow.SAVES_WAIT,Flow.SETTLE,Flow.XION_WAIT,Flow.TITLE_WAIT=120,8,240,240
-- Passes between two SBO Xion warps while EVE is not there yet, and the most warps asked. The first warp after the
-- reload came 2 s after the world showed and SB refused it (why=flow: not in game yet, 2026-12-07): asked again.
Flow.XION_RETRY,Flow.XION_TRIES=12,5
-- 250 ms passes after Continue for EVE to stand on the Online map once a world shows elsewhere; after Play's reload
-- ask for EVE to stand on another map.
Flow.MAP_WAIT,Flow.RELOAD_WAIT=240,240
-- 250 ms passes after home()'s ask for the title's map to show. It showed 1 to 1.5 s after each Play (2026-12-20, 21).
Flow.HOME_START=40
-- 250 ms passes for the map's stage to answer on; after Back for the title to show.
Flow.STUDIO_WAIT,Flow.TITLE_BACK=80,240
Flow.SLOTS=3
local function text_of(v) return type(v)=='string' and v or nil end
-- A slot's closet look from the SBO server (GET /v1/me/characters' character.look): {body=, pieces={[slot]=piece}},
-- or nil for none (no look yet, JSON null or a shape this client does not read). body is nil for a look of pieces over
-- the suit of her save (JSON null). Such a look has a piece.
function Flow.look_of(v)
    if type(v)~='table' or type(v.pieces)~='table' then return nil end
    local body=v.body
    if body==Json.null then body=nil elseif not text_of(body) then return nil end
    local pieces={}
    for slot,piece in pairs(v.pieces) do
        if type(slot)~='string' or not text_of(piece) then return nil end
        pieces[slot]=piece
    end
    if body==nil and next(pieces)==nil then return nil end
    return {body=body,pieces=pieces}
end
-- A look as one word, to see a change: its body ('-' for none), then each slot=piece sorted by slot. '-' for no look.
function Flow.look_key(look)
    if not look then return '-' end
    local parts={}
    for slot,piece in pairs(look.pieces) do parts[#parts+1]=slot..'='..piece end
    table.sort(parts)
    return (look.body or '-')..' '..table.concat(parts,' ')
end

-- o: api (online/entry/api.lua), log(line), signin() -> true, false (a build without the sign-in) or nil (unread),
-- status() -> the status text or nil, write(name, text) -> ok, why, request(line) -> ok, why, wear(id) -> true,
-- false and why, or nil (the characters module off), saves() -> the slot line's saves word or nil, continue() -> ok,
-- why, world() -> a save is loaded, map() -> EVE's map or nil, xion (the SBO Xion map path), enter_xion() -> ok, why,
-- realm_on() -> ok, why, zone_index(alias) -> an FName's index and number or nil,
-- title() -> the title screen shows, stage() ->
-- the title stage (M.entry_title: its loading) or nil, played(id) (the closet's look store told the played slot's id
-- once selected), keep(id, look) -> true, false and why, or nil (closet_wear_look: the server's look of that slot kept
-- and worn by the closet), look(look) -> true, false and why, or nil (closet_studio_look: the map's stage dressed in a
-- slot's look, nil: SB's look back), travel(what) -> online.mmo's realm_travel (each map load
-- declared to the SBO relay first, realm wire 5; nil for none), creator() -> characters' character_title (open,
-- close, enter, leave, state, hold) or nil, pawn(on, here) -> ok, why (EVE hidden and held still, or shown: free only off the Online
-- map, here false), moving() -> EVE's movement mode is not MOVE_None, area() -> the name of the zone EVE stands in or
-- nil (home()),
-- words() -> ui/text's entry words, now() -> Unix s (os.time by default), studio() -> the Online map
-- (online/entry/map/map.lua's gate, rows, tick and stop) or nil.
function Flow.new(o)
    local api,log,now=o.api,o.log,o.now or os.time
    local self={}
    -- Each map load is declared first, for the relay's log. How the SBO server judges a move is its own rule. Most of
    -- these loads come before the realm turns on in SBO Xion, so they are logged as not declared: no realm session.
    local function load_declared() if o.travel then o.travel('load') end end
    local screen='closed' -- closed, wait, message, slots, delete, creator.
    local cursor,body,note=1,nil,nil -- body: {key, arg} of a message; note: {key, arg} under the list or the field.
    local slots={} -- The server's three entries: nil (empty) or the character.
    local account=nil -- The account ID; nil before it is chosen (the creator asks it then).
    local listed=false -- The slots were read once since the open: a call's wait keeps the list on screen.
    local gen=0 -- Raised at each close: an answer of an older generation is dropped.
    local load=nil -- The load after Play ({step=, char=, passes=}) or Back's way to the title ({step='title'}).
    local typed='' -- The field's text as the view last gave it.
    local played=nil -- The character id the server selected at the last Play (played()).
    local played_equip=nil -- The server's equipped map (slot -> item) of that Play's GET /v1/me/online (equipped()).
    local played_look=nil -- {look=} of that Play's slot as the server gave it (look()), a new table each Play.
    local plays,char=0,nil -- The Plays whose load was asked (plays()). The slot's character of the last one (home()).
    local black=false -- SB's loading screen is up with our lines.
    local played=nil -- The id of the slot's character whose load was asked last (played()).
    local trip=nil -- The load to the Online map after the connect's list: {step='rows'|'shell'|'map'|'studio', passes=,
    -- idle=}.
    local ban=nil -- The ban's card while the flow holds one (see the top).
    local carded=nil -- The last card of a 403 banned to a call of the flow, its n= the count of them (card()).
    local rseen=nil -- The rcard= count last read.
    local function status() return o.status and o.status() end

    local function words() return o.words() end
    local function stage() return o.stage and o.stage() or nil end
    local function chars() return o.creator and o.creator() or nil end
    local function on_map() return o.map()==Map.MAP end
    -- EVE (the pawn) held (true) or shown. On the Online map she stays held still when shown: the map has no
    -- collision. When shown the map's stage is left too. Logged.
    local held=false
    local function pawn(on)
        local ok,why=true,nil
        local here=on_map()
        held=on
        if o.pawn then ok,why=o.pawn(on,here) end
        log('entry: flow: EVE '..(on and 'hidden and held still' or here and 'shown, held still' or 'shown and free')
            ..(ok and '' or ' not done: '..tostring(why)))
        local c=not on and chars()
        if c then c.leave() end
    end
    -- The character on the map's stage while the list shows: the slot under the cursor's (EVE for an empty or deleted
    -- slot), set again only when it changes (2026-12-07: the stage showed EVE over a slot holding Lily).
    -- On EVE the slot's closet look goes over the stage's dress through the closet (o.look): the look the server keeps
    -- for that slot (2026-12-20: the list showed the template EVE, not her hair or suit). Another character, an empty or
    -- deleted slot and a slot with no look give SB's look back. A look the closet cannot put on yet (no studio found, its
    -- catalogue not read) is asked again each pass, logged once.
    local dressed=nil
    local looked=nil -- The look key the closet put on the stage, nil: none (SB's own).
    local look_said=nil -- The look key whose wait was logged.
    local function unlook()
        if looked and looked~='-' and o.look then
            local ok,why=o.look(nil)
            log('entry: flow: the stage\'s closet look taken off'..(ok==false and ': '..tostring(why) or ''))
        end
        looked,look_said=nil,nil
    end
    local function put_look(look)
        if not o.look then return end
        local key=Flow.look_key(look)
        if key==looked then return end
        if key=='-' then return unlook() end
        local ok,why=o.look(look)
        if ok==nil and why==nil then return end -- The closet module is off: SB's look stays, nothing to take off.
        if ok then
            looked,look_said=key,nil
            log('entry: flow: the stage wears the slot\'s closet look '..key)
        elseif look_said~=key then
            look_said=key
            log('entry: flow: the slot\'s closet look '..key..' waits: '..tostring(why))
        end
    end
    local function dress()
        if screen~='slots' or not on_map() then return end
        local c=chars()
        if not (c and c.dress) or c.state()~='on' then return end
        local slot=slots[cursor]
        local want=slot and not slot.deleted_at and slot.model~='' and slot.model or 'eve'
        if want~=dressed then
            -- The closet's look off first: its give-back writes EVE's own parts on the stage, so after another
            -- character's dress it would put EVE's body back over hers (review of 2026-12-20).
            unlook()
            dressed=want
            local ok,why=c.dress(want)
            log('entry: flow: the stage shows '..want..(ok and '' or ': '..tostring(why)))
        end
        put_look(want=='eve' and slot and not slot.deleted_at and slot.look or nil)
    end
    local function show(kind,b,n)
        if kind~='slots' then dressed=nil; unlook() end -- The creator or a message dresses the stage its own way.
        screen,body,note=kind,b,n
        log('entry: flow: screen '..kind..(b and ' ('..b[1]..')' or '')..(n and ' note '..n[1] or ''))
    end
    local function up(line1,line2)
        local st=stage()
        if not st then return log('entry: flow: no loading screen: the title stage is off') end
        local ok,why=st.loading.show(line1,line2)
        black=ok==true
        if not black then log('entry: flow: no loading screen: '..tostring(why)) end
    end
    local function down()
        if not black then return end
        black=false
        local st=stage()
        if st then st.loading.hide() end
    end
    -- SB's own return to the title from the Online map ("saves online back", see the top): true once asked, else false
    -- and why. Our black goes: SB's own covers the return.
    local function to_title()
        local zone=o.zone_index(Map.ZONE)
        if not zone then return false,Map.ZONE..' is no name in this game' end
        load_declared()
        local asked,why=o.request('saves online back '..zone)
        if not asked then return false,why end
        down()
        load={step='title',passes=0}
        return true
    end
    -- A failed call as the title's message, or the banned pane (see the top): a 403 banned, or no answer while a ban
    -- is known: the sign-in's, or the one the flow holds (after a ban the sign-in's 429, its retry wait or a network
    -- failure says nothing new). No answer shows the server-down text only while no ban is known.
    local function failed(code,v)
        local err=type(v)=='table' and text_of(v.error) or nil
        local key='server_error'
        if code==0 or (code==502 or code==503 or code==504) and not err then key='down'
        elseif err=='world_unreachable' then key='world_closed'
        elseif code==426 or code==403 and err and err:find('version') then key='update' end
        local held=key=='down' and (code==0 and Ban.signin(status()) or ban)
        if code==403 and err=='banned' or held then
            local whole
            if held then ban=held else ban,whole=Ban.answer(v) end
            if whole then ban.n,carded=(carded and carded.n or 0)+1,ban end
            log('entry: flow: banned from Online: the banned pane shows, nothing loads')
            -- On the Online map: back to the title first, the pane there (tick()). The screen closes meanwhile.
            if on_map() and not load and not trip and to_title() then
                log('entry: flow: banned on the Online map: saves online back asked, the pane shows at the title')
                load.ban=true
                return self.shut()
            end
            down()
            return show('message',{'ban',ban})
        end
        down()
        show('message',{key})
    end
    -- call(verb, path, body, on(status, value)): on runs only while this generation stands. A 2xx answer says that no
    -- ban holds (see the top).
    local function call(verb,path,b,on)
        local g=gen
        local ok,why=api.call(verb,path,b,function(code,v)
            if g~=gen then return end
            if ban and code>=200 and code<300 then
                ban=nil
                log('entry: flow: the SBO server answered: the ban is gone')
            end
            on(code,v)
        end)
        if not ok then
            log('entry: flow: call refused: '..tostring(why))
            failed(0,nil)
        end
    end
    -- The list, its note n; then(): run once the list is in instead of showing it (Play after a create).
    local function load_slots(n,then_)
        if not account then -- No account ID: no character yet.
            slots,listed=({}),true
            if then_ then return then_() end
            down()
            return show('slots',nil,n)
        end
        call('GET','/v1/me/characters',nil,function(status,v)
            local list=status==200 and type(v)=='table' and type(v.slots)=='table' and v.slots or nil
            if not list then return failed(status,v) end
            slots,listed={},true
            for _,e in ipairs(list) do
                local i=type(e)=='table' and math.tointeger(e.slot)
                if i and i>=1 and i<=Flow.SLOTS and type(e.character)=='table' and text_of(e.character.id) then
                    local c=e.character
                    slots[i]={id=c.id,name=text_of(c.name) or '',model=text_of(c.model) or '',
                        level=math.tointeger(c.level) or 1,xp=math.tointeger(c.xp) or 0,
                        play=math.tointeger(c.play_seconds) or 0,place=text_of(c.last_place),
                        login=text_of(c.last_login),deleted_at=text_of(c.deleted_at),purge_at=text_of(c.purge_at),
                        look=Flow.look_of(c.look),look_known=c.look==Json.null or Flow.look_of(c.look)~=nil}
                    local purge=slots[i].deleted_at and slots[i].purge_at
                    -- ISO 8601 UTC, compared on its first 19 characters (the server may add milliseconds).
                    slots[i].purging=purge and purge:sub(1,19)<=os.date('!%Y-%m-%dT%H:%M:%S',now()) or nil
                end
            end
            if then_ then return then_() end
            down()
            show('slots',nil,n)
        end)
    end
    -- The load to the Online map (see the top), stopped with the message: the pick released once asked.
    local function stop_trip(why,key)
        log('entry: flow: the load to the Online map stopped: '..why)
        if trip and trip.step~='rows' and trip.step~='studio' then
            local _,off=o.request('saves online off')
            log('entry: flow: saves online off: '..tostring(off))
        end
        local m=o.studio and o.studio()
        if m and trip and trip.step=='rows' then m.stop() end
        trip=nil
        down()
        show('message',{key or 'failed'})
    end
    local function to_map()
        local m=o.studio and o.studio()
        if not m then return stop_trip('the Online map is off') end
        local version,why=m.gate()
        if not version then return stop_trip('no Online map pak: '..tostring(why),'no_map') end
        log('entry: flow: the Online map pak '..Map.PAK..' '..version..': its rows asked')
        trip={step='rows',passes=0,idle=0}
        local g,t=gen,trip
        m.rows(function(ok,rwhy)
            if g~=gen or trip~=t then return end
            if not ok then return stop_trip('the Online map\'s rows: '..tostring(rwhy)) end
            local wrote,werr=o.write(Flow.ONLINE_FILE,(Shell.text(nil,Map.SHELL)))
            if not wrote then return stop_trip(Flow.ONLINE_FILE..' not written: '..tostring(werr)) end
            local asked,aerr=o.request('saves online '..Flow.TEMPLATE)
            if not asked then return stop_trip('saves online refused: '..tostring(aerr)) end
            log('entry: flow: '..Flow.ONLINE_FILE..' written with the Online map\'s arrival (camp '..Map.SHELL.camp
                ..'); saves online '..Flow.TEMPLATE..' asked')
            t.step,t.passes='shell',0
        end)
    end
    local function connect()
        if o.signin()==false then return show('message',{'local_only'}) end
        local w=words()
        show('wait')
        up(w.connecting,w.connect_sub)
        call('GET','/v1/me/account',nil,function(status,v)
            if status~=200 or type(v)~='table' then return failed(status,v) end
            account=text_of(v.account_id)
            log('entry: flow: account ID '..(account and 'set' or 'not chosen yet: the creator asks it'))
            load_slots(nil,function()
                if on_map() then -- Try again on the map: the list only.
                    down()
                    return show('slots')
                end
                to_map()
            end)
        end)
    end
    local play
    -- The creator's result: the account ID the first time, then the character, then Play.
    local function post(r)
        call('POST','/v1/me/characters',{slot=r.slot,name=r.name,model=r.id},function(status,v)
            local err=type(v)=='table' and v.error
            if status==201 or status==200 then
                log('entry: flow: character created in slot '..r.slot..' as '..r.id)
                return load_slots(nil,function() play() end)
            end
            if status==409 and err=='slot_taken' then return load_slots({'slot_taken'}) end
            if status==400 and err=='bad_name' then return load_slots({'bad_name'}) end
            if status==400 and err=='bad_model' then return load_slots({'bad_model'}) end
            failed(status,v)
        end)
    end
    local function created(r)
        cursor=r.slot
        show('wait')
        if not r.sbo_id then return post(r) end
        call('PUT','/v1/me/account',{account_id=r.sbo_id},function(status,v)
            local err=type(v)=='table' and v.error
            if status==200 or status==409 and err=='account_id_locked' then
                account=type(v)=='table' and text_of(v.account_id) or r.sbo_id
                log('entry: flow: account ID set')
                return post(r)
            end
            if status==409 and err=='account_id_taken' then return show('slots',nil,{'id_taken'}) end
            if status==400 and err=='bad_account_id' then return show('slots',nil,{'id_bad'}) end
            -- A name sanction with no account ID yet: only staff lift it.
            if status==403 and err=='name_sanction' then return show('message',{'name_sanction'}) end
            failed(status,v)
        end)
    end
    local function creator(n)
        local c=chars()
        if not (c and c.open) then return show('slots',nil,{'creator_off'}) end
        local g=gen
        local ok,why=c.open({slot=n,first_time=account==nil,keep=true,
            where=function() return on_map(),'the Online map was left' end,
            done=function(r)
                if g~=gen or screen~='creator' then return end
                if r then return created(r) end
                show('slots')
            end})
        if not ok then
            log('entry: flow: the creator did not open: '..tostring(why))
            return show('slots',nil,{'creator_off'})
        end
        show('creator')
    end
    local function delete(typed_name)
        local c=slots[cursor]
        if not c then return load_slots() end
        if typed_name~=c.name then return show('delete',nil,{'name_differs'}) end
        show('wait')
        call('DELETE','/v1/me/characters/'..c.id,nil,function(status,v)
            if status~=200 then return failed(status,v) end
            log('entry: flow: character in slot '..cursor..' deleted (restorable for 7 days)')
            load_slots()
        end)
    end
    local function restore()
        local c=slots[cursor]
        if not c then return load_slots() end
        show('wait')
        call('POST','/v1/me/characters/'..c.id..'/restore',nil,function(status,v)
            if status==200 then
                log('entry: flow: character in slot '..cursor..' restored')
                return load_slots()
            end
            if status==410 then return load_slots({'purged'}) end
            failed(status,v)
        end)
    end
    -- The load's steps after the select (see the top). The save name stays on Onln: the Online map and SB's Xion load
    -- the Online save.
    local function stop_load(why)
        log('entry: flow: load stopped: '..why)
        load=nil
        down()
        show('message',{'failed'})
    end
    function play()
        local c=slots[cursor]
        if not c or c.deleted_at then return load_slots() end
        local w=words()
        show('wait')
        up(w.loading:format('SBO Xion'),c.name..' \u{B7} '..w.level:format(c.level))
        log('entry: flow: play slot '..cursor..' ('..c.model..')')
        call('POST','/v1/me/characters/'..c.id..'/select',nil,function(status,v)
            local err=type(v)=='table' and v.error
            if status==409 and err=='character_deleted' then return load_slots() end
            if status~=200 then return failed(status,v) end
            -- The closet keeps each character's look under this id (the server's look "character"). It takes the
            -- server's look of the slot: the server holds it for every PC the player plays on. A server that gives no
            -- look (one older than its look route) changes nothing here and gets no look from this PC.
            played,played_equip,played_look=c.id,nil,c.look_known and {look=c.look} or nil
            if o.played then o.played(c.id) end
            if not c.look_known then
                log('entry: flow: the SBO server gives no closet look for '..c.id..': the closet keeps its own')
            elseif o.keep then
                local kept,kwhy=o.keep(c.id,c.look)
                log('entry: flow: the closet keeps '..Flow.look_key(c.look)..' for '..c.id..(kept==true and ''
                    or kept==nil and ': the closet module is off' or ': refused ('..tostring(kwhy)..')'))
            end
            call('GET','/v1/me/online?character='..c.id,nil,function(st,state)
                if st~=200 or type(state)~='table' then return failed(st,state) end
                played_equip=type(state.equipped)=='table' and state.equipped or {}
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
                local zone=o.zone_index(Map.ZONE)
                if not zone then return stop_load(Map.ZONE..' is no name in this game (the Online map\'s rows are not in)') end
                load_declared()
                local asked,aerr=o.request('saves online play '..zone)
                if not asked then return stop_load('saves online play refused: '..tostring(aerr)) end
                log('entry: flow: saves online play asked: SB reloads the Online save (its steps go to sbo-link.log)')
                played,plays,char=c.id,plays+1,c
                load={step='reload',char=c,passes=0,idle=0}
                self.shut()
            end)
        end)
    end

    -- The character id of the last Play the server selected, or nil before one in this Lua load (Survival Protocol's
    -- start route names it).
    function self.played() return played end
    -- The server's equipped map of the last Play (online/entry/equip.lua starts from it), nil from a Play's select
    -- until its GET /v1/me/online answers.
    function self.equipped() return played_equip end
    -- The flow holds a ban (see the top): online.entry's other callers wait.
    function self.banned() return ban~=nil end
    -- The card of the last 403 banned to a call of the flow with n= the count of them in this Lua load, or nil before
    -- one: online.notices shows each new one once (online/notices/card.lua).
    function self.card() return carded end
    -- A 403 banned answer v to another caller of the API client (online/entry/api.lua's banned).
    function self.refused(v)
        if not ban then
            log('entry: flow: an SBO server call refused for a ban: Online waits for the server\'s answer')
        end
        ban=Ban.answer(v)
    end
    -- {look=} of the last Play's slot as the server holds it (online/entry/closet_look.lua starts from it), nil before
    -- a Play's select answered or when the server gave no look. A new table each Play.
    function self.look() return played_look end
    function self.is_open() return screen~='closed' end
    -- The server id of the slot's character whose load was asked last, or nil before a Play. online.tour keys Lily's
    -- intro by it (one intro a character slot). shortcut: memory only, a Lua reload forgets it until the next Play.
    function self.played() return played end
    function self.loading() return load~=nil or trip~=nil end
    -- The Plays whose load was asked in this Lua load: story.escalation sees by it that another Play took her home.
    function self.plays() return plays end
    -- The played character's state read again from the server and sbo-online.txt written from it: true once asked, or
    -- false and why. The file holds the state of the last Play until then: what she changed since, her outfit too,
    -- would come back old with the next load made from it. on(true, the count of entries left out) once written, or
    -- on(false, why). still, when given: true, or false and why, asked right before the file is written, since the
    -- server's answer takes time.
    -- at: the place written in place of the character's (Shell.text's).
    function self.fresh(on,still,at)
        if not char then return false,'no Play in this Lua load' end
        if screen~='closed' or load or trip then return false,'the Online flow is busy' end
        if api.busy() then return false,'another call runs' end
        local n=plays
        return api.call('GET','/v1/me/online?character='..char.id,nil,function(st,state)
            if st~=200 or type(state)~='table' then
                return on(false,'the SBO server gave no state (http '..tostring(st)..')')
            end
            local calm,busy=true,nil
            if still then calm,busy=still() end
            if screen~='closed' or load or trip or n~=plays then calm,busy=false,'the Online flow is busy' end
            if not calm then return on(false,'not now: '..tostring(busy)) end
            local text,skipped=Shell.text(state,at)
            local wrote,werr=o.write(Flow.ONLINE_FILE,text)
            if not wrote then return on(false,Flow.ONLINE_FILE..' not written: '..tostring(werr)) end
            on(true,skipped)
        end)
    end
    -- One trip by a reload of the Online save: way is home or out for the log, name the place on the loading screen, at
    -- the place written (nil: the character's own). True once asked, or false and why. still() as fresh()'s. on(true) once SB reloads the Online save, on(false, why) when it did not come to that: the caller may ask again.
    -- No message screen then: she plays on where she is.
    local function leave(way,name,at,still,on)
        local c=char
        local area,zone,number
        local function no(why)
            log('entry: flow: '..way..': '..why)
            on(false,why)
        end
        return self.fresh(function(written,skipped)
            if not written then return no(skipped) end
            load_declared()
            local asked,aerr=o.request(('saves online hub %d %d'):format(zone,number))
            if not asked then return no('saves online hub refused: '..tostring(aerr)) end
            log('entry: flow: '..way..': '..Flow.ONLINE_FILE..' written ('..skipped
                ..' entries left out); saves online hub asked from '..area)
            up(words().loading:format(name),c.name)
            load={step='reload',char=c,passes=0,idle=0,home=on,way=way}
        end,function()
            local calm,busy=still()
            if not calm then return false,busy end
            area=o.area and o.area()
            if area then zone,number=o.zone_index(area) end
            if not zone then return false,'the zone EVE stands in was not read' end
            return true
        end,at)
    end
    -- One try to bring EVE home from a mission (6 at the top).
    function self.home(still,on) return leave('home','SBO Xion',nil,still,on) end
    -- One try to bring EVE from SBO Xion to a place of SB's own maps: at={map=, camp=, at=} as Shell.PLACE, name its name
    -- on the loading screen. on(true) comes when SB reloads, before she stands there: the caller waits for the map.
    function self.out(at,name,still,on) return leave('out',name,at,still,on) end
    -- Accept on the title's Online entry: the flow, unless it is open or a load runs.
    function self.open()
        if screen~='closed' or load or trip then
            log('entry: flow: already '..((load or trip) and 'loading' or 'open'))
            return false
        end
        log('entry: flow: open')
        cursor,listed,account,slots=1,false,nil,{}
        connect()
        return true
    end
    -- The screen closed: by Play's reload ask, or by close() below. The load to the Online map is called off before
    -- Continue: the pick is released ("saves online off"; the native part gives the save name back at the title). An
    -- open creator closes with nothing saved. SB's loading screen stays only for a load under way: the load to the
    -- Online map past Continue (its arrival shows the list again) or Play's.
    function self.shut()
        if trip and trip.step~='map' and trip.step~='studio' then
            if trip.step=='shell' then
                local _,why=o.request('saves online off')
                log('entry: flow: the load to the Online map called off before Continue: '..tostring(why))
            else
                local m=o.studio and o.studio()
                if m then m.stop() end
                log('entry: flow: the load to the Online map called off during its rows')
            end
            trip=nil
        end
        if not load and not trip then down() end
        if screen=='closed' then return end
        local c=screen=='creator' and chars()
        gen=gen+1
        if c then c.close() end
        api.forget()
        log('entry: flow: closed')
        dressed=nil
        unlook()
        screen,body,note=('closed'),nil,nil
    end
    -- Closed by Back, Esc or sbo ui reset. On the Online map with no load under way: SB's return to the title (see the
    -- top), then the screen closes.
    function self.close()
        if screen~='closed' and not load and not trip and on_map() then
            local asked,why=to_title()
            if asked then
                log('entry: flow: saves online back asked: SB returns to the title under its own black')
            else
                log('entry: flow: no way back to the title: '..tostring(why))
                pawn(false)
            end
        end
        self.shut()
    end
    -- The screen to draw: {kind=, body={key, arg} (a message), note={key, arg}, cursor= (the slot), slots=, account=
    -- (nil before it is chosen), listed (the slots were read: a wait keeps them on screen), black (SB's loading screen
    -- is up), field (the delete screen's text box has the keys)}.
    function self.view()
        return {kind=screen,body=body,note=note,cursor=cursor,slots=slots,account=account,listed=listed,black=black,
            field=screen=='delete'}
    end
    -- what: up, down, select, back, delete; pick (the slot n chosen by the mouse); text: the field's.
    function self.nav(what,text,n)
        if text then typed=text end
        if trip and (trip.step=='map' or trip.step=='studio') then return end -- SB loads the Online map.
        if what=='back' then
            if screen=='delete' then return show('slots') end
            if screen=='creator' then return end -- The creator has the keys: its own Retour.
            return self.close()
        end
        if screen=='message' then
            if what=='select' then return connect() end
            return
        end
        if screen=='delete' then
            if what=='select' then return delete(typed) end
            return
        end
        if screen~='slots' then return end
        if what=='pick' then
            if not (n and n>=1 and n<=Flow.SLOTS) then return end
            cursor,what=n,'select'
        end
        if what=='up' or what=='down' then
            cursor=(cursor-1+(what=='up' and -1 or 1))%Flow.SLOTS+1
            note=nil
            return
        end
        local c=slots[cursor]
        if what=='delete' then
            if c and not c.deleted_at then typed=''; return show('delete') end
            return
        end
        if what~='select' then return end
        if not c then return creator(cursor) end
        if c.purging then return end -- Past purge_at: the server answers 410.
        if c.deleted_at then return restore() end
        play()
    end
    -- The load to the Online map's steps after its rows (see the top), each 250 ms.
    local function trip_tick()
        trip.passes=trip.passes+1
        if trip.step=='shell' then
            if o.saves()=='online' then
                load_declared()
                local ok,why=o.continue()
                if not ok then return stop_trip('Continue: '..tostring(why)) end
                log('entry: flow: the shell is in (saves=online); Continue asked for the Online map')
                trip.step,trip.passes,trip.idle='map',0,0
            elseif trip.passes>=Flow.SAVES_WAIT then
                stop_trip('the save name did not switch to online in '..(Flow.SAVES_WAIT//4)..' s (sbo-link.log says why)')
            end
        elseif trip.step=='map' then
            local title=o.title()
            if title and o.world()~=true then
                trip.idle=trip.idle+1
                if trip.idle>=Flow.TITLE_WAIT then
                    return stop_trip('the title still shows '..(Flow.TITLE_WAIT//4)..' s after Continue (SB refused it)')
                end
            else trip.idle=0 end
            if o.world()~=true or title then trip.passes=0; return end
            if on_map() then
                log('entry: flow: EVE stands on the Online map: its menu stage entered')
                pawn(true)
                local c=chars()
                if not c then
                    trip=nil
                    log('entry: flow: no menu stage: the characters module is off: the list shows')
                    down()
                    return show('slots')
                end
                c.hold(on_map)
                local ok,why=c.enter()
                if not ok then return stop_trip('the menu stage not entered: '..tostring(why)) end
                trip.step,trip.passes='studio',0
                return
            end
            if trip.passes>=Flow.MAP_WAIT then
                stop_trip('EVE stands on '..tostring(o.map())..', not on the Online map, '..(Flow.MAP_WAIT//4)
                    ..' s after the world showed')
            end
        elseif trip.step=='studio' then
            local c=chars()
            local state=c and c.state()
            if state=='on' then
                trip=nil
                log('entry: flow: the menu stage answers on: the list shows')
                show('slots')
                dress() -- Under the black: the slot's character is on the stage before the list shows (2026-12-08: EVE
                -- showed 0.65 s first).
                down()
                return
            end
            if trip.passes>=Flow.STUDIO_WAIT then
                stop_trip('the menu stage answers '..tostring(state)..' '..(Flow.STUDIO_WAIT//4)..' s after its entry')
            end
        end
    end
    -- The bans of the status text (see the top): the sign-in's, a realm card of a ban since the first read. The server-
    -- down text shown for no answer whose auth= line was read before the sign-in's ban gives way to the banned pane.
    local function watch()
        local text=status()
        local signin=Ban.signin(text)
        if signin then ban=signin end
        local r=Ban.read(text,'rcard')
        if r then
            if rseen and r.n>rseen and (r.kind=='ban' or r.kind=='ban_owner') then
                ban=r
                log('entry: flow: a realm card of a ban: Online waits for the SBO server\'s answer')
            end
            rseen=r.n
        end
        if signin and screen=='message' and body[1]=='down' then show('message',{'ban',signin}) end
    end
    -- Each 250 ms: the bans of the status text, the call's answer, the hold again when SB set EVE's movement since (on
    -- the Online map before Play or Back), then the load's steps.
    function self.tick()
        watch()
        api.tick()
        dress()
        if held and not load and o.moving and on_map() and o.moving() then
            log('entry: flow: EVE moves on the Online map: held again')
            pawn(true)
        end
        if trip then
            local m=trip.step=='rows' and o.studio and o.studio()
            if m then m.tick() else trip_tick() end
        end
        if not load then return end
        load.passes=load.passes+1
        if load.step=='title' then
            if o.title() then
                log('entry: flow: back at the title')
                local banned=load.ban
                load=nil
                if banned and ban then show('message',{'ban',ban}) end
            elseif load.passes>=Flow.TITLE_BACK then
                log('entry: flow: SB did not return to the title in '..(Flow.TITLE_BACK//4)
                    ..' s (sbo-link.log says why): EVE is shown on the map, SB\'s game menu has Quit to Title')
                load=nil
                if on_map() then pawn(false) end
            end
        elseif load.step=='reload' then
            local map=o.map()
            local home=load.home
            if home then
                if o.title() then
                    log('entry: flow: '..load.way..': SB reloads the Online save')
                    load.home=nil
                    home(true)
                elseif load.passes>=Flow.HOME_START then
                    log('entry: flow: '..load.way..': SB started no reload in '..(Flow.HOME_START//4)
                        ..' s (sbo-link.log says why)')
                    load=nil
                    down()
                    home(false,'SB started no reload')
                end
            elseif o.world()==true and not o.title() and map and map~=Map.MAP then
                log('entry: flow: SB reloaded the Online save: EVE stands on '..map)
                load.step,load.passes,load.idle='world',0,0
            elseif load.passes>=Flow.RELOAD_WAIT then
                stop_load('EVE still stands on the Online map '..(Flow.RELOAD_WAIT//4)
                    ..' s after the reload was asked (sbo-link.log says why)')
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
            if load.way=='out' then
                log('entry: flow: out: EVE stands on '..tostring(o.map())..': the loading screen goes')
                load=nil
                return down()
            end
            load_declared()
            local ok,why=o.enter_xion()
            log('entry: flow: SBO Xion warp: '..tostring(why))
            if not ok then
                load=nil
                return down()
            end
            load.step,load.passes='xion',0
        elseif load.step=='xion' then
            if o.map()==o.xion then
                local ok,why=o.realm_on()
                log('entry: flow: in SBO Xion as '..load.char.model..': the loading screen goes; realm on: '
                    ..tostring(ok and 'asked' or why))
                load=nil
                down()
            elseif load.passes>=Flow.XION_WAIT then
                log('entry: flow: EVE is not in SBO Xion '..(Flow.XION_WAIT//4)..' s after the warp: realm not asked')
                load=nil
                down()
            elseif load.passes%Flow.XION_RETRY==0 and (load.tries or 1)<Flow.XION_TRIES then
                load.tries=(load.tries or 1)+1
                load_declared()
                local _,why=o.enter_xion()
                log(('entry: flow: SBO Xion warp again (%d of %d): %s'):format(load.tries,Flow.XION_TRIES,tostring(why)))
            end
        end
    end
    -- sbo off: nothing more. On the Online map EVE is shown with her movement still off. The stage is left. She stays.
    -- A way home under way is answered, else story.escalation would wait for it after sbo on.
    function self.stop()
        local here=on_map()
        self.shut()
        local home=load and load.home
        load,trip=nil,nil
        down()
        if here then pawn(false) end
        if home then home(false,'sbo off') end
    end
    return self
end
return Flow
