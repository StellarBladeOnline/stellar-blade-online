-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The Online lock (main/lock.lua, main/base.lua's M.online, her decision of 2026-12-05) through main.lua: in solo and
-- Coop the settings words, sbo bike tune and the SBO menu's Settings tab work as before and the play rules are
-- sbo-settings.txt's; in Online (the Online save, its name in use, the title's Online flow, the realm) each word that
-- changes play, a setting or a rule is refused with a log line, the reads stay open, the Settings and Help tabs are
-- gone, a menu write is refused and the play rules are the fixed defaults (no SBO server here), whatever the file says.
-- A developer test word of a staff member (the stf claim of the gm= line) goes to the SBO server first: it runs only
-- after the server's yes names it (her decision of 2026-12-06); a refusal or no answer leaves it refused.
dofile('tests/lua/main/fixture.lua')
local Lock=require('main.lock')

-- refused_words: the table alone. Every locked word refuses with the same reason; the reads stay open.
assert(Lock.refused('fly','on'):find('^sbo fly on is refused in Online: the SBO server decides play there'))
assert(Lock.refused('bike','tune','top','3000') and Lock.refused('bike','tune'))
assert(not Lock.refused('bike') and not Lock.refused('bike','status'),'Her ride and its status stay open')
for _,w in ipairs({{'fight','on'},{'fight','pilot','off'},{'scaling','set'},{'tiers','force','2'},{'keys','reset'},
        {'look','dyes','off'},{'world','off'},{'quests','force','3'},{'scenes','off'},{'spectate','off'},
        {'daynight','hour','6'},{'weather','set','rain'},{'sp','players','4'},{'sp','clerk','go'},
        {'nightop','start','easy','noaggro'},
        {'race','drive','grip','2'},{'travel','spot','1','2','3'},{'saves','online','x','1'},{'xion','gate'},
        {'arrival','play'},{'arrival','land'},
        {'devmenu','god'},{'slowmo','on'},{'pvp','on'},{'gift','send','x'},{'freeze','10'},{'lobby','hop'},
        {'loopback','100','20','5'},{'record'},{'replay'},{'replay','eidos7','2'},{'bench','ghosts','8'},{'realm','with','76561198000000000'},
        {'realm','probe','on'},{'realm','mirror','3'},{'realm','bench','8','full'},
        {'realm','benchset','post','off'},{'raid','try','scarlet','6'},{'raid','gap','1'},{'class','pick','vitalist'},
        {'class','tool','1'},{'class','wheel'},{'class','ready'},{'class','band','a'},{'class','take','1'},
        {'class','reset'},{'class','tree'},{'realm','travel','put','1','2','3'},{'realm','travel'}}) do
    assert(Lock.refused(table.unpack(w)),table.concat(w,' '))
end
for _,w in ipairs({{'fight','status'},{'scaling'},{'scaling','status'},{'tiers'},{'look'},{'world','status'},
        {'arrival','status'},{'arrival','skip'},
        {'weather','forecast'},{'xion','status'},{'saves','probe'},{'nightop','start','easy'},{'sp','start','2'},
        {'sp','clerk'},{'sp','clerk','status'},{'sp','clerk','here'},
        {'travel','host'},{'race','start','a'},{'host'},{'join'},{'leave'},{'chat'},{'character','list'},
        {'emote','wave'},{'gun'},{'status'},{'report'},{'loopback','off'},{'record','off'},{'replay','off'},
        {'bench'},{'bench','off'},{'realm'},{'realm','on'},{'realm','off'},{'realm','status'},{'realm','with','off'},
        {'realm','probe','off'},{'realm','mirror','off'},{'realm','bench','off'},{'raid'},{'raid','zones'},
        {'raid','try','off'},{'raid','gap','auto'},{'class'},{'class','status'},
        {'difficulty'},{'difficulty','status'}}) do
    assert(not Lock.refused(table.unpack(w)),table.concat(w,' '))
end

-- solo: the file's rules, the words and the Settings tab as before.
local SOLO=with_slot('slot=coop index=2 marker=none saves=coop\n')
local ONLINE=with_slot('slot=online index=0 marker=none saves=online\n')
settings_text='enemy_hp_scale=2.0\nrevive=off\nkill_credit=fought\n'
status_text=SOLO
load_main(true)
in_world,kit_ready,kit_paused=true,true,false
quarter()
assert(ruled('enemy_hp_scale=2.0','revive=off','kill_credit=fought'),table.concat(printed,'|'))
sbo('bike','tune','top','3000')
assert(last()=='[SBO] OK: bk tune top\n',last())
key('F5'); assert(tabs()=='Online*|Shop|Settings|Help',tabs())
key('ESCAPE')

-- online_rules: the Online save in use: the fixed defaults, logged; the file's values gone.
status_text=ONLINE
quarter()
assert(ruled('enemy_hp_scale=1.35','revive=on','kill_credit=together')
    and table.concat(printed,'|'):find('|[SBO] rules: Online: the fixed defaults (no answer from the SBO '
        ..'server yet), version 0: shared_enemies=on;fight_chars=auto;',1,true),table.concat(printed,'|'))
