-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/online.lua over a fake entry_api: the Missions answer read and its bad parts dropped; nil before a
-- read; tier, open, done_at, ever_done and top from the marks; a start asked and refused with its words; the run's
-- mission read not done then done posts done once, too_soon sends it again after POST s, a done read with no not done
-- before it posts nothing, except while the run's own mission save plays (it holds the end already); done sent again
-- only on no answer, 429, 5xx and too_soon, another refusal stops it with its words; the four character refusal words
-- in every language; framing; an SBO server without the routes leaves
-- everything nil; one with another count of missions reads as none done, said once in the log. Mid-mission play: the
-- mission save armed once per run with its mission, each new step posted (a refusal waits POST s), the host's members
-- invited once while the mission plays, her done naming them, the mission save off once the run closed, give up; a
-- member's invite said once, her join (the mission save off, the host's mission loaded), no done of hers while joined,
-- the credit, the host's run closed, a restart in the session and her leaving it. The way home: nothing before the
-- server marked the mission done, nothing for a done it did not mark, asked once after CALM quiet seconds and one
-- notice, waiting while something holds her, asked again after a try that did not start with a longer wait, ended by
-- another Play and by a new start, a done whose answer was lost (the record says it, before the done goes again or
-- after a no_run; not once she gave the run up or started another; a repeat whose run was replaced: home without a
-- result), a member only after her credit and her host's word (or
-- his session's end), her own run left alone until she is home. The result kept for the results page: a first clear, one
-- with 0 XP, a repeat, a dup and a lost answer (no XP, first not known), the missions opened, a raised tier, the credited
-- members, home only in SBO Xion, a member's from the record; given until seen, dropped at another Play, for another
-- character, at a Start and at a join. One dropped unseen is said once as the notice of its done. The notice of a done:
-- not said while the page can show, said when it cannot or when she does not go home. The win kept until the server
-- took its done.
-- After an ending (held()): home at the first quiet pass, then 10 and 30 s after refusals. With no done taken after
-- LEAVE s home all the same: no notice, no result, the run open and its done posted from there. A credited member waits
-- LEAVE s for her host, one credited later gets the notice only.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Online=require('story.escalation.online')
local Z=('0'):rep(15)
local MISSIONS={character='0123456789abcdef',tier=2,marks={'111111111111100',Z,Z,Z,Z,Z},
    open={1,2,3,4,5,6,7,8,9,10,11,12,13,14,15},framing=false,run=nil}
local s=Online.take(MISSIONS)
assert(s.tier==2 and s.marks[1]=='111111111111100' and s.marks[2]==Z and s.open[13] and not s.run)
local bad=Online.take({tier=9,marks={'12',Z},open={'x'}})
assert(bad.tier==6 and bad.marks[1]==Z and not next(bad.open),'a bad mark reads as none, the tier at most 6')
assert(Online.take(nil)==nil and Online.take({marks={}})==nil)

