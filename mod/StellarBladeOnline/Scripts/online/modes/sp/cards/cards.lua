-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The upgrade cards of a Survival Protocol run, without the game: after waves 4, 10 and 14 she gets three cards for
-- twelve seconds while the fight goes on. A card is one of SP's run modifiers (legacy/generated.lua's MODS), named by
-- its place there. Waves 4 and 14 bring cards of her own. Wave 10 brings one enemy card for the team, by a vote
-- (cards/vote.lua). The screen is ui/cards.lua. The effects are legacy/main.lua's (rlTakeCard).
-- Her own three are seeded from the run id and her SteamID, so no line is needed. The host offers the enemy cards.
local Vote=require('online.modes.sp.cards.vote')
local Cards={}
Cards.WAVES={[4]='own',[10]='team',[14]='own'}
Cards.SECONDS=12
Cards.LAST=1 -- With this many seconds left a card she moved to is hers without a confirm.
Cards.OFF={['Tachy Unbound']=true} -- It made EVE immortal.

-- A card that changes the enemies in any way: their effects, speed, size or strains.
function Cards.enemy(d)
    return #(d.mobs or {})>0 or (d.mobSpeed or 1)~=1 or d.mobScale~=nil or d.tierUp~=nil
end
function Cards.kind(d)
    if Cards.OFF[d.name] then return nil end
    return Cards.enemy(d) and 'team' or 'own'
end
-- The same number in every game for the same text: FNV-1a, then murmur3's last mix.
local function hash(text)
    local x=2166136261
    for _,b in ipairs({text:byte(1,-1)}) do x=((x~b)*16777619)&0xffffffff end
    x=((x~(x>>16))*0x85ebca6b)&0xffffffff
    x=((x~(x>>13))*0xc2b2ae35)&0xffffffff
    return x~(x>>16)
