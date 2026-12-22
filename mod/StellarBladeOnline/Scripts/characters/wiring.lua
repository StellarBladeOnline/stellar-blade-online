-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The characters' wiring (characters/): sbo character, which hands its words to M.characters, the wear of a
-- characters/roster.lua row on EVE (characters/wear.lua), logging [CH] lines. It is built with the Steam link only:
-- its choice lives in sbo-character.txt and it reads the status line's theater= field. main/pass.lua runs its tick,
-- main/frame.lua its frame (character_frame: a character whose files are in now goes on, EVE's sword in her hair, the
-- stage's fit reads); sbo off stops it. It
-- reads the closet's worn() and sbo wear's worn() (module eve) at each call: while either is on, the wear puts no
-- character on. sbo character goes through characters/front.lua: a notice on screen for each answer (ui/text's
-- characters words), and a Stellar Closet look set aside first through the closet's exports (choices, off, wear;
-- characters/aside.lua, kept in sbo-character-closet.txt) and worn again at sbo character off.
-- An off module's stub reads nil: it holds nothing. The stage's DLL calls (sbo character stage on|off) go through
-- M.characters too: its tick runs wear's tick (outside Online with plan C's switch on: wear's sword find), then the
-- stage's (the leave asked again, the menu show), then the character creator's, then the arrival's, each in its own
-- M.guarded (an error in one stops none of the others); its stop closes the creator, gives EVE's look back on the
-- stage and leaves it, then plan C's stop (below), then runs wear's stop.
-- The character creator (M.character_creator, characters/ui/creator_view.lua over characters/ui/creator.lua) is built
-- at main/ui.lua's step creator with the Steam link only; sbo character pick and the Online page's row
-- (M.character_block) open it on the Character tab. Its
-- guards are read here and passed to the model as functions: EVE in the world, no map load, no cutscene, no photo
-- mode, the game not paused, no fight, nothing of busy_of on, no match, no black hold of the lobby's arrival, no other
-- screen of ours and no other holder of the game's input. Its pick goes to sbo-creator.txt, to the SBO server
-- (online.mmo's realm) when signed in, then on EVE through sbo character.
-- characters/arrival.lua opens the creator at the first Online arrival with no character stored, fills or follows the
-- server's row, all from the tick. M.character_take(id) gives it the character of the slot played on the title. M.character_look() is the worn row's look (0 for EVE): the tick gives it to the
-- realm (online.mmo's realm.look) at its first tick, then at each change.
-- M.character_title opens the same creator screen for the Online flow's empty slot on the Online map (online.entry's
-- flow, which owns SB's menu stage there): a second model in title mode (characters/ui/creator.lua's o.title) behind
-- the one screen, on the DLL's own stage. Its open(o) takes o.slot, o.first_time, o.where() (ok, why: its guard; the
-- title alone without it), o.keep (a close leaves the stage entered for the flow's list), o.done(result or nil) and
-- optional o.name_state() and o.name_check(text) for the SBO ID (M.realm's when left out). Its close() closes it with
-- nothing saved, is_open() tells. A title model left active gives way to the in-game one at the next open. enter(),
-- leave() and state() are the DLL's own stage calls (characters/stage.lua's enter, close and state: SB's HUD hidden,
-- the stage EVE dressed). hold(f): while f() is true no in-game creator opens and the arrival wears nothing (one guard
-- of the in-game model, which the arrival's checks read too), so the flow alone owns the stage on its map.
-- A refused open says one of ui/text's characters.creator notices (notice): no_stage when the map has no menu stage,
-- busy when the stage is taken, later for every other reason. The arrival says only no_stage. The English reason
-- stays in the log.
local Roster=require('characters.roster')
local Stage=require('characters.stage')
-- new's stage and front, for the build step; held: character_title.hold's f; ask: the Online page's row, asked again.
local made={}
local AGAIN=3 -- s the Online page's row asks again: SB's menu leaves the stage for a moment after it closed.
local NEAR=3000 -- cm: an engaged enemy that near is a fight (the old closet menu's Menu.NEAR).
-- characters' copy of closet/wiring.lua's busy_of.
-- SBO's own state that holds EVE's body or her rig, read at each call: its key, then the console's words. An off
-- module's stub reads nil: it holds nothing.
local function busy_of(M)
    if M.riding() then return 'bike','EVE rides the bike: bike_key gets her off' end
    if M.doro.active() then return 'doro','the Doro look is on: sbo race look off ends it' end
    if M.gun.out() then return 'rifle','the rifle is out: put it away first' end
    if M.emote.active() then return 'emote','sbo emote plays: sbo emote off ends it' end
    if M.wear.worn() then return 'wear',"a sbo wear suit is on: sbo wear off suit gives the game's back" end
end
-- Signed in to SBO: the native part's auth= line says ok (online/auth/auth.lua reads the same line).
local function signed(status)
    local line=('\n'..(status or '')):match('\nauth=([^\r\n]*)')
    return line~=nil and (line:match('^local (.*)$') or line):match('^ok ')~=nil
end
-- A refused open's notice in ui/text's characters.creator words.
local function notice(why)
    if why==Stage.MISSING or why==Stage.NONE then return 'no_stage' end
    if why==Stage.BUSY or why==Stage.TWO then return 'busy' end
    return 'later'
end
local function tell(M,key) M.tell(function(w) return w.characters.creator[key] end) end
-- The creator's guards over M, in the order they are checked: each answers true, or false and why.
local function guards(M)
    local U,UE,Player=require('core.unreal'),require('UEHelpers'),require('core.player')
    local sbo=require('main.loader').get(M,'online.lobby','sbo')
    local function eve()
        local ok,e=pcall(function() return U.her(UE.GetPlayer()) end)
        return ok and e or nil
    end
    return {
        function() return not (made.held and made.held()),'the Online flow holds the menu stage' end,
        function() return M.hud_shown==true,'the character creator opens in the game world only' end,
        function() return eve()~=nil,'EVE is not in the world yet' end,
        function()
            local theater=(M.link.status() or ''):match('theater=(%S+)')
            local e=eve()
            local playing=theater and theater~='none' and theater~='fault'
                or e~=nil and e:IsAttachedToLevelSequenceWithoutPlayable()==true
            return not playing,'a cutscene plays'
        end,
        function() return M.photo_state()=='0','the photo mode is on' end,
        function()
            return not (M.kit and (M.kit.paused(true) or M.kit.menu_held(true))),
                'the game is paused or shows one of its screens'
        end,
        function()
            local e=eve()
            return not (e and (e:IsBattle()==true or Player.engaged(e,NEAR))),'EVE is in a fight'
        end,
        function()
            local _,why=busy_of(M)
            return why==nil,why
        end,
        function() return M.link.match()==nil,'a match is on' end,
        function()
            local s=sbo()
            local held=s and type(s.arrival_held)=='function' and s.arrival_held()
            return not held,'the lobby arrival is on'
        end,
        function()
            local screen=M.open_screen()
            if screen~=nil and screen~=M.character_creator then return false,'another screen of ours is open' end
            if M.kit and M.kit.holding() and not (M.kit.holding('character_creator')
                or M.kit.holding('character_creator_name') or M.kit.holding('character_creator_title_id')
                or M.kit.holding('character_creator_title_name')) then
                return false,'another panel of ours has the game\'s input'
            end
            return true
        end}
end
return {
uses={'closet','eve','fight.gunmode','online.modes.race','online.mmo','online.lobby'},
exports={'characters','character_creator','character_look','character_block','character_roster','character_take',
    'character_title','character_frame','character_stage_body','character_stage_off','character_stage_beside'},
new=function(M)
-- Plan C's switch (S19, one commit: its revert brings the old Coop path back). On: in Coop the character goes on
-- through SB's own equipment (the rows, the pick, the cut swap in SB's dress, the face hook's rule, the size claim at
-- SB's dress); wear's tick and its re-skin run in Online only (D8), never on SB's own saves (D2). Off: today's path.
local PLAN_C=true
local rule -- The face hook's rule (Face.rule), made below with the switch on.
if M.link then
    M.characters=require('characters.wear').new({log=function(m) M.print('[SBO][CH] '..tostring(m)..'\n') end,
        store=M.link.store('sbo-character.txt'),status=function() return M.link.status() end,
        closet_worn=function() return M.closet.worn() end,wear_worn=function() return M.wear.worn() end,
        online=function() return M.online()==true end,
        -- Outside Online with the switch on, her look is plan C's: worn() and the sword answer from the face hook.
        plan_c=PLAN_C and function()
            if M.online()==true then return false end
            return true,rule and rule.worn() or nil
        end or nil})
end
-- sbo character stage: a row on SB's menu stage (characters/stage.lua). Its post-hook on the stage's
-- NotifyBP_SetupTarget is registered the first time the stage is found and stays while the module is off. So do fit
-- mode's hook on the stage's ApplyMeshInfo and the fit probe's hooks (sbo character probe fit), which get the event's
-- arguments too.
-- The Lily cuts (characters/cuts.lua, in the containers zSBO_LilyCuts_<folder>_P), read only with the switch on.
local Cuts=require('characters.cuts')
local equipped -- Plan C in Coop: the row SB's equipment shows (set below, once SB's item reader is made).
local stage=Stage.new({log=function(m) M.print('[SBO][CH] '..tostring(m)..'\n') end,
    hook=function(path,cb)
        RegisterHook(path,function(ctx,...)
            if M.off_modules['characters'] then return end
            cb(ctx,...)
        end)
    end,
    stuck=function() tell(M,'stuck') end,
    -- SB's own Esc menu shows the row worn on the pawn (characters/stage.lua's follow), with the Steam link only. A
    -- suit previewed or equipped there goes on the row (its fit mode, which reads only while SB's menu pauses the
    -- game).
    -- Plan C in Coop: the row SB's equipment shows (equipped), so an SBOChar_ item equipped in SB's menu goes on at
    -- SB's rebuild of the stage. The world's dress waits for the menu to close: the face rule's worn() is the item before.
    worn=M.characters and function() return (equipped or M.characters.worn)() end or nil,
    menu=function() return M.kit~=nil and (M.kit.paused(true) or M.kit.menu_held(true)) end,
    -- Plan C: SB's suit previewed for a Lily row shows her cut of it.
    cut=PLAN_C and Cuts.of or nil,
    coop=PLAN_C and function() return M.online()~=true end or nil,
    native=M.link and M.folder
        and function(name) return package.loadlib(M.folder..'\\StellarBladeOnline.dll',name) end})
-- The follower that shows the worn row's outfit on SB's menu stage while fit mode holds on studio, false under a
-- hide_face row, else nil (characters/stage.lua's body): the closet's studio (closet/equip/studio.lua) dresses it in
-- place of MeshBody, nothing on false.
function M.character_stage_body(studio) return stage.body(studio) end
-- The closet takes its look off that follower: true when the stage put on what shows without it, in this call
-- (characters/stage.lua's look_gone). On false the closet gives back what the follower wore before, nothing when empty.
function M.character_stage_off(studio,empty) return stage.look_gone(studio,empty) end
-- The object paths the stage puts beside a closet look of mesh (a path, in memory) with the material paths mats on that
-- follower: the worn row's neck band and skin materials (characters/stage.lua's beside). The closet asks them async
-- before it wears the look.
function M.character_stage_beside(studio,mesh,mats) return stage.beside(studio,mesh,mats) end
-- main/frame.lua's each frame: a character whose files are in now goes on, EVE's sword hidden in her hair under a row
-- (characters/wear.lua's frame, with the Steam link only), then the stage's fit mode and fit probe reads
-- (characters/stage.lua's frame), each in its own M.guarded. The probe needs no Steam link.
local wear_frame=M.characters and M.characters.frame
function M.character_frame()
    if wear_frame then M.guarded('characters frame',wear_frame) end
    if rule then M.guarded('characters face frame',rule.frame) end
    M.guarded('characters stage frame',stage.frame)
end
-- The characters one may play as, EVE first, each {id=, name=} (characters/roster.lua's ids and names): the title's
-- Online flow lists them on its create screen (online.entry).
function M.character_roster()
    local list={{id='eve',name='EVE'}}
    for _,id in ipairs(Roster.list) do list[#list+1]={id=id,name=Roster.get(id).name} end
    return list
end
-- The worn row's look for the realm wire, 0 for EVE.
function M.character_look()
    local row=M.characters and Roster.get(M.characters.worn() or '')
    return row and row.look or 0
end
-- The first Online arrival (made after front); the look the realm was last given (nil: none yet in this Lua load,
-- whatever the native part still holds from an earlier one).
local arrival,look=nil,nil
-- SB's view of the characters' items (characters/sb.lua, the DLL's sbo_char_items) and SB's own item requests on her
-- controller: the give (core/items.lua's ItemBucketItemAdd) and the suit equip ServerRequest_ActorEquipBodySuit
-- (uint32 inActorGUID, FName inBodySuitItemAlias: FFunctionParams 0x146dbdf30 and its exec FUN_14275f940, on the
-- same controller class as the give, build 26123051). Each returns true once sent.
local sb=require('characters.sb').new(M.link and M.folder
    and function(name) return package.loadlib(M.folder..'\\StellarBladeOnline.dll',name) end or nil)
local function request(f)
    local Player,Items=require('core.player'),require('core.items')
    local eve,pc=Player.her(),Player.controller()
    local guid=eve and pc and Items.guid(eve,pc,M.link.status())
    if not guid then return false end
    local ok,e=pcall(f,pc,guid)
    if not ok then M.print('[SBO][CH] item request failed: '..tostring(e)..'\n') end
    return ok
end
local function give(alias) return request(function(pc,guid) require('core.items').add(pc,guid,alias,1) end) end
local function equip(alias)
    return request(function(pc,guid) pc:ServerRequest_ActorEquipBodySuit(guid,FName(alias)) end)
end
-- The coop slot played: the status line's slot index (game/slot.h's line: client +0x54, the slot the game entered),
-- nil while unread.
local function played()
    return tonumber(('\n'..(M.link.status() or '')):match('\nslot=%a+ index=(%d) ') or '')
end
-- The coop slot of a loaded coop save, nil on the title (slot=none) and elsewhere: the one-time read waits for it (her
-- test: read on the title, nothing equipped at the load).
local function coop_played()
    return tonumber(('\n'..(M.link.status() or '')):match('\nslot=coop index=(%d) ') or '')
end
-- The per-coop-slot store sbo-character-slots.txt (characters/slots.lua), which the DLL's cut swap reads too, and the
-- one-time read of sbo-character.txt's id (today's wear, characters/wear.lua).
local slots=M.link and require('characters.slots').new({log=function(m) M.print('[SBO][CH] '..tostring(m)..'\n') end,
    read=function() return M.link.read_file('sbo-character-slots.txt') end,
    write=function(text) return M.link.write_file('sbo-character-slots.txt',text) end,
    old=function() local f=M.link.store('sbo-character.txt').load(); return f and f:match('^[^\t]+') end,
    sb=sb.read,give=give,equip=equip,missing=require('characters.wear').missing})
local function kept(k) local r=slots and slots.get(played()); return r and r[k] end
-- The stage's worn row in Coop (review of her test, D2): slot 5's SBOChar_ item first (the item is the choice), else the
-- coop slot's Lily row, else none (EVE). Slot 5 unread: the face rule's worn(). Online: the wear's.
if PLAN_C and M.characters then
    function equipped()
        if M.online()==true then return M.characters.worn() end
        local t=sb.read()
        local alias=t and t.slot5
        if alias==nil then return M.characters.worn() end
        local id=type(alias)=='string' and alias:match('^SBOChar_(.+)$')
        if id then return Roster.get(id) and id or nil end
        return (M.link.saves() or {}).saves=='coop' and kept('row') or nil
    end
end
-- The characters batch at the title on the coop save files (characters/rows/rows.lua), asked from the characters tick,
-- which main/pass.lua runs before every other title ask. Late rows give back the item the store keeps for the slot.
local rows=M.link and require('characters.rows.rows').new({log=function(m) M.print('[SBO][CH] '..tostring(m)..'\n') end,
    status=function() return M.link.status() end,ask=function(line) return M.ask(line)() end,
    kept=function() return kept('worn') end,slot5=function() local t=sb.read(); return t and t.slot5 or nil end,
    give=give,equip=equip})
-- Plan C's face-and-hair hook (characters/face.lua): its probe line at each NotifyBP_SetMesh of EVE's Blueprint,
-- registered once the local EVE is of its class, each call dropped while the module is off (as the stage's hooks).
-- In Online each event puts today's character on again inside SB's dress call (characters/wear.lua's event, D8). In
-- Coop its slot 0 events drive the size claim in SB's dress (characters/size.lua's dress) once plan C's switch is on: a
-- Lily cut claims for the Lily row the coop slot keeps. At Tachy mode's start it puts on the row's cut of the Tachy
-- mesh SB set.
local dress,sized -- Made at the first event with the switch on: nothing touches the shared skeleton before.
-- A Lily cut counts for the Lily row the coop slot keeps.
local function cut_id(p) return Cuts.is(p) and (kept('row') or 'lily') or nil end
local Face=require('characters.face')
-- With the switch on, the hook's rule (Face.rule) in Coop: the row's face, hair, band and hides at SB's dress, given
-- back at the next body of another kind. In Online each event goes to today's path instead.
rule=M.link and PLAN_C and Face.rule({log=function(m) M.print('[SBO][CH] '..tostring(m)..'\n') end,cut=cut_id,
    store=M.link.store('sbo-character-face.txt'),
    row=function() return (M.link.saves() or {}).saves=='coop' and kept('row') or nil end,
    slot5=function() local t=sb.read(); return t and t.slot5 end,
    her=function() return require('core.player').her() end,
    template=function()
        local U=require('core.unreal')
        local ok,t=pcall(U.find,Face.FACE)
        return ok and U.valid(t.SkeletalMesh) or nil
    end,
    load=function(path) return require('characters.wear').load(path) end,
    class_of=function(path) return require('characters.wear').class_of(path) end}) or nil
local face=M.link and Face.new({log=function(m) M.print('[SBO][CH] '..tostring(m)..'\n') end,
    rule=rule and {event=function(...) if not M.online() then rule.event(...) end end,
        tachy=function(...) if not M.online() then rule.tachy(...) end end} or nil,
    body=function(slot,path,skeleton)
        if M.online() then return M.characters.event() end
        if not PLAN_C then return end
        local Size=require('characters.size')
        sized=sized or Size.new()
        dress=dress or Size.dress({size=sized,cut=cut_id,
            log=function(m) M.print('[SBO][CH] '..tostring(m)..'\n') end})
        dress.event(slot,path,skeleton)
    end,
    her=function() return require('core.player').her() end,
    -- The coop save only (review N1): kept() reads the store at the status line's index on any save, so SB's own save N
    -- and Online would take coop slot N's row.
    tachy_cut=PLAN_C and function(mesh)
        return (M.link.saves() or {}).saves=='coop' and Cuts.of(mesh,kept('row')) or nil
    end or nil,
    load=function(path) return require('characters.wear').load(path) end,
    -- Dropped while the module is off and after sbo off (her H4 default: the hook stops).
    hook=function(path,cb)
        RegisterHook(path,function(ctx,...)
            if M.off_modules['characters'] then return end
            if M.off then return end
            cb(ctx,...)
        end)
    end})
-- The DLL's cut swap (native/src/characters/cut_game.inc): on while the switch is on, asked once a Lua load (again
-- after a stop), off at the stop. Its answer: 1 back once the wish is kept.
local swap_on=false
local function swap(on)
    local name=on and 'sbo_char_cut_on' or 'sbo_char_cut_off'
    local f,why=nil,'no native part'
    if M.folder and package.loadlib then f,why=package.loadlib(M.folder..'\\StellarBladeOnline.dll',name) end
    local kept=type(f)=='function' and select('#',f(0,0))==1
    M.print('[SBO][CH] cut swap '..(on and 'on' or 'off')..': '..(kept and 'asked' or 'not asked ('..tostring(why)..')')..'\n')
    return kept
end
-- The DLL's count of its reads of sbo-character-slots.txt (native/src/characters/cut_worker.inc through
-- sbo_char_slots_read: 1 + the count modulo 63 as the result count), nil without it. front's wait reads it.
local counted
local function reads()
    if counted==nil then
        local dll=M.folder and package.loadlib and M.folder..'\\StellarBladeOnline.dll'
        local f=dll and package.loadlib(dll,'sbo_char_slots_read')
        counted=type(f)=='function' and f or false
    end
    if not counted then return nil end
    local zeros={}
    for i=1,64 do zeros[i]=0 end
    local n=select('#',counted(table.unpack(zeros)))
    return n>0 and n-1 or nil
end
local front
if M.characters then
    local tick,stop=M.characters.tick,M.characters.stop
    function M.characters.tick()
        if PLAN_C and not swap_on and M.link then swap_on=true; swap(true) end
        -- Today's wear in Online only with the switch on: in Coop her look is SB's dress with the face hook.
        if M.online()==true or not PLAN_C then M.guarded('characters wear',tick)
        else M.guarded('characters sword',M.characters.sword) end
        M.guarded('characters stage',stage.tick)
        if rows then
            local at=M.at_title==true
            M.guarded('characters rows',rows.title,at,at and (M.link.saves() or {}).saves=='coop')
            M.guarded('characters rows',rows.tick,require('core.player').her)
        end
        -- On a coop save with the rows in and EVE in the world: the one-time read first (a slot noted before it
        -- would count as one with its own line), then SB's slot 5 into the store and front's kept suit.
        if PLAN_C and M.link.saves() and M.link.saves().saves=='coop' and coop_played() and rows.ok()==true
            and require('core.player').her() then
            M.guarded('characters seen',function()
                slots.first('coop',played(),true)
                local t=sb.read()
                front.seen(t and t.slot5)
                slots.note(played(),t and t.slot5)
            end)
            M.guarded('characters front',front.tick)
        end
        if face then M.guarded('characters face',face.tick) end
        if face and rule and M.online()~=true then
            M.guarded('characters face look',face.look)
            -- Slot 5 read again on the coop save only: SB's own saves hold no SBOChar_ item (D2).
            if (M.link.saves() or {}).saves=='coop' then M.guarded('characters face rule',rule.tick) end
        end
        if M.character_creator then M.guarded('characters creator',M.character_creator.tick) end
        if made.ask then M.guarded('characters creator row',made.ask) end
        if arrival then M.guarded('characters arrival',arrival.tick) end
        local realm=require('main.loader').get(M,'online.mmo','realm')()
        local n=M.character_look()
        if realm and n~=look and realm.look(n)==true then look=n end
    end
    function M.characters.stop()
        made.ask=nil
        if M.character_creator then
            local ok,e=pcall(M.character_creator.stop)
            if not ok then M.print('[SBO][CH] creator stop: '..tostring(e)..'\n') end
        end
        local ok,e=pcall(stage.close)
        if not ok then M.print('[SBO][CH] stage stop: '..tostring(e)..'\n') end
        if rows then rows.stop() end
        -- Plan C at sbo off and the module off (H4 default): the swap asked off first (the detour then keeps SB's name
        -- at once, its bytes go back at the DLL's next tick), so front's equip of slot 5 dresses SB's suit; the kept
        -- suit over an SBOChar_ item, or SB's suit again over a Lily row; what the hook changed given back; the size
        -- claim released.
        if PLAN_C then
            if swap_on then swap_on=false; swap(false) end
            ok,e=pcall(front.stop)
            if not ok then M.print('[SBO][CH] front stop: '..tostring(e)..'\n') end
            if rule then
                ok,e=pcall(rule.off)
                if not ok then M.print('[SBO][CH] face rule stop: '..tostring(e)..'\n') end
            end
            if sized then
                local _,line=sized.restore()
                M.print('[SBO][CH] size at stop: '..tostring(line)..'\n')
            end
        end
        stop()
    end
end
local commands=require('characters.commands').new({wear=M.characters,stage=stage,
    creator=function() return M.character_creator end,locked=function(id) return front.locked(id) end,
    -- sbo character probe live: the DLL's line on a live row of the characters batch, logged (READS-SUMMARY R11).
    live=M.link and function()
        local line,why=sb.live()
        line=line or 'characters probe live: unread ('..tostring(why)..')'
        M.print('[SBO][CH] '..line..'\n')
        return true,'sbo character: '..line
    end or nil})
local aside=M.link and require('characters.aside').new({log=function(m) M.print('[SBO][CH] '..tostring(m)..'\n') end,
    store=M.link.store('sbo-character-closet.txt'),closet=function() return M.closet end})
front=require('characters.front').new({commands=commands,wear=M.characters,aside=aside,
    tell=function(key,...) local a=table.pack(...); M.tell(function(w) return string.format(w.characters[key],
        table.unpack(a,1,a.n)) end) end,
    native=function() return PLAN_C and M.link~=nil end,
    where=function()
        if M.online() then return 'online' end
        return (M.link.saves() or {}).saves=='coop' and 'coop' or 'save'
    end,
    sb=sb.read,give=give,equip=equip,missing=require('characters.wear').missing,
    row=function(id) return slots and slots.set(played(),{'id','row'},id) end,suit=function() return kept('suit') end,
    chosen=function() return kept('row') end,reads=reads,log=function(m) M.print('[SBO][CH] '..tostring(m)..'\n') end})
made.stage,made.front=stage,front
if M.link and M.characters then
    local loader=require('main.loader')
    arrival=require('characters.arrival').new({now=os.clock,guards=guards(M),
        creator=function() return M.character_creator end,mode=function() return M.link.mode() end,
        lobby=loader.get(M,'online.lobby','sbo'),realm=loader.get(M,'online.mmo','realm'),
        status=function() return M.link.status() end,signed=function() return signed(M.link.status()) end,
        store=M.link.store('sbo-creator.txt'),unsent=M.link.store('sbo-creator-unsent.txt'),
        put=function(id) return front.character(id) end,
        known=function(id) return id=='eve' or Roster.get(id)~=nil end,
        off=function()
            if M.characters.worn() or M.characters.loading() then return front.character('off') end
        end,
        waits=function(why) if notice(why)=='no_stage' then tell(M,'no_stage') end end,
        log=function(m) M.print('[SBO][CH] '..tostring(m)..'\n') end})
end
-- The title's Online flow hands over the character of the slot she plays (online.entry, after its select): the
-- arrival's take. nil without the Steam link.
function M.character_take(id)
    if arrival then return arrival.take(id) end
end
return front
end,
build={
-- The creator's model and screen (main/ui.lua's step creator: the kit exists by then), with the Steam link only.
creator=function(M,Ui)
    local stage,front=made.stage,made.front
    local log=function(m) M.print('[SBO][CH] '..tostring(m)..'\n') end
    local store=M.link.store('sbo-creator.txt')
    local Creator=require('characters.ui.creator')
    local title=nil -- The title's open(o) while it is asked.
    local function realm(k) return function(...) return M.realm[k](...) end end
    local opening=false -- M.character_title.open runs: the proxy opens the title model.
    local tmodel=Creator.new({title=true,
        guards={function()
            if title and title.where then return title.where() end
            return M.at_title==true,'the title was left'
        end},
        signed=function() return true end,
        name_state=function() return (title and title.name_state or realm('name_state'))() end,
        name_check=function(text) return (title and title.name_check or realm('name_check'))(text) end,
        known=function(id) return id=='eve' or Roster.get(id)~=nil end,
        show=stage.show,restore=stage.off,
        leave=function() if not (title and title.keep) then return stage.leave() end end,
        done=function(result)
            local t=title
            if t and t.done then t.done(result) end
        end})
    local model=Creator.new({guards=guards(M),
        signed=function() return signed(M.link.status()) end,
        name_state=function() return M.realm.name_state() end,
        name_check=function(text) return M.realm.name_check(text) end,
        set_name=function(text) return M.realm.name(text) end,
        put_character=function(id) return M.realm.character(id) end,
        store=store,unsent=M.link.store('sbo-creator-unsent.txt'),
        put=function(id) return front.character(id) end,
        known=function(id) return id=='eve' or Roster.get(id)~=nil end,locked=front.locked,
        -- EVE: the worn character off; nothing when none is worn or loads (its notice would say so).
        off=function()
            if M.characters and (M.characters.worn() or M.characters.loading()) then return front.character('off') end
        end,
        show=stage.show,restore=stage.off,leave=stage.leave})
    -- The screen's model: the in-game one, or the title's while the title opened it.
    local active=model
    -- A title model left active by a closed creator gives way to the in-game one at the next open.
    local proxy=setmetatable({open=function(tab,at)
        if active==tmodel and opening then return tmodel.open(1,'eve',title.slot,title.first_time==true) end
        if active==tmodel then title,active=nil,model end
        return model.open(tab,at)
    end},{__index=function(_,k) return active[k] end})
    M.character_creator=require('characters.ui.creator_view').new({kit=M.kit,model=proxy,words=M.words,log=log,
        -- The stage's tick first: before the first tick of a Lua load, a stage still entered from an earlier load is
        -- left, so that leave never ends this entry.
        enter=function() stage.tick(); return stage.enter() end,
        signed=function() return signed(M.link.status()) end,steam=function() return M.link.me() end,
        stored=function() return store.load() end})
    local view=M.character_creator
    M.character_title={
        open=function(o)
            if view.is_open() then return false,'the character creator is open' end
            title,active,opening=o,tmodel,true
            local ran,ok,why=pcall(view.open,1)
            opening=false
            if not ran then ok,why=false,tostring(ok) end
            if not ok then title,active=nil,model end
            return ok,why
        end,
        close=function() if active==tmodel and view.is_open() then view.close() end end,
        is_open=function() return active==tmodel and view.is_open() end,
        enter=function() return stage.enter() end,
        leave=function() return stage.close() end,
        state=function() return stage.state() end,
        -- The Online list's slot under the cursor on the stage: a roster id, or 'eve' for EVE's own look.
        dress=function(id) return stage.show(id) end,
        hold=function(f) made.held=f end}
    -- The Online page's Characters block (main/input.lua lists it): the stored pick's name, EVE when none is stored.
    -- Its press answers a function that ui/kit/online_page.lua runs once SB's menu closed: the creator on its
    -- Character tab. A refused open says its notice on screen.
    function M.character_block(w)
        local t=w.characters.creator
        local row=Roster.get(store.load() or '')
        return {id='character',label=t.head,rows={{id='pick',text=t.character,shown=row and row.name or 'EVE',
            desc=t.change,press=function()
                return true,nil,function()
                    local till=os.clock()+AGAIN
                    made.ask=function()
                        local ok,why=M.character_creator.open(2)
                        if not ok and why==Stage.BUSY and os.clock()<till then return end
                        made.ask=nil
                        if ok then return end
                        log('creator: not opened from the Online page: '..tostring(why))
                        tell(M,notice(why))
                    end
                    made.ask()
                end
            end}}}
    end
end,
},
}
