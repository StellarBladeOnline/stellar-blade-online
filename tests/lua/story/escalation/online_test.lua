-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/escalation/online.lua over a fake entry_api: the Missions answer read and its bad parts dropped; nil before a
-- read; tier, open, done_at, ever_done and top from the marks; a start asked and refused with its words; the run's
-- mission read not done then done posts done once, too_soon sends it again after POST s, a done read with no not done
-- before it posts nothing; done sent again only on no answer, 429, 5xx and too_soon, another refusal stops it with its
-- words; the four character refusal words in every language; framing; an SBO server without the routes leaves
-- everything nil.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Online=require('story.escalation.online')
local Z=('0'):rep(13)
local MISSIONS={character='0123456789abcdef',tier=2,marks={'1111111111100',Z,Z,Z,Z,Z},
    open={1,2,3,4,5,6,7,8,9,10,11,12,13},framing=false,run=nil}
local s=Online.take(MISSIONS)
assert(s.tier==2 and s.marks[1]=='1111111111100' and s.marks[2]==Z and s.open[13] and not s.run)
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
assert(o.done_at(1,1)==true and o.done_at(12,1)==false and o.done_at(1,2)==false and o.ever_done(11)==true)
assert(o.open(13)==true and o.framing()==false)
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
g.reads='2'..('0'):rep(12)
g.clock=10 o.tick()
local n=#calls
assert(calls[n].verb=='GET','the state is read again after the start')
local ran={} for k,v in pairs(MISSIONS) do ran[k]=v end
ran.run={run='00000000000000aa',mission=1,tier=2,started_at=1}
answer(200,ran)
g.clock=20 o.tick()
assert(#calls==n,'done read only, never not done: nothing')
-- Not done, then done: done posted; too_soon keeps it, sent again after POST s.
g.reads='1'..('0'):rep(12)
g.clock=30 o.tick()
g.reads='2'..('0'):rep(12)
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
after.marks={'1111111111100','1000000000000',Z,Z,Z,Z}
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
    g.clock,g.reads=1000,'0'..('0'):rep(12)
    r.tick() answer(200,ran)
    g.reads='1'..('0'):rep(12) g.clock=1010 r.tick()
    g.reads='2'..('0'):rep(12) g.clock=1020 r.tick()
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
g.clock,g.reads=2000,'0'..('0'):rep(12)
e.tick() answer(200,ran) -- The run as read: tier 2.
g.reads='1'..('0'):rep(12) g.clock=2010 e.tick()
g.reads='2'..('0'):rep(12) g.clock=2020 e.tick()
assert(calls[#calls].path=='/v1/me/missions/done')
local ended={} for k,v in pairs(after) do ended[k]=v end
ended.tier,ended.run_tier,ended.xp=2,1,400
answer(200,ended)
assert(#told==1 and told[1]==W.adam.page.server.done:format(1,W.difficulty[1],400),told[1])
assert(logs[#logs]:find('done at tier 1 (ok), 400 class XP',1,true),logs[#logs])
-- A run_tier out of 1 to 6 or none: the run as read.
for _,bad in ipairs({9,0,'x',false}) do
    told={}
    g.clock=g.clock+1000 g.reads='0'..('0'):rep(12) e.tick()
    if not calls[#calls].answered then answer(200,ran) end
    g.reads='1'..('0'):rep(12) g.clock=g.clock+10 e.tick()
    g.reads='2'..('0'):rep(12) g.clock=g.clock+10 e.tick()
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
-- An SBO server without the routes.
calls={}
local q=Online.new({api=function() return api end,missions=function() end,tell=function() end,log=function() end,
    clock=function() return 0 end})
q.tick()
answer(404,{error='not_found'})
assert(q.record()=='absent' and q.tier()==nil and q.state()=='nosave')
print('story.escalation online_test ok')
