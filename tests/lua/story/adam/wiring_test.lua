-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/adam/wiring.lua through main.lua (fixture.lua): the missions page's Start in Online. No class: no_class.
-- Missions 2 to 13: no_instance, nothing asked. Eidos 7 (mission 1): asked of the SBO server through
-- story.escalation's start at the tier shown, its answer said; another call running: wait. The framing line heard is
-- the server's while story.escalation has the record, the local file's while it does not.
-- Once the server started the run, story.replay's Online start is asked: Eidos 7 loads, or did not load.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local W=require('ui.text').en
local M
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
load_main(true)
assert(not M.off_modules['story.adam'],tostring(M.off_modules['story.adam']))
local files,told={},{}
M.link.status=function() return 'mod=x steamid=7656\nslot=online index=0 marker=none saves=online\n' end
M.link.read_file=function(n) return files[n] end
M.link.write_file=function(n,t) files[n]=t return true end
M.online=function() return true end
M.tell=function(f) told[#told+1]=f(W) end
local class=nil
M.classes={state=function() return class end}
local asked,answer,refuse={},nil,nil
local framing=nil
M.escalation={top=function() return 2 end,open=function() return true end,done_at=function() return false end,
    name=function() return nil end,framing=function() return framing end,
    mark_framing=function() framing=true end,
    start=function(i,t,done)
        if refuse then return false,refuse end
        asked[#asked+1]={i,t}
        answer=done
        return true
    end}
local function rows() return M.adam_page.rows(W) end
local function row(id) for _,r in ipairs(rows()) do if r.id==id then return r end end end
local p=W.adam.page
assert(row('mission1').select()==true)
local ok,why=row('start').select()
assert(ok==false and why==p.no_class,'no class')
class='vitalist'
assert(row('mission2').select()==true)
ok,why=row('start').select()
assert(ok==false and why==p.no_instance and #asked==0,'mission 2 has no start yet')
assert(row('mission1').select()==true)
ok,why=row('start').select()
assert(ok==true and why==p.server.asked:format(1) and asked[1][1]==1 and asked[1][2]==2,tostring(why))
-- The run started: story.replay's Online start is asked; its refusal says Eidos 7 did not load.
local loads,load_ok=0,true
M.story_replay.online=function() loads=loads+1 return load_ok,load_ok and 'asked' or 'no zone' end
answer('00000000000000aa')
assert(loads==1 and told[#told]==p.server.started:format(1,W.difficulty[2]),told[#told])
load_ok=false
answer('00000000000000ab')
assert(loads==2 and told[#told]==p.server.no_load:format(1,W.difficulty[2]),told[#told])
local n=#told
answer(nil) -- A refusal: story.escalation says it, nothing loads.
assert(loads==2 and #told==n)
refuse='wait'
ok,why=row('start').select()
assert(ok==false and why==p.server.wait)
-- The framing line: the server's when read, the file's otherwise.
framing=false
assert(M.adam.seen()==false)
framing=nil
files['sbo-adam-7656-online.txt']='framing=1\n'
assert(M.adam.seen()==true)
io.stdout:write('story.adam wiring_test ok\n')