-- online_words_refused: each refused with one STOP line, nothing asked of the native part.
local n=#asked
handler(nil,{'bike','tune','top','2000'}); flush()
assert(last()=='[SBO] STOP: sbo bike tune top 2000 is refused in Online: the SBO server decides play there, '
    ..'no player changes a setting or a rule\n',last())
handler(nil,{'fight','on'}); flush()
assert(last():find('^%[SBO%] STOP: sbo fight on is refused in Online'),last())
handler(nil,{'fly','on'}); flush()
assert(last():find('^%[SBO%] STOP: sbo fly on is refused in Online'),last())
-- realm travel is refused from the console in Online (her declared moves are the mod's own, realm wire 5). The staff's
-- dev path never takes it.
handler(nil,{'realm','travel','put','1','2','3'}); flush()
assert(last():find('^%[SBO%] STOP: sbo realm travel put 1 2 3 is refused in Online'),last())
assert(not Lock.dev('realm','travel','put','1','2','3'))
assert(#asked==n,'Nothing asked of the native part')
sbo('bike','status'); assert(last():find('^%[SBO%] OK: bike: '),last())
-- online_pages_hidden: the SBO menu has no Settings tab and no Help tab; Online, Shop stay. Modes shows Adam's page.
key('F5'); assert(tabs()=='Online*|Shop|Modes',tabs())
key('ESCAPE')

-- online_dev_words: the developer words split from the settings words; the settings words never take the staff path.
assert(Lock.dev('slowmo','on') and Lock.dev('realm','probe','on') and Lock.dev('nightop','start','easy','noaggro')
    and Lock.dev('raid','try','mann','6') and Lock.dev('raid','gap','2') and not Lock.dev('raid','gap','auto'))
for _,w in ipairs({{'bike','tune','top','1'},{'fight','on'},{'scaling','set'},{'tiers','force','2'},{'keys','reset'},
        {'class','ready'},{'realm','on'},{'realm','probe','off'},{'bike'}}) do
    assert(not Lock.dev(table.unpack(w)),table.concat(w,' '))
end
local function hex(t) return (t:gsub('.',function(c) return string.format('%02x',c:byte()) end)) end
local function gm(role,note,word,msg)
    status_text=ONLINE..'gm='..role..' note='..note..':'..word..' msg='..(msg and hex(msg) or '-')..' busy=0\n'
    quarter()
end
local function since(n) return table.concat(asked,'|',n+1) end
-- A player (no stf claim): refused as before, nothing asked.
gm('-',0,'-')
n=#asked
handler(nil,{'slowmo','on'}); flush()
assert(last():find('^%[SBO%] STOP: sbo slowmo on is refused in Online'),last())
assert(#asked==n,since(n))
-- Staff: the word is asked of the server, not run.
gm('admin',1,'me','admin')
n=#asked
handler(nil,{'realm','probe','on'}); flush()
assert(since(n)=='gm dev realm probe on' and
    last():find('^%[SBO%] OK: sbo realm probe on waits for the SBO server'),since(n)..last())
-- The server logged it: it runs once.
gm('admin',2,'dev','realm probe on')
assert(since(n)=='gm dev realm probe on|realm probe on' and logged('staff: the SBO server logged sbo realm probe on'),
    since(n))
gm('admin',3,'dev','realm probe on') -- The same yes again, with no ask: nothing runs.
assert(since(n)=='gm dev realm probe on|realm probe on',since(n))
-- A refusal (no dev power), no answer from the server, an unknown result or a yes for another word: nothing runs.
for i,answer in ipairs({{'refused','the moderator role has no dev power'},{'unreachable'},{'unknown'},
        {'dev','realm probe off'}}) do
    n=#asked
    handler(nil,{'realm','probe','on'}); flush()
    assert(since(n)=='gm dev realm probe on',since(n))
    gm('admin',3+i,answer[1],answer[2])
    assert(since(n)=='gm dev realm probe on',answer[1]..': '..since(n))
end
-- The settings words, sbo bike tune and the rules stay refused for staff, with nothing asked.
n=#asked
for _,w in ipairs({{'bike','tune','top','2000'},{'fight','on'},{'scaling','set'},{'keys','reset'}}) do
    handler(nil,w); flush()
    assert(last():find('is refused in Online'),last())
end
assert(#asked==n,since(n))
status_text=ONLINE
quarter()

-- Back to the coop save (a game restart in the game, a status change here): solo again, the file's values back.
status_text=SOLO
quarter()
assert(ruled('enemy_hp_scale=2.0','revive=off','kill_credit=fought'),table.concat(printed,'|'))
sbo('bike','tune','top','2500')
assert(last()=='[SBO] OK: bk tune top\n',last())
-- solo_dev_words: a developer word runs at once, even with the stf claim: nothing asked of the server.
status_text=SOLO..'gm=admin note=9:- msg=- busy=0\n'
quarter()
n=#asked
sbo('slowmo','on')
assert(since(n)=='slowmo on',since(n))
print('lock_test ok')
