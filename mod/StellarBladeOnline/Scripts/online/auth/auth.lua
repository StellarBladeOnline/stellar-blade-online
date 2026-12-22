-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The SBO sign-in for public play, as the native part says it in sbo-status.txt (online/auth/login.h's
-- status_line): auth=<state> <asks refused> <bad hosts> <players refused>[ <ban reason or version>]. read() parses
-- the line, tracker() turns each change into the notices to show (their words are T.<language>.auth). integrity: the
-- SBO server refused SBO's files, the reason is the version to reinstall; update: its version gate refused this SBO,
-- the reason is the version to install. A license borrower's ban has no reason: the acard= line's card (online/auth/
-- card.h, the same native part) is of kind ban_owner. Her notice is then the card's owner_body.
local Auth={}
local STATES={off=true,signing=true,ok=true,banned=true,unreachable=true,expired=true,integrity=true,update=true}
-- The outcomes a rise of the refused asks says again: public play stays closed in each.
local CLOSED={banned=true,unreachable=true,expired=true,integrity=true,update=true}
-- {state=,asks=,hosts=,players=,reason=,owner=} from the first auth= line of a status text, or nil: no line, an
-- unknown state word or a count that is not digits. owner: true for a ban with no reason while the acard= card is of
-- kind ban_owner (a license borrower), else nil. The owner's local test build (tools/install.py --auth-local) writes
-- auth=local <state> ...: the same fields follow the word.
function Auth.read(text)
    local line=('\n'..(text or '')):match('\nauth=([^\r\n]*)')
    if not line then return nil end
    line=line:match('^local (.*)$') or line
    local state,asks,hosts,players,rest=line:match('^(%a+) (%d+) (%d+) (%d+)(.*)$')
    if not STATES[state] or rest~='' and rest:sub(1,1)~=' ' then return nil end
    local reason=rest:sub(2)
    local owner=state=='banned' and reason=='' and ('\n'..text):match('\nacard=%d+ (%S+)')=='ban_owner' or nil
    return {state=state,asks=tonumber(asks),hosts=tonumber(hosts),players=tonumber(players),
        reason=reason~='' and reason or nil,owner=owner}
end
-- step(info) gives the notices of this read as a list of {key=,arg=,owner=} (arg: the ban reason or the version of
-- integrity and update, nil when none; owner: banned is a license borrower's). The first step only remembers, so a Lua reload shows nothing old. off forgets the
-- outcome last shown; signing shows when it starts and no outcome was shown since the last off; ok, banned (with its
-- reason), unreachable, expired, integrity and update (with their version) show when they differ from the outcome last
-- shown; a rise of the refused asks shows a closed outcome again; a rise of the bad hosts shows host_bad, of the
-- players refused player_refused.
-- info.held: a full screen of the Online entry is up. signing and ok then wait: the first step after it says the state
-- of then. The other notices are never held. An ok that waited still ends the outcome shown before it, so the same
-- problem after it is said again.
function Auth.tracker()
    local last,shown -- The info of the previous step; the outcome last shown, as key and reason.
    return function(info)
        if last and info.held and (info.state=='signing' or info.state=='ok') then
            if info.state=='ok' and shown~='ok:' then shown=nil end
            return {}
        end
        local out={}
        local outcome=info.state~='off' and info.state~='signing'
            and info.state..(info.owner and '/owner' or '')..':'..(info.reason or '') or nil
        if last then
            if info.state=='signing' and last.state~='signing' and not shown then out[1]={key='signing'}
            elseif outcome and (outcome~=shown or CLOSED[info.state] and info.asks>last.asks) then
                out[1]={key=info.state,arg=(info.state=='banned' or info.state=='integrity' or info.state=='update')
                    and info.reason or nil,owner=info.owner}
            end
            if info.hosts>last.hosts then out[#out+1]={key='host_bad'} end
            if info.players>last.players then out[#out+1]={key='player_refused'} end
        end
        if info.state=='off' then shown=nil elseif outcome then shown=outcome end
        last=info
        return out
    end
end
return Auth
