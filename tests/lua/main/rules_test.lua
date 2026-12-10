-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- main/rules.lua over a fake link, file and server: in solo the player's sbo-settings.txt values, a menu change kept;
-- in Coop the host sends his own values while a member is linked, again every 5 s; his guest takes his newest line and
-- refuses any other member's line, logged once a sender; in Online only the SBO server's rules count (the fixed
-- defaults until it answers), the file and the host's line ignored, no line sent, a value set by hand gone at the next
-- pass; back from Online the file's values again.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Link=require('core.link')
local Rules=require('main.rules')

local FILE='enemy_hp_scale=2.0\nkill_credit=fought\nrevive=off\nfight_chars=15011001 7\n'
local file=FILE
local settings=Link.parse_settings(file)
local server,online,t,logs=nil,false,0,{}
local L={_mode='none',_host=nil,_others=0,_sent={},_inbox={}}
function L.mode() return L._mode end
function L.host() return L._host and {id=L._host} or nil end
function L.others() return L._others end
function L.mode_line(word,text) L._sent[#L._sent+1]=word..' '..text return true end
function L.take_mode(word)
    local out=L._inbox[word] or {}
    L._inbox[word]=nil
    return out
end
local function hear(from,text)
    L._inbox.rules=L._inbox.rules or {}
    table.insert(L._inbox.rules,{from=from,text=text})
end
local function has(text)
    local n=0
    for _,l in ipairs(logs) do if l:find(text,1,true) then n=n+1 end end
    return n
end
local r=Rules.new({settings=settings,server=function() return server end,online=function() return online end,
    own=function() return file and Link.parse_settings(file) or nil end,link=L,clock=function() return t end,
    log=function(m) logs[#logs+1]=m end})

-- solo_file_rules: the file's values hold, logged once; the server's answer counts for nothing outside Online.
server={version=3,values={enemy_hp_scale=1,revive=true}}
r.tick(); r.tick()
assert(settings.enemy_hp_scale==2 and settings.kill_credit=='fought' and settings.revive==false
    and settings.fight_chars[2]==7 and settings.scaling_online==false)
assert(#logs==1 and logs[1]:find('^rules: sbo%-settings%.txt %(solo and Coop%): shared_enemies=on;fight_chars=15011001 '
    ..'7;guest_kills=at_once;kill_credit=fought;enemy_hp_scale=2.0;'),logs[1])
-- A menu change (ui/kit/menu.lua writes the file and the setting) holds: no pass takes it back.
settings.enemy_hp_scale,file=3,FILE:gsub('enemy_hp_scale=2.0','enemy_hp_scale=3')
r.tick()
assert(settings.enemy_hp_scale==3 and #logs==1)
-- coop_host_sends_own: nothing sent with no member linked; then his own values at once, version 0, again only after
-- 5 s or a change.
L._mode,L._host='host','1'
r.tick()
assert(#L._sent==0)
L._others=1
r.tick()
assert(#L._sent==1 and L._sent[1]:find('^rules 0 shared_enemies=on;fight_chars=15011001 7;'),L._sent[1])
assert(L._sent[1]:find(';enemy_hp_scale=3;',1,true) and L._sent[1]:find(';revive=off;',1,true),L._sent[1])
t=4.9; r.tick(); assert(#L._sent==1)
t=5; r.tick(); assert(#L._sent==2)
settings.revive=true
r.tick(); assert(#L._sent==3 and L._sent[3]:find(';revive=on;',1,true),L._sent[3])
-- The host's menu row for enemy scaling outside SP runs (ui/kit/model.lua): his line carries it.
assert(L._sent[3]:find(';scaling_online=off',1,true),L._sent[3])
-- A member's line on the host is refused: the host keeps his own values.
hear('9','1 enemy_hp_scale=4')
r.tick()
assert(settings.enemy_hp_scale==3 and has('a line from 9 refused: only the host')==1)
-- no_pause is the host's too: his line carries it, his guest takes it over her own file's value.
assert(L._sent[3]:find(';no_pause=on$'),L._sent[3])
-- coop_guest_takes_host: until his line comes, her own values, except no_pause (a host rule): its fixed default, on,
-- over her file's off and her menu; then his, logged; her menu change does not hold.
file=file:gsub('\n$','\nno_pause=off\n')
L._mode,L._host,L._others='guest','7',1
r.tick()
assert(settings.enemy_hp_scale==3 and settings.no_pause==true)
assert(has('rules: sbo-settings.txt, no_pause at the fixed default (Coop: no line from the host yet): ')==1)
settings.no_pause=false
r.tick()
assert(settings.no_pause==true and settings.enemy_hp_scale==3)
hear('7','0 enemy_hp_scale=1.5;revive=off;aggro=host;kill_credit=together;scaling_online=on;no_pause=off')
r.tick()
assert(settings.enemy_hp_scale==1.5 and settings.revive==false and settings.aggro=='host'
    and settings.kill_credit=='together' and settings.fight_chars[1]==nil and settings.no_pause==false
    and settings.scaling_online==true)
assert(has('rules: Coop: the host of the Coop session, version 0: ')==1,table.concat(logs,'\n'))
settings.enemy_hp_scale,settings.no_pause,settings.scaling_online=4,true,false
r.tick()
assert(settings.enemy_hp_scale==1.5 and settings.no_pause==false and settings.scaling_online==true and #L._sent==3,
    'A guest sends no rules')
-- host_only_rules: a line from another member is refused, logged once a sender; a line with no version from her host
-- is no rules line.
hear('5','9 enemy_hp_scale=4'); hear('5','9 enemy_hp_scale=4')
r.tick()
assert(settings.enemy_hp_scale==1.5 and has('a line from 5 refused')==1,table.concat(logs,'\n'))
hear('7','enemy_hp_scale=4')
r.tick()
assert(settings.enemy_hp_scale==1.5 and has('a line from 7 refused: not a rules line')==1)
-- Out of the session: her own values from the file again (the 3 the menu wrote, her no_pause off), logged.
L._mode,L._host='none',nil
r.tick()
assert(settings.enemy_hp_scale==3 and settings.kill_credit=='fought' and settings.fight_chars[2]==7)
assert(settings.no_pause==false)
assert(has('rules: sbo-settings.txt (solo and Coop): ')==2)
-- online_server_rules: in Online the server's answer, whatever the file or a host's line says; a refused value at its
-- fixed default with a line. no_pause, which the server does not send yet, is on whatever the file says.
online=true
settings.no_pause=false
server={version=4,values={enemy_hp_scale=2.5,kill_credit='all',scaling_online=true}}
r.tick()
assert(settings.enemy_hp_scale==2.5 and settings.kill_credit=='together' and settings.revive==true
    and settings.scaling_online==true and settings.fight_chars[1]==nil and settings.no_pause==true)
assert(has('rules: Online: the SBO server, version 4: ')==1 and has("'all' is not allowed for kill_credit")==1)
-- A value set by hand goes at the next pass.
settings.enemy_hp_scale,settings.no_pause=4,false
r.tick()
assert(settings.enemy_hp_scale==2.5 and settings.no_pause==true and has('rules: Online: the SBO server, version 4: ')==1)
-- online_no_host_line: a guest in Online keeps the server's rules over her host's line. A host there sends none.
L._mode,L._host,L._others='guest','7',1
hear('7','0 enemy_hp_scale=1.5')
r.tick()
assert(settings.enemy_hp_scale==2.5)
L._mode,L._host='host','1'
local sent=#L._sent
t=20; r.tick()
assert(#L._sent==sent,'Online: no rules line sent')
-- online_fixed_defaults: no server answer in Online: the fixed defaults, never the file.
server=nil
r.tick()
assert(settings.enemy_hp_scale==1.35 and settings.revive==true and settings.kill_credit=='together')
assert(has('rules: Online: the fixed defaults (no answer from the SBO server yet), version 0: ')==1)
-- Back from Online: the file's values again.
online,L._mode,L._host,L._others=false,'none',nil,0
r.tick()
assert(settings.enemy_hp_scale==3 and settings.revive==false and has('rules: sbo-settings.txt (solo and Coop): ')==3)
-- A file it cannot read: the values in the settings stay, said so.
online=true; r.tick(); online,file=false,nil
r.tick()
assert(settings.enemy_hp_scale==1.35 and has(', the file unread, the values held: ')==1)
-- No link (the mod without the Steam link): the file's values, nothing sent.
local s2=Link.parse_settings('revive=off')
local r2=Rules.new({settings=s2,server=function() return nil end,online=function() return false end,
    own=function() return Link.parse_settings('revive=off') end,link=nil,clock=function() return 0 end,
    log=function() end})
r2.tick()
assert(s2.revive==false and s2.shared_enemies==true)
print('rules_test ok')
