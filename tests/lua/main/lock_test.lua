-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The Online lock (main/lock.lua, main/base.lua's M.online, her decision of 2026-12-05) through main.lua: in solo and
-- Coop the settings words, coop bike tune and the SBO menu's Settings tab work as before and the play rules are
-- coop-settings.txt's; in Online (the Online save, its name in use, the title's Online flow, the realm) each word that
-- changes play, a setting or a rule is refused with a log line, the reads stay open, the Settings and Help tabs are
-- gone, a menu write is refused and the play rules are the fixed defaults (no SBO server here), whatever the file says.
dofile('tests/lua/main/fixture.lua')
local Lock=require('main.lock')

-- refused_words: the table alone. Every locked word refuses with the same reason; the reads stay open.
assert(Lock.refused('fly','on'):find('^coop fly on is refused in Online: the SBO server decides play there'))
assert(Lock.refused('bike','tune','top','3000') and Lock.refused('bike','tune'))
assert(not Lock.refused('bike') and not Lock.refused('bike','status'),'Her ride and its status stay open')
for _,w in ipairs({{'fight','on'},{'fight','pilot','off'},{'scaling','set'},{'tiers','force','2'},{'keys','reset'},
        {'look','dyes','off'},{'world','off'},{'quests','force','3'},{'scenes','off'},{'spectate','off'},
        {'daynight','hour','6'},{'weather','set','rain'},{'sp','players','4'},{'nightop','start','easy','noaggro'},
        {'race','drive','grip','2'},{'travel','spot','1','2','3'},{'saves','online','x','1'},{'xion','gate'},
        {'devmenu','god'},{'slowmo','on'},{'pvp','on'},{'gift','send','x'},{'freeze','10'},{'sbo','hop'},
        {'loopback','100','20','5'},{'record'},{'replay'},{'bench','ghosts','8'},{'realm','with','76561198000000000'},
        {'realm','probe','on'},{'realm','mirror','3'},{'realm','bench','8','full'},
        {'realm','benchset','post','off'}}) do
    assert(Lock.refused(table.unpack(w)),table.concat(w,' '))
end
for _,w in ipairs({{'fight','status'},{'scaling'},{'scaling','status'},{'tiers'},{'look'},{'world','status'},
        {'weather','forecast'},{'xion','status'},{'saves','probe'},{'nightop','start','easy'},{'sp','start','2'},
        {'travel','host'},{'race','start','a'},{'host'},{'join'},{'leave'},{'chat'},{'character','list'},
        {'emote','wave'},{'gun'},{'status'},{'report'},{'loopback','off'},{'record','off'},{'replay','off'},
        {'bench'},{'bench','off'},{'realm'},{'realm','on'},{'realm','off'},{'realm','status'},{'realm','with','off'},
        {'realm','probe','off'},{'realm','mirror','off'},{'realm','bench','off'}}) do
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
coop('bike','tune','top','3000')
assert(last()=='[StellarCoop] OK: bk tune top\n',last())
key('F5'); assert(tabs()=='Online*|Shop|Settings|Help',tabs())
key('ESCAPE')

-- online_rules: the Online save in use: the fixed defaults, logged; the file's values gone.
status_text=ONLINE
quarter()
assert(ruled('enemy_hp_scale=1.35','revive=on','kill_credit=together')
    and table.concat(printed,'|'):find('|[StellarCoop] rules: Online: the fixed defaults (no answer from the SBO '
        ..'server yet), version 0: shared_enemies=on;fight_chars=auto;',1,true),table.concat(printed,'|'))
-- online_words_refused: each refused with one STOP line, nothing asked of the native part.
local n=#asked
handler(nil,{'bike','tune','top','2000'}); flush()
assert(last()=='[StellarCoop] STOP: coop bike tune top 2000 is refused in Online: the SBO server decides play there, '
    ..'no player changes a setting or a rule\n',last())
handler(nil,{'fight','on'}); flush()
assert(last():find('^%[StellarCoop%] STOP: coop fight on is refused in Online'),last())
handler(nil,{'fly','on'}); flush()
assert(last():find('^%[StellarCoop%] STOP: coop fly on is refused in Online'),last())
assert(#asked==n,'Nothing asked of the native part')
coop('bike','status'); assert(last():find('^%[StellarCoop%] OK: bike: '),last())
-- online_pages_hidden: the SBO menu has no Settings tab and no Help tab; Online, Shop stay.
key('F5'); assert(tabs()=='Online*|Shop',tabs())
key('ESCAPE')

-- Back to the co-op save (a game restart in the game, a status change here): solo again, the file's values back.
status_text=SOLO
quarter()
assert(ruled('enemy_hp_scale=2.0','revive=off','kill_credit=fought'),table.concat(printed,'|'))
coop('bike','tune','top','2500')
assert(last()=='[StellarCoop] OK: bk tune top\n',last())
print('lock_test ok')
