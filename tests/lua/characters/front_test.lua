-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- characters/front.lua: each sbo character answer gets its notice (ui/text's characters words, every key used here
-- is in T.en); a Stellar Closet look is set aside before a character goes on, given back when she does not go on and
-- at sbo character off; a look that cannot be set aside stops the command. Front.key reads the words of
-- characters/wear.lua and characters/commands.lua: each pattern matches a line those files still say.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Front=require('characters.front')
local T=require('ui.text')

local function source(path)
    local f=assert(io.open(path,'rb'))
    local s=f:read('a')
    f:close()
    return s
end
local said=source('mod/StellarBladeOnline/Scripts/characters/wear.lua')..source('mod/StellarBladeOnline/Scripts/characters/commands.lua')
for _,c in ipairs({{"EVE plays as Tachy. sbo character off gives her own look back.",'on','Tachy',"'EVE plays as '"},
    {"Raven is off: EVE's own look is back.",'off','Raven',[[ is off: EVE's own look is back.]]},
    {'No character is worn.','none',nil,"'No character is worn.'"},
    {"a sbo wear suit is on: sbo wear off suit gives the game's back first",'wear_on',nil,'"a sbo wear suit is on'},
    {'a cutscene plays: sbo character works again after it','cutscene',nil,"'a cutscene plays"},
    {'no EVE in the world','no_eve',nil,"'no EVE in the world'"},
    {'CH_M_NA_53_Facial is missing on this PC','missing','CH_M_NA_53_Facial',"' is missing on this PC'"},
    {'EVE could not play as Tachy: boom','failed','Tachy',"'EVE could not play as '"},
    {'sbo character needs the Steam link and the native part','no_link',nil,"'sbo character needs"},
    {'Use: sbo character [<name>|off|list]','use',nil,"'Use: sbo character"},
    {'Stellar Closet has a look on EVE: sbo closet off gives her own look back first','closet_stuck',nil,
        "'Stellar Closet has a look"}}) do
    local key,arg=Front.key(c[1])
    assert(key==c[2] and arg==c[3],c[1]..' -> '..tostring(key)..' '..tostring(arg))
    assert(said:find(c[4],1,true),c[2]..': the wear or the commands no longer say '..c[4])
    assert(T.en.characters[key],key..' is not in T.en.characters')
end
assert(Front.key('sbo character: tachy, on')==nil,'The status line has no words of its own')

local function world()
    local w={told={},calls={},took=nil,gave=0,kept=false,worn=nil}
    w.commands={character=function(sub,extra)
        w.calls[#w.calls+1]=tostring(sub)
        -- As the wear: the closet look is set aside only once the character can go on.
        local took,why
        if (sub=='tachy' or sub=='raven') and not w.loading then took,why=w.wear.set_aside() end
        if took==false then return false,'Stellar Closet has a look on EVE: no ('..why..')',took end
        if w.answer then return w.answer[1],w.answer[2],took end
        if sub=='off' then return true,"Tachy is off: EVE's own look is back." end
        if sub=='list' then return true,'sbo character: tachy (Tachy), raven (Raven)' end
        return true,'EVE plays as Tachy. sbo character off gives her own look back.',took
    end}
    w.wear={worn=function() return w.worn end,loading=function() return w.loading end}
    w.aside={take=function() w.calls[#w.calls+1]='take'; return w.took,w.why end,
        give=function() w.gave=w.gave+1; w.kept=false; return w.give_ok~=false end,
        kept=function() return w.kept end}
    w.f=Front.new({commands=w.commands,wear=w.wear,aside=w.aside,
        tell=function(key,arg) assert(T.en.characters[key],key); w.told[#w.told+1]=key..(arg and ' '..arg or '') end})
    return w
end
local function told(w) return table.concat(w.told,'; ') end

local w=world()
assert(w.f.character('tachy') and told(w)=='on Tachy' and w.calls[2]=='take','A character on: her notice')
w=world()
w.took=true
w.f.character('raven')
assert(told(w)=='on Raven; closet_aside','A closet look set aside is said after the character')
w=world()
w.took,w.answer=true,{false,'a cutscene plays: sbo character works again after it'}
local ok=w.f.character('tachy')
assert(not ok and w.gave==1 and told(w)=='cutscene; closet_back','She does not go on: the closet look is given back at once')
-- Her files still load: nothing said and the closet look stays on, until the wear's frame gives the put's end.
w=world()
w.loading='tachy'
assert(w.f.character('tachy') and told(w)=='' and #w.calls==1,told(w))
w.wear.landed('tachy',true,'EVE plays as Tachy. sbo character off gives her own look back.',true)
assert(told(w)=='on Tachy; closet_aside',told(w))
w=world()
w.loading='tachy'
w.f.character('tachy')
w.wear.landed('tachy',false,'CH_M_NA_53_Facial is missing on this PC',true)
assert(w.gave==1 and told(w)=='missing CH_M_NA_53_Facial; closet_back',told(w))
-- Refused while another character is worn: the look kept since that one stays kept, or the closet would dress her.
w=world()
w.worn,w.kept,w.loading='raven',true,'tachy'
w.f.character('tachy')
w.wear.landed('tachy',false,'CH_M_NA_53_Facial is missing on this PC')
assert(w.gave==0 and told(w)=='missing CH_M_NA_53_Facial',told(w))
-- A word refused at once while an earlier character's files load has its notice.
w=world()
w.loading,w.answer='tachy',{false,'a cutscene plays: sbo character works again after it'}
w.f.character('raven')
assert(told(w)=='cutscene',told(w))
w=world()
w.took,w.answer,w.give_ok=true,{false,'no EVE in the world'},false
w.f.character('tachy')
assert(told(w)=='no_eve; closet_lost','A look that cannot come back now is said')
w=world()
w.took,w.why=false,'the closet look is not one it names yet'
local line
ok,line=w.f.character('tachy')
assert(not ok and line:find('not one it names yet') and told(w)=='closet_stuck' and w.gave==0,
    'A look that cannot be set aside: she does not go on')
w=world()
w.worn,w.took='tachy',true -- A head-only closet look leaves the character's body on.
w.f.character('raven')
assert(w.calls[2]=='take' and told(w)=='on Raven; closet_aside','A closet look is set aside with a character on too')
w=world()
w.kept=true
w.f.character('off')
assert(told(w)=='off Tachy; closet_back' and w.gave==1,'off: her notice, then the closet look back')
w=world()
w.kept,w.give_ok=true,false
w.f.character('off')
assert(told(w)=='off Tachy; closet_lost','A look the closet refuses at off is said')
w=world()
w.f.character('off')
assert(told(w)=='off Tachy' and w.gave==0,'Nothing kept: off says only hers')
w=world()
w.f.character('list')
assert(told(w)=='list Tachy, Raven, Kaya, Scarlet, Hazel, Kara, Enya, Mother Sphere, Rael, Roxanne, Lily, Lily (Stargazer Coat), Lily (Rainy Day), Lily (Shower Day), Lily (Off-duty), Lily (Day Off), Lily (YoRHa No.9 Type S), Iberis','list names the roster on screen')
w=world()
w.answer={false,'Use: sbo character [<name>|off|list]'}
w.f.character('nobody')
assert(told(w)=='use' and #w.calls==1,'A wrong word: the use line on screen, no take')
w=world()
w.answer={true,'sbo character: tachy, on'}
w.f.character()
assert(told(w)=='said sbo character: tachy, on','The status line is shown as it is')
w=world()
w.answer={false,"Tachy is off: EVE's own look not given back: boom"}
w.f.character('off')
assert(told(w)=="said Tachy is off: EVE's own look not given back: boom",'An answer with no words of its own is shown as it is')
local f=Front.new({commands={character=function() return false,'sbo character needs the Steam link and the native part' end},
    tell=function(key) w.no_link=key end})
f.character('tachy')
assert(w.no_link=='no_link','Without the link: said on screen')

-- Plan C's pick (the switch on): SB's equipment instead of today's path.
local Sb=require('characters.sb')
local function plan(t)
    local w={told={},calls={},logs={},gives={},equips={},rows={},where='coop',on=true}
    w.items={}
    for _,id in ipairs(Sb.ids()) do w.items[id]={held=false,pass=true} end
    w.slot5='BS_05'
    w.aside=t and t.aside
    w.f=Front.new({commands={character=function(sub) w.calls[#w.calls+1]=tostring(sub); return true,
            'EVE plays as Tachy. sbo character off gives her own look back.' end},
        wear={worn=function() end,loading=function() end},aside=w.aside,
        tell=function(key,...)
            assert(T.en.characters[key],key)
            local a={...}
            w.told[#w.told+1]=key..(#a>0 and ' '..table.concat(a,' ') or '')
        end,
        native=function() return w.on end,where=function() return w.where end,
        sb=function() if w.unread then return nil,'off' end return {slot5=w.slot5,items=w.items} end,
        give=function(a) w.gives[#w.gives+1]=a; return true end,
        equip=function(a) w.equips[#w.equips+1]=a; return true end,
        row=function(id) w.rows[#w.rows+1]=tostring(id); return w.store end,
        missing=function(row) w.asked=row.id; return w.missing end,
        suit=function() return w.suit end,reads=function() return w.count end,chosen=function() return w.chosen end,
        log=function(m) w.logs[#w.logs+1]=m end})
    for k,v in pairs(t or {}) do w[k]=v end
    return w
end
w=plan()
assert(w.f.character('tachy') and w.gives[1]=='SBOChar_tachy' and w.equips[1]=='SBOChar_tachy' and #w.calls==0,
    'An item she does not hold is given, then equipped; today\'s path does not run')
assert(told(w)=='on Tachy','The pick says her notice')
w=plan()
w.items.tachy.held=true
w.f.character('tachy')
assert(#w.gives==0 and w.equips[1]=='SBOChar_tachy','A held item is only equipped')
-- The closet look on a coop save: set aside before the pick. In Online the wear does it (o.wear.set_aside).
local function closet_on()
    local a={takes=0,gives=0}
    a.take=function() a.takes=a.takes+1; return true end
    a.give=function() a.gives=a.gives+1; return true end
    a.kept=function() return false end
    return a
end
w=plan({aside=closet_on()})
assert(w.f.character('tachy') and w.aside.takes==1 and told(w)=='on Tachy; closet_aside',told(w))
w=plan({aside=closet_on(),where='online'})
w.f.character('tachy')
assert(w.aside.takes==0,'Online: the put takes it')
-- A row with no item of its own (Raven in EVE's suits, the test tries): refused on a coop save, the closet look kept.
for _,id in ipairs({'raven_29','raven_sbo'}) do
    w=plan({aside=closet_on()})
    local on,why=w.f.character(id)
    assert(on==false and why:find('in Online only',1,true) and told(w):find('^said .+ in Online only%.$')
        and #w.logs==1,told(w))
    assert(w.aside.takes==0 and #w.gives==0 and #w.equips==0 and #w.calls==0)
    w=plan({where='online'})
    w.f.character(id)
    assert(w.calls[1]==id,'Online: today\'s path')
end
w=plan({where='save'})
assert(not w.f.character('tachy') and #w.gives==0 and #w.equips==0 and told(w)=='own_save' and #w.logs==1,
    'SB\'s own save refuses with one line and its notice')
w=plan({where='online'})
w.f.character('tachy')
assert(#w.gives==0 and #w.equips==0 and w.calls[1]=='tachy' and #w.logs==1,
    'Online gives and equips nothing (the server does, D8): one line, today\'s path')
-- mix is today's wear, which sbo character off takes back in Online only: refused elsewhere, before anything goes on.
w=plan()
assert(not w.f.character('tachy','mix') and #w.calls==0 and #w.gives==0 and #w.equips==0 and told(w)=='mix Tachy'
    and #w.logs==1,'mix on the coop save: refused with one line and its notice: '..told(w))
w=plan({where='save'})
assert(not w.f.character('tachy','mix') and #w.calls==0 and told(w)=='own_save','mix on SB\'s own save: refused as a pick is')
w=plan({where='online'})
w.f.character('tachy','mix')
assert(w.calls[1]=='tachy' and #w.equips==0,'mix in Online: today\'s path')
w=plan({on=false})
w.f.character('tachy','mix')
assert(w.calls[1]=='tachy','mix with the switch off: today\'s path')
w=plan()
w.items.scarlet.pass=false
assert(not w.f.character('scarlet') and #w.gives==0 and #w.equips==0 and told(w)=='dlc Scarlet NIKKE' and #w.logs==1,
    'A missing DLC refuses with one line and its notice')
-- Without the character's meshes on this PC (no zSBO_Characters_P): said, nothing given or equipped, no row kept.
for _,id in ipairs({'kaya','lily_rainy'}) do
    w=plan({missing='SBO_Kaya_Body is missing on this PC',store=true})
    local on,why=w.f.character(id)
    assert(not on and why=='SBO_Kaya_Body is missing on this PC' and w.asked==id and #w.gives==0 and #w.equips==0
        and #w.rows==0 and told(w)=='missing SBO_Kaya_Body' and #w.logs==1,id..': '..told(w))
end
w=plan({unread=true})
w.f.character('scarlet')
assert(w.gives[1]=='SBOChar_scarlet' and w.equips[1]=='SBOChar_scarlet',
    'An unknown answer lets the pick go on: SB\'s own gate decides')
local unknown=false
for _,l in ipairs(w.logs) do unknown=unknown or l:find('unknown',1,true)~=nil end
assert(unknown,'The unknown answer is logged')
w=plan({store=true})
w.f.character('lily_rainy')
assert(#w.gives==0 and w.rows[1]=='lily_rainy' and w.equips[1]=='BS_05' and #w.equips==1,
    'A Lily row over an EVE suit: the row goes to the store, SB\'s equip of that suit runs again, nothing is given')
-- With the DLL's read count (review F3): SB's equip waits until two store reads began after the row's write.
w=plan({store=true,count=62})
w.f.character('lily_rainy')
assert(#w.equips==0 and w.rows[1]=='lily_rainy' and told(w)=='on Lily (Rainy Day)',
    'The row kept, no equip before the DLL read it')
w.count=0
w.f.tick()
assert(#w.equips==0,'One read since the pick may have begun before the write: no equip yet')
w.count=1
w.f.tick()
assert(w.equips[1]=='BS_05' and #w.equips==1,'Two reads since the pick, across the count\'s wrap: SB\'s equip asked')
w.count=5
w.f.tick()
assert(#w.equips==1,'Asked once')
w=plan({store=true,count=3})
w.f.character('lily_rainy')
w.slot5,w.count='BS_21',9
w.f.tick()
assert(#w.equips==0 and w.logs[#w.logs]:find('no longer holds',1,true),'Slot 5 changed meanwhile: no equip, one line')
w=plan({store=true,count=3})
w.f.character('lily_rainy')
w.f.stop()
local stopped=#w.equips
w.count=9
w.f.tick()
assert(#w.equips==stopped,'sbo off drops the waiting equip')
w=plan({store=nil})
w.f.character('lily_rainy')
assert(#w.equips==0 and w.logs[#w.logs]:find('next dress',1,true),'No store yet: one line says the next dress shows it')
w=plan()
w.f.character('tachy')
w.slot5='SBOChar_tachy'
w.f.character('off')
assert(w.equips[2]=='BS_05' and told(w)=='on Tachy; off Tachy','off equips the suit kept before the pick')
w=plan()
w.f.seen('BS_37_Var2')
w.f.seen('SBOChar_kaya')
w.slot5='SBOChar_kaya'
w.f.character('off')
assert(w.equips[1]=='BS_37_Var2' and w.rows[1]=='nil',
    'off after an SBOChar_ item equipped from SB\'s menu equips the suit seen before it, the Lily row cleared')
w=plan()
w.slot5='BS_37_Var2'
w.f.character('off')
assert(#w.equips==0 and told(w)=='none','An EVE suit on with no Lily row: off equips nothing')
-- A Lily row over an EVE suit (review F5): off clears the row, then asks SB's equip of that suit again, once the DLL
-- read the cleared row when it gives its read count.
w=plan({slot5='BS_37_Var2',chosen='lily_rainy'})
w.f.character('off')
assert(w.rows[1]=='nil' and w.equips[1]=='BS_37_Var2' and told(w)=='off Lily (Rainy Day)',
    'off over an EVE suit with a Lily row: the row cleared, SB\'s equip of the suit asked again')
w=plan({slot5='BS_37_Var2',chosen='lily_rainy',count=10})
w.f.character('off')
assert(#w.equips==0,'With the DLL\'s count: no equip before it read the cleared row')
w.count=12
w.f.tick()
assert(w.equips[1]=='BS_37_Var2','Two reads later: SB\'s equip of the suit asked again')
w=plan()
w.slot5='SBOChar_kaya'
assert(not w.f.character('off') and #w.equips==0,'No suit kept: off equips nothing and says so')
w=plan()
w.f.seen('BS_37_Var2')
w.slot5,w.suit='SBOChar_kaya','BS_21'
w.f.character('off')
assert(w.equips[1]=='BS_21','off equips the suit the per-slot store keeps for the slot played')
-- sbo off and the module off (H4 default): the kept suit at once over an SBOChar_ item, the Lily row kept; nothing over
-- one of SB's suits, in Online, on SB's own saves, with the switch off or with no suit kept (one line).
w=plan()
w.f.seen('BS_37_Var2')
w.slot5='SBOChar_lily'
w.f.stop()
assert(w.equips[1]=='BS_37_Var2' and #w.rows==0 and #w.told==0,'stop: the kept suit equipped, the row kept')
w=plan({slot5='BS_37_Var2',chosen='lily',count=4})
w.f.stop()
assert(w.equips[1]=='BS_37_Var2' and #w.rows==0,
    'stop over an EVE suit with a Lily row: its equip asked at once, the row kept')
for _,t in ipairs({{slot5='BS_37_Var2'},{where='online',slot5='SBOChar_lily'},{where='save',slot5='SBOChar_lily'},
    {on=false,slot5='SBOChar_lily'},{where='online',slot5='BS_37_Var2',chosen='lily'}}) do
    w=plan(t)
    w.f.seen('BS_05')
    w.f.stop()
    assert(#w.equips==0,'stop equips nothing: '..tostring(t.where or t.slot5))
end
w=plan({slot5='SBOChar_kaya'})
w.f.stop()
assert(#w.equips==0 and w.logs[#w.logs]:find('no suit of SB kept',1,true),'No suit kept: one line')
w=plan()
w.items.scarlet.pass=false
assert(w.f.locked('scarlet')=='NIKKE' and w.f.locked('lily_yorha')==nil and w.f.locked('tachy')==nil,
    'The creator and the list read the DLC SB keeps from her')
w.f.character('list')
assert(w.told[#w.told]=='dlc Scarlet NIKKE','sbo character list names the DLC a greyed character needs')
w=plan({on=false})
w.f.character('tachy')
assert(#w.gives==0 and w.calls[1]=='tachy' and w.f.locked('scarlet')==nil,'The switch off: today\'s path')
-- Two coop slots: each pick reads SB's own answer for the slot loaded, nothing is kept between them but the suit.
local a,b=plan(),plan()
a.items.kaya.held=true
a.f.character('kaya'); b.f.character('kaya')
assert(#a.gives==0 and b.gives[1]=='SBOChar_kaya','Each slot gives by its own answer')
print('characters_front_test ok')
