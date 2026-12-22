-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- fight/classes/commands.lua: sbo class over a fake choice and fake tools: the status line with the wheel's cooldowns,
-- a closed skill and the Burst buttons, the passives with a clock and their line, pick, tool, wheel, rifle, the test
-- words ready, band, burst, events, try and variant.
-- tree, take and variant over the real progress/store.lua on a fake file.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local now,off,refuse,picks=nil,nil,nil,0
local used,left,rows,band,linked={},{},true,nil,nil
local opened=0
local HEAD='v2 day=2026-12-14 got=0 used=0 missions=1.0 last=-\n'
local key,file,held,tier='a',nil,false,nil
local points,busy=0,nil -- The grade points of world.raids' fake export and why a variant may not change now.
local grades={have=function() return points end,spend=function(_,n)
    if points<n then return false,'too few' end
    points=points-n
    return true
end}
local store=require('fight.classes.progress.store').new({save=function() return key end,
    grades=function() return grades end,busy=function() return busy,4 end,
    read=function() if held then return nil,true end return file end,write=function(_,text) file=text return true end,
    keep=function() return true end,tier=function() return tier end,day=function() return '2026-12-14' end,
    clock=os.clock,say=function() end,log=function() end})
local tried={}
local READY='class: vitalist (Heal pulse 45 s: ready; Second wind: closed), rows in, '
    ..'grenade button: opens, Burst buttons: 1 own, passives: -, band a'
