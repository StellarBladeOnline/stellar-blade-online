-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- main/functions.lua: the function wheel's page from the modules' entries (an off or absent one blank), the open,
-- its refusals and the run at the release.
package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path
local F,T,STUB=require('main.functions'),require('ui.text'),require('main.loader').STUB
local runs,said,logs={},{},{}
local M={gunmode_wheel={title=function(w) return w.row.gun_mode end,run=function() runs[#runs+1]='gun'; return true,'on' end},
    bike_wheel=STUB,sboxion_wheel={title=function() return 'X' end,run=function() return false,'no pak','Needs pak' end}}
local function entry(n) return M[n] end
assert(F.NAMES[1]=='menu_wheel','The SBO menu has the first slot')
assert(F.NAMES[7]=='chat_wheel','the chat keyboard has its slot')
assert(F.NAMES[8]=='sp_wheel' and F.NAMES[4]=='mission_wheel' and F.NAMES[5]=='sboxion_wheel')
local function ids(pages)
    local out={}
    for _,p in ipairs(pages) do
        local s={}
        for i,slot in ipairs(p.slots) do s[i]=slot.id end
        out[#out+1]=table.concat(s,' ')
    end
    return table.concat(out,' | ')
end
local p=F.page(entry,T.en)
assert(#p==1 and p[1].title==T.en.functions.title and #p[1].slots==2,'An off or absent entry gets no slot')
assert(p[1].slots[1].id=='gunmode_wheel' and p[1].slots[1].label=='Gun mode')
assert(ids(p)=='gunmode_wheel sboxion_wheel',ids(p))
M.sp_wheel={title=function(w) return w.row.sp end,run=function() return true,'sp menu',false end}
assert(F.page(entry,T.en)[1].slots[3].id=='sp_wheel' and F.page(entry,T.en)[1].slots[3].label=='Survival Protocol',
    'An SP entry with a title: its slot')
M.sp_wheel=nil
M.bike_wheel={title=function() error('boom') end}
assert(ids(F.page(entry,T.en))=='gunmode_wheel sboxion_wheel','A title that raises: no slot')
M.bike_wheel=STUB
-- 7 entries with a title: 2 pages (4 and 3), none dropped, NAMES in order.
local all={}
for _,n in ipairs(F.NAMES) do all[n]={title=function() return n end,run=function() return true,n end} end
all.mission_wheel=nil
local seven=F.page(function(n) return all[n] end,T.en)
assert(#seven==2 and #seven[1].slots==4 and #seven[2].slots==3,ids(seven))
assert(ids(seven)=='menu_wheel gunmode_wheel bike_wheel sboxion_wheel | camp_wheel chat_wheel sp_wheel',ids(seven))
assert(seven[1].title==T.en.functions.title..' 1' and seven[2].title==T.en.functions.title..' 2')
-- Inside a mission (mission_wheel titled: Leave mission) the warps get no slot: Leave mission takes their place.
all.mission_wheel={title=function() return 'Leave mission' end,run=function() return true,'leave' end}
assert(ids(F.page(function(n) return all[n] end,T.en))=='menu_wheel gunmode_wheel bike_wheel mission_wheel chat_wheel sp_wheel')
local spec,why
local wheel={is_open=function() return false end,open=function(s) spec=s; return true end}
local f=F.new({wheel=function() return wheel end,words=function() return T.en end,entry=entry,
    guard=function() return why end,log=function(m) logs[#logs+1]=m end,say=function(t) said[#said+1]=t end})
f.press('pad')
assert(spec.device=='pad' and spec.dpad=='right' and spec.title==T.en.functions.title and spec.guard()==nil)
spec.closed('release','gunmode_wheel',1); assert(runs[1]=='gun' and #said==0)
spec.closed('release','sboxion_wheel',1); assert(said[#said]=='Needs pak')
M.camp_wheel={title=function() return 'C' end,run=function() return true,'last camp: going','Going.' end}
spec.closed('release','camp_wheel',1); assert(said[#said]=='Going.','A success with shown: said')
M.camp_wheel=nil
M.gunmode_wheel=STUB; spec.closed('release','gunmode_wheel',1)
assert(#runs==1 and #said==2 and logs[#logs]:find('off'),'Off since the open: nothing run, nothing said')
spec.closed('cancelled',nil,1); assert(#runs==1)
M.mission_wheel={title=function() return 'Leave mission' end,run=function() return true,'leave' end}
local xion_runs=0
M.sboxion_wheel.run=function() xion_runs=xion_runs+1; return true,'x' end
spec.closed('release','sboxion_wheel',1); assert(xion_runs==0 and logs[#logs]:find('off'),'A warp at release inside a mission: nothing')
M.mission_wheel=nil
f.press('key',1); assert(spec.device=='key' and spec.key==1)
-- The entry hears the device that opened the wheel (the chat's: the pad keyboard only for a pad); shown false: a quiet
-- refusal, nothing said.
local heard
M.chat_wheel={title=function() return 'Chat' end,run=function(d) heard=d; return false,'chat: not opened',false end}
local n=#said
spec.closed('release','chat_wheel',1); assert(heard=='key' and #said==n,'key: heard, a quiet refusal not said')
f.press('pad'); spec.closed('release','chat_wheel',1); assert(heard=='pad' and #said==n)
M.chat_wheel=nil
why='a fight'; spec=nil; f.press('pad'); assert(spec==nil and said[#said]==T.en.functions.busy)
why=nil; wheel.open=function() return false,'world','our UI is not up' end
f.press('pad'); assert(said[#said]==T.en.functions.world)
-- The fight read (main/ui.lua's guard) while the wheel stays open: each frame asks, the read runs once a second.
local now,reads,fighting=0,0,false
local fight=F.every(F.FIGHT,function() reads=reads+1; return fighting end,function() return now end)
assert(F.FIGHT==1 and fight()==false and reads==1)
for _=1,150 do now=now+1/60; fight() end -- 2.5 s of frames.
assert(reads==3,'Once a second: '..reads)
fighting=true
now=now+0.4; assert(fight()==false and reads==3,'Its last answer until the second is up')
now=now+0.2; assert(fight()==true and reads==4)
-- The SBO menu entry: run asks, tick opens the menu on its Online tab once the wheel gave the input back (or 1 s on).
local clock,held,opened,ret=0,true,{},{true}
local menu={open=function(id) opened[#opened+1]=id; return table.unpack(ret) end}
local said2={}
local e=F.menu({menu=function() return menu end,held=function() return held end,clock=function() return clock end,
    log=function() end,say=function(t,en) said2[#said2+1]=t..'/'..tostring(en) end})
assert(e.title(T.en)=='SBO menu')
e.tick(); assert(#opened==0,'Nothing asked: nothing opens')
local ok,_,shown=e.run(); assert(ok==true and shown==false)
e.tick(); assert(#opened==0,'The wheel still holds the input')
held=false; e.tick(); assert(opened[1]=='online' and #said2==0,'Opened on Online')
e.tick(); assert(#opened==1,'Once')
held=true; e.run(); clock=1.5; ret={false,'world','Words','World'}; e.tick()
assert(opened[2]=='online' and said2[1]=='Words/World','After 1 s it opens anyway; a refusal is said')
print('functions_test ok')
