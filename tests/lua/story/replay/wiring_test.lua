-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- story/replay/wiring.lua through main.lua (fixture.lua): sbo replay eidos7 reaches the native part as its request,
-- through online.partner's word. Refused in a session, in Online, on the player's own saves and after sbo off. The
-- ghost's replay keeps its requests.
dofile('tests/lua/main/fixture.lua')
local Loader=require('main.loader')
local M
local run=Loader.run
Loader.run=function(state,list) M=state; return run(state,list) end
load_main(true)
assert(not M.off_modules['story.replay'],tostring(M.off_modules['story.replay']))
local asked,status,mode,chatting={},'slot=none index=- marker=none saves=coop\nreplay=none quest=off asks=0\n','none',nil
M.link.status=function() return 'mod=x\n'..status end
M.link.mode=function() return mode end
M.link.chatting=function() return chatting end
M.link.request=function(line) asked[#asked+1]=line; return true,'asked' end
M.online=function() return false end
local function twice(slot) M.run('replay','eidos7',slot); return M.run('replay','eidos7',slot) end
assert(twice('1') and #asked==1 and asked[1]=='replay eidos7 1')
assert(select(2,M.run('replay','eidos7'))=='replay save: replay=none quest=off asks=0')
for _,set in ipairs({function(v) mode=v and 'host' or 'none' end,function(v) mode=v and 'guest' or 'none' end,
    function(v) chatting=v and 'Friend' or nil end}) do
    set(true)
    local ok,why=twice('1'); assert(ok==false and why:find('leave the session first',1,true),why)
    set(false)
end
status='slot=main index=0 marker=none saves=main\n'
local ok,why=twice('1'); assert(ok==false and why:find('your own saves',1,true),why)
status='slot=none index=- marker=none saves=coop\n'
assert(#asked==1 and twice('1') and #asked==2)
-- The save a replay save came from: its slot, false when nobody knows it, nil when no replay save is in play.
for _,c in ipairs({{' from=0',0},{' from=3',3},{' from=?',false},{' from=-',nil},{'',nil},{' from=4',nil}}) do
    status='slot=coop index=4 marker=none saves=coop\nreplay=ready quest=held asks=1'..c[1]..'\nending=0\n'
    assert(M.story_replay.source()==c[2],c[1])
end
status='slot=none index=- marker=none saves=coop\n'; assert(M.story_replay.source()==nil)
-- SB's ending screen over and held by the native part.
assert(M.story_replay.held()==false) status=status..'mission_end=none\n' assert(M.story_replay.held()==false)
status='slot=none index=- marker=none saves=coop\nmission_end=held\n' assert(M.story_replay.held()==true)
-- The credits after an ending can be closed once one of the places 13 to 15 of missions= reads done.
local credit={IsValid=function() return true end,EventChangeCloseAllow=function(w,on) w.said=on end}
FindAllOf=function(class) assert(class=='SBCommonCreditWidget') return {credit} end
for _,m in ipairs({'000000002000111','-','222222222222111'}) do
    status='slot=online index=0 marker=none saves=main\nmissions='..m..'\n'
    M.story_replay.credits() assert(not credit.bAllowClose,m)
end
for _,m in ipairs({'000000002000211','000000000000121','000000000000112'}) do
    status='missions=-\n' M.story_replay.credits()
    credit.bAllowClose,credit.said=false,nil
    status='slot=online index=0 marker=none saves=main\nmissions='..m..'\n'
    M.story_replay.credits() assert(credit.bAllowClose==true and credit.said==true,m)
end
status='slot=none index=- marker=none saves=coop\n'
M.run('replay','off'); assert(asked[3]=='replay off')
M.off=true; assert(twice('1')==false and #asked==3); M.off=false
-- A mission's start in Online: only one of the status line's mission_starts=, with the FName index and number of the
-- zone the link's engine line names, asked once online.entry read her state again.
local area=nil
local reads=0
M.entry_home={fresh=function(on) reads=reads+1 on(true,0) return true end}
local function on() end
M.link.zone=function() return 5,area end
M.online=function() return true end
assert(M.story_replay.has_start(1)==false,'no mission_starts= line: an older native part')
status=status..'mission_starts=100000000000000\n'
assert(M.story_replay.has_start(1)==true and M.story_replay.has_start(9)==false)
local ok,why=M.story_replay.online(1)
assert(ok==false and why:find('zone EVE stands in',1,true) and #asked==3,why)
area='Zone_SBO_Xion'
assert(M.story_replay.online(1)==false and #asked==3) -- No FName in this Lua: not known.
EFindName={FNAME_Find=0}
FName=function(alias) return {ToString=function() return alias end,GetComparisonIndex=function() return 4242 end} end
assert(M.story_replay.online(9)==false and #asked==3)
local RUN='5be07a91c3d2f460'
assert(M.story_replay.online(1,on,RUN)==true and asked[4]=='replay eidos7 online 4242 0 1 '..RUN and reads==1,tostring(asked[4]))
-- SB keeps the last _<digits> of a zone's name in the FName's number, 1 more than them (0x142953420).
for _,z in ipairs({{'Zone_SE_10',11},{'Zone_WLA_10',11},{'Zone_SE_1',2},{'Zone_X_0',1},{'Zone_SE_01',0},{'Zone_DED20',0},
    {'Zone_X_12345678901',0}}) do
    area=z[1]
    for _,word in ipairs({'online','resume'}) do
        assert(M.story_replay[word](1,on,RUN)==true)
        assert(asked[#asked]=='replay eidos7 '..word..' 4242 '..z[2]..' 1'..(word=='online' and ' '..RUN or ''),z[1]..': '..asked[#asked])
    end
end
-- online.entry off: no state, so no start.
M.off_modules['online.entry']='off'
n=#asked
ok,why=M.story_replay.online(1,on,RUN)
assert(ok==false and why=='online.entry is off' and #asked==n)
M.off_modules['online.entry']=nil
FName,EFindName=nil,nil
io.stdout:write('story.replay_wiring_test ok\n')