local calls,told,logs={},{},{}
local g={clock=0,reads=nil}
local api={busy=function() return #calls>0 and not calls[#calls].answered end,ready=function() return true end,
    character=function() return '0123456789abcdef' end,
    call=function(verb,path,body,done) calls[#calls+1]={verb=verb,path=path,body=body,done=done} return true end}
local function answer(status,v)
    local c=calls[#calls]
    assert(c and not c.answered)
    c.answered=true
    c.done(status,v)
end
local W=require('ui.text').en
local o=Online.new({api=function() return api end,missions=function() return g.reads end,
    tell=function(f) told[#told+1]=f(W) end,log=function(m) logs[#logs+1]=m end,clock=function() return g.clock end})
assert(o.tier()==nil and o.open(1)==nil and o.state()=='nosave' and o.record()=='unread')
o.tick()
assert(calls[1].path=='/v1/me/missions?character=0123456789abcdef')
answer(200,MISSIONS)
assert(o.state()=='open' and o.tier()==2 and o.top()==2 and select(2,o.state())==2)
assert(o.done_at(1,1)==true and o.done_at(14,1)==false and o.done_at(1,2)==false and o.ever_done(13)==true)
assert(o.open(15)==true and o.framing()==false and #logs==0)
-- A server with 13 missions: nothing reads done, the log says why once.
do
    local old={} for k,v in pairs(MISSIONS) do old[k]=v end
    old.marks={'1111000000000',('0'):rep(13)}
    local x=Online.new({api=function() return api end,missions=function() end,tell=function() end,
        log=function(m) logs[#logs+1]=m end,clock=function() return g.clock end})
    x.tick(); answer(200,old); assert(x.done_at(1,1)==false and #logs==1 and logs[1]:find('has 13 missions',1,true))
    g.clock=Online.REFRESH+1; x.tick(); answer(200,old); assert(#logs==1,'once')
    g.clock,calls[#calls],logs=0,nil,{}
    calls[#calls]=nil
end
-- A start: asked, refused with the server's words.
local got={}
assert(o.start(1,3,function(run,w) got={run,w} end)==true)
assert(calls[2].path=='/v1/me/missions/start' and calls[2].body.mission==1 and calls[2].body.tier==3)
assert(select(2,o.start(1,1,function() end))=='wait','one call at a time')
answer(409,{error='tier'})
assert(got[1]==nil and got[2]=='tier' and told[#told]=='The SBO server refused it: this tier is not open for you.')
-- A start taken: the run is open.
assert(o.start(1,2,function(run) got={run} end)==true)
answer(201,{run='00000000000000aa',mission=1,tier=2,started_at=1})
assert(got[1]=='00000000000000aa')
-- A done read with no not done before it posts nothing.
g.reads='2'..('0'):rep(14)
g.clock=10 o.tick()
local n=#calls
assert(calls[n].verb=='GET','the state is read again after the start')
local ran={} for k,v in pairs(MISSIONS) do ran[k]=v end
ran.run={run='00000000000000aa',mission=1,tier=2,started_at=1}
answer(200,ran)
g.clock=20 o.tick()
assert(#calls==n,'done read only, never not done: nothing')
-- Not done, then done: done posted; too_soon keeps it, sent again after POST s.
g.reads='1'..('0'):rep(14)
g.clock=30 o.tick()
g.reads='2'..('0'):rep(14)
g.clock=40 o.tick()
assert(calls[#calls].path=='/v1/me/missions/done' and calls[#calls].body.run=='00000000000000aa')
answer(409,{error='too_soon'})
n=#calls
g.clock=50 o.tick()
assert(#calls==n or calls[#calls].verb=='GET','not posted again before POST s')
if calls[#calls].verb=='GET' and not calls[#calls].answered then answer(200,ran) end
g.clock=40+Online.POST o.tick()
assert(calls[#calls].path=='/v1/me/missions/done')
local after={} for k,v in pairs(MISSIONS) do after[k]=v end
after.marks={'111111111111100','100000000000000',Z,Z,Z,Z}
after.verdict,after.mission,after.tier,after.run_tier,after.xp,after.first='ok',1,2,2,800,true
answer(200,after)
assert(o.done_at(1,2)==true and told[#told]=='Mission 1 done at Dusk: 800 class XP.',told[#told])
n=#calls
g.clock=200 o.tick()
assert(calls[#calls].verb=='GET' or #calls==n,'no second done')
if not calls[#calls].answered then answer(200,after) end
-- framing: once.
o.mark_framing()
assert(o.framing()==true and calls[#calls].path=='/v1/me/missions/framing')
answer(200,after)
-- Sent again only on no answer, 429, 5xx and too_soon; any other refusal stops the done posts of that run.
for _,c in ipairs({{0,nil,true},{429,{error='rate_limited'},true},{500,nil,true},{503,{error='x'},true},
    {409,{error='too_soon'},true},{400,{error='bad_request'},false},{403,{error='banned'},false},
    {409,{error='no_run'},false},{404,{error='character_unknown'},false},{409,{error='character_deleted'},false},
    {200,nil,false},{600,nil,false}}) do
    assert(Online.again(c[1],c[2])==c[3],c[1]..' '..tostring(c[2] and c[2].error))
end
for _,refusal in ipairs({{400,'bad_request'},{403,'banned'},{409,'no_run'}}) do
    calls,told={},{}
    local r=Online.new({api=function() return api end,missions=function() return g.reads end,
        tell=function(f) told[#told+1]=f(W) end,log=function(m) logs[#logs+1]=m end,clock=function() return g.clock end})
    g.clock,g.reads=1000,'0'..('0'):rep(14)
    r.tick() answer(200,ran)
    g.reads='1'..('0'):rep(14) g.clock=1010 r.tick()
    g.reads='2'..('0'):rep(14) g.clock=1020 r.tick()
    assert(calls[#calls].path=='/v1/me/missions/done')
    answer(refusal[1],{error=refusal[2]})
    local s=W.adam.page.server
    assert(#told==1 and told[1]==s.refused:format(s.words[refusal[2]] or refusal[2]),told[1])
    for t=1030,1020+3*Online.POST,10 do
        g.clock=t r.tick()
        local c=calls[#calls]
        assert(c.path~='/v1/me/missions/done' or c.answered,refusal[2]..': posted again at '..t)
        if not c.answered then answer(200,ran) end
    end
end
-- The done notice and log name run_tier, the tier the server marked, not her tier after the clear nor the run as read.
calls,told,logs={},{},{}
local e=Online.new({api=function() return api end,missions=function() return g.reads end,
    tell=function(f) told[#told+1]=f(W) end,log=function(m) logs[#logs+1]=m end,clock=function() return g.clock end})
g.clock,g.reads=2000,'0'..('0'):rep(14)
e.tick() answer(200,ran) -- The run as read: tier 2.
g.reads='1'..('0'):rep(14) g.clock=2010 e.tick()
g.reads='2'..('0'):rep(14) g.clock=2020 e.tick()
assert(calls[#calls].path=='/v1/me/missions/done')
local ended={} for k,v in pairs(after) do ended[k]=v end
ended.tier,ended.run_tier,ended.xp=2,1,400
answer(200,ended)
assert(#told==1 and told[1]==W.adam.page.server.done:format(1,W.difficulty[1],400),told[1])
assert(logs[#logs]:find('done at tier 1 (ok), 400 class XP',1,true),logs[#logs])
-- A run_tier out of 1 to 6 or none: the run as read.
for _,bad in ipairs({9,0,'x',false}) do
    told={}
    g.clock=g.clock+1000 g.reads='0'..('0'):rep(14) e.tick()
    if not calls[#calls].answered then answer(200,ran) end
    g.reads='1'..('0'):rep(14) g.clock=g.clock+10 e.tick()
    g.reads='2'..('0'):rep(14) g.clock=g.clock+10 e.tick()
    assert(calls[#calls].path=='/v1/me/missions/done' and not calls[#calls].answered)
    ended.run_tier=bad or nil
    answer(200,ended)
    assert(told[1]==W.adam.page.server.done:format(1,W.difficulty[2],400),tostring(bad)..': '..tostring(told[1]))
end
-- The server's refusal words of a call made for a character, in every language.
for lang,w in pairs(require('ui.text')) do
    if type(w)=='table' and w.adam then
        for _,k in ipairs({'bad_request','character_unknown','character_deleted','banned'}) do
            assert(type(w.adam.page.server.words[k])=='string',lang..' '..k)
        end
    end
end
-- Mid-mission play. A host: her run's mission save armed from the server's step, each new step posted once, each
-- member of her Coop session invited once while the mission's start plays, her done naming them (with).
local HOST,GUEST,RUN,HRUN='76561198000000001','76561198000000002','00000000000000bb','00000000000000cc'
local mid={saved=nil,session=nil,keeps={},offs=0,loads=0,load=true}
local function opts()
    return {api=function() return api end,missions=function() return g.reads end,
        tell=function(f) told[#told+1]=f(W) end,log=function(m) logs[#logs+1]=m end,clock=function() return g.clock end,
        saved=function() return mid.saved end,
        keep=function(c,run,step,i) mid.keeps[#mid.keeps+1]=c..' '..run..' '..step..' '..i return true end,
        keep_off=function() mid.offs=mid.offs+1 return true end,
        load=function(i,on,run) mid.loads,mid.loaded,mid.later,mid.of=mid.loads+1,i,on,run return mid.load,'said' end,
        session=function() return mid.session end}
end
local function with(t)
    local v={} for k,x in pairs(MISSIONS) do v[k]=x end
    for k,x in pairs(t) do v[k]=x end
    return v
end
local function pending() local c=calls[#calls] return c and not c.answered and c or nil end
calls,told,logs={},{},{}
local h=Online.new(opts())
g.clock,g.reads=5000,'0'..('0'):rep(14)
h.tick() answer(200,with({run={run=RUN,mission=1,tier=2,started_at=1,step=2}}))
g.clock=5010 h.tick()
assert(mid.keeps[1]=='0123456789abcdef '..RUN..' 2 1' and #mid.keeps==1,tostring(mid.keeps[1]))
assert(h.run().run==RUN and h.run().step==2)
assert(h.resumable()==nil,'the native part has not looked for this run\'s copy yet')
mid.saved={run=nil,step=0,resumable=false,playing=false}
assert(h.resumable()==nil,'nor when the line names no run')
mid.saved={run=RUN,step=2,resumable=false,playing=false}
assert(h.resumable()==false,'looked for: no copy of it on this PC')
mid.saved={run=RUN,step=2,resumable=true,playing=false}
assert(h.resumable(),'the copy of this run at the server step resumes')
mid.saved={run=RUN,step=3,resumable=true,playing=true}
g.clock=5020 h.tick()
local c=pending()
assert(c and c.path=='/v1/me/missions/step' and c.body.step==3 and c.body.run==RUN)
answer(200,{run=RUN,step=3})
assert(h.run().step==3)
-- Her Coop session: one member past the handshake, invited once.
mid.session={host=true,members={GUEST}}
g.clock=5030 h.tick()
c=pending()
assert(c and c.path=='/v1/me/missions/invite' and c.body.steamid==GUEST and c.body.run==RUN)
answer(200,{run=RUN,members={{steamid=GUEST,joined=false}}})
g.clock=5040 h.tick()
assert(not pending() or pending().verb=='GET','invited once')
if pending() then answer(200,with({run={run=RUN,mission=1,tier=2,started_at=1,step=3}})) end
assert(#mid.keeps==1,'armed once per run')
-- Not while the mission's start does not play.
local h2=Online.new(opts())
calls={}
mid.saved={run=nil,step=0,resumable=false,playing=false}
h2.tick() answer(200,with({run={run=HRUN,mission=2,tier=1,started_at=1,step=0}}))
g.clock=5045 h2.tick()
assert(not pending(),'no invite off the mission')
mid.saved={run=RUN,step=3,resumable=true,playing=true}
calls={}
-- The done names the session's members.
g.reads='1'..('0'):rep(14) g.clock=5050 h.tick()
if pending() then answer(200,with({run={run=RUN,mission=1,tier=2,started_at=1,step=3}})) end
g.reads='2'..('0'):rep(14) g.clock=5060 h.tick()
c=pending()
assert(c and c.path=='/v1/me/missions/done' and c.body.with[1]==GUEST and #c.body.with==1)
answer(200,with({verdict='ok',mission=1,run_tier=2,xp=800,first=true,members={{steamid=GUEST,first=true,xp=800}}}))
assert(logs[#logs]:find('1 members credited',1,true),logs[#logs])
-- No run any more: the mission save off.
g.clock=5070+Online.REFRESH h.tick()
if pending() then answer(200,with({})) end
g.clock=5080+Online.REFRESH h.tick()
assert(mid.offs==1,'the mission save off once the run closed')
-- A step the server refused waits POST s.
calls={}
local st=Online.new(opts())
mid.saved={run=RUN,step=9,resumable=true,playing=false}
g.clock=6000 st.tick() answer(200,with({run={run=RUN,mission=1,tier=2,started_at=1,step=2}}))
g.clock=6010 st.tick()
assert(pending().path=='/v1/me/missions/step') answer(503,nil)
g.clock=6020 st.tick()
if pending() and pending().verb=='GET' then answer(200,with({run={run=RUN,mission=1,tier=2,started_at=1,step=2}})) end
g.clock=6030 st.tick()
assert(not pending() or pending().path~='/v1/me/missions/step','no step before POST s')
if pending() then answer(200,with({run={run=RUN,mission=1,tier=2,started_at=1,step=2}})) end
g.clock=6010+Online.POST st.tick()
assert(pending() and pending().path=='/v1/me/missions/step')
answer(200,{run=RUN,step=9})
-- Give up: the run closes with a notice.
calls,told={},{}
assert(st.giveup(function(ok) mid.gave=ok end)==true and pending().path=='/v1/me/missions/giveup')
assert(pending().body.run==RUN)
answer(200,with({}))
assert(mid.gave==true and st.run()==nil and told[#told]==W.adam.page.mid.given_up:format(1),told[#told])
assert(select(2,st.giveup())=='no_run')
-- A member: the host's invite shown once, her join loads the host's mission, not her own run's. Her own run's done
-- waits. The host's done credits her.
calls,told,logs={},{},{}
mid.keeps,mid.offs,mid.loads={},0,0
mid.session={host=false,id=HOST}
mid.saved={run=RUN,step=0,resumable=false,playing=false}
local m=Online.new(opts())
local inv={run=HRUN,mission=11,tier=2,host=HOST}
g.clock,g.reads=7000,'0'..('0'):rep(14)
m.tick() answer(200,with({run={run=RUN,mission=1,tier=2,started_at=1,step=0},invite=inv}))
g.clock=7010 m.tick()
assert(m.invite().run==HRUN and told[#told]==W.adam.page.mid.invited:format(11,W.difficulty[2]),told[#told])
local n_told=#told
g.clock=7020 m.tick()
assert(#told==n_told,'the invite said once')
if pending() then answer(200,with({run={run=RUN,mission=1,tier=2,started_at=1,step=0},invite=inv})) end
-- Another host's invite is not hers to take here.
mid.session={host=false,id=GUEST}
assert(m.invite()==nil and select(2,m.join())=='no_invite')
mid.session={host=false,id=HOST}
assert(m.join(function(ok) mid.joined=ok end)==true)
c=pending()
assert(c.path=='/v1/me/missions/join' and c.body.run==HRUN)
local jn={run=HRUN,mission=11,tier=2,host=HOST,open=true,credited=false,xp=0}
answer(200,with({run={run=RUN,mission=1,tier=2,started_at=1,step=0},joined=jn}))
assert(mid.joined and mid.offs==1 and mid.loads==1 and mid.loaded==11 and mid.of==HRUN and m.member().run==HRUN and m.run()==nil and m.invite()==nil)
assert(#told==n_told,'the start is asked once the server gave her state: nothing is said before')
mid.later(true,'asked')
assert(#told==n_told+1 and told[#told]==W.adam.page.mid.joined:format(11,W.difficulty[2]),told[#told])
mid.later(false,'no state')
assert(told[#told]==W.adam.page.mid.no_load:format(11,W.difficulty[2]),told[#told])
-- Her own run's mission 1 read not done then done in the host's game: no done of hers.
g.reads='1'..('0'):rep(14) g.clock=7030 m.tick()
g.reads='2'..('0'):rep(14) g.clock=7040 m.tick()
assert(not pending() or pending().path~='/v1/me/missions/done','no done of hers while joined')
-- The host's done credited her: read every POST s.
if pending() then answer(200,with({run={run=RUN,mission=1,tier=2,started_at=1,step=0},joined=jn})) end
g.clock=7040+Online.POST m.tick()
c=pending()
assert(c and c.verb=='GET','a member reads every POST s')
local cr={} for k,v in pairs(jn) do cr[k]=v end
cr.open,cr.credited,cr.xp=false,true,800
answer(200,with({run={run=RUN,mission=1,tier=2,started_at=1,step=0},joined=cr}))
g.clock=7050+Online.POST m.tick()
assert(m.member()==nil and told[#told]==W.adam.page.mid.credited:format(11,W.difficulty[2],800),told[#told])
assert(m.run().run==RUN,'her own run is hers again')
-- The host's run closed without her credit; a restart in the host's session takes the join up again; leaving ends it.
calls,told={},{}
local r=Online.new(opts())
g.clock=8000 r.tick() answer(200,with({joined=jn}))
g.clock=8010 r.tick()
assert(r.member() and r.member().run==HRUN,'a joined run still open is hers again after a restart')
mid.session=nil
g.clock=8020 r.tick()
assert(r.member()==nil and told[#told]==W.adam.page.mid.left:format(11),told[#told])
mid.session={host=false,id=HOST}
if pending() then answer(200,with({joined=jn})) end
local closed={} for k,v in pairs(jn) do closed[k]=v end
closed.open=false
calls={}
local e2=Online.new(opts())
g.clock=9000 e2.tick() answer(200,with({joined=jn}))
g.clock=9010 e2.tick()
assert(e2.member())
g.clock=9010+Online.POST e2.tick()
answer(200,with({joined=closed}))
g.clock=9020+Online.POST e2.tick()
assert(e2.member()==nil and told[#told]==W.adam.page.mid.ended:format(11),told[#told])
-- Malformed invite and joined parts read as none.
assert(Online.invite({run='x',mission=1,tier=2,host=HOST})==nil)
assert(Online.invite({run=HRUN,mission=1,tier=2,host='0'})==nil)
assert(Online.joined(nil)==nil and Online.joined(jn).open==true and Online.joined(cr).xp==800)
mid.session,mid.saved=nil,nil
-- The mission save holds the end of its mission: SB saved after it and the game closed before the server had the done.
-- Resume plays it, so the place reads done at once.
do
    local mine={run=RUN,mission=2,tier=2,started_at=1,step=4}
    local OVER,CLEAR='02'..('0'):rep(13),('0'):rep(15)
    local x
    local function go(t) g.clock=t x.tick() end
    local function dones() local n=0 for _,c in ipairs(calls) do if c.path=='/v1/me/missions/done' then n=n+1 end end return n end
    local function open(t,reads,saved,joined)
        calls,told,logs={},{},{}
        g.reads,mid.saved=reads,saved
        local way=opts()
        way.keep=function(_,_,step) return step~=nil end -- A start's answer names no step.
        x=Online.new(way)
        go(t) answer(200,with({run=mine,joined=joined}))
    end
    local function run_on(from,to) -- The record read each time with the run still open.
        for t=from,to,2 do
            go(t)
            local c=pending()
            if c and c.path~='/v1/me/missions/done' then answer(200,with({run=mine})) end
        end
    end
    local PLAYS={run=RUN,step=4,resumable=true,playing=true}
    open(40000,OVER,PLAYS)
    go(40002)
    assert(dones()==1 and pending().body.run==RUN,'the end in the mission save is posted')
    answer(409,{error='too_soon'})
    run_on(40004,40030) assert(dones()==1)
    go(40002+Online.POST) assert(dones()==2 and pending(),'sent again as any done')
    answer(200,with({verdict='ok',mission=2,run_tier=2,xp=800}))
    run_on(40040,40200) assert(dones()==2,'posted once')
    -- Refused for good: no second post while she stays there. Resumed again from SBO Xion it goes again.
    open(41000,OVER,PLAYS)
    go(41002) answer(400,{error='bad_request'})
    run_on(41004,41200) assert(dones()==1 and #told==1)
    g.reads=CLEAR run_on(41202,41206)
    g.reads=OVER go(41208) assert(dones()==2)
    -- The mission save of the run does not play, is another run's or there is none: nothing.
    for _,saved in ipairs({{run=RUN,step=4,resumable=true,playing=false},{run=HRUN,step=4,resumable=true,playing=true},
        false}) do
        open(42000,OVER,saved or nil)
        run_on(42002,42100) assert(dones()==0)
    end
    -- The same mission started again while the ended one is still in play: its place still reads done. The new run ends
    -- only after the start was read once.
    open(43000,OVER,nil)
    assert(x.start(2,2,function() end)==true) answer(201,{run=HRUN,mission=2,tier=2})
    mine={run=HRUN,mission=2,tier=2,started_at=1,step=0}
    run_on(43002,43004)
    mid.saved={run=HRUN,step=0,resumable=false,playing=true}
    run_on(43006,43020) assert(dones()==0,'the end of the run before is not the end of this one')
    g.reads='01'..('0'):rep(13) run_on(43022,43026)
    g.reads=OVER go(43028) assert(dones()==1 and pending().body.run==HRUN)
    -- She left the host's session in his mission, the one of her own run too: his end is not hers.
    mine={run=RUN,mission=2,tier=2,started_at=1,step=4}
    mid.session={host=false,id=HOST}
    open(44000,'01'..('0'):rep(13),PLAYS,{run=HRUN,mission=2,tier=2,host=HOST,open=true,credited=false,xp=0})
    go(44002) assert(x.member())
    g.reads=OVER go(44004)
    mid.session=nil run_on(44006,44100)
    assert(x.member()==nil and dones()==0)
end
mid.session,mid.saved=nil,nil
-- The way home.
do
    local way={plays=1,asks=0,quiet=true,sent={},heard={}}
    local function hopts()
        local t=opts()
        t.home=function() return {plays=function() return way.plays end,go=function(still,on)
            if way.refuse then return false,'another call runs' end
            way.asks,way.still,way.on=way.asks+1,still,on
            return true
        end} end
        -- A start's answer names no step: story.replay refuses that ask until the record is read.
        t.keep=function(_,run,step) if step then mid.keeps[#mid.keeps+1]=run end return step~=nil end
        t.quiet=function() if way.quiet then return true end return false,'a scene plays' end
        t.shows=function() return way.shows end
        t.held=function() return way.held end
        t.send=function(run) way.sent[#way.sent+1]=run end
        t.heard=function() local l=way.heard way.heard={} return l end
        return t
    end
    local HOME=W.adam.page.mid.home
    local function homes(i) -- How often she was told.
        local n=0
        for _,l in ipairs(told) do if l==HOME:format(i) then n=n+1 end end
        return n
    end
    local MARKED={'111111111111100','010000000000000',Z,Z,Z,Z} -- Mission 2 done at tier 2.
    local own={run=RUN,mission=2,tier=2,started_at=1,step=0}
    local x
    local function go(t) g.clock=t x.tick() end
    -- Her run of mission 2, open and over in the game: the done is posted and not answered yet.
    local function over(t,rec)
        calls,told,logs={},{},{}
        way.asks,way.on,way.sent,way.heard,way.refuse,way.quiet=0,nil,{},{},nil,true
        mid.saved={run=RUN,step=0,resumable=true,playing=true}
        x=Online.new(hopts())
        g.reads='11'..('0'):rep(13) go(t) answer(200,rec or with({run=own}))
        go(t+2)
        if pending() then answer(200,{}) end -- The invite of her member.
        g.reads='12'..('0'):rep(13) go(t+4)
        assert(pending() and pending().path=='/v1/me/missions/done')
    end
    -- Not before the server's answer; then once, after CALM quiet seconds, said once. The host's members are told.
    mid.session={host=true,members={GUEST}}
    over(20000)
    go(20006) go(20020) assert(way.asks==0 and homes(2)==0,'nothing before the server marked the mission')
    answer(409,{error='too_soon'})
    go(20022) go(20040) assert(way.asks==0 and homes(2)==0,'nothing while the server says too_soon')
    if pending() then answer(200,with({run=own})) end
    go(20056) assert(pending().path=='/v1/me/missions/done')
    answer(200,with({verdict='ok',mission=2,run_tier=2,xp=800,marks=MARKED}))
    go(20058) assert(way.asks==0 and homes(2)==1,'told first')
    go(20066) assert(way.asks==0,'not before CALM quiet seconds')
    go(20068) assert(way.asks==1 and way.still()==true)
    go(20070) go(20090) assert(way.asks==1 and homes(2)==1,'asked once while it is under way')
    assert(#way.sent==0,'her members wait for her')
    way.on(true)
    assert(way.sent[1]==RUN and #way.sent==1)
    g.reads=nil go(20092) assert(x.run()==nil and logs[#logs]:find('SB loads her hub',1,true),'still loading')
    g.reads=('0'):rep(15) go(20094) assert(logs[#logs]:find('she is home',1,true),logs[#logs])
    go(20096) go(20200) assert(way.asks==1 and homes(2)==1 and #way.sent==1,'she goes home once')
    -- SB's own save was written over the hub's before SB read it: once more from there, never a third time.
    over(20300)
    answer(200,with({verdict='ok',mission=2,run_tier=2,xp=800,marks=MARKED}))
    go(20306) go(20316) assert(way.asks==1)
    way.on(true) go(20318) go(20320) go(20328) assert(way.asks==1) go(20330) assert(way.asks==2)
    way.on(true) go(20332) go(20334) go(20400) assert(way.asks==2 and homes(2)==1 and #way.sent==1)
    mid.session=nil
    -- The server did not mark it: she stays.
    over(21000)
    answer(200,with({verdict='refused',mission=2,run_tier=2,xp=0}))
    go(21010) go(21030) assert(way.asks==0 and homes(2)==0)
    -- A scene, a load, a fight: it waits, then counts the quiet seconds anew.
    over(22000)
    way.quiet=false
    answer(200,with({verdict='ok',mission=2,run_tier=2,xp=800,marks=MARKED}))
    go(22010) go(22100) assert(way.asks==0 and homes(2)==0)
    way.quiet=true go(22102) way.quiet=false go(22106) way.quiet=true go(22110) go(22118)
    assert(way.asks==0 and homes(2)==1,'the quiet seconds start again after each scene')
    go(22120) assert(way.asks==1)
    -- SB started no reload: again after twice the quiet time. Another call under way: at the next tick.
    way.on(false,'SB started no reload')
    go(22122) go(22140) assert(way.asks==1) go(22142) assert(way.asks==2 and homes(2)==1)
    way.on(false,'SB started no reload') way.refuse=true
    go(22144) go(22184) assert(way.asks==2) way.refuse=nil go(22186) assert(way.asks==3)
    -- Another Play took her out of it meanwhile, or she started another mission: nothing more.
    way.on(false,'x') way.plays=2
    go(22190) go(22400) assert(way.asks==3 and #way.sent==0)
    over(23000)
    answer(200,with({verdict='ok',mission=2,run_tier=2,xp=800,marks=MARKED}))
    assert(x.start(3,2,function() end)==true) answer(201,{run=HRUN,mission=3,tier=2})
    go(23010) go(23100) assert(way.asks==0 and homes(2)==0)
    -- She left the mission by another Play before the answer came.
    over(24000)
    way.plays=3
    answer(200,with({verdict='ok',mission=2,run_tier=2,xp=800,marks=MARKED}))
    go(24010) go(24100) assert(way.asks==0 and homes(2)==0)
    -- The answer of the first done was lost: the server has no open run, its record says the mission is done.
    over(25000)
    answer(409,{error='no_run'})
    go(25006) answer(200,with({marks=MARKED}))
    go(25008) go(25018) assert(way.asks==1 and homes(2)==1)
    over(26000)
    answer(409,{error='no_run'})
    go(26006) answer(200,with({}))
    go(26008) go(26100) assert(way.asks==0 and homes(2)==0,'closed without the mark: she stays')
    -- The win is kept until the server took it: the refused done goes again, whatever the place reads by then, with the
    -- members of the win. She goes home as from any done.
    local OK={verdict='ok',mission=2,run_tier=2,xp=800,marks=MARKED}
    local function next_done(t) -- The next post within 40 s, the record read each time with the run still open.
        for at=t,t+40,2 do
            go(at)
            local p=pending()
            if p and p.path=='/v1/me/missions/done' then return p end
            if p then answer(200,with({run=own})) end
        end
    end
    for i,no in ipairs({{409,'too_soon'},{429,'rate_limited'},{503,'x'},{0}}) do
        local t=26200+200*i
        mid.session={host=true,members={GUEST}}
        over(t) mid.session=nil
        g.reads=i>2 and ('0'):rep(15) or nil
        answer(no[1],no[2] and {error=no[2]})
        local p=next_done(t+6)
        assert(p and p.body.run==RUN and #p.body.with==1 and p.body.with[1]==GUEST,no[2])
        answer(200,with(OK))
        assert(not next_done(t+60) and way.asks==1 and homes(2)==1,'posted once, then she goes home')
    end
    -- Dropped by a refusal for good, a give up, a start and another character.
    local function refused(t) over(t) answer(409,{error='too_soon'}) g.reads=('0'):rep(15) end
    over(27200) answer(409,{error='no_run'}) assert(not next_done(27206) and not next_done(27250))
    refused(27300) assert(x.giveup()==true) answer(200,with({})) assert(not next_done(27306))
    refused(27400) assert(x.start(3,2,function() end)==true) answer(201,{run=HRUN,mission=3,tier=2})
    own={run=HRUN,mission=3,tier=2,started_at=1,step=0} assert(not next_done(27406))
    own={run=RUN,mission=2,tier=2,started_at=1,step=0}
    refused(27500)
    local character=api.character
    api.character=function() return 'fedcba9876543210' end assert(not next_done(27506))
    api.character=character assert(not next_done(27560))
    -- She joined a host's mission before her done was taken: it waits, then goes from SBO Xion. The notice, no second way
    -- home.
    refused(27600)
    local hj={run=HRUN,mission=11,tier=2,host=HOST,open=true,credited=false,xp=0}
    mid.session={host=false,id=HOST}
    for at=27606,27680,2 do
        go(at)
        if pending() and pending().verb=='GET' then break elseif pending() then answer(409,{error='too_soon'}) end
    end
    answer(200,with({run=own,invite={run=HRUN,mission=11,tier=2,host=HOST}}))
    assert(x.join()==true) answer(200,with({run=own,joined=hj}))
    for at=27682,27800,2 do
        go(at)
        if pending() then assert(pending().verb=='GET','not while she plays the host\'s') answer(200,with({run=own,joined=hj})) end
    end
    mid.session=nil
    assert(next_done(27802)) answer(200,with(OK))
    assert(told[#told]==W.adam.page.server.done:format(2,W.difficulty[2],800),told[#told])
    assert(not next_done(27850) and way.asks==0 and homes(2)==0)

    -- A member of the host's run of mission 11, with a run of her own open. She stands in the host's mission.
    local jo={run=HRUN,mission=11,tier=2,host=HOST,open=true,credited=false,xp=0}
    local jc={run=HRUN,mission=11,tier=2,host=HOST,open=false,credited=true,xp=800}
    local function joined(t,playing)
        calls,told,logs={},{},{}
        way.asks,way.on,way.sent,way.heard=0,nil,{},{}
        mid.keeps,mid.saved,mid.session={},{step=0,resumable=false,playing=playing},{host=false,id=HOST}
        g.reads='1'..('0'):rep(14)
        x=Online.new(hopts())
        go(t) answer(200,with({run=own,joined=jo}))
        go(t+2)
        assert(x.member() and not pending())
    end
    local LINE={from=HOST,text=HRUN}
    joined(30000,true)
    go(30030) answer(200,with({run=own,joined=jc}))
    local keeps=#mid.keeps
    go(30032) go(30034) go(30060) assert(way.asks==0 and homes(11)==1,'not before the host')
    if pending() then answer(200,with({run=own,joined=jc})) end
    assert(x.run()==nil and #mid.keeps==keeps,'the mission in play is not her run\'s')
    way.heard={{from=GUEST,text=HRUN},{from=HOST,text=RUN},{from=HOST,text='x y'}}
    go(30062) assert(way.asks==0,'only her host\'s word of this run')
    way.heard={LINE}
    go(30064) assert(way.asks==1 and homes(11)==1)
    way.on(true)
    assert(#way.sent==0,'a member tells nobody')
    g.reads=('0'):rep(15) go(30065+Online.EVERY)
    go(30069) assert(x.run().run==RUN and #mid.keeps==keeps+1,'home: her own run is hers again')
    -- The host's word before her credit: the record is read at once.
    joined(31000,true)
    way.heard={LINE}
    go(31004) assert(pending() and pending().verb=='GET','read before POST s')
    answer(200,with({joined=jc}))
    go(31006) go(31016) assert(way.asks==1)
    -- The host's session over: she waits for nobody.
    joined(32000,true)
    go(32030) answer(200,with({joined=jc}))
    go(32032) go(32044) assert(way.asks==0)
    mid.session=nil
    go(32046) assert(way.asks==1)
    -- No credit, or she never was in the mission: she stays where she is.
    joined(33000,true)
    go(33030) jo.open=false answer(200,with({joined=jo})) jo.open=true
    way.heard={LINE}
    go(33032) go(33050) assert(way.asks==0 and homes(11)==0)
    joined(34000,false)
    go(34030) answer(200,with({joined=jc}))
    way.heard={LINE}
    go(34032) go(34050) assert(way.asks==0 and homes(11)==0)
    assert(x.result()==nil and told[#told]==W.adam.page.mid.credited:format(11,W.difficulty[2],800))

    -- After an ending SB's last picture stays: she goes at the first quiet pass. A try that did not start: again after
    -- 10, 30 and 70 s.
    way.held=nil
    over(35000) way.quiet=false
    answer(200,with(OK))
    go(35006) go(35300) assert(way.asks==0)
    way.held,way.quiet=true,true
    go(35302) assert(way.asks==1 and homes(2)==1,'at once')
    local at=35302
    for i,s in ipairs({10,30,70}) do
        way.on(false,'x')
        go(at+2) go(at+s) assert(way.asks==i,s) go(at+2+s) assert(way.asks==i+1,s)
        at=at+2+s
    end
    -- An open menu holds her there too.
    over(35600) answer(200,with(OK)) way.quiet=false go(35606) go(35700) assert(way.asks==0) way.quiet=true
    -- The done refused: she goes after LEAVE s, not before. No notice, no result. The host's members are told. Then it
    -- goes from SBO Xion: its notice, no second way home.
    mid.session={host=true,members={GUEST}} way.held=nil
    over(36000) answer(409,{error='too_soon'})
    way.held=true
    local function pass(from,to,reply) -- Each open run read again; a done gets reply.
        for t=from,to,2 do
            go(t)
            local p=pending()
            if p then answer(p.path=='/v1/me/missions/done' and reply or 200,p.verb=='GET' and with({run=own,joined=way.joined}) or {}) end
        end
    end
    pass(36006,36044,503) assert(way.asks==0)
    pass(36046,36046,503) assert(way.asks==1 and homes(2)==0 and x.result()==nil and x.run()==nil)
    way.on(true) assert(way.sent[1]==RUN)
    way.held=nil g.reads=('0'):rep(15)
    pass(36048,36050,503) assert(x.run().run==RUN,'her run stays open')
    assert(next_done(36060)) answer(200,with(OK))
    assert(told[#told]==W.adam.page.server.done:format(2,W.difficulty[2],800) and x.result()==nil)
    pass(36102,36200) assert(way.asks==1 and homes(2)==0)
    -- The done taken while that way home is asked: the notice, no second one.
    over(36300) answer(503) way.held=true pass(36306,36346,503) assert(way.asks==1)
    assert(next_done(36348)) answer(200,with(OK)) way.on(true) way.held=nil g.reads=('0'):rep(15)
    assert(told[#told]==W.adam.page.server.done:format(2,W.difficulty[2],800))
    pass(36392,36500) assert(way.asks==1 and homes(2)==0)
    -- She resumed the run before its done was taken: she goes home from it as from any done.
    over(36600) answer(503) way.held=true pass(36606,36646,503) way.on(true) way.held=nil g.reads=('0'):rep(15)
    pass(36648,36650,503) g.reads='01'..('0'):rep(13)
    assert(next_done(36652)) answer(200,with(OK)) go(36700) go(36712) assert(way.asks==2 and homes(2)==1)
    -- She won, went to the title and pressed Play: the done taken in SBO Xion brings the notice, no second way home. The
    -- same when its first answer was lost.
    for i,v in ipairs({OK,{verdict='dup',mission=2,run_tier=2,xp=0,marks=MARKED}}) do
        local t=36720+30*i
        over(t) answer(503) way.plays,g.reads=2,('0'):rep(15)
        assert(next_done(t+6)) answer(200,with(v))
        assert(told[#told]==W.adam.page.server.done:format(2,W.difficulty[2],800)==(i==1))
        g.clock=t+70 x.tick() g.clock=t+90 x.tick()
        assert(way.asks==0 and homes(2)==0 and x.result()==nil,v.verdict)
        way.plays=1 if pending() then answer(200,with({})) end
    end
    -- Another ending than the run's, and no run at all.
    over(36800) answer(400,{error='bad_request'}) g.reads='11'..('0'):rep(13) way.held=true
    pass(36806,36844) assert(way.asks==0) pass(36846,36846) assert(way.asks==1) way.on(true)
    mid.session=nil
    calls,logs,way.asks={},{},0
    x=Online.new(hopts()) g.reads=('0'):rep(15)
    go(37000) answer(200,with({}))
    go(37038) assert(way.asks==0) go(37040) assert(way.asks==1) way.on(true) way.held=nil
    go(37042) assert(logs[#logs]:find('she is home',1,true))
    go(37044) go(37090) assert(way.asks==1)
    -- A credited member waits LEAVE s for her host.
    way.joined=jc
    joined(38000,true) go(38030) answer(200,with({run=own,joined=jc}))
    way.held=true
    pass(38032,38070) assert(way.asks==0 and homes(11)==1) pass(38072,38072) assert(way.asks==1) way.on(true)
    -- One not credited yet goes home. Her credit later is a notice.
    way.held,way.joined=nil,jo
    joined(39000,true) way.held=true
    pass(39004,39042) assert(way.asks==0) pass(39044,39044) assert(way.asks==1 and homes(11)==0)
    pass(39046,39048) way.on(true) way.held,g.reads=nil,('0'):rep(15) pass(39050,39052)
    way.joined=jc pass(39054,39200)
    assert(x.member()==nil and way.asks==1 and x.result()==nil and homes(11)==0)
    assert(told[#told]==W.adam.page.mid.credited:format(11,W.difficulty[2],800),told[#told])
    -- One not credited yet starts a mission of her own from SBO Xion while the host's run is open: her win counts, she is
    -- brought home and the credit that comes then is a notice.
    local GRUN='00000000000000ee'
    way.joined=jo
    joined(40000,true) way.held=true pass(40004,40044) assert(way.asks==1) way.on(true)
    way.held,g.reads=nil,('0'):rep(15) pass(40046,40050) assert(x.member() and not x.run())
    assert(x.start(2,2,function() end)==true) answer(201,{run=GRUN,mission=2,tier=2})
    own={run=GRUN,mission=2,tier=2,started_at=1,step=0}
    pass(40052,40054) assert(x.member()==nil and x.run().run==GRUN)
    pass(40056,40056) assert(mid.keeps[#mid.keeps]==GRUN,'its mission save is armed')
    mid.saved={run=GRUN,step=0,resumable=true,playing=true}
    g.reads='11'..('0'):rep(13) pass(40058,40060)
    g.reads='12'..('0'):rep(13)
    local p=next_done(40062) assert(p and p.body.run==GRUN,'her win is posted') answer(200,with(OK))
    way.joined=jc pass(40100,40140) assert(way.asks==2 and homes(2)==1 and homes(11)==0)
    assert(told[#told]==W.adam.page.mid.credited:format(11,W.difficulty[2],800),told[#told])
    own={run=RUN,mission=2,tier=2,started_at=1,step=0}
    way.joined=nil

    -- The result of the mission, for the results page.
    local DONE=W.adam.page.server.done
    local function count(l) local n=0 for _,s in ipairs(told) do if s==l then n=n+1 end end return n end
    local function list(t) return table.concat(t,',') end
    local function record(t) -- A record with missions 1 and 2 open and mission 1 done, tier 2.
        local v=with({open={1,2},marks={'100000000000000',Z,Z,Z,Z,Z}})
        for k,y in pairs(t) do v[k]=y end
        return v
    end
    local function open(t,shows) over(t,record({run=own})) way.shows=shows end
    local function ends(t,v,status) -- Her run of mission 2 over, its done answered with v. The page can show.
        open(t,true)
        assert(x.result()==nil,'nothing before the answer')
        answer(status or 200,v)
        return x.result()
    end
    local function arrive(t) -- The way home to its end.
        go(t) go(t+2) go(t+14) assert(way.on,'asked')
        way.on(true)
        assert(x.result().home==false,'SB still loads')
        g.reads=('0'):rep(15) go(t+18)
    end
    local M2={'100000000000000','010000000000000',Z,Z,Z,Z}
    -- A first clear that opens a mission. The members credited. No notice of the done: the page says it.
    mid.session={host=true,members={GUEST}}
    way.plays=1
    local r=ends(50000,record({verdict='ok',mission=2,run_tier=2,xp=800,first=true,open={1,2,3},marks=M2,
        members={{steamid=GUEST,first=false,xp=0},{steamid=1},'x'}}))
    assert(r.run==RUN and r.mission==2 and r.tier==2 and r.verdict=='ok' and r.first==true and r.xp==800)
    assert(list(r.opened)=='3' and r.raised==nil and r.host==nil and r.character=='0123456789abcdef')
    assert(#r.members==1 and r.members[1].steamid==GUEST and r.members[1].first==false and r.members[1].xp==0)
    assert(r.home==false and r.told==nil and count(DONE:format(2,W.difficulty[2],800))==0)
    arrive(50200)
    assert(x.result().home==true and homes(2)==1,'she is told that she goes back')
    go(50400) if pending() then answer(200,record({marks=M2,open={1,2,3}})) end
    assert(list(x.result().opened)=='3','a later read changes nothing')
    x.result_seen(HRUN) assert(x.result(),'another run')
    x.result_seen(RUN) assert(x.result()==nil,'given once')
    mid.session=nil
    -- A first clear with 0 XP (the server's day limit), which raises the tier and opens three missions.
    r=ends(51000,record({verdict='ok',mission=2,run_tier=1,tier=3,xp=0,first=true,open={1,2,13,14,15},
        marks={'110000000000000',Z,Z,Z,Z,Z}}))
    assert(r.first==true and r.xp==0 and r.tier==1 and r.raised==3 and list(r.opened)=='13,14,15')
    -- A repeat.
    r=ends(52000,record({verdict='ok',mission=2,run_tier=2,xp=0,first=false,marks=M2}))
    assert(r.verdict=='ok' and r.first==false and r.xp==0 and #r.opened==0 and r.raised==nil and #r.members==0)
    -- An answer sent again (dup), and a done that found no open run: the end counted, its XP is not known.
    r=ends(53000,record({verdict='dup',mission=2,run_tier=2,xp=0,first=false,marks=M2,open={1,2,3}}))
    assert(r.verdict=='dup' and r.first==nil and r.xp==nil and list(r.opened)=='3')
    assert(ends(54000,{error='no_run'},409)==nil)
    go(54006) answer(200,record({marks=M2,open={1,2,3}}))
    r=x.result()
    assert(r.verdict=='dup' and r.run==RUN and r.tier==2 and r.first==nil and r.xp==nil and list(r.opened)=='3')
    arrive(54302) assert(x.result().home==true)
    -- The done counted and no answer came. The record is due before the done goes again: it has no open run any more.
    local function late(t,status,v) -- As ends(), the answer 60 s after the post.
        open(t,true)
        g.clock=t+64 answer(status,v)
        return x.result()
    end
    for i,lost in ipairs({{0},{502},{429,{error='rate_limited'}}}) do
        local t=64000+1000*i
        assert(late(t,lost[1],lost[2])==nil)
        go(t+66) assert(pending().verb=='GET','the record comes first')
        answer(200,record({marks=M2,open={1,2,3}}))
        r=x.result()
        assert(r and r.run==RUN and r.verdict=='dup' and r.first==nil and r.xp==nil and list(r.opened)=='3',lost[1])
        arrive(t+100) assert(x.result().home==true and homes(2)==1)
    end
    -- The run is open still: the done never reached the server and goes again. Its answer counts as any.
    assert(late(68000,0)==nil)
    go(68066) answer(200,record({run=own})) assert(x.result()==nil)
    go(68094) assert(pending().path=='/v1/me/missions/done')
    answer(200,record({verdict='ok',mission=2,run_tier=2,xp=800,first=true,marks=M2})) assert(x.result().xp==800)
    -- too_soon is an answer: the run did not count, so a closed run with a mark is no end of it.
    assert(late(69000,409,{error='too_soon'})==nil)
    go(69066) answer(200,record({marks=M2})) go(69068) assert(x.result()==nil)
    -- Given up, or another Start, before the record is read: that done is not waited for any more.
    assert(late(70000,0)==nil and x.giveup()==true) answer(200,record({}))
    go(70130) answer(200,record({marks=M2})) go(70132) assert(x.result()==nil and homes(2)==0)
    assert(late(71000,0)==nil and x.start(1,2,function() end)==true) answer(201,{run=HRUN,mission=1,tier=2})
    go(71066) answer(200,record({marks=M2})) go(71068) assert(x.result()==nil and homes(2)==0)
    -- A repeat: the mark was there before. The run closed after a lost answer: it counted. No open run after no_run, or
    -- another run in its place: it was replaced and did not count. She goes home without a page.
    local function repeats(t,status,v,rec)
        over(t,record({run=own,marks=M2,open={1,2,3}})) way.shows=true
        g.clock=t+64 answer(status,v)
        go(t+66) answer(200,record(rec)) go(t+68)
        assert(homes(2)==1,'she goes home')
        return x.result()
    end
    r=repeats(72000,0,nil,{marks=M2,open={1,2,3}}) assert(r and r.verdict=='dup' and #r.opened==0)
    assert(repeats(73000,404,{error='no_run'},{marks=M2,open={1,2,3}})==nil)
    assert(repeats(74000,0,nil,{marks=M2,open={1,2,3},run={run=HRUN,mission=1,tier=2,started_at=1,step=0}})==nil)
    -- Its run open still beside the old mark: she stays, the done goes again.
    over(75000,record({run=own,marks=M2})) g.clock=75064 answer(0)
    go(75066) answer(200,record({run=own,marks=M2})) go(75068) assert(homes(2)==0 and x.result()==nil)
    go(75094) assert(pending().path=='/v1/me/missions/done')
    -- A done the server did not mark: no result, the notice of an ok stays.
    assert(ends(55000,record({verdict='ok',mission=2,run_tier=2,xp=0}))==nil)
    assert(count(DONE:format(2,W.difficulty[2],0))==1,'she does not go home')
    -- The kit cannot show the page: the notice. The result is kept all the same.
    open(56000,false)
    answer(200,record({verdict='ok',mission=2,run_tier=2,xp=800,first=true,marks=M2}))
    assert(count(DONE:format(2,W.difficulty[2],800))==1 and x.result().xp==800 and x.result().told==true)
    way.shows=true
    -- Another Play: before she is home and after it. The Play itself took her out of the mission: the notice, no result.
    way.plays=2 assert(x.result()==nil)
    way.plays=1 assert(x.result()==nil,'dropped for good')
    ends(57000,record({verdict='ok',mission=2,run_tier=2,xp=800,first=true,marks=M2}))
    arrive(57200) assert(x.result().home) way.plays=2 assert(x.result()==nil)
    -- No page can show it any more: the notice of its done, once, not before a quiet pass (the load is over).
    local WON=DONE:format(2,W.difficulty[2],800)
    local function ticks(from)
        for t=from,from+20,2 do go(t) if pending() then answer(200,record({marks=M2})) end end
    end
    way.quiet=false ticks(57300) assert(count(WON)==0)
    way.quiet=true ticks(57400) assert(count(WON)==1,'the result of the page is said')
    -- A Start: quiet still holds for the seconds before its load. The notice comes after the load, not into it.
    ends(57440,record({verdict='ok',mission=2,run_tier=2,xp=800,first=true,marks=M2}))
    assert(x.start(1,2,function() end)==true) answer(201,{run=HRUN,mission=1,tier=2})
    for t=57442,57446,2 do go(t) if pending() then answer(200,record({marks=M2})) end end
    assert(count(WON)==0,'not said before the load')
    way.quiet=false go(57448) if pending() then answer(200,record({marks=M2})) end
    way.quiet=true ticks(57460) assert(count(WON)==1)
    way.plays=1 -- The same with no page that asks for it. An answer sent again has no XP to say.
    ends(57500,record({verdict='ok',mission=2,run_tier=2,xp=800,first=true,marks=M2}))
    way.plays=2 ticks(57600) assert(count(WON)==1 and x.result()==nil)
    ends(57700,record({verdict='dup',mission=2,run_tier=2,xp=0,marks=M2}))
    way.plays=1 ticks(57800) assert(x.result()==nil and count(DONE:format(2,W.difficulty[2],0))==0)
    open(58000,true) way.plays=3
    answer(200,record({verdict='ok',mission=2,run_tier=2,xp=800,first=true,marks=M2}))
    assert(x.result()==nil and count(DONE:format(2,W.difficulty[2],800))==1)
    -- Another character.
    assert(ends(59000,record({verdict='ok',mission=2,run_tier=2,xp=800,first=true,marks=M2})))
    local character=api.character
    api.character=function() return 'fedcba9876543210' end
    assert(x.result()==nil) api.character=character assert(x.result()==nil)
    ticks(59100) assert(count(WON)==0,'not said to another character')
    -- Another Start, once the server took it.
    assert(ends(60000,record({verdict='ok',mission=2,run_tier=2,xp=800,first=true,marks=M2})))
    arrive(60200)
    if pending() then answer(200,record({marks=M2})) end
    assert(x.start(9,2,function() end)==true) answer(409,{error='locked'}) assert(x.result())
    assert(x.start(1,2,function() end)==true) answer(201,{run=HRUN,mission=1,tier=2}) assert(x.result()==nil)
    ticks(60300) assert(count(WON)==1,'a Start: said')
    -- Said already, or shown on the page: not again.
    open(60400,false)
    answer(200,record({verdict='ok',mission=2,run_tier=2,xp=800,first=true,marks=M2}))
    assert(x.start(1,2,function() end)==true) answer(201,{run=HRUN,mission=1,tier=2})
    ticks(60500) assert(count(WON)==1)
    ends(60600,record({verdict='ok',mission=2,run_tier=2,xp=800,first=true,marks=M2}))
    x.result_seen(RUN)
    assert(x.start(1,2,function() end)==true) answer(201,{run=HRUN,mission=1,tier=2})
    ticks(60700) assert(count(WON)==0)

    -- A member: from the record. Her first clear by her marks before it. No notice of the credit with the page.
    local function member(t,had,xp,open)
        jo.mission,jc.mission,jc.xp=3,3,xp
        joined(t,true)
        go(t+Online.POST) answer(200,record({run=own,joined=jo,marks=had}))
        go(t+2*Online.POST) answer(200,record({joined=jc,open=open,marks={'100000000000000','001000000000000',Z,Z,Z,Z}}))
        go(t+2*Online.POST+2)
        return x.result()
    end
    local CREDIT=W.adam.page.mid.credited
    r=member(61000,{'100000000000000',Z,Z,Z,Z,Z},800,{1,2,3,4})
    assert(r.run==HRUN and r.mission==3 and r.tier==2 and r.verdict=='ok' and r.first==true and r.xp==800)
    assert(r.host==HOST and #r.members==0 and list(r.opened)=='3,4' and r.home==false and r.told==nil and count(CREDIT:format(3,W.difficulty[2],800))==0)
    way.heard={LINE} arrive(61200) assert(x.result().home==true)
    r=member(62000,{'100000000000000','001000000000000',Z,Z,Z,Z},0,{1,2})
    assert(r.first==false and r.xp==0 and #r.opened==0,'cleared before: a repeat')
    way.shows=false
    r=member(63000,{'100000000000000',Z,Z,Z,Z,Z},800,{1,2})
    assert(r.told==true and count(CREDIT:format(3,W.difficulty[2],800))==1)
    -- A join drops the result. The credit is said then.
    way.shows=true
    r=member(63300,{'100000000000000',Z,Z,Z,Z,Z},800,{1,2})
    assert(r.told==nil)
    local iv={run='00000000000000dd',mission=1,tier=2,host=HOST}
    for at=63370,63500,2 do
        go(at)
        if pending() then answer(200,record({joined=jc,invite=iv})) break end
    end
    assert(x.result() and x.join()==true and x.result())
    answer(200,record({joined={run=iv.run,mission=1,tier=2,host=HOST,open=true,credited=false,xp=0}}))
    assert(x.result()==nil and count(CREDIT:format(3,W.difficulty[2],800))==0)
    ticks(63600) assert(count(CREDIT:format(3,W.difficulty[2],800))==1)
end
mid.session,mid.saved=nil,nil
-- An SBO server without the routes.
calls={}
local q=Online.new({api=function() return api end,missions=function() end,tell=function() end,log=function() end,
    clock=function() return 0 end})
q.tick()
answer(404,{error='not_found'})
assert(q.record()=='absent' and q.tier()==nil and q.state()=='nosave')
print('story.escalation online_test ok')