local OWN=', Burst buttons: 1 own'
local puts,fills,barred={},0,nil
local rifle,drone={},{} -- What sbo class rifle and sbo class drone asked.
local rests={} -- By passive, and Field dressing: the seconds left and those it runs.
local events={} -- What sbo class events asked.
local respecs,respec_answer,trainers,here_at=0,{true,105,1250},0,nil -- sbo class respec and sbo class trainer.
local screens,screen_answer=0,{true} -- sbo class screen.
local looks,on_body={},true -- sbo class aria: what was asked, whether her body stands.
local c=require('fight.classes.commands').new({
    state=function() if off then return nil,off end return now end,
    pick=function(id) picks=picks+1; if refuse then return false,refuse,9 end now=id; return true end,
    use=function(i) used[#used+1]=i; if refuse then return false,refuse,9 end return true end,
    open=function() opened=opened+1; if refuse then return false,refuse end return true end,
    store=store,bought=function(id) return tried[id] or store.bought(id) end,
    try=function(id,node,n)
        if linked then return false end
        if id then tried[id]={[node]=n} else tried={} end
        return true
    end,
    left=function(id) return table.unpack(left[id] or {0,0}) end,
    rows=function() return rows end,button=function() return 'opens' end,band=function() return band or 1,band~=nil end,
    fix=function(b) if linked then return false end band=b; return true end,
    ready=function() if linked then return false end left={}; return true end,
    rest=function(id) return table.unpack(rests[id] or {0,0}) end,passives=function() return 'passives: -' end,
    events=function(on) if linked then return false end events[#events+1]=on return true end,
    rifle=function(on) rifle[#rifle+1]=on end,
    drone=function(on) drone[#drone+1]=on end,
    variant=function(id,want) if linked then return false end return store.variant(now,id,want) end,
    respec=function() respecs=respecs+1 return table.unpack(respec_answer) end,
    respec_price=function() return 105,1250 end,
    trainer=function() trainers=trainers+1 return true end,
    gesture=function(n) if n=='nod' then return true end return false,'no clip' end,
    screen=function() screens=screens+1 return table.unpack(screen_answer) end,
    look={cape=function(u,name) looks[#looks+1]=name and name..'='..u or u return on_body end,
        grey=function(v) looks[#looks+1]='grey '..v return on_body end,
        skin=function(on,colour) looks[#looks+1]=on skin_colour=colour return on_body end},
    here=function() if here_at then return 'Aria.AT={X=1,Y=2,Z=3,Yaw=90}' end return nil,'not in SBO Xion' end,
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
tried={second_wind={0,10,0}}
left,rests,rows={heal_pulse={12.2,0},second_wind={9,9}},{second_wind={169.5,0}},false
ok,said=c.class()
assert(ok and said=='class: vitalist (Heal pulse 45 s: ready in 13 s; Second wind 180 s: ready in 170 s), '
    ..'rows not in, grenade button: opens, Burst buttons: 1 own, passives: -, band a',said)
-- Field dressing, which the Vitalist has not
now,rows,rests='lancer',true,{field_dressing={178.2,1.2}}
ok,said=c.class()
assert(ok and said:find('; Long shot 35 s: ready; Field dressing 180 s: ready in 179 s, runs 2 s more), rows in, ',1,true),
    said)
now,rests='vitalist',{}
rows,tried=true,{}
ok,said=c.class('ready')
assert(ok and said==READY..". The game's own cooldown of a Burst button runs on",said)
for i,word in ipairs({'a','b','c'}) do
    ok,said=c.class('band',word)
    assert(ok and band==i and said:find('band '..word..' (fixed)',1,true),said)
end
ok,said=c.class('band','auto')
assert(ok and band==nil and said==READY,said)
linked=true
for _,w in ipairs({{'ready'},{'band','a'},{'band','auto'},{'burst','1','surge'},{'burst','fill'},
        {'try','heal_pulse','1','10'},{'try','off'},{'events','on'},{'events','off'},
        {'variant','heal_pulse','buy'},{'variant','heal_pulse','off'}}) do
    ok,said=c.class(table.unpack(w))
    assert(ok==false and said=='sbo class '..w[1]..' is a test word: not with a friend linked' and band==nil
        and #events==0,said)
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
for why,text in pairs({class=require('ui.text').en.classes.why_class,
        rifle=require('ui.text').en.classes.why_rifle}) do
    barred=why
    for _,w in ipairs({{'1','surge'},{'fill'}}) do
        ok,said=c.class('burst',w[1],w[2])
        assert(ok==false and said==text and #puts==3 and fills==1,said)
    end
end
barred=nil
-- the triggers of the passives counted with no passive that needs them
ok,said=c.class('events','on')
assert(ok and said=='class events: every trigger is counted, until sbo class events off or a Lua reload. '
    ..'sbo class shows them' and events[1]==true,said)
ok,said=c.class('events','off')
assert(ok and said=='class events: only the triggers an open passive needs' and events[2]==false,said)
-- a tool. Second wind is none
ok,said=c.class('tool','1')
assert(ok and said=='class tool: Heal pulse' and #used==1 and used[1]==1,said)
ok,said=c.class('tool','2')
assert(ok==false and said=='class vitalist has no tool 2' and #used==1,said)
refuse='wait'
ok,said=c.class('tool','1')
assert(ok==false and said=='This tool is ready again in 9 s.' and #used==2,said)
refuse='closed'
ok,said=c.class('tool','1')
assert(ok==false and said=='This skill is still closed. Open it on the Class tree page.' and #used==3,said)
-- the wheel
refuse='wheel'
ok,said=c.class('wheel')
assert(ok==false and said=='The class wheel cannot open right now.' and opened==1,said)
refuse=nil
ok,said=c.class('wheel')
assert(ok and said:find('^class wheel: open%.') and opened==2,said)
now,refuse=nil,'class'
ok,said=c.class('tool','3')
assert(ok==false and said=='You have no class yet. Choose one at Lieutenant Aria in SBO Xion.' and #used==4,said)
now,refuse='vitalist',nil
-- the tree: the steps of each skill, the price of a closed one. take opens it or buys one step
ok,said=c.class('tree')
assert(ok and said=='class tree: vitalist, XP 0; Heal pulse 0.0.0.0.0.0; Vital strike 0.0.0.0.0.0; '
    ..'Purge: Open: 1000 XP; Revive: Open: 1000 XP; Second wind: Open: 1000 XP; '
    ..'Triage: Open: 1000 XP; Good timing: Open: 1000 XP; Field medic: Open: 1000 XP',said)
local function save(k,text) key,file=k,text end -- Another save: the file is read again.
save('b',HEAD..'vitalist earned=2500 xp=2500\n'); tier=1
ok,said=c.class('take','heal_pulse','1')
assert(ok and said:find('vitalist, XP 2000; Heal pulse 1.0.0.0.0.0; ',1,true)
    and file:find(' heal_pulse=1.0.0.0.0.0\n',1,true),said)
ok,said=c.class('take','second_wind')
assert(ok and said:find('; Second wind 0.0.0',1,true),said)
assert(c.class('take','heal_pulse','1'))
local kept=file
for _,w in ipairs({{'heal_pulse','1','It needs the difficulty tier Dusk or higher.'},
        {'heal_pulse',nil,'Heal pulse is open.'},
        {'second_wind','4','Second wind has 3 nodes'},
        {'scanner','1','class vitalist has no skill scanner'},{'scanner',nil,'class vitalist has no skill scanner'}}) do
    ok,said=c.class('take',w[1],w[2])
    assert(ok==false and said==w[3] and file==kept,said)
end
assert(c.class('take','vital_strike','1')); kept=file
ok,said=c.class('take','vital_strike','1'); assert(ok==false and said=='XP missing: 500.' and file==kept,said)
tier=false
ok,said=c.class('take','vital_strike','1')
assert(ok==false and said=='The difficulty tier cannot be read right now.',said)
save('c',HEAD..'vitalist earned=90000 xp=90000 heal_pulse=10.0.0.0.0.0\n')
ok,said=c.class('take','heal_pulse','1'); assert(ok==false and said=='All steps are bought.',said)
tier=nil
-- try: steps that cost nothing and are not bought. Any class's skill
save('a',nil)
ok,said=c.class('try','heal_pulse','2','10')
assert(ok and said=='class try: Heal pulse 10 steps of node 2. They cost nothing and are not saved. '
    ..'sbo class try off ends it' and tried.heal_pulse[2]==10 and file==nil,said)
assert(c.class('try','scanner','6','0') and tried.scanner[6]==0)
ok,said=c.class('try','second_wind','4','1'); assert(ok==false and said=='Second wind has 3 nodes',said)
ok,said=c.class('try','off'); assert(ok and said=='class try: off' and next(tried)==nil,said)
-- variant: bought with grade points, then on; switched; shown by status and tree. Vital strike has no tool of the
-- wheel and still shows. Each refusal
save('d',HEAD..'vitalist earned=1 xp=1\n')
ok,said=c.class('variant','heal_pulse','on')
assert(ok==false and said=='Slow pulse is not bought: sbo class variant heal_pulse buy',said)
ok,said=c.class('variant','heal_pulse','buy'); assert(ok==false and said=='Grade points missing: 60.',said)
ok,said=c.class('variant','second_wind','buy')
assert(ok==false and said=='This skill is still closed. Open it on the Class tree page.',said)
points,busy=100,'fight'
ok,said=c.class('variant','heal_pulse','buy'); assert(ok==false and said=='Not during a fight.' and points==100,said)
busy='wait'
ok,said=c.class('variant','heal_pulse','buy'); assert(ok==false and said=='This tool is ready again in 4 s.',said)
busy=nil
ok,said=c.class('variant','vital_strike','buy')
assert(ok and said=='class variant: Blood price is on.' and points==40,said)
ok,said=c.class('variant','vital_strike','buy'); assert(ok==false and said=='Blood price is bought already',said)
ok,said=c.class()
assert(ok and said==(READY:gsub('%), rows','), variants: Blood price, rows',1)),said)
ok,said=c.class('variant','vital_strike','off'); assert(ok and said=='class variant: Blood price is off.',said)
assert(file==HEAD..'vitalist earned=1 xp=1 vital_strike=0.0.0.0.0.0:off\n',file)
ok,said=c.class(); assert(ok and said==READY,said)
ok,said=c.class('tree')
assert(ok and said=='class tree: vitalist, XP 1; Heal pulse 0.0.0.0.0.0; Vital strike 0.0.0.0.0.0, Blood price off; '
    ..'Purge: Open: 1000 XP; Revive: Open: 1000 XP; Second wind: Open: 1000 XP; '
    ..'Triage: Open: 1000 XP; Good timing: Open: 1000 XP; Field medic: Open: 1000 XP',said)
-- a damaged file and one that another program holds
for state,why in pairs({broken='why_broken',held='why_held'}) do
    save(state,'what'); held=state=='held'
    ok,said=c.class('tree')
    assert(ok==false and said=='class progress: '..state,said)
    ok,said=c.class('take','heal_pulse','1')
    assert(ok==false and said==require('ui.text').en.classes.steps[why] and file=='what',said)
    ok,said=c.class()
    assert(ok and said==READY,said)
end
held=false
save('c',nil)
now=nil
for _,w in ipairs({{'tree'},{'take','heal_pulse'}}) do
    ok,said=c.class(w[1],w[2])
    assert(ok==false and said=='You have no class yet. Choose one at Lieutenant Aria in SBO Xion.' and file==nil,said)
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
        {'tool','0'},{'tool','4'},{'tool','1','x'},{'tree','1'},{'take'},{'take','1'},{'take','Scanner'},
        {'take','scanner','0'},{'take','scanner','7'},{'take','scanner','1','x'},{'reset'},{'try'},{'try','scanner'},
        {'try','scanner','1'},{'try','scanner','1','11'},{'try','scanner','1','-1'},{'try','scanner','1','1.0'},
        {'try','scanner','7','1'},{'try','off','1'},{'ready','x'},{'wheel','1'},{'band'},{'band','d'},{'band','a','x'},
        {'burst'},{'burst','1'},{'burst','0','surge'},{'burst','5','surge'},{'burst','1.0','surge'},
        {'burst','1','second_wind'},{'burst','1','Surge'},{'burst','fill','x'},{'burst','1','surge','x'},
        {'variant'},{'variant','heal_pulse'},{'variant','heal_pulse','x'},{'variant','Heal','on'},
        {'variant','heal_pulse','on','x'},{'rifle'},{'rifle','yes'},{'rifle','off','x'},
        {'drone'},{'drone','yes'},{'drone','on','x'},{'events'},{'events','yes'},{'events','on','x'},
        {'respec','no'},{'respec','yes','x'},{'trainer','there'},{'trainer','gesture'},{'screen','x'},
        {'aria'},{'aria','cape'},{'aria','cape','x'},{'aria','cape','1.5'},{'aria','cape','-0.1'},{'aria','cape','nan'},
        {'aria','cape','Roughness','1'},{'aria','cape','scale','x'},{'aria','cape','scale','101'},{'aria','grey'},
        {'aria','grey','2'},{'aria','grey','0.5','x'},{'aria','skin'},{'aria','skin','yes'},{'aria','skin','0.8,0.6'},{'aria','skin','3,0.6,0.5'},{'aria','hair','on'}}) do
    ok,said=c.class(table.unpack(bad))
    assert(ok==false and said=='Use: sbo class [status|pick '
        ..'<vitalist|overseer|exoguard|mechanist|descender|lancer|tachyon|splicer|none>'
        ..'|tool <1-3>|tree|screen|take <skill> [1-6]|try <skill> <1-6> <0-10>|try off|wheel|ready|band <a|b|c|auto>'
        ..'|burst <1-4> <skill|auto>|burst fill|variant <skill> <on|off|buy>|rifle <on|off>|drone <on|off>'
        ..'|events <on|off>|respec [yes]|trainer [here|gesture <name>]'
        ..'|aria cape <0-1>|aria cape <scalar> <0-100>|aria grey <0-1>|aria skin <on|off|r,g,b>]',said)
end
assert(#rifle==0 and #drone==0 and #events==2 and #looks==0)
-- sbo class rifle: also with a friend linked, as it only bars EVE's own skills
linked=true
ok,said=c.class('rifle','off')
assert(ok and said=="class rifle: the class skills are off while SBO's rifle is out, until sbo class rifle on or a Lua "
    ..'reload' and rifle[1]==false,said)
ok,said=c.class('rifle','on')
assert(ok and said=="class rifle: the class skills run with SBO's rifle out" and rifle[2]==true,said)
-- sbo class drone: also with a friend linked, as it only changes how EVE's own Long Shot hits
ok,said=c.class('drone','off')
assert(ok and said=='class drone: Long Shot hits with nothing seen, until sbo class drone on or a Lua reload'
    and drone[1]==false,said)
ok,said=c.class('drone','on')
assert(ok and said=="class drone: Long Shot fires the missile of EVE's drone at the enemy" and drone[2]==true,said)
linked=nil
assert(picks==0 and #used==4 and #puts==3 and fills==1)
-- sbo class respec: the price first, yes runs it once; refusals in en's words. Not a test word: a friend may be linked
now,off='vitalist',nil
ok,said=c.class('respec')
assert(ok and respecs==0 and said=='class respec: vitalist, 1250 XP spent, 105 Beta Seeds. sbo class respec yes runs it',
    said)
linked=true
ok,said=c.class('respec','yes')
assert(ok and respecs==1 and said=='class respec: 1250 XP is back for 105 Beta Seeds.',said)
linked=nil
respec_answer={false,'seeds',40}
ok,said=c.class('respec','yes'); assert(ok==false and respecs==2 and said=='40 Beta Seeds missing.',said)
respec_answer={false,'a Survival Protocol trip is on'}
ok,said=c.class('respec','yes'); assert(ok==false and said=='a Survival Protocol trip is on',said)
ok,said=c.class('respec','no'); assert(ok==false and said:find('^Use: sbo class') and respecs==3,said)
now=nil
ok,said=c.class('respec'); assert(ok==false and said==require('ui.text').en.classes.why_none,said)
-- sbo class trainer opens Lieutenant Aria's page; here sets her place for this session
ok,said=c.class('trainer'); assert(ok and trainers==1,said)
ok,said=c.class('trainer','here'); assert(ok==false and said=='not in SBO Xion' and trainers==1,said)
here_at=true
ok,said=c.class('trainer','here'); assert(ok and said:find('Aria.AT={X=1,Y=2,Z=3,Yaw=90}',1,true),said)
ok,said=c.class('trainer','gesture','nod'); assert(ok and said=='class trainer: gesture nod',said)
ok,said=c.class('trainer','gesture','x'); assert(not ok and said=='no clip',said)
ok,said=c.class('trainer','there'); assert(ok==false and said:find('^Use: sbo class'),said)
-- sbo class aria: the cape's UOffset and her skin's warmth, on her body now or at her next spawn
ok,said=c.class('aria','cape','0.25')
assert(ok and looks[1]==0.25 and said=="class aria: cape UOffset 0.25, on her body now",said)
on_body=false
ok,said=c.class('aria','skin','off')
assert(ok and looks[2]==false and said=='class aria: skin as the game has it, from her next spawn',said)
on_body=true
ok,said=c.class('aria','skin','on'); assert(ok and looks[3]==true and said=='class aria: skin warm, on her body now',said)
ok,said=c.class('aria','grey','0.5')
assert(ok and looks[4]=='grey 0.5' and said=='class aria: body Desaturation 0.5, on her body now',said)
ok,said=c.class('aria','cape','scale','2.5')
assert(ok and looks[5]=='scale=2.5' and said=='class aria: cape scale 2.5, on her body now',said)
ok,said=c.class('aria','skin','0.75,0.55,0.45')
assert(ok and looks[6]==true and skin_colour.R==0.75 and skin_colour.G==0.55 and skin_colour.B==0.45
    and said=='class aria: skin BaseTint 0.75,0.55,0.45, on her body now',said)
-- sbo class screen opens the class tree screen, or says why not
local t=require('ui.text').en.classes
ok,said=c.class('screen'); assert(ok and screens==1 and said:find('^class screen: open'),said)
screen_answer={false,'busy'}
ok,said=c.class('screen'); assert(ok==false and said==t.screen.why_busy and screens==2,said)
screen_answer={false,'held'}
ok,said=c.class('screen'); assert(ok==false and said==t.steps.why_held,said)
-- without screen() (the input hunk of main/base.lua not in yet) sbo class screen opens nothing: it answers the use line
local bare=require('fight.classes.commands').new({state=function() return 'vitalist' end})
ok,said=bare.class('screen'); assert(ok==false and said:find('^Use: sbo class'),said)
print('classes commands_test ok')
