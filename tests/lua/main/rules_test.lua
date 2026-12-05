-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- main/rules.lua over a fake link and server: the fixed defaults until the server answers, then the server's rules in
-- the settings, logged at each change; a guest keeps her server's rules over her host's line, takes his line only
-- without a server answer and refuses any other member's line, logged once a sender; the host sends his rules while
-- a member is linked, again every 5 s; a rule written in the settings by hand never survives a pass that changes the
-- rules.
package.path='mod/StellarCoop/Scripts/?.lua;'..package.path
local Link=require('core.link')
local Rules=require('main.rules')

local settings=Link.parse_settings('')
local server,t,logs=nil,0,{}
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
local r=Rules.new({settings=settings,server=function() return server end,link=L,clock=function() return t end,
    log=function(m) logs[#logs+1]=m end})

-- fixed_until_server: no answer yet, the fixed defaults, logged once.
r.tick(); r.tick()
assert(settings.enemy_hp_scale==1.35 and settings.scaling_online==false and settings.scaling_sp==true)
assert(#logs==1 and logs[1]:find('^rules: the fixed defaults %(no answer from the SBO server yet%), version 0: '
    ..'shared_enemies=on;'),logs[1])
-- server_rules_applied: the server's answer in the settings, a refused value at its fixed default with a line.
server={version=3,values={enemy_hp_scale=2,bosses=false,kill_credit='all',scaling_online=true}}
r.tick()
assert(settings.enemy_hp_scale==2 and settings.bosses==false and settings.kill_credit=='together'
    and settings.scaling_online==true)
assert(has('rules: the SBO server, version 3: ')==1 and has("'all' is not allowed for kill_credit")==1,
    table.concat(logs,'\n'))
-- A value set by hand (a menu row or a console word of an older build) goes at the next change.
settings.enemy_hp_scale=4
server={version=4,values={enemy_hp_scale=2.5}}
r.tick()
assert(settings.enemy_hp_scale==2.5 and settings.bosses==true)
-- host_sends_rules: nothing sent with no member linked; then the line at once, again only after 5 s or a change.
L._mode,L._host='host','1'
r.tick()
assert(#L._sent==0)
L._others=1
r.tick()
assert(#L._sent==1 and L._sent[1]:find('^rules 4 shared_enemies=on;'),L._sent[1])
assert(L._sent[1]:find(';enemy_hp_scale=2.5;',1,true))
t=4.9; r.tick(); assert(#L._sent==1)
t=5; r.tick(); assert(#L._sent==2)
server={version=5,values={}}
r.tick(); assert(#L._sent==3 and L._sent[3]:find('^rules 5 '),L._sent[3])
-- A member's line on the host is refused: the host keeps the server's rules.
hear('9','1 enemy_hp_scale=4')
r.tick()
assert(settings.enemy_hp_scale==1.35 and has('a line from 9 refused: only the host')==1)
-- guest_keeps_server_rules: a guest with her own server answer applies it. Her host's line that differs is not
-- applied: nothing proves it holds the server's rules. Logged once a line.
L._mode,L._host,L._others='guest','7',1
server={version=6,values={enemy_hp_scale=1}}
hear('7','8 enemy_hp_scale=3;revive=off;aggro=host')
r.tick()
hear('7','8 enemy_hp_scale=3;revive=off;aggro=host')
r.tick()
assert(settings.enemy_hp_scale==1 and settings.revive==true and settings.aggro=='game')
assert(has('differs from the SBO server\'s rules, not applied: version 8: ')==1,table.concat(logs,'\n'))
assert(#L._sent==3,'A guest sends no rules')
-- guest_uses_host_rules: with no server answer, her host's newest line counts.
server=nil
r.tick()
assert(settings.enemy_hp_scale==3 and settings.revive==false and settings.aggro=='host')
assert(has('rules: the host of the online session (no answer from the SBO server), version 8: ')==1)
-- host_only_rules: a line from another member is refused, logged once a sender; the host's rules stay.
hear('9','9 enemy_hp_scale=4'); hear('9','9 enemy_hp_scale=4')
r.tick()
assert(settings.enemy_hp_scale==3 and has('a line from 9 refused')==1,table.concat(logs,'\n'))
hear('5','1 revive=on')
r.tick()
assert(settings.revive==false and has('a line from 5 refused: only the host')==1)
-- A line with no version from her host is no rules line.
hear('7','enemy_hp_scale=4')
r.tick()
assert(settings.enemy_hp_scale==3 and has('a line from 7 refused: not a rules line')==1)
-- Another host: the old host's rules go, the fixed defaults count until the new host's line comes.
L._host='8'
r.tick()
assert(settings.enemy_hp_scale==1.35)
hear('8','2 enemy_hp_scale=1.5')
r.tick()
assert(settings.enemy_hp_scale==1.5)
-- Her server answers: its rules count over the host's line.
server={version=6,values={enemy_hp_scale=1}}
r.tick()
assert(settings.enemy_hp_scale==1 and settings.revive==true)
-- Out of the session: her server's rules again.
L._mode,L._host='none',nil
r.tick()
assert(settings.enemy_hp_scale==1 and settings.revive==true)
-- No link (the mod without the Steam link): the server's or the fixed rules, nothing sent.
local s2=Link.parse_settings('')
local r2=Rules.new({settings=s2,server=function() return nil end,link=nil,clock=function() return 0 end,
    log=function() end})
r2.tick()
assert(s2.shared_enemies==true and s2.scaling_online==false)
print('rules_test ok')
