-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- online/modes/sp/legacy's on-screen words come from ui/text: spmenu.lua, announcer.lua and hazards.lua set no
-- English literal through FText, each word they read (W().<table>.<key> and spmenu's lw.<key>) is one of T.en's, and
-- spmenu's arena tag and hazards' banner read the player's table through legacy/host.lua's SBO_WORDS.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local T=require('ui.text')
local DIR='mod/StellarBladeOnline/Scripts/online/modes/sp/legacy/'

local function read(name)
    local f=assert(io.open(DIR..name,'r'))
    local text=f:read('a')
    f:close()
    return text
end
for _,name in ipairs({'spmenu.lua','announcer.lua','hazards.lua'}) do
    local text=read(name)
    assert(not text:find('FText%("[^"]*%a'),name..': an English literal set through FText')
    assert(text:find('local function W() return SBO_WORDS and SBO_WORDS() or require("ui.text").en end',1,true),name)
    local n=0
    for t,key in text:gmatch('W%(%)%.([%w_]+)%.([%w_]+)') do
        assert(type(T.en[t])=='table' and T.en[t][key]~=nil,name..': W().'..t..'.'..key..' is not in T.en')
        n=n+1
    end
    for key in text:gmatch('[^%w_]lw%.([%w_]+)') do
        assert(T.en.splegacy[key]~=nil,name..': lw.'..key..' is not in T.en.splegacy')
        n=n+1
    end
    assert(n>0,name..': no word read')
end

-- spmenu with SBO_WORDS: the arena tag in that table's words, BETA added in the beta.
local env=setmetatable({},{__index=_G})
env._G=env
env.require=require
local fr=T.pick('fr','game')
env.SBO_WORDS=function() return fr end
local M=assert(loadfile(DIR..'spmenu.lua','t',env))()
assert(M.arenaTag('ARENA E-04')=='EVE  //  SIMULATION DE COMBAT  //  ARENA E-04',M.arenaTag('ARENA E-04'))
M.BETA=true
assert(M.arenaTag('ARENA E-04')=='EVE  //  SIMULATION DE COMBAT  //  ARENA E-04  //  BÊTA')
-- Without SBO_WORDS: English.
env.SBO_WORDS=nil
M.BETA=false
assert(M.arenaTag('ARENA OMEGA')=='EVE  //  COMBAT SIMULATION  //  ARENA OMEGA')
-- Each hazard ui/text names is one of hazards.lua's slugs; its desc reads as it shows (%% is one percent sign).
local hazards=read('hazards.lua')
for slug,said in pairs(T.en.splegacy.hazards) do
    assert(hazards:find('slug = "'..slug..'"',1,true),slug..' is not a hazard of hazards.lua')
    assert(said.desc:format()~=nil and said.name~='',slug)
end
assert(T.en.splegacy.hazards.combat_stims.desc:format()=='You move 20% faster. It hurts')
-- No text of SP's legacy files joins two clauses with ", and" or ", but" (AGENTS.md's Texts).
for _,name in ipairs({'announcer.lua','coop.lua','coopmenu.lua','generated.lua','hazards.lua','host.lua','main.lua',
    'sbo.lua','sbonet.lua','spaudio.lua','spmenu.lua'}) do
    local text=read(name)
    assert(not text:find(', and ',1,true) and not text:find(', but ',1,true),name..': ", and" or ", but"')
end
print('online/modes/sp/legacy/words_test ok')
