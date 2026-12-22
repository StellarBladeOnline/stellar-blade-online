-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- Presence: what the player's Steam and Discord friends see. Each 250 ms pass (main/pass.lua) tick() works out the
-- state from the link's status, the realm and the modes, then writes it to sbo-presence.txt when it changed. It also
-- writes it every TOUCH seconds, so the native part knows the module still runs (native/src/online/presence/presence.h
-- drops a state 15 s old). The native part turns it into Steam rich presence keys and a Discord activity.
-- What shows (the owner's decisions of 2026-12-08, D3, D4, D9, D10):
-- - Online (the realm joined): Discord "Online" and the region's name, by EVE's place on a map that holds several
--   (core/regions.lua's PLACES: Outlands). Steam keeps a Coop group if there is one.
-- - Matchmaking: Discord the mode's name; while searching nothing more, then in the lobby or in a match, (n of the
--   limit), the clock restarting at each round. A match joined with its code: "Private match", no count. No Steam
--   group: only the players who came together may be grouped (D4), which nothing records yet.
-- - A Coop session: Discord "Coop" or what it plays (Night Operation, Fishing tournament, Photo hunt, Survival
--   Protocol, a raid boss that is up), Hosting or Guest, (n of max). A Steam group for all its players while the lobby
--   is Public or Friends only: the random number of the link line's group=. An Invitation or Private one (the
--   link line's who=): "Private session", no group, no count.
-- - Solo: Discord "Survival Protocol" in a run, "Raid bosses" while a raid boss is up, else "Solo".
-- Texts in the player's language (words().presence). No player name, no lobby id, no join code, nor anything made from
-- one: a lobby id has 32 bits that vary, so a hash of it is found again in seconds.
-- o: {link=M.link, settings=main.lua's (changed in place: switches are booleans), words=function() -> the text table
-- in the player's language, online=function() -> M.online(), realm=function() -> online.mmo's realm state or nil,
-- night=function() -> Night Operation runs, fishing=function() -> the tournament's round or nil,
-- photohunt=function() -> the photo hunt's round or nil, sp=function() -> a Survival Protocol run is on,
-- raid=function() -> a raid boss is up, me=core/where.lua's me, clock=os.time, log=}.
local Place=require('online.presence.place')
local Regions=require('core.regions')
local Presence={}
Presence.TOUCH=5 -- Seconds between two writes of an unchanged state.
Presence.FILE='sbo-presence.txt'
-- The Discord large image: an asset key of the owner's Discord app (D6), '' until she uploads one.
Presence.IMAGE=''

local function on(v) return v==true or v=='on' end

-- The state now: {kind=, steam=, discord=, join=, group= (link.group()'s digits or '0'), size=, details=, state=,
-- party=, party_max=}. details and state are words' paths for say(): 'presence.<word>', 'module.<module name>',
-- 'mode.<match mode>', 'lobby.<lobby menu row>', 'place.<map hash>' or 'region.<region name>', state nil for none.
-- kind names what the elapsed clock counts: it restarts when kind changes. No text here: the language is read only when
-- the state changes (say()).
function Presence.state(o)
    local s=o.settings or {}
    local link=o.link
    local out={steam=on(s.steam_presence),discord=on(s.discord_presence),join=on(s.presence_join),group='0',size=0,
        party=0,party_max=0}
    local mode=link and link.mode()
    local match=link and link.match()
    local coop=link and (mode=='host' or mode=='guest') and link.host() or nil
    -- The type our lobby was made with (the link line's who=), never the who_can_join setting: that one counts at the
    -- next host. sbo host <word> also takes another word. nil outside a lobby or with an older DLL.
    local who=link and link.who and link.who()
    local private=who=='invitation' or who=='closed'
    if coop then
        local players=link.crowd()+1
        local max=math.tointeger(tonumber(coop.max or (mode=='host' and s.max_players) or '')) or players
        out.party,out.party_max=players,math.max(players,max)
        if link.group() then out.group,out.size=link.group(),players end
        if private then out.party,out.party_max=0,0 end
    end
    local realm=o.realm and o.realm()
    if o.online() and realm and realm.joined then
        out.kind,out.details,out.state='online','presence.online','place.'..tostring(realm.region)
        local me=o.me()
        if me and Regions.PLACES[me.map] and Place.hash(me.map)==realm.region then
            out.state='region.'..Regions.at(me.map,me.at.X,me.at.Y).name
        end
        out.party,out.party_max=0,0
    elseif match then
        -- The clock counts the search, the lobby, then each round from its start.
        local round=match.state=='playing' and link.round and link.round()
        out.kind='match '..tostring(match.mode)..' '..(match.state=='searching' and 'searching'
            or match.state=='playing' and 'round '..tostring(round and round.n or '') or 'lobby')
        out.details='mode.'..tostring(match.mode)
        out.state=match.state=='playing' and 'presence.match' or match.state~='searching' and 'presence.lobby' or nil
        out.party,out.party_max=match.members or 0,match.limit or 0
        if private then out.state,out.party,out.party_max='lobby.private',0,0 end -- A match joined with its code.
    elseif coop then
        local round=function(f) local r=f and f(); return r and r.phase=='play' end
        local sub=o.night() and 'online.modes.nightop' or round(o.fishing) and 'online.modes.fishing'
            or round(o.photohunt) and 'online.modes.photohunt' or o.sp() and 'online.modes.sp'
            or o.raid() and 'world.raids' or nil
        out.kind=sub and 'coop '..sub or 'coop'
        out.details=sub and 'module.'..sub or 'presence.coop'
        if private then out.state='presence.private'
        elseif sub=='online.modes.sp' then out.state=nil -- Survival Protocol: its name alone, as in a solo run.
        elseif sub then out.state='presence.coop'
        else out.state=mode=='host' and 'presence.hosting' or 'presence.guest' end
    elseif o.sp() then -- A solo Survival Protocol run.
        out.kind,out.details='sp','module.online.modes.sp'
    elseif o.raid() then
        out.kind,out.details='raid','module.world.raids'
    else
        out.kind,out.details='solo','presence.solo'
    end
    if out.group~='0' and not out.group:match('^%d+$') then out.group='0' end
    if out.group=='0' then out.size=0 end
    return out
end

-- A word path of state() in the words w (a language's table), or nil.
function Presence.say(path,w)
    if not path then return nil end
    local kind,rest=path:match('^(%a+)%.(.+)$')
    if kind=='presence' then return w.presence and w.presence[rest] end
    if kind=='module' then return w.modules and w.modules[rest] end
    if kind=='mode' then return w.lobby and w.lobby.mode and w.lobby.mode[rest] or rest end
    if kind=='lobby' then return w.lobby and w.lobby.row and w.lobby.row[rest] end
    if kind=='place' then return Place.name(rest,w.entry and w.entry.places) end
    if kind=='region' then return w.entry and w.entry.places and w.entry.places[rest] end
    return nil
end

-- The file's text (native/src/online/presence/presence.h's format): no line break inside a value.
function Presence.text(t,w,session,start)
    local function clean(v) return (tostring(v or ''):gsub('[\r\n]',' ')) end
    return table.concat({'presence 1','session='..clean(session),'steam='..(t.steam and 1 or 0),
        'discord='..(t.discord and 1 or 0),'join='..(t.join and 1 or 0),'group='..t.group,'size='..t.size,
        'follow=','details='..clean(Presence.say(t.details,w)),'state='..clean(Presence.say(t.state,w)),
        'start='..(start or 0),'party='..t.party..'/'..t.party_max,'image='..Presence.IMAGE,'image_text='},'\n')..'\n'
end

function Presence.new(o)
    local self={}
    local written,at,kind,since,session=nil,nil,nil,0,nil
    -- The last tick's state and the key that decides a new text: the state's fields, the session token, the menu
    -- language setting and the minute.
    local last,said,text
    local function key(t)
        return table.concat({t.kind,tostring(session),tostring(t.steam),tostring(t.discord),tostring(t.join),t.group,
            t.size,tostring(t.details),tostring(t.state),t.party,t.party_max,
            tostring(o.settings and o.settings.ui_language),since,
            o.clock()//60},'|') -- The minute: SB's own language (ui_language=game) is read again once a minute.
    end
    function self.tick()
        local t=Presence.state(o)
        local now=o.clock()
        if t.kind~=kind then kind,since=t.kind,now end
        last=t
        session=session or (o.link.read_file('sbo-session.txt') or ''):match('^[^\r\n]+') -- nil: read again next pass.
        local k=key(t)
        if k~=said then text,said=Presence.text(t,o.words() or {},session,since),k end -- The language, read here only.
        if text==written and at and now-at<Presence.TOUCH then return end
        local ok,why=o.link.write_file(Presence.FILE,text)
        if ok then
            if text~=written then o.log('presence: '..t.kind..(t.group~='0' and ', grouped' or '')) end
            written,at=text,now
        elseif text~=written then
            o.log('presence: '..tostring(why))
            written,at=text,now -- Tried again at the next TOUCH, not at every pass.
        end
    end
    -- One line for sbo presence, in English.
    function self.line()
        local t=last or Presence.state(o)
        local en=require('ui.text').en
        local details,state=Presence.say(t.details,en),Presence.say(t.state,en)
        local discord=t.discord and (tostring(details or '')..(state and ' / '..state or '')
            ..(t.party_max>0 and string.format(' (%d of %d)',t.party,t.party_max) or '')) or 'off'
        return string.format('presence: Steam %s, group %s, Join Game %s; Discord %s',t.steam and 'on' or 'off',
            t.steam and t.group~='0' and 'shown (size '..t.size..')' or 'none',
            t.steam and t.join and 'on (no follow token yet)' or 'off',
            discord)
    end
    return self
end
return Presence
