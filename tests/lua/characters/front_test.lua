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
print('characters_front_test ok')
