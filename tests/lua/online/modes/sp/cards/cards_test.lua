-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/cards/cards.lua: which modifiers are own, enemy and no cards. The offers: seeded, stable, never a card
-- twice, no enemy card among her own. Twelve seconds, then the first card or the one she moved to. The team vote between
-- the games of one run, forged lines, a waiting player, one who joins late and the clean end.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local C=require('online.modes.sp.cards.cards')
local MODS=dofile('mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/generated.lua').MODS
local at={}
for i,d in ipairs(MODS) do at[d.name]=i end

-- The two kinds. No card of her own changes the enemies in any way. A lost jump, sprint or dash stands on its card.
local n={own=0,team=0}
for _,d in ipairs(MODS) do
    local kind=C.kind(d)
    if kind then n[kind]=n[kind]+1 end
    if kind=='own' then
        assert(#d.mobs==0 and d.mobSpeed==1 and not d.mobScale and not d.tierUp,d.name)
        for _,rows in ipairs({d.eve,d.pulse or {}}) do for _,r in ipairs(rows) do assert(not r:find('^RL_MX_M_'),d.name) end end
    end
    for _,r in ipairs(d.eve) do
        local word=({RL_MX_P_007='jump',RL_MX_P_012='dash',RL_MX_P_051='sprint'})[r]
        assert(not word or d.down:lower():find(word),d.name..' takes '..tostring(word)..' and does not say so')
    end
end
assert(n.own==30 and n.team==19,n.own..' own, '..n.team..' enemy')
assert(C.kind(MODS[at['Tachy Unbound']])==nil and C.kind(MODS[at['Iron Foes']])=='team'
    and C.kind(MODS[at['Tank Mode']])=='team' and C.kind(MODS[at['Bounty Hunter']])=='team')
local function any() return true end
local a,b=C.offer(MODS,'own','sp-1|76|4',any),C.offer(MODS,'own','sp-1|76|4',any)
assert(a[1]==b[1] and a[2]==b[2] and a[3]==b[3],'one seed gives two offers')
local seen,count={},0
for i=1,200 do
    local t=C.offer(MODS,'own','sp-'..i..'|76|4',any)
    assert(t[1]~=t[2] and t[1]~=t[3] and t[2]~=t[3])
    for _,p in ipairs(t) do if not seen[p] then seen[p],count=true,count+1 end end
end
assert(count==30,'only '..count..' of the 30 own cards are ever offered')
assert(C.offer(MODS,'own','x',function(p) return p==1 or p==2 end)==nil)

-- One player's game over a shared clock and a link that hands its lines to the other games.
local clock,games=100,{}
local function pass(k) for _=1,k or 1 do clock=clock+0.25; for _,g in ipairs(games) do g.cards.tick() end end end
local function game(id,role,run)
    local g={id=id,taken={},logs={},voters={},line=nil,ok=true,sent={}}
    g.run={id=run or 'sp-1',me=id,role=role,wave=1,cleared=false,joined=1,frozen=false}
    g.cards=C.new({mods=MODS,run=function() return g.run end,
        fits=function() return function(p) return not g.held or not g.held[p] end end,
        take=function(place,wave,team,on)
            g.taken[#g.taken+1]={place=place,wave=wave,team=team,on=on}
            return team and (on or 12) or true
        end,
        caught=function()
            if not g.line then return false end
            g.taken[#g.taken+1]={place=g.line,wave=10,team=true}
            g.line=nil
            return true
        end,
        voters=function() return g.voters end,
        may=function(who) for _,v in ipairs(g.voters) do if v==who then return true end end return false end,
        send=function(word,text)
            if not g.ok then return false end
            g.sent[#g.sent+1]=word..' '..text
            for _,other in ipairs(games) do if other~=g then other.cards.line(word,id,text) end end
        end,
        clock=function() return clock end,log=function(m) g.logs[#g.logs+1]=m end})
    games[#games+1]=g
    return g
end
local function after(g,wave) g.run.wave,g.run.cleared=wave,true end

-- Alone. Cards come once wave 4 is won. The same three in another game of this run and player, others for another one.
local g,twin,mate=game('76','solo'),game('76','solo'),game('77','solo')
pass(4)
assert(g.cards.shown()==nil,'cards before wave 4 is over')
for _,x in ipairs(games) do x.run.wave=4 end
pass()
assert(g.cards.shown()==nil,'cards while wave 4 is fought')
for _,x in ipairs(games) do x.run.cleared=true end
pass()
local s,t,m=g.cards.shown(),twin.cards.shown(),mate.cards.shown()
do
    local k=0
    for i in ipairs(MODS) do if g.cards.offered(i) then k=k+1 end end
    assert(k==3 and g.cards.offered(at[s.cards[2].name]))
end
assert(s and s.wave==4 and not s.team and s.left==12 and s.mark==1 and not s.votes)
local others=0
for i=1,3 do
    assert(s.cards[i]==t.cards[i] and C.kind(s.cards[i])=='own')
    if s.cards[i]~=m.cards[i] then others=others+1 end
end
assert(others>0,'two players of a run get the same three cards')
-- They stay up into the next wave. After twelve seconds with no press the first card is hers, once.
for _,x in ipairs(games) do x.run.wave,x.run.cleared=5,false end
pass(47)
assert(g.cards.shown() and #g.taken==0,'gone after '..12-0.25)
pass()
assert(g.cards.shown()==nil and #g.taken==1 and MODS[g.taken[1].place]==s.cards[1] and g.taken[1].wave==4 and not g.taken[1].team)
pass(100)
assert(#g.taken==1,'a second card for one wave')
-- A press takes that card at once. The second press of the same wave takes nothing.
games={}
g=game('76','solo'); after(g,4); pass()
s=g.cards.shown()
assert(g.cards.pick(3)==true and MODS[g.taken[1].place]==s.cards[3] and g.cards.shown()==nil and not g.cards.pick(1) and #g.taken==1)
-- The pad: move marks the next card, confirm takes it. The mark goes round.
games={}
g=game('76','solo'); after(g,4); pass()
g.cards.move()
assert(g.cards.shown().mark==2 and #g.taken==0)
g.cards.move(); g.cards.move()
assert(g.cards.shown().mark==1)
g.cards.move(); g.cards.confirm()
assert(MODS[g.taken[1].place]==s.cards[2])
-- Moved and not confirmed: the marked card is hers as the time ends.
games={}
g=game('76','solo'); after(g,4); pass(); g.cards.move(); pass(48)
assert(#g.taken==1 and MODS[g.taken[1].place]==s.cards[2])
-- A pause of a player alone stops the time.
games={}
g=game('76','solo'); after(g,4); pass(); g.run.frozen=true; pass(200)
assert(g.cards.shown().left==12 and #g.taken==0)
g.run.frozen=false; pass(48); assert(#g.taken==1)

-- Never a card twice in a run, over all three. Wave 10 has enemy cards only. A held modifier is no card.
for run=1,40 do
    games={}
    g=game('76','solo','sp-'..run)
    local got={}
    g.held={[at['Glass Cannon']]=true,[at['Bullet Hell']]=true}
    for _,wave in ipairs({4,10,14}) do
        after(g,wave); pass()
        s=g.cards.shown()
        for _,d in ipairs(s.cards) do
            assert(not got[d.name],'run '..run..': '..d.name..' twice')
            assert(C.kind(d)==(wave==10 and 'team' or 'own') and d.name~='Glass Cannon' and d.name~='Bullet Hell',d.name)
            got[d.name]=true
        end
        assert((s.team==true)==(wave==10) and not s.votes)
        g.cards.pick(2); pass()
    end
    assert(#g.taken==3 and g.taken[2].team==true and g.cards.shown()==nil,'alone the vote is not the pick')
end

-- The vote. The host offers, every game shows the same cards and votes, the host's count decides.
local function team(names)
    games={}
    local list={}
    for i,name in ipairs(names) do list[i]=game(name,i==1 and 'host' or 'guest') end
    for _,x in ipairs(list) do
        for _,name in ipairs(names) do if name~=x.id then x.voters[#x.voters+1]=name end end
        after(x,10)
    end
    return table.unpack(list)
end
local host,ada,bea,cid=team({'1','2','3','4'})
ada.cards.tick()
assert(ada.cards.shown()==nil,'a guest makes the enemy offer herself')
pass()
s=host.cards.shown()
assert(s.team and #host.sent==1 and host.sent[1]:find('^spvote sp%-1 10 .* 12$'))
for _,x in ipairs({ada,bea,cid}) do for i=1,3 do assert(x.cards.shown().cards[i]==s.cards[i]) end end
ada.cards.pick(3); ada.cards.pick(2); bea.cards.pick(2); pass()
for _,x in ipairs(games) do
    local votes=x.cards.shown().votes
    assert(votes[1]==0 and votes[2]==1 and votes[3]==1,'votes '..table.concat(votes,' '))
end
-- A tie at the end of the time is the lower number. Each game takes the card once.
pass(60)
for _,x in ipairs(games) do
    assert(#x.taken==1 and MODS[x.taken[1].place]==s.cards[2] and x.taken[1].team and x.taken[1].wave==10,'game '..x.id)
    assert(x.cards.shown()==nil)
end
-- Everyone voted: the result comes at once.
host,ada=team({'1','2'})
pass(); ada.cards.pick(3); host.cards.pick(3); pass(2)
assert(#host.taken==1 and #ada.taken==1 and host.taken[1].place==ada.taken[1].place)
assert(ada.taken[1].on==12,'the wave the card goes on is not the host\'s')
-- No vote: the first card.
host,ada=team({'1','2'})
pass(); s=host.cards.shown(); pass(50)
assert(MODS[host.taken[1].place]==s.cards[1] and MODS[ada.taken[1].place]==s.cards[1])
-- A stranger, a waiting player and a second vote count nothing. No line of a guest reaches the host as an offer.
host,ada=team({'1','2'})
pass(); s=host.cards.shown()
host.cards.line('spvoted','99','sp-1 10 3'); host.cards.line('spvoted','2','sp-1 10 2'); host.cards.line('spvoted','2','sp-1 10 3')
host.cards.line('spvoted','2','sp-9 10 3'); host.cards.line('spchosen','2','sp-1 10 '..at['Bullet Hell']..' 12')
assert(#host.taken==0 and host.cards.shown().votes[3]==0 and host.cards.shown().votes[2]==1)
-- A guest takes no card of another run, no own card and nothing unknown as the team's.
host,ada=team({'1','2'})
for _,text in ipairs({'sp-9 10 '..at['Bullet Hell'],'sp-1 10 '..at['Glass Cannon'],'sp-1 10 '..at['Tachy Unbound'],
    'sp-1 10 999','sp-1 4 '..at['Bullet Hell'],'x'}) do ada.cards.line('spchosen','1',text..' 12') end
ada.cards.line('spvote','1',('sp-1 10 %d %d %d 12'):format(at['Glass Cannon'],at['Bullet Hell'],at['Iron Foes']))
assert(#ada.taken==0 and ada.cards.shown()==nil)
-- The link refuses a line: the offer and the vote go at a later pass.
host,ada=team({'1','2'})
host.ok=false; pass(3)
assert(host.cards.shown() and ada.cards.shown()==nil)
host.ok=true; pass()
assert(ada.cards.shown())
ada.ok=false; ada.cards.pick(3); pass(2)
assert(host.cards.shown().votes[3]==0)
ada.ok=true; pass(2)
assert(host.cards.shown()==nil or host.cards.shown().votes[3]==1)
-- Her link drops for a second while the vote is open. The row is back with the time left. Her vote still counts. The vote
-- does not end while she is gone. held: the host sees her gone too.
for _,held in ipairs({false,true}) do
    host,ada=team({'1','2'})
    pass(8); s=ada.cards.shown()
    local run=ada.run
    ada.run,ada.ok=nil,false
    if held then host.voters={} end
    host.cards.pick(1); pass(4)
    assert(ada.cards.shown()==nil and #host.taken==0,'the host alone decides while she is gone for a second')
    ada.run,ada.ok=run,true
    host.voters={'2'}; pass(2)
    t=ada.cards.shown()
    assert(t and t.cards[1]==s.cards[1] and t.left<=9 and t.left>=8 and not t.picked,'the vote does not come back')
    assert(ada.cards.pick(2) and host.cards.shown().votes[2]==0); pass(2)
    assert(#host.taken==1 and #ada.taken==1 and MODS[ada.taken[1].place]==s.cards[1])
end
-- Gone for longer than the vote: it does not come back.
host,ada=team({'1','2'})
pass(2)
do local run=ada.run; ada.run=nil; pass(60); ada.run=run; pass() end
assert(ada.cards.shown()==nil and #host.taken==1)
-- Three players. One votes, the others see it. She who voted and lost the link keeps her vote and gives no second one.
host,ada,bea=team({'1','2','3'})
pass(); bea.cards.pick(3); pass(); s=host.cards.shown()
do
    local run=bea.run
    bea.run,host.voters,ada.voters=nil,{'2'},{'1'}; pass(2)
    assert(host.cards.shown().votes[3]==0)
    bea.run,host.voters,ada.voters=run,{'2','3'},{'1','3'}; pass(2)
    assert(bea.cards.shown().picked==3 and not bea.cards.pick(1) and host.cards.shown().votes[3]==1)
end
ada.cards.pick(3); host.cards.pick(1); pass(2)
assert(MODS[host.taken[1].place]==s.cards[3])
-- One who becomes a voter while the vote is open gets the cards with the time left and the votes so far. At first the
-- host is alone with his cards, then she comes out of her wait.
for _,names in ipairs({{'1','2'},{'1','2','3'}}) do
    host,ada,bea=team(names)
    local run=ada.run
    ada.run,host.voters=nil,bea and {'3'} or {}
    if bea then bea.voters={'1'} end
    pass(8)
    if bea then bea.cards.pick(2) end
    pass()
    assert(host.cards.shown() and ada.cards.shown()==nil)
    ada.run,host.voters=run,bea and {'2','3'} or {'2'}
    if bea then bea.voters={'1','2'} end
    pass(2)
    s=ada.cards.shown()
    assert(s and s.cards[1]==host.cards.shown().cards[1] and s.left<=10 and s.left>=9,#names..' players: she waits out the vote')
    assert(s.votes[2]==(bea and 1 or 0),'she does not see the vote of the third player')
    ada.cards.pick(3); host.cards.pick(3); pass(2)
    assert(#host.taken==1 and #ada.taken==1 and MODS[ada.taken[1].place]==s.cards[3],'the vote does not end early')
end
-- One who left the run for good does not stop the vote's end.
host,ada=team({'1','2'})
pass(); host.voters={}; ada.run=nil; host.cards.pick(2); pass(50)
assert(#host.taken==1)
-- The result was lost, or she joined after the vote: the host's state line has the card. She takes it once.
host,ada=team({'1','2'})
pass(); ada.line=at['Bullet Hell']; pass()
assert(#ada.taken==1 and ada.cards.shown()==nil)
ada.cards.line('spchosen','1','sp-1 10 '..at['Bullet Hell']..' 12')
assert(#ada.taken==1,'the state line and the result give it twice')
games={}
local late=game('5','guest'); late.run.wave,late.run.joined=12,12
late.line=at['Bullet Hell']; pass(4)
assert(#late.taken==1 and late.cards.shown()==nil,'a late joiner gets cards of waves she did not play')
after(late,14); pass()
assert(late.cards.shown().wave==14)

-- The clean end: the run is over, its map loads or she waits. Nothing is taken. Another run starts afresh.
games={}
g=game('76','solo'); after(g,4); pass()
local was=g.run
g.run=nil; pass()
assert(g.cards.shown()==nil and not g.cards.pick(1) and not g.cards.move() and not g.cards.confirm() and #g.taken==0)
g.run=was; pass()
assert(g.cards.shown() and g.cards.shown().left==12,'she waited: her cards do not come back')
g.run={id='sp-2',me='76',role='solo',wave=4,cleared=true,joined=1}
assert(not g.cards.pick(1) and #g.taken==0,'a card of the last run')
pass(); assert(g.cards.shown().wave==4)
-- The next cards come while the old ones are up: the old card is settled first.
g.run.wave,g.run.cleared=11,false; pass(3)
assert(#g.taken==1 and g.taken[1].wave==4 and g.cards.shown().wave==10)
print('online/modes/sp/cards/cards_test ok')
