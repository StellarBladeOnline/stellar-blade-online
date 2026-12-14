-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/commands.lua: sbo class over a fake choice and fake tools: the status line, pick, tool,
-- wheel and the test words ready and band.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local now,off,refuse,picks=nil,nil,nil,0
local used,left,rows,band,linked={},{},true,nil,nil
local opened=0
local READY='class: vitalist (Heal pulse 45 s: ready; Second wind 240 s: ready), rows in, grenade button: opens, band a'
local c=require('fight.classes.commands').new({
    state=function() if off then return nil,off end return now end,
    pick=function(id) picks=picks+1; if refuse then return false,refuse,9 end now=id; return true end,
    use=function(i) used[#used+1]=i; if refuse then return false,refuse,9 end return true end,
    open=function() opened=opened+1; if refuse then return false,refuse end return true end,
    left=function(id) return (left[id] or {0,0})[1],(left[id] or {0,0})[2] end,
    rows=function() return rows end,button=function() return 'opens' end,band=function() return band or 1,band~=nil end,
    fix=function(b) if linked then return false end band=b; return true end,
    ready=function() if linked then return false end left={}; return true end,
})
local ok,said=c.class()
assert(ok and said=='class: none',said)
ok,said=c.class('pick','vitalist')
assert(ok and said==READY,said)
ok,said=c.class('status')
assert(ok and said==READY,said)
-- cooling down, running, the rows not in, a fixed band
left,rows={heal_pulse={12.2,0},second_wind={230,79.5}},false
ok,said=c.class()
assert(ok and said=='class: vitalist (Heal pulse 45 s: ready in 13 s; Second wind 240 s: ready in 230 s, runs 80 s '
    ..'more), rows not in, grenade button: opens, band a',said)
rows=true
ok,said=c.class('ready')
assert(ok and said==READY,said)
for i,word in ipairs({'a','b','c'}) do
    ok,said=c.class('band',word)
    assert(ok and band==i and said:find('band '..word..' (fixed)',1,true),said)
end
ok,said=c.class('band','auto')
assert(ok and band==nil and said==READY,said)
linked=true
for _,w in ipairs({{'ready'},{'band','a'},{'band','auto'}}) do
    ok,said=c.class(w[1],w[2])
    assert(ok==false and said=='sbo class '..w[1]..' is a test word: not with a friend linked' and band==nil,said)
end
linked=nil
-- a tool
ok,said=c.class('tool','2')
assert(ok and said=='class tool: Second wind' and #used==1 and used[1]==2,said)
ok,said=c.class('tool','3')
assert(ok==false and said=='class vitalist has no tool 3' and #used==1,said)
refuse='wait'
ok,said=c.class('tool','1')
assert(ok==false and said=='This tool is ready again in 9 s.' and #used==2,said)
-- the wheel
refuse='wheel'
ok,said=c.class('wheel')
assert(ok==false and said=='The class wheel cannot open right now.' and opened==1,said)
refuse=nil
ok,said=c.class('wheel')
assert(ok and said:find('^class wheel: open%.') and opened==2,said)
now,refuse=nil,'class'
ok,said=c.class('tool','3')
assert(ok==false and said=='You have no class yet. Choose one in the SBO menu.' and #used==3,said)
now,refuse='vitalist',nil
refuse='cooling'
ok,said=c.class('pick','none')
assert(ok==false and said=='Not now: the tools of your class are ready again in 9 s.' and now=='vitalist',said)
refuse=nil
ok,said=c.class('pick','none')
assert(ok and said=='class: none' and now==nil)
off='save'
ok,said=c.class()
assert(ok and said=='class: none (Classes work on a coop save only.)',said)
picks=0
for _,bad in ipairs({{'x'},{'pick'},{'pick','wizard'},{'pick','Vitalist'},{'pick','vitalist','x'},{'status','x'},{'tool'},
        {'tool','0'},{'tool','4'},{'tool','1','x'},{'ready','x'},{'wheel','1'},{'band'},{'band','d'},{'band','a','x'}}) do
    ok,said=c.class(bad[1],bad[2],bad[3])
    assert(ok==false and said=='Use: sbo class [status|pick '
        ..'<vitalist|overseer|exoguard|mechanist|descender|lancer|tachyon|splicer|none>'
        ..'|tool <1-3>|wheel|ready|band <a|b|c|auto>]',said)
end
assert(picks==0 and #used==3)
print('classes commands_test ok')
