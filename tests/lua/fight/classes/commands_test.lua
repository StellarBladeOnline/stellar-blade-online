-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/commands.lua: sbo class over a fake choice and fake tools: the status line with the cooldowns of
-- the nodes taken and x2 and the Burst buttons, pick, tool, wheel, the test words ready, band and burst. tree, take and
-- reset over the real progress/progress.lua on a fake file.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local now,off,refuse,picks=nil,nil,nil,0
local used,left,rows,band,linked={},{},true,nil,nil
local opened=0
local HEAD='v1 day=2026-12-14 got=0 last=-\n'
local key,file,held,tier,fight='a',nil,false,nil,false
local progress=require('fight.classes.progress.progress').new({save=function() return key end,
    read=function() if held then return nil,true end return file end,write=function(_,text) file=text return true end,
    tier=function() return tier end,cooling=function() end,fighting=function() return fight end,
    day=function() return '2026-12-14' end,clock=os.clock,say=function() end,log=function() end})
local READY='class: vitalist (Heal pulse 45 s: ready; Second wind 240 s: ready), rows in, '
    ..'grenade button: opens, Burst buttons: 1 own, band a'
local OWN=', Burst buttons: 1 own'
local puts,fills,barred={},0,nil
local c=require('fight.classes.commands').new({
    state=function() if off then return nil,off end return now end,
    pick=function(id) picks=picks+1; if refuse then return false,refuse,9 end now=id; return true end,
    use=function(i) used[#used+1]=i; if refuse then return false,refuse,9 end return true end,
    open=function() opened=opened+1; if refuse then return false,refuse end return true end,
    progress=progress,left=function(id) return table.unpack(left[id] or {0,0,1}) end,
    rows=function() return rows end,button=function() return 'opens' end,band=function() return band or 1,band~=nil end,
    fix=function(b) if linked then return false end band=b; return true end,
    ready=function() if linked then return false end left={}; return true end,
    burst={line=function() return '1 own' end,
        put=function(i,id)
            if linked or barred then return false,barred end
            puts[#puts+1]=i..' '..tostring(id)
            return true
        end,
        fill=function() if linked or barred then return false,barred end fills=fills+1; return true end},
})
local ok,said=c.class()
assert(ok and said=='class: none'..OWN,said)
ok,said=c.class('pick','vitalist')
assert(ok and said==READY,said)
ok,said=c.class('status')
assert(ok and said==READY,said)
-- cooling down, running, the rows not in, a fixed band
left,rows={heal_pulse={12.2,0},second_wind={230,79.5}},false
ok,said=c.class()
assert(ok and said=='class: vitalist (Heal pulse 45 s: ready in 13 s; Second wind 240 s: ready in 230 s, runs 80 s '
    ..'more), rows not in, grenade button: opens, Burst buttons: 1 own, band a',said)
rows=true
ok,said=c.class('ready')
assert(ok and said==READY..". The game's own cooldown of a Burst button runs on",said)
for i,word in ipairs({'a','b','c'}) do
    ok,said=c.class('band',word)
    assert(ok and band==i and said:find('band '..word..' (fixed)',1,true),said)
end
ok,said=c.class('band','auto')
assert(ok and band==nil and said==READY,said)
linked=true
for _,w in ipairs({{'ready'},{'band','a'},{'band','auto'},{'burst','1','surge'},{'burst','fill'}}) do
    ok,said=c.class(w[1],w[2],w[3])
    assert(ok==false and said=='sbo class '..w[1]..' is a test word: not with a friend linked' and band==nil,said)
end
linked=nil
-- a skill on a Burst button, the class's own again, the gauge filled
ok,said=c.class('burst','1','vital_strike')
assert(ok and said=='class burst: button 1 gets vital_strike',said)
ok,said=c.class('burst','4','surge')
assert(ok and said=='class burst: button 4 gets surge',said)
ok,said=c.class('burst','4','auto')
assert(ok and said=='class burst: button 4 gets the skill of the class',said)
assert(table.concat(puts,', ')=='1 vital_strike, 4 surge, 4 nil')
ok,said=c.class('burst','fill')
assert(ok and fills==1 and said=='class burst: 2400 Burst asked, it comes in 3.5 s',said)
for why,text in pairs({class='You have no class yet. Choose one in the SBO menu.',
        rifle=require('ui.text').en.classes.why_rifle}) do
    barred=why
    for _,w in ipairs({{'1','surge'},{'fill'}}) do
        ok,said=c.class('burst',w[1],w[2])
        assert(ok==false and said==text and #puts==3 and fills==1,said)
    end
end
barred=nil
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
-- the tree: no file, a level 1; each branch says its next node and what it needs
ok,said=c.class('tree')
assert(ok and said=='class tree: vitalist level 1, XP 0, points 1; 1 Heal pulse: next Quick pulse (Cost: 1); '
    ..'2 Second wind: next Early wind (Cost: 1); 3 Both tools: next Field medic (Cost: 1)',said)
ok,said=c.class('take','2')
assert(ok and file:find('vitalist xp=0 tree=0.1.0\n',1,true) and said:find('points 0; ',1,true)
    and said:find('2 Second wind: Early wind, next Long wind (Points missing: 2.); ',1,true),said)
local kept=file
ok,said=c.class('take','1')
assert(ok==false and said=='Points missing: 1.' and file==kept,said)
ok,said=c.class()
assert(ok and said:find('Heal pulse 45 s: ready; Second wind 220 s: ready',1,true),said)
left={heal_pulse={12.2,0,0},second_wind={0,0,2}}
ok,said=c.class()
assert(ok and said:find('(Heal pulse 45 s: ready in 13 s; Second wind x2 220 s: ready)',1,true),said)
left={}
fight=true
ok,said=c.class('reset')
assert(ok==false and said==require('ui.text').en.classes.why_fight and file==kept,said)
fight=false
ok,said=c.class('reset')
assert(ok and file=='v1 day=2026-12-14 got=0 last=?\n' and said:find('points 1; ',1,true),said)
-- a full branch, a late node's tier, a class of its own
local function save(k,text) key,file=k,text end -- Another save: the file is read again.
save('b',HEAD..'splicer xp=283620 tree=4.2.0\nvitalist xp=283620 tree=0.0.0\n')
now='splicer'
ok,said=c.class('take','1')
assert(ok==false and said=='branch 1 is full',said)
ok,said=c.class('tree')
assert(ok and said:find('1 Stasis: Quick stasis, Beta drain, Deep stasis, Twin stasis; '
    ..'2 Shield breaker: Quick breaker, Deep breaker, next Stun breaker (It needs Escalation tier 2.); ',1,true),said)
tier=false
ok,said=c.class('take','2')
assert(ok==false and said=='Escalation cannot be read right now.',said)
tier=2
ok,said=c.class('take','2')
assert(ok and file:find('splicer xp=283620 tree=4.3.0\nvitalist',1,true)==nil
    and file:find('vitalist xp=283620 tree=0.0.0\nsplicer xp=283620 tree=4.3.0\n',1,true),file)
tier,now=nil,'vitalist'
-- a damaged file and one that another program holds
for state,why in pairs({broken='why_broken',held='why_held'}) do
    save(state,'what'); held=state=='held'
    ok,said=c.class('tree')
    assert(ok==false and said=='class progress: '..state,said)
    for _,w in ipairs({{'take','1'},{'reset'}}) do
        ok,said=c.class(w[1],w[2])
        assert(ok==false and said==require('ui.text').en.classes.tree[why] and file=='what',said)
    end
    ok,said=c.class()
    assert(ok and said==READY,said)
end
held=false
save('c',nil)
now=nil
for _,w in ipairs({{'tree'},{'take','1'},{'reset'}}) do
    ok,said=c.class(w[1],w[2])
    assert(ok==false and said=='You have no class yet. Choose one in the SBO menu.' and file==nil,said)
end
now='vitalist'
refuse='cooling'
ok,said=c.class('pick','none')
assert(ok==false and said=='Not now: the tools of your class are ready again in 9 s.' and now=='vitalist',said)
refuse=nil
ok,said=c.class('pick','none')
assert(ok and said=='class: none'..OWN and now==nil)
off='save'
ok,said=c.class()
assert(ok and said=='class: none (Classes work on a coop save only.)'..OWN,said)
picks=0
for _,bad in ipairs({{'x'},{'pick'},{'pick','wizard'},{'pick','Vitalist'},{'pick','vitalist','x'},{'status','x'},{'tool'},
        {'tool','0'},{'tool','4'},{'tool','1','x'},{'tree','1'},{'take'},{'take','0'},{'take','4'},{'take','a'},
        {'take','1','x'},{'reset','1'},{'ready','x'},{'wheel','1'},{'band'},{'band','d'},{'band','a','x'},
        {'burst'},{'burst','1'},{'burst','0','surge'},{'burst','5','surge'},{'burst','1.0','surge'},
        {'burst','1','second_wind'},{'burst','1','Surge'},{'burst','fill','x'},{'burst','1','surge','x'}}) do
    ok,said=c.class(table.unpack(bad))
    assert(ok==false and said=='Use: sbo class [status|pick '
        ..'<vitalist|overseer|exoguard|mechanist|descender|lancer|tachyon|splicer|none>'
        ..'|tool <1-3>|tree|take <1-3>|reset|wheel|ready|band <a|b|c|auto>'
        ..'|burst <1-4> <skill|auto>|burst fill]',said)
end
assert(picks==0 and #used==3 and #puts==3 and fills==1)
print('classes commands_test ok')
