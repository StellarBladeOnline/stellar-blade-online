-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The title stage (online/entry/title/stage.lua) over a fake engine and native part: the loading screen's lines (two
-- lines in one rich text, put on again until a widget took them), its tips stopped and lifted, lifted at sbo off.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local Title=require('online.entry.title.stage')

local function world()
    local w={log={},calls={},native_calls={},answer={},tips=0,black=true,loaded={},at_title=true,t=0}
    local function rec(s) w.calls[#w.calls+1]=s end
    w.game={
        black=function(hold,fade) rec('black '..hold..' '..fade); return w.black end,
        tip=function(text) w.tip_text=text; return w.tips end}
    w.title=Title.new({game=w.game,log=function(m) w.log[#w.log+1]=m end,
        native=function(name)
            local which=name:match('^sbo_title_(.+)$')
            return function(...)
                assert(select('#',...)==8,name)
                w.native_calls[#w.native_calls+1]=which
                return table.unpack({...},1,w.answer[which] or 1)
            end
        end})
    return w
end
local function joined(t) return table.concat(t,', ') end
local function said(w,text)
    for _,l in ipairs(w.log) do if l:find(text,1,true) then return true end end
    return false
end

assert(Title.text('A','B')=='A\n<Test_Gray>B</>' and Title.text('A')=='A' and Title.text('A','')=='A')

-- The loading screen: SB's black, the tips stopped, the two lines put on at each tick until a widget took them.
local w=world()
assert(w.title.loading.show('Connexion au serveur SBO...','Lecture de tes personnages'))
assert(joined(w.calls)=='black 120 0.5' and joined(w.native_calls)=='loading_quiet',joined(w.native_calls))
assert(w.tip_text=='Connexion au serveur SBO...\n<Test_Gray>Lecture de tes personnages</>')
w.tip_text=nil
w.title.tick()
assert(w.tip_text,'No widget took the lines: put on again at the tick')
w.tips,w.tip_text=1,nil
w.title.tick()
assert(w.tip_text,'Taken now')
w.tip_text=nil
w.title.tick()
assert(w.tip_text==nil,'Not again once taken')
w.native_calls={}
assert(w.title.loading.hide() and joined(w.native_calls)=='loading_lift')
assert(w.title.loading.hide() and #w.native_calls==1,'Lifted once')
w.black=false
local ok,why=w.title.loading.show('x')
assert(not ok and why=='SB made no loading screen (no UI manager)')

-- sbo off: the black lifted.
w=world()
assert(w.title.loading.show('x'))
w.native_calls={}
w.title.stop()
assert(joined(w.native_calls)=='loading_lift' and said(w,'loading screen lifted'))
print('online_entry_title_stage_test ok')
