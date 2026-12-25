-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/commands.lua over coop.lua: sbo sp status. A bad word is the usage line.
-- SP hosts, joins, invites and leaves nothing: the Coop session is SBO's own. sbo sp host, join, leave and invite are
-- refused with the usage line and send nothing on the link.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local reqs={}
local link={
    mode=function() return 'none' end,
    friend=function() end,
    loopback=function() return false end,
    notices=function() return {} end,
    changes=function() return {} end,
    take_mode=function() return {} end,
    mode_line=function() return true end,
    request=function(word) reqs[#reqs+1]=word; return true end,
}
local sp=require('online.modes.sp.coop').new({link=link,log=function() end,clock=function() return 0 end})
local Cmd=require('online.modes.sp.commands').new({sp=sp})
local ok,said=Cmd.sp()
assert(ok and said:find('sp: none') and said:find('relay 0 out 0 in'),said)
ok,said=Cmd.sp('status')
assert(ok and said:find('sp: none'),said)
ok,said=Cmd.sp('stop')
assert(not ok and said:find('Use: sbo sp'),said)
-- no_session_words: host, join, leave and invite are unknown sub-commands; the usage line names none of them
for _,bad in ipairs({{'host'},{'host','public'},{'host','friends'},{'host','invitation'},{'host','closed'},{'join'},
    {'leave'},{'invite'}}) do
    ok,said=Cmd.sp(bad[1],bad[2])
    assert(not ok and said:find('Use: sbo sp',1,true),said)
    assert(not said:find('host',1,true) and not said:find('join',1,true) and not said:find('invite',1,true)
        and not said:find('leave',1,true),said)
end
assert(#reqs==0,'a session word reached the link: '..tostring(reqs[1]))
assert(sp.request==nil,'coop.lua still has a session request')
-- seeds, shop, buy <n|id> and pay reach the economy; buy needs a number or an id (a word with an underscore)
local called={}
local economy={}
for _,word in ipairs({'seeds','shop','buy','pay'}) do
    economy[word]=function(n) called[#called+1]=word..(n and ' '..n or '') return true,word end
end
local Eco=require('online.modes.sp.commands').new({sp=sp,economy=economy})
for _,word in ipairs({'seeds','shop','pay'}) do
    ok,said=Eco.sp(word)
    assert(ok and said==word and called[#called]==word,said)
end
ok,said=Eco.sp('buy','1')
assert(ok and called[#called]=='buy 1',said)
ok,said=Eco.sp('buy','d1_c2')
assert(ok and called[#called]=='buy d1_c2',said)
local n=#called
for _,bad in ipairs({{'buy','x'},{'buy'},{'buy','0'},{'buy','d1.c2'},{'buy','d1c2'},{'buy','d1_c2 x'},{'buy','d1_c2!'},{'seeds','1'}}) do
    ok,said=Eco.sp(bad[1],bad[2])
    assert(not ok and said:find('Use: sbo sp') and said:find('buy <n|id>',1,true) and #called==n,said)
end
-- start <tier> reaches the run (online/modes/sp/run/run.lua) through the relay, which picks the role; back reaches
-- the run; a bad word is the usage line
local runs={}
local trip={
    start=function(tier,role) runs[#runs+1]='start '..tostring(tier)..' '..tostring(role) return true,'started' end,
    back=function() runs[#runs+1]='back' return true,'back' end}
local relay=require('online.modes.sp.coop').new({link=link,run=trip,log=function() end})
local Run=require('online.modes.sp.commands').new({sp=relay,economy=economy,run=trip})
ok,said=Run.sp('start','3')
assert(ok and said=='started' and runs[1]=='start 3 solo',said) -- 3, not 3.0: an integer; solo with no session
ok,said=Run.sp('back')
assert(ok and said=='back' and runs[2]=='back',said)
for _,bad in ipairs({{'start'},{'start','x'},{'start','2.5'},{'back','1'},{'back',nil,'me'},{'start','1','me','x'}}) do
    ok,said=Run.sp(bad[1],bad[2],bad[3],bad[4])
    assert(not ok and said:find('start <tier> [me|friends]|back',1,true) and #runs==2,said)
end
-- who can join: me or friends. public is refused while public runs are off.
ok,said=Run.sp('start','3','public')
assert(not ok and said:find('me or friends') and #runs==2,said)
ok,said=Run.sp('start','3','me')
assert(ok and runs[3]=='start 3 solo',said)
-- public_runs_words: find and quick <tier>|off are unknown words while public runs are off. The usage line names neither.
local public,asked=false,{}
local Fd=require('online.modes.sp.commands').new({list=function() asked[#asked+1]='list' return true,'listed' end,
    find={on=function() return public end,start=function(n) asked[#asked+1]=n return true,'looking' end,
        cancel=function() asked[#asked+1]='off' return true,'ended' end}})
for _,w in ipairs({{'find'},{'quick','2'},{'quick','off'}}) do
    ok,said=Fd.sp(w[1],w[2])
    assert(not ok and said:find('Use: sbo sp [status',1,true) and not said:find('quick',1,true) and #asked==0,said)
end
public=true
assert(Fd.sp('find') and Fd.sp('quick','2') and Fd.sp('quick','off'))
assert(asked[1]=='list' and asked[2]==2 and asked[3]=='off')
for _,w in ipairs({{'find','x'},{'quick'},{'quick','x'}}) do assert(select(1,Fd.sp(w[1],w[2]))==false and #asked==3) end
-- players_command_range: sbo sp players <1-4> sets the fake count, off clears it; anything else is the usage line
local fake
local Pl=require('online.modes.sp.commands').new({sp={set_fake=function(n) fake=n return n end}})
for n=1,4 do
    ok,said=Pl.sp('players',tostring(n))
    assert(ok and fake==n and said:find('n='..n,1,true) and said:find('fake',1,true),said)
end
ok,said=Pl.sp('players','off')
assert(ok and fake==nil and said:find('off',1,true),said)
fake=2
for _,bad in ipairs({{'players'},{'players','0'},{'players','5'},{'players','x'},{'players','2.5'},{'players','1','2'}}) do
    ok,said=Pl.sp(bad[1],bad[2],bad[3])
    assert(not ok and said:find('players <1-4|off>',1,true) and fake==2,said)
end
-- menu_command: sbo sp menu [tab] opens SP's menu on that tab (no tab: the last one); a refusal is the menu's why; any
-- other word is the usage line
local opened={}
local answer={true}
local Mn=require('online.modes.sp.commands').new({menu={open=function(tab)
    opened[#opened+1]=tab or 'last'
    return table.unpack(answer)
end}})
ok,said=Mn.sp('menu')
assert(ok and opened[1]=='last' and said=='Survival Protocol: the menu opens',said)
ok,said=Mn.sp('menu','rewards')
assert(ok and opened[2]=='rewards' and said:find('on rewards',1,true),said)
answer={false,'the Survival Protocol menu opens in the game world only'}
ok,said=Mn.sp('menu','jukebox')
assert(not ok and opened[3]=='jukebox' and said=='the Survival Protocol menu opens in the game world only',said)
for _,bad in ipairs({{'menu','shop'},{'menu','protocol','x'}}) do
    ok,said=Mn.sp(bad[1],bad[2],bad[3])
    assert(not ok and said:find('menu [protocol|rewards|jukebox|settings]|gc ',1,true),said)
end
-- menu_no_online_tab: online is no tab of SP's menu
ok,said=Mn.sp('menu','online')
assert(not ok and said:find('Use: sbo sp',1,true),said)
assert(#opened==3)
-- the tick calls after() once the bridge stepped
local after=0
require('online.modes.sp.coop').new({link=link,log=function() end,clock=function() return 0 end,
    after=function() after=after+1 end}).tick()
assert(after==1)
-- sbo sp gc: keep, generational or incremental with up to two numbers reach legacy.gc; other words are the usage line;
-- no legacy.gc (SP's scripts not loaded) refuses.
local gc_said={}
local Gc=require('online.modes.sp.commands').new({gc=function(w,p,m) gc_said[#gc_said+1]={w,p,m} return w~='bad' end})
assert(Gc.sp('gc','generational') and gc_said[1][1]=='generational' and gc_said[1][2]==nil)
assert(Gc.sp('gc','incremental','120','200') and gc_said[2][2]==120 and gc_said[2][3]==200)
assert(Gc.sp('gc','keep') and gc_said[3][1]=='keep')
assert(Gc.sp('gc','generational','60') and gc_said[4][2]==60 and gc_said[4][3]==nil)
assert(not Gc.sp('gc','incremental','x'),'a word for a number')
assert(not Gc.sp('gc','keep','1'),'keep with a number')
assert(not Gc.sp('gc','incremental','1','2','3'),'a word too many')
assert(not Gc.sp('gc','bad'))
assert(#gc_said==5)
assert(not require('online.modes.sp.commands').new({}).sp('gc','keep'))
print('sp_test ok')