end
-- Three places in mods of that kind, or nil when fewer are left. seed: a text. fits(place): false for a card that
-- cannot be offered now.
function Cards.offer(mods,kind,seed,fits)
    local pool={}
    for i,d in ipairs(mods) do
        if Cards.kind(d)==kind and fits(i) then pool[#pool+1]={place=i,at=hash(seed..'|'..i)} end
    end
    if #pool<3 then return nil end
    table.sort(pool,function(a,b) return a.at<b.at or a.at==b.at and a.place<b.place end)
    return {pool[1].place,pool[2].place,pool[3].place}
end

-- o: mods (MODS), run() (nil outside a wave run she plays, else {id (the run id its players share), me (her SteamID or
-- nil), role ('solo', 'host' or 'guest'), wave, cleared (true once that wave is won), joined (the first wave she
-- plays), frozen (true while the game is paused for her alone)}), fits(team) (gives
-- fits(place) for Cards.offer), take(place, wave, team), caught()
-- (takes the enemy card of the host's state line), voters() (the SteamIDs of the other players who may vote), may(id),
-- send(word, text) (false: not sent), clock() in seconds, log(m).
function Cards.new(o)
    local self={}
    local id=nil -- The run the tables below belong to.
    local offers,done={},{} -- By wave: the three places offered, and true once that wave's card is settled.
    local now=nil -- The cards on screen: {wave, team, places, left, mark, moved, picked, vote,
    -- shared (others vote too), offer and unsent (lines to send)}.
    local last=nil

    local function settle(place)
        done[now.wave]=true
        o.log(('card after wave %d: %s%s'):format(now.wave,o.mods[place].name,now.team and ' (team)' or ''))
        o.take(place,now.wave,now.team)
        now=nil
    end
    local function open(wave,team,places,mine)
        offers[wave]=places
        now={wave=wave,team=team,places=places,left=Cards.SECONDS,mark=1}
        if team then now.vote=Vote.new(function(who) return who==mine or o.may(who) end) end
        o.log(('cards after wave %d: %s, %s, %s'):format(wave,o.mods[places[1]].name,o.mods[places[2]].name,
            o.mods[places[3]].name))
    end
    local function offered_before(place)
        for _,t in pairs(offers) do for _,p in ipairs(t) do if p==place then return true end end end
        return false
    end
    -- The newest card wave behind her that is not settled.
    local function due(r)
        local found=nil
        for wave in pairs(Cards.WAVES) do
            if wave>=(r.joined or 1) and (r.wave>wave or r.wave==wave and r.cleared) and wave>(found or 0) then found=wave end
        end
        return found and not done[found] and found or nil
    end
    local function current()
        local r=o.run()
        if not r then return nil end
        if r.id~=id then id,offers,done,now=r.id,{},{},nil end
        return r
    end
    local function me(r) return r.me or 'me' end

    -- She takes card n, once.
    function self.pick(n)
        local r=now and not now.picked and now.places[n] and current()
        if not (r and now) then return false end
        now.mark,now.picked=n,n
        if not now.team then settle(now.places[n]) return true end
        now.vote.cast(me(r),n)
        if r.role~='solo' then now.unsent=Vote.cast_text(r.id,now.wave,n) end
        return true
    end
    -- The next card is marked. The marked one is hers once the time is over.
    function self.move()
        if not now or now.picked then return false end
        now.mark,now.moved=now.mark%3+1,true
        return true
    end
    function self.confirm() return now~=nil and self.pick(now.mark) end
    -- What the screen shows, or nil: {wave, team, left, mark, picked, cards (three MODS entries), votes (for a team
    -- card with other players: the votes for each)}.
    function self.shown()
        if not now then return nil end
        return {wave=now.wave,team=now.team,left=math.max(0,now.left),mark=now.mark,picked=now.picked,
            cards={o.mods[now.places[1]],o.mods[now.places[2]],o.mods[now.places[3]]},
            votes=now.team and now.shared and now.vote.counts() or nil}
    end
    -- The marked card and the one she took (nil: none yet), or nothing without cards. It makes no table: the input asks
    -- 30 times a second.
    function self.marked()
        if now then return now.mark,now.picked end
    end
    -- Every 250 ms.
    function self.tick()
        local t=o.clock()
        local passed=t-(last or t)
        last=t
        local r=current()
        if not r then now=nil return end -- The run is over, its map loads or she waits for the next wave.
        if o.caught() then
            for wave,kind in pairs(Cards.WAVES) do if kind=='team' then done[wave]=true end end
            if now and now.team then now=nil end
        end
        local wave=due(r)
        if wave and now and now.wave<wave then now.left=0 end -- Its time is over: the next cards wait.
        if wave and not now then
            local team=Cards.WAVES[wave]=='team'
            -- A guest's enemy cards come with the host's spvote.
            if not (team and r.role=='guest') then
                local fits=o.fits(team)
                local places=offers[wave] or Cards.offer(o.mods,Cards.WAVES[wave],
                    r.id..'|'..(team and 'team' or me(r))..'|'..wave,
                    function(place) return not offered_before(place) and fits(place) end)
                if places then
                    open(wave,team,places,me(r))
                    if team and r.role=='host' then now.offer=Vote.offer_text(r.id,wave,places) end
                else done[wave]=true end
                passed=0
            end
        end
        if not now then return end
        if not r.frozen then now.left=now.left-passed end
        if not now.picked and now.moved and now.left<=Cards.LAST then
            self.pick(now.mark)
            if not now then return end
        end
        if not now.team then
            if now.left<=0 then settle(now.places[1]) end
            return
        end
        local others=r.role~='solo' and o.voters() or {}
        now.shared=r.role=='guest' or #others>0
        -- A line the link did not take is tried again at the next pass.
        if now.offer and (#others==0 or o.send(Vote.OFFER,now.offer)~=false) then now.offer=nil end
        if now.unsent and not now.offer and (not now.shared or o.send(Vote.CAST,now.unsent)~=false) then now.unsent=nil end
        if r.role=='guest' then
            if now.left<=0 then now=nil end -- The card comes with spchosen, else with the host's state line.
            return
        end
        local _,all=now.vote.counts()
        if now.left<=0 or all>#others then
            local place=now.places[now.vote.winner()]
            if #others>0 then o.send(Vote.CHOSEN,Vote.cast_text(r.id,now.wave,place)) end
            settle(place)
        end
    end
    -- A line of the vote. The relay (coop.lua) lets spvote and spchosen through from the host only.
    function self.line(word,from,text)
        local l,r=Vote.read(word,text),current()
        if not (l and r) or l.run~=r.id or Cards.WAVES[l.id]~='team' then return end
        if word==Vote.CAST then
            if now and now.wave==l.id then now.vote.cast(from,l.n) end
            return
        end
        if r.role~='guest' or done[l.id] then return end
        local function team(place) return o.mods[place]~=nil and Cards.kind(o.mods[place])=='team' end
        if word==Vote.OFFER then
            if offers[l.id] or not (team(l.places[1]) and team(l.places[2]) and team(l.places[3])) then return end
            if now then settle(now.places[now.picked or now.mark]) end
            open(l.id,true,l.places,me(r))
            now.shared=true
        elseif word==Vote.CHOSEN and team(l.n) then
            done[l.id]=true
            if now and now.team then now=nil end
            o.log(('card after wave %d: %s (team)'):format(l.id,o.mods[l.n].name))
            o.take(l.n,l.id,true)
        end
    end
    return self
end
return Cards
